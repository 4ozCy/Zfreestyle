"""Builds assets/characters/freestyler.glb: skinned humanoid, wardrobe, hair, accessories, mocap clips.

Usage: python3 -m venv v && v/bin/pip install bpy numpy && v/bin/python tools/build_character.py tools/clips.npz OUT.glb
Every wardrobe piece is its own object so the game can toggle and recolour it.
"""
import sys
import os
import bpy
import numpy as np
from mathutils import Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rig  # noqa: E402
from lofts import Mesh, ring, loft, box, blob, tube, material, hex_rgb  # noqa: E402

X, Y, Z = np.eye(3)
MATS = {
    "Skin": ("b9805a", .75), "Lip": ("8f5a43", .8), "Eye": ("f2efe9", .4), "Iris": ("2a1c14", .3), "Hair": ("231a16", .9),
    "Top": ("d8dde3", .85), "TopTrim": ("1f2a38", .85), "Bottom": ("1f2a38", .85), "BottomTrim": ("d8dde3", .85),
    "Sock": ("f1f1ee", .9), "SockTrim": ("e2572b", .9), "Boot": ("e2572b", .55), "BootTrim": ("f1f1ee", .55),
    "Sole": ("f1f1ee", .7), "Accessory": ("1a1c20", .6), "Metal": ("c9a350", .35),
}

# y, half width, front z, back z, squareness
HEAD = np.array([
    (1.462, .082, .050, -.086, 2.0), (1.505, .062, .048, -.070, 2.0), (1.550, .055, .054, -.062, 2.0),
    (1.570, .042, .094, -.060, 2.0), (1.590, .057, .103, -.066, 2.2), (1.618, .0665, .102, -.078, 2.3),
    (1.647, .0715, .100, -.092, 2.3), (1.680, .0755, .095, -.101, 2.3), (1.707, .0775, .100, -.104, 2.3),
    (1.742, .0765, .095, -.103, 2.2), (1.775, .067, .074, -.088, 2.1), (1.797, .046, .042, -.060, 2.0), (1.807, .016, .010, -.026, 2.0)])


def head_point(theta, y, off=0.0):
    """Point on the skull surface; theta 0 = left ear, pi/2 = face."""
    hw, zf, zb, p = (np.interp(y, HEAD[:, 0], HEAD[:, k]) for k in (1, 2, 3, 4))
    c, s = np.cos(theta), np.sin(theta)
    x, z = np.sign(c) * abs(c) ** (2 / p) * hw, np.sign(s) * abs(s) ** (2 / p) * (zf if s > 0 else -zb)
    n = np.array([c * .8, max(0, (y - 1.72) / .09) ** 1.5, s])
    return np.array([x, y, z]) + n / np.linalg.norm(n) * off


def build_head():
    m = Mesh()
    w = [{"UpperChest": .5, "Neck": .5}, {"Neck": 1}, {"Neck": .5, "Head": .5}] + [{"Head": 1}] * 10
    loft(m, [ring((0, y, 0), X * hw, Z * zf, 18, p, Z * -zb) for y, hw, zf, zb, p in HEAD], "Skin", w, cap=(False, True))
    H = {"Head": 1}
    # nose
    m.add([(0, 1.702, .099), (.0085, 1.690, .096), (-.0085, 1.690, .096), (0, 1.653, .127), (.0155, 1.645, .101), (-.0155, 1.645, .101),
           (0, 1.641, .108)], [(0, 1, 3), (0, 3, 2), (1, 4, 3), (2, 3, 5), (4, 6, 3), (5, 3, 6)], "Skin", H)
    e = Mesh()
    # ears, eyes, brows
    e.add([(.076, 1.698, -.004), (.086, 1.702, -.018), (.091, 1.690, -.026), (.087, 1.664, -.020), (.077, 1.652, -.006), (.076, 1.676, .002),
           (.074, 1.690, -.030), (.074, 1.660, -.026)],
          [(0, 5, 1), (1, 5, 2), (2, 5, 3), (3, 5, 4), (1, 2, 6), (2, 7, 6), (2, 3, 7), (3, 4, 7)], "Skin", H)
    blob(e, (.0320, 1.6800, .0790), (.0165, .0118, .0138), "Eye", H, subdiv=2)
    blob(e, (.0312, 1.6805, .0868), (.0082, .0096, .0082), "Iris", H, subdiv=2)
    blob(e, (.0320, 1.6865, .0778), (.0176, .0112, .0146), "Skin", H, subdiv=2)  # upper lid
    box(e, (.0345, 1.7075, .0905), (.036, .0062, .010), "Hair", H, basis=np.array([[.95, .02, .30], [-.02, .99, 0], [-.30, 0, .95]]))
    m.join(e.with_mirror())
    tube(m, [(-.0215, 1.6170, .0955), (-.0120, 1.6142, .1008), (0, 1.6136, .1022), (.0120, 1.6142, .1008), (.0215, 1.6170, .0955)], [.0016, .0027, .0029, .0027, .0016], "Lip", H, segs=6)
    return m


