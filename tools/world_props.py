"""Street furniture, plants, vehicles and sports kit: each builder makes one prop standing on y = 0."""
import numpy as np

from world_kit import Geo, PLANK_X, RIB, SPECKLE, rgb

WOOD, DARKWOOD, METAL, DARK, WHITE, CORAL, TEAL, NAVY = "b98556", "7a5540", "8b939c", "3a414b", "f3efe6", "e0694a", "4f8f8b", "2f4358"
LEAF, LEAF2, LEAF3, TRUNK = "6f9e4f", "86ad55", "5a8a4c", "8a6a50"
PROPS = {}


def prop(f):
    g = Geo()
    f(g)
    PROPS[f.__name__] = g
    return f


def copy(g, name):
    for p, c, mat, uv, uv2, sid in PROPS[name].polys:
        g.poly(p, c, mat=mat, uv=uv, uv2=uv2, sid=sid and sid + 1000 * (1 + len(g.polys)))


def mix(a, b, t):
    return rgb(a) * (1 - t) + rgb(b) * t


def frond(g, yaw, length, lift, droop, col):
    """Palm leaf: a folded strip that arches out and down."""
    n = 6
    c, s = np.cos(yaw), np.sin(yaw)
    pts = []
    for i in range(n + 1):
        t = i / n
        out, up = length * (t - .16 * t ** 3), lift * np.sin(t * 2.0) - droop * t ** 2.2
        w = .34 * np.sin(np.pi * min(.10 + t * .92, 1)) ** .7 * (1 - .25 * t)
        pts.append((out, up, w))
    p = lambda o, u, w: (o * c - w * s, 0 + u, o * s + w * c)
    for (o0, u0, w0), (o1, u1, w1) in zip(pts, pts[1:]):
        g.poly([p(o0, u0, 0), p(o0, u0 - w0 * .45, w0), p(o1 - .10, u1 - w1 * .45, w1), p(o1, u1, 0)], col, mat="foliage")
        g.poly([p(o0, u0 - w0 * .45, -w0), p(o0, u0, 0), p(o1, u1, 0), p(o1 - .10, u1 - w1 * .45, -w1)], mix_c(col, .88), mat="foliage")


def mix_c(col, k):
    return rgb(col) * k


def palm_of(h, lean, seed):
    def build(g):
        r = np.random.default_rng(seed)
        n = 8
        path = [(lean * (i / n) ** 2, h * i / n, lean * .35 * np.sin(i / n * 2.4)) for i in range(n + 1)]
        g.tube(path, [.20 * (1 - .45 * i / n) + (.05 if i == 0 else 0) for i in range(n + 1)], TRUNK, segs=7, smooth=False)
        x, y, z = path[-1]
        with g.at(x, y, z):
            g.blob(0, -.02, 0, .22, .24, .22, "a3854f", rings=4, segs=6)
            for i in range(9):
                frond(g, i * 2 * np.pi / 9 + r.uniform(-.15, .15), r.uniform(2.3, 2.8), .75, r.uniform(1.3, 1.9), [LEAF, LEAF2, LEAF3][i % 3])
            for i in range(6):
                frond(g, i * 2 * np.pi / 6 + .4, r.uniform(1.6, 2.0), 1.25, .7, LEAF2)
            for i in range(3):
                a = i * 2.1
                g.blob(.20 * np.cos(a), -.22, .20 * np.sin(a), .11, .13, .11, "6b4a30", rings=4, segs=6)
        g.solid_cyl((0, 1.5, 0), .22, 3.0, "wood")
    return build


for _i, (_h, _l) in enumerate(((6.4, .9), (7.4, -.6), (5.4, 1.4))):
    _g = Geo()
    palm_of(_h, _l, _i + 3)(_g)
    PROPS["palm%d" % (_i + 1)] = _g


def leafy(name, h, r, cols, seed, trunk=.14, blobs=5):
    g, rn = Geo(), np.random.default_rng(seed)
    g.tube([(0, 0, 0), (.04, h * .30, 0), (-.03, h * .62, .04)], [trunk * 1.35, trunk, trunk * .7], TRUNK, segs=6, smooth=False)
    for i in range(blobs):
        a = i * 2 * np.pi / max(blobs - 1, 1)
        k = 0 if i == blobs - 1 else r * .52
        g.blob(k * np.cos(a), h * (.68 if k else .84) + rn.uniform(-.12, .12), k * np.sin(a), r * rn.uniform(.62, .74), r * rn.uniform(.52, .62), r * rn.uniform(.62, .74),
               cols[i % len(cols)], rings=5, segs=8, jitter=.10, rng=rn, mat="foliage", under=mix_c(cols[i % len(cols)], .72))
    g.solid_cyl((0, 1.2, 0), trunk * 1.3, 2.4, "wood")
    PROPS[name] = g


