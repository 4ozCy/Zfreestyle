"""Effects and ambience: python tools/build_sounds.py <project dir>. Files ending in _1, _2 ... are variations of one sound."""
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
PLATE = lambda k: ring(0.7, (283 * k, 0.6, 0.16), (611 * k, 0.5, 0.2), (1137 * k, 0.35, 0.16), (1873 * k, 0.22, 0.11), (2741 * k, 0.12, 0.08), (3967 * k, 0.07, 0.05))


# --- feet ---------------------------------------------------------------------------------------
def step(kind):
    """Heel, then the sole and toe a moment later."""
    k, roll = near(1.0, 0.08), rng.uniform(0.055, 0.085)
    if kind == "concrete":
        return mix((drop(0.2, 150 * k, 78 * k, 0.012) * decay(0.2, 0.022), 0, 0.75), (burst(0.2, 1300, 6500, 0.006), 0, 0.42),
                   (burst(0.2, 700, 3800, 0.028, 0.012), roll, 0.26), (drop(0.1, 120 * k, 70 * k, 0.01) * decay(0.1, 0.016), roll, 0.28))
    if kind == "sand":
        return mix((grains(0.34, 350, 3600, 0.07, 0.25, 0.022), 0, 0.8), (grains(0.26, 700, 5200, 0.06, 0.16, 0.03), roll + 0.03, 0.5),
                   (drop(0.2, 96, 60, 0.02) * decay(0.2, 0.03, 0.006), 0.008, 0.4))
    if kind == "grass":
        return mix((grains(0.26, 1500, 8200, 0.045, 0.3, 0.012), 0, 0.45), (grains(0.2, 2200, 9000, 0.04, 0.2, 0.02), roll, 0.3),
                   (drop(0.2, 112 * k, 64 * k, 0.015) * decay(0.2, 0.03, 0.003), 0, 0.7))
    if kind == "wood":
        return mix((BOARD(k * 1.25), 0, 0.7), (burst(0.1, 1100, 5200, 0.005), 0, 0.3), (BOARD(k * 1.5), roll, 0.25), (burst(0.12, 700, 3000, 0.02, 0.01), roll, 0.14))
    return mix((PLATE(k * 0.8), 0, 0.3), (drop(0.2, 170 * k, 90 * k, 0.012) * decay(0.2, 0.03), 0, 0.7), (burst(0.1, 1500, 7000, 0.005), 0, 0.3))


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


def applause(seconds):
    """A few dozen people clapping, each in a rhythm of their own."""
    out = np.zeros((2, int((seconds + 0.5) * RATE)))
    for person in range(34):
        at, every, k = rng.uniform(0, 0.5), rng.uniform(0.17, 0.27), rng.uniform(0.6, 1.5)
        stop, near_by, side = seconds * rng.uniform(0.55, 1.0), rng.uniform(0.15, 1.0) ** 2, rng.uniform(-0.9, 0.9)
        one = clap(0.09, k)
        while at < stop:
            place(out, one, at, near_by * rng.uniform(0.6, 1.0) * min(1.0, (stop - at) / 0.8), side)
            at += every * rng.uniform(0.92, 1.08)
    return reverb(out, SMALL, 0.5)


def gull():
    """Falling cries with a raw edge."""
    parts, at = [], 0.0
    pitch = rng.uniform(880, 1050)
    for i in range(rng.integers(3, 6)):
        s = rng.uniform(0.24, 0.4)
        u = np.linspace(0, 1, int(s * RATE))
        f = pitch * (0.82 + 0.5 * np.sin(np.pi * np.minimum(u * 1.5, 1.0) ** 0.8) - 0.28 * u)
        phase = 2 * np.pi * np.cumsum(f) / RATE
        x = np.sin(phase + 0.9 * np.sin(phase * 2) + 0.35 * np.sin(phase * 0.5)) * np.sin(np.pi * u) ** 0.6 * (1 + 0.25 * band(noise(s), None, 90) * 6)
        parts.append((x, at, 1.0 - i * 0.12))
        at += s + rng.uniform(0.03, 0.12)
    return reverb(band(mix(*parts), 700, 5200), HALL, 0.6)