def limb_weights(xs, joint, a, b, half):
    return [{a: np.clip((joint + half - x) / (2 * half), 0, 1), b: np.clip((x - joint + half) / (2 * half), 0, 1)} for x in xs]


def shoulder_weights(xs, w):
    """The first rings belong to the shoulder, so a hanging arm slopes down from the neck instead of standing up like a pad."""
    for i, x in enumerate(xs):
        k = np.clip((x - .100) / .090, 0, 1)
        k = k * k * (3 - 2 * k)
        if k < 1:
            w[i] = {"LeftShoulder": 1 - k, "LeftUpperArm": k}
    return w


def build_arms():
    m = Mesh()
    drop = {.110: .010, .120: .013, .140: .013, .165: .007, .200: .001}
    t = [(.110, .018), (.120, .030), (.140, .040), (.165, .050), (.200, .055), (.245, .052), (.300, .046), (.355, .0465), (.410, .042),
         (.445, .0385), (.480, .0415), (.540, .0400), (.620, .0315), (.690, .0255), (.712, .0260)]
    w = limb_weights([x for x, _ in t], .445, "LeftUpperArm", "LeftLowerArm", .034)
    w[-2:] = [{"LeftLowerArm": .5, "LeftHand": .5}, {"LeftHand": 1}]
    w = shoulder_weights([x for x, _ in t], w)
    loft(m, [ring((x, 1.435 - drop.get(x, 0), -.015), Z * r * 1.04, Y * r, 10) for x, r in t], "Skin", w)
    m = m.with_mirror()
    yoke = [(1.300, .150, .092, -.092), (1.380, .150, .086, -.096), (1.432, .138, .070, -.086), (1.466, .098, .052, -.076), (1.492, .062, .044, -.066)]
    loft(m, torso_rings(rows=yoke), "Skin", torso_weights, cap=(False, False))
    return m


def build_hands():
    m, H = Mesh(), {"LeftHand": 1}
    c = lambda x, y=0, z=0: (x, 1.435 + y, -.015 + z)
    w = [{"LeftLowerArm": .5, "LeftHand": .5}] + [H] * 4
    loft(m, [ring(c(.692), Z * .0265, Y * .0255, 8), ring(c(.714, .001), Z * .029, Y * .0225, 8, 2.4), ring(c(.745, .001), Z * .040, Y * .0185, 8, 2.8),
             ring(c(.778, -.001), Z * .0425, Y * .0165, 8, 3), ring(c(.792, -.003), Z * .040, Y * .0125, 8, 3)], "Skin", w)
    for z, l in ((.0305, .92), (.0105, 1.0), (-.0095, .95), (-.0290, .78)):
        tube(m, [c(.780, -.001, z), c(.780 + .030 * l, -.011 * l, z), c(.780 + .044 * l, -.032 * l, z * .97), c(.780 + .038 * l, -.052 * l, z * .94)],
             [.0100, .0098, .0090, .0074], "Skin", H, segs=6)
    tube(m, [c(.716, -.004, .020), c(.738, -.012, .043), c(.762, -.024, .050), c(.782, -.034, .044)], [.0135, .0125, .0108, .0082], "Skin", H, segs=6)
    return m.with_mirror()


LEG_X = .092


def leg_rings(rows, segs=10):
    return [ring((LEG_X + (r[4] if len(r) > 4 else 0), r[0], r[3]), X * r[1], Z * r[2], segs) for r in rows]


def leg_weights(ys):
    out = []
    for y in ys:
        if y > .85:
            k = np.clip((y - .85) / .10, 0, 1) * .6
            out.append({"Hips": k, "LeftUpperLeg": 1 - k})
        elif y > .2:
            k = np.clip((.538 - y) / .076, 0, 1)
            out.append({"LeftUpperLeg": 1 - k, "LeftLowerLeg": k})
        else:
            k = np.clip((.125 - y) / .06, 0, 1)
            out.append({"LeftLowerLeg": 1 - k, "LeftFoot": k})
    return out