leafy("tree1", 5.2, 1.9, (LEAF, LEAF2, LEAF3), 1)
leafy("tree2", 6.2, 2.1, ("7da65a", "93b765", "6d9850"), 2, .16)
leafy("tree3", 4.4, 1.6, ("d79a52", "e0ad5f", "c98549"), 3, .12)
leafy("olive", 3.2, 1.25, ("93a678", "a4b487", "86996d"), 4, .10)


@prop
def bush(g):
    r = np.random.default_rng(5)
    for x, z, k in ((0, 0, .55), (.42, .12, .40), (-.40, -.08, .42)):
        g.blob(x, .30 * k / .5, z, k, k * .8, k, [LEAF, LEAF2, LEAF3][int(k * 10) % 3], rings=4, segs=7, jitter=.12, rng=r, mat="foliage")


@prop
def flowers(g):
    r = np.random.default_rng(6)
    for i in range(14):
        a, q = r.uniform(0, 6.28), .5 * r.uniform(.1, 1) ** .5
        g.blob(q * np.cos(a), r.uniform(.12, .24), q * np.sin(a), .10, .08, .10, [CORAL, "f0c14f", "f3efe6", LEAF, LEAF2][i % 5], rings=3, segs=5, mat="foliage")


@prop
def grass_tuft(g):
    r = np.random.default_rng(7)
    for i in range(9):
        a, q, h = r.uniform(0, 6.28), r.uniform(0, .16), r.uniform(.22, .42)
        x, z, dx, dz = q * np.cos(a), q * np.sin(a), .03 * np.sin(a), -.03 * np.cos(a)
        g.poly([(x - dx, 0, z - dz), (x + dx, 0, z + dz), (x + np.cos(a) * .12, h, z + np.sin(a) * .12)], [LEAF2, "b5b96a", LEAF][i % 3], mat="foliage")


@prop
def planter(g):
    g.box(0, 0, 0, 1.7, .52, .8, "d9cbb4", taper=1.06, solid="concrete")
    g.box(0, .50, 0, 1.55, .03, .66, "6b4a38")
    with g.at(-.42, .42, 0, scale=.75):
        copy(g, "bush")
    with g.at(.42, .42, 0, yaw=130, scale=.75):
        copy(g, "bush")


@prop
def lamp(g):
    g.cyl(0, 0, 0, .15, .35, DARK, 8, r2=.10, solid="metal")
    g.cyl(0, .35, 0, .06, 3.75, DARK, 6, r2=.045, gloss=.4)
    g.solid_cyl((0, 2.0, 0), .08, 4.0, "metal")
    g.tube([(0, 3.9, 0), (.25, 4.25, 0), (.70, 4.35, 0)], .035, DARK, 5, gloss=.4)
    g.lathe(.78, 4.02, 0, [(.0, .0), (.13, .02), (.16, .14)], WHITE, 8, mat="glow")
    g.lathe(.78, 4.02, 0, [(.24, .13), (.15, .25), (.05, .33), (0, .35)], DARK, 8, gloss=.4)


@prop
def lamp_wall(g):
    g.box(0, -.10, .03, .10, .28, .06, DARK)
    g.tube([(0, .05, .05), (0, .16, .22), (0, .14, .34)], .02, DARK, 4)
    g.lathe(0, -.10, .34, [(0, 0), (.09, .03), (.11, .16)], WHITE, 6, mat="glow")
    g.lathe(0, .05, .34, [(.15, 0), (.05, .12), (0, .13)], DARK, 6)


@prop
def bench(g):
    for x in (-.72, .72):
        g.box(x, 0, 0, .06, .40, .42, DARK, skip="")
        g.box(x, .40, -.20, .06, .42, .05, DARK, skip="")
    for i in range(4):
        g.box(0, .40, -.17 + i * .125, 1.8, .045, .10, WOOD, skip="")
    for i in range(2):
        g.box(0, .56 + i * .15, -.225, 1.8, .10, .035, WOOD, skip="")
    g.solid_box((0, .22, 0), (1.8, .445, .50), "wood")
    g.solid_box((0, .62, -.225), (1.8, .40, .05), "wood")


@prop
def bin(g):
    g.cyl(0, 0, 0, .24, .80, "56616b", 10, r2=.27, top=DARK, solid="metal")
    g.lathe(0, .80, 0, [(.29, 0), (.29, .05), (.20, .14), (0, .16)], DARK, 10)


@prop
def bollard(g):
    g.cyl(0, 0, 0, .09, .78, DARK, 8, solid="metal")
    g.cyl(0, .62, 0, .095, .08, WHITE, 8, cap="")
    g.lathe(0, .78, 0, [(.09, 0), (.07, .05), (0, .08)], DARK, 8)


@prop
def cone(g):
    g.box(0, 0, 0, .34, .035, .34, "d1542f")
    g.lathe(0, .035, 0, [(.13, 0), (.092, .15), (.058, .29), (.02, .44), (0, .44)], CORAL, 10, cols=["e8662f", WHITE, "e8662f", "e8662f"], sharp=False)
    g.solid_cyl((0, .22, 0), .09, .44, "wood", 32)


