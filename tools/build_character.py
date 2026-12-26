"""Builds assets/characters/freestyler.glb, people.png and people_normal.png: skinned bodies, faces, kit, hair, accessories.

Usage: python3 -m venv v && v/bin/pip install bpy numpy scipy pillow && MAKEHUMAN=<folder, see human.py> v/bin/python tools/build_character.py assets/characters
Every wardrobe piece is its own object so the game can put a person together. The red of the vertex colour is the number of the slot in
SLOTS, blue is how loose the cloth hangs there. Kit pieces come as cut for a man, with _F as cut for a woman.
"""
import os
import sys

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage
from scipy.spatial import cKDTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import atlas  # noqa: E402
import human  # noqa: E402
import rig  # noqa: E402
from human import MH, Body, Garment  # noqa: E402

# The first two are painted from the skin sheet, the others from the kit sheet, where green mixes in the slot after them.
SLOTS = ["Skin", "Plain", "Hair", "HairTrim", "Top", "TopTrim", "Bottom", "BottomTrim", "Sock", "SockTrim", "Boot", "BootTrim", "Sole", "SoleTrim",
         "Accessory", "Metal"]
MACRO = "macrodetails/"
SKIN, KIT = atlas.Sheet(), atlas.Sheet()


def person(sex, muscle=.35, extra=(), **races):
    """Morph targets of a young adult."""
    t = {f"{MACRO}universal-{sex}-young-averagemuscle-averageweight": 1 - muscle, f"{MACRO}universal-{sex}-young-maxmuscle-averageweight": muscle}
    t.update({f"{MACRO}{race}-{sex}-young": k for race, k in races.items()})
    t.update(dict(extra))
    return t


# name, picture of the skin, eyebrows, targets
FACES = [
    ("M1", "ML", 12, person("male", caucasian=.55, african=.45, extra=[("head/head-oval", .5), ("chin/chin-width-incr", .3)])),
    ("M2", "MD", 9, person("male", african=1, extra=[("head/head-square", .5), ("nose/nose-width2-decr", .3)])),
    ("M3", "ML", 4, person("male", asian=.8, caucasian=.2, extra=[("head/head-diamond", .4), ("nose/nose-hump-incr", .2)])),
    ("M4", "MB", 11, person("male", caucasian=1, extra=[("head/head-rectangular", .5), ("chin/chin-prominent-incr", .3), ("nose/nose-hump-incr", .4)])),
    ("F1", "FL", 2, person("female", caucasian=.6, african=.4, extra=[("head/head-oval", .6), ("mouth/mouth-lowerlip-volume-incr", .3)])),
    ("F2", "FD", 3, person("female", african=1, extra=[("head/head-oval", .4), ("cheek/l-cheek-bones-incr", .4), ("cheek/r-cheek-bones-incr", .4)])),
    ("F3", "FL", 4, person("female", asian=.9, caucasian=.1, extra=[("head/head-round", .3)])),
    ("F4", "FL", 8, person("female", caucasian=1, extra=[("nose/nose-scale-depth-decr", .4), ("nose/nose-point-up", .4), ("chin/chin-triangle", .3)])),
]
SKINS = {"ML": "young_caucasian_male/young_lightskinned_male_diffuse.png", "MD": "young_african_male/young_darkskinned_male_diffuse.png",
         "MB": "young_caucasian_male/young_lightskinned_male_diffuse.png",
         "FL": "young_caucasian_female/young_lightskinned_female_diffuse.png", "FD": "young_african_female/young_darkskinned_female_diffuse.png"}