LEG = [(.950, .076, .084, -.004), (.880, .084, .092, -.004), (.800, .079, .087, .000), (.700, .069, .077, .004), (.610, .059, .066, .005),
       (.550, .053, .060, .006), (.500, .050, .058, .008), (.455, .046, .053, .001), (.400, .049, .058, -.010), (.335, .049, .060, -.015),
       (.260, .041, .050, -.011), (.170, .032, .039, -.005), (.100, .030, .037, -.002), (.070, .030, .038, .000)]


def build_legs():
    m = Mesh()
    loft(m, leg_rings(LEG[3:]), "Skin", leg_weights([r[0] for r in LEG[3:]]))
    return m.with_mirror()


def build_socks(top):
    m = Mesh()
    ys = [y for y in (top, top - .035, .400, .335, .260, .170, .100, .070) if y <= top]
    rows = []
    for i, y in enumerate(ys):
        rows.append((y, *[np.interp(-y, [-r[0] for r in LEG], [r[k] for r in LEG]) + (.0055 if k < 3 else 0) + (.0015 if i < 2 and k < 3 else 0) for k in (1, 2, 3)]))
    mats = ["SockTrim"] + ["Sock"] * (len(rows) - 1)
    loft(m, leg_rings(rows), "Sock", leg_weights([r[0] for r in rows]), mats=mats)
    return m.with_mirror()


def build_boots(high):
    m = Mesh()
    # z, half width, top height, x shift towards the big toe
    rows = [(-.076, .020, .070, 0), (-.064, .0335, .098, 0), (-.020, .0385, .112, 0), (.030, .0395, .104, 0), (.062, .0415, .086, -.001),
            (.100, .0455, .068, -.003), (.133, .0480, .056, -.005), (.168, .0430, .047, -.007), (.196, .0290, .038, -.010), (.208, .0120, .028, -.011)]
    w = [{"LeftFoot": 1}] * 6 + [{"LeftFoot": .5, "LeftToes": .5}] + [{"LeftToes": 1}] * 3
    def section(z, hw, top, dx, lo, grow=0.0):
        h = top - lo
        return ring((LEG_X + dx, lo, z), X * (hw + grow), Y * h, 12, 2.6, Y * -.001)
    loft(m, [section(z, hw, t, dx, .016) for z, hw, t, dx in rows], "Boot", w)
    def sole(z, hw, dx, lo, hi):
        return ring((LEG_X + dx, (lo + hi) / 2, z), X * hw, Y * (hi - lo) / 2, 12, 5)
    loft(m, [sole(z, hw + .0045, dx, .000 if 1 < i < 7 else .004, .021) for i, (z, hw, t, dx) in enumerate(rows)], "Sole", w)
    c = lambda y, r, z: ring((LEG_X, y, z), X * r, Z * (r + .010), 10)
    if high:
        loft(m, [c(.096, .040, -.006), c(.135, .038, -.004), c(.165, .040, -.006), c(.163, .033, -.006)], "Boot",
             [{"LeftFoot": 1}, {"LeftFoot": .5, "LeftLowerLeg": .5}, {"LeftLowerLeg": 1}, {"LeftLowerLeg": 1}], cap=(False, False), mats=["Boot", "BootTrim", "BootTrim"])
    else:
        loft(m, [c(.090, .040, -.008), c(.110, .0395, -.010), c(.108, .033, -.010)], "BootTrim",
             [{"LeftFoot": 1}, {"LeftFoot": .8, "LeftLowerLeg": .2}, {"LeftFoot": .8, "LeftLowerLeg": .2}], cap=(False, False))
    for i, z in enumerate((.046, .062, .078, .094)):
        y = np.interp(z, [r[0] for r in rows], [r[2] for r in rows])
        box(m, (LEG_X - .002, y + .0015, z), (.034 - .002 * i, .005, .0075), "BootTrim", {"LeftFoot": 1}, basis=np.array([[1, 0, 0], [0, .9, .44], [0, -.44, .9]]))
    for sx in (-1, 1):  # side stripe
        box(m, (LEG_X + sx * .0405, .052, .040), (.006, .012, .070), "BootTrim", {"LeftFoot": 1}, basis=np.array([[1, 0, 0], [0, .94, .34], [0, -.34, .94]]))
    return m.with_mirror()