@prop
def barrier(g):
    for x in (-.8, .8):
        g.box(x, 0, 0, .08, 1.0, .06, METAL)
        g.box(x, 0, 0, .10, .05, .5, DARK)
    for i in range(6):
        g.box(-.83 + i * .333, .55, 0, .333, .28, .05, [CORAL, WHITE][i % 2], skip="")
    g.solid_box((0, .5, 0), (1.9, 1.0, .12), "metal")


@prop
def crate(g):
    g.box(0, 0, 0, .8, .8, .8, WOOD, solid="wood", pat=PLANK_X)
    for y in (0, .70):
        g.box(0, y, 0, .86, .10, .86, DARKWOOD, skip="" if y else "b")


@prop
def pallet(g):
    for i in range(5):
        g.box(0, .10, -.48 + i * .24, 1.2, .03, .16, WOOD, skip="")
    for x in (-.52, 0, .52):
        g.box(x, 0, 0, .10, .10, 1.1, DARKWOOD)
    g.solid_box((0, .065, 0), (1.2, .13, 1.1), "wood")


def container(col, dark):
    def build(g):
        g.box(0, .12, 0, 6.0, 2.46, 2.4, col, pat=RIB, skip="bt")
        g.poly([(-3, 2.58, 1.2), (3, 2.58, 1.2), (3, 2.58, -1.2), (-3, 2.58, -1.2)], col, pat=RIB)
        for x in (-2.95, 2.95):
            for z in (-1.15, 1.15):
                g.box(x, 0, z, .14, 2.62, .14, dark)
        for y in (0, 2.50):
            for z in (-1.17, 1.17):
                g.box(0, y, z, 6.0, .13, .10, dark, skip="" if y else "b")
            for x in (-2.97, 2.97):
                g.box(x, y, 0, .10, .13, 2.4, dark, skip="" if y else "b")
        for z in (-.55, -.15, .15, .55):
            g.box(3.04, .2, z, .05, 2.25, .05, METAL, skip="")
        g.solid_box((0, 1.31, 0), (6.05, 2.62, 2.45), "metal")
    return build


for _n, _c, _d in (("container_red", "c4573c", "8e3b2a"), ("container_teal", "3f8583", "2b5d5c"), ("container_yellow", "dfa63f", "a87a2a")):
    _g = Geo()
    container(_c, _d)(_g)
    PROPS[_n] = _g


# --- beach and cafes --------------------------------------------------------------------------------------
def canopy(g, y, r, drop, a, b, n=8):
    for i in range(n):
        p = lambda q, h, t: (q * np.cos(2 * np.pi * t / n), h, q * np.sin(2 * np.pi * t / n))
        c = [a, b][i % 2]
        g.poly([p(r, y - drop, i + 1), p(r, y - drop, i), (0, y, 0)], c, mat="cloth")
        g.poly([p(r * 1.0, y - drop - .14, i + 1), p(r * 1.0, y - drop - .14, i), p(r, y - drop, i), p(r, y - drop, i + 1)], c, mat="cloth")


def umbrella(a, b):
    def build(g):
        g.cyl(0, 0, 0, .028, 2.25, WHITE, 6)
        canopy(g, 2.35, 1.35, .42, a, b)
        g.solid_cyl((0, 1.1, 0), .04, 2.2, "wood")
    return build


for _n, _a, _b in (("umbrella_coral", CORAL, WHITE), ("umbrella_teal", TEAL, WHITE), ("umbrella_sun", "f0c14f", CORAL)):
    _g = Geo()
    umbrella(_a, _b)(_g)
    PROPS[_n] = _g


@prop
def parasol(g):
    g.cyl(0, 0, 0, .26, .07, DARK, 10)
    g.cyl(0, .07, 0, .03, 2.5, DARKWOOD, 6)
    for i in range(4):
        c, s = np.cos(np.pi / 2 * i + np.pi / 4), np.sin(np.pi / 2 * i + np.pi / 4)
        c2, s2 = np.cos(np.pi / 2 * (i + 1) + np.pi / 4), np.sin(np.pi / 2 * (i + 1) + np.pi / 4)
        r = 1.75
        g.poly([(r * c2, 2.28, r * s2), (r * c, 2.28, r * s), (0, 2.72, 0)], "f3e6cf", mat="cloth")
        g.poly([(r * c2, 2.10, r * s2), (r * c, 2.10, r * s), (r * c, 2.28, r * s), (r * c2, 2.28, r * s2)], CORAL, mat="cloth")
    g.solid_cyl((0, 1.2, 0), .05, 2.4, "wood")