# --- ambience, every loop is seamless by construction ----------------------------------------------
def bumps(seconds, events):
    """Periodic envelope from (centre, rise, fall, height)."""
    t = clock(seconds)
    out = np.zeros(t.size)
    for at, rise, fade, height in events:
        d = (t - at + seconds / 2) % seconds - seconds / 2
        out += height * np.exp(-(d / np.where(d < 0, rise, fade)) ** 2)
    return out


def sea(s=30.0):
    waves = [(i * s / 4 + rng.uniform(-0.9, 0.9), rng.uniform(1.6, 2.4), rng.uniform(1.5, 2.2), rng.uniform(0.7, 1.0)) for i in range(4)]
    deep = periodic(s, lambda f: (f > 35) * f ** -0.9 / (1 + (f / 420) ** 2))
    foam = periodic(s, lambda f: (f > 500) * f ** -0.35 / (1 + (f / 5200) ** 3))
    out = np.empty_like(deep)
    for c, lag in enumerate((0.0, 0.35)):  # the water arrives along the beach, not all at once
        late = [(at + lag, r, f, h) for at, r, f, h in waves]
        hiss = [(at + lag + 1.7, 0.8, 2.1, h * 0.75) for at, r, f, h in waves]
        out[c] = deep[c] * (0.30 + bumps(s, late)) + foam[c] * (0.035 + 0.30 * bumps(s, hiss))
    return out


def city(s=36.0):
    out = periodic(s, lambda f: (f > 38) * f ** -1.05 / (1 + (f / 260) ** 2)) * 0.8 + periodic(s, lambda f: (f > 180) * f ** -0.8 / (1 + (f / 1100) ** 2)) * 0.16
    for i in range(6):  # cars a street or two away
        x = band(noise(9.0), near(160, 0.3), near(1300, 0.3), 1)
        t = np.linspace(-1, 1, x.size)
        x = unit(x) * np.exp(-(t / 0.36) ** 2)
        way = rng.choice([-1, 1])
        at = i * s / 6 + rng.uniform(0, 3)
        fade = (t * way + 1) / 2
        place(out, x * (1 - fade), at, 0.75, -0.7)
        place(out, x * fade, at, 0.75, 0.7)
    horn = unit(band(ring(0.5, (392, 1, 9), (494, 0.8, 9), (784, 0.4, 9), (988, 0.3, 9)), 300, 1500)) * np.hanning(int(0.5 * RATE)) ** 0.3
    place(out, reverb(horn, HALL, 1.6)[0], 21.0, 0.10, 0.6)
    return out


def birds(s=32.0):
    out = np.zeros((2, int(s * RATE)))
    for singer in range(5):
        pitch, side, far = rng.uniform(2700, 4800), rng.uniform(-0.9, 0.9), rng.uniform(0.25, 1.0)
        song = [(rng.uniform(0.86, 1.2), rng.uniform(-0.25, 0.35), rng.uniform(0.04, 0.1)) for _ in range(rng.integers(3, 7))]
        for repeat in range(rng.integers(3, 6)):
            at = rng.uniform(0, s)
            for k, slide, length in song:
                u = np.linspace(0, 1, int(length * RATE))
                phase = 2 * np.pi * np.cumsum(pitch * k * (1 + slide * u + 0.03 * np.sin(u * length * 2 * np.pi * 28))) / RATE
                place(out, np.sin(phase) * np.sin(np.pi * u) ** 1.2, at, far * rng.uniform(0.7, 1.0), side)
                at += length + rng.uniform(0.02, 0.06)
    return reverb(out, SMALL, 0.7, loop=True) + periodic(s, lambda f: (f > 300) * f ** -0.7 / (1 + (f / 2500) ** 2)) * 0.012


def night(s=24.0):
    out = periodic(s, lambda f: (f > 60) * f ** -1.0 / (1 + (f / 500) ** 2)) * 0.05
    for pitch, every, pulses, side, level in [(4350, 0.6, 3, -0.6, 0.5), (4720, 0.75, 4, 0.7, 0.35), (3980, 1.0, 2, 0.1, 0.22)]:
        chirp = mix(*[(np.sin(2 * np.pi * pitch * clock(0.016)) * np.hanning(int(0.016 * RATE)), i * 0.028, 1.0) for i in range(pulses)])
        for i in range(int(round(s / every))):
            if rng.random() < 0.93:
                place(out, chirp, i * every, level * rng.uniform(0.8, 1.0), side)
    return reverb(out, SMALL, 0.5, loop=True)


