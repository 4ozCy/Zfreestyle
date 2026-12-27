"""Effects and the people in the stand: python tools/build_sounds.py <project dir> [<dir with the recordings>].
Files ending in _1, _2 ... are variations of one sound. Everything is computed except the crowd, which is cut from recordings that
their makers gave away (CC0) on freesound.org: 268932.mp3 (icmusic), 829455.mp3 (itmightgetloud), 264499.mp3 (noah0189), 324897.mp3.
"""
import subprocess
import sys
from pathlib import Path

import numpy as np

from dsp import RATE, band, band_loop, burst, clock, decay, drop, mix, near, noise, periodic, place, reverb, ring, rng, room, save, unit

D, E, G, A = 587.33, 659.26, 783.99, 880.0  # the signals use notes all three songs share
SMALL, HALL = room(0.9), room(2.0, 220, 6500)


# --- ball ---------------------------------------------------------------------------------------
def touch(pitch, length, snap, low, high, skin=0.2):
    """Ball against a body part: a thud, a slap, and the hollow ring of the ball."""
    s, k = max(0.16, length * 5), near(1.0, 0.07)
    return mix((drop(s, pitch * 2.1 * k, pitch * k, 0.014) * decay(s, length), 0, 1.0),
               (burst(s, low, high, near(0.009, 0.2)), 0, snap),
               (ring(s, (455 * k, 1.0, 0.026), (735 * k, 0.6, 0.02), (1190 * k, 0.35, 0.012)), 0.001, skin))


def bounce(pitch, length, click, extra=None, skin=0.3):
    s, k = 0.3, near(1.0, 0.05)
    parts = [(drop(s, pitch * 1.8 * k, pitch * k, 0.012) * decay(s, length), 0, 1.0),
             (burst(s, 900, 6000, 0.005), 0, click),
             (ring(s, (410 * k, 1.0, 0.045), (655 * k, 0.7, 0.034), (980 * k, 0.45, 0.022), (1420 * k, 0.25, 0.014)), 0, skin)]
    return mix(*parts, *(extra or []))