def step(a, b, x):
    t = np.clip((np.asarray(x, dtype=float) - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


class Piece:
    """v: points, w: weights of human.Body.bones, faces with one uv on the sheet and one slot number each, loose per point."""

    def __init__(self, v, w, faces, uv, slot, loose=None):
        self.v, self.w, self.faces = np.asarray(v, dtype=float), np.asarray(w, dtype=float), [list(f) for f in faces]
        self.uv = [np.asarray(u, dtype=float) for u in uv]
        self.slot = [SLOTS.index(slot)] * len(self.faces) if isinstance(slot, str) else list(slot)
        self.loose = np.zeros(len(self.v)) if loose is None else np.asarray(loose, dtype=float)

    def centers(self):
        return np.array([self.v[f].mean(0) for f in self.faces])

    def only(self, mask):
        """The faces of mask, without the points nobody uses any more."""
        faces = [f for f, m in zip(self.faces, mask) if m]
        used = np.unique([i for f in faces for i in f])
        new = np.zeros(len(self.v), dtype=int)
        new[used] = np.arange(len(used))
        pick = lambda a: [x for x, m in zip(a, mask) if m]
        return Piece(self.v[used], self.w[used], [new[f] for f in faces], pick(self.uv), pick(self.slot), self.loose[used])

    def sliced(self, d):
        """The part where d (one number per point) is not negative, cut cleanly through the faces."""
        v, w, loose, made = list(self.v), list(self.w), list(self.loose), {}
        faces, uvs, slots = [], [], []
        for f, uv, s in zip(self.faces, self.uv, self.slot):
            nf, nu = [], []
            for i in range(len(f)):
                a, b, ua, ub = f[i], f[(i + 1) % len(f)], uv[i], uv[(i + 1) % len(f)]
                if d[a] >= 0:
                    nf.append(a)
                    nu.append(ua)
                if (d[a] >= 0) != (d[b] >= 0):
                    t = d[a] / (d[a] - d[b])
                    key = (min(a, b), max(a, b))
                    if key not in made:
                        made[key] = len(v)
                        v.append(self.v[a] + (self.v[b] - self.v[a]) * t)
                        w.append(self.w[a] + (self.w[b] - self.w[a]) * t)
                        loose.append(self.loose[a] + (self.loose[b] - self.loose[a]) * t)
                    nf.append(made[key])
                    nu.append(ua + (ub - ua) * t)
            if len(nf) > 2:
                faces.append(nf)
                uvs.append(nu)
                slots.append(s)
        out = Piece(v, w, faces, uvs, slots, loose)
        return out.only([True] * len(faces))

    def join(self, o):
        n = len(self.v)
        return Piece(np.concatenate([self.v, o.v]), np.concatenate([self.w, o.w]), self.faces + [[i + n for i in f] for f in o.faces],
                     self.uv + o.uv, self.slot + o.slot, np.concatenate([self.loose, o.loose]))

    def welded(self):
        """Points at the same place become one, so that the light runs over the seam between two parts."""
        _, first, to = np.unique(np.round(self.v, 5), axis=0, return_index=True, return_inverse=True)
        to = to.ravel()
        return Piece(self.v[first], self.w[first], [[to[i] for i in f] for f in self.faces], self.uv, self.slot, self.loose[first])

    def normals(self):
        n = np.zeros_like(self.v)
        for f in self.faces:
            for k in range(1, len(f) - 1):
                c = np.cross(self.v[f[k]] - self.v[f[0]], self.v[f[k + 1]] - self.v[f[0]])
                n[[f[0], f[k], f[k + 1]]] += c
        return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)

    def border(self):
        """Points on open edges."""
        count = {}
        for f in self.faces:
            for a, b in zip(f, f[1:] + f[:1]):
                count[min(a, b), max(a, b)] = count.get((min(a, b), max(a, b)), 0) + 1
        return np.unique([i for e, n in count.items() if n == 1 for i in e])

    def edge(self):
        """The open edges as a dense row of points."""
        count = {}
        for f in self.faces:
            for a, b in zip(f, f[1:] + f[:1]):
                count[min(a, b), max(a, b)] = count.get((min(a, b), max(a, b)), 0) + 1
        ends = np.array([e for e, n in count.items() if n == 1])
        t = np.linspace(0, 1, 12)[:, None, None]
        return (self.v[ends[:, 0]] * (1 - t) + self.v[ends[:, 1]] * t).reshape(-1, 3)

    def triangles(self):
        return sum(len(f) - 2 for f in self.faces)


def smooth(piece, values, rounds, hold=()):
    """Averages values (per point) with the neighbours."""
    links = [set() for _ in piece.v]
    for f in piece.faces:
        for a, b in zip(f, f[1:] + f[:1]):
            links[a].add(b)
            links[b].add(a)
    n = max(map(len, links))
    near = np.array([list(s) + [i] * (n - len(s)) for i, s in enumerate(links)])
    values = values.copy()
    keep = values[list(hold)].copy() if len(hold) else None
    for _ in range(rounds):
        values = values * .4 + values[near].mean(1) * .6
        if keep is not None:
            values[list(hold)] = keep
    return values


# --- skin --------------------------------------------------------------------------------------------------------------------------
HEAD_BOX, NECK_BOX = (.636, .144, .999, .823), (.18, .775, .58, .975)
SOCKET_BOX, MOUTH_BOX = (.006, .54, .157, .64), (.752, .006, .93, .142)


def inside(uv, box, margin=.0):
    return box[0] - margin <= uv[0] <= box[2] + margin and box[1] - margin <= uv[1] <= box[3] + margin


def rate(im):
    """How much brighter or darker than usual the skin is, per colour."""
    lin = atlas.linear(im[..., :3])
    h, w = lin.shape[:2]
    face = lin[int((1 - .62) * h):int((1 - .35) * h), int(.76 * w):int(.88 * w)].reshape(-1, 3)
    return lin / np.median(face, 0)


def skin_cells(ref):
    """One cell per picture of a head, and those the others share. Returns name -> [(box in the uv of MakeHuman, cell)]."""
    out, pictures = {}, {k: atlas.picture(f"{MH}/data/skins/{f}") for k, f in SKINS.items()}
    rates = {k: rate(im) for k, im in pictures.items()}
    head = [k for k, g in enumerate(ref.group) if g == "body" and inside(ref.uv[ref.face_uv[k]].mean(0), HEAD_BOX)]

    def paint(cell, amounts, box):
        cell.put(np.concatenate([atlas.cut(atlas.keep(amounts), box, (cell.w, cell.h)), np.ones((cell.h, cell.w, 1))], -1))

    for k in SKINS:
        cell = SKIN.cell(512, 960)
        if k == "MB":  # a short beard
            box = np.array(HEAD_BOX)
            uv = {i: (ref.uv[i] - box[:2]) / (box[2:] - box[:2]) for f in head for i in ref.face_uv[f]}
            table = np.zeros((len(ref.uv), 2))
            for i, p in uv.items():
                table[i] = p
            at = cell.positions(table, ref.v, [ref.faces[f] for f in head], [ref.face_uv[f] for f in head])
            x, y, z = np.moveaxis(at, -1, 0)
            mouth = ref.joint("mouth")
            jaw = step(1.690, 1.655, y + .10 * np.clip(.075 - z, 0, 1)) * step(1.535, 1.575, y)
            lips = np.exp(-((x / .026) ** 2 + ((y - mouth[1] - .003) / .010) ** 2) ** 2) * (z > .08)
            cheek = np.exp(-(((np.abs(x) - .034) / .020) ** 2 + ((y - 1.672) / .022) ** 2) ** 2) * (z > .05)
            beard = np.nan_to_num(jaw * (1 - lips) * (1 - cheek) * (z > -.012))
            grain = 1 + .16 * atlas.noise((960, 512), .7, 3)
            paint(cell, rates[k], HEAD_BOX)
            s = cell.sheet.px[cell.y:cell.y + cell.h, cell.x:cell.x + cell.w]
            s[..., :3] *= (1 - np.clip(beard * .42 * grain, 0, .8))[..., None] * [1.0, 1.03, 1.06] ** beard[..., None]
        else:
            paint(cell, rates[k], HEAD_BOX)
        out[k] = [(HEAD_BOX, cell)]
    for k in SKINS:
        cell = SKIN.cell(256, 128)
        paint(cell, rates[k], NECK_BOX)
        out[k].append((NECK_BOX, cell))
    socket, mouth = SKIN.cell(128, 96), SKIN.cell(128, 96)
    paint(socket, rates["ML"], SOCKET_BOX)
    paint(mouth, rates["ML"], MOUTH_BOX)
    eye = SKIN.cell(128, 128)
    eye.put(np.concatenate([atlas.keep(atlas.cut(atlas.linear(atlas.picture(MH + "/data/eyes/materials/brown_eye.png")[..., :3]) * 1.3, (0, 0, 1, 1), (128, 128))),
                            np.ones((128, 128, 1))], -1))
    white = SKIN.cell(32, 32)
    white.put(np.concatenate([np.tile(atlas.keep([.62, .58, .50]), (32, 32, 1)), np.ones((32, 32, 1))], -1))
    for k in SKINS:
        out[k] += [(SOCKET_BOX, socket), (MOUTH_BOX, mouth)]
    out["eye"], out["white"], out["rates"] = eye, white, rates
    return out


def body_piece(body, faces, cells, v=None):
    """Faces of the base mesh as skin. cells: [(box, cell)], the first box a face lies in is taken."""
    uvs = []
    for k in faces:
        uv = body.uv[body.face_uv[k]]
        box, cell = next((b, c) for b, c in cells if inside(uv.mean(0), b))
        b = np.array(box)
        uvs.append(cell.at((uv - b[:2]) / (b[2:] - b[:2])))
    return Piece(body.v if v is None else v, body.w, [body.faces[k] for k in faces], uvs, "Skin").only([True] * len(faces))


def hands(body, faces):
    """The faces painted from the picture of a hand; it ends on a jagged line at the wrist."""
    return np.array([(body.v[body.faces[k]][:, 0].mean() ** 2 > .36) and body.uv[body.face_uv[k]][:, 1].mean() < .2 for k in faces])


def limb_cells(body, rates):
    """The left arm, hand and leg; the right ones are painted with the same pictures."""
    body_faces = [k for k, g in enumerate(body.group) if g == "body"]
    c = np.array([body.v[body.faces[k]].mean(0) for k in body_faces])
    uv = [body.uv[body.face_uv[k]] for k in body_faces]
    hand = hands(body, body_faces)
    groups = {"arm": (c[:, 0] > .115) & ~hand & (c[:, 1] > 1.27), "hand": hand & (c[:, 0] > 0), "leg": (c[:, 0] > 0) & (c[:, 1] > .09) & (c[:, 1] < .78)}
    out = {}
    for name, mask in groups.items():
        islands = {}
        for u in (u for u, m in zip(uv, mask) if m):
            islands.setdefault("big" if name == "hand" or u[:, 1].mean() > .2 else "small", []).append(u)
        out[name] = {k: (np.concatenate(u).min(0) - .003, np.concatenate(u).max(0) + .003) for k, u in islands.items()}
    return groups, out


def mirrors(body):
    """Point -> the same point on the other side."""
    tree = cKDTree(body.a)
    return tree.query(body.a * [-1, 1, 1])[1]


def build_limbs(body, cells, other):
    """Arms with hands, the shoulders a vest shows, and the lower legs."""
    faces = [k for k, g in enumerate(body.group) if g == "body"]
    key = {frozenset(body.faces[k]): k for k in faces}
    c = np.array([body.v[body.faces[k]].mean(0) for k in faces])

    def side(mask, box, cell):
        left = [k for k, m in zip(faces, mask) if m]
        b = np.concatenate(box)
        put = lambda uv: cell.at((uv - b[:2]) / (b[2:] - b[:2]))
        picked, uvs = [], []
        for k in left:
            uv = dict(zip(body.faces[k], body.uv[body.face_uv[k]]))
            picked.append(body.faces[k])
            uvs.append(put(np.array([uv[i] for i in body.faces[k]])))
            twin = key[frozenset(other[i] for i in body.faces[k])]
            back = {other[i]: p for i, p in uv.items()}
            picked.append(body.faces[twin])
            uvs.append(put(np.array([back[i] for i in body.faces[twin]])))
        return Piece(body.v, body.w, picked, uvs, "Skin").only([True] * len(picked))

    x, y = c[:, 0], c[:, 1]
    palm = hands(body, faces)
    hand = side(palm & (x > 0), *cells["hand"])
    chest = side((x > .118) & (x < .330) & (y > 1.27) & ((y > 1.36) | (c[:, 2] < .045) & (x > .128)), *cells["arm"])
    under = step(.200, .165, np.abs(chest.v[:, 0]))
    chest.v -= chest.normals() * (under * .007)[:, None]  # hidden there by the cloth
    whole = decimated(side((x > .270) & ~palm & (y > 1.33), *cells["arm"]).join(hand).welded(), .42, True)
    whole.v -= whole.normals() * (step(.325, .305, np.abs(whole.v[:, 0])) * .007)[:, None]
    legs = side((x > 0) & (y > .10) & (y < .72) & (x < .4), *cells["leg"])
    legs.v -= legs.normals() * (step(.57, .62, legs.v[:, 1]) * .016)[:, None]
    return {"Arms": whole, "Shoulders": chest, "Hands": decimated(hand, .36), "Legs": decimated(legs, .7)}


# --- heads -------------------------------------------------------------------------------------------------------------------------
def skull(v):
    """1 where all heads are the same, so that every hair and hat fits every face."""
    y0 = np.interp(v[:, 2], [-.05, .07], [1.600, 1.722])
    return step(y0, y0 + .055, v[:, 1])


def hung(garment, body, cell, slot):
    v, w, _ = garment.fit(body)
    return Piece(v, w, garment.faces, [cell.at(garment.uv[f]) for f in garment.face_uv], slot)


def only_image(folder):
    files = [f for f in sorted(os.listdir(folder)) if f.endswith(".png") and not any(k in f.lower() for k in ("norm", "bump", "_ao", "spec"))]
    return f"{folder}/{files[0]}"


def strands(folder, size, dark=1.0, sharp=1.0):
    """A hair picture as shade and outline."""
    im = atlas.picture(only_image(folder))
    lum = atlas.linear(im[..., :3]) @ [.3, .6, .1]
    solid = im[..., 3] > .5
    shade = np.where(solid, lum / max(np.mean(lum[solid]), 1e-3), 1.0)
    shade = atlas.spread(np.clip(shade, .12, 3), solid) ** .8 * dark
    small = atlas.cut(np.dstack([atlas.keep(shade), np.zeros_like(shade), np.zeros_like(shade), np.clip(im[..., 3] * sharp, 0, 1)]), (0, 0, 1, 1), size)
    small[..., 1:3] = 0
    return small


def tuck(piece, shirt):
    """Pulls the neck in wherever the collar covers it."""
    edge = shirt.edge()
    edge = edge[(np.abs(edge[:, 0]) < .13) & (edge[:, 1] > 1.40)]
    way = lambda v: (lambda d: d / np.linalg.norm(d, axis=1, keepdims=True))(v[:, [0, 2]] - [0, -.02])
    collar = edge[cKDTree(way(edge)).query(way(piece.v))[1], 1]
    piece.v -= piece.normals() * (step(0, .012, collar - piece.v[:, 1]) * .013)[:, None]


def build_heads(ref, cells, shirts):
    out, brows = {}, {}
    faces = [k for k, g in enumerate(ref.group) if g == "body"]
    c = np.array([ref.v[ref.faces[k]].mean(0) for k in faces])
    head = [k for k, p in zip(faces, c) if p[1] > 1.535 or p[1] > 1.425 and abs(p[0]) < .095]
    teeth = [k for k, g in enumerate(ref.group) if g in ("helper-upper-teeth", "helper-lower-teeth")]
    lash = KIT.cell(128, 128)
    lash.put(strands(f"{MH}/data/eyelashes/eyelashes02", (128, 128), .05))
    eyes = Garment("eyes/low-poly")
    for name, skin, brow, targets in FACES:
        body = Body(targets)
        s = skull(ref.v)[:, None]
        v = ref.v * s + body.v * (1 - s)
        base = body_piece(body, head, cells[skin], v)
        tuck(base, shirts[name[0] == "F"])
        covered = base.v[:, 1] - hairline(np.arctan2(base.v[:, 2] - .015, base.v[:, 0]))
        base.v -= base.normals() * (step(.012, .030, covered) * .007)[:, None]  # or it shines through the coarse hair of people far away
        lids = body.w[:, body.names.index("Lids")]
        base = base.join(body_piece_flat(body, teeth, cells["white"], v))
        e = hung(eyes, body, cells["eye"], "Plain")
        side = np.where(e.v[:, 0] > 0, body.names.index("LeftEye"), body.names.index("RightEye"))
        e.w = np.eye(len(body.names))[side]
        out["Face_" + name] = decimated(base, .40).join(e)
        if brow not in brows:
            brows[brow] = KIT.cell(128, 128)
            brows[brow].put(strands(f"{MH}/data/eyebrows/eyebrow{brow:03d}", (128, 128), .45, 2.2))
        cut = hung(Garment(f"eyebrows/eyebrow{brow:03d}"), body, brows[brow], "Hair")
        cut.v += (v - body.v)[cKDTree(body.v).query(cut.v)[1]]  # the skull is that of all heads
        cut.v += cut.normals() * np.sign((cut.normals() * [0, 0, 1]).sum()) * .0016
        l = hung(Garment("eyelashes/eyelashes02"), body, lash, "Hair")
        near = cKDTree(body.v[lids > 0]).query(l.v)[1]
        l.w = body.w[lids > 0][near]
        out["Brows_" + name] = cut.join(l)
    return out


def body_piece_flat(body, faces, cell, v):
    return Piece(v, body.w, [body.faces[k] for k in faces], [cell.at([[.5, .5]] * len(body.faces[k])) for k in faces], "Plain").only([True] * len(faces))


# --- kit ---------------------------------------------------------------------------------------------------------------------------
EVEN = 6


class Suit:
    """A MakeHuman suit: the shirt or the trousers of it with their folds, in a cell of the kit sheet."""

    def __init__(self, name, upper, size):
        self.g = Garment("clothes/" + name)
        parts = self._parts()
        pick = max(parts, key=lambda p: p[1]) if upper else min(parts, key=lambda p: p[1])
        self.faces = pick[0]
        uv = np.concatenate([self.g.uv[self.g.face_uv[k]] for k in self.faces])
        self.box = np.concatenate([uv.min(0) - .006, uv.max(0) + .006])
        self.cell = KIT.cell(*size)
        load = lambda kind: atlas.cut(atlas.picture(f"{MH}/data/clothes/{name}/{name}_{kind}.png"), self.box, size)
        self.normal, self.ao = load("normal")[..., :3], load("ao")[..., 0]

    def _parts(self):
        root = {}

        def find(a):
            while root.setdefault(a, a) != a:
                root[a] = root[root[a]]
                a = root[a]
            return a
        for f in self.g.faces:
            for i in f[1:]:
                root[find(i)] = find(f[0])
        parts = {}
        for k, f in enumerate(self.g.faces):
            parts.setdefault(find(f[0]), []).append(k)
        y = self.g.fit(REF, EVEN)[0][:, 1]
        return [(p, y[[i for k in p for i in self.g.faces[k]]].mean()) for p in parts.values() if len(p) > 200]

    def local(self, k):
        return (self.g.uv[self.g.face_uv[k]] - self.box[:2]) / (self.box[2:] - self.box[:2])

    def piece(self, body, slot):
        v, w, _ = self.g.fit(body, EVEN)
        return Piece(v, w, [self.g.faces[k] for k in self.faces], [self.cell.at(self.local(k)) for k in self.faces], slot).only([True] * len(self.faces))

    def positions(self, body):
        v, _, _ = self.g.fit(body, EVEN)
        flat = {}
        for k in self.faces:
            for i, uv in zip(self.g.face_uv[k], self.local(k)):
                flat[i] = uv
        table = np.zeros((max(flat) + 1, 2))
        for i, uv in flat.items():
            table[i] = uv
        return self.cell.positions(table, v, [self.g.faces[k] for k in self.faces], [self.g.face_uv[k] for k in self.faces])


def lift_legs(piece, body, keep=.35):
    """A shirt follows the thighs only a little."""
    for s in ("Left", "Right"):
        i = body.names.index(s + "UpperLeg")
        piece.w[:, body.names.index("Hips")] += piece.w[:, i] * (1 - keep)
        piece.w[:, i] *= keep


def fabric(h, w, seed=1):
    """The grain of knitted cloth, as a small bump."""
    y, x = np.mgrid[0:h, 0:w]
    return .5 * np.sin(x * np.pi / 2) * np.sin(y * np.pi / 2) + .35 * atlas.noise((h, w), .8, seed)


def dress(cell, at, shade, trim, normal, second=None, deep=1.0):
    known = ~np.isnan(at[..., 0])
    rgb = np.dstack([atlas.keep(shade), trim, np.zeros_like(shade) if second is None else second])
    cell.put(np.dstack([atlas.spread(np.nan_to_num(rgb, nan=.5), known), np.ones_like(shade)]), normal)


def near(at, points, width, soft=.0015):
    """1 on the pixels closer than width to one of the points."""
    d = np.full(at.shape[:2], 9.0)
    known = ~np.isnan(at[..., 0])
    d[known] = cKDTree(points).query(at[known])[0]
    return step(width + soft, width - soft, d)


def known_near(at, p, side):
    """The pixels within half a centimetre of a point on one side of the body."""
    return (np.nan_to_num(np.hypot(at[..., 0] - p[0], at[..., 1] - p[1]), nan=9) < .005) & side


def tilt(a, b):
    """Two normal maps on top of each other."""
    n = (a * 2 - 1) + (b * 2 - 1) * [1, 1, 0]
    return n / np.linalg.norm(n, axis=-1, keepdims=True) * .5 + .5


def build_tops(bodies):
    out = {}
    short, long = Suit("male_casualsuit06", True, (1024, 512)), Suit("male_casualsuit02", True, (1024, 512))
    for suit in (short, long):
        at = suit.positions(REF)
        x, y, z = np.moveaxis(at, -1, 0)
        p = suit.piece(REF, "Top")
        edge = p.edge()
        neck, hem, cuffs = edge[(np.abs(edge[:, 0]) < .13) & (edge[:, 1] > 1.40)], edge[edge[:, 1] < 1.0], edge[np.abs(edge[:, 0]) > .28]
        trim = np.maximum(near(at, neck, .017), near(at, cuffs, .016))
        if suit is short:
            seam = (step(.0085, .0060, np.abs(z + .012)) * (y > 1.40) * (np.abs(x) > .085))  # piping along the shoulder
            trim = np.maximum(trim, np.nan_to_num(seam))
        else:
            trim *= 0
            ends = np.maximum(near(at, hem, .050), near(at, cuffs, .048))
            low = np.nan_to_num(np.abs(x) < np.interp(y, [.985, 1.02, 1.13], [.128, .128, .078])) * (y > .985) * (y < 1.13) * (z > 0)
            pocket = ndimage.gaussian_filter(np.nan_to_num(low.astype(float)), 1.2)
        fold = np.clip((suit.ao - .55) / .45, 0, 1) * (.32 if suit is short else .15) + (.68 if suit is short else .85)
        stitch = near(at, neck, .0195, .0008) - near(at, neck, .0180, .0008) + near(at, cuffs, .0185, .0008) - near(at, cuffs, .0170, .0008)
        bump = .10 * fabric(*fold.shape)
        shade = fold * (1 - .30 * np.clip(stitch, 0, 1)) * (1 + .012 * fabric(*fold.shape))
        if suit is long:
            rib = np.sin(np.mgrid[0:fold.shape[0], 0:fold.shape[1]][1] * 2 * np.pi / 7)
            line = np.hypot(*np.gradient(pocket)) * 3
            shade = shade * (1 - .45 * np.clip(line, 0, 1)) * (1 - ends * (.12 - .06 * rib))
            bump = bump + pocket * 2.2 + ends * rib * .5
        stripes = np.nan_to_num(step(.30, .36, np.abs(((x / .058) % 1) - .5) * 2 * .5 + .25 - .02) * (np.abs(x) < .19) * (y < 1.42))
        dress(suit.cell, at, shade, trim, tilt(suit.normal, atlas.bumps(bump, 1.0)), stripes)
        if suit is short:
            back = np.argwhere(known_near(at, (0, 1.335), z < 0))
            across, down = np.argwhere(known_near(at, (.05, 1.335), z < 0)), np.argwhere(known_near(at, (0, 1.285), z < 0))
            o, a, d = back.mean(0), across.mean(0), down.mean(0)
            n = KIT.size
            du, dv = (a - o)[1] / .05 / n, (d - o)[0] / .05 / n  # sheet per metre, downwards in the picture
            print("BACK = vec4(%.5f, %.5f, %.3f, %.3f)" % ((suit.cell.x + o[1]) / n, (suit.cell.y + o[0]) / n, -1 / (du * .105), 1 / (dv * .205)))
    for tail, body in bodies.items():
        p = short.piece(body, "Top")
        lift_legs(p, body)
        c = p.centers()
        hem = step(1.18, .92, p.v[:, 1])
        end = step(.24, .33, np.abs(p.v[:, 0]))
        n = p.normals()
        out_ = n * [1, 0, 1]
        p.v += out_ * (hem * .010 + step(1.0, .90, p.v[:, 1]) * .010)[:, None] + n * (end * .006)[:, None]
        p.loose = np.clip(hem * .8 + end * .7, 0, 1)
        islands = np.array([(u.mean(0)) for u in p.uv])
        sleeve = np.abs(c[:, 0]) > .175
        out["Top_Jersey" + tail] = decimated(p, .45, True)
        body_part = p.only(~sleeves(p))
        out["Top_Vest" + tail] = decimated(body_part, .45, True)
        h = long.piece(body, "Top")
        lift_legs(h, body)
        n, far = h.normals(), np.abs(h.v[:, 0])
        body_ = step(1.47, 1.40, h.v[:, 1]) * step(.24, .17, far)
        cuff = step(.655, .675, far)
        h.v += n * (.008 + .015 * body_ + .010 * step(.20, .30, far) * (1 - cuff))[:, None]
        hem = step(1.16, .98, h.v[:, 1])
        h.v += n * [1, 0, 1] * (hem * .016 - step(.955, .925, h.v[:, 1]) * .026)[:, None]
        h.loose = hem * .4
        out["Top_Hoodie" + tail] = decimated(h, .9, True).join(hood(body, h))
    return out


def sleeves(p):
    """Faces of a shirt that belong to the sleeves, going by their own islands in the picture."""
    root = {}

    def find(a):
        while root.setdefault(a, a) != a:
            root[a] = root[root[a]]
            a = root[a]
        return a
    keys = [[tuple(np.round(u, 5)) for u in uv] for uv in p.uv]
    for k in keys:
        for i in k[1:]:
            root[find(i)] = find(k[0])
    c, groups = p.centers(), {}
    for i, k in enumerate(keys):
        groups.setdefault(find(k[0]), []).append(i)
    mask = np.zeros(len(p.faces), dtype=bool)
    for g in groups.values():
        if np.abs(c[g, 0]).mean() > .17:
            mask[g] = True
    return mask


def rings_piece(rings, w, cell, slot, closed=True, cap=False):
    """Skin over loops of points; the picture runs once around."""
    n = len(rings[0])
    v = np.concatenate(rings)
    weights = np.concatenate([np.tile(k, (n, 1)) for k in w]) if len(w) == len(rings) else np.asarray(w)
    faces, uv = [], []
    for r in range(len(rings) - 1):
        for k in range(n if closed else n - 1):
            a, b = r * n + k, r * n + (k + 1) % n
            faces.append([a, b, b + n, a + n])
            s, t = np.array([k, k + 1, k + 1, k]) / n, np.array([r, r, r + 1, r + 1]) / (len(rings) - 1)
            uv.append(cell.at(np.stack([s, t], 1)))
    if cap:
        for r in (0, len(rings) - 1):
            faces.append(list(range(r * n, r * n + n)))
            uv.append(cell.at([[.5, .5]] * n))
    return Piece(v, weights, faces, uv, slot)


def weights_of(body, **parts):
    w = np.zeros(len(body.names))
    for k, x in parts.items():
        w[body.names.index(k)] = x
    return w


def tube(pts, radii, segs, flat=1.0):
    pts, rings, ref = np.asarray(pts, dtype=float), [], np.array([0, 1.0, 0])
    for i, p in enumerate(pts):
        d = pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]
        d /= np.linalg.norm(d)
        if abs(d @ ref) > .95:
            ref = np.array([0, 0, 1.0])
        u = np.cross(d, ref)
        u /= np.linalg.norm(u)
        r = radii[i] if hasattr(radii, "__len__") else radii
        a = np.linspace(0, 2 * np.pi, segs, endpoint=False)
        rings.append(p + np.outer(np.cos(a), u) * r + np.outer(np.sin(a), np.cross(u, d)) * r * flat)
    return rings