TORSO = [(.890, .183, .132, -.138), (.970, .175, .124, -.132), (1.050, .160, .110, -.116), (1.140, .157, .110, -.109), (1.230, .168, .119, -.111),
         (1.262, .171, .120, -.112), (1.302, .174, .120, -.114), (1.350, .174, .116, -.115), (1.402, .168, .104, -.112), (1.445, .150, .084, -.100),
         (1.474, .115, .066, -.089), (1.500, .074, .053, -.075)]


def torso_weights(p, _i):
    x, y, z = p
    keys = [(.95, "Hips"), (1.09, "Spine"), (1.22, "Chest"), (1.36, "UpperChest")]
    w = {}
    if y <= .95:
        w["Hips"] = 1.0
        lift = np.clip((.98 - y) / .08, 0, 1) * np.clip(z / .10, 0, 1) * .55  # front hem rides on the thighs
        if lift > 0:
            side = np.clip(.5 + x / .10, 0, 1)
            w = {"Hips": 1 - lift, "LeftUpperLeg": lift * side, "RightUpperLeg": lift * (1 - side)}
    elif y >= 1.36:
        k = np.clip((y - 1.465) / .04, 0, 1) * .35
        w = {"UpperChest": 1 - k, "Neck": k}
    else:
        for (a, na), (b, nb) in zip(keys, keys[1:]):
            if a <= y <= b:
                t = (y - a) / (b - a)
                w = {na: 1 - t, nb: t}
    return w


def torso_rings(grow=0.0, rows=None, segs=18):
    return [ring((0, y, 0), X * (hw + grow), Z * (zf + grow), segs, 2.5, Z * (grow - zb)) for y, hw, zf, zb in rows or TORSO]


def sleeve(m, rows, mats, weights=None):
    """rows: x, radius and optionally how far the ring hangs below the arm axis."""
    w = shoulder_weights([r[0] for r in rows], list(weights or [{"LeftUpperArm": 1}] * len(rows)))
    loft(m, [ring((r[0], 1.435 - (r[2] if len(r) > 2 else 0), -.015), Z * r[1] * 1.05, Y * r[1], 12) for r in rows], mats[0], w, cap=(True, False), mats=mats)


def build_shirt(sleeveless=False):
    m = Mesh()
    rows = [(.905, .172, .120, -.126)] + TORSO + [(1.490, .062, .044, -.066)]
    if sleeveless:
        rows[9:11] = [(1.402, .150, .100, -.108), (1.445, .118, .080, -.096)]
        rows[11] = (1.474, .098, .066, -.089)
    loft(m, torso_rings(rows=rows), "Top", torso_weights, cap=(False, False),
         mats=["TopTrim"] + ["Top"] * 5 + ["Top" if sleeveless else "TopTrim"] + ["Top"] * 4 + ["TopTrim"] * 2)
    if sleeveless:
        return m
    s = Mesh()
    sleeve(s, [(.100, .026, .012), (.114, .036, .014), (.134, .043, .014), (.160, .054, .009), (.200, .064, .002), (.265, .064), (.325, .067), (.340, .067), (.334, .057)],
           ["Top"] * 6 + ["TopTrim"] * 2)
    m.join(s.with_mirror())
    # back number 10, laid on the shirt surface
    for x0, y0, w, h in ((.045, 1.375, .020, .080), (.000, 1.375, .020, .080), (-.044, 1.375, .020, .080), (-.022, 1.405, .036, .020), (-.022, 1.345, .036, .020)):
        z = lambda y: np.interp(y, [r[0] for r in TORSO], [r[3] for r in TORSO])
        if x0 == .000:
            x0, w = .000, .020
        ang = np.arctan2(z(y0 + h / 2) - z(y0 - h / 2), h)
        box(m, (x0, y0, z(y0) + .0006), (w, h, .006), "TopTrim", {"UpperChest": 1}, basis=np.array([[1, 0, 0], [0, np.cos(ang), -np.sin(ang)], [0, np.sin(ang), np.cos(ang)]]))
    return m