@prop
def lounger(g):
    for i in range(6):
        g.box(0, .28, -.72 + i * .19, .62, .035, .15, WHITE, skip="")
    with g.at(0, .30, .40, tilt=-38):
        for i in range(4):
            g.box(0, 0, .10 + i * .19, .62, .035, .15, WHITE, skip="")
    for x in (-.27, .27):
        g.box(x, 0, -.62, .05, .28, .05, WOOD)
        g.box(x, 0, .36, .05, .28, .05, WOOD)
    g.solid_box((0, .16, 0), (.66, .32, 1.7), "wood")


def towel(a, b):
    def build(g):
        for i in range(6):
            g.box(0, 0, -.75 + i * .30, .85, .02, .30, [a, b][i % 2])
    return build


for _n, _a, _b in (("towel1", CORAL, "f3e6cf"), ("towel2", "3e7fae", WHITE), ("towel3", "f0c14f", TEAL)):
    _g = Geo()
    towel(_a, _b)(_g)
    PROPS[_n] = _g


@prop
def surfboards(g):
    g.box(0, .25, -.05, 2.6, .07, .07, WOOD, skip="")
    g.box(0, 1.15, -.05, 2.6, .07, .07, WOOD, skip="")
    for x in (-1.2, 1.2):
        g.box(x, 0, -.05, .08, 1.35, .08, WOOD)
    for i, (c, d) in enumerate(((CORAL, WHITE), ("f3e6cf", TEAL), ("f0c14f", NAVY), (TEAL, WHITE))):
        with g.at(-.90 + i * .60, .06, .10, tilt=7):
            o = [(0.0, 0), (.14, .16), (.23, .60), (.25, 1.05), (.20, 1.55), (.09, 1.95), (0, 2.08)]
            loop = o + [(-w, h) for w, h in o[-2:0:-1]]
            g.poly([(w, h, .03) for w, h in loop], c)
            g.poly([(w, h, -.03) for w, h in loop[::-1]], c)
            for (w0, h0), (w1, h1) in zip(loop, loop[1:] + loop[:1]):
                g.poly([(w0, h0, .03), (w0, h0, -.03), (w1, h1, -.03), (w1, h1, .03)], d)
            g.box(0, .25, .032, .05, 1.5, .006, d)
    g.solid_box((0, .8, 0), (2.7, 1.6, .35), "wood")


@prop
def table(g):
    g.cyl(0, 0, 0, .22, .03, DARK, 10)
    g.cyl(0, .03, 0, .03, .70, DARK, 6)
    g.cyl(0, .72, 0, .38, .035, "efe6d6", 12, cap="tb")
    g.solid_cyl((0, .38, 0), .34, .76, "wood")
    for a in (35, 215):
        with g.at(0, 0, 0, yaw=a):
            with g.at(0, 0, .68):
                for x in (-.17, .17):
                    for z in (-.17, .17):
                        g.box(x, 0, z, .025, .44, .025, DARK)
                g.box(0, .44, 0, .40, .035, .40, CORAL, skip="")
                g.box(0, .56, .19, .40, .28, .03, CORAL, skip="")
            g.solid_box((0, .30, .68), (.40, .60, .42), "wood")


@prop
def stall(g):
    for x in (-1.35, 1.35):
        for z in (-.8, .8):
            g.box(x, 0, z, .07, 2.3 if z < 0 else 2.05, .07, WOOD)
    g.box(0, 0, .25, 2.7, .85, 1.0, WOOD, pat=PLANK_X, solid="wood")
    g.box(0, .85, .25, 2.8, .05, 1.1, DARKWOOD, skip="")
    for i in range(8):
        x0, x1 = -1.48 + i * .37, -1.48 + (i + 1) * .37
        c = [CORAL, WHITE][i % 2]
        g.poly([(x0, 2.02, 1.15), (x1, 2.02, 1.15), (x1, 2.42, -.95), (x0, 2.42, -.95)], c, mat="cloth")
        g.poly([(x0, 1.80, 1.17), (x1, 1.80, 1.17), (x1, 2.02, 1.15), (x0, 2.02, 1.15)], c, mat="cloth")
    r = np.random.default_rng(8)
    for i, c in enumerate(("e0a03c", "c8452f", "8fb04f", "e8662f", "f0c14f")):
        g.box(-1.1 + i * .55, .90, .25, .48, .14, .80, "d6b483", skip="b")
        for k in range(8):
            g.blob(-1.1 + i * .55 + r.uniform(-.16, .16), 1.07 + r.uniform(0, .05), .25 + r.uniform(-.32, .32), .075, .07, .075, c, rings=3, segs=5)


# --- vehicles -------------------------------------------------------------------------------------------------
def wheel(g, x, z, r=.31, w=.20):
    with g.at(x, r, z, yaw=0):
        side = 1 if x > 0 else -1
        a = 2 * np.pi * np.arange(12) / 12
        for i in range(12):
            j = (i + 1) % 12
            p = lambda q, t, dx: (dx, q * np.sin(a[t]), q * np.cos(a[t]))
            g.poly([p(r, i, w / 2), p(r, j, w / 2), p(r, j, -w / 2), p(r, i, -w / 2)][::-1], "2b2e33", sid=0)
        g.poly([(side * w / 2, r * np.sin(t), r * np.cos(t) * -side) for t in a], "2b2e33")
        g.poly([(side * (w / 2 + .01), r * .6 * np.sin(t), r * .6 * np.cos(t) * -side) for t in a], "c9cdd2", gloss=.7)


