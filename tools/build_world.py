"""Port Solana: python build_world.py <repo root>. Writes assets/environment/{city,props}.glb and city.json.

One district per function; +X east, +Z south, street level y = 0, sidewalks y = .08.
"""
import json
import sys
import time

import numpy as np

import world_props as wp
from build_art import SHOPS, uv
from world_kit import (ASPHALT, BRICK, GRASS, PAVER, PLAIN, PLANK_X, PLANK_Z, SAND, SPECKLE, TILE, TURF, Geo, arrays, bake_ao, rgb, triangles, write_glb)

WALK, KERB, ROAD, PAVE, PAVE2, SANDC, WET, LAWN, PITCH = "cfc5b4", "e6dfd2", "565a63", "e0d0b5", "cf9f7f", "ecd3a3", "c7a877", "8bb163", "5fa564"
WHITE, CREAM, PEACH, CORAL, TERRA, MUSTARD, SAGE, SKY, BRICKC, STONE = "f3efe6", "f2e3c9", "f0c3a4", "e2947a", "cf7a5c", "e3bb68", "b9c7a7", "c3d8df", "b4664e", "cfc6ba"
DARK, METAL, WOOD, NAVY, TEAL, RED = "3a414b", "8b939c", "b98556", "2f4358", "4f8f8b", "e0694a"
G0, FH = 4.0, 3.2
g = Geo()
rng = np.random.default_rng(20)
marks = {"lights": [], "crowd": [], "walks": [], "strings": []}


# --- building blocks ---------------------------------------------------------------------------------------
def art(name, x, y, z, w, h, face, off=.03, lit=0.0, tint="ffffff"):
    """Atlas panel centred at x, y, z on a wall facing n/s/e/w."""
    d = {"s": (1, 0, 0, 1), "n": (-1, 0, 0, -1), "e": (0, -1, 1, 0), "w": (0, 1, -1, 0)}[face]
    ux, uz, nx, nz = d
    c = np.array([x + nx * off, y, z + nz * off])
    u, v = np.array([ux, 0, uz]) * w / 2, np.array([0, h / 2, 0])
    g.poly([c - u - v, c + u - v, c + u + v, c - u + v], tint, mat="art", uv=uv(name), uv2=(0, lit))


def sidewalk(x0, x1, z0, z1, col=WALK, pat=TILE, cell=2.5):
    g.floor(x0, x1, z0, z1, .08, col, cell=cell, pat=pat, edge=KERB, bevel=.12)


def patch(x0, x1, z0, z1, col, pat, solid="concrete", y=.10, cell=2.5, edge=None):
    g.floor(x0, x1, z0, z1, y, col, cell=cell, pat=pat, solid=solid, edge=edge or col, bevel=.06, thick=.15)


def shopfront(x, z, w, face, shop, awning=True):
    """Glass, door, sign and awning on a ground floor; w along the wall."""
    yaw = {"s": 0, "e": 90, "n": 180, "w": -90}[face]
    bg = SHOPS[shop][1].lstrip("#")
    with g.at(x, 0, z, yaw=yaw):
        n = max(2, int(round((w - 1.3) / 1.7)))
        door = 1.15
        pane = (w - door - .3) / n
        k = int(rng.integers(0, n + 1))
        px = -w / 2 + .15
        for i in range(n + 1):
            if i == k:
                g.box(px + door / 2, .08, .02, door - .1, 2.5, .06, "5b4334", skip="bn")
                g.box(px + door / 2, .55, .055, door - .42, 1.75, .02, "26343f", mat="glass", skip="bn")
                g.box(px + door / 2 + .38, 1.1, .08, .04, .30, .05, "d8b56a", skip="n")
                px += door
            else:
                g.box(px + pane / 2, .08, .05, pane, .50, .12, bg, skip="bn")  # in front of the moulding, never flush with it
                g.box(px + pane / 2, .62, .02, pane - .12, 1.95, .05, "2a3a45", mat="glass", skip="bn")
                px += pane
        g.box(0, 2.62, .06, w, .10, .16, WHITE, skip="n")
        g.poly([(-min(w, 5.2) / 2, 2.76, .10), (min(w, 5.2) / 2, 2.76, .10), (min(w, 5.2) / 2, 2.76 + min(w, 5.2) * .1875, .10), (-min(w, 5.2) / 2, 2.76 + min(w, 5.2) * .1875, .10)],
               "ffffff", mat="art", uv=uv("shop%d" % shop), uv2=(0, 1.0))
        if awning:
            s = max(4, int(w / .45))
            for i in range(s):
                x0, x1 = -w / 2 + w * i / s, -w / 2 + w * (i + 1) / s
                c = [bg, "f3efe6"][i % 2]
                g.poly([(x0, 2.20, 1.35), (x1, 2.20, 1.35), (x1, 2.70, .12), (x0, 2.70, .12)], c, mat="cloth")
                g.poly([(x0, 1.98, 1.36), (x1, 1.98, 1.36), (x1, 2.20, 1.35), (x0, 2.20, 1.35)], c, mat="cloth")
            g.solid_box((0, 2.35, .7), (w, .5, 1.2), "wood", layer=32)


def balcony(x, y, z, face, w=1.9):
    yaw = {"s": 0, "e": 90, "n": 180, "w": -90}[face]
    with g.at(x, y, z, yaw=yaw):
        g.box(0, -.12, .45, w, .12, .90, WHITE, skip="n")
        for q in (((-w / 2 + .03, .88), (w / 2 - .03, .88)),):
            g.box(0, .92, .86, w, .05, .05, DARK, skip="")
            for s in (-1, 1):
                g.box(s * (w / 2 - .025), .92, .45, .05, .05, .86, DARK, skip="")
        for i in range(9):
            g.box(-w / 2 + .03 + i * (w - .06) / 8, 0, .86, .025, .92, .025, DARK, skip="bt")
        for s in (-1, 1):
            for i in range(3):
                g.box(s * (w / 2 - .03), 0, .18 + i * .24, .025, .92, .025, DARK, skip="bt")


def building(x0, x1, z0, z1, floors, col, style=0, shops=None, trim=WHITE, roof="flat", base=None, open_roof=False, balconies="", clutter=True, facade="nsew", tone=1.0):
    """shops: {face: [shop index, ...]}; roof: flat | hip. The ground floor is 4 m, others 3.2 m."""
    h = G0 + floors * FH
    base_c = rgb(base) if base else rgb(col) * .82
    shops = shops or {}
    walls = {"s": ((x0, z1), (x1, z1)), "n": ((x1, z0), (x0, z0)), "e": ((x1, z1), (x1, z0)), "w": ((x0, z0), (x0, z1))}
    seed = round(float(rng.uniform(.05, .95)), 3)
    bay = {0: 2.9, 1: 3.6, 2: 2.2, 3: 3.4}[style]
    for f, ((ax, az), (bx, bz)) in walls.items():
        w = abs(bx - ax) + abs(bz - az)
        n = max(1, int(round(w / bay)))
        g.grid((ax, 0, az), (bx, 0, bz), (bx, G0, bz), (ax, G0, az), base_c, cell=2.0, pat=BRICK if base == BRICKC else PLAIN)
        if f in facade:
            g.grid((ax, G0, az), (bx, G0, bz), (bx, h, bz), (ax, h, az), col, cell=3.2, mat="facade", uv=[(0, 0), (n, 0), (n, floors), (0, floors)], uv2=(w / n, style + seed))
        else:
            g.grid((ax, G0, az), (bx, G0, bz), (bx, h, bz), (ax, h, az), col, cell=3.2)
        mx, mz = (ax + bx) / 2, (az + bz) / 2
        dx, dz = (bx - ax) / w, (bz - az) / w
        if f in shops:
            k = len(shops[f])
            for i, s in enumerate(shops[f]):
                t = (i + .5) / k - .5
                shopfront(mx + dx * w * t, mz + dz * w * t, w / k - .9, f, s)
        elif w > 5:  # back doors and vents
            for t in (-.28, .22):
                with g.at(mx + dx * w * t, 0, mz + dz * w * t, yaw={"s": 0, "e": 90, "n": 180, "w": -90}[f]):
                    g.box(0, .05, .02, 1.05, 2.2, .06, "6d5a4b" if t < 0 else "55606a", skip="bn")
                    g.box(0, 2.28, .05, 1.3, .10, .12, trim, skip="n")
                    g.box(2.3, 1.6, .02, 1.2, .8, .05, "2a3a45", mat="glass", skip="n")
                    g.box(2.3, 1.5, .04, 1.4, .08, .10, trim, skip="n")
        if f in balconies:
            for fl in range(1, floors):
                for i in range(1, n, 2):
                    t = (i + .5) / n
                    balcony(ax + (bx - ax) * t, G0 + fl * FH + .12, az + (bz - az) * t, f, min(w / n - .3, 2.1))
    cx, cz, sx, sz = (x0 + x1) / 2, (z0 + z1) / 2, x1 - x0, z1 - z0
    ring(cx, G0 - .12, cz, sx, sz, .10, .24, trim)
    ring(cx, 0, cz, sx, sz, .06, .35, rgb(STONE) * .8)
    if roof == "hip":
        ring(cx, h - .15, cz, sx, sz, .45, .18, trim)
        o, r = .55, min(sx, sz) / 2
        e = [(x0 - o, h, z0 - o), (x1 + o, h, z0 - o), (x1 + o, h, z1 + o), (x0 - o, h, z1 + o)]
        top = h + r * .55
        if sx >= sz:
            a, b = (x0 + r, top, cz), (x1 - r, top, cz)
            faces = [[e[3], e[2], b, a], [e[1], e[0], a, b], [e[2], e[1], b], [e[0], e[3], a]]
        else:
            a, b = (cx, top, z0 + r), (cx, top, z1 - r)
            faces = [[e[3], e[2], b], [e[1], e[0], a], [e[2], e[1], a, b], [e[0], e[3], b, a]]
        for f in faces:
            g.poly(f, "c26a4c", pat=PAVER)
        g.solid_box((cx, h / 2, cz), (sx, h, sz), "concrete")
        g.solid_hull(e + [a, b], "concrete")
        return h
    ring(cx, h - .10, cz, sx, sz, .16, .26, trim)
    t = .28
    for (ax, az, bx, bz) in ((x0, z0, x1, z0 + t), (x0, z1 - t, x1, z1), (x0, z0 + t, x0 + t, z1 - t), (x1 - t, z0 + t, x1, z1 - t)):
        if not open_roof:
            g.box((ax + bx) / 2, h, (az + bz) / 2, bx - ax, .85, bz - az, col, top=trim)
    g.grid((x0, h, z1), (x1, h, z1), (x1, h, z0), (x0, h, z0), "b9b1a4", cell=3.0, pat=SPECKLE)
    g.solid_box((cx, h / 2, cz), (sx, h, sz), "concrete")
    if clutter:
        kinds = ["ac_unit", "vent", "skylight", "ac_unit", "antenna", "solar", "vent"]
        for i in range(max(2, int(sx * sz / 45))):
            g.place(kinds[int(rng.integers(0, len(kinds)))], rng.uniform(x0 + 1.6, x1 - 1.6), h, rng.uniform(z0 + 1.6, z1 - 1.6), rng.integers(0, 4) * 90)
        if sx > 9 and sz > 9 and rng.random() < .6:
            hx, hz = cx + rng.uniform(-2, 2), cz + rng.uniform(-2, 2)
            g.box(hx, h, hz, 3.2, 2.5, 2.8, col, top=trim, cell=2.0)
            g.box(hx, h, hz + 1.42, .95, 2.05, .05, "55606a", skip="bn")
    return h


def ring(cx, y, cz, sx, sz, out, h, col):
    """Moulding around a box."""
    a, b = sx / 2 + out, sz / 2 + out
    for x, z, w, d in ((cx, cz + b - .06, 2 * a, .12 + out), (cx, cz - b + .06, 2 * a, .12 + out), (cx + a - .06, cz, .12 + out, 2 * b), (cx - a + .06, cz, .12 + out, 2 * b)):
        g.box(x, y, z, w, h, d, col, skip="" if y > .1 else "b")