def grains(seconds, low, high, tau, density, attack=0.004):
    """Loose material: noise broken into many small grains."""
    n = noise(seconds)
    sparse = np.repeat(rng.random(n.size // 40 + 1) < density, 40)[:n.size]
    return unit(band(n * (0.25 + sparse), low, high)) * decay(seconds, tau, attack)


def swish(seconds, low, high, peak=0.45, sharp=2.0):
    """Air or fabric: a noise band that opens and closes."""
    t = np.linspace(0, 1, int(seconds * RATE))
    shape = np.where(t < peak, t / peak, (1 - t) / (1 - peak)) ** sharp
    x = noise(seconds)
    return unit(band(x, low, (low + high) / 2, 1) * (1 - shape) + band(x, low * 1.5, high, 1) * shape) * shape


BOARD = lambda k: ring(0.3, (118 * k, 1.0, 0.07), (187 * k, 0.7, 0.055), (298 * k, 0.4, 0.035), (522 * k, 0.2, 0.02))


# --- feet ---------------------------------------------------------------------------------------
def step():
    """Heel, then the sole and toe a moment later."""
    k, roll = near(1.0, 0.08), rng.uniform(0.055, 0.085)
    return mix((drop(0.2, 150 * k, 78 * k, 0.012) * decay(0.2, 0.022), 0, 0.75), (burst(0.2, 1300, 6500, 0.006), 0, 0.42),
               (burst(0.2, 700, 3800, 0.028, 0.012), roll, 0.26), (drop(0.1, 120 * k, 70 * k, 0.01) * decay(0.1, 0.016), roll, 0.28))


def squeak():
    """A rubber sole that sticks and slips."""
    s = rng.uniform(0.05, 0.12)
    u = np.linspace(0, 1, int(s * RATE))
    f = near(1250, 0.25) * (1 + rng.uniform(-0.12, 0.22) * u + 0.02 * band(noise(s), None, 400) * 4)
    phase = 2 * np.pi * np.cumsum(f) / RATE
    x = sum(np.sin(phase * n) * g for n, g in ((1, 1.0), (2, 0.7), (3, 0.45), (4, 0.3)))
    return mix((x * np.sin(np.pi * u ** 0.6) ** 0.8, 0, 0.8), (burst(s, 1500, 7000, 0.02), 0, 0.15))


# --- signals ------------------------------------------------------------------------------------
def bell(f, length=0.45, bright=1.0):
    """Between a kalimba and a glass bell."""
    return ring(length * 5, (f, 1.0, length), (f * 2.004, 0.34 * bright, length * 0.6), (f * 3.01, 0.16 * bright, length * 0.36), (f * 5.43, 0.10 * bright, length * 0.12), (f * 8.9, 0.05 * bright, 0.02))


def run(notes, gap, length=0.4, rise=0.0, bright=1.0):
    return mix(*[(bell(f, length, bright), i * gap, 0.7 + rise * i) for i, f in enumerate(notes)])


def soft_chord(notes, seconds, bright=1500.0, attack=0.02, tau=0.7):
    t = clock(seconds)
    x = sum(2 * ((f * d * t + rng.random()) % 1) - 1 for f in notes for d in (0.997, 1.0, 1.0035))
    return unit(band(x, 120, bright)) * decay(seconds, tau, attack)


def clap(seconds=0.2, k=1.0):
    x = burst(seconds, 900 * k, 3400 * k, 0.03)
    for lag in (0.009, 0.019):
        x += np.roll(burst(seconds, 900 * k, 3400 * k, 0.006), int(lag * RATE)) * 0.7
    return x


def fanfare(chords, gap, end):
    parts = []
    for i, notes in enumerate(chords):
        last = i == len(chords) - 1
        s = end if last else gap * 0.95
        parts += [(soft_chord(notes, s, 2600, 0.008, 0.9 if last else 0.22), i * gap, 0.5), (drop(0.4, 130, notes[0] / 4, 0.03) * decay(0.4, 0.14), i * gap, 0.6), (clap(), i * gap, 0.28)]
        parts += [(bell(f * 2, 0.7 if last else 0.25), i * gap + j * 0.035, 0.32) for j, f in enumerate(notes)]
    return reverb(mix(*parts), HALL, 0.35)


def rolling(low, high, hiss, s=2.0):
    x = periodic(s, lambda f: (f > low) / (1 + (f / high) ** 2) + hiss * (f > 1200) / (1 + (f / 4000) ** 4), 1)[0]
    turn = 2 * np.pi * clock(s) * 5  # five turns of the ball per loop, its panels tick over the ground
    return x * (1 + 0.28 * np.sin(turn) + 0.16 * np.sin(turn * 3 + 1))


# --- the crowd ------------------------------------------------------------------------------------
def crowd(source, out):
    def cut(number, start, end, fade_in=0.02, fade_out=0.6):
        raw = subprocess.run(["ffmpeg", "-v", "error", "-ss", str(start), "-t", str(end - start), "-i", f"{source}/{number}.mp3", "-ac", "2", "-ar", str(RATE), "-f", "f32le", "-"],
                             capture_output=True, check=True).stdout
        x = band(np.frombuffer(raw, "<f4").reshape(-1, 2).T.astype(float), 90)
        for n, edge in ((int(fade_in * RATE), slice(None)), (int(fade_out * RATE), slice(None, None, -1))):
            x[:, edge][:, :n] *= np.sin(np.linspace(0, np.pi / 2, n)) ** 2
        return x / np.sqrt((x ** 2).mean())

    def many(x):
        """The few people of a small recording, three times over and further away."""
        n = x.shape[1]
        parts = [(x, 0, 1.0)] + [(np.stack([np.interp(np.arange(int(n * k)) / k, np.arange(n), side) for side in x[::flip]]), at, 0.8) for k, at, flip in ((1.05, 0.05, -1), (0.94, 0.09, 1))]
        whole = np.zeros((2, max(int(at * RATE) + y.shape[1] for y, at, _ in parts)))
        for y, at, gain in parts:
            whole[:, int(at * RATE):int(at * RATE) + y.shape[1]] += y * gain
        return reverb(whole, HALL, 0.7)

    fx = out / "effects"
    for i, (start, end) in enumerate(((15.13, 23.5), (37.95, 46.0))):
        save(fx / f"roar_{i + 1}.ogg", cut(829455, start, end, 0.02, 5.0), 0.8, quality=3)
    for i, (start, end) in enumerate(((125.8, 129.6), (176.0, 180.2))):
        save(fx / f"applause_{i + 1}.ogg", cut(268932, start, end, 0.12, 1.8), 0.75, quality=3)
    for i, (start, end) in enumerate(((6.03, 7.6), (2.2, 4.2), (11.29, 13.0))):
        save(fx / f"ooh_{i + 1}.ogg", many(cut(264499, start, end, 0.03, 0.3)), 0.75, quality=3)
    for i, (start, end) in enumerate(((11.54, 13.8), (7.28, 9.7))):
        save(fx / f"groan_{i + 1}.ogg", many(cut(324897, start, end, 0.05, 0.5)), 0.7, quality=3)
    over = 4 * RATE  # the end flows over into the start
    x = cut(268932, 70.0, 121.0, 0.0001, 0.0001)
    k = np.linspace(0, np.pi / 2, over)
    x[:, :over] = x[:, :over] * np.sin(k) + x[:, -over:] * np.cos(k)
    save(out / "ambience/crowd.ogg", x[:, :-over], 0.7, loop=True, quality=3)


def main(root):
    out = Path(root) / "assets/audio"
    fx = out / "effects"

    def several(name, count, make, peak=0.8):
        for i in range(count):
            save(fx / f"{name}_{i + 1}.wav", make(), peak)

    several("kick_foot", 5, lambda: touch(138, 0.03, 0.55, 700, 4300, 0.3))
    several("kick_thigh", 3, lambda: touch(112, 0.042, 0.28, 260, 1300, 0.2))
    several("kick_chest", 3, lambda: touch(92, 0.055, 0.26, 220, 950, 0.14))
    several("kick_head", 3, lambda: touch(196, 0.026, 0.4, 520, 2700, 0.45))
    several("kick_sole", 3, lambda: touch(150, 0.02, 0.35, 500, 2600, 0.18))
    several("strike", 3, lambda: mix((touch(78, 0.075, 1.0, 400, 6500, 0.4), 0, 1.0), (swish(0.4, 300, 2600, 0.2), 0.02, 0.16)))
    several("bounce_floor", 4, lambda: bounce(152, 0.04, 0.36, None, 0.4))
    several("bounce_net", 3, lambda: bounce(116, 0.042, 0.06, [(grains(0.3, 900, 6000, 0.035, 0.3), 0, 0.4)], 0.2))
    several("bounce_board", 3, lambda: bounce(136, 0.045, 0.24, [(BOARD(near(1.0)), 0, 0.75)], 0.22))
    several("step", 5, step)
    several("squeak", 5, squeak)
    several("cloth", 4, lambda: swish(near(0.2, 0.2), 700, near(4600, 0.2)))
    several("land", 2, lambda: mix((drop(0.3, 120, 52, 0.02) * decay(0.3, 0.055), 0, 1.0), (burst(0.2, 500, 3000, 0.02), 0, 0.3), (swish(0.2, 700, 3500), 0.03, 0.12)))
    save(fx / "roll.wav", rolling(70, 330, 0.05), 0.6, loop=True)

    save(fx / "hover.wav", ring(0.06, (2093, 1.0, 0.007), (3140, 0.4, 0.004)), 0.5)
    save(fx / "click.wav", mix((ring(0.12, (D, 1.0, 0.03), (D * 2.7, 0.5, 0.012), (D * 5.4, 0.25, 0.005)), 0, 1.0), (burst(0.02, 1500, 7000, 0.003), 0, 0.3)), 0.6)
    save(fx / "back.wav", mix((ring(0.14, (A / 2, 1.0, 0.035), (A * 1.35, 0.45, 0.012), (A * 2.7, 0.2, 0.005)), 0, 1.0), (burst(0.02, 1000, 5000, 0.003), 0, 0.25)), 0.6)
    save(fx / "open.wav", mix((swish(0.32, 500, 4200, 0.35), 0, 0.5), (bell(D, 0.12, 0.5), 0.05, 0.28), (bell(A, 0.14, 0.5), 0.1, 0.24)), 0.5)
    save(fx / "notice.wav", mix((bell(A, 0.14, 0.4), 0, 0.8), (bell(E, 0.18, 0.4), 0.09, 0.8)), 0.55)
    save(fx / "note.wav", ring(0.6, (D / 2, 1.0, 0.13), (D, 0.55, 0.07), (D * 2, 0.10, 0.03), (D * 5.4 / 2, 0.05, 0.012)), 0.6)  # a wooden bar, tuned: one for every clean touch
    save(fx / "tick.wav", ring(0.1, (1175, 1.0, 0.02), (1960, 0.4, 0.011), (3300, 0.15, 0.005)), 0.7)
    save(fx / "trick_good.wav", bell(D, 0.16, 0.7), 0.6)
    save(fx / "trick_great.wav", run([D, A], 0.055, 0.2, 0.1, 0.8), 0.65)
    save(fx / "trick_perfect.wav", run([D, A, D * 2], 0.045, 0.3, 0.1), 0.7)
    save(fx / "miss.wav", mix((ring(0.3, (196, 1.0, 0.06), (392, 0.3, 0.03)), 0, 1.0), (ring(0.3, (165, 1.0, 0.07), (330, 0.3, 0.03)), 0.08, 0.9)), 0.6)
    save(fx / "drop.wav", band(run([A / 2, E / 2, D / 2], 0.09, 0.22, 0.0, 0.3), None, 1400), 0.6)
    several("whoosh", 2, lambda: swish(0.36, 350, 3400, 0.35), 0.6)

    stings = {
        "bank": reverb(mix((run([D / 2, A / 2, D, E, A], 0.03, 0.5, 0.04), 0, 0.6), (soft_chord([D / 2, A / 2, D], 1.0, 1800, 0.01, 0.35), 0, 0.3)), HALL, 0.3),
        "milestone": reverb(mix((swish(0.45, 500, 6500, 0.9, 1.5), 0, 0.22), (run([D, A, D * 2, E * 2, A * 2], 0.06, 0.4, 0.06), 0.3, 0.6), (drop(0.6, 150, 55, 0.05) * decay(0.6, 0.16), 0.3, 0.7)), HALL, 0.35),
        "gate": reverb(mix((bell(A, 0.35), 0, 0.8), (bell(D * 2, 0.35), 0.03, 0.4), (swish(0.25, 600, 4500, 0.3), 0, 0.25)), SMALL, 0.35),
        "start": reverb(mix((swish(0.7, 300, 5000, 0.92, 1.8), 0, 0.4), (drop(0.6, 160, 50, 0.04) * decay(0.6, 0.18), 0.66, 1.0), (soft_chord([D / 2, A / 2, D, E], 1.0, 2400, 0.005, 0.3), 0.66, 0.45), (clap(), 0.66, 0.3)), HALL, 0.3),
        "stage": reverb(run([D, G, A, D * 2], 0.075, 0.45, 0.05), HALL, 0.35),
        "passed": fanfare([[293.66, 369.99, 440.0, E], [392.0, 493.88, D, A], [440.0, 554.37, E, 493.88 * 2], [D, 739.99, A, E * 2]], 0.26, 1.7),
        "tier": fanfare([[293.66, 369.99, 440.0], [329.63, 415.3, 493.88], [392.0, 493.88, D], [440.0, 554.37, E], [493.88, D, 739.99], [D, 739.99, A, E * 2]], 0.24, 2.4),
        "failed": reverb(band(mix((soft_chord([D / 2, A / 2, 349.23], 0.5, 900, 0.01, 0.25), 0, 0.7), (soft_chord([261.63, 392.0, 329.63], 0.5, 850, 0.01, 0.25), 0.26, 0.7), (soft_chord([233.08, 349.23, 293.66], 1.3, 800, 0.01, 0.5), 0.52, 0.8)), None, 1800), HALL, 0.35),
        "unlock": reverb(mix((run([D, G, A], 0.09, 0.3), 0, 0.6), (run([D * 2, A, E * 2], 0.02, 0.7), 0.3, 0.5)), HALL, 0.4),
    }
    for name, x in stings.items():
        save(fx / f"{name}.ogg", x, 0.75)
    clink = ring(0.3, (3730, 1.0, 0.05), (6110, 0.6, 0.035), (9240, 0.3, 0.018))
    save(fx / "coin.wav", mix((clink, 0, 1.0), (clink, 0.085, 0.45), (clink, 0.14, 0.2)), 0.5)


if __name__ == "__main__":
    main(sys.argv[1])
    if len(sys.argv) > 2:
        crowd(sys.argv[2], Path(sys.argv[1]) / "assets/audio")
