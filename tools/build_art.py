"""Paints the sign, mural and poster atlas and the shader noise: python build_art.py <repo root>. RECTS tells builders where things are."""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
SIZE, SS = 2048, 2
CORAL, SUN, CREAM, TEAL, NAVY, PEACH, SEA, BRICK = "#e0694a", "#f0c14f", "#f3e6cf", "#3f8583", "#22334a", "#f0bfa0", "#5fa7b5", "#a8492f"
SHOPS = [("CAFÉ MAREA", TEAL, CREAM), ("BAKERY SOL", SUN, NAVY), ("NORTHSIDE RECORDS", NAVY, SUN), ("GELATO NUVOLA", PEACH, BRICK), ("TIDAL SURF CO.", SEA, CREAM),
         ("CORNER BARBER", CREAM, BRICK), ("ATLAS BOOKS", BRICK, CREAM), ("BODEGA 9", CORAL, CREAM), ("LAVANDA FLOWERS", "#8d7fb0", CREAM), ("STUDIO KICK", NAVY, CORAL),
         ("SKATE SUPPLY", "#2c3038", SUN), ("PIER GRILL", BRICK, SUN)]
RECTS = {"mural_waves": (0, 0, 1024, 512), "mural_cage": (1024, 0, 2048, 512), "mural_strip": (0, 512, 1536, 768), "mural_sun": (1536, 512, 2048, 1024),
         "emblem": (0, 768, 512, 1280), "clock": (512, 768, 768, 1024), "rooftop": (768, 768, 1536, 928), "pier": (768, 928, 1536, 1024), "target": (512, 1024, 768, 1280),
         "board": (768, 1024, 1280, 1280)}
