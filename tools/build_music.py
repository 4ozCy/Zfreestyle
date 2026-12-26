"""The soundtrack, written for this game: python tools/build_music.py <project dir> [song].
Each song is a loop in three layers of equal length (base, drums, lead) that the game mixes while it plays."""
import sys
from functools import lru_cache
from pathlib import Path

import numpy as np
from scipy.signal import lfilter

from dsp import RATE, band, band_loop, burst, clock, drop, noise, place, reverb, ring, rng, room, save, unit

NOTES = {"C": 0, "C#": 1, "Db": 1, "D": 2, "Eb": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "G#": 8, "Ab": 8, "A": 9, "Bb": 10, "B": 11}


LEVELS = {"base": -20.5, "drums": -22.5, "lead": -24.0}  # dB RMS


def hz(name):
    return 440.0 * 2 ** ((NOTES[name[:-1]] + 12 * (int(name[-1]) + 1) - 69) / 12)


def held(seconds, attack, release):
    """Envelope: full for `seconds`, then a release."""
    t = clock(seconds + release * 4)
    return np.minimum(t / attack, 1.0) * np.where(t < seconds, 1.0, np.exp(-(t - seconds) / release))


# --- instruments: (frequency, seconds, velocity) -> mono -----------------------------------------------
@lru_cache(None)
def rhodes(f, s, v):
    env = held(s, 0.003, 0.11)
    t = np.arange(env.size) / RATE
    body = np.sin(2 * np.pi * f * t + 1.1 * v * np.exp(-t / 0.5) * np.sin(2 * np.pi * f * t))
    tine = np.sin(2 * np.pi * f * t + 0.5 * v * np.exp(-t / 0.05) * np.sin(2 * np.pi * 14 * f * t))
    return (0.8 * body + 0.22 * tine) * np.exp(-t / (1.7 * (220 / f) ** 0.4)) * env * v


@lru_cache(None)
def pad(f, s, v, bright=950):
    env = held(s, 0.55, 0.45)
    t = np.arange(env.size) / RATE
    x = sum(2 * ((f * 2 ** (cents / 1200) * t + i * 0.37) % 1) - 1 for i, cents in enumerate((-9, -3, 4, 10)))
    return band(x, 130, bright) * env * v * 0.35


@lru_cache(None)
def bass(f, s, v):
    env = held(s, 0.006, 0.05)
    t = np.arange(env.size) / RATE
    x = np.sin(2 * np.pi * f * t) + 0.32 * np.exp(-t / 0.25) * np.sin(4 * np.pi * f * t) + 0.12 * np.exp(-t / 0.12) * np.sin(6 * np.pi * f * t)
    return np.tanh(1.5 * x) * env * v * (0.7 + 0.3 * np.exp(-t / 0.5))


@lru_cache(None)
def guitar(f, s, v):
    """Plucked nylon string: a burst of noise circling through a damped delay line."""
    env = held(s, 0.001, 0.05)
    n = env.size
    period = RATE / f - 0.5
    whole = int(period)
    part = period - whole
    x = np.zeros(n)
    x[:whole] = band(rng.uniform(-1, 1, whole + 200), None, 2600 + 2600 * v)[200:]
    a = np.zeros(whole + 3)
    a[0] = 1
    damp = 0.996 ** (110 / f)
    a[whole], a[whole + 1], a[whole + 2] = -damp * 0.5 * (1 - part), -damp * 0.5, -damp * 0.5 * part
    return unit(lfilter([1.0], a, x)) * env * v * np.exp(-np.arange(n) / RATE / 0.7)


@lru_cache(None)
def mallet(f, s, v):
    return ring(1.3, (f, 1.0, 0.24 * (440 / f) ** 0.3), (f * 3.98, 0.32 * v, 0.055), (f * 9.4, 0.12 * v, 0.016)) * v + np.pad(burst(0.02, 800, 5000, 0.003), (0, int(1.3 * RATE) - int(0.02 * RATE))) * 0.06