def hood(body, shirt):
    """The hood lying on the back and the strings in front."""
    up = weights_of(body, UpperChest=.8, Neck=.2)
    a = np.radians(np.linspace(-28, 208, 13))
    back = np.maximum(np.sin(a), 0)
    ring = [(np.cos(t) * (.090 + .014 * d), 1.512 + .004 * (1 - d) - .034 * d, -.026 - np.sin(t) * .088 - .030 * d) for t, d in zip(a, back)]
    p = rings_piece(tube(ring, .006 + .047 * back ** .6, 10, .85), [up] * 13, PLAIN, "Top", cap=True)
    tree = tree_of(shirt)
    for s in (-1, 1):
        line = []
        for y in (1.462, 1.42, 1.37, 1.32):
            hit = tree.ray_cast(Vector((s * .032, y, 1)), Vector((0, 0, -1)))[0]
            line.append((s * .032, y, (hit.z if hit else .1) + .003))
        p = p.join(rings_piece(tube(line, .0032, 5), [weights_of(body, UpperChest=1)] * 4, PLAIN, "TopTrim", cap=True))
    return p


def tree_of(piece):
    return BVHTree.FromPolygons([Vector(p) for p in piece.v], piece.faces)


def build_bottoms(bodies):
    out = {}
    suit = Suit("male_casualsuit06", False, (1024, 768))
    at = suit.positions(REF)
    x, y, z = np.moveaxis(at, -1, 0)
    stripe = np.nan_to_num(step(.0125, .0110, np.abs(z - .003 - np.interp(y, [.1, .5, .9], [-.012, .004, .0]))) * (np.abs(x) > .115) * (y < .985))
    grain = fabric(*x.shape, 5)
    shade = np.nan_to_num((.62 + .38 * np.clip(suit.ao * 1.2, 0, 1)) * (1 + .012 * grain), nan=1.0)
    shade = np.where(y > .93, np.maximum(shade, .9), shade)
    dress(suit.cell, at, shade, stripe, tilt(suit.normal, atlas.bumps(grain, .10)))
    for tail, body in bodies.items():
        long = suit.piece(body, "Bottom")
        long.v -= long.normals() * [1, 0, 1] * (step(.94, .99, long.v[:, 1]) * .014)[:, None]  # the waist stays under a swinging shirt
        c = long.v
        low = step(.50, .16, c[:, 1])
        cuff = step(.185, .150, c[:, 1])
        axis = np.where(c[:, 0] > 0, .092, -.092)
        mid = np.stack([axis, c[:, 1], np.interp(c[:, 1], [.08, .30, .5], [-.004, -.012, .006])], 1)
        pull = 1 - .10 * low - .30 * cuff
        j = Piece(mid + (c - mid) * np.stack([pull, np.ones_like(pull), pull], 1), long.w, long.faces, long.uv, long.slot, step(.62, .3, c[:, 1]) * .35)
        out["Bottom_Joggers" + tail] = decimated(j.sliced(j.v[:, 1] - .118), .9)
        s = long.sliced(long.v[:, 1] - .585)
        s = flared(s, body)
        out["Bottom_Shorts" + tail] = s
    return out


