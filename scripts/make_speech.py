#!/usr/bin/env python3
"""Record the German lines and words of Educore Stories with ElevenLabs.

    python3 scripts/make_speech.py --check         # check the texts, no network
    python3 scripts/make_speech.py --list-voices   # the voices in your account
    python3 scripts/make_speech.py --sample 5      # record five lines to try
    python3 scripts/make_speech.py                 # record everything missing

Recording needs ELEVENLABS_API_KEY in the environment, and a voice_id for each
speaker in godot/speech/voices.json. It sends only the "say" texts.

godot/speech/texts/ says what is spoken for each text a student reads: only
the German, because many lines also hold Czech. Clips go to
godot/speech/clips/, and clips.json tells the game which text each belongs to.
A clip is recorded again only when its words, voice or model change.
"""

import argparse
import concurrent.futures
import hashlib
import json
import os
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

GODOT = Path(__file__).resolve().parent.parent / "godot"
API = "https://api.elevenlabs.io"
MODEL = "eleven_v4"
LANGUAGE = "de"
FORMAT = "mp3_44100_64"
# The free plan allows two requests at a time.
WORKERS = 2
ATTEMPTS = 5


class SpeechError(Exception):
    pass


def read_json(path):
    return json.loads(Path(path).read_text(encoding="utf-8"))


def write_json(path, data):
    text = json.dumps(data, ensure_ascii=False, indent="\t", sort_keys=True) + "\n"
    Path(path).write_text(text, encoding="utf-8")


def load_lines(root):
    lines = []
    for path in sorted((root / "speech/texts").glob("*.json")):
        lines += read_json(path)["lines"]
    return lines


def key_for(line):
    """How the game looks a clip up: who says it, and the text on screen."""
    return line["who"] + "\n" + line["text"]


def clip_name(line, voice_id):
    what = json.dumps([MODEL, LANGUAGE, FORMAT, voice_id, line["say"]], ensure_ascii=False)
    return hashlib.sha256(what.encode("utf-8")).hexdigest()[:16] + ".mp3"


def words_of(text):
    return re.findall(r"\w+", text.lower())


def problems(root):
    """What's wrong with the texts: changed, missing, or words nobody reads."""
    found = []
    voices = read_json(root / "speech/voices.json")
    for path in sorted((root / "speech/texts").glob("*.json")):
        data = read_json(path)
        if "story" in data:
            story = read_json(root / "stories" / (data["story"] + ".json"))
            shown = {(c["name"], l["text"]) for c in story["characters"] for l in c["lines"]}
        else:
            words = read_json(root / "wordlists" / (data["wordlist"] + ".json"))["words"]
            shown = {("Words", w["word"]) for w in words}
        spoken = {(l["who"], l["text"]) for l in data["lines"]}
        for who, text in sorted(shown - spoken):
            found.append(f"{path.name}: nothing to say for {who}: {text}")
        for who, text in sorted(spoken - shown):
            found.append(f"{path.name}: {who} no longer says: {text}")
        for line in data["lines"]:
            if line["who"] not in voices:
                found.append(f"{path.name}: no voice for {line['who']}")
            if not words_of(line["say"]):
                found.append(f"{path.name}: empty speech for {line['who']}: {line['text']}")
            # Brackets hold translations and stars hold stage directions.
            rest = iter(words_of(re.sub(r"\([^)]*\)|\*[^*]*\*", " ", line["text"])))
            if not all(word in rest for word in words_of(line["say"])):
                found.append(f"{path.name}: {line['who']} says words that aren't in the text: {line['say']}")
    return found


def request(url, key, body=None):
    """The reply's bytes. Waits and tries again when the service is busy."""
    headers = {"xi-api-key": key}
    data = None
    if body is not None:
        headers["Content-Type"] = "application/json"
        data = json.dumps(body).encode("utf-8")
    for attempt in range(ATTEMPTS):
        try:
            call = urllib.request.Request(url, data=data, headers=headers)
            with urllib.request.urlopen(call, timeout=60) as reply:
                return reply.read()
        except urllib.error.HTTPError as error:
            detail = error.read().decode("utf-8", "replace")[:400]
            if (error.code != 429 and error.code < 500) or attempt == ATTEMPTS - 1:
                raise SpeechError(f"ElevenLabs answered {error.code}: {detail}") from None
        except (urllib.error.URLError, TimeoutError) as error:
            if attempt == ATTEMPTS - 1:
                raise SpeechError(f"Couldn't reach ElevenLabs: {error}") from None
        time.sleep(2 ** attempt)