for i in range(len(SHOPS)):
    x, y = 512 * (i % 4), 1280 + 96 * (i // 4)
    RECTS["shop%d" % i] = (x, y, x + 512, y + 96)
for i in range(8):
    RECTS["poster%d" % i] = (192 * i, 1568, 192 * i + 192, 1824)
for i, _ in enumerate(("PLAZA", "BEACH", "SKATEPARK", "THE CAGE", "ROOFTOP", "TRAINING")):
    RECTS["way%d" % i] = (256 * i, 1824, 256 * i + 256, 1888)


def uv(name):
    """Corners for a quad wound bottom-left, bottom-right, top-right, top-left."""
    x0, y0, x1, y1 = (v / SIZE for v in RECTS[name])
    e = .5 / SIZE
    return [(x0 + e, y1 - e), (x1 - e, y1 - e), (x1 - e, y0 + e), (x0 + e, y0 + e)]


def font(size, bold=True):
    return ImageFont.truetype(f"{HERE}/../assets/fonts/barlow-condensed-{'bold' if bold else 'semibold'}.ttf", int(size * SS))


class Panel:
    def __init__(self, w, h, bg):
        self.w, self.h = w * SS, h * SS
        self.im = Image.new("RGB", (self.w, self.h), bg)
        self.d = ImageDraw.Draw(self.im)

    def poly(self, pts, c):
        self.d.polygon([(x * SS, y * SS) for x, y in pts], fill=c)

    def disc(self, x, y, r, c):
        self.d.ellipse([(x - r) * SS, (y - r) * SS, (x + r) * SS, (y + r) * SS], fill=c)

    def ring(self, x, y, r, w, c):
        self.d.ellipse([(x - r) * SS, (y - r) * SS, (x + r) * SS, (y + r) * SS], outline=c, width=int(w * SS))

    def text(self, x, y, s, size, c, anchor="mm", bold=True, spacing=0.0):
        f = font(size, bold)
        if not spacing:
            self.d.text((x * SS, y * SS), s, font=f, fill=c, anchor=anchor)
            return
        widths = [f.getlength(ch) + spacing * SS for ch in s]
        px = x * SS - (sum(widths) - spacing * SS) / 2
        for ch, w in zip(s, widths):
            self.d.text((px, y * SS), ch, font=f, fill=c, anchor="lm")
            px += w

    def figure(self, name, x, y, h, tones, shadow=None):
        """A trick still flattened to a few paint colours, feet at (x, y)."""
        im = Image.open(f"{HERE}/stills/{name}.png").convert("RGBA")
        k = h * SS / im.height
        im = im.resize((int(im.width * k), int(im.height * k)), Image.LANCZOS)
        a = np.asarray(im).astype(float)
        lum = (a[..., :3] @ [.3, .59, .11])
        cols = [np.array(tuple(int(t[i:i + 2], 16) for i in (1, 3, 5))) for t in tones]
        idx = np.clip((lum / 256 * len(cols)).astype(int), 0, len(cols) - 1)
        flat = np.zeros_like(a)
        flat[..., :3] = np.array(cols)[idx]
        flat[..., 3] = np.where(a[..., 3] > 120, 255, 0)
        out = Image.fromarray(flat.astype(np.uint8), "RGBA")
        at = (int(x * SS - im.width / 2), int(y * SS - im.height))
        if shadow:
            s = Image.new("RGBA", im.size, shadow)
            self.im.paste(s, (at[0] + 9 * SS, at[1] + 5 * SS), out.getchannel("A"))
        self.im.paste(out, at, out.getchannel("A"))

    def wave(self, y, amp, length, phase, c):
        xs = np.linspace(0, self.w / SS, 90)
        self.poly([(0, self.h / SS), *[(x, y + amp * np.sin(x / length * 2 * np.pi + phase)) for x in xs], (self.w / SS, self.h / SS)], c)


def paint(out):
    sheet = Image.new("RGB", (SIZE, SIZE), CREAM)

    def put(name, p):
        x0, y0, x1, y1 = RECTS[name]
        sheet.paste(p.im.resize((x1 - x0, y1 - y0), Image.LANCZOS), (x0, y0))

    tones = [NAVY, BRICK, CORAL, CREAM]
    p = Panel(1024, 512, PEACH)
    p.disc(700, 250, 190, SUN)
    p.disc(700, 250, 150, "#f5d27c")
    for i, c in enumerate((CORAL, "#d5573a", TEAL, "#2f6b6e", NAVY)):
        p.wave(300 + i * 42, 20 - i * 2, 330 - i * 20, i * 1.4, c)
    p.figure("around_the_world", 215, 492, 440, tones, "#b9583e")
    p.figure("head_stall", 520, 500, 470, tones, "#b9583e")
    p.figure("touzani", 860, 492, 430, tones, "#b9583e")
    p.text(24, 44, "PORT SOLANA", 34, BRICK, "lm")
    put("mural_waves", p)

    p = Panel(1024, 512, NAVY)
    for i in range(7):
        p.poly([(i * 190 - 160, 512), (i * 190 - 40, 512), (i * 190 + 240, 0), (i * 190 + 120, 0)], ["#2a3f5b", "#28506a"][i % 2])
    p.disc(512, 262, 218, CORAL)
    p.disc(512, 262, 196, "#d1573a")
    p.text(512, 258, "THE CAGE", 236, CREAM)
    p.figure("crossover", 120, 500, 430, [NAVY, TEAL, SEA, CREAM], "#16222f")
    p.figure("rainbow_flick", 916, 500, 430, [NAVY, TEAL, SEA, CREAM], "#16222f")
    put("mural_cage", p)

    p = Panel(1536, 256, TEAL)
    r = np.random.default_rng(4)
    cs = [CORAL, SUN, CREAM, SEA, NAVY, PEACH, "#2f6b6e"]
    for i in range(26):
        x, w = i * 62 - 30, r.uniform(70, 150)
        s = r.uniform(-60, 60)
        p.poly([(x, 256), (x + w, 256), (x + w + s, 0), (x + s, 0)], cs[(i * 3 + i // 4) % 7])
    for i in range(12):
        q = 70 + i * 128
        [p.disc, lambda x, y, k, c: p.ring(x, y, k, 16, c)][i % 2](q, 60 + 130 * (i % 3) / 2, 40 + 12 * (i % 4), cs[(i + 2) % 7])
    for x, t, c in ((250, "ROLL", CREAM), (760, "BALANCE", NAVY), (1290, "REPEAT", CREAM)):
        p.text(x + 6, 135, t, 176, NAVY if c == CREAM else CREAM)
        p.text(x, 130, t, 176, c if c == CREAM else CORAL)
    put("mural_strip", p)

    p = Panel(512, 512, "#7c3a44")
    for i, c in enumerate(("#8f4348", "#a8504a", "#c4634b", "#dd7f50", "#eda35b", "#f4c56c")):
        p.disc(256, 330, 250 - i * 38, c)
    for i in range(6):
        p.poly([(0, 350 + i * 28), (512, 350 + i * 28), (512, 358 + i * 32), (0, 358 + i * 32)], "#7c3a44")
    p.figure("head_stall", 256, 505, 440, ["#2a1d2c", "#43283a", "#5a3142", "#f6e0b8"])
    put("mural_sun", p)

    p = Panel(512, 512, CREAM)
    p.disc(256, 256, 250, CORAL)
    p.disc(256, 256, 226, CREAM)
    p.disc(256, 256, 212, NAVY)
    p.poly([(148, 140), (364, 140), (364, 186), (222, 326), (364, 326), (364, 374), (148, 374), (148, 328), (290, 188), (148, 188)], CREAM)
    p.poly([(296, 240), (382, 240), (366, 276), (262, 276)], CORAL)
    put("emblem", p)

    p = Panel(256, 256, "#f6efe1")
    p.ring(128, 128, 127, 9, NAVY)
    for i in range(12):
        a = np.radians(i * 30)
        o, k = 108, 90 if i % 3 else 80
        p.d.line([((128 + o * np.sin(a)) * SS, (128 - o * np.cos(a)) * SS), ((128 + k * np.sin(a)) * SS, (128 - k * np.cos(a)) * SS)], fill=NAVY, width=(6 if i % 3 else 11) * SS)
    for ang, l, w in ((305, 56, 10), (60, 84, 7)):
        a = np.radians(ang)
        p.d.line([(128 * SS, 128 * SS), ((128 + l * np.sin(a)) * SS, (128 - l * np.cos(a)) * SS)], fill=NAVY, width=w * SS)
    p.disc(128, 128, 10, CORAL)
    put("clock", p)

    p = Panel(768, 160, "#1c2430")
    p.text(384, 80, "ROOFTOP", 150, "#ffd9a0", spacing=16)
    put("rooftop", p)
    p = Panel(768, 96, NAVY)
    p.text(384, 48, "SOLANA PIER", 74, CREAM, spacing=9)
    put("pier", p)

    p = Panel(256, 256, CREAM)
    for r_, c in ((124, CORAL), (98, CREAM), (72, CORAL), (46, CREAM), (22, CORAL)):
        p.disc(128, 128, r_, c)
    put("target", p)

    p = Panel(512, 256, NAVY)
    p.text(256, 52, "SOLANA TRAINING GROUNDS", 44, CREAM)
    p.poly([(40, 84), (472, 84), (472, 88), (40, 88)], CORAL)
    p.figure("elastico", 100, 246, 146, [NAVY, TEAL, SEA, CREAM])
    p.text(180, 140, "FIRST TOUCH", 38, SUN, "lm")
    p.text(180, 182, "THEN EVERYTHING ELSE", 30, CREAM, "lm", False)
    put("board", p)

    for i, (t, bg, fg) in enumerate(SHOPS):
        p = Panel(512, 96, bg)
        size = 66 if len(t) < 13 else 54
        p.text(256, 48, t, size, fg, spacing=4)
        put("shop%d" % i, p)

    ads = [("KEEP IT UP", "head_stall", SUN, NAVY), ("SUNDAY JAM", "crossover", CORAL, CREAM), ("ON THE ROOF", "touzani", NAVY, SUN), ("PLAY SOFT", "elastico", TEAL, CREAM),
           ("OVER THE TOP", "rainbow_flick", PEACH, BRICK), ("ROUND WE GO", "around_the_world", SEA, NAVY)]
    for i, (t, fig, bg, fg) in enumerate(ads):
        p = Panel(192, 256, bg)
        p.disc(96, 116, 74, CREAM if bg != PEACH else SUN)
        p.figure(fig, 96, 208, 176, tones)
        p.text(96, 234, t, 34, fg)
        put("poster%d" % i, p)
    for i, (t, c) in enumerate((("GELATO", CORAL), ("FRESH JUICE", TEAL))):
        p = Panel(192, 256, CREAM)
        p.poly([(0, 0), (192, 0), (192, 70), (0, 40)], c)
        for k in range(3):
            p.disc(60 + k * 36, 116 - 14 * (k % 2), 30, [CORAL, SUN, PEACH][k])
        p.poly([(44, 132), (148, 132), (104, 214), (88, 214)], "#c98f52")
        p.text(96, 234, t, 32, NAVY)
        put("poster%d" % (6 + i), p)
    for i, t in enumerate(("PLAZA", "BEACH", "SKATEPARK", "THE CAGE", "ROOFTOP", "TRAINING")):
        p = Panel(256, 64, NAVY)
        p.poly([(0, 0), (10, 0), (10, 64), (0, 64)], CORAL)
        p.text(26, 33, t, 46 if len(t) < 9 else 42, CREAM, "lm")
        p.poly([(214, 16), (240, 32), (214, 48)], SUN)
        put("way%d" % i, p)

    grain = np.random.default_rng(1).normal(0, 3.0, (SIZE, SIZE, 1))
    sheet = Image.fromarray(np.clip(np.asarray(sheet) + grain, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(.35))
    sheet.save(out, quality=90)


def noise(out, n=512):
    """Seamless cloudy noise for the city, water and sky shaders."""
    f = np.hypot(*np.meshgrid(np.fft.fftfreq(n) * n, np.fft.fftfreq(n) * n))
    f[0, 0] = 1
    spec = np.fft.fft2(np.random.default_rng(3).normal(size=(n, n))) * f ** -1.45 * (f > 1.5)
    a = np.real(np.fft.ifft2(spec))
    a = np.argsort(np.argsort(a.ravel())).reshape(n, n) / (n * n)  # flat histogram
    Image.fromarray((a * 255).astype(np.uint8)).save(out)


if __name__ == "__main__":
    paint(sys.argv[1] + "/assets/environment/art.jpg")
    noise(sys.argv[1] + "/assets/materials/noise.png")