def flared(p, body):
    """Football shorts: the legs hang away from the thighs and end in a trimmed hem."""
    v = p.v
    down = step(.93, .585, v[:, 1])
    side = np.sign(v[:, 0])
    dx, dz = v[:, 0] - side * .092, v[:, 2] - .004
    outer = np.clip(dx * side / np.maximum(np.hypot(dx, dz), 1e-6), -1, 1)
    grow = .30 * (.45 + .55 * step(-.9, .3, outer))
    p.v = np.stack([side * .092 + dx * (1 + down * grow) + side * down * .008 * (outer > -.5), v[:, 1], .004 + dz * (1 + down * grow * .95)], 1)
    p.v[:, 0] = np.where(np.abs(v[:, 0]) < .004, v[:, 0], p.v[:, 0])
    p.v = smooth(p, p.v, 3, p.border())
    p.v += p.normals() * .003
    p.loose = down * .9
    hem = p.v[:, 1] < .60
    p.slot = [SLOTS.index("Bottom")] * len(p.faces)
    return p


def around_leg(piece, cell, top):
    """uv around the leg and along it."""
    out = []
    for f in piece.faces:
        q = piece.v[f]
        cx = .092 * np.sign(q[:, 0].mean())
        u = (np.arctan2((q[:, 0] - cx) * np.sign(cx), q[:, 2] + .004) / (2 * np.pi) + .75) % 1
        u = np.where(u < u.max() - .5, u + 1, u)
        out.append(cell.at(np.stack([.04 + u * .84, np.clip(q[:, 1] / top, 0, 1)], 1)))
    return out