def car(body, roof=None):
    def build(g):
        # side profile (z forward, y up), pulled across x
        low = [(-2.0, .28), (2.0, .28), (2.05, .52), (1.98, .74), (1.05, .88), (-1.75, .92), (-2.05, .80), (-2.08, .5)]
        top = [(1.05, .88), (.42, 1.36), (-.95, 1.40), (-1.72, .92)]
        w, t = .84, .70

        def hull(prof, w0, w1, col, gl, y0):
            n = len(prof)
            wd = lambda y: w0 + (w1 - w0) * np.clip((y - y0) / .5, 0, 1)
            for i in range(n):
                a, b = prof[i], prof[(i + 1) % n]
                g.poly([(-wd(a[1]), a[1], a[0]), (-wd(b[1]), b[1], b[0]), (wd(b[1]), b[1], b[0]), (wd(a[1]), a[1], a[0])][::-1], col, gloss=gl)
            g.poly([(wd(q[1]), q[1], q[0]) for q in prof[::-1]], col, gloss=gl)
            g.poly([(-wd(q[1]), q[1], q[0]) for q in prof], col, gloss=gl)

        hull(low, w, w, body, .6, 0)
        hull(top, w - .02, t, "27323d", .85, .9)
        g.box(0, 1.37, -.27, 1.40, .06, 1.36, roof or body, gloss=.6, skip="b")
        for s in (-1, 1):
            g.box(s * .60, .56, 2.0, .30, .14, .08, "fff3d6", skip="", mat="glow")
            g.box(s * .64, .62, -2.07, .24, .14, .06, "b3241c", skip="")
            wheel(g, s * .78, 1.28)
            wheel(g, s * .78, -1.28)
        g.box(0, .30, 2.03, 1.6, .12, .10, DARK, skip="")
        g.box(0, .30, -2.05, 1.6, .12, .10, DARK, skip="")
        g.solid_box((0, .55, 0), (1.70, .80, 4.1), "metal")
        g.solid_box((0, 1.15, -.32), (1.45, .50, 1.9), "metal")
    return build


for _n, _c, _r in (("car_coral", "d9694c", None), ("car_blue", "5f93b3", None), ("car_cream", "eee3cc", None), ("car_green", "7e9a78", WHITE), ("car_yellow", "e6b548", None)):
    _g = Geo()
    car(_c, _r)(_g)
    PROPS[_n] = _g


@prop
def bicycle(g):
    for z in (-.52, .52):
        a = np.linspace(0, 2 * np.pi, 15)
        g.tube([(0, .33 + .32 * np.sin(t), z + .32 * np.cos(t)) for t in a], .018, DARK, 4, cap=False)
    P = {"r": (0, .33, -.52), "f": (0, .33, .52), "b": (0, .30, -.05), "s": (0, .80, -.20), "h": (0, .84, .38)}
    for a, b in (("r", "b"), ("b", "s"), ("s", "r"), ("s", "h"), ("b", "h"), ("h", "f")):
        g.tube([P[a], P[b]], .018, CORAL, 4)
    g.box(0, .84, -.22, .12, .05, .24, DARKWOOD, skip="")
    g.tube([(-.25, .98, .34), (0, .92, .40), (.25, .98, .34)], .016, DARK, 4)
    g.solid_box((0, .45, 0), (.12, .9, 1.6), "metal")


@prop
def boat(g):
    ribs = [(-2.0, .55, .50), (-1.0, .80, .42), (.4, .82, .42), (1.5, .52, .50), (2.3, .04, .72)]
    for (z0, w0, h0), (z1, w1, h1) in zip(ribs, ribs[1:]):
        for s in (-1, 1):
            q = [(s * w0, h0, z0), (s * w0 * .55, 0, z0), (s * w1 * .55, .05 if z1 > 2 else 0, z1), (s * w1, h1, z1)]
            g.poly(q if s < 0 else q[::-1], "f3efe6")
            q = [(s * (w0 - .06), h0, z0), (s * w0 * .5, .08, z0), (s * w1 * .5, .12, z1), (s * max(w1 - .06, 0), h1, z1)]
            g.poly(q[::-1] if s < 0 else q, WOOD)
            q = [(s * w0, h0, z0), (s * w1, h1, z1), (s * max(w1 - .07, 0), h1 + .01, z1), (s * (w0 - .07), h0 + .01, z0)]
            g.poly(q if s > 0 else q[::-1], CORAL)
        g.poly([(-w0 * .5, .08, z0), (w0 * .5, .08, z0), (w1 * .5, .12, z1), (-w1 * .5, .12, z1)][::-1], WOOD)
    g.poly([(-.55, .5, -2.0), (.55, .5, -2.0), (.30, 0, -2.0), (-.30, 0, -2.0)][::-1], CORAL)
    for z in (-1.0, .4):
        g.box(0, .30, z, 1.4, .05, .28, DARKWOOD, skip="")
    g.solid_box((0, .28, 0), (1.4, .56, 4.0), "wood")