@lru_cache(None)
def kalimba(f, s, v):
    return ring(1.6, (f, 1.0, 0.42 * (440 / f) ** 0.3), (f * 2.0, 0.12, 0.3), (f * 5.4, 0.16 * v, 0.05), (f * 8.2, 0.06 * v, 0.02)) * v


@lru_cache(None)
def flute(f, s, v):
    """Soft lead with breath and a late vibrato."""
    env = held(s, 0.045, 0.09)
    t = np.arange(env.size) / RATE
    late = np.clip((t - 0.18) / 0.3, 0, 1)
    phase = 2 * np.pi * f * t + late * 0.35 * np.sin(2 * np.pi * 5.1 * t)
    x = np.sin(phase) + 0.24 * np.sin(2 * phase + 0.4) + 0.09 * np.sin(3 * phase)
    return (x + unit(band(noise(1.0), f, f * 3.5))[np.arange(t.size) % RATE] * 0.05) * env * v * 0.7


# --- drums, three takes of each so that no two hits in a row are the same --------------------------------
def takes(make):
    return [make() for _ in range(3)]


KIT = {
    "kick": takes(lambda: np.tanh(1.6 * (drop(0.4, 135, 47, 0.028) * np.exp(-clock(0.4) / 0.13) + np.pad(burst(0.02, 900, 5000, 0.003), (0, int(0.4 * RATE) - int(0.02 * RATE))) * 0.18))),
    "snare": takes(lambda: burst(0.3, 1100, 7500, 0.055) * 0.8 + drop(0.3, 260, 182, 0.02) * np.exp(-clock(0.3) / 0.05) * 0.55),
    "rim": takes(lambda: ring(0.12, (1720, 1.0, 0.012), (870, 0.6, 0.018), (2650, 0.3, 0.007)) + burst(0.12, 1500, 6000, 0.006) * 0.3),
    "clap": takes(lambda: burst(0.28, 900, 4200, 0.06) * 0.6 + sum(np.roll(burst(0.28, 900, 4200, 0.006), int(d * RATE)) for d in (0, 0.011, 0.021)) * 0.6),
    "hat": takes(lambda: burst(0.12, 7500, 15000, 0.018)),
    "open": takes(lambda: burst(0.4, 6800, 14500, 0.11)),
    "shaker": takes(lambda: burst(0.13, 4200, 11000, 0.026, 0.016)),
    "conga": takes(lambda: drop(0.35, 262, 214, 0.02) * np.exp(-clock(0.35) / 0.085) + burst(0.35, 500, 2600, 0.006) * 0.3),
    "tumba": takes(lambda: drop(0.4, 186, 148, 0.02) * np.exp(-clock(0.4) / 0.12) + burst(0.4, 400, 2000, 0.007) * 0.25),
}