def stairs(x0, x1, z0, z1, y0, y1, col, steps, axis="z", rail=False, side=None):
    """Rises from (z0, y0) to (z1, y1) (or along x). Bodies walk a hidden ramp, balls and feet meet the steps."""
    w0, w1 = (x0, x1) if axis == "z" else (z0, z1)
    a, b = (z0, z1) if axis == "z" else (x0, x1)
    P = (lambda w, y, t: (w, y, t)) if axis == "z" else (lambda w, y, t: (t, y, w))
    run, rise = (b - a) / steps, (y1 - y0) / steps
    for i in range(steps):
        t0, t1, y = a + run * i, a + run * (i + 1), y0 + rise * (i + 1)
        lo = min(y0, y1) - .3
        c0, c1 = P(w0, 0, min(t0, t1)), P(w1, 0, max(t0, t1))
        cx, cz, sx, sz = (c0[0] + c1[0]) / 2, (c0[2] + c1[2]) / 2, abs(c1[0] - c0[0]), abs(c1[2] - c0[2])
        g.box(cx, lo, cz, sx, y - lo, sz, col, top=rgb(col) * 1.06, cell=3.0)
        g.solid_box((cx, (lo + y) / 2, cz), (sx, y - lo, sz), "concrete", layer=32)
    s = 1 if b > a else -1
    pts = [P(w, y, t) for w in (w0, w1) for y, t in ((y0, a - s * abs(run)), (y0 - .4, a - s * abs(run)), (y1, b), (y0 - .4, b))]
    g.solid_hull(pts, "concrete", layer=64)
    if rail:
        for w in (w0 + .08, w1 - .08) if rail is True else rail:
            g.tube([P(w, y0 + .95, a), P(w, y1 + .95, b)], .035, DARK, 6, gloss=.4)
            for t in np.linspace(0, 1, max(2, int(abs(b - a) / 1.6) + 1)):
                g.box(*P(w, y0 + (y1 - y0) * t, a + (b - a) * t), .05, .95, .05, DARK)
            g.solid_hull([P(w + o, y + k, t) for o in (-.05, .05) for (y, t) in ((y0, a), (y1, b)) for k in (0, 1.0)], "metal")


def rail(pts, y, h=1.0, col=DARK, solid=True, step=1.8):
    for (ax, az), (bx, bz) in zip(pts, pts[1:]):
        l = float(np.hypot(bx - ax, bz - az))
        n = max(1, int(round(l / step)))
        g.tube([(ax, y + h, az), (bx, y + h, bz)], .035, col, 6, gloss=.4)
        g.tube([(ax, y + h * .5, az), (bx, y + h * .5, bz)], .018, col, 4)
        for i in range(n + 1):
            g.box(ax + (bx - ax) * i / n, y, az + (bz - az) * i / n, .05, h, .05, col)
        if solid:
            g.solid_box(((ax + bx) / 2, y + h / 2, (az + bz) / 2), (l, h, .08), "metal", yaw=-np.degrees(np.arctan2(bz - az, bx - ax)))


def fence(pts, y, h, col="d7dbde", post=DARK, step=3.2, board=0.0, board_c=TEAL, solid=True):
    """Wire mesh between posts, optional kick boards below."""
    for (ax, az), (bx, bz) in zip(pts, pts[1:]):
        l = float(np.hypot(bx - ax, bz - az))
        n = max(1, int(round(l / step)))
        yaw = -np.degrees(np.arctan2(bz - az, bx - ax))
        g.poly([(ax, y + board, az), (bx, y + board, bz), (bx, y + h, bz), (ax, y + h, az)], col, mat="net", uv=[(0, 0), (l, 0), (l, h - board), (0, h - board)])
        for i in range(n + 1):
            g.cyl(ax + (bx - ax) * i / n, y, az + (bz - az) * i / n, .045, h + .05, post, 6)
        g.tube([(ax, y + h, az), (bx, y + h, bz)], .03, post, 5)
        if board:
            g.box((ax + bx) / 2, y, (az + bz) / 2, l, board, .08, board_c, yaw=yaw, top=WHITE, cell=2.4)
        if solid:
            g.solid_box(((ax + bx) / 2, y + h / 2, (az + bz) / 2), (l, h, .10), "metal", yaw=yaw)


def road(x0, x1, z0, z1, axis):
    g.floor(x0, x1, z0, z1, 0, ROAD, cell=4.0, pat=ASPHALT)
    a, b, m = (x0, x1, (z0 + z1) / 2) if axis == "x" else (z0, z1, (x0 + x1) / 2)
    for t in np.arange(a + 2, b - 3, 6.0):
        g.line(*((t, m, t + 2.6, m) if axis == "x" else (m, t, m, t + 2.6)), .012, .14, "e9e2d2")


def crossing(x, z, w, d, axis):
    """Zebra: stripes run along the traffic axis."""
    for i in range(int(w / .9)):
        t = -w / 2 + .45 + i * .9
        g.line(*((x + t, z - d / 2, x + t, z + d / 2) if axis == "x" else (x - d / 2, z + t, x + d / 2, z + t)), .013, .45, "f1ebdc")


def string_lights(a, b, n=9, sag=.7):
    marks["strings"].append([*a, *b])
    a, b = np.asarray(a, float), np.asarray(b, float)
    pts = [a + (b - a) * t - np.array([0, sag * 4 * t * (1 - t), 0]) for t in np.linspace(0, 1, n * 2 + 1)]
    g.tube(pts, .012, DARK, 3, cap=False, smooth=False)
    for p in pts[1::2]:
        g.blob(p[0], p[1] - .09, p[2], .065, .085, .065, "ffe9c4", rings=4, segs=6, mat="glow")


def light(x, y, z, energy=2.2, reach=11, col="ffc98a"):
    marks["lights"].append([x, y, z, energy, reach, col])


def walk(*pts):
    marks["walks"].append([list(p) for p in pts])


def crowd(x, z, look, act="idle", y=.08):
    """A bystander at x, z turned to look = (x, z); act: idle, cheer, talk, clap."""
    marks["crowd"].append([x, y, z, round(float(np.degrees(np.arctan2(look[0] - x, look[1] - z))), 1), act])


def row(prop, pts, yaw=0, scale=1.0, y=.08):
    for i, (x, z) in enumerate(pts):
        g.place(prop if isinstance(prop, str) else prop[i % len(prop)], x, y, z, yaw if not callable(yaw) else yaw(i), scale)


# --- streets ---------------------------------------------------------------------------------------------------
def streets():
    road(-175, 175, 40, 48, "x")
    road(-175, 175, -44, -36, "x")
    road(-50, -42, -36, 40, "z")
    road(42, 50, -36, 40, "z")
    for x in (-46, 46):
        crossing(x, 38.4, 7.4, 2.6, "x")
        crossing(x, -34.4, 7.4, 2.6, "x")
    for z in (44, -40):
        crossing(-40.2, z, 7.4, 2.6, "z")
        crossing(40.2, z, 7.4, 2.6, "z")
    for i in range(8):  # wide crossing on the plaza axis
        g.line(-6.2 + i * 1.75, 40.2, -6.2 + i * 1.75, 47.8, .013, .8, "f1ebdc")
    sidewalk(-42, 42, -36, 40)
    sidewalk(-120, -50, -36, 40)
    sidewalk(50, 120, -36, 40)
    sidewalk(-120, 120, -100, -44)
    for x in (-66, -30, 24, 62, 98):  # street lamps
        g.place("lamp", x, .08, 38.9, 90)
        g.place("lamp", x + 8, .08, 48.9, -90)
        g.place("lamp", x, .08, -34.9, -90) if abs(x) > 20 else None
        g.place("lamp", x + 9, .08, -44.9, 90)
    for z in (-24, -4, 16, 32):
        g.place("lamp", -40.9, .08, z, 180)
        g.place("lamp", 40.9, .08, z - 4, 0)
    cars = [n for n in wp.PROPS if n.startswith("car_")]
    spots = [(-104, 41.2, 90), (-92, 41.2, 90), (-60, 46.8, -90), (-32, 41.2, 90), (30, 46.8, -90), (56, 41.2, 90), (84, 46.8, -90), (106, 41.2, 90),
             (-88, -37.2, -90), (-24, -42.8, 90), (30, -37.2, -90), (74, -42.8, 90), (100, -37.2, -90), (-48.8, -20, 0), (-43.2, 22, 180), (48.8, -14, 180), (43.2, 24, 0)]
    for i, (x, z, yaw) in enumerate(spots):
        g.place(cars[i % len(cars)], x, 0, z, yaw)
    for x, z, yaw in ((-39.4, -30, 90), (39.4, 30, -90), (-18.4, 38.6, 0), (52, -30, 0)):
        g.place("scooter", x, .08, z, yaw)
    for s in (-1, 1):  # the way out of town is closed
        for z in (42, 44, 46, -42, -40, -38):
            g.place("barrier", s * 119, 0, z, 90)
        g.solid_box((s * 121, 6, 0), (2, 14, 240), "concrete")
    g.solid_box((0, 6, -101), (244, 14, 2), "concrete")
    ways = [(-41.2, 37.6, "way1", "s"), (-41.2, 37.6, "way3", "w"), (41.2, 37.6, "way2", "e"), (41.2, 37.6, "way1", "s"), (-41.2, -33.4, "way5", "n"), (41.2, -33.4, "way4", "n"), (41.2, -33.4, "way0", "w"), (-51.2, 37.6, "way0", "e")]
    seen = {}
    for x, z, n, f in ways:
        k = seen.setdefault((x, z), 0)
        if not k:
            g.cyl(x, .08, z, .05, 3.1, DARK, 6, solid="metal")
        y = 2.95 - k * .42
        art(n, x, y, z, 1.4, .35, f, .06)
        art(n, x, y, z, 1.4, .35, {"n": "s", "s": "n", "e": "w", "w": "e"}[f], .06)
        seen[(x, z)] = k + 1


