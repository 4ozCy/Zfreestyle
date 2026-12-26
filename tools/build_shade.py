"""Bakes the shadows of the city into assets/environment/shade.png, so phones draw no shadow maps.

A pixel says up to which height the column above it lies in shadow, for each of the four suns of scripts/world/daylight.gd
(red golden, green sunset, blue morning, alpha day). Shaders compare their own height with it: assets/materials/shade.gdshaderinc.

Run: godot --headless -s tools/build_shade.gd -- /tmp/city.bin && python tools/build_shade.py /tmp/city.bin
"""
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates

ROOT = Path(__file__).parent.parent
CENTER, SPAN = (0.0, 8.0), 264.0  # MapView
FINE, SIZE = 2048, 1024  # pixels while working, and in the picture
LOWEST, REACH = -2.0, 34.0  # metres: height 0 of the picture, and the range it covers
BIAS = 0.17  # metres; keeps flat ground clear of its own unevenness and of paving steps
EDGE = 0.02  # how far the stored value passes the surface on either side of a shadow edge, half the band of the shader and more
SUNS = ["golden", "sunset", "morning", "day"]


def suns():
    """(height, bearing) in degrees of every look, read from the game."""
    text = (ROOT / "scripts/world/daylight.gd").read_text()
    return [tuple(map(float, re.search(r'&"%s": \{\s*"height": ([-\d.]+), "bearing": ([-\d.]+)' % s, text).groups())) for s in SUNS]


def heights(path):
    """The highest surface over every pixel, from points spread over all triangles."""
    tri = np.fromfile(path, np.float32).reshape(-1, 3, 3)
    top = np.full(FINE * FINE, LOWEST, np.float32)
    cell = SPAN / FINE
    edge = np.linalg.norm(tri - np.roll(tri, 1, axis=1), axis=2).max(axis=1)
    parts = np.maximum(np.ceil(edge / (cell * 0.7)), 1).astype(int)
    order = np.argsort(parts)
    tri, parts = tri[order], parts[order]
    start = 0
    while start < len(tri):
        n = parts[start]
        end = np.searchsorted(parts, max(n, int(n * 1.15)), side="right")
        n = parts[end - 1]
        i, j = np.meshgrid(np.arange(n + 1), np.arange(n + 1), indexing="ij")
        keep = i + j <= n
        u, v = (i[keep] / n).astype(np.float32), (j[keep] / n).astype(np.float32)
        step = max(1, 4_000_000 // len(u))
        for k in range(start, end, step):
            t = tri[k:min(k + step, end)]
            p = t[:, None, 0] + (t[:, None, 1] - t[:, None, 0]) * u[None, :, None] + (t[:, None, 2] - t[:, None, 0]) * v[None, :, None]
            p = p.reshape(-1, 3)
            x = np.floor((p[:, 0] - CENTER[0] + SPAN / 2) / cell).astype(np.int64)
            z = np.floor((p[:, 2] - CENTER[1] + SPAN / 2) / cell).astype(np.int64)
            ok = (x >= 0) & (x < FINE) & (z >= 0) & (z < FINE)
            np.maximum.at(top, z[ok] * FINE + x[ok], p[ok, 1])
        start = end
    return top.reshape(FINE, FINE)


def coded(height):
    return np.sqrt((height - LOWEST).clip(0.0, REACH) / REACH)  # finer steps near the ground


def shifted(a, dx, dz):
    z, x = np.mgrid[0:FINE, 0:FINE].astype(np.float32)
    return map_coordinates(a, [z + dz, x + dx], order=1, mode="constant", cval=LOWEST - 100.0, output=np.float32)


def shadow(top, height, bearing):
    """For every pixel the highest point in shadow: the largest top(p + d * way) - d * slope, found by doubling d."""
    h, b = np.radians(height), np.radians(bearing)
    way = np.array([np.sin(b), np.cos(b)])  # towards the sun, x and z: a light turned by (-height, bearing, 0) shines along -Z
    cell = SPAN / FINE
    slope = np.tan(h) * cell
    best = shifted(top, *way) - slope
    step = 1.0
    while step * slope < REACH:
        best = np.maximum(best, shifted(best, *(way * step)) - slope * step)
        step *= 2.0
    return best - BIAS


def main():
    top = heights(sys.argv[1])
    out = []
    ground = coded(top)
    for sun in suns():
        s = shadow(top, *sun)
        # Between "10 m of shadow" and "none" the edge would hug the pixels: there the value passes through the surface instead.
        share = gaussian_filter((s > top - 0.05).astype(np.float32), 2.2)
        edge = ground + (2.0 * share - 1.0) * EDGE
        v = np.where(share > 0.95, np.maximum(coded(s), edge), edge).clip(0.0, 1.0)
        v = v.reshape(SIZE, FINE // SIZE, SIZE, FINE // SIZE).mean(axis=(1, 3))
        v[[0, -1], :] = v[:, [0, -1]] = 0.0  # beyond the edge everything is lit
        out.append(np.round(v * 255).astype(np.uint8))
    Image.fromarray(np.dstack(out), "RGBA").save(ROOT / "assets/environment/shade.png", optimize=True)
    if len(sys.argv) > 2:
        Image.fromarray((np.sqrt((top - LOWEST).clip(0, REACH) / REACH) * 255).astype(np.uint8)).save(sys.argv[2])


main()