def build_hoodie():
    m = Mesh()
    rows = [(.905, .162, .112, -.118), (.898, .176, .126, -.130), (.940, .180, .130, -.134)] + [(y, hw + .014, zf + .014, zb - .014) for y, hw, zf, zb in TORSO[1:10]]
    rows += [(1.480, .124, .078, -.098), (1.502, .082, .062, -.084), (1.490, .064, .047, -.068)]
    loft(m, torso_rings(rows=rows), "Top", torso_weights, cap=(False, False), mats=["TopTrim"] * 2 + ["Top"] * 11 + ["TopTrim"])
    s = Mesh()
    xs = [(.096, .030, .010), (.108, .042, .013), (.130, .053, .013), (.160, .065, .007), (.205, .074, .001), (.270, .073), (.340, .069), (.405, .066), (.445, .063), (.485, .064), (.550, .062),
          (.620, .058), (.662, .054), (.672, .040), (.705, .037), (.702, .029)]
    w = limb_weights([r[0] for r in xs], .445, "LeftUpperArm", "LeftLowerArm", .045)
    sleeve(s, xs, ["Top"] * 12 + ["TopTrim"] * 3, w)
    m.join(s.with_mirror())
    # hood resting on the shoulders, pocket, drawstrings
    U = {"UpperChest": .85, "Neck": .15}
    a = np.radians(np.linspace(-28, 208, 11))
    droop = np.maximum(-np.sin(a), 0)
    tube(m, [(np.cos(t) * -.098, 1.492 + .004 * np.sin(t) - .028 * d, -.012 - np.sin(-t) * -.082 - .020 * d) for t, d in zip(-a, np.maximum(np.sin(a), 0))],
         [.020 + .022 * d for d in np.maximum(np.sin(a), 0)], "Top", U, segs=7)
    box(m, (0, 1.010, .124), (.190, .100, .016), "Top", {"Hips": .5, "Spine": .5}, taper=.72)
    for sx in (-1, 1):
        tube(m, [(sx * .034, 1.462, .078), (sx * .036, 1.400, .124), (sx * .037, 1.335, .137)], .0038, "TopTrim", {"UpperChest": 1}, segs=4)
    return m


def hips_weights(p, _i):
    x, y, z = p
    k = np.clip((.965 - y) / .11, 0, 1) * .75
    side = np.clip(.5 + x / .07, 0, 1)
    return {"Hips": 1 - k, "LeftUpperLeg": k * side, "RightUpperLeg": k * (1 - side)}


def build_bottoms(rows, mats, weights):
    m = Mesh()
    top = [(1.012, .140, .094, -.100), (1.018, .149, .099, -.105), (.985, .152, .101, -.110), (.935, .162, .110, -.122), (.880, .172, .116, -.130), (.838, .158, .096, -.110)]
    loft(m, torso_rings(rows=top), "Bottom", hips_weights, cap=(False, True), mats=["BottomTrim"] * 2 + ["Bottom"] * 3)
    l = Mesh()
    loft(l, leg_rings(rows, 12), "Bottom", weights, cap=(False, False), mats=mats)
    return m.join(l.with_mirror())


def build_shorts():
    rows = [(.930, .080, .104, -.006, .000), (.860, .090, .108, -.006, .004), (.770, .092, .105, -.002, .006), (.690, .091, .102, .002, .006),
            (.625, .093, .103, .004, .006), (.605, .094, .104, .004, .006), (.612, .082, .092, .004, .006)]
    w = [{"Hips": .75, "LeftUpperLeg": .25}, {"Hips": .25, "LeftUpperLeg": .75}] + [{"LeftUpperLeg": 1}] * 5
    m = build_bottoms(rows, ["Bottom"] * 4 + ["BottomTrim"] * 2, w)
    s = Mesh()  # side stripe
    loft(s, [[np.array(p) for p in ((x, y, -.016), (x + .003, y, -.016), (x + .003, y, .018), (x, y, .018))] for y, x in ((.905, .1785), (.840, .1860), (.750, .1885), (.650, .1895), (.626, .1900))],
         "BottomTrim", [{"Hips": .6, "LeftUpperLeg": .4}] + [{"LeftUpperLeg": 1}] * 4)
    return m.join(s.with_mirror())