class Song:
    def __init__(self, bpm, bars, swing=0.0):
        self.beat = 60.0 / bpm
        self.bars, self.swing = bars, swing
        self.length = bars * 4 * self.beat
        n = int(round(self.length * RATE))
        self.dry = {k: np.zeros((2, n)) for k in ("base", "drums", "lead")}
        self.wet = {k: np.zeros((2, n)) for k in self.dry}
        self.duck = np.ones(n)

    def at(self, bar, step):
        """Seconds of a sixteenth; off-beat sixteenths come late by the swing."""
        return (bar * 4 + step / 4 + (self.swing / 4 if step % 2 == 1 else 0.0)) * self.beat

    def add(self, layer, x, bar, step, gain=1.0, pan=0.0, send=0.2, loose=0.004):
        t = self.at(bar, step) + rng.uniform(-loose, loose)
        gain *= rng.uniform(0.92, 1.06)
        place(self.dry[layer], x, t, gain, pan)
        if send:
            place(self.wet[layer], x, t, gain * send, pan)

    def hits(self, name, bar, pattern, gain, pan=0.0, send=0.08):
        """A bar as 16 characters: '.' is silence, 1 to 9 the strength."""
        for i, c in enumerate(pattern.replace(" ", "")):
            if c != ".":
                self.add("drums", KIT[name][(i + bar) % 3], bar, i, gain * int(c) / 9, pan, send, 0.002)
                if name == "kick":
                    k = int(self.at(bar, i) * RATE)
                    j = (k + np.arange(int(0.28 * RATE))) % self.duck.size
                    self.duck[j] = np.minimum(self.duck[j], 1 - 0.32 * int(c) / 9 * np.exp(-np.arange(j.size) / RATE / 0.09))

    def tune(self, instrument, first_bar, text, gain, pan=0.0, send=0.35, octave=1.0, layer="lead"):
        """Bars of eighth notes separated by '|': a note name starts a note, '-' holds it, '.' is a rest."""
        cells = [(b, i, c) for b, bar in enumerate(text.split("|")) for i, c in enumerate(bar.split())]
        for n, (b, i, c) in enumerate(cells):
            if c in "-.":
                continue
            hold = 1
            while n + hold < len(cells) and cells[n + hold][2] == "-":
                hold += 1
            v = (0.95 if i % 4 == 0 else 0.8) * rng.choice([0.95, 1.0])
            self.add(layer, instrument(hz(c) * octave, round(hold * self.beat / 2 * 0.94, 3), round(v, 2)), first_bar + b, i * 2, gain, pan, send)

    def finish(self, folder, name, space, echo=0.0):
        """Mixes the layers, balances them as one piece and writes each to its own file."""
        out = {}
        t = np.arange(self.duck.size) / self.duck.size * 2 * np.pi
        for layer, x in self.dry.items():
            x = x.copy()
            if echo and layer == "lead":  # dotted-eighth echo from side to side
                for i in range(1, 4):
                    x += np.roll(self.dry[layer][::-1] if i % 2 else self.dry[layer], int(0.75 * i * self.beat * RATE), axis=1) * echo ** i
            x = x + reverb(self.wet[layer], space, 2.2, loop=True) - self.wet[layer]
            if layer == "base":
                drift = 0.07 * np.sin(t * self.bars * 2)
                x *= self.duck * np.stack([1 + drift, 1 - drift])
            out[layer] = band_loop(x, 32)
        out = {k: x / x.std() * 10 ** (LEVELS[k] / 20) for k, x in out.items()}
        print(f"{name}: {self.length:.1f} s, peak of the full mix {np.abs(sum(out.values())).max():.2f}")
        for layer, x in out.items():
            save(Path(folder) / f"{name}_{layer}.ogg", np.tanh(x * 1.1) / 1.1, None, loop=True, quality=2.5)