# --- roofs ------------------------------------------------------------------------------------------------------------
@prop
def ac_unit(g):
    g.box(0, .10, 0, 1.0, .75, .55, "cdd2d6", solid="metal")
    with g.at(0, .48, .28, tilt=90):
        g.disc(0, 0, 0, .28, DARK, segs=12)
        g.disc(0, .01, 0, .08, METAL, segs=8)
    for x in (-.4, .4):
        g.box(x, 0, 0, .08, .10, .5, DARK)


@prop
def vent(g):
    g.cyl(0, 0, 0, .16, .7, "b7bec4", 8, gloss=.5, solid="metal")
    g.lathe(0, .70, 0, [(.26, 0), (.26, .10), (.10, .24), (0, .25)], "b7bec4", 8, gloss=.5)


@prop
def skylight(g):
    g.box(0, 0, 0, 1.8, .35, 1.2, "d8d3c8", solid="concrete")
    g.poly([(-.8, .37, .5), (.8, .37, .5), (.8, .55, 0), (-.8, .55, 0)], "3a566a", gloss=.9, mat="glass")
    g.poly([(.8, .37, -.5), (-.8, .37, -.5), (-.8, .55, 0), (.8, .55, 0)], "3a566a", gloss=.9, mat="glass")


@prop
def antenna(g):
    g.cyl(0, 0, 0, .03, 2.6, METAL, 5)
    for y, w in ((2.4, .5), (2.15, .7), (1.9, .9)):
        g.box(0, y, 0, w, .02, .02, METAL, skip="")


@prop
def solar(g):
    with g.at(0, .35, 0, tilt=24):
        g.box(0, 0, 0, 1.7, .05, 1.0, "233a5e", skip="", gloss=.85)
        for i in range(1, 4):
            g.box(-.85 + i * .425, .052, 0, .02, .004, 1.0, "8fa3b8")
    for x in (-.7, .7):
        g.box(x, 0, -.4, .04, .55, .04, METAL)


@prop
def water_tower(g):
    for x in (-1.0, 1.0):
        for z in (-1.0, 1.0):
            g.tube([(x * 1.15, 0, z * 1.15), (x, 3.0, z)], .09, DARK, 5)
    for y in (1.0, 2.1):
        for q in (((-1.1, y, -1.1), (1.1, y, -1.1)), ((1.1, y, -1.1), (1.1, y, 1.1)), ((1.1, y, 1.1), (-1.1, y, 1.1)), ((-1.1, y, 1.1), (-1.1, y, -1.1))):
            g.tube(q, .035, DARK, 4)
    g.cyl(0, 3.0, 0, 1.55, .14, DARKWOOD, 14, cap="tb")
    g.cyl(0, 3.14, 0, 1.40, 2.3, WOOD, 14, r2=1.32, smooth=False, solid="wood")
    for y in (3.4, 4.2, 5.0):
        g.cyl(0, y, 0, 1.425, .07, DARK, 14, cap="")
    g.lathe(0, 5.44, 0, [(1.55, 0), (.8, .62), (0, 1.05)], "8f4a38", 14, sharp=True)
    for x in (-1.08, 1.08):
        for z in (-1.08, 1.08):
            g.solid_cyl((x, 1.5, z), .10, 3.0, "metal")


@prop
def speaker(g):
    g.box(0, 0, 0, .62, 1.15, .52, "2c3038", solid="wood")
    with g.at(0, .40, .265, tilt=90):
        g.disc(0, 0, 0, .23, "50565f", segs=14)
        g.disc(0, .01, 0, .08, "1f2228", segs=10)
    with g.at(0, .86, .265, tilt=90):
        g.disc(0, 0, 0, .13, "50565f", segs=12)


@prop
def sofa(g):
    g.box(0, 0, 0, 1.9, .16, .85, WOOD, pat=PLANK_X)
    g.box(0, .16, .04, 1.8, .24, .76, "e9dcc6")
    g.box(0, .16, -.36, 1.9, .62, .16, "e9dcc6")
    for x, c in ((-.6, CORAL), (.55, TEAL)):
        g.box(x, .42, -.20, .40, .36, .14, c, yaw=8)
    g.solid_box((0, .20, 0), (1.9, .40, .85), "wood")
    g.solid_box((0, .5, -.36), (1.9, .62, .16), "wood")