def crowd(s=24.0):
    """People talking far away: voices made of a buzz through moving vowels, never clear enough to be words."""
    vowels = [(700, 1200, 2500), (400, 2000, 2600), (320, 850, 2300), (550, 1750, 2500), (480, 1000, 2400)]
    out = np.zeros((2, int(s * RATE)))
    for voice in range(26):
        base, side, far = rng.choice([115, 125, 140, 200, 215, 235]) * rng.uniform(0.92, 1.08), rng.uniform(-0.95, 0.95), rng.uniform(0.3, 1.0)
        at = rng.uniform(0, s)
        for phrase in range(4):
            for syllable in range(rng.integers(4, 11)):
                length = rng.uniform(0.09, 0.22)
                u = np.linspace(0, 1, int(length * RATE))
                f0 = base * (1 + 0.18 * np.sin(phrase + syllable * 0.7) - 0.12 * u)
                buzz = 2 * ((np.cumsum(f0) / RATE) % 1) - 1 + 0.12 * rng.standard_normal(u.size)
                x = sum(band(buzz, f * 0.88, f * 1.12, 1) * g for f, g in zip(vowels[rng.integers(5)], (1.0, 0.5, 0.2)))
                place(out, x * np.sin(np.pi * u) ** 0.7, at, far * rng.uniform(0.5, 1.0), side)
                at += length * rng.uniform(0.9, 1.35)
            at += rng.uniform(0.6, 2.6)
    return band_loop(reverb(out, HALL, 1.4, loop=True), 160, 2600)


def fountain(s=8.0):
    out = periodic(s, lambda f: (f > 250) * f ** -0.45 / (1 + (f / 4200) ** 2), 1)[0] * 0.6
    out = np.stack([out, out])
    for i in range(1500):  # drops are tiny bubbles whose pitch rises
        f, length = rng.uniform(500, 2600), rng.uniform(0.008, 0.028)
        t = clock(length)
        place(out, np.sin(2 * np.pi * f * (t + 6 * t * t)) * np.exp(-t / length * 4), rng.uniform(0, s), rng.uniform(0.2, 1.4) * 0.8)
    return out[0]


def rolling(low, high, hiss, s=2.0):
    x = periodic(s, lambda f: (f > low) / (1 + (f / high) ** 2) + hiss * (f > 1200) / (1 + (f / 4000) ** 4), 1)[0]
    turn = 2 * np.pi * clock(s) * 5  # five turns of the ball per loop, its panels tick over the ground
    return x * (1 + 0.28 * np.sin(turn) + 0.16 * np.sin(turn * 3 + 1))