def build_joggers():
    rows = [(.930, .080, .104, -.006, .000), (.860, .090, .108, -.006, .003), (.770, .088, .099, -.002, .003), (.680, .079, .088, .002, .001), (.600, .071, .078, .004),
            (.545, .067, .074, .005), (.500, .065, .073, .006), (.455, .063, .070, .001), (.390, .064, .072, -.008), (.300, .062, .070, -.011), (.220, .057, .065, -.008),
            (.165, .054, .061, -.005), (.155, .042, .049, -.004), (.122, .041, .048, -.003), (.126, .034, .041, -.003)]
    w = [{"Hips": .75, "LeftUpperLeg": .25}, {"Hips": .25, "LeftUpperLeg": .75}] + [
        {"LeftUpperLeg": 1 - k, "LeftLowerLeg": k} for k in np.clip((.552 - np.array([r[0] for r in rows[2:]])) / .104, 0, 1)]
    m = build_bottoms(rows, ["Bottom"] * 11 + ["BottomTrim"] * 3, w)
    s = Mesh()
    loft(s, [[np.array(p) for p in ((x, y, -.012), (x + .0035, y, -.012), (x + .0035, y, .012), (x, y, .012))]
             for y, x in ((.900, .1790), (.840, .1835), (.750, .1800), (.660, .1700), (.560, .1590), (.500, .1565), (.440, .1555), (.340, .1550), (.230, .1495), (.175, .1460))],
         "BottomTrim", [{"Hips": .6, "LeftUpperLeg": .4}] + [{"LeftUpperLeg": 1}] * 3 + [{"LeftUpperLeg": .85, "LeftLowerLeg": .15}, {"LeftUpperLeg": .5, "LeftLowerLeg": .5}] + [{"LeftLowerLeg": 1}] * 4)
    return m.join(s.with_mirror())


# --- hair -----------------------------------------------------------------
def hairline(theta):
    """Lowest hair height around the skull: forehead, sideburns, nape."""
    f, side = np.sin(theta), abs(np.cos(theta))
    y = np.interp(f, [-1, -.5, -.05, .25, .55, .8, 1], [1.592, 1.600, 1.648, 1.672, 1.722, 1.744, 1.748])
    return y + .006 * side


def cap_mesh(m, off, mat="Hair", segs=22, rows=8, low=hairline, lift=None):
    """Shell over the scalp. off(theta, t): thickness, t = 0 at the hairline and 1 at the crown."""
    loops = []
    for r in range(rows + 1):
        t = r / rows
        loop = []
        for k in range(segs):
            th = 2 * np.pi * k / segs
            y0 = low(th)
            y = y0 + (1.8055 - y0) * (1 - (1 - t) ** 1.35)
            p = head_point(th, min(y, 1.8055), off(th, t))
            loop.append(p + (lift(th, t) if lift else 0))
        loops.append(loop)
    inner = [[p * [.94, 1, .94] + [0, .002, 0] for p in loops[0]]]
    loft(m, inner + loops, mat, lambda p, i: {"Head": 1}, cap=(False, True))


def build_hair():
    rng = np.random.default_rng(7)
    H = {"Head": 1}
    out = {}
    m = Mesh()
    cap_mesh(m, lambda th, t: .0035 + .002 * t)
    out["Buzz"] = m
    m = Mesh()
    noise = rng.uniform(-1, 1, (32, 12))
    def crop(th, t):
        front = max(np.sin(th), 0)
        top = np.clip((t - .30) / .35, 0, 1)
        return .004 + .005 * t + top * (.014 + .016 * front) + .005 * top * noise[int(th * 5) % 32, int(t * 11)]
    cap_mesh(m, crop, lift=lambda th, t: np.array([0, .008, .008]) * np.clip((t - .3) / .4, 0, 1) * max(np.sin(th), 0))
    out["Crop"] = m
    m = Mesh()
    cap_mesh(m, lambda th, t: .004 + .010 * np.clip((t - .25) / .3, 0, 1))
    for i in range(58):
        th, y = rng.uniform(0, 2 * np.pi), rng.uniform(1.748, 1.806)
        r = rng.uniform(.017, .025)
        blob(m, head_point(th, y, .016 + rng.uniform(0, .010)) + [0, .004, .006 * max(np.sin(th), 0)], (r, r * .9, r), "Hair", H, jitter=.10, rng=rng)
    out["Curls"] = m
    m = Mesh()
    bump = rng.uniform(-1, 1, (40, 12))
    cap_mesh(m, lambda th, t: .006 + .056 * np.sin(np.clip(t * 1.5, 0, 1) * np.pi / 2) ** .8 + .005 * bump[int(th * 6) % 40, int(t * 11)], segs=26, rows=9)
    out["Afro"] = m
    m = Mesh()
    cap_mesh(m, lambda th, t: .0030)
    for i in range(9):
        a = (i - 4) / 4
        th0 = np.pi / 2 - a * 1.05
        pts = [head_point(th0, y, .006) for y in np.linspace(hairline(th0) + .004, 1.800, 5)]
        pts += [head_point(-th0, y, .006) for y in np.linspace(1.796, 1.640, 6)]
        end = pts[-1]
        pts += [end + [-a * .010, -.040, -.012], end + [-a * .016, -.085, -.018], end + [-a * .020, -.125, -.014]]
        tube(m, pts, [.0075] * 11 + [.0080, .0076, .0050], "Hair", [H] * 11 + [H, {"Head": .75, "Neck": .25}, {"Head": .5, "Neck": .5}], segs=5)
    out["Braids"] = m
    m = Mesh()
    cap_mesh(m, lambda th, t: .006 + .007 * np.sin(t * np.pi))
    blob(m, (0, 1.800, -.086), (.036, .034, .036), "Hair", H, subdiv=2, jitter=.05, rng=rng)
    tube(m, [(0, 1.784, -.066), (0, 1.791, -.074)], .022, "Accessory", H, segs=8)
    out["Bun"] = m
    return out