# --- sports --------------------------------------------------------------------------------------------------------------
def goal(w, h, d, name):
    g = Geo()
    r = .045
    for x in (-w / 2, w / 2):
        g.tube([(x, 0, 0), (x, h, 0)], r, WHITE, 8, gloss=.4)
        g.tube([(x, h, 0), (x, h, -d * .45), (x, 0, -d)], r * .6, WHITE, 5, gloss=.4)
        g.poly([(x, 0, 0), (x, 0, -d), (x, h, -d * .45), (x, h, 0)], WHITE, mat="net", uv=[(0, 0), (d, 0), (d * .45, h), (0, h)])
        g.solid_cyl((x, h / 2, 0), r, h, "metal")
        g.solid_box((x, h / 2, -d * .4), (.03, h, d * .8), "net", layer=32)
    g.tube([(-w / 2 - r, h, 0), (w / 2 + r, h, 0)], r, WHITE, 8, gloss=.4)
    g.tube([(-w / 2, 0, -d), (w / 2, 0, -d)], r * .6, WHITE, 5)
    g.poly([(-w / 2, 0, -d), (w / 2, 0, -d), (w / 2, h, -d * .45), (-w / 2, h, -d * .45)], WHITE, mat="net", uv=[(0, 0), (w, 0), (w, h), (0, h)])
    g.poly([(-w / 2, h, -d * .45), (w / 2, h, -d * .45), (w / 2, h, 0), (-w / 2, h, 0)], WHITE, mat="net", uv=[(0, 0), (w, 0), (w, d * .45), (0, d * .45)])
    g.solid_box((0, h, 0), (w, r * 2, r * 2), "metal")
    g.solid_hull([(x, y, z) for x in (-w / 2, w / 2) for y, z in ((0, -d), (0, -d - .05), (h, -d * .45), (h, -d * .45 - .05))], "net", 32)
    PROPS[name] = g


goal(3.0, 2.0, 1.1, "goal")
goal(1.4, .95, .7, "goal_mini")


@prop
def floodlight(g):
    g.cyl(0, 0, 0, .28, .5, "9aa1a8", 8, solid="metal")
    g.cyl(0, .5, 0, .11, 7.5, "9aa1a8", 8, r2=.08, gloss=.4)
    g.solid_cyl((0, 4, 0), .13, 8, "metal")
    with g.at(0, 8.0, 0, tilt=28):
        g.box(0, 0, 0, 1.7, .12, .12, DARK, skip="")
        for x in (-.6, 0, .6):
            g.box(x, .02, .10, .48, .42, .18, DARK, skip="")
            g.box(x, .05, .195, .42, .36, .02, WHITE, skip="", mat="glow")


@prop
def bleacher(g):
    for i in range(3):
        y = .38 * (i + 1)
        g.box(0, y - .05, .55 - i * .62, 5.0, .06, .36, WOOD, skip="", pat=PLANK_X)
        g.box(0, y - .30, .28 - i * .62, 5.0, .04, .30, METAL, skip="")
        g.solid_box((0, y / 2, .55 - i * .62), (5.0, y, .40), "wood")
    for x in (-2.3, 0, 2.3):
        g.box(x, 0, .55, .06, .34, .06, DARK)
        g.box(x, 0, -.07, .06, .72, .06, DARK)
        g.box(x, 0, -.69, .06, 1.10, .06, DARK)
        g.tube([(x, .33, .55), (x, 1.09, -.69)], .03, DARK, 4)


@prop
def rebound(g):
    g.box(0, 0, 0, 2.6, 1.3, .14, "e9e4da", solid="wood", skip="")
    g.box(0, 1.3, 0, 2.7, .06, .20, CORAL, skip="")
    for x in (-1.1, 1.1):
        g.tube([(x, 1.1, -.07), (x, .02, -.75)], .04, DARK, 4)
    for r, c in ((.42, CORAL), (.27, WHITE), (.12, CORAL)):
        with g.at(0, .66, .072 + (.42 - r) * .01, tilt=90):
            g.disc(0, 0, 0, r, c, segs=18)


@prop
def rock(g):
    g.blob(0, .28, 0, .95, .62, .78, "a39b8f", rings=5, segs=7, jitter=.16, rng=np.random.default_rng(9))
    g.solid_cyl((0, .4, 0), .75, .8, "concrete")


@prop
def notice(g):
    for x in (-.62, .62):
        g.box(x, 0, 0, .07, 2.0, .07, DARKWOOD)
    g.box(0, .85, 0, 1.35, 1.0, .06, WOOD, skip="")
    for x, y, c in ((-.38, 1.35, "f3e6cf"), (.05, 1.42, CORAL), (.40, 1.30, "cfe0e2"), (-.30, 1.0, TEAL), (.20, .98, "f0c14f")):
        g.box(x, y, .034, .30, .34, .008, c, skip="")
    g.box(0, 1.95, 0, 1.6, .06, .34, "8f4a38", skip="")
    g.solid_box((0, 1.0, 0), (1.35, 2.0, .1), "wood")