# --- A: downtown -------------------------------------------------------------------------------------------------
def downtown():
    building(-39, -21, -33, -17, 4, PEACH, 0, {"e": [6], "n": [8, 1]}, balconies="e")
    building(-17, -4, -33, -18, 3, CREAM, 2, {"s": [1]}, base=BRICKC)
    building(4, 17, -33, -18, 5, SAGE, 1, {"s": [2]})
    building(21, 39, -33, -17, 4, TERRA, 0, {"w": [5], "n": [9, 4]}, balconies="w")
    building(-39, -21, -12, 5, 3, WHITE, 0, {"e": [8, 3]}, balconies="e")
    building(-39, -21, 10, 24, 2, CORAL, 2, {"e": [7]}, roof="hip")
    building(21, 39, -12, 4, 3, MUSTARD, 2, {"w": [0]}, balconies="e")
    building(21, 39, 9, 24, 4, SKY, 0, {"w": [4]}, balconies="w")
    building(-39, -12, 28, 37, 2, CREAM, 2, {"s": [3, 7, 10]}, roof="hip")
    building(12, 39, 28, 37, 2, CORAL, 0, {"s": [0, 4, 6]}, roof="hip")
    # plaza
    patch(-20, 20, -16.5, 27, PAVE, TILE, cell=2.0, edge=PAVE2)
    for r, c, w in ((8.6, PAVE2, .5), (6.6, TERRA, .35)):
        g.disc(0, .106, 8, r, c, r - w, 48, pat=PAVER)
    emblem(0, 8, 3.6, .108)
    for i in range(12):
        a = i * np.pi / 6
        g.line(4.2 * np.cos(a), 8 + 4.2 * np.sin(a), 6.2 * np.cos(a), 8 + 6.2 * np.sin(a), .107, .10, TERRA)
    clock_tower(0, -9.5)
    fountain(-11, 17.5)
    # amphitheatre steps for the crowd
    for i in range(3):
        g.box(-19.1 + i * .9, .10, -3.5, .9, 1.14 - i * .38, 12, "d8c8ac", top="e8dcc4", cell=2.0)
        g.solid_box((-19.1 + i * .9, .10 + (1.14 - i * .38) / 2, -3.5), (.9, 1.14 - i * .38, 12), "concrete")
    for x, z in ((-13.5, -12.5), (13.5, -12.5), (-16.5, 7), (16.5, 8.2), (16.5, 14.5)):
        tree_bed(x, z, ["tree1", "tree2", "tree3"][int(abs(x + z)) % 3])
    for x, z in ((13.2, -8), (13.6, -3.6), (17.2, -5.8), (17.0, -.6)):
        g.place("table", x, .10, z, rng.uniform(0, 90))
    for x, z in ((13.2, -8), (17.2, -5.8), (13.6, -3.6)):
        g.place("parasol", x + .3, .10, z + .1, 15)
    row("stall", [(9.5, 23.6), (13.4, 23.6), (17.3, 23.6)], 180, y=.10)
    row("bench", [(-6, 17.8), (-11, 12.6), (-16, 17.8)], lambda i: (90, 180, -90)[i], y=.10)
    row("bench", [(9.8, 10.5), (9.8, 5.5)], -90, y=.10)
    row("bin", [(-7.4, 22), (12.2, 1.6), (10.6, 13)], y=.10)
    row("planter", [(-8.5, 26.2), (8.5, 26.2), (-20.0 + 1.6, 24.6)], y=.10)
    for z in (30, 36):  # axis to the sea
        for x in (-8.6, 8.6):
            tree_bed(x, z, "palm%d" % (1 + (int(z) + int(x > 0)) % 3), .85)
    patch(-6.4, 6.4, 27.2, 39.6, PAVE2, PAVER, cell=2.0)
    row("bollard", [(-6 + i * 2.4, 39.2) for i in range(6)], y=.08)
    # mural alley, west
    g.box(-30, .3, 5.05, 9.9, 3.62, .06, WHITE, skip="n")
    art("mural_waves", -30, 2.11, 5.10, 7.0, 3.5, "s", .02)
    art("mural_sun", -36.4, 2.11, 5.10, 3.3, 3.3, "s", .02)
    for x in (-24.0, -23.0):
        g.place("crate", x, .08, 9.1, rng.uniform(-8, 8))
    g.place("crate", -23.6, .88, 9.15, 20)
    g.place("pallet", -33.5, .08, 9.0, 4)
    for x in (-37, -31, -25):
        string_lights((x, 4.6, 5.1), (x + 3, 4.6, 10), 5, .5)
    light(-30, 3.6, 7.5, 1.6, 8)
    # courtyard, east
    for x in (24, 29, 34):
        string_lights((x, 4.4, 4.0), (x + 2.5, 4.4, 9.0), 5, .5)
    g.place("sofa", 30, .08, 4.9, 0)
    g.place("planter", 25.2, .08, 8.4, 0)
    g.place("table", 34.4, .08, 6.8, 40)
    light(30, 3.4, 6.5, 1.6, 8)
    for i, (x, z, f) in enumerate(((-17, -26, "w"), (-4, -28, "e"), (4, -24, "w"), (21, 6, "w"), (39, -20, "e"), (-39, -24, "w"), (17, -30, "e"), (-21, -14, "e"))):
        art("poster%d" % (i % 8), x, 1.75, z, 1.05, 1.4, f, .045)
    # north passage arch
    g.box(0, 3.2, -18.4, 8, .8, .9, CREAM, top=WHITE, skip="")
    string_lights((-4, 5.0, -21), (4, 5.0, -24), 7, .6)
    string_lights((4, 5.0, -26), (-4, 5.0, -29), 7, .6)
    row("bin", [(-3.3, -27), (3.4, -22)])
    g.place("vending", -3.45, .08, -20.4, 90)
    for i in range(3):  # a climb onto the bakery awning wall
        g.place("crate", 18.0 + (i % 2) * .85, .10 + .8 * max(0, i - 1), -14.8, 0)
    string_lights((-12, 7.0, -17.8), (-1.6, 7.6, -9.5), 11, .9)
    string_lights((12, 7.0, -17.8), (1.6, 7.6, -9.5), 11, .9)
    light(0, 4.5, 8, 2.0, 15)
    light(-11, 2.6, 17.5, 1.4, 8)
    light(14.5, 3.0, -5, 1.6, 9)
    light(13, 2.6, 22.5, 1.6, 8)
    crowd(-18.2, -7, (0, 6), "cheer", .86), crowd(-18.2, -5.8, (0, 6), "idle", .86), crowd(-17.3, -2, (0, 8), "clap", .48), crowd(-18.2, .2, (0, 8), "cheer", .86)
    crowd(12.7, 21.2, (13.4, 23.6)), crowd(9.2, 21.6, (9.5, 23.6), "talk"), crowd(-9.2, 14.4, (-11, 17.5)), crowd(-8.5, 15.2, (-9.6, 14.2), "talk")
    crowd(-1.8, -25, (.2, -25.3), "talk"), crowd(.1, -25.3, (-1.8, -25), "talk")
    walk((-19, 9), (-19, 22), (-10, 25), (0, 30), (0, 38), (3, 38), (3, 30), (10, 19), (19, 19), (19, 6), (9, -1), (-9, -1))
    walk((-2, -34.5), (-2, -14), (-9, -14.6), (-19.4, -14.6), (-19.4, -34.5), (-40, -34.6), (-40, 7.4), (-20.6, 7.4), (-14, 1), (2.6, -13.6), (2.6, -34.5))
    walk((40.4, -34.5), (40.4, 6.6), (20.4, 6.6), (12, 1.6), (19.4, -14.6), (19.4, -34.5))


def emblem(x, z, r, y):
    n = 40
    for i in range(n):
        a, b = 2 * np.pi * i / n, 2 * np.pi * (i + 1) / n
        x0, y0, x1, y1 = *uv("emblem")[3], *uv("emblem")[1]
        cu, cv, k = (x0 + x1) / 2, (y0 + y1) / 2, (x1 - x0) / 2 * .97
        q = lambda t: ((x + r * np.cos(t), y, z + r * np.sin(t)), (cu + k * np.cos(t), cv + k * np.sin(t)))
        (p0, t0), (p1, t1) = q(a), q(b)
        g.poly([p1, p0, (x, y, z)], "ffffff", mat="art", uv=[t1, t0, (cu, cv)], uv2=(0, 0))


def tree_bed(x, z, kind, scale=1.0):
    g.box(x, .08, z, 1.7, .42, 1.7, "d8c8ac", top="6b4a38", solid="concrete")
    g.box(x, .50, z, 1.75, .06, 1.75, "e8dcc4", skip="")
    g.box(x, .561, z, 1.35, .004, 1.35, "6f8a4a")
    g.place(kind, x, .52, z, rng.uniform(0, 360), scale)
    g.place("flowers", x + .35, .52, z + .3, rng.uniform(0, 360))


def clock_tower(x, z):
    g.box(x, .10, z, 6.4, .35, 6.4, "d8c8ac", top="e8dcc4", solid="concrete")
    g.box(x, .45, z, 5.4, .35, 5.4, "d8c8ac", top="e8dcc4", solid="concrete")
    g.box(x, .80, z, 4.2, 17.0, 4.2, BRICKC, cell=2.1, pat=BRICK, skip="bt")
    g.solid_box((x, 9.0, z), (4.2, 17.4, 4.2), "concrete")
    for sx in (-1, 1):
        for sz in (-1, 1):
            g.box(x + sx * 2.05, .80, z + sz * 2.05, .55, 17.0, .55, CREAM, cell=3.4)
    for y in (4.2, 9.0, 13.6):
        g.box(x, y, z, 4.75, .30, 4.75, CREAM, skip="")
    for f, dx, dz in (("s", 0, 1), ("n", 0, -1), ("e", 1, 0), ("w", -1, 0)):
        cx, cz = x + dx * 2.12, z + dz * 2.12
        art("clock", cx, 15.75, cz, 2.9, 2.9, f, .05, lit=1.0)
        yaw = {"s": 0, "e": 90, "n": 180, "w": -90}[f]
        with g.at(cx, 0, cz, yaw=yaw):
            for y in (6.0, 10.8):
                g.box(0, y, .0, .9, 1.9, .08, "2a3a45", mat="glass", skip="n")
                g.box(0, y - .1, .05, 1.2, .12, .16, CREAM, skip="n")
            g.box(0, .80, .02, 1.3, 2.4, .10, "5b4334", skip="n")
            g.box(0, 3.2, .06, 1.7, .16, .22, CREAM, skip="n")
    g.box(x, 17.8, z, 5.2, .45, 5.2, CREAM, skip="")
    for sx in (-1, 1):
        for sz in (-1, 1):
            g.box(x + sx * 1.8, 18.25, z + sz * 1.8, .5, 2.6, .5, CREAM)
    g.lathe(x, 18.6, z, [(.10, 1.5), (.35, 1.4), (.55, .9), (.75, .35), (.95, .1), (.0, .1)][::-1], "c39a4a", 12, gloss=.6)
    g.box(x, 20.85, z, 5.0, .35, 5.0, CREAM, skip="")
    for a, b in (((-1, 1), (1, 1)), ((1, 1), (1, -1)), ((1, -1), (-1, -1)), ((-1, -1), (-1, 1))):
        g.poly([(x + a[0] * 2.7, 21.2, z + a[1] * 2.7), (x + b[0] * 2.7, 21.2, z + b[1] * 2.7), (x, 25.4, z)], "c26a4c", pat=PAVER)
    g.cyl(x, 25.2, z, .05, 1.6, DARK, 5)
    g.solid_box((x, 19.5, z), (4.4, 4.0, 4.4), "concrete")


def fountain(x, z):
    n = 12
    g.lathe(x, .10, z, [(3.1, 0), (3.1, .50), (2.75, .50), (2.75, .20), (0, .20)], "d8c8ac", 20, cols=["d8c8ac", "e8dcc4", "c9b897", "4a8f98"], sharp=True)
    g.lathe(x, .28, z, [(.55, 0), (.38, .5), (.30, 1.1), (1.25, 1.35), (1.35, 1.50), (1.15, 1.50), (.20, 1.38), (.18, 2.0), (.62, 2.15), (.68, 2.26), (.5, 2.26), (0, 2.2)], "e0d3bb", 14)
    g.disc(x, .46, z, 2.74, "6fc0c4", segs=20, gloss=.95)
    g.solid_cyl((x, .34, z), 3.1, .52, "concrete", layer=1)
    g.solid_cyl((x, 1.2, z), .9, 2.4, "concrete")
    marks["fountain"] = [x, 2.5, z]


# --- B: beach ------------------------------------------------------------------------------------------------------
def sand_y(z):
    return -1.0 - (z - 60.5) * .0295 if z < 92 else -1.93 - (z - 92) * .075


