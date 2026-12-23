"""Composes the background music for Educore Stories.

    pip install numpy soundfile
    python3 scripts/make_music.py            # writes godot/audio/story_theme.ogg

The tune is a music-box waltz over soft plucked chords. Everything is mixed
into a circular buffer: notes and echoes that ring past the end carry on at
the start, so the loop has no seam.
"""

import argparse
from pathlib import Path

import numpy as np
import soundfile

RATE = 44100
BEAT = 60 / 90
BEATS_PER_BAR = 3
OUT = Path(__file__).resolve().parent.parent / "godot" / "audio" / "story_theme.ogg"

NOTES = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}

# One entry per bar: bass note, then the chord's other notes.
CHORDS = [
    "C3 G3 E4", "A2 E3 C4", "F2 C3 A3", "G2 D3 B3",
    "C3 G3 E4", "E3 B3 G4", "F2 C3 A3", "G2 D3 B3",
    "A2 E3 C4", "E3 B3 G4", "F2 C3 A3", "C3 G3 E4",
    "D3 A3 F4", "F2 C3 A3", "G2 D3 B3", "G2 D3 F4",
]

# One entry per bar: "note:beats", with "-" for a rest.
MELODY = [
    "E5:2 G5:1", "C5:2 E5:1", "A5:1 G5:1 F5:1", "D5:3",
    "E5:2 G5:1", "B5:2 G5:1", "A5:1 C6:1 A5:1", "G5:3",
    "C6:2 B5:1", "G5:2 E5:1", "F5:1 A5:1 G5:1", "E5:3",
    "F5:2 A5:1", "G5:1 F5:1 E5:1", "D5:2 E5:1", "D5:1 -:2",
]


def frequency(note: str) -> float:
    midi = NOTES[note[0]] + 12 * (int(note[1:]) + 1)
    return 440 * 2 ** ((midi - 69) / 12)


def tone(freq: float, partials, attack: float, length: float) -> np.ndarray:
    """Sine partials, each (multiple of freq, level, decay time in seconds)."""
    t = np.arange(int(length * RATE)) / RATE
    wave = sum(level * np.sin(2 * np.pi * freq * k * t) * np.exp(-t / decay)
               for k, level, decay in partials)
    fade = np.clip((length - t) / 0.1, 0, 1)
    return wave * (1 - np.exp(-t / attack)) * fade


def music_box(freq):
    return tone(freq, [(1, 1, 0.9), (2, 0.22, 0.5), (4, 0.10, 0.18), (6.3, 0.03, 0.06)], 0.002, 4)


def pluck(freq):
    return tone(freq, [(1, 1, 0.8), (2, 0.35, 0.45), (3, 0.12, 0.25)], 0.008, 3)


def pad(freq):
    length = BEATS_PER_BAR * BEAT * 1.5
    t = np.arange(int(length * RATE)) / RATE
    swell = np.sin(np.pi * t / length) ** 2
    return swell * (np.sin(2 * np.pi * freq * 0.9985 * t) + np.sin(2 * np.pi * freq * 1.0015 * t)) / 2


def add(mix: np.ndarray, wave: np.ndarray, start: float, level: float, pan: float) -> None:
    """Mixes a note in, wrapping round the loop. `pan` is -1 (left) to 1."""
    at = (int(round(start * RATE)) + np.arange(len(wave))) % len(mix)
    angle = (pan + 1) * np.pi / 4
    mix[at, 0] += wave * level * np.cos(angle)
    mix[at, 1] += wave * level * np.sin(angle)


def reverb(mix: np.ndarray, amount: float, rng) -> np.ndarray:
    """A soft room: circular convolution with decaying, darkened noise."""
    t = np.arange(int(1.8 * RATE)) / RATE
    out = mix.copy()
    freqs = np.fft.rfftfreq(len(mix), 1 / RATE)
    darken = 1 / (1 + (freqs / 2500) ** 2)
    for side in range(2):
        room = rng.standard_normal(len(t)) * np.exp(-t / 0.45) * np.clip(t / 0.02, 0, 1)
        room /= np.sqrt(np.sum(room ** 2))
        wet = np.fft.rfft(mix[:, side]) * np.fft.rfft(room, len(mix)) * darken
        out[:, side] += amount * np.fft.irfft(wet, len(mix))
    return out


def compose() -> np.ndarray:
    assert len(CHORDS) == len(MELODY)
    rng = np.random.default_rng(7)
    bar = BEATS_PER_BAR * BEAT
    mix = np.zeros((int(round(len(CHORDS) * bar * RATE)), 2))
    for i, chord in enumerate(CHORDS):
        notes = [frequency(n) for n in chord.split()]
        for beat, freq in enumerate(notes):
            add(mix, pluck(freq), i * bar + beat * BEAT, 0.30 if beat == 0 else 0.18, -0.3)
        for freq in notes[1:]:
            add(mix, pad(freq), (i - 0.25) * bar, 0.07, 0.2)
        beat = 0.0
        for event in MELODY[i].split():
            name, beats = event.split(":")
            if name != "-":
                level = 0.34 * rng.uniform(0.85, 1.0)
                add(mix, music_box(frequency(name)), i * bar + beat * BEAT, level, 0.25)
            beat += float(beats)
        assert beat == BEATS_PER_BAR, f"bar {i + 1} has {beat} beats"
    mix = reverb(mix, 0.35, rng)
    return mix * 10 ** (-3 / 20) / np.abs(mix).max()


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--out", type=Path, default=OUT)
    args = parser.parse_args()
    music = compose()
    args.out.parent.mkdir(parents=True, exist_ok=True)
    with soundfile.SoundFile(args.out, "w", RATE, 2, format="OGG", subtype="VORBIS") as file:
        # Short blocks: libsndfile can overflow the stack on one long write.
        for start in range(0, len(music), 4096):
            file.write(music[start:start + 4096])
    print(f"{args.out}: {len(music) / RATE:.1f} s, {args.out.stat().st_size // 1024} KB")


if __name__ == "__main__":
    main()