@prop
def scooter(g):
    for z in (-.42, .46):
        with g.at(0, 0, z):
            a = np.linspace(0, 2 * np.pi, 11)
            g.tube([(0, .20 + .16 * np.sin(t), .16 * np.cos(t)) for t in a], .05, "2b2e33", 5, cap=False)
    g.box(0, .24, -.05, .26, .10, .55, TEAL, skip="")
    g.box(0, .30, -.42, .28, .32, .55, TEAL, taper=.8, skip="")
    g.box(0, .66, -.36, .26, .08, .56, DARKWOOD, skip="")
    g.tube([(0, .24, .46), (0, .62, .36), (0, 1.0, .27)], .05, TEAL, 5)
    g.box(0, .34, .33, .34, .46, .05, TEAL, skip="")
    g.tube([(-.27, 1.02, .24), (0, 1.0, .28), (.27, 1.02, .24)], .02, DARK, 4)
    g.cyl(0, .90, .34, .07, .10, "fff3d6", 8, mat="glow")
    g.solid_box((0, .5, 0), (.36, 1.0, 1.25), "metal")


@prop
def vending(g):
    g.box(0, 0, 0, .95, 1.85, .75, "c9452f", solid="metal", gloss=.4)
    g.box(-.10, .55, .38, .62, 1.1, .02, "22303a", skip="", mat="glass", gloss=.9)
    for y in (.68, .98, 1.28):
        for i in range(4):
            g.box(-.33 + i * .155, y, .385, .09, .20, .02, ["f0c14f", TEAL, WHITE, CORAL][(i + int(y * 10)) % 4], skip="")
    g.box(.34, .95, .38, .14, .40, .02, WHITE, skip="", mat="glow")
    g.box(0, .16, .38, .62, .20, .02, "2c3038", skip="")


# --- parts of moving scenes, never placed by the layout -----------------------------------------------------
@prop
def wheel_rim(g):
    """Ferris wheel turning around z; centre at the origin."""
    n, r = 24, 11.2
    a = np.linspace(0, 2 * np.pi, n + 1)
    for z in (-1.0, 1.0):
        for q, w in ((r, .11), (r * .72, .07)):
            g.tube([(q * np.cos(t), q * np.sin(t), z) for t in a], w, WHITE, 6, cap=False)
        for t in a[:-1:2]:
            g.tube([(.5 * np.cos(t), .5 * np.sin(t), z * .8), (r * np.cos(t), r * np.sin(t), z)], .06, CORAL if int(round(t / (np.pi / 6))) % 2 else WHITE, 5)
    for t in a[:-1]:
        g.tube([(r * np.cos(t), r * np.sin(t), -1.0), (r * np.cos(t), r * np.sin(t), 1.0)], .05, WHITE, 5)
    for t in a[:-1]:
        for z in (-1.06, 1.06):
            g.blob((r + .02) * np.cos(t + .13), (r + .02) * np.sin(t + .13), z, .10, .10, .08, "ffe9c4", rings=4, segs=6, mat="glow")
    for z in (-1.1, 1.1):
        c = [(.95 * np.cos(t), .95 * np.sin(t), z) for t in a[:-1:2]]
        g.poly(c if z > 0 else c[::-1], CORAL)


def cabin(col):
    def build(g):
        """Hangs from its axle at the origin."""
        g.tube([(0, 0, -1.0), (0, 0, 1.0)], .07, DARK, 6)
        for x in (-.62, .62):
            g.tube([(x, -.55, -.62), (0, 0, -.62)], .04, DARK, 5)
            g.tube([(x, -.55, .62), (0, 0, .62)], .04, DARK, 5)
        g.box(0, -.62, 0, 1.75, .12, 1.55, WHITE, skip="")
        g.box(0, -1.95, 0, 1.6, .75, 1.4, col, taper=1.06, skip="")
        for x in (-.72, .72):
            for z in (-.62, .62):
                g.box(x, -1.22, z, .08, .62, .08, WHITE)
        g.box(0, -1.35, 0, 1.4, .06, 1.2, DARKWOOD, skip="")
    return build


for _n, _c in (("cabin_coral", CORAL), ("cabin_teal", TEAL), ("cabin_sun", "f0c14f")):
    _g = Geo()
    cabin(_c)(_g)
    PROPS[_n] = _g


@prop
def gate(g):
    """Barred gate for the rooftop stairs, 2.5 m wide."""
    for x in (-1.25, 1.25):
        g.box(x, 0, 0, .10, 2.7, .10, DARK)
    for y in (.12, 1.3, 2.6):
        g.box(0, y, 0, 2.5, .07, .06, DARK, skip="")
    for i in range(14):
        g.box(-1.12 + i * 2.24 / 13, .1, 0, .035, 2.5, .035, DARK)
    g.box(0, 1.35, .06, 1.7, .62, .05, NAVY, skip="")


@prop
def golden_ball(g):
    g.blob(0, 0, 0, .19, .19, .19, "ffc94a", rings=10, segs=14, mat="glow")