def golden_hour(folder):
    """Menu: warm and lazy, F major."""
    s = Song(84, 24, 0.22)
    voices = {"Bbmaj9": "Bb2 A3 C4 D4 F4", "Am7": "A2 G3 A3 C4 E4", "Gm9": "G2 F3 A3 Bb3 D4", "C13": "C3 E3 A3 Bb3 D4", "Fmaj9": "F2 E3 G3 A3 C4",
              "Dm9": "D3 F3 A3 C4 E4", "D7b9": "D3 F#3 A3 C4 Eb4", "C9sus": "C3 F3 G3 Bb3 D4"}
    a = ["Bbmaj9", "Am7", "Gm9", "C13", "Fmaj9", "Dm9", "Gm9", "C9sus"]
    b = ["Bbmaj9", "C13", "Am7", "Dm9", "Gm9", "C13", "Fmaj9", "Fmaj9 D7b9"]
    for bar, chord in enumerate(a + b + a):
        parts = chord.split()
        for half in range(2):
            root, *top = [hz(n) for n in voices[parts[half % len(parts)]].split()]
            low = root / 2 if root > 100 else root
            if half == 0 or len(parts) > 1:
                for i, f in enumerate(top):
                    s.add("base", pad(f, 3.6 * s.beat / len(parts), 0.5), bar, half * 8, 0.5, (-0.6, 0.6, -0.3, 0.3)[i], 0.3)
            for step, long, v in ([(0, 1.4, 0.8), (6, 1.3, 0.5)] if half == 0 else [(4, 0.4, 0.42), (6, 1.2, 0.55)] if bar % 2 else [(3, 1.6, 0.52)]):
                for i, f in enumerate(top):
                    s.add("base", rhodes(f, round(long * s.beat, 3), v), bar, half * 8 + step + i * 0.06, 0.42, (-0.35, 0.35, -0.15, 0.15)[i], 0.25)
            if half == 0:
                s.add("base", bass(low, round(1.35 * s.beat, 3), 0.9), bar, 0, 0.62, 0, 0.0)
                s.add("base", bass(low, round(0.5 * s.beat, 3), 0.6), bar, 6, 0.5, 0, 0.0)
            else:
                s.add("base", bass(low * (1.5 if bar % 2 else 1), round(0.9 * s.beat, 3), 0.8), bar, 10, 0.55, 0, 0.0)
                if bar % 4 == 3:
                    s.add("base", bass(low * 2, round(0.4 * s.beat, 3), 0.6), bar, 14, 0.45, 0, 0.0)
        s.hits("kick", bar, "9..... 5. ..8..... " if bar % 2 == 0 else "9....... ..8..4..", 0.85)
        s.hits("snare" if bar >= 8 else "rim", bar, "....7... ....7...", 0.5, 0.08, 0.3)
        s.hits("hat", bar, "6.3.6.35 6.3.6.4.", 0.16, 0.35)
        s.hits("shaker", bar, "3232 3232 3232 3243", 0.13, -0.45)
        if bar % 8 == 7:
            s.hits("snare", bar, "........ .....2.4", 0.4, 0.1, 0.3)
            s.hits("open", bar, "........ ......5.", 0.14, 0.35)
    tune = """. . D5 - C5 - A4 - | C5 - - - . . G4 A4 | Bb4 - - A4 G4 - D4 - | E4 - - - . . . . | . . A4 - C5 - E5 - | D5 - - - C5 - A4 - | G4 - A4 - Bb4 - D5 - | C5 - - - - - . .
        | F5 - - D5 - - C5 - | E5 - - C5 - - Bb4 - | C5 - - - A4 - G4 - | A4 - - - - - . . | Bb4 - C5 - D5 - F5 - | E5 - - D5 C5 - - - | A4 - - - - - - - | . . . . C5 - D5 -
        | F5 - D5 - C5 - A4 - | C5 - - - . . E5 - | D5 - Bb4 - A4 - G4 - | E4 - G4 - A4 - Bb4 - | A4 - - - . . C5 - | E5 - - D5 - - C5 - | Bb4 - - - A4 - G4 - | F4 - - - G4 - - -"""
    s.tune(kalimba, 0, tune, 0.40, 0.12, 0.4)
    s.tune(flute, 8, "|".join(tune.split("|")[8:16]), 0.20, -0.2, 0.5)
    s.tune(guitar, 16, "|".join(tune.split("|")[16:]), 0.30, -0.3, 0.3, 0.5)
    s.finish(folder, "golden_hour", room(2.2, 220, 4800), 0.3)