def beach():
    g.floor(-120, 120, 48, 60, .08, "d9cbb2", cell=2.5, pat=PAVER, edge=KERB, bevel=.12, thick=1.4)
    for x0, x1 in ((-120, 120),):
        g.grid((x0, .085, 59.4), (x1, .085, 59.4), (x1, .085, 56.4), (x0, .085, 56.4), WOOD, cell=2.5, pat=PLANK_X)
    g.grid((-120, -1.4, 60.02), (120, -1.4, 60.02), (120, .0, 60.02), (-120, .0, 60.02), "cbbd9f", cell=2.5, pat=PAVER)
    # sand
    zs = [60, 64, 68, 72, 76, 80, 84, 88, 92, 97, 104, 114]
    faces = []
    dune = lambda x, z: sand_y(max(z, 60.5)) + (.10 * np.sin(x * .21 + z * .17) + .08 * np.sin(x * .09 - z * .31)) * np.clip((z - 62) / 6, 0, 1) * np.clip((92 - z) / 8, 0, 1)
    xs = np.arange(-120, 121, 4.0)
    for z0, z1 in zip(zs, zs[1:]):
        for x0, x1 in zip(xs, xs[1:]):
            q = [(x0, dune(x0, z1), z1), (x1, dune(x1, z1), z1), (x1, dune(x1, z0), z0), (x0, dune(x0, z0), z0)]
            t = np.clip((z0 - 84) / 7, 0, 1)
            g.poly(q, rgb(SANDC) * (1 - t) + rgb(WET) * t, pat=SAND, sid=900001)
            faces.append(q)
    g.solid_mesh(faces, "sand")
    for z, layer in ((99.5, 64), (104, 32)):  # bodies stop knee-deep, the ball may float back; the pier leads on above
        for x, y, w, h in ((-47.1, 4, 149.8, 16), (77.7, 4, 88.6, 16), (30.6, -2.4, 5.6, 3.6)):
            g.solid_box((x, y, z), (w, h, 2), "sand", layer=layer)
    # ways down: broad steps at the ends and on the plaza axis, ramps between
    for x in (-60, 0, 62):
        stairs(x - 4, x + 4, 63.0, 60.0, -1.02, .08, "d8c8ac", 7)
        for s in (-4.3, 4.3):
            g.box(x + s, -1.4, 61.5, .5, 1.75, 3.4, "d8c8ac", top="e8dcc4", solid="concrete")
    for x in (-34, 46):
        with g.at(x, 0, 61.4):
            pts = [(-6, -1.4), (6, -1.4), (6, .08), (-6, -1.03)]
            g.prism(pts, -1.4, 1.4, "d8c8ac", pat=PLAIN)
            g.solid_hull([(a, b, z) for a, b in pts for z in (-1.4, 1.4)], "concrete")
    gaps = [(-64.6, -55.4), (-4.6, 4.6), (57.4, 66.6), (28, 33), (-97, -71), (37.6, 40.2), (39.9, 52.2), (-40.2, -27.8)]
    x = -120.0
    for a, b in sorted(gaps) + [(120, 121)]:
        if a > x + .4:
            rail([(x, 59.8), (a, 59.8)], .08, 1.0, WHITE, step=2.4)
        x = max(x, b)
    for i, x in enumerate(range(-114, 120, 12)):
        if not any(a - 2 < x < b + 2 for a, b in gaps):
            tree_bed(x, 53.2, "palm%d" % (1 + i % 3))
            g.place("bench", x + 5, .08, 55.4, 0)
    for x in (-84 + 24, -20, 20, 74):
        g.place("bin", x, .08, 55.8)
    kiosk(-22, 51.4, 1, 0)
    kiosk(16, 51.4, 3, 0)
    kiosk(70, 51.4, 4, 0)
    g.place("surfboards", 75.5, .08, 52.0, 0)
    g.place("bicycle", -15.5, .08, 50.4, 90)
    g.place("bicycle", 21.4, .08, 50.2, 95)
    # sand life
    cs = ["umbrella_coral", "umbrella_teal", "umbrella_sun"]
    for i, (x, z) in enumerate(((-50, 72), (-44, 76), (-38, 71), (-50, 81), (-41, 83), (14, 70), (20, 75), (12, 79), (21, 84), (44, 72), (50, 77), (43, 82), (56, 71), (110, 74), (104, 80))):
        y = dune(x, z)
        g.place(cs[i % 3], x, y - .05, z, i * 40)
        g.place("lounger", x + 1.3, y, z + .3, 180 + rng.uniform(-14, 14))
        g.place("towel%d" % (1 + i % 3), x - 1.4, y + .02, z + .2, rng.uniform(-20, 20))
    for i, (x, z) in enumerate(((-112, 66), (-104, 78), (26, 66), (40, 66), (82, 66), (90, 86), (112, 66), (-66, 66), (-26, 66))):
        g.place("palm%d" % (1 + i % 3), x, dune(x, z) - .1, z, rng.uniform(0, 360), 1.0)
        for k in range(3):
            g.place("grass_tuft", x + rng.uniform(-1.4, 1.4), dune(x, z) - .02, z + rng.uniform(-1.4, 1.4), rng.uniform(0, 360), 1.4)
    volleyball(-14, 74, dune)
    beach_pitch(83, 76, dune)
    lifeguard(-28, 80, dune(-28, 80))
    lifeguard(66, 82, dune(66, 82))
    for x, z, yaw in ((-108, 86, 60), (-103, 88, 75), (98, 88, -70)):
        g.place("boat", x, dune(x, z) - .04, z, yaw)
    for x, z, s in ((-117, 90, 1.7), (-114, 94, 2.2), (-118, 84, 1.3), (117, 91, 2.0), (113, 95, 1.6), (118, 84, 1.4)):
        g.place("rock", x, dune(x, z) - .3, z, rng.uniform(0, 360), s)
    ferris(-84, 66)
    pier()
    light(-60, 3, 54, 1.6, 10), light(0, 3, 53, 1.6, 11), light(62, 3, 54, 1.6, 10), light(-22, 2.6, 53.6, 1.6, 7), light(16, 2.6, 53.6, 1.6, 7)
    walk((-116, 51), (-10, 51), (-10, 55.6), (-116, 55.6))
    walk((10, 50.6), (24, 54.6), (112, 54.6), (112, 50.4), (60, 50.4))
    walk((30.5, 56), (30.5, 108), (31.8, 108), (31.8, 56))
    walk((-52, 88.4), (22, 88.4), (22, 89.4), (-52, 89.4))
    for x, z, lx, lz, a in ((-20, 53.6, -22, 51.4, "idle"), (14.4, 53.4, 16, 51.4, "talk"), (15.8, 54.4, 14.4, 53.4, "talk"), (-78, 58.8, -84, 66, "idle"), (72, 58.6, 80, 74, "idle"), (75, 58.8, 83, 76, "cheer")):
        crowd(x, z, (lx, lz), a)
    for x, z, lx, lz, a in ((72.0, 72, 83, 76, "clap"), (72.4, 78, 83, 76, "cheer"), (-22, 71, -14, 74, "idle")):
        crowd(x, z, (lx, lz), a, round(float(dune(x, z)), 2))


def kiosk(x, z, shop, yaw):
    c = SHOPS[shop][1].lstrip("#")
    with g.at(x, .08, z, yaw=yaw):
        g.box(0, 0, 0, 3.6, 1.05, 2.2, c, solid="wood", cell=1.8)
        g.box(0, 1.05, .1, 3.8, .07, 2.5, WHITE, skip="")
        for sx in (-1.7, 1.7):
            for sz in (-1.0, 1.0):
                g.box(sx, 1.1, sz, .12, 1.5, .12, WHITE)
        g.box(0, 1.1, -1.05, 3.4, 1.5, .06, "8a5a44", skip="")
        g.box(0, 2.6, 0, 4.4, .16, 3.2, WHITE, skip="")
        g.box(0, 2.76, 0, 4.2, .10, 3.0, c)
        g.poly([(-1.7, 2.90, 1.35), (1.7, 2.90, 1.35), (1.7, 3.54, 1.35), (-1.7, 3.54, 1.35)], "ffffff", mat="art", uv=uv("shop%d" % shop), uv2=(0, 1))
        g.box(0, 2.88, 1.31, 3.5, .68, .06, DARK, skip="")
        for i in range(5):
            g.cyl(-1.2 + i * .6, 1.12, .75, .10, .22, [RED, "f0c14f", WHITE, TEAL, "f0bfa0"][i], 7)
        g.solid_box((0, 1.9, 0), (3.6, 1.7, 2.2), "wood")


def volleyball(x, z, dune):
    y = dune(x, z)
    for s in (-1, 1):
        g.cyl(x + s * 4.6, y - .3, z, .06, 2.7, WHITE, 6, solid="metal")
    g.poly([(x - 4.55, y + 1.3, z), (x + 4.55, y + 1.3, z), (x + 4.55, y + 2.3, z), (x - 4.55, y + 2.3, z)], WHITE, mat="net", uv=[(0, 0), (9.1, 0), (9.1, 1), (0, 1)])
    for k in (1.3, 2.3):
        g.box(x, y + k - .03, z, 9.1, .06, .03, WHITE, skip="")
    g.solid_box((x, y + 1.8, z), (9.1, 1.0, .06), "net")
    for a, b in (((-4.5, -8), (4.5, -8)), ((4.5, -8), (4.5, 8)), ((4.5, 8), (-4.5, 8)), ((-4.5, 8), (-4.5, -8))):
        n = 8
        for i in range(n):
            p = [np.array(a) + (np.array(b) - np.array(a)) * t / n for t in (i, i + 1)]
            q = [(x + v[0], z + v[1]) for v in p]
            ribbon(q[0], q[1], dune, "4f7fa8")


def ribbon(a, b, dune, col, w=.08):
    d = np.array([b[0] - a[0], b[1] - a[1]], float)
    d /= np.linalg.norm(d)
    n = np.array([-d[1], d[0]]) * w / 2
    P = lambda p, s: (p[0] + s * n[0], dune(p[0], p[1]) + .035, p[1] + s * n[1])
    g.poly([P(a, 1), P(b, 1), P(b, -1), P(a, -1)], col)


def beach_pitch(x, z, dune):
    y = dune(x, z)
    g.place("goal", x - 9.5, dune(x - 9.5, z), z, 90)
    g.place("goal", x + 9.5, dune(x + 9.5, z), z, -90)
    for a, b in (((-9.5, -6), (9.5, -6)), ((9.5, -6), (9.5, 6)), ((9.5, 6), (-9.5, 6)), ((-9.5, 6), (-9.5, -6)), ((0, -6), (0, 6))):
        n = 6
        for i in range(n):
            p = [np.array(a) + (np.array(b) - np.array(a)) * t / n for t in (i, i + 1)]
            ribbon((x + p[0][0], z + p[0][1]), (x + p[1][0], z + p[1][1]), dune, RED)
    for sx in (-9.5, 9.5):
        for sz in (-6, 6):
            g.cyl(x + sx, dune(x + sx, z + sz), z + sz, .03, 1.4, WHITE, 5)
            px, py, pz = x + sx, dune(x + sx, z + sz), z + sz
            g.poly([(px, py + 1.05, pz), (px + .5, py + 1.22, pz), (px, py + 1.4, pz)], RED, mat="cloth")


def lifeguard(x, z, y):
    with g.at(x, y, z, yaw=180):
        for sx in (-1, 1):
            for sz in (-1, 1):
                g.tube([(sx * 1.25, -.2, sz * 1.15), (sx * 1.0, 1.7, sz * .9)], .08, WHITE, 6)
                g.solid_cyl((sx * 1.1, .8, sz), .10, 1.9, "wood")
        g.box(0, 1.7, 0, 2.7, .14, 2.4, WOOD, skip="", pat=PLANK_X, solid="wood")
        g.box(0, 1.84, -.25, 2.1, 1.55, 1.7, WHITE, cell=1.2, solid="wood")
        g.box(0, 2.45, .61, 1.5, .65, .04, "2a3a45", mat="glass", skip="n")
        g.poly([(-1.5, 3.35, 1.3), (1.5, 3.35, 1.3), (1.5, 3.75, -.25), (-1.5, 3.75, -.25)], RED)
        g.poly([(1.5, 3.35, -1.5), (-1.5, 3.35, -1.5), (-1.5, 3.75, -.25), (1.5, 3.75, -.25)], RED)
        g.poly([(-1.5, 3.35, 1.3), (-1.5, 3.35, -1.5), (1.5, 3.35, -1.5), (1.5, 3.35, 1.3)], WHITE)
        for s in (-1.02, 1.02):
            g.poly([(s, 3.35, .6), (s, 3.35, -1.1), (s, 3.72, -.25)] if s < 0 else [(s, 3.35, -1.1), (s, 3.35, .6), (s, 3.72, -.25)], WHITE)
        for i in range(5):
            g.box(0, .2 + i * .33, 1.25 + (4 - i) * .13, .9, .05, .16, WOOD, skip="")
        g.cyl(1.1, 3.4, -.9, .03, 1.7, WHITE, 5)
        g.poly([(1.1, 4.7, -.9), (1.75, 4.85, -.9), (1.1, 5.05, -.9)], "f0c14f", mat="cloth")


def ferris(x, z):
    """Deck and frame; the wheel itself is a moving scene."""
    g.floor(x - 12, x + 12, 60, 73, .08, "d9cbb2", cell=2.5, pat=PLANK_X, thick=2.0, solid="wood", edge=KERB)
    g.grid((x - 12, -1.8, 73), (x + 12, -1.8, 73), (x + 12, .08, 73), (x - 12, .08, 73), "8a6a50", cell=2.5, pat=PLANK_X)
    for s in (-12, 12):
        q = [(x + s, -1.8, 73), (x + s, -1.8, 60), (x + s, .08, 60), (x + s, .08, 73)]
        g.grid(*(q if s > 0 else [q[1], q[0], q[3], q[2]]), "8a6a50", cell=2.5, pat=PLANK_Z)
    rail([(x - 12, 60), (x - 12, 73), (x + 12, 73), (x + 12, 60)], .08, 1.0, WHITE)
    for s in (-1, 1):
        for k in (-1, 1):
            g.tube([(x + k * 5.2, .08, z + s * 2.6), (x, 13.2, z + s * 1.25)], .20, WHITE, 8, gloss=.3)
            g.solid_cyl((x + k * 5.0, .9, z + s * 2.55), .32, 1.7, "metal")
        g.tube([(x - 2.9, 5.9, z + s * 2.0), (x + 2.9, 5.9, z + s * 2.0)], .10, WHITE, 6)
    g.tube([(x, 13.2, z - 1.6), (x, 13.2, z + 1.6)], .32, RED, 10)
    g.box(x, .08, z, 3.6, .55, 2.2, RED, top=WHITE, solid="wood")
    g.box(x + 6.6, .08, 62.4, 1.7, 2.3, 1.5, TEAL, solid="wood", cell=1.2)
    g.box(x + 6.6, 2.38, 62.4, 2.1, .14, 1.9, WHITE, skip="")
    marks["wheel"] = [x, 13.2, z, 11.2]
    light(x, 4.0, z + 1, 2.0, 13)