def build_socks(bodies):
    out = {}
    cell = KIT.cell(256, 256)
    v, u = np.mgrid[0:256, 0:256]
    y = (1 - v / 256) * .5
    rib = np.sin(u * 2 * np.pi / 8)
    trim = step(.0045, .0035, np.abs(y - .428)) + step(.0045, .0035, np.abs(y - .412)) + step(.0045, .0035, np.abs(y - .238)) + step(.0045, .0035, np.abs(y - .222))
    cell.put(np.dstack([atlas.keep(1 + .05 * rib), np.clip(trim, 0, 1), np.zeros((256, 256)), np.ones((256, 256))]), atlas.bumps(rib + .6 * fabric(256, 256, 8), .22))
    for tail, body in bodies.items():
        faces = [k for k, g in enumerate(body.group) if g == "body" and .02 < body.v[body.faces[k]][:, 1].min() and body.v[body.faces[k]][:, 1].max() < .56
                 and abs(body.v[body.faces[k]][:, 0]).max() < .4]
        leg = Piece(body.v, body.w, [body.faces[k] for k in faces], [np.zeros((len(body.faces[k]), 2)) for k in faces], "Sock").only([True] * len(faces))
        for name, top in (("Crew", .255), ("Long", .445)):
            s = leg.sliced(top - leg.v[:, 1])
            s = s.sliced(s.v[:, 1] - .045)
            s.v += s.normals() * (.0035 + .0012 * step(top - .03, top - .02, s.v[:, 1]))[:, None]
            s.uv = around_leg(s, cell, .5)
            out[f"Socks_{name}{tail}"] = s
    return out