def build_accessories():
    out, H = {}, {"Head": 1}
    m = Mesh()
    band = lambda y, o: [head_point(2 * np.pi * k / 22, y + .012 * np.sin(2 * np.pi * k / 22), o) for k in range(22)]
    loft(m, [band(1.722, .004), band(1.722, .0105), band(1.752, .0125), band(1.752, .004)], "Accessory", [H] * 4, cap=(False, False))
    out["Headband"] = m
    m = Mesh()
    low = lambda th: 1.722 + .010 * np.sin(th)
    cap_mesh(m, lambda th, t: .011 + .006 * np.sin(t * np.pi / 2), mat="Accessory", low=low, rows=6)
    pts = []
    for s in np.linspace(-1, 1, 9):
        th = np.pi / 2 - s * 1.05
        a = head_point(th, low(th) + .004, .010)
        pts.append((a, a + np.array([0, -.020 - .012 * abs(s), .072 * np.sqrt(max(0, 1 - s * s * .92))])))
    v = [p for a, b in pts for p in (a, b)] + [p - np.array([0, .006, 0]) for a, b in pts for p in (a, b)]
    n = len(pts) * 2
    f = []
    for i in range(len(pts) - 1):
        j = 2 * i
        f += [(j, j + 2, j + 3, j + 1), (n + j, n + j + 1, n + j + 3, n + j + 2), (j + 1, j + 3, n + j + 3, n + j + 1)]
    m.add(v, f, "Accessory", H)
    blob(m, (0, 1.825, -.010), (.007, .005, .007), "Metal", H, subdiv=1)
    out["Cap"] = m
    m = Mesh()
    s = Mesh()
    box(s, (.0325, 1.680, .1010), (.050, .030, .006), "Accessory", H, basis=np.array([[.95, 0, .30], [0, 1, 0], [-.30, 0, .95]]), taper=1.08)
    tube(s, [(.054, 1.690, .094), (.076, 1.690, .058), (.084, 1.688, -.012)], .0030, "Metal", H, segs=4)
    m.join(s.with_mirror())
    box(m, (0, 1.690, .1085), (.020, .005, .005), "Metal", H)
    out["Shades"] = m
    m = Mesh()
    L = {"LeftLowerArm": 1}
    r = lambda x, k: ring((x, 1.435, -.015), Z * k, Y * k, 10)
    loft(m, [r(.630, .028), r(.630, .037), r(.676, .035), r(.676, .024)], "Accessory", [L] * 4, cap=(False, False))
    out["Wristbands"] = m.with_mirror()
    m = Mesh()
    pts = []
    for t in np.linspace(0, 2 * np.pi, 29)[:-1]:
        y = 1.497 - .092 * max(np.sin(t), 0) ** 1.6
        hw, zf, zb = (np.interp(y, [r[0] for r in TORSO], [r[k] for r in TORSO]) for k in (1, 2, 3))
        x = np.cos(t) * (.080 if np.sin(t) < 0 else .080 * (1 - .35 * np.sin(t) ** 2))
        z = (zf + .006) * np.sqrt(max(0, 1 - (x / hw) ** 2)) if np.sin(t) > .15 else (np.interp(np.sin(t), [-1, 0, .15], [zb - .006, .010, .034]))
        pts.append((x, y, z))
    tube(m, pts + pts[:1], .0034, "Metal", {"UpperChest": 1}, segs=5, cap=(False, False))
    box(m, (0, 1.392, .1130), (.022, .028, .006), "Metal", {"UpperChest": 1})
    out["Chain"] = m
    return out


