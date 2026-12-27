"""Paints what the hall needs: the adverts on the LED boards and the wear of the floor.

    python tools/build_hall.py            -> assets/world/led.png, assets/world/floor.png
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import gaussian_filter

ROOT = Path(__file__).resolve().parent.parent
OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "assets/world"
WIDE, HIGH = 2048, 128  # 16 by 1 metres
INK, PALE, EMBER, GOLD, TEAL, NAVY = "#0b1017", "#f6f3ee", "#ff6a3d", "#ffc53d", "#1fb5a8", "#16233f"


def font(size, cut="bold"):
    return ImageFont.truetype(str(ROOT / f"assets/fonts/barlow-condensed-{cut}.ttf"), size)


def slant(d, x, width, color, lean=34):
    d.polygon([(x + lean, 0), (x + width + lean, 0), (x + width, HIGH), (x, HIGH)], fill=color)


def ball(d, x, r, color, seam):
    y = HIGH / 2
    d.ellipse([x - r, y - r, x + r, y + r], fill=color)
    five = [(x + r * .42 * np.sin(a), y - r * .42 * np.cos(a)) for a in np.arange(5) * 2 * np.pi / 5]
    d.polygon(five, fill=seam)
    for a in np.arange(5) * 2 * np.pi / 5:
        d.line([(x + r * .42 * np.sin(a), y - r * .42 * np.cos(a)), (x + r * .98 * np.sin(a), y - r * .98 * np.cos(a))], fill=seam, width=5)


def words(d, x, text, size, color, cut="bold"):
    f = font(size, cut)
    d.text((x, HIGH / 2 + 2), text, font=f, fill=color, anchor="mm")
    return f.getlength(text)


def advert(back, front, accent, text, small, repeat):
    """The same picture `repeat` times side by side, so it fits together where the layer starts again."""
    im = Image.new("RGB", (WIDE, HIGH), back)
    d = ImageDraw.Draw(im)
    step = WIDE // repeat
    for i in range(repeat):
        x = i * step
        slant(d, x + 6, 20, accent)
        slant(d, x + 40, 8, accent)
        ball(d, x + 128, 42, front, back)
        long = font(104).getlength(text)
        words(d, x + 190 + long / 2, text, 104, front)
        if small:
            words(d, x + 226 + long + font(46, "semibold").getlength(small) / 2, small, 46, accent, "semibold")
    return im


def shout(back, front, accent, text, repeat):
    im = Image.new("RGB", (WIDE, HIGH), back)
    d = ImageDraw.Draw(im)
    step = WIDE // repeat
    for i in range(repeat):
        x = i * step
        for k in range(4):
            slant(d, x + k * 26 - 10, 14, accent)
        words(d, x + step / 2 + 46, text, 122, front)
    return im


def noise(n, blur, seed):
    a = gaussian_filter(np.random.default_rng(seed).normal(size=(n, n)), blur, mode="wrap")
    return (a - a.mean()) / a.std()


def wear(n=512):
    """Red: where shoes took the polish off. Green: the grain of the floor."""
    rng = np.random.default_rng(4)
    big = Image.new("L", (n * 3, n * 3))
    d = ImageDraw.Draw(big)
    for _ in range(150):  # skid marks
        x, y, r, a = rng.uniform(0, n), rng.uniform(0, n), rng.uniform(20, 170), rng.uniform(0, 360)
        for u in range(3):
            for v in range(3):
                d.arc([x + u * n - r, y + v * n - r, x + u * n + r, y + v * n + r], a, a + rng.uniform(6, 26), fill=int(rng.uniform(50, 190)), width=int(rng.integers(1, 4)))
    marks = gaussian_filter(np.asarray(big, float)[n:2 * n, n:2 * n], .8) / 255
    red = np.clip(.30 + .16 * noise(n, 26, 1) + .10 * noise(n, 7, 2) + marks * .8, 0, 1)
    green = np.clip(.5 + .10 * noise(n, .8, 3) + .16 * noise(n, 18, 5) - marks * .35, 0, 1)
    return Image.fromarray((np.dstack([red, green, np.zeros_like(red)]) * 255).astype(np.uint8))


OUT.mkdir(parents=True, exist_ok=True)
layers = [  # the first five take turns, the others are for Pitch.announce
    advert(INK, PALE, EMBER, "ZFREESTYLE", "", 3),
    advert(EMBER, INK, PALE, "KEEP IT UP", "EVERY TOUCH COUNTS", 2),
    advert(NAVY, PALE, GOLD, "NUTMEG NIGHT", "FRIDAYS", 2),
    advert(PALE, INK, EMBER, "LEFT RIGHT LEFT", "", 2),
    advert(TEAL, INK, PALE, "BALL FIRST", "", 3),
    shout(EMBER, PALE, INK, "GOAL", 4),
    shout(GOLD, INK, PALE, "PANNA", 4),
    shout(TEAL, PALE, INK, "WINNER", 4),
]
sheet = Image.new("RGB", (WIDE, HIGH * len(layers)))
for i, im in enumerate(layers):
    sheet.paste(im, (0, i * HIGH))
sheet.save(OUT / "led.png")
wear().save(OUT / "floor.png")