def build_boots(bodies):
    out = {}
    g = Garment("clothes/shoes06")
    v, w, _ = g.fit(REF)
    mid = np.array([v[f].mean(0) for f in g.faces])
    uvc = np.array([g.uv[f].mean(0) for f in g.face_uv])
    size = 512
    cell = KIT.cell(size, size)
    shoe = [k for k in range(len(g.faces)) if not (uvc[k][0] > .77 and uvc[k][1] < .16)]
    left = [k for k in shoe if mid[k][0] > 0]
    at = cell.positions(g.uv, v, [g.faces[k] for k in left], [g.face_uv[k] for k in left])
    x, y, z = np.moveaxis(at, -1, 0)
    x = x - .092
    known = ~np.isnan(x)
    row = np.mgrid[0:size, 0:size][0]
    under = (1 - row / size) > .725  # the sole has its own part of the picture
    f = lambda a: np.nan_to_num(a)
    side = np.abs(x) > .018
    lace_zone = f(step(.021, .018, np.abs(x)) * step(.012, .022, z) * step(.112, .100, z) * (y > .045)) * ~under
    lace = lace_zone * f(step(.25, .45, np.sin(z * 2 * np.pi / .0135 + np.abs(x) * 60)))
    s = f(z + .75 * y)
    flash = f((step(.030, .034, s) - step(.060, .064, s - .25 * y)) * side * (y > .022) * step(.085, .078, y)) * ~under
    second = f((step(.076, .080, s) - step(.090, .094, s - .1 * y)) * side * (y > .022) * step(.070, .062, y)) * ~under
    midsole = f(step(.021, .019, y)) * ~under
    ridges = f(np.sin(z * 2 * np.pi / .0075 + 1.2 * np.cos(x * 90)) * step(.105, .125, z) * (y > .022)) * ~under
    heel = f(step(-.040, -.046, z) * (y > .022) * step(.075, .070, y)) * ~under
    rim = f(step(.088, .098, y + .18 * np.clip(z - .02, 0, 1))) * ~under
    trim = np.clip(np.maximum.reduce([flash, second, midsole, lace]), 0, 1)
    knit = fabric(size, size, 11)
    lugs = f(np.maximum(np.sin(z * 2 * np.pi / .022) * np.sin(x * 2 * np.pi / .020 + z * 40), -.2)) * under
    height = .5 * lace + .35 * np.clip(ridges, 0, 1) + .5 * flash + .4 * second + .5 * midsole + .12 * knit * ~under + .9 * np.clip(lugs, 0, 1) + .4 * heel
    shade = (1 + .05 * knit) * (1 - .45 * (lace_zone - lace).clip(0, 1)) * (1 + .10 * np.clip(ridges, -1, 1)) * (1 - .55 * rim) * (1 - .10 * heel)
    shade *= 1 - .25 * f(np.exp(-((y - .021) / .004) ** 2)) * ~under
    shade = np.where(under, .55 + .45 * np.clip(lugs * 2, 0, 1), shade)
    rgb = np.dstack([atlas.keep(shade), trim, np.zeros_like(shade)])
    cell.put(np.dstack([atlas.spread(rgb, known), np.ones_like(shade)]), atlas.spread(atlas.bumps(ndimage.gaussian_filter(height, .8), 1.6), known))
    for tail, body in bodies.items():
        v, w, _ = g.fit(body)
        v = v.copy()
        v[:, 1] = np.maximum(v[:, 1], .0)
        slots = [SLOTS.index("Sole" if uvc[k][1] > .725 or mid[k][1] < .012 else "Boot") for k in shoe]
        p = Piece(v, w, [g.faces[k] for k in shoe], [cell.at(g.uv[g.face_uv[k]]) for k in shoe], slots).only([True] * len(shoe))
        out["Boots_Low" + tail] = decimated(p, .62)
        faces = [k for k, gr in enumerate(body.group) if gr == "body" and body.v[body.faces[k]][:, 1].max() < .30 and body.v[body.faces[k]][:, 1].min() > .06]
        leg = Piece(body.v, body.w, [body.faces[k] for k in faces], [np.zeros((len(body.faces[k]), 2)) for k in faces], "Boot").only([True] * len(faces))
        collar = leg.sliced(.168 - leg.v[:, 1])
        collar = collar.sliced(collar.v[:, 1] - .078)
        collar.v += collar.normals() * (.0068 + .0015 * step(.158, .166, collar.v[:, 1]))[:, None]
        collar.uv = [SOCKET.at(np.clip(np.stack([u[:, 0], u[:, 1]], 1), 0, 1)) for u in around_unit(collar)]
        out["Boots_High" + tail] = out["Boots_Low" + tail].join(collar)
    return out


def around_unit(piece):
    out = []
    for f in piece.faces:
        q = piece.v[f]
        cx = .092 * np.sign(q[:, 0].mean())
        u = (np.arctan2((q[:, 0] - cx) * np.sign(cx), q[:, 2] + .004) / (2 * np.pi) + .75) % 1
        u = np.where(u < u.max() - .5, u + 1, u)
        out.append(np.stack([.04 + u * .84, (q[:, 1] - .07) / .11], 1))
    return out


# --- hair and what else is on the head ----------------------------------------------------------------------------------------------
def head_point(theta, y, off=0.0):
    """Point on the head; theta 0 = left ear, pi/2 = face."""
    d = Vector((np.cos(theta), 0, np.sin(theta)))
    hit, n, _, _ = HEAD_TREE.ray_cast(Vector((0, y, .015)) + d * .4, -d)
    p = np.array(hit) if hit else np.array([0, y, .015])
    return p + np.array(d) * off


def hairline(theta):
    """Lowest hair height around the skull: forehead, sideburns, nape."""
    y = np.interp(np.sin(theta), [-1, -.5, -.05, .25, .45, .62, .8, 1], [1.592, 1.600, 1.645, 1.672, 1.700, 1.735, 1.752, 1.757])
    return y + .006 * np.abs(np.cos(theta))


def build_hair(ref):
    out = {}
    names = {"Crop": ("culturalibre_hair_02", (512, 512), 1.0), "Swept": ("short03", (256, 256), 1.0), "Slick": ("short04", (256, 256), 1.0),
             "Curls": ("cortu_short_messy_hair", (256, 256), .9), "Braids": ("braid01", (512, 256), 1.0), "Bun": ("rehmanpolanski_hair_bun_brown", (512, 512), 1.0),
             "Ponytail": ("ponytail01", (256, 256), 1.0)}
    head, tip = ref.names.index("Head"), (ref.names.index("Tail"), ref.names.index("Tailtip"))
    for name, (folder, size, dark) in names.items():
        cell = KIT.cell(*size)
        cell.put(strands(f"{MH}/data/hair/{folder}", size, dark, 2.0))
        p = hung(Garment("hair/" + folder), ref, cell, "Hair")
        p.w = np.zeros_like(p.w)
        p.w[:, head] = 1
        if name in ("Braids", "Ponytail"):
            free = step(1.66, 1.58, p.v[:, 1]) * (p.v[:, 2] < -.045)
            last = step(1.52, 1.44, p.v[:, 1]) * free
            p.w[:, head], p.w[:, tip[0]], p.w[:, tip[1]] = 1 - free, free - last, last
        out["Hair_" + name] = decimated(p, min(1.0, 2600 / p.triangles()))
    out["Hair_Buzz"] = scalp(ref)
    out["Hair_Afro"] = afro(ref)
    return out


def scalp(ref):
    """Short stubble, also the ground under every other hair."""
    faces = [k for k, g in enumerate(ref.group) if g == "body" and inside(ref.uv[ref.face_uv[k]].mean(0), HEAD_BOX) and ref.v[ref.faces[k]].mean(0)[1] > 1.585]
    c = np.array([ref.v[ref.faces[k]].mean(0) for k in faces])
    faces = [k for k, p in zip(faces, c) if p[1] > hairline(np.arctan2(p[2] - .015, p[0])) - .016]
    cell = KIT.cell(256, 480)
    box = np.array(HEAD_BOX)
    table = (ref.uv - box[:2]) / (box[2:] - box[:2])
    at = cell.positions(table, ref.v, [ref.faces[k] for k in faces], [ref.face_uv[k] for k in faces])
    x, y, z = np.moveaxis(np.nan_to_num(at), -1, 0)
    above = y - hairline(np.arctan2(z - .015, x))
    grain = atlas.noise((480, 256), .55, 21)
    ears = np.exp(-(((np.abs(x) - .083) / .014) ** 2 + ((y - 1.675) / .034) ** 2 + ((z + .008) / .026) ** 2))
    alpha = np.where(np.isnan(at[..., 0]), 0, step(-.012, .012, above - ears * .05 + .0045 * grain))
    cell.put(np.dstack([atlas.keep(1.05 + .28 * grain), np.zeros((480, 256)), np.zeros((480, 256)), alpha]))
    v = ref.v + normals_of(ref) * .0022
    w = np.zeros_like(ref.w)
    w[:, ref.names.index("Head")] = 1
    p = Piece(v, w, [ref.faces[k] for k in faces], [cell.at(table[ref.face_uv[k]]) for k in faces], "Hair").only([True] * len(faces))
    return decimated(p, .30)


