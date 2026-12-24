"""Composes the background music for Educore Stories: easygoing lofi loops.

    pip install numpy soundfile
    python3 scripts/make_music.py            # writes godot/audio/lofi_*.ogg

Each song is electric piano chords, bass, swung drums and a sparse melody,
finished with tape wobble and a little vinyl crackle. Each is also written
without drums, as lofi_*_no_drums.ogg. Everything is mixed into
a circular buffer: notes and echoes that ring past the end carry on at the
start, so the loops have no seam.
"""

import argparse
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
import soundfile

RATE = 44100
STEPS = 8  # Eighth notes in a bar.
DRUMS = 0.55  # How loud the drums are, in the versions that have them.
OUT = Path(__file__).resolve().parent.parent / "godot" / "audio"

NOTES = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6,
         "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11}

# Bass note, then the electric piano's notes.
CHORDS = {
    "Fmaj9": "F2 A3 C4 E4 G4", "Em7": "E2 G3 B3 D4 G4", "Dm9": "D2 F3 C4 E4 A4",
    "Cmaj9": "C2 E3 B3 D4 G4", "Am7": "A2 G3 C4 E4 A4", "G13": "G2 F3 B3 E4 A4",
    "Gmaj7": "G2 B3 D4 F#4 A4", "Bm7": "B2 A3 D4 F#4 A4", "Cmaj7": "C2 G3 B3 E4 G4",
    "D9": "D2 F#3 C4 E4 A4", "Em9": "E2 G3 D4 F#4 B4", "Am9": "A2 G3 B3 C4 E4",
    "Fmaj7": "F2 A3 C4 E4 A4", "Dm7": "D2 F3 A3 C4 F4", "Gm9": "G2 F3 A#3 D4 A4",
    "C9": "C2 E3 A#3 D4 G4", "Bbmaj7": "A#2 F3 A3 D4 F4", "Am7b": "A2 E3 G3 C4 E4",
}

# Chords: one per bar. Melody: one entry per bar of "note:eighths", "-" rests.
# Drums: eighths of the bar that kick and snare play on.
SONGS = {
    "lofi_sunny_walk": {
        "bpm": 82, "kick": (0, 3, 4.5), "snare": (2, 6),
        "chords": "Fmaj9 Em7 Dm9 Cmaj9 Fmaj9 Em7 Dm9 G13 "
                  "Am7 Em7 Fmaj9 Cmaj9 Dm9 Em7 Fmaj9 G13",
        "melody": [
            "-:1 C5:1 D5:1 E5:2 G5:3", "E5:3 D5:1 -:4", "-:1 A4:1 C5:1 D5:2 E5:3", "D5:2 C5:2 -:4",
            "-:1 C5:1 D5:1 E5:2 A5:3", "G5:3 E5:1 -:4", "-:1 D5:1 E5:1 D5:2 C5:3", "D5:4 -:4",
            "E5:2 A5:3 G5:3", "E5:4 -:4", "-:1 G5:1 A5:1 G5:2 E5:3", "D5:3 E5:1 -:4",
            "-:2 D5:1 E5:2 G5:3", "E5:3 D5:1 -:4", "-:1 C5:1 D5:1 E5:2 D5:3", "C5:2 D5:2 -:4",
        ],
    },
    "lofi_window_seat": {
        "bpm": 74, "kick": (0, 5), "snare": (2, 6),
        "chords": "Gmaj7 Bm7 Cmaj7 D9 Gmaj7 Em9 Cmaj7 D9 "
                  "Cmaj7 Bm7 Am9 Gmaj7 Cmaj7 Bm7 Am9 D9",
        "melody": [
            "D5:3 B4:1 A4:4", "-:2 B4:1 D5:1 E5:4", "E5:3 D5:1 B4:4", "A4:4 -:4",
            "D5:3 B4:1 D5:4", "-:2 E5:1 G5:1 E5:4", "D5:3 E5:1 D5:4", "B4:2 A4:2 -:4",
            "-:2 G5:2 E5:4", "D5:3 B4:1 -:4", "-:2 E5:2 D5:4", "B4:4 -:4",
            "-:2 G5:2 A5:4", "G5:1 E5:3 D5:4", "-:2 B4:1 D5:1 E5:4", "D5:2 A4:2 -:4",
        ],
    },
    "lofi_bike_ride": {
        "bpm": 90, "kick": (0, 3, 5), "snare": (2, 6),
        "chords": "Fmaj7 Dm7 Gm9 C9 Fmaj7 Dm7 Gm9 C9 "
                  "Bbmaj7 Am7b Gm9 Fmaj7 Bbmaj7 Am7b Gm9 C9",
        "melody": [
            "A5:1 G5:1 F5:2 -:1 C5:3", "D5:1 F5:3 -:4", "-:1 D5:1 F5:1 G5:2 A5:3", "G5:4 -:4",
            "A5:1 G5:1 F5:2 -:1 C5:3", "D5:1 F5:3 -:4", "-:1 A5:1 G5:1 F5:2 D5:3", "C5:1 D5:3 -:4",
            "F5:2 D5:1 F5:5", "G5:1 A5:1 G5:2 -:4", "-:1 F5:1 G5:1 F5:2 D5:3", "C5:4 -:4",
            "F5:2 G5:1 A5:5", "C6:1 A5:1 G5:2 -:4", "-:1 A5:1 G5:1 F5:2 D5:3", "G5:2 C5:2 -:4",
        ],
    },
}