def main(root):
    out = Path(root) / "assets/audio"
    fx, amb = out / "effects", out / "ambience"

    def several(name, count, make, peak=0.8):
        for i in range(count):
            save(fx / f"{name}_{i + 1}.wav", make(), peak)

    several("kick_foot", 5, lambda: touch(138, 0.03, 0.55, 700, 4300, 0.3))
    several("kick_thigh", 3, lambda: touch(112, 0.042, 0.28, 260, 1300, 0.2))
    several("kick_chest", 3, lambda: touch(92, 0.055, 0.26, 220, 950, 0.14))
    several("kick_head", 3, lambda: touch(196, 0.026, 0.4, 520, 2700, 0.45))
    several("kick_sole", 3, lambda: touch(150, 0.02, 0.35, 500, 2600, 0.18))
    several("strike", 3, lambda: mix((touch(78, 0.075, 1.0, 400, 6500, 0.4), 0, 1.0), (swish(0.4, 300, 2600, 0.2), 0.02, 0.16)))
    several("bounce_concrete", 4, lambda: bounce(152, 0.04, 0.36, None, 0.4))
    several("bounce_sand", 3, lambda: bounce(98, 0.036, 0.02, [(grains(0.3, 300, 2600, 0.05, 0.3), 0, 0.7)], 0.08))
    several("bounce_grass", 3, lambda: bounce(116, 0.042, 0.06, [(grains(0.3, 900, 6000, 0.035, 0.3), 0, 0.4)], 0.2))
    several("bounce_wood", 3, lambda: bounce(136, 0.045, 0.24, [(BOARD(near(1.0)), 0, 0.75)], 0.22))
    several("bounce_metal", 3, lambda: bounce(150, 0.036, 0.35, [(PLATE(near(1.0)), 0, 0.55)], 0.2))
    several("splash", 2, lambda: mix((grains(0.7, 400, 6500, 0.16, 0.4, 0.01), 0, 0.8), (drop(0.3, 220, 70, 0.05) * decay(0.3, 0.08), 0, 0.7)))
    for kind, count in (("concrete", 5), ("sand", 4), ("grass", 4), ("wood", 4), ("metal", 3)):
        several(f"step_{kind}", count, lambda: step(kind))
    several("cloth", 4, lambda: swish(near(0.2, 0.2), 700, near(4600, 0.2)))
    several("land", 2, lambda: mix((drop(0.3, 120, 52, 0.02) * decay(0.3, 0.055), 0, 1.0), (burst(0.2, 500, 3000, 0.02), 0, 0.3), (swish(0.2, 700, 3500), 0.03, 0.12)))
    save(fx / "roll_hard.wav", rolling(70, 330, 0.05), 0.6, loop=True)
    save(fx / "roll_soft.wav", rolling(55, 190, 0.10), 0.6, loop=True)

    save(fx / "hover.wav", ring(0.06, (2093, 1.0, 0.007), (3140, 0.4, 0.004)), 0.5)
    save(fx / "click.wav", mix((ring(0.12, (D, 1.0, 0.03), (D * 2.7, 0.5, 0.012), (D * 5.4, 0.25, 0.005)), 0, 1.0), (burst(0.02, 1500, 7000, 0.003), 0, 0.3)), 0.6)
    save(fx / "back.wav", mix((ring(0.14, (A / 2, 1.0, 0.035), (A * 1.35, 0.45, 0.012), (A * 2.7, 0.2, 0.005)), 0, 1.0), (burst(0.02, 1000, 5000, 0.003), 0, 0.25)), 0.6)
    save(fx / "open.wav", mix((swish(0.32, 500, 4200, 0.35), 0, 0.5), (bell(D, 0.12, 0.5), 0.05, 0.28), (bell(A, 0.14, 0.5), 0.1, 0.24)), 0.5)
    save(fx / "notice.wav", mix((bell(A, 0.14, 0.4), 0, 0.8), (bell(E, 0.18, 0.4), 0.09, 0.8)), 0.55)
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
        "pickup": reverb(mix((run([A, D * 2, E * 2, A * 2], 0.05, 0.4, 0.03), 0, 0.7), (band(noise(0.6), 6000, 12000) * decay(0.6, 0.12, 0.05), 0.12, 0.04)), HALL, 0.4),
        "found": reverb(mix((soft_chord([D / 2, A / 2, D, E], 2.2, 1500, 0.5, 1.2), 0, 0.5), (run([D, A, E * 2], 0.16, 0.7), 0.35, 0.4)), HALL, 0.5),
        "unlock": reverb(mix((run([D, G, A], 0.09, 0.3), 0, 0.6), (run([D * 2, A, E * 2], 0.02, 0.7), 0.3, 0.5)), HALL, 0.4),
        "applause": applause(3.0),
    }
    for name, x in stings.items():
        save(fx / f"{name}.ogg", x, 0.75)
    for i in range(3):
        save(amb / f"gull_{i + 1}.ogg", gull()[0], 0.6, quality=3)
    for name, make in {"sea": sea, "city": city, "birds": birds, "night": night, "crowd": crowd, "fountain": fountain}.items():
        x = make()
        save(amb / f"{name}.ogg", x / np.abs(x).max() * 0.7, None, loop=True, quality=3)
    clink = ring(0.3, (3730, 1.0, 0.05), (6110, 0.6, 0.035), (9240, 0.3, 0.018))
    save(fx / "coin.wav", mix((clink, 0, 1.0), (clink, 0.085, 0.45), (clink, 0.14, 0.2)), 0.5)


if __name__ == "__main__":
    main(sys.argv[1])