def boardwalk(folder):
    """Daytime in the city: light on its feet, D major."""
    s = Song(104, 32, 0.08)
    voices = {"Gmaj9": "G2 F#3 A3 B3 D4", "A6": "A2 E3 F#3 B3 C#4", "F#m7": "F#2 E3 F#3 A3 C#4", "Bm9": "B2 D3 F#3 A3 C#4", "Em9": "E2 D3 F#3 G3 B3", "A9sus": "A2 D3 E3 G3 B3"}
    one, two = ["Gmaj9", "A6", "F#m7", "Bm9"], ["Em9", "F#m7", "Gmaj9", "A9sus"]
    order = [c for c in one + two + one + two for _ in range(2)]
    for bar, chord in enumerate(order):
        root, *top = [hz(n) for n in voices[chord].split()]
        low = root if root < 85 else root / 2
        if bar % 2 == 0:
            for i, f in enumerate(top):
                s.add("base", pad(f, 7.6 * s.beat, 0.5, 1100), bar, 0, 0.42, (-0.7, 0.7, -0.4, 0.4)[i], 0.3)
        for n, step in enumerate((0, 3, 6, 8, 11, 14) if bar % 2 == 0 else (0, 3, 6, 10, 12, 15)):  # nylon guitar turning around the chord
            f = top[(n * 2 + bar) % 4] * (2 if n % 3 == 2 else 1)
            s.add("base", guitar(f, round(0.55 * s.beat, 3), 0.8 if step % 4 == 0 else 0.6), bar, step, 0.36, 0.45 if n % 2 else 0.2, 0.25)
        for step in (4, 12) if bar % 2 else (4, 10):
            for i, f in enumerate(top):
                s.add("base", rhodes(f, round(0.32 * s.beat, 3), 0.55), bar, step + i * 0.05, 0.30, -0.35, 0.25)
        for step, long, k in ((0, 0.7, 1), (6, 0.45, 1), (8, 0.6, 1.5), (14, 0.4, 2 if bar % 2 else 1)):
            s.add("base", bass(low * k, round(long * s.beat, 3), 0.85 if step == 0 else 0.7), bar, step, 0.58, 0, 0.0)
        s.hits("kick", bar, "9...7... 9...7..." if bar % 8 != 7 else "9...7... 9..6....", 0.8)
        s.hits("clap", bar, "....6... ....6...", 0.32, -0.1, 0.35)
        s.hits("rim", bar, "5..5..5. ..5.5..." if bar % 2 == 0 else "..5.5... 5..5..5.", 0.26, 0.3, 0.25)
        s.hits("shaker", bar, "5264 5264 5264 5264", 0.18, -0.5)
        s.hits("open", bar, "..5...5. ..5...5.", 0.13, 0.4)
        s.hits("conga", bar, "...4..6. ..4..6.." if bar % 2 == 0 else "..5..4.6 ...4.6.6", 0.42, 0.5, 0.2)
        s.hits("tumba", bar, "........ 6....... ", 0.46, 0.35, 0.2)
    one = "B4 . D5 . . F#5 - . | E5 . D5 . B4 - . . | C#5 . E5 . . F#5 - . | E5 - . C#5 . B4 - . | A4 . C#5 . . E5 - . | F#5 . E5 . C#5 - . . | D5 - - C#5 . A4 - . | B4 - - - . . . ."
    two = "G4 . B4 . D5 . F#5 . | E5 - - - . . . . | A4 . C#5 . E5 . A5 . | F#5 - - - . . . . | B5 - A5 - F#5 - D5 - | E5 - - F#5 - - D5 - | E5 - - - . B4 D5 E5 | A4 - - - . . . ."
    long = "F#5 - - - - - - - | - - D5 - B4 - - - | E5 - - - - - - - | - - C#5 - E5 - - - | A5 - - - - - - - | - - F#5 - E5 - C#5 - | D5 - - - - - - - | - - C#5 - B4 - - -"
    s.tune(mallet, 0, one, 0.40, 0.15, 0.35)
    s.tune(mallet, 8, two, 0.40, 0.15, 0.35)
    s.tune(flute, 16, long, 0.27, -0.15, 0.5)
    s.tune(mallet, 16, one, 0.17, 0.4, 0.35)
    s.tune(mallet, 24, two, 0.36, 0.2, 0.35)
    s.tune(flute, 24, two, 0.20, -0.25, 0.5)
    s.finish(folder, "boardwalk", room(1.6, 260, 5600), 0.26)