def frequency(note: str) -> float:
    midi = NOTES[note[:-1]] + 12 * (int(note[-1]) + 1)
    return 440 * 2 ** ((midi - 69) / 12)


def times(length: float) -> np.ndarray:
    return np.arange(int(length * RATE)) / RATE


def held(wave: np.ndarray, t: np.ndarray, length: float) -> np.ndarray:
    """Lets a note go after `length` seconds, with a soft release."""
    return wave * np.where(t < length, 1, np.exp(-(t - length) / 0.09))


def electric_piano(freq: float, length: float) -> np.ndarray:
    """A Rhodes-like FM tone: a warm body and a bell that fades quickly."""
    t = times(length + 0.6)
    bell = 0.12 * np.exp(-t / 0.12) * np.sin(2 * np.pi * freq * 7 * t)
    body = np.sin(2 * np.pi * freq * t + (0.9 * np.exp(-t / 0.5) + 0.15) * np.sin(2 * np.pi * freq * t) + bell)
    return held(body * np.exp(-t / 1.6) * (1 - np.exp(-t / 0.006)), t, length)


def lead(freq: float, length: float) -> np.ndarray:
    """A mellow, slightly wavering mallet for the melody."""
    t = times(length + 0.6)
    vibrato = 0.05 * np.sin(2 * np.pi * 4.5 * t) * np.clip(t / 0.4, 0, 1)
    wave = np.sin(2 * np.pi * freq * t + vibrato) + 0.18 * np.exp(-t / 0.25) * np.sin(4 * np.pi * freq * t)
    return held(wave * np.exp(-t / 1.1) * (1 - np.exp(-t / 0.008)), t, length)


def bass(freq: float, length: float) -> np.ndarray:
    t = times(length + 0.4)
    wave = np.tanh(1.4 * np.sin(2 * np.pi * freq * t)) + 0.2 * np.sin(4 * np.pi * freq * t)
    return held(wave * np.exp(-t / 1.5) * (1 - np.exp(-t / 0.01)), t, length)


def kick() -> np.ndarray:
    t = times(0.35)
    return np.sin(2 * np.pi * (48 * t + 3.2 * (1 - np.exp(-t / 0.03)))) * np.exp(-t / 0.11)


def band(wave: np.ndarray, low: float, high: float) -> np.ndarray:
    """A gentle circular band-pass filter."""
    f = np.fft.rfftfreq(len(wave), 1 / RATE)
    gain = (f / low) ** 2 / (1 + (f / low) ** 2) / (1 + (f / high) ** 4)
    return np.fft.irfft((np.fft.rfft(wave.T) * gain), len(wave)).T


def snare(rng) -> np.ndarray:
    t = times(0.3)
    noise = band(rng.standard_normal(len(t)), 500, 3000) * np.exp(-t / 0.07) * (1 - np.exp(-t / 0.004))
    return noise + 0.45 * np.sin(2 * np.pi * 185 * t) * np.exp(-t / 0.05)


def hat(rng) -> np.ndarray:
    t = times(0.09)
    return band(rng.standard_normal(len(t)), 5000, 9500) * np.exp(-t / 0.02)


def add(mix: np.ndarray, wave: np.ndarray, start: float, level: float, pan=0.0) -> None:
    """Mixes a note in, wrapping round the loop. `pan` is -1 (left) to 1."""
    at = (int(round(start * RATE)) + np.arange(len(wave))) % len(mix)
    angle = (pan + 1) * np.pi / 4
    mix[at, 0] += wave * level * np.cos(angle)
    mix[at, 1] += wave * level * np.sin(angle)


def reverb(mix: np.ndarray, amount: float, rng) -> np.ndarray:
    t = times(1.4)
    room = rng.standard_normal((len(t), 2)) * (np.exp(-t / 0.35) * np.clip(t / 0.015, 0, 1))[:, None]
    room = band(room / np.sqrt((room ** 2).sum(0)), 250, 2500)
    wet = np.fft.rfft(mix.T) * np.fft.rfft(room.T, len(mix))
    return mix + amount * np.fft.irfft(wet, len(mix)).T


