"""Bakes paving patterns and window bays into texture arrays, so a phone reads one texel instead of computing them per pixel:
python tools/build_surfaces.py <repo root> (after build_art.py). Layer order and tile sizes must match world.gdshader and facade.gdshader."""
import sys

import numpy as np
from PIL import Image
from scipy.ndimage import map_coordinates

SS = 4  # supersampling
TOP = 1.4  # brightness stored as 255
TILE = [(1, 1), (4, 4), (4, 4), (4.8, 2.56), (2.56, 4.8), (5.585, 5.585), (3, 3), (3.68, 2.72), (3.2, 3.2), (5, 5), (2.8, 2.8), (9, 9)]
BAY = [2.9, 3.5, 2.3, 3.2]  # metres, usual bay width of each window style
FLOOR = 3.2


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def shrink(a):
    n = a.shape[0] // SS
    return a.reshape(n, SS, n, SS, -1).mean((1, 3))


def patterns(noise, n=512):
    rng = np.random.default_rng(5)
    v, u = np.meshgrid(*[(np.arange(n * SS) + .5) / (n * SS)] * 2, indexing="ij")

    def cloud(cycles, shift=0.0):  # seamless: whole cycles per tile
        s = noise.shape[0]
        return map_coordinates(noise, [(v * cycles + shift) % 1 * s, (u * cycles + shift) % 1 * s], order=1, mode="grid-wrap")

    def units(tile, w, h, gap, bond=True):
        x, y = u * tile[0] / w, v * tile[1] / h
        x = x + .5 * (np.floor(y) % 2) * bond
        cols, rows = round(tile[0] / w), round(tile[1] / h)
        tint = rng.random((rows, cols))[np.floor(y).astype(int) % rows, np.floor(x).astype(int) % cols]
        edge = np.minimum((.5 - abs(x % 1 - .5)) * w, (.5 - abs(y % 1 - .5)) * h)
        return tint, (edge < gap).astype(float)

    def planks(tile):
        tint, gap = units(tile, 2.4, .16, .008)
        s = noise.shape[0]
        grain = map_coordinates(noise, [(v * 6) % 1 * s, (u * 1) % 1 * s], order=1, mode="grid-wrap")
        return (.84 + .32 * tint) * (.92 + .16 * grain) * (1 - .55 * gap)

    zero = np.zeros_like(u)
    out = []
    for i, tile in enumerate(TILE):
        x, y = u * tile[0], v * tile[1]
        joint = zero
        if i == 1:
            tint, gap = units(tile, 1, 1, .012, False)
            m = (.95 + .10 * tint) * (1 - .30 * gap)
        elif i == 2:
            m = (.80 + .40 * cloud(9)) * (1 - .10 * step(.55, .75, cloud(1)))
        elif i == 3:
            m = planks(tile)
        elif i == 4:
            m = planks(TILE[3]).T
        elif i == 5:
            k = 2 * np.pi / tile[0]
            m = .95 + .05 * np.sin(3 * k * x + 8 * k * y + cloud(2) * 14 + cloud(1, .3) * 12) * step(.35, .6, cloud(1)) + .10 * (cloud(9) - .5)
        elif i == 6:
            m = .70 + .45 * cloud(6) + .30 * (cloud(1) - .3)
        elif i == 7:
            tint, joint = units(tile, .46, .17, .010)
            m = .86 + .28 * tint
        elif i == 8:
            tint, gap = units(tile, .40, .20, .008)
            m = (.88 + .24 * tint) * (1 - .32 * gap)
        elif i == 9:
            m = .88 + .16 * step(-.1, .1, np.sin(x * np.pi / 2.5)) + .24 * (cloud(12) - .5)
        elif i == 10:
            m = 1 + .16 * np.sin(x * 2 * np.pi / .28)
        elif i == 11:
            m = .93 + .14 * cloud(1) + .10 * (cloud(13) - .5)
        else:
            m = zero + 1
        out.append(shrink(np.dstack([m / TOP, joint * .55, zero])))
    return np.vstack(out)


def windows(n=256):
    """Red: brightness of the wall, or how far the blind is down in glass. Green: frame. Blue: glass. Alpha: shutter."""
    v, u = np.meshgrid(*[(np.arange(n * SS) + .5) / (n * SS) - .5] * 2, indexing="ij")

    def box(x, y, w, h):
        return np.maximum(abs(x) - w, abs(y) - h)

    out = []
    for style in range(4):
        x, y = u * BAY[style], v * FLOOR - .02
        w, h, rim = [(.58, .86, .07), (BAY[1] / 2 - .24, .82, .05), (.50, .86, .07), (BAY[3] / 2 - .45, .72, .045)][style]
        d = box(x, y, w, h)
        if style == 2:  # round arch
            d = np.minimum(box(x, y + .20, .50, .66), np.maximum(np.hypot(x, y - .46) - .50, -(y - .46)))
        glass = d < 0
        frame = (d >= 0) & (d < rim)
        wall = np.ones_like(x)
        if style == 1:
            bars = abs(abs(x) - w * .34) < .02
        elif style == 3:
            bars = np.minimum(abs((x / .42 + .5) % 1 - .5) * .42, abs((y / .48 + .5) % 1 - .5) * .48) < .02
        else:
            bars = np.minimum(abs(x), abs(y - .22)) < .022
        shutter = np.zeros_like(glass)
        if style == 0:
            shutter = box(abs(x) - .88, y, .21, .90) < 0
            wall = np.where(shutter, .85 + .15 * np.sin(y * 62), wall)
        under = y + h
        if style != 1:
            wide = abs(x) < w + .14
            wall = np.where(~shutter & wide & (under < -.12), 1 - .16 * step(-.55, -.15, under), wall)
            frame |= wide & (abs(under + .10) < .055)
        shutter &= ~frame
        frame |= glass & bars
        glass &= ~bars
        for blind in [0, 0, .35, .75]:  # how far the blind is down
            down = glass * (y > h - 2 * h * blind) * (blind > 0) * .7
            shade = np.where(glass, down, wall)
            out.append(shrink(np.dstack([shade, frame, glass, shutter]).astype(float)))
    return np.vstack(out)  # upside down as a picture: V runs from the floor upwards


def save(a, path):
    Image.fromarray(np.clip(a * 255 + .5, 0, 255).astype(np.uint8)).save(path, optimize=True)


if __name__ == "__main__":
    folder = sys.argv[1] + "/assets/materials/"
    save(patterns(np.asarray(Image.open(folder + "noise.png").convert("L")) / 255.0), folder + "patterns.png")
    save(windows(), folder + "windows.png")