# --- armature and clips ----------------------------------------------------
def build_armature():
    arm = bpy.data.armatures.new("Rig")
    ob = bpy.data.objects.new("Freestyler", arm)
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode="EDIT")
    for i, (n, parent, h, t, _z) in enumerate(rig.BONES):
        b = arm.edit_bones.new(n)
        b.head, b.tail = [(p[0], -p[2], p[1]) for p in (h, t)]
        z = rig.REST[i][:, 2]
        b.align_roll((z[0], -z[2], z[1]))
        if parent:
            b.parent = arm.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    for p in ob.pose.bones:
        p.rotation_mode = "QUATERNION"
    return ob


def quat_mat(q):
    x, y, z, w = np.moveaxis(q, -1, 0)
    return np.stack([np.stack([1 - 2 * (y * y + z * z), 2 * (x * y - w * z), 2 * (x * z + w * y)], -1),
                     np.stack([2 * (x * y + w * z), 1 - 2 * (x * x + z * z), 2 * (y * z - w * x)], -1),
                     np.stack([2 * (x * z - w * y), 2 * (y * z + w * x), 1 - 2 * (x * x + y * y)], -1)], -2)


def add_clips(ob, path):
    data = np.load(path)
    ob.animation_data_create()
    scene = bpy.context.scene
    scene.render.fps = 60
    for name in sorted({k.split("/")[0] for k in data.files}):
        glob, hips, fps = quat_mat(data[name + "/q"]), data[name + "/p"], float(data[name + "/m"][0])
        act = bpy.data.actions.new(name)
        act.use_fake_user = True
        ob.animation_data.action = act
        frames = np.arange(len(glob)) * 60.0 / fps
        def curve(path_, idx, vals):
            fc = act.fcurve_ensure_for_datablock(ob, path_, index=idx)
            fc.keyframe_points.add(len(vals))
            fc.keyframe_points.foreach_set("co", np.stack([frames, vals], 1).ravel())
            fc.keyframe_points.foreach_set("interpolation", [1] * len(vals))
            fc.update()
        for i, bone in enumerate(rig.NAMES):
            p = rig.PARENT[i]
            rest = rig.REST[i] if p < 0 else rig.REST[p].T @ rig.REST[i]
            pose = glob[:, i] if p < 0 else glob[:, p].swapaxes(-1, -2) @ glob[:, i]
            basis = rest.T @ pose
            q = np.array([Matrix(m.tolist()).to_quaternion()[:] for m in basis])
            for f in range(1, len(q)):
                if q[f] @ q[f - 1] < 0:
                    q[f] *= -1
            for c in range(4):
                curve(f'pose.bones["{bone}"].rotation_quaternion', c, q[:, c])
        off = (hips - rig.HEAD[0]) @ rig.REST[0]
        for c in range(3):
            curve('pose.bones["Hips"].location', c, off[:, c])
    ob.animation_data.action = None


def main(clips, out):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mats = {n: material(n, hex_rgb(c), r, 1.0 if n == "Metal" else 0.0) for n, (c, r) in MATS.items()}
    arm = build_armature()
    parts = {"Face": build_head(), "Arms": build_arms(), "Hands": build_hands(), "Legs": build_legs(),
             "Top_Jersey": build_shirt(), "Top_Vest": build_shirt(True), "Top_Hoodie": build_hoodie(),
             "Bottom_Shorts": build_shorts(), "Bottom_Joggers": build_joggers(),
             "Socks_Crew": build_socks(.255), "Socks_Long": build_socks(.445),
             "Boots_Low": build_boots(False), "Boots_High": build_boots(True)}
    parts.update({"Hair_" + k: v for k, v in build_hair().items()})
    parts.update({"Acc_" + k: v for k, v in build_accessories().items()})
    total = 0
    for name, mesh in parts.items():
        if name == "Face" or name.startswith("Hair_") or name in ("Acc_Headband", "Acc_Cap", "Acc_Shades"):  # stylised: slightly larger head
            mesh.v = [tuple(np.array([0, 1.545, -.005]) + (np.array(p) - [0, 1.545, -.005]) * (1 + .07 * min(1, max(0, (p[1] - 1.52) / .05))) - [0, .012 * min(1, max(0, (p[1] - 1.52) / .05)), 0]) for p in mesh.v]
        ob = mesh.object(name, mats, arm, smooth_deg=38)
        total += sum(len(p.vertices) - 2 for p in ob.data.polygons)
    add_clips(arm, clips)
    print("parts", len(parts), "triangles in whole wardrobe", total)
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_animation_mode="ACTIONS", export_yup=True, export_skins=True,
                              export_force_sampling=False, export_optimize_animation_size=False, export_apply=False)


if __name__ == "__main__":
    main(*sys.argv[1:3])