def harbour_lights(folder):
    """Sunset and night: wide and unhurried, A minor."""
    s = Song(90, 24, 0.12)
    voices = {"Fmaj9": "F2 E3 G3 A3 C4", "G6": "G2 D3 E3 G3 B3", "Em7": "E2 D3 G3 B3 E4", "Am9": "A2 G3 B3 C4 E4", "Cmaj9": "C3 E3 G3 B3 D4", "Dm9": "D3 F3 A3 C4 E4"}
    a, b = ["Fmaj9", "G6", "Em7", "Am9", "Fmaj9", "G6", "Cmaj9", "Cmaj9"], ["Dm9", "Em7", "Fmaj9", "G6", "Dm9", "Em7", "Fmaj9", "G6"]
    for bar, chord in enumerate(a + b + a):
        root, *top = [hz(n) for n in voices[chord].split()]
        low = root / 2 if root > 90 else root
        for i, f in enumerate(top):
            s.add("base", pad(f, 3.8 * s.beat, 0.6, 1250), bar, 0, 0.6, (-0.8, 0.8, -0.45, 0.45)[i], 0.4)
            s.add("base", rhodes(f, round(2.2 * s.beat, 3), 0.55), bar, i * 0.35, 0.34, (-0.3, 0.3, -0.1, 0.1)[i], 0.35)
        for n, step in enumerate(range(0, 16, 2) if bar >= 8 else (2, 4, 6, 10, 12, 14)):  # slow kalimba figure
            s.add("base", kalimba(top[(0, 2, 1, 3, 2, 3, 1, 2)[n % 8]] * 2, 0.4, 0.6), bar, step, 0.20, 0.55 if n % 2 else -0.55, 0.5)
        s.add("base", bass(low, round(2.6 * s.beat, 3), 0.9), bar, 0, 0.62, 0, 0.0)
        s.add("base", bass(low * (1 if bar % 2 else 1.5), round(0.8 * s.beat, 3), 0.65), bar, 11, 0.5, 0, 0.0)
        s.hits("kick", bar, "9......4 ..6....." if bar % 2 == 0 else "9....... ..6..5..", 0.85)
        s.hits("clap", bar, "........ 8.......", 0.42, 0.0, 0.5)
        s.hits("rim", bar, "...4.... ......3." if bar % 2 else "......4. ........", 0.24, -0.4, 0.4)
        s.hits("hat", bar, "5.4.5.44 5.4.5.4." if bar % 4 != 3 else "5.4.5.44 5.445444", 0.17, 0.35)
        s.hits("shaker", bar, "..4...4. ..4...4.", 0.16, -0.5)
        if bar % 8 == 7:
            s.hits("tumba", bar, "........ ...4.546", 0.4, 0.4, 0.3)
    first = "C5 - - - E5 - - - | D5 - - B4 - - G4 - | B4 - - - D5 - - - | C5 - - A4 - - - - | C5 - - - E5 - G5 - | D5 - - - B4 - D5 - | E5 - - - - - - - | - - D5 - C5 - G4 -"
    second = "A4 - C5 - F5 - E5 - | D5 - - - B4 - - - | A4 - C5 - E5 - G5 - | G5 - - E5 D5 - - - | F5 - - E5 - - C5 - | D5 - - B4 - - G4 - | A4 - - - C5 - - - | B4 - - - D5 - - -"
    s.tune(flute, 0, first, 0.27, 0.0, 0.6)
    s.tune(flute, 8, second, 0.27, 0.0, 0.6)
    s.tune(flute, 16, first, 0.27, 0.0, 0.6)
    s.tune(guitar, 8, second, 0.26, 0.35, 0.4, 0.5)
    s.tune(mallet, 16, first, 0.26, -0.3, 0.45)
    s.finish(folder, "harbour_lights", room(2.6, 220, 4600), 0.34)


if __name__ == "__main__":
    songs = {f.__name__: f for f in (golden_hour, boardwalk, harbour_lights)}
    for name in sys.argv[2:] or songs:
        songs[name](Path(sys.argv[1]) / "assets/audio/music")