def normals_of(body):
    return Piece(body.v, body.w, [f for f, g in zip(body.faces, body.group) if g == "body"], [[0, 0]] * len(body.faces), "Skin").normals()


def afro(ref):
    """A round body of hair with a frayed rim: shells of the same shape, the outer ones only curls."""
    cell = KIT.cell(256, 256)
    curls = sum(atlas.noise((256, 256), b, 30 + i) * k for i, (b, k) in enumerate(((1.1, .8), (2.2, .7), (4.5, .4))))
    cell.put(np.dstack([atlas.keep(np.clip(.95 + .42 * curls, .15, 2.4)), np.zeros((256, 256)), np.zeros((256, 256)), np.clip(.5 + curls * .55, 0, 1)]), atlas.bumps(curls, .8))
    solid = KIT.cell(256, 256)
    solid.put(np.dstack([atlas.keep(np.clip(.80 + .38 * curls, .15, 2.4)), np.zeros((256, 256)), np.zeros((256, 256)), np.ones((256, 256))]), atlas.bumps(curls, .8))
    whole = None
    w = weights_of(ref, Head=1)
    for shell, grow in enumerate((.052, .058, .064)):
        rows, segs, rings = 11, 28, []
        for r in range(rows + 1):
            t = r / rows
            loop = []
            for k in range(segs):
                th = 2 * np.pi * k / segs
                y0 = hairline(th) + .004
                y = y0 + (1.797 - y0) * (1 - (1 - t) ** 1.4)
                thick = grow * np.sin(min(t * 1.7 + .10, 1) * np.pi / 2) ** .8 * (1 - .15 * max(np.sin(th), 0))
                p = head_point(th, min(y, 1.7965), 0)
                n = p - [0, 1.715, .010]
                loop.append(p + n / np.linalg.norm(n) * thick)
            rings.append(np.array(loop))
        rings.append(np.repeat(rings[-1].mean(0)[None] + [0, .004, 0], segs, 0))
        p = rings_piece(rings, [w] * len(rings), solid if shell == 0 else cell, "Hair")
        p.uv = [u if shell == 0 else u for u in p.uv]
        whole = p if whole is None else whole.join(p)
    return whole


def build_accessories(ref, jersey):
    out = {}
    H = weights_of(ref, Head=1)
    ring = lambda y, o, n=26: np.array([head_point(2 * np.pi * k / n, y + .013 * np.sin(2 * np.pi * k / n), o) for k in range(n)])
    out["Headband"] = rings_piece([ring(1.716, .005), ring(1.716, .0115), ring(1.732, .0130), ring(1.746, .0125), ring(1.746, .005)], [H] * 5, RIBBED, "Accessory")
    g = Garment("clothes/toigo_maga_hat")
    cloth = KIT.cell(256, 256)
    grain = fabric(256, 256, 40)
    cloth.put(np.dstack([atlas.keep(1 + .06 * grain), np.zeros((256, 256)), np.zeros((256, 256)), np.ones((256, 256))]), atlas.bumps(grain, .35))
    cap = hung(g, ref, cloth, "Accessory")
    cap.w = np.tile(H, (len(cap.v), 1))
    middle = np.array([0, 1.70, .01])
    cap.v = middle + (cap.v - middle) * [1.07, 1.10, 1.06]
    out["Cap"] = decimated(cap, 1300 / cap.triangles())
    e = ref.v[sorted(ref.points["joint-l-eye"])].mean(0)
    lens = []
    for s in (1, -1):
        a = np.linspace(0, 2 * np.pi, 20, endpoint=False)
        shape = np.stack([np.sign(np.cos(a)) * np.abs(np.cos(a)) ** .7 * .0255, np.sign(np.sin(a)) * np.abs(np.sin(a)) ** .75 * .0185 - .002], 1)
        bow = lambda k, z: np.stack([s * (e[0] + shape[:, 0] * k), e[1] + shape[:, 1] * k, e[2] + .0215 + z - .35 * (np.abs(e[0] + shape[:, 0] * k) - .03).clip(0) - 1.2 * (shape[:, 0] * k) ** 2], 1)
        lens.append(rings_piece([bow(.01, .001), bow(.6, .001), bow(1, 0), bow(1.08, .001), bow(1.10, -.003), bow(1.0, -.004)], [H] * 6, GLOSS, "Accessory"))
        x = s * (e[0] + .027)
        arm = tube([(x, e[1] + .005, e[2] + .008), (s * .076, e[1] + .006, e[2] - .030), (s * .083, e[1] + .004, -.005), (s * .082, e[1] - .012, -.024)], .0021, 5)
        lens.append(rings_piece(arm, [H] * 4, PLAIN, "Accessory"))
    lens.append(rings_piece(tube([(-.008, e[1] + .006, e[2] + .024), (0, e[1] + .008, e[2] + .026), (.008, e[1] + .006, e[2] + .024)], .0024, 5), [H] * 3, PLAIN, "Accessory"))
    out["Shades"] = sum_up(lens)
    band = []
    for s, side in ((1, "Left"), (-1, "Right")):
        hold = weights_of(ref, **{side + "LowerArm": 1})
        loop = lambda x, k: np.array([[s * x, 1.435 + np.sin(a) * k * .92, -.0164 + np.cos(a) * k * 1.12] for a in np.linspace(0, 2 * np.pi, 14, endpoint=False) * s])
        band.append(rings_piece([loop(.655, .026), loop(.655, .0325), loop(.678, .0335), loop(.700, .0320), loop(.700, .026)], [hold] * 5, RIBBED, "Accessory"))
    out["Wristbands"] = sum_up(band)
    tree, U = tree_of(jersey), weights_of(ref, UpperChest=1)
    pts = []
    for t in np.linspace(0, 2 * np.pi, 33):
        front = max(np.cos(t), 0)
        x, y = np.sin(t) * (.066 - .010 * front), 1.512 - .105 * front ** 1.5
        hit = tree.ray_cast(Vector((x, y, 1)), Vector((0, 0, -1)))[0] if front > .12 else None
        z = hit.z + .004 if hit else -.030 + .075 * np.cos(t)
        pts.append((x, y, z))
    pts = np.array(pts)
    pts[:, 2] = ndimage.gaussian_filter1d(pts[:, 2], 1.0, mode="wrap")
    chain = rings_piece(tube(pts, .0030, 5), [U] * 33, GLOSS, "Metal")
    low = pts[np.argmin(pts[:, 1])]
    disc = [np.array([[np.cos(a) * r, -.015 + np.sin(a) * r, .003 + z] for a in np.linspace(0, 2 * np.pi, 14, endpoint=False)]) + low for r, z in ((.0005, .002), (.0125, .002), (.0135, .0), (.0125, -.002))]
    out["Chain"] = chain.join(rings_piece(disc, [U] * 4, GLOSS, "Metal"))
    return {"Acc_" + k: v for k, v in out.items()}


def sum_up(pieces):
    whole = pieces[0]
    for p in pieces[1:]:
        whole = whole.join(p)
    return whole


# --- Blender -----------------------------------------------------------------------------------------------------------------------
def to_blender(p):
    return (p[0], -p[2], p[1])


def make(name, p, names, arm=None, materials=None):
    me = bpy.data.meshes.new(name)
    me.from_pydata([to_blender(q) for q in p.v], [], [list(map(int, f)) for f in p.faces])
    me.uv_layers.new(name="UV").data.foreach_set("uv", np.concatenate(p.uv).ravel())
    color = me.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
    rows = [(s / 255, 0, p.loose[i], 1) for f, s in zip(p.faces, p.slot) for i in f]
    color.data.foreach_set("color", np.array(rows, dtype=float).ravel())
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    for b, bone in enumerate(names):
        on = np.nonzero(p.w[:, b] > .004)[0]
        if len(on):
            g = ob.vertex_groups.new(name=bone)
            for i in on:
                g.add([int(i)], float(p.w[i, b]), "REPLACE")
    if arm:
        ob.parent = arm
        ob.modifiers.new("Armature", "ARMATURE").object = arm
        me.materials.append(materials["Cut" if name.startswith(("Hair_", "Brows_")) else "Solid"])
    return ob