def pier():
    x0, x1, z1 = 28.0, 33.0, 112.0
    y = .085
    g.floor(x0, x1, 59.9, z1, y, "a77a55", cell=2.5, pat=PLANK_X, thick=.35, solid="wood")
    for s, x in ((-1, x0), (1, x1)):
        q = [(x, y - .35, 60), (x, y - .35, z1), (x, y, z1), (x, y, 60)]
        g.poly(q if s < 0 else [q[1], q[0], q[3], q[2]], "7a5540")
        rail([(x + s * -.12, 60.4), (x + s * -.12, z1)], y, 1.0, WHITE, step=2.6)
        for z in range(63, 112, 6):
            g.cyl(x - s * .5, -5.5, z, .22, 5.4, "6b4a38", 7, solid="wood")
    g.floor(22.5, 38.5, z1, 126, y, "a77a55", cell=2.5, pat=PLANK_X, thick=.35, solid="wood")
    for q in ([(22.5, z1), (22.5, 126)], [(38.5, 126), (38.5, z1)], [(22.5, 126), (38.5, 126)]):
        (ax, az), (bx, bz) = q
        g.poly([(ax, y - .35, az), (bx, y - .35, bz), (bx, y, bz), (ax, y, az)], "7a5540")
        rail(q, y, 1.0, WHITE, step=2.6)
    rail([(22.5, z1 + .05), (x0, z1 + .05)], y, 1.0, WHITE)
    rail([(x1, z1 + .05), (38.5, z1 + .05)], y, 1.0, WHITE)
    for x in (24, 30.5, 37):
        for z in (114, 120, 125):
            g.cyl(x, -5.5, z, .26, 5.4, "6b4a38", 7)
    lighthouse(30.5, 120.5, y)
    for z in (70, 84, 98):
        g.place("lamp", x0 + .35, y, z, 0)
        g.place("bench", x1 - .6, y, z + 5, -90)
    for x, yaw in ((24.2, 0), (36.8, 0)):
        g.place("bench", x, y, 124.6, 180)
        g.place("lamp", x, y, 113.0, -90)
    g.box(30.5, 3.2, 59.8, 5.6, .75, .18, NAVY, skip="")
    art("pier", 30.5, 3.575, 59.72, 5.4, .675, "n", .02, 1.0)
    art("pier", 30.5, 3.575, 59.88, 5.4, .675, "s", .02, 1.0)
    for x in (27.8, 33.2):
        g.cyl(x, .08, 59.8, .12, 3.9, WHITE, 8, solid="metal")
    light(30.5, 3.2, 74, 1.4, 9), light(30.5, 3.2, 96, 1.4, 9), light(30.5, 3.4, 116, 1.8, 10)
    crowd(24.6, 117, (20, 140)), crowd(35.6, 123, (60, 150), "talk", .1), crowd(36.7, 122.2, (35.6, 123), "talk", .1)


def lighthouse(x, z, y):
    g.cyl(x, y, z, 2.9, .5, "d8c8ac", 16, top="e8dcc4", solid="concrete")
    rows = [(2.05, 0), (1.9, 2.6), (1.76, 5.2), (1.62, 7.8), (1.48, 10.4)]
    g.lathe(x, y + .5, z, rows, WHITE, 16, cols=[WHITE, RED, WHITE, RED])
    g.solid_cyl((x, y + 6, z), 1.95, 12, "concrete")
    g.cyl(x, y + 10.9, z, 2.15, .22, DARK, 16, cap="tb")
    a = np.linspace(0, 2 * np.pi, 17)
    ringp = [(x + 2.05 * np.cos(t), z + 2.05 * np.sin(t)) for t in a]
    rail(ringp, y + 11.1, .9, DARK, solid=False, step=9)
    g.cyl(x, y + 11.1, z, 1.05, 1.7, "fff0cf", 12, mat="glow", cap="")
    for i in range(6):
        t = i * np.pi / 3
        g.box(x + 1.06 * np.cos(t), y + 11.1, z + 1.06 * np.sin(t), .07, 1.7, .07, DARK)
    g.lathe(x, y + 12.8, z, [(1.45, 0), (.9, .75), (.25, 1.2), (0, 1.5)], RED, 14)
    g.box(x, y + .5, z - 1.98, 1.0, 2.0, .15, "5b4334", skip="")
    marks["beam"] = [x, y + 11.9, z]


# --- C: skatepark -----------------------------------------------------------------------------------------------------
def quarter(x, z0, z1, h, r, face, deck=1.6):
    """Quarter pipe along z; face 'e' = the slope faces east."""
    s = 1 if face == "e" else -1
    n = 9
    a = np.linspace(0, np.arccos(1 - h / r), n)  # from flat to lip
    pts = [(r * np.sin(t), r * (1 - np.cos(t))) for t in a]
    w = pts[-1][0]
    P = lambda u, y, z: (x + s * (w - u), .08 + y, z)
    faces, sid = [], g.smooth()
    for (u0, y0), (u1, y1) in zip(pts, pts[1:]):
        for k in range(max(1, int((z1 - z0) / 4))):
            m = max(1, int((z1 - z0) / 4))
            za, zb = z0 + (z1 - z0) * k / m, z0 + (z1 - z0) * (k + 1) / m
            q = [P(u0, y0, zb), P(u0, y0, za), P(u1, y1, za), P(u1, y1, zb)]
            q = q if s > 0 else q[::-1]
            g.poly(q, "c9c5bd", pat=SPECKLE, sid=sid)
            faces.append(q)
    d = [P(w, h, z1), P(w, h, z0), P(w + deck, h, z0), P(w + deck, h, z1)]
    d = d if s > 0 else d[::-1]
    g.grid(*d, "d6d2c9", cell=2.5, pat=SPECKLE)
    back = [P(w + deck, h, z1), P(w + deck, h, z0), P(w + deck, 0, z0), P(w + deck, 0, z1)]
    back = back if s > 0 else back[::-1]
    g.grid(*back, "a9a49a", cell=2.5, pat=SPECKLE)
    faces += [d, back]
    for z, flip in ((z1, s > 0), (z0, s < 0)):
        side = [P(u, y, z) for u, y in pts] + [P(w + deck, h, z), P(w + deck, 0, z)]
        for i in range(1, len(side) - 1):
            t = [side[-1], side[i - 1], side[i]]
            t = t if flip else t[::-1]
            g.poly(t, "a9a49a", pat=SPECKLE)
            faces.append(t)
    g.solid_mesh(faces, "concrete")
    g.tube([P(w, h + .02, z0), P(w, h + .02, z1)], .035, "c8ccd0", 6, gloss=.8)


def ramp(x0, x1, z0, z1, y0, y1, col="c9c5bd", solid="concrete"):
    """Slope rising along x from y0 at x0 to y1 at x1."""
    b = .02
    p = [(x0, y0), (x0, b), (x1, b), (x1, y1)] if x0 < x1 else [(x1, y1), (x1, b), (x0, b), (x0, y0)]
    p = [q for i, q in enumerate(p) if q != p[i - 1]]
    g.prism(p, z0, z1, col, pat=SPECKLE, cell=2.5, solid=solid)


def skatepark():
    patch(54, 104.5, -7, 35.5, "bdb8ae", SPECKLE, cell=2.5, edge="8f8a81")
    quarter(56.6, 3, 27, 1.55, 2.2, "e")
    quarter(102.4, -3, 13, 1.55, 2.2, "w")
    # funbox
    cx, cz = 75, 13
    g.box(cx, .08, cz, 3.2, .72, 4.0, "d6d2c9", pat=SPECKLE, solid="concrete", cell=2.0)
    ramp(cx - 4.6, cx - 1.6, cz - 2, cz + 2, .10, .80)
    ramp(cx + 4.6, cx + 1.6, cz - 2, cz + 2, .10, .80)
    g.box(cx, .80, cz - 1.65, 3.2, .34, .55, RED, top=WHITE, solid="concrete")
    # raised street section with steps, hubbas and a rail
    g.floor(62, 97, -6.6, -.5, .98, "d6d2c9", cell=2.5, pat=SPECKLE, thick=.95)
    for q in ([(97, -.5), (97, -6.6)], [(97, -6.6), (62, -6.6)], [(62, -6.6), (62, -.5)], [(62, -.5), (77, -.5)], [(83, -.5), (97, -.5)]):
        (ax, az), (bx, bz) = q
        g.grid((ax, .05, az), (bx, .05, bz), (bx, .98, bz), (ax, .98, az), "a9a49a", cell=2.5, pat=SPECKLE)
    stairs(77, 83, 1.9, -.5, .10, .98, "d6d2c9", 6)
    for x in (76.75, 83.25):
        p = [(x - .25, .08, 2.6), (x + .25, .08, 2.6), (x + .25, .45, 2.6), (x - .25, .45, 2.6), (x - .25, .08, -.6), (x + .25, .08, -.6), (x + .25, 1.36, -.6), (x - .25, 1.36, -.6)]
        for f in ((0, 1, 2, 3), (1, 5, 6, 2), (4, 0, 3, 7), (3, 2, 6, 7), (5, 4, 7, 6)):
            g.poly([p[i] for i in f], TEAL if f != (3, 2, 6, 7) else WHITE)
        g.solid_hull(p, "concrete")
    g.tube([(80, .85, 2.5), (80, 1.72, -.4), (80, 1.74, -1.4)], .035, "c8ccd0", 6, gloss=.8)
    for z, y0, y1 in ((2.2, .1, .92), (-.9, .98, 1.72)):
        g.box(80, y0, z, .05, y1 - y0, .05, METAL)
    g.solid_hull([(80 + o, y, z) for o in (-.05, .05) for y, z in ((.8, 2.5), (.9, 2.5), (1.67, -.4), (1.77, -.4))], "metal")
    with g.at(0, 0, 0):
        ramp(57.0, 62.0, -6.6, -.5, .10, .98)
    g.solid_hull([(97, .98, -6.6), (97, .98, -.5), (97, .0, -6.6), (97, .0, -.5), (101, .10, -6.6), (101, .10, -.5)], "concrete")
    g.poly([(101, .10, -.5), (101, .10, -6.6), (97, .98, -6.6), (97, .98, -.5)], "c9c5bd", pat=SPECKLE)
    g.poly([(97, .05, -.5), (101, .10, -.5), (97, .98, -.5)], "a9a49a", pat=SPECKLE)
    bowl(91.5, 24.2, 7.6)
    # ledges, rails, pads
    g.box(66.5, .08, 6.4, 5.0, .42, .8, "c9c5bd", top=RED, solid="concrete", cell=2.5)
    g.box(75, .08, 27.4, 5.4, .22, 2.4, "d6d2c9", solid="concrete", cell=2.5, pat=SPECKLE)
    g.tube([(66, .52, 20.6), (73, .52, 20.6)], .04, "c8ccd0", 6, gloss=.8)
    for x in (66.4, 72.6):
        g.box(x, .08, 20.6, .06, .44, .06, METAL)
    g.solid_box((69.5, .50, 20.6), (7, .09, .09), "metal")
    # back wall with the long painting
    g.box(79, .08, 35.0, 42, 2.7, .35, "d9d4ca", solid="concrete", cell=2.6)
    for i in range(3):
        art("mural_strip", 65.0 + i * 13.95, 1.50, 34.80, 13.6, 2.27, "n", .03)
    g.place("container_yellow", 58.2, .08, 31.6, 90)
    art("shop10", 59.45, 2.05, 31.6, 3.4, .64, "e", .06)
    row("bench", [(62.6, 32.8), (66.6, 32.8), (99.2, 33.2)], 180, y=.10)
    row("bin", [(64.6, 33.2), (101.6, 16)], y=.10)
    for x, z, k in ((106.5, -4, "palm1"), (106.5, 6, "palm3"), (106.5, 18, "palm2"), (106.5, 30, "palm1"), (52.2, 0, "tree1"), (52.2, 12, "tree2"), (52.2, 24, "tree1")):
        g.place(k, x, .08, z, rng.uniform(0, 360))
    for x, z, yaw in ((55.6, -5.8, 135), (103.4, -6, -135), (103.4, 34, -45), (55.6, 28.4, 45)):
        g.place("floodlight", x, .08, z, yaw)
    light(70, 6.5, 12, 3.0, 20, "ffe2bd"), light(91, 6.5, 22, 3.0, 20, "ffe2bd"), light(84, 6.0, -3, 2.0, 15, "ffe2bd")
    # around it
    building(108.5, 119, -8, 14, 3, CREAM, 0, {"w": [10, 5]}, balconies="")
    building(108.5, 119, 17, 37, 2, TERRA, 2, {"w": [7, 9]}, roof="hip")
    building(90, 118, -33, -13, 4, SKY, 1, {"s": [2, 6], "w": [4]})
    patch(53, 86, -33, -11, "6a6e76", ASPHALT, cell=3.0, edge=KERB)
    for i in range(10):
        g.line(55 + i * 3.1, -32, 55 + i * 3.1, -27, .105, .10, "e9e2d2")
        g.line(55 + i * 3.1, -17, 55 + i * 3.1, -12, .105, .10, "e9e2d2")
    cs = [n for n in wp.PROPS if n.startswith("car_")]
    for i, (k, z) in enumerate(((0, -29.5), (2, -29.5), (3, -29.5), (6, -29.5), (1, -14.5), (4, -14.5), (7, -14.5))):
        g.place(cs[(i * 2) % len(cs)], 56.55 + k * 3.1, .10, z, 0 if z < -20 else 180)
    g.place("lamp", 70, .10, -22, 0), g.place("lamp", 70, .10, -22, 180)
    for x, z, lx, lz, a in ((60.2, -8.4, 80, 0, "idle"), (88, -4, 80, 6, "clap"), (90, -4.4, 80, 6, "cheer"), (99.4, 31.6, 91, 24, "cheer"), (98.2, 32, 91, 24, "clap"), (66.6, 31.2, 75, 20, "idle")):
        crowd(x, z, (lx, lz), a, .98 if z < 0 and x > 62 else .1)
    walk((51.4, -34.5), (51.4, 37.6), (106.0, 37.6), (107.4, 37), (107.4, -10), (88, -9.6), (87.6, -34.6))


