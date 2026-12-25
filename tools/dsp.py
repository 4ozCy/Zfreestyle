"""Synthesis toolbox behind build_sounds.py and build_music.py. Every sound in the game is computed, none is recorded."""
import subprocess
import wave
from pathlib import Path

import numpy as np
from scipy.signal import butter, lfilter, sosfilt

RATE = 44100
rng = np.random.default_rng(7)


def clock(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def noise(seconds):
    return rng.standard_normal(int(seconds * RATE))


def near(x, spread=0.05):
    return x * np.exp(rng.uniform(-spread, spread))


def band(x, low=None, high=None, order=2):
    edges, kind = ([low, high], "band") if low and high else (low, "high") if low else (high, "low")
    return sosfilt(butter(order, edges, kind, fs=RATE, output="sos"), x)


def band_loop(x, low=None, high=None, order=1):
    """Filters a loop as if it had been playing before, so its seam stays silent."""
    return band(np.concatenate([x, x], axis=-1), low, high, order)[..., x.shape[-1]:]


def decay(seconds, tau, attack=0.0008):
    t = clock(seconds)
    return np.exp(-t / tau) * np.minimum(t / attack, 1.0)


def unit(x):
    return x / max(np.abs(x).max(), 1e-9)


def drop(seconds, start, end, tau):
    """A sine falling from one pitch to another: the body of a thud."""
    t = clock(seconds)
    return np.sin(2 * np.pi * (end * t + (start - end) * tau * (1 - np.exp(-t / tau))))


def ring(seconds, *partials):
    """A struck object: partials of (frequency, level, decay time)."""
    t = clock(seconds)
    ends = np.minimum(t / 0.0006, 1.0) * np.clip((seconds - t) / (seconds * 0.3), 0.0, 1.0)
    return sum(a * np.sin(2 * np.pi * f * t) * np.exp(-t / d) for f, a, d in partials if f < RATE * 0.45) * ends


def burst(seconds, low, high, tau, attack=0.0008):
    return unit(band(noise(seconds), low, high)) * decay(seconds, tau, attack)


def mix(*parts):
    """Sum of (signal, start in seconds, gain)."""
    out = np.zeros(max(int(at * RATE) + x.shape[-1] for x, at, _ in parts))
    for x, at, gain in parts:
        i = int(at * RATE)
        out[i:i + x.shape[-1]] += x * gain
    return out


def periodic(seconds, shape, channels=2):
    """Noise that loops without a seam, coloured by shape(frequency)."""
    n = int(seconds * RATE)
    f = np.maximum(np.fft.rfftfreq(n, 1 / RATE), 1.0)
    x = np.fft.irfft(shape(f) * np.exp(2j * np.pi * rng.random((channels, f.size))), n)
    return x / x.std()


def place(out, x, at, gain=1.0, pan=0.0):
    """Adds a mono sound to a stereo loop. What runs over the end continues at the start."""
    sides = np.array([[np.cos((pan + 1) * np.pi / 4)], [np.sin((pan + 1) * np.pi / 4)]]) * 1.414 * gain
    i, done = int(round(at * RATE)) % out.shape[1], 0
    while done < x.shape[-1]:
        take = min(out.shape[1] - i, x.shape[-1] - done)
        out[:, i:i + take] += x[..., done:done + take] * sides
        i, done = 0, done + take


def room(seconds, low=200, high=5200):
    """Stereo impulse response of a soft, dense space."""
    t = clock(seconds)
    ir = band(rng.standard_normal((2, t.size)) * np.exp(-6.9 * t / seconds) * np.minimum(t / 0.012, 1.0), low, high, 1)
    return ir / np.sqrt((ir ** 2).sum(axis=1, keepdims=True))


def reverb(x, ir, amount, loop=False):
    x = np.broadcast_to(x, (2, x.shape[-1]))
    n = x.shape[1] if loop else x.shape[1] + ir.shape[1]
    wet = np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(ir, n), n)
    wet[:, :x.shape[1]] *= amount
    wet[:, x.shape[1]:] *= amount
    wet[:, :x.shape[1]] += x
    return wet


def save(path, x, peak=0.7, loop=False, quality=4):
    """Writes 16 bit WAV or, by file name, Ogg Vorbis. One-shots get short fades so they never click."""
    x = np.atleast_2d(np.array(x, dtype=np.float64))
    x = x - x.mean(axis=1, keepdims=True) if loop else x
    if peak:
        x = x / np.abs(x).max() * peak
    if not loop:
        x = x[:, :np.flatnonzero(np.abs(x).max(axis=0) > np.abs(x).max() * 0.0015)[-1] + 1]
        tail = min(int(0.02 * RATE), x.shape[1] // 4)
        x[:, -tail:] *= np.linspace(1, 0, tail) ** 2
    pcm = (np.clip(x, -1, 1).T * 32767).round().astype("<i2").tobytes()
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    if path.suffix == ".wav":
        with wave.open(str(path), "wb") as f:
            f.setnchannels(x.shape[0]), f.setsampwidth(2), f.setframerate(RATE)
            f.writeframes(pcm)
    else:
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "s16le", "-ar", str(RATE), "-ac", str(x.shape[0]), "-i", "-",
                        "-c:a", "libvorbis", "-q:a", str(quality), "-map_metadata", "-1", "-fflags", "+bitexact", str(path)], input=pcm, check=True)