def decimated(p, ratio, hold=False):
    """Fewer triangles, picture and weights kept."""
    if ratio >= 1:
        return p
    names = [str(i) for i in range(p.w.shape[1])]
    ob = make("tmp", p, names)
    m = ob.modifiers.new("d", "DECIMATE")
    m.ratio, m.use_collapse_triangulate = ratio, True
    if hold:  # the points where the picture is cut stay where they are
        seen, seam = {}, set(p.border().tolist())
        for f, uv in zip(p.faces, p.uv):
            for i, u in zip(f, uv):
                if np.abs(seen.setdefault(i, u) - u).max() > 1e-5:
                    seam.add(i)
        free = ob.vertex_groups.new(name="free")
        free.add([i for i in range(len(p.v)) if i not in seam], 1.0, "REPLACE")
        m.vertex_group, m.vertex_group_factor = "free", 1000.0
    got = ob.evaluated_get(bpy.context.evaluated_depsgraph_get())
    me = got.to_mesh()
    v = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("co", v)
    v = v.reshape(-1, 3)[:, [0, 2, 1]] * [1, 1, -1]
    uv, col = np.empty(len(me.loops) * 2), np.empty(len(me.loops) * 4)
    me.uv_layers[0].data.foreach_get("uv", uv)
    me.color_attributes[0].data.foreach_get("color", col)
    uv, col = uv.reshape(-1, 2), col.reshape(-1, 4)
    w, loose = np.zeros((len(v), len(names))), np.zeros(len(v))
    index = {g.index: int(g.name) for g in ob.vertex_groups if g.name != "free"}
    for i, q in enumerate(me.vertices):
        for g in q.groups:
            if g.group in index:
                w[i, index[g.group]] = g.weight
    faces, uvs, slots = [], [], []
    for q in me.polygons:
        l = list(q.loop_indices)
        faces.append(list(q.vertices))
        uvs.append(uv[l])
        slots.append(int(round(np.median(col[l, 0]) * 255)))
        loose[list(q.vertices)] = col[l, 2]
    got.to_mesh_clear()
    mesh = ob.data
    bpy.data.objects.remove(ob)
    bpy.data.meshes.remove(mesh)
    w /= np.maximum(w.sum(1, keepdims=True), 1e-9)
    return Piece(v, w, faces, uvs, slots, loose)


def limit(w, most=4):
    """The strongest weights of every point only: four fit into a vertex."""
    small = np.argsort(w, 1)[:, :-most]
    w = w.copy()
    np.put_along_axis(w, small, 0, 1)
    return w / w.sum(1, keepdims=True)


def build_armature(bones):
    arm = bpy.data.armatures.new("Rig")
    ob = bpy.data.objects.new("Freestyler", arm)
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode="EDIT")
    for i, (name, parent, head, basis) in enumerate(bones):
        b = arm.edit_bones.new(name)
        tail = rig.TAIL[i] if i < len(rig.NAMES) else head + basis[:, 1] * .03
        b.head, b.tail = to_blender(head), to_blender(tail)
        z = basis[:, 2]
        b.align_roll((z[0], -z[2], z[1]))
        if parent >= 0:
            b.parent = arm.edit_bones[bones[parent][0]]
    bpy.ops.object.mode_set(mode="OBJECT")
    return ob


def digits():
    """0 to 9 in a row, for the numbers on the shirts."""
    cell = KIT.cell(640, 96)
    im = Image.new("L", (640 * 4, 96 * 4), 0)
    font = ImageFont.truetype(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../assets/fonts/barlow-condensed-bold.ttf"), 440)
    d = ImageDraw.Draw(im)
    for n in range(10):
        l, t, r, b = d.textbbox((0, 0), str(n), font=font)
        d.text((n * 256 + 128 - (l + r) / 2, 192 - (t + b) / 2), str(n), font=font, fill=255)
    a = np.asarray(im.resize((640, 96), Image.LANCZOS), dtype=float) / 255
    cell.put(np.dstack([np.full_like(a, .5), a, np.zeros_like(a), np.ones_like(a)]))
    return cell


def main(out):
    global REF, HEAD_TREE, PLAIN, GLOSS, RIBBED, SOCKET
    bpy.ops.wm.read_factory_settings(use_empty=True)
    REF = Body(person("male", caucasian=.4, african=.3, asian=.3))
    bodies = {"": REF, "_F": Body(person("female", .3, caucasian=.4, african=.3, asian=.3))}
    number = digits()
    flat = lambda n, shade: np.dstack([np.full((n, n), atlas.keep(shade)), np.zeros((n, n)), np.zeros((n, n)), np.ones((n, n))])
    parts = {}
    cells = skin_cells(REF)
    groups, boxes = limb_cells(REF, cells["rates"])
    limbs = {}
    for name, size in (("arm", (640, 512)), ("hand", (512, 512)), ("leg", (384, 512))):
        big = max(boxes[name].items(), key=lambda b: (b[1][1] - b[1][0]).prod())[1]
        cell = SKIN.cell(*size)
        im = atlas.cut(atlas.keep(cells["rates"]["ML"]), np.concatenate(big), size)
        cell.put(np.concatenate([im, np.ones((size[1], size[0], 1))], -1))
        limbs[name] = (big, cell)
    other = mirrors(REF)
    PLAIN, GLOSS = (KIT.cell(32, 32) for _ in range(2))
    PLAIN.put(flat(32, 1.0))
    GLOSS.put(flat(32, 1.0))
    RIBBED, SOCKET = KIT.cell(128, 64), KIT.cell(256, 64)
    for c, period in ((RIBBED, 8), (SOCKET, 8)):
        u, t = np.meshgrid(np.arange(c.w), np.arange(c.h))
        rib = np.sin(u * 2 * np.pi / period)
        top = (t < 10) * 1.0 if c is SOCKET else np.zeros((c.h, c.w))
        c.put(np.dstack([atlas.keep(1 + .07 * rib), top, np.zeros((c.h, c.w)), np.ones((c.h, c.w))]), atlas.bumps(rib, .35))
    for tail, body in bodies.items():
        for k, p in build_limbs(body, limbs, other).items():
            parts[k + tail] = p
    head = [k for k, g in enumerate(REF.group) if g == "body" and REF.v[REF.faces[k]].mean(0)[1] > 1.45]
    HEAD_TREE = BVHTree.FromPolygons([Vector(p) for p in REF.v], [REF.faces[k] for k in head])
    parts.update(build_tops(bodies))
    parts.update(build_bottoms(bodies))
    parts.update(build_boots(bodies))
    parts.update(build_heads(REF, cells, [parts["Top_Jersey"], parts["Top_Jersey_F"]]))
    parts.update(build_hair(REF))
    parts.update(build_socks(bodies))
    parts.update(build_accessories(REF, parts["Top_Jersey"]))
    mats = {n: bpy.data.materials.new(n) for n in ("Solid", "Cut")}
    arm = build_armature(REF.bones)
    for name, p in parts.items():
        p.w = limit(p.w)
        make(name, p, REF.names, arm, mats)
        print(f"{name:20s} {p.triangles():6d}")
    print("digits at", number.x, number.y, number.w, number.h)
    for sheet, n in ((SKIN, "skin"), (KIT, "kit")):
        print(n, "sheet free", sum(f[2] * f[3] for f in sheet.free) / sheet.size ** 2)
    Image.fromarray(np.uint8(np.clip(np.concatenate([SKIN.px, KIT.px], 0), 0, 1) * 255 + .5)).save(f"{out}/people.png", optimize=True)
    Image.fromarray(np.uint8(np.clip(KIT.normal, 0, 1) * 255 + .5)).resize((1024, 1024), Image.LANCZOS).save(f"{out}/people_normal.png", optimize=True)
    bpy.ops.export_scene.gltf(filepath=f"{out}/freestyler.glb", export_format="GLB", export_yup=True, export_skins=True, export_animations=False,
                              export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_apply=False, export_tangents=False)


if __name__ == "__main__":
    main(sys.argv[1])