def bowl(cx, cz, r):
    """Crater: an easy bank outside, a curved wall inside."""
    rows = [(r, .02), (r - 2.6, 1.05), (r - 2.95, 1.12), (r - 3.2, 1.02), (r - 3.5, .72), (r - 3.95, .40), (r - 4.6, .17), (r - 5.4, .10), (0, .10)]
    n = 32
    a = 2 * np.pi * (np.arange(n) + .5) / n
    faces, sid = [], g.smooth()
    for k, ((r0, y0), (r1, y1)) in enumerate(zip(rows, rows[1:])):
        c = ["b8b3a9", "e8e2d5", "8fb7bb", "8fb7bb", "8fb7bb", "8fb7bb", "8fb7bb", "8fb7bb"][k]
        for i in range(n):
            j = (i + 1) % n
            p = lambda q, y, t: (cx + q * np.cos(a[t]), .08 + y, cz + q * np.sin(a[t]))
            q = [p(r0, y0, j), p(r0, y0, i), p(r1, y1, i), p(r1, y1, j)]
            q = q if r1 > 0 else q[:3]
            g.poly(q, c, pat=SPECKLE, sid=sid + (k == 0) * 0)
            faces.append(q)
    g.solid_mesh(faces, "concrete")


# --- D: cage ----------------------------------------------------------------------------------------------------------
CAGE = (-91.0, -65.0, 2.0, 18.0)


def cage():
    x0, x1, z0, z1 = CAGE
    patch(-101, -55, -4.5, 23.5, "8d8f94", ASPHALT, cell=2.5, edge=KERB)
    g.floor(x0, x1, z0, z1, .13, "37789f", cell=2.0, pat=SPECKLE, solid="court", thick=.12, edge="2b5f80", bevel=.04)
    cx, cz, y = (x0 + x1) / 2, (z0 + z1) / 2, .136
    for a, b in ((x0 + .5, x0 + 4.4), (x1 - 4.4, x1 - .5)):
        g.grid((a, y, cz + 3.6), (b, y, cz + 3.6), (b, y, cz - 3.6), (a, y, cz - 3.6), "dc6c4b", cell=2.0, pat=SPECKLE)
        for q in ((a, cz - 3.6, b, cz - 3.6), (a, cz + 3.6, b, cz + 3.6), ((b if a < cx else a), cz - 3.6, (b if a < cx else a), cz + 3.6)):
            g.line(*q, y + .006, .09, WHITE)
    for q in ((x0 + .5, z0 + .5, x1 - .5, z0 + .5), (x0 + .5, z1 - .5, x1 - .5, z1 - .5), (x0 + .5, z0 + .5, x0 + .5, z1 - .5), (x1 - .5, z0 + .5, x1 - .5, z1 - .5), (cx, z0 + .5, cx, z1 - .5)):
        g.line(*q, y + .003, .09, WHITE)
    g.disc(cx, y + .006, cz, 3.1, "f0c14f", segs=40)
    g.disc(cx, y + .009, cz, 2.95, "37789f", segs=40)
    emblem(cx, cz, 1.7, y + .012)
    H, B = 4.2, 1.0
    gap = 1.5
    fence([(x0, z0), (x1, z0)], .1, H, board=B, board_c="f3efe6")
    fence([(x0, z1), (x1, z1)], .1, H, board=B, board_c="f3efe6")
    for x in (x0, x1):
        fence([(x, z0), (x, cz - gap - 3.4)], .1, H, board=B, board_c=TEAL)
        fence([(x, z1), (x, cz + gap + 3.4)], .1, H, board=B, board_c=TEAL)
    for s, x in ((-1, x0), (1, x1)):  # goal recess in the end walls, gates beside the goals
        for t in (-1, 1):
            fence([(x + s * 1.3, cz + t * 1.7), (x, cz + t * 1.7)], .1, 2.4, board=.6, board_c=TEAL)
            g.box(x, .1, cz + t * 3.25, .12, 3.0, .12, DARK)
        fence([(x + s * 1.3, cz - 1.7), (x + s * 1.3, cz + 1.7)], .1, 2.4, board=.6, board_c=TEAL)
        fence([(x, cz - 1.7), (x, cz + 1.7)], 2.5, H - 2.4, solid=True)
        g.place("goal", x - s * .02, .13, cz, 90 if s < 0 else -90)
        for t in (-1, 1):
            g.tube([(x, 3.1, cz + t * 1.7), (x, 3.1, cz + t * 4.9)], .04, DARK, 5)
    for x, z, yaw in ((x0 - 1.2, z0 - 1.2, 45), (x1 + 1.2, z0 - 1.2, -45), (x0 - 1.2, z1 + 1.2, 135), (x1 + 1.2, z1 + 1.2, -135)):
        g.place("floodlight", x, .1, z, yaw)
    for x in (-85, -78, -71):
        g.place("bleacher", x, .1, z0 - 2.6, 0)
        g.place("bleacher", x, .1, z1 + 2.6, 180)
    for i, (x, dz) in enumerate(((-86.4, .55), (-84.6, -.07), (-83.6, .55), (-79, .55), (-77.4, -.07), (-76.6, -.69), (-72, .55), (-70.2, -.07), (-69.4, .55))):
        h = {.55: .48, -.07: .86, -.69: 1.24}[dz]
        crowd(x, z0 - 2.6 + dz, (cx, cz), ["cheer", "idle", "clap"][i % 3], h)
        if i % 2:
            crowd(x + .6, z1 + 2.6 - dz, (cx, cz), ["clap", "cheer", "idle"][i % 3], h)
    light(cx - 7, 7.5, cz, 4.0, 19, "fff0d8"), light(cx + 7, 7.5, cz, 4.0, 19, "fff0d8")
    # yard
    h = building(-119, -104, -9, 31, 2, BRICKC, 3, base=BRICKC, clutter=True)
    g.box(-103.96, .9, 11, .08, 6.9, 13.6, "26364c", skip="w")
    art("mural_cage", -103.92, 4.35, 11, 13.2, 6.6, "e", .03)
    g.place("container_red", -97.4, .1, -2.2, 0)
    g.place("container_teal", -58.6, .1, 21.0, 0)
    g.place("container_yellow", -58.2, 2.72, 21.1, 6)
    g.place("container_teal", -59.4, .1, -2.2, 0)
    g.box(-59.4, 2.72, -2.2, 6.2, .10, 2.6, WOOD, skip="", pat=PLANK_X, solid="wood")
    art("shop9", -59.4, 1.55, -.98, 4.2, .79, "s", .07, 1.0)
    for i, x in enumerate((-55.4, -54.5, -53.6)):  # steps up to the deck
        for k in range(3 - i):
            g.place("crate", x, .08 + .8 * k, -2.9, 0)
    for x, z in ((-62.6, 24.4), (-99, 20)):
        g.place("pallet", x, .1, z, rng.uniform(0, 90))
    g.place("vending", -63.6, .1, -3.0, 0)
    g.place("speaker", -92.6, .1, 20.4, 140)
    row("bin", [(-62.8, 6), (-93.4, 0)], y=.1)
    row("bollard", [(-52.6, -2 + i * 3.2) for i in range(8)])
    # homes to the north, garden between
    building(-118, -98, -33, -16, 4, PEACH, 0, {"n": [1, 7]}, balconies="s")
    building(-94, -75, -33, -16, 3, WHITE, 0, {"n": [8, 0]}, balconies="s", roof="hip")
    building(-71, -53, -33, -15, 4, CORAL, 2, {"n": [6], "e": [3]}, balconies="s")
    patch(-101, -66, -13.6, -5.8, LAWN, GRASS, "grass", cell=2.0, edge="7a9a55")
    for x, z, k in ((-98, -11.6, "tree1"), (-90, -8, "tree2"), (-82, -11.8, "olive"), (-74, -8, "tree1"), (-68.4, -11.6, "tree3")):
        g.place(k, x, .09, z, rng.uniform(0, 360))
    for i in range(16):
        g.place(["bush", "grass_tuft", "flowers"][i % 3], rng.uniform(-100, -67), .1, rng.choice([-13.0, -6.4]) + rng.uniform(-.2, .2), rng.uniform(0, 360))
    row("bench", [(-94, -9.8), (-78, -9.8)], 0, y=.1)
    # south side: parking and trees
    for i, x in enumerate((-96, -84, -72, -60)):
        tree_bed(x, 33.5, ["tree1", "tree3", "tree2", "tree1"][i])
    row("bench", [(-90, 34), (-78, 34), (-66, 34)], 0)
    g.place("notice", -64.6, .08, 28.4, 0)
    row("bicycle", [(-69, 28.4), (-68.2, 28.5), (-67.4, 28.4)], 0)
    walk((-51.6, -34.5), (-51.6, 37.8), (-101.8, 37.8), (-101.8, 25.6), (-62, 25.6), (-54, 25.6))
    walk((-73, -34.6), (-73, -14.6), (-52, -13.6), (-52, -34.6))


# --- E: rooftop ---------------------------------------------------------------------------------------------------------
ROOF = (58.0, 86.0, -82.0, -54.0, 9.6)