def list_voices(key):
    token = None
    while True:
        query = {"page_size": 100}
        if token:
            query["next_page_token"] = token
        page = json.loads(request(f"{API}/v2/voices?{urllib.parse.urlencode(query)}", key))
        yield from page["voices"]
        token = page.get("next_page_token")
        if not page.get("has_more") or not token:
            return


def record(line, voice_id, folder, key):
    url = f"{API}/v1/text-to-speech/{urllib.parse.quote(voice_id, safe='')}?output_format={FORMAT}"
    audio = request(url, key, {"text": line["say"], "model_id": MODEL, "language_code": LANGUAGE, "seed": 1})
    if not (audio[:3] == b"ID3" or (audio[:1] == b"\xff" and len(audio) > 1 and audio[1] & 0xE0 == 0xE0)):
        raise SpeechError("ElevenLabs sent something that isn't an MP3")
    target = folder / clip_name(line, voice_id)
    partial = target.with_suffix(".part")
    partial.write_bytes(audio)
    partial.replace(target)


def write_index(root, lines, voices):
    index = {}
    for line in lines:
        name = clip_name(line, voices[line["who"]]["voice_id"])
        if (root / "speech/clips" / name).exists():
            index[key_for(line)] = name
    write_json(root / "speech/clips.json", index)
    return index


def make(root, key, sample=0):
    found = problems(root)
    if found:
        raise SpeechError("Fix the texts first:\n" + "\n".join(found))
    voices = read_json(root / "speech/voices.json")
    lines = load_lines(root)
    chosen = lines[:sample] if sample else lines
    silent = sorted({l["who"] for l in chosen if not voices[l["who"]]["voice_id"]})
    if silent:
        raise SpeechError("Choose a voice_id in godot/speech/voices.json for: " + ", ".join(silent)
                          + "\n--list-voices shows the voices in your account.")
    folder = root / "speech/clips"
    # The same words in the same voice are one clip, recorded once.
    todo = {clip_name(l, voices[l["who"]]["voice_id"]): l for l in chosen}
    todo = {name: line for name, line in todo.items() if not (folder / name).exists()}
    print(f"Recording {len(todo)} clips, {sum(len(l['say']) for l in todo.values())} characters")
    pool = concurrent.futures.ThreadPoolExecutor(WORKERS)
    try:
        jobs = [pool.submit(record, l, voices[l["who"]]["voice_id"], folder, key) for l in todo.values()]
        for job in concurrent.futures.as_completed(jobs):
            job.result()
    finally:
        # After an error, don't pay for the rest. What was recorded is kept.
        pool.shutdown(cancel_futures=True)
        index = write_index(root, lines, voices)
    print(f"{len(index)} of {len(lines)} texts have a recording")
    extra = {p.name for p in folder.glob("*.mp3")} - set(index.values())
    if extra:
        print("No longer used, delete them if you like: " + ", ".join(sorted(extra)))


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--check", action="store_true", help="check the texts without recording")
    parser.add_argument("--list-voices", action="store_true", help="list the voices in your account")
    parser.add_argument("--sample", type=int, default=0, metavar="N", help="record only the first N texts")
    args = parser.parse_args()
    try:
        if args.check:
            found = problems(GODOT)
            lines = load_lines(GODOT)
            print("\n".join(found) or f"{len(lines)} texts are fine, {sum(len(l['say']) for l in lines)} characters to speak")
            return 1 if found else 0
        key = os.environ.get("ELEVENLABS_API_KEY", "").strip()
        if not key:
            raise SpeechError("Set ELEVENLABS_API_KEY in the environment first.")
        if args.list_voices:
            for voice in list_voices(key):
                labels = ", ".join(str(v) for v in (voice.get("labels") or {}).values())
                print(f"{voice['voice_id']}  {voice['name']}  ({labels})")
            return 0
        make(GODOT, key, args.sample)
    except SpeechError as error:
        print(error, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