def tape_wobble(mix: np.ndarray, seconds: float) -> np.ndarray:
    """Drifts the pitch by a few cents, in whole cycles so the loop still joins."""
    n = len(mix)
    phase = 2 * np.pi * np.arange(n) / n
    slow, fast = round(seconds * 0.5), round(seconds * 5)
    at = np.arange(n) + 0.0009 * RATE * np.sin(slow * phase) + 0.00002 * RATE * np.sin(fast * phase)
    return np.stack([np.interp(at, np.arange(n), mix[:, side], period=n) for side in range(2)], 1)


def crackle(n: int, rng) -> np.ndarray:
    dust = np.zeros((n, 2))
    pops = rng.integers(0, n, int(n / RATE * 7))
    dust[pops] = (rng.exponential(0.25, len(pops)) * rng.choice([-1, 1], len(pops)))[:, None]
    return band(dust, 900, 5000) + 0.0012 * band(rng.standard_normal((n, 2)), 400, 5000)


def compose(song: dict, with_drums: bool) -> np.ndarray:
    chords, melody = song["chords"].split(), song["melody"]
    assert len(chords) == len(melody)
    rng = np.random.default_rng(7)
    beat = round(60 / song["bpm"] * RATE, -2) / RATE  # Round lengths filter much faster.
    bar = 4 * beat
    n = int(round(len(chords) * bar * RATE))
    keys, low, drums = np.zeros((n, 2)), np.zeros((n, 2)), np.zeros((n, 2))
    duck = np.ones(n)
    dip = 1 - 0.18 * np.exp(-times(0.4) / 0.1)

    def when(i: int, step: float) -> float:
        """Start of an eighth note in seconds; the off-beats swing late."""
        swing = 0.09 * beat if step % 2 == 1 else 0
        return i * bar + step * beat / 2 + swing

    for i, name in enumerate(chords):
        root, *notes = [frequency(note) for note in CHORDS[name].split()]
        for step, steps, level in [(0, 4.6, 0.13), (5, 2.6, 0.09)]:
            for k, freq in enumerate(notes):  # Rolled slightly, like a hand.
                add(keys, electric_piano(freq, steps * beat / 2), when(i, step) + 0.012 * k,
                    level * rng.uniform(0.85, 1), 0.25 * (k - 1.5))
        for step, steps, freq in [(0, 2.7, root), (3, 1.5, root), (5, 2.3, root * 1.5 if i % 2 else root)]:
            add(low, bass(freq, steps * beat / 2), when(i, step), 0.18)

        step = 0
        for event in melody[i].split():
            note, steps = event.split(":")
            if note != "-":
                add(keys, lead(frequency(note), int(steps) * beat / 2),
                    when(i, step) + rng.uniform(0, 0.015), 0.2 * rng.uniform(0.85, 1), 0.15)
            step += int(steps)
        assert step == STEPS, f"bar {i + 1} has {step} eighths"

        for step in song["kick"]:
            add(drums, kick(), when(i, step), 0.42 * DRUMS)
            at = (int(when(i, step) * RATE) + np.arange(len(dip))) % n
            duck[at] *= dip
        for step in song["snare"]:
            add(drums, snare(rng), when(i, step) + 0.012, 0.42 * DRUMS)
        for step in range(STEPS):
            add(drums, hat(rng), when(i, step), (0.22 if step % 2 == 0 else 0.34) * DRUMS * rng.uniform(0.7, 1), 0.3)

    keys = reverb(keys, 0.3, rng)
    beats = reverb(drums, 0.08, rng)
    mix = (keys + low) * duck[:, None] + beats if with_drums else keys + low
    mix = tape_wobble(np.tanh(1.3 * mix), n / RATE)
    # Without drums to cover it, the crackle stands out more, so there's less.
    mix = band(mix, 30, 8500) + (0.12 if with_drums else 0.04) * crackle(n, rng)
    mix *= 10 ** (-17 / 20) / np.sqrt((mix ** 2).mean())
    peak = np.abs(mix).max()
    return mix * min(1, 0.8 / peak)


def render(name: str, with_drums: bool, folder: Path) -> str:
    music = compose(SONGS[name], with_drums)
    path = folder / f"{name}{'' if with_drums else '_no_drums'}.ogg"
    with soundfile.SoundFile(path, "w", RATE, 2, format="OGG", subtype="VORBIS") as file:
        # Short blocks: libsndfile can overflow the stack on one long write.
        for start in range(0, len(music), 4096):
            file.write(music[start:start + 4096])
    return f"{path}: {len(music) / RATE:.1f} s, {path.stat().st_size // 1024} KB"


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--out", type=Path, default=OUT, help="folder to write to")
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    with ProcessPoolExecutor() as pool:
        jobs = [pool.submit(render, name, with_drums, args.out)
                for name in SONGS for with_drums in (True, False)]
        for job in jobs:
            print(job.result())


if __name__ == "__main__":
    main()