def rooftop():
    x0, x1, z0, z1, h = ROOF
    walls = {"s": ((x0, z1), (x1, z1)), "n": ((x1, z0), (x0, z0)), "e": ((x1, z1), (x1, z0)), "w": ((x0, z0), (x0, z1))}
    for f, ((ax, az), (bx, bz)) in walls.items():
        g.grid((ax, 0, az), (bx, 0, bz), (bx, 3.2, bz), (ax, 3.2, az), rgb(BRICKC) * .8, cell=2.0, pat=BRICK)
        n = 9
        g.grid((ax, 3.2, az), (bx, 3.2, bz), (bx, 9.6, bz), (ax, 9.6, az), rgb(BRICKC) * 1.15, cell=3.2, mat="facade", uv=[(0, 0), (n, 0), (n, 2), (0, 2)], uv2=(28 / n, 3.37))
    ring(72, h - .3, -68, 28, 28, .18, .32, STONE)
    ring(72, 3.0, -68, 28, 28, .10, .24, STONE)
    for i, s in enumerate((9, 2, 5)):
        shopfront(62.8 + i * 9.2, z1, 8.0, "s", s)
    g.solid_box((72, h / 2 - .05, -68), (28, h - .1, 28), "concrete")
    g.floor(x0, x1, z0, z1, h, "a9a298", cell=2.0, pat=SPECKLE, thick=.4)
    # parapet with a gap at the stairs (west) and at the bridge (east)
    t = .3
    for ax, az, bx, bz in ((x0, z0, x1, z0 + t), (x0, z1 - t, x1, z1), (x0, z0 + t, x0 + t, -77.6), (x0, -75.0, x0 + t, z1 - t), (x1 - t, z0 + t, x1, -70.4), (x1 - t, -68.2, x1, z1 - t)):
        g.box((ax + bx) / 2, h, (az + bz) / 2, bx - ax, 1.0, bz - az, BRICKC, top=STONE, solid="concrete", cell=2.4, pat=BRICK)
    # court
    y = h + .012
    g.grid((63, y, -59), (81, y, -59), (81, y, -75), (63, y, -75), "4f4a63", cell=2.0, pat=SPECKLE)
    for i, (r, c) in enumerate(((5.6, "e0694a"), (5.45, "5d5777"), (3.6, "f0c14f"), (3.45, "4f4a63"))):
        g.disc(72, y + .004 + i * .003, -67, r, c, segs=44)  # closer layers of paint flicker in the distance
    emblem(72, -67, 2.2, y + .017)
    for q in ((63, -59, 81, -59), (81, -59, 81, -75), (81, -75, 63, -75), (63, -75, 63, -59)):
        g.line(*q, y + .006, .10, WHITE)
    for a, b in (((60, -57), (84, -57)), ((60, -79), (84, -79)), ((60, -57), (60, -79)), ((84, -57), (84, -79))):
        string_lights((a[0], h + 3.6, a[1]), (b[0], h + 3.6, b[1]), 15, 1.0)
    string_lights((60, h + 3.6, -57), (84, h + 3.6, -79), 19, 1.3)
    string_lights((60, h + 3.6, -79), (84, h + 3.6, -57), 19, 1.3)
    for x in (60, 84):
        for z in (-57, -79):
            g.box(x, h, z, .7, .35, .7, WOOD, solid="wood")
            g.cyl(x, h, z, .06, 3.7, DARK, 6, solid="metal")
    g.place("water_tower", 82.4, h, -80.0 + 1.2, 0)
    with g.at(72, h, -80.6):  # stage
        g.box(0, 0, 0, 7.0, .45, 2.4, WOOD, pat=PLANK_X, solid="wood")
        g.box(0, .45, .1, 2.0, .95, .75, "2c3038", solid="wood")
        g.box(0, 1.40, .1, 2.1, .06, .85, DARK, skip="")
        g.poly([(-2.6, 2.6, -.62), (2.6, 2.6, -.62), (2.6, 3.68, -.62), (-2.6, 3.68, -.62)], "ffffff", mat="art", uv=uv("rooftop"), uv2=(0, 6.0))
        g.box(0, 2.5, -.72, 5.4, 1.3, .14, DARK, skip="")
        for x in (-2.4, 2.4):
            g.box(x, .4, -.72, .10, 2.2, .10, DARK)
    g.place("speaker", 68.4, h + .45, -80.4, 0), g.place("speaker", 75.6, h + .45, -80.4, 0)
    for x, z, yaw in ((60.3, -62, 90), (60.3, -67, 90), (83.7, -62, -90), (66, -56.0, 180), (78, -56.0, 180)):
        g.place("sofa", x, h, z, yaw)
    for x, z in ((60.2, -59.2), (60.3, -70.4), (83.8, -58.8), (70.4, -55.7), (74, -55.7)):
        g.place("planter", x, h, z, 0 if z > -56 else 90)
    g.place("ac_unit", 62.2, h, -80.6, 0), g.place("ac_unit", 64.0, h, -80.6, 0), g.place("vent", 79, h, -80.6)
    g.box(83.2, h, -73.6, 3.6, 2.6, 3.4, BRICKC, top=STONE, solid="concrete", cell=1.7, pat=BRICK)
    art("mural_sun", 81.4, h + 1.35, -73.6, 2.3, 2.3, "w", .02)
    light(66, h + 3.2, -62, 2.2, 13), light(78, h + 3.2, -72, 2.2, 13), light(72, h + 2.4, -78.5, 1.8, 9, "ff9a6a")
    for x, z, a in ((61.6, -63.2, "cheer"), (61.4, -66, "clap"), (82.2, -61, "cheer"), (69.2, -57.4, "idle"), (74.8, -57.2, "cheer"), (63.8, -77, "clap"), (79.6, -77.2, "idle")):
        crowd(x, z, (72, -67), a, h)
    crowd(72, -80.9, (72, -67), "cheer", h + .45)
    # stairs up the west wall, two flights
    for za, zb, ya, yb in ((-55.5, -64.0, .08, 4.84), (-66.2, -74.7, 4.84, h)):
        stairs(55.2, 57.7, za, zb, ya, yb, "8f959c", 24, rail=(55.28,))
    g.box(56.45, 4.60, -65.1, 2.5, .24, 2.2, "8f959c", skip="", solid="metal")
    g.box(56.45, h - .24, -76.3, 2.5, .24, 3.2, "8f959c", skip="", solid="metal")
    rail([(55.28, -64.0), (55.28, -66.2)], 4.84)
    rail([(55.28, -74.7), (55.28, -77.85), (57.9, -77.85)], h)
    for z in (-65.1, -70.4, -76.3):
        g.box(55.4, 0, z, .22, 4.7 if z == -65.1 else 6.9 if z == -70.4 else h - .2, .22, DARK)
    art("way4", 56.4, 2.3, -54.6, 1.4, .35, "s", .0)
    g.cyl(55.0, .08, -54.6, .05, 2.6, DARK, 6)
    # neighbouring roof, reached over planks
    x2, x3, za, zb, h2 = 89.0, 107.0, -82.0, -58.0, 8.8
    for f, ((ax, az), (bx, bz)) in {"s": ((x2, zb), (x3, zb)), "n": ((x3, za), (x2, za)), "e": ((x3, zb), (x3, za)), "w": ((x2, za), (x2, zb))}.items():
        w = abs(bx - ax) + abs(bz - az)
        n = int(round(w / 2.9))
        g.grid((ax, 0, az), (bx, 0, bz), (bx, 2.4, bz), (ax, 2.4, az), rgb(MUSTARD) * .8, cell=2.0)
        g.grid((ax, 2.4, az), (bx, 2.4, bz), (bx, 8.8, bz), (ax, 8.8, az), MUSTARD, cell=3.2, mat="facade", uv=[(0, 0), (n, 0), (n, 2), (0, 2)], uv2=(w / n, .61))
    g.solid_box(((x2 + x3) / 2, h2 / 2, (za + zb) / 2), (x3 - x2, h2, zb - za), "concrete")
    g.grid((x2, h2, zb), (x3, h2, zb), (x3, h2, za), (x2, h2, za), "b9b1a4", cell=2.4, pat=SPECKLE)
    ring((x2 + x3) / 2, h2 - .2, (za + zb) / 2, x3 - x2, zb - za, .16, .28, WHITE)
    for ax, az, bx, bz in ((x2, za, x3, za + t), (x2, zb - t, x3, zb), (x2, za + t, x2 + t, -70.6), (x2, -68.0, x2 + t, zb - t), (x3 - t, za + t, x3, zb - t)):
        g.box((ax + bx) / 2, h2, (az + bz) / 2, bx - ax, .9, bz - az, MUSTARD, top=WHITE, solid="concrete", cell=2.4)
    p = [(85.7, h + .06), (85.7, h - .06), (89.4, h2 - .02), (89.4, h2 + .10)]
    for z in (-69.9, -69.3, -68.7):
        g.prism(p, z - .26, z + .26, WOOD, pat=PLANK_X)
    g.solid_hull([(a, b, z) for a, b in p for z in (-70.2, -68.4)], "wood")
    for x, z, k in ((92, -79, "solar"), (94.4, -79, "solar"), (96.8, -79, "solar"), (104.5, -62, "ac_unit"), (104.5, -65, "ac_unit"), (99, -61, "skylight"), (92.2, -61.5, "vent"), (103, -79.6, "antenna")):
        g.place(k, x, h2, z, 180 if k == "solar" else 90)
    for x, z in ((96, -70), (97.4, -70.6)):
        g.place("lounger", x, h2, z, 160)
    g.place("umbrella_teal", 98.8, h2, -70, 0)
    g.place("planter", 101.5, h2, -74, 90)
    light(97, h2 + 2.6, -70, 1.4, 9)
    # back yard climb: crates to a low annex
    g.box(88.0 - .9, 0, -86.5, 9.0, 3.2, 5.6, CREAM, top="b9b1a4", solid="concrete", cell=2.4)
    for i, (x, n) in enumerate(((81.4, 3), (80.5, 2), (79.6, 1))):
        for k in range(n):
            g.place("crate", x, .08 + .8 * k, -86.0, 0)
    walk((53.4, -46.0), (87.6, -46.0), (87.6, -51.8), (53.4, -51.8))


# --- F: training grounds ---------------------------------------------------------------------------------------------------
PITCH_RECT = (-108.0, -66.0, -92.0, -62.0)


def training():
    x0, x1, z0, z1 = PITCH_RECT
    patch(x0 - 3, x1 + 3, z0 - 3, z1 + 3, "c4745a", SPECKLE, cell=3.0, edge=KERB)
    g.floor(x0, x1, z0, z1, .12, PITCH, cell=3.0, pat=TURF, solid="grass", thick=.12, edge="4a8a50", bevel=.03)
    cx, cz, y = (x0 + x1) / 2, (z0 + z1) / 2, .126
    for q in ((x0 + .6, z0 + .6, x1 - .6, z0 + .6), (x0 + .6, z1 - .6, x1 - .6, z1 - .6), (x0 + .6, z0 + .6, x0 + .6, z1 - .6), (x1 - .6, z0 + .6, x1 - .6, z1 - .6), (cx, z0 + .6, cx, z1 - .6)):
        g.line(*q, y, .10, WHITE)
    g.disc(cx, y + .001, cz, 4.1, WHITE, 4.0, 40)
    for s, x in ((1, x0 + .6), (-1, x1 - .6)):
        for q in ((x, cz - 6, x + s * 5.5, cz - 6), (x, cz + 6, x + s * 5.5, cz + 6), (x + s * 5.5, cz - 6, x + s * 5.5, cz + 6)):
            g.line(*q, y, .10, WHITE)
    for z in (-3.0, -2.2, -1.4):
        g.line(x0 - 2.6, z0 + z + .3, x1 + 2.6, z0 + z + .3, .108, .06, WHITE)
    # target wall on the west end
    g.box(x0 + 1.6, .12, cz, .3, 3.4, 11.0, "f3efe6", top=RED, solid="wood", cell=2.0)
    marks["targets"] = []
    for z, yy, r in ((-3.9, .85, .62), (-1.3, 2.3, .62), (1.3, .85, .62), (3.9, 2.3, .62), (-3.9, 2.55, .42), (3.9, .75, .42)):
        art("target", x0 + 1.75, .12 + yy, cz + z, r * 2, r * 2, "e", .02)
        marks["targets"].append([x0 + 1.77, .12 + yy, cz + z, r])
    for x, z in ((-74, -90), (-70, -90)):
        g.place("rebound", x, .12, z, 0)
    g.place("goal", x1 - 2.2, .12, cz + 5, -90), g.place("goal_mini", x1 - 2.4, .12, cz - 4, -90), g.place("goal_mini", cx, .12, z1 - 1.6, 180), g.place("goal_mini", cx + 8, .12, z0 + 1.6, 0)
    for i in range(7):  # slalom
        g.place("cone", -96 + i * 2.2, .12, -66.4 + (i % 2) * 1.2, 0)
    for i in range(6):
        a = i * np.pi / 3
        g.place("cone", cx + 3.2 * np.cos(a) + 12, .12, cz + 3.2 * np.sin(a), 0)
    for x, z, yaw in ((x0 - 1.8, z0 - 1.8, 45), (x1 + 1.8, z0 - 1.8, -45), (x0 - 1.8, z1 + 1.8, 135), (x1 + 1.8, z1 + 1.8, -135)):
        g.place("floodlight", x, .1, z, yaw)
    light(cx - 11, 7.5, cz, 3.6, 22, "fff0d8"), light(cx + 11, 7.5, cz, 3.6, 22, "fff0d8")
    fence([(x0 - 3, z1 + 3), (x0 - 3, z0 - 3), (x1 + 3, z0 - 3)], .08, 3.2)
    fence([(x1 + 3, z0 - 3), (x1 + 3, cz - 2)], .08, 3.2)
    fence([(x1 + 3, cz + 3), (x1 + 3, z1 + 3)], .08, 1.2)
    rail([(x0 - 3, z1 + 3), (-92.5, z1 + 3)], .08, .95, WHITE)
    rail([(-88, z1 + 3), (-73, z1 + 3)], .08, .95, WHITE)
    for x in (-104, -98):
        g.place("bleacher", x, .1, z1 + 1.6, 180)
    # clubhouse
    building(-117, -101, -56, -47, 1, WHITE, 1, {"n": [9]}, trim=RED)
    art("board", -90.2, 1.75, -57.9, 3.6, 1.8, "s", .05)
    g.box(-90.2, .85, -57.94, 3.8, 2.0, .08, DARK, skip="")
    for x in (-91.6, -88.8):
        g.box(x, .08, -57.98, .10, 2.0, .10, DARK)
    g.solid_box((-90.2, 1.2, -57.95), (3.8, 2.4, .2), "wood")
    patch(-99, -53, -56.4, -47.5, LAWN, GRASS, "grass", cell=2.5, edge="7a9a55")
    patch(-83, -78, -58.8, -44.6, "d9cbb2", PAVER, y=.13, cell=2.0)
    for x, z, k in ((-96, -52, "tree2"), (-89, -50, "tree1"), (-86, -54.6, "olive"), (-74.6, -53, "tree1"), (-68, -50, "tree3"), (-61, -53.6, "tree2"), (-56, -49.6, "tree1"), (-58, -62, "tree2"), (-58.6, -72, "tree1"), (-58, -82, "tree3"), (-59, -92, "tree1")):
        g.place(k, x, .09, z, rng.uniform(0, 360))
    for i in range(20):
        g.place(["bush", "flowers", "grass_tuft", "grass_tuft"][i % 4], rng.uniform(-98, -54), .1, rng.uniform(-56, -48), rng.uniform(0, 360))
    row("bench", [(-85, -51), (-76, -51), (-66, -52)], 180, y=.1)
    g.place("notice", -76.2, .1, -46.6, 0)
    for x, z, a in ((-104.6, -60.0, "idle"), (-98.6, -60.0, "clap"), (-97.2, -60.0, "cheer")):
        crowd(x, z, (cx, cz), a, .48)
    crowd(-72, -87.6, (-73.6, -90), "idle", .12)
    walk((-80.6, -46), (-80.6, -57.4), (-62.8, -57.6), (-62.8, -97), (-61.8, -97), (-61.8, -46.4))


