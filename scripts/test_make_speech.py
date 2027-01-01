"""Tests for make_speech.py that run without calling ElevenLabs."""

import contextlib
import io
import json
import shutil
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))

import make_speech  # noqa: E402


class SpeechTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        for folder in ["speech/texts", "stories", "wordlists"]:
            shutil.copytree(make_speech.GODOT / folder, self.root / folder)
        (self.root / "speech/clips").mkdir()
        voices = make_speech.read_json(make_speech.GODOT / "speech/voices.json")
        for name in voices:
            voices[name]["voice_id"] = "voice-" + name
        make_speech.write_json(self.root / "speech/voices.json", voices)
        self.calls = []

    def reply(self, url, key, body=None):
        self.calls.append((url, body))
        return b"ID3fake"

    def make(self, **options):
        with mock.patch.object(make_speech, "request", self.reply), contextlib.redirect_stdout(io.StringIO()):
            make_speech.make(self.root, "key", **options)
        return make_speech.read_json(self.root / "speech/clips.json")

    def edit(self, name, change):
        path = self.root / name
        data = make_speech.read_json(path)
        change(data)
        make_speech.write_json(path, data)

    def test_the_real_texts_are_fine(self):
        self.assertEqual(make_speech.problems(make_speech.GODOT), [])

    def test_the_real_index_matches_its_clips(self):
        speech = make_speech.GODOT / "speech"
        keys = {make_speech.key_for(line) for line in make_speech.load_lines(make_speech.GODOT)}
        for key, name in make_speech.read_json(speech / "clips.json").items():
            self.assertIn(key, keys)
            self.assertTrue((speech / "clips" / name).exists(), name)

    def test_records_everything_once(self):
        index = self.make()
        self.assertEqual(len(index), len(make_speech.load_lines(self.root)))
        url, body = self.calls[0]
        self.assertIn("/v1/text-to-speech/voice-", url)
        self.assertEqual(body["language_code"], "de")
        self.calls.clear()
        self.make()
        self.assertEqual(self.calls, [])

    def test_a_changed_text_is_recorded_again(self):
        self.make()
        self.calls.clear()
        self.edit("speech/texts/kurs_01.json", lambda d: d["lines"][0].update(say="Frag Frau Brandt!"))
        self.make()
        self.assertEqual([body["text"] for _, body in self.calls], ["Frag Frau Brandt!"])

    def test_sample_records_a_few(self):
        self.assertEqual(len(self.make(sample=3)), 3)

    def test_catches_czech_and_changed_lines(self):
        self.edit("speech/texts/kurs_01.json", lambda d: d["lines"][0].update(say="Nemám mapu"))
        self.edit("stories/kurs_01.json", lambda d: d["characters"][0]["lines"][1].update(text="Neu!"))
        found = "\n".join(make_speech.problems(self.root))
        self.assertIn("aren't in the text", found)
        self.assertIn("nothing to say", found)
        self.assertIn("no longer says", found)

    def test_asks_for_missing_voices(self):
        self.edit("speech/voices.json", lambda d: d["Lena"].update(voice_id=""))
        with self.assertRaisesRegex(make_speech.SpeechError, "Lena"):
            self.make()
        self.assertEqual(self.calls, [])

    def test_keeps_what_was_recorded_before_an_error(self):
        def fail_later(url, key, body=None):
            if len(self.calls) >= 3:
                raise make_speech.SpeechError("quota")
            return SpeechTest.reply(self, url, key, body)
        with mock.patch.object(make_speech, "request", fail_later), contextlib.redirect_stdout(io.StringIO()):
            with self.assertRaises(make_speech.SpeechError):
                make_speech.make(self.root, "key")
        self.assertGreaterEqual(len(json.loads((self.root / "speech/clips.json").read_text())), 3)


if __name__ == "__main__":
    unittest.main()