# --- north side and beyond ---------------------------------------------------------------------------------------------------
def north():
    building(-50, -33, -62, -47, 4, SAGE, 0, {"s": [5, 6]}, balconies="s")
    building(-30, -14, -62, -47, 5, CREAM, 2, {"s": [2, 1]}, balconies="e")
    building(16, 33, -62, -47, 4, PEACH, 0, {"s": [9, 8]}, balconies="s")
    building(36, 51, -62, -47, 3, WHITE, 1, {"s": [4]})
    # pocket park
    patch(-11, 13, -64, -46.4, LAWN, GRASS, "grass", cell=2.0, edge="7a9a55")
    patch(-.8, 2.8, -64, -46.2, "d9cbb2", PAVER, y=.12, cell=2.0)
    g.disc(1, .125, -56, 4.4, "d9cbb2", segs=28, pat=PAVER)
    g.solid_cyl((1, .02, -56), 4.4, .2, "concrete")
    g.lathe(1, .12, -56, [(1.0, 0), (1.0, .7), (.8, .8), (.8, 1.1), (0, 1.1)], "d8c8ac", 10, sharp=True)
    g.solid_cyl((1, .7, -56), 1.0, 1.2, "concrete")
    g.blob(1, 1.95, -56, .62, .62, .62, "c39a4a", rings=8, segs=12)
    for a in range(3):
        t = a * np.pi / 3
        g.tube([(1 + .66 * np.cos(q) * np.cos(t), 1.95 + .66 * np.sin(q), -56 + .66 * np.cos(q) * np.sin(t)) for q in np.linspace(0, 2 * np.pi, 13)], .035, "8f6f30", 4, cap=False)
    row("bench", [(-2.6, -56), (4.6, -56)], lambda i: (90, -90)[i], y=.12)
    for x, z, k in ((-8.6, -61, "tree2"), (-8, -52, "tree1"), (10.4, -61, "tree1"), (10, -52.4, "tree3"), (-6, -48, "olive"), (8, -48, "olive")):
        g.place(k, x, .09, z, rng.uniform(0, 360))
    for i in range(14):
        g.place(["bush", "flowers", "grass_tuft"][i % 3], rng.choice([rng.uniform(-10.4, -3), rng.uniform(5.4, 12.4)]), .1, rng.uniform(-63, -47), rng.uniform(0, 360))
    crowd(4.0, -53.6, (1, -56), "idle", .12)
    # back rows close the city
    cols = [PEACH, CREAM, SKY, TERRA, SAGE, WHITE, MUSTARD, CORAL]
    x = -52.0
    i = 0
    while x < 53:
        w = float(rng.uniform(12, 17))
        building(x, min(x + w, 55), -98, -84 + float(rng.uniform(-1, 3)), int(rng.integers(5, 8)), cols[i % 8], int(rng.integers(0, 3)), clutter=i % 2 == 0)
        x += w + 1.6
        i += 1
    for x0, x1, f in ((58, 76, 4), (90, 118, 5)):
        building(x0, x1, -99, -91, f, cols[i % 8], i % 3)
        i += 1
    patch(-54, 55, -82, -64.5, "8d8f94", ASPHALT, cell=4.0, edge=KERB)  # service lane behind the park
    for x, z in ((-46, -68), (-44.9, -68), (-20, -80), (22, -66.6), (40, -80.4)):
        g.place("crate", x, .1, z, rng.uniform(0, 30))
    for x, n in ((-36, "container_teal"), (30, "container_red")):
        g.place(n, x, .1, -80.6, 0)
    for i, x in enumerate((-12, 4, 18)):
        g.place([n for n in wp.PROPS if n.startswith("car_")][i], x, .1, -80, 90)
    walk((-32, -46), (-32, -65.6), (14.6, -65.6), (14.6, -45.8))
    walk((-116, -46), (-52, -46), (-52, -45.4), (-116, -45.4))


def beyond():
    """Skyline, hills, islands: seen, never reached."""
    r = np.random.default_rng(5)
    cols = [PEACH, CREAM, SKY, TERRA, SAGE, WHITE, MUSTARD, CORAL, STONE]

    def far(x0, x1, z0, z1, floors):
        h = G0 + floors * FH
        c = rgb(cols[int(r.integers(0, len(cols)))]) * .95
        st = int(r.integers(0, 4))
        sd = float(r.uniform(.05, .95))
        for (ax, az), (bx, bz) in (((x0, z1), (x1, z1)), ((x1, z0), (x0, z0)), ((x1, z1), (x1, z0)), ((x0, z0), (x0, z1))):
            w = abs(bx - ax) + abs(bz - az)
            n = max(1, int(round(w / 3.0)))
            g.poly([(ax, 0, az), (bx, 0, bz), (bx, h, bz), (ax, h, az)], c, mat="facade", uv=[(0, 0), (n, 0), (n, h / FH), (0, h / FH)], uv2=(w / n, st + sd))
        g.box((x0 + x1) / 2, h, (z0 + z1) / 2, x1 - x0 + .5, .7, z1 - z0 + .5, WHITE, top="b9b1a4", skip="")
        if r.random() < .4:
            g.box((x0 + x1) / 2, h + .7, (z0 + z1) / 2, 4, 2.6, 4, c, top="b9b1a4")

    g.floor(-330, -120, -240, 60, -.03, "8f927f", cell=60, solid=None)
    g.floor(120, 330, -240, 60, -.03, "8f927f", cell=60, solid=None)
    g.floor(-120, 120, -240, -100, -.03, "8f927f", cell=60, solid=None)
    for x in np.arange(-150, 151, 17.0):
        far(x + r.uniform(-2, 1), x + r.uniform(12, 15), -124 + r.uniform(-4, 3), -108 + r.uniform(-3, 0), int(r.integers(4, 12)))
        if r.random() < .7:
            far(x + r.uniform(0, 6), x + r.uniform(14, 18), -156 + r.uniform(-6, 6), -136, int(r.integers(7, 17)))
    for s in (-1, 1):
        for z in np.arange(-100, 34, 16.5):
            if -52 < z < -32 or 26 < z < 50:
                continue
            a, b = sorted((s * (124 + r.uniform(0, 2)), s * (139 + r.uniform(-2, 3))))
            far(a, b, z, z + r.uniform(11, 15), int(r.integers(2, 7)))
            a, b = sorted((s * 146, s * (160 + r.uniform(-2, 4))))
            far(a, b, z + 3, z + 14, int(r.integers(4, 11)))
        for i in range(7):
            g.place("palm%d" % (1 + i % 3), s * (124 + i * 6), 0, 52 + (i % 2) * 5, r.uniform(0, 360), 1.1)
        g.floor(min(s * 120, s * 330), max(s * 120, s * 330), 48, 76, -.4, "d9c79c", cell=60, solid=None)
    ridge(r, -420, 420, -250, 46, "8ea688")
    ridge(r, -520, 520, -340, 84, "9db0ab")
    for s in (-1, 1):
        ridge(r, -240, 60, s * 250, 40, "8ea688", axis="z")
    for x, z, w, h in ((-260, 430, 90, 24), (180, 520, 130, 34), (380, 420, 80, 20)):
        n = 11
        a = np.linspace(-1, 1, n)
        top = [(x + w * t, -2 + h * (1 - t * t) * r.uniform(.6, 1.0), z + r.uniform(-8, 8)) for t in a]
        for p, q in zip(top, top[1:]):
            g.poly([(q[0], -2, z - 24), (p[0], -2, z - 24), p, q], "93aa9e")
    for x, z, k in ((-60, 190, 1.0), (70, 240, 1.2), (150, 170, .9), (-160, 260, 1.3), (10, 330, 1.5)):  # sails
        g.box(x, -1.9, z, 6 * k, .9, 1.8 * k, WHITE, taper=1.15, top=WOOD)
        g.poly([(x - 2.4 * k, -.6, z), (x + .3 * k, -.6, z), (x + .3 * k, 7.4 * k, z)], WHITE, mat="cloth")
        g.poly([(x + .5 * k, -.6, z), (x + 2.8 * k, -.6, z), (x + .5 * k, 6.0 * k, z)], RED if k > 1 else "f3e6cf", mat="cloth")


def ridge(r, a, b, at, h, col, axis="x"):
    n = 26
    t = np.linspace(a, b, n)
    side = 1 if at < 0 else -1
    hs = [h * (.45 + .55 * abs(np.sin(i * .9 + at) * np.cos(i * .37))) * r.uniform(.8, 1.1) for i in range(n)]
    P = (lambda u, y, d: (u, y, at + side * -d)) if axis == "x" else (lambda u, y, d: (at + side * -d, y, u))
    for i in range(n - 1):
        rows = [(-1, 1.0, 0), (.5, .55, 0)]
        lo = [P(t[k], -1, -46) for k in (i, i + 1)]
        mid = [P(t[k], hs[k] * .55, -16 + 8 * np.sin(k * 2.1)) for k in (i, i + 1)]
        top = [P(t[k], hs[k], 18) for k in (i, i + 1)]
        for (p0, p1), (q0, q1), c in ((lo, mid, .94), (mid, top, 1.04)):
            f = [p0, p1, q1, q0]
            n_ = np.cross(np.subtract(p1, p0), np.subtract(q0, p0))
            g.poly(f if n_[1] > 0 else f[::-1], rgb(col) * c * r.uniform(.94, 1.05))


def main(root):
    t = time.time()
    for f in (streets, downtown, beach, skatepark, cage, rooftop, training, north):
        f()
    near = len(g.polys)
    beyond()
    print("layout", len(g.polys), "polygons", len(g.solids), "colliders", len(g.props), "props", round(time.time() - t, 1), "s")

    # occluders for baking: the city itself plus every placed prop
    occ = [p[0] for p in g.polys[:near] if p[2] != "net" and p[2] != "glow"]
    from world_kit import yaw_matrix
    shells = {n: [p[0] for p in q.polys if p[2] not in ("net", "glow")] for n, q in wp.PROPS.items()}
    for d in g.props:
        b = yaw_matrix(d["yaw"]) * d["scale"]
        occ += [p @ b.T + d["p"] for p in shells[d["prop"]]]
    ao = bake_ao(g.polys[:near], occ, rays=32)
    ao += [np.ones(len(p[0])) for p in g.polys[near:]]
    print("sky visibility", round(time.time() - t, 1), "s")

    chunks = {}
    for i, p in enumerate(g.polys):
        c = p[0].mean(0)
        key = "far" if i >= near else "c%d_%d" % (int((c[0] + 144) // 48), int((c[2] + 144) // 48))
        chunks.setdefault(key, {}).setdefault(p[2], []).append(i)
    meshes = {}
    for key, mats in sorted(chunks.items()):
        pts = np.concatenate([g.polys[i][0] for ids in mats.values() for i in ids])
        o = np.zeros(3) if key == "far" else np.round((pts.min(0) + pts.max(0)) / 2, 1) * [1, 0, 1]
        meshes[key] = {"origin": o, "surfaces": {m: arrays([g.polys[i] for i in ids], [ao[i] for i in ids], o) for m, ids in mats.items()}}
    write_glb(f"{root}/assets/environment/city.glb", meshes)

    ground = [np.array([(-6, 0, 6), (6, 0, 6), (6, 0, -6), (-6, 0, -6)], float)]
    props = {}
    for n, q in wp.PROPS.items():
        a = bake_ao(q.polys, shells[n] + ground, rays=32, reach=1.6, floor=.45)
        by = {}
        for i, p in enumerate(q.polys):
            by.setdefault(p[2], []).append(i)
        props[n] = {"origin": (0, 0, 0), "surfaces": {m: arrays([q.polys[i] for i in ids], [a[i] for i in ids]) for m, ids in by.items()}}
    write_glb(f"{root}/assets/environment/props.glb", props)
    data = {"solids": g.solids, "props": g.props, "prop_solids": {n: q.solids for n, q in wp.PROPS.items() if q.solids}, **marks}
    with open(f"{root}/assets/environment/city.json", "w") as f:
        json.dump(data, f, separators=(",", ":"))
    tris = sum(len(s[1]) // 3 for m in meshes.values() for s in m["surfaces"].values())
    print(len(meshes), "chunks", tris, "triangles", round(time.time() - t, 1), "s")


if __name__ == "__main__":
    main(sys.argv[1])
