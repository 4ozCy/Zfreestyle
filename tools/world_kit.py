"""Geometry kit for the city: coloured polygons, colliders and prop placement, written straight to glTF.

Coordinates are Godot's: +X east, +Y up, +Z south (towards the sea), metres. Polygons wind counter-clockwise
seen from outside. UV2 carries (pattern, gloss) for assets/materials/world.gdshader.
"""
import json
import multiprocessing
import os
import struct
from contextlib import contextmanager

import numpy as np

PLAIN, TILE, ASPHALT, PLANK_X, PLANK_Z, SAND, GRASS, BRICK, PAVER, TURF, RIB, SPECKLE = range(12)


def rgb(h):
    """'e08d71' -> linear rgb."""
    if not isinstance(h, str):
        return np.asarray(h, float)
    c = np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])
    return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)


def yaw_matrix(deg):
    a = np.radians(deg)
    c, s = np.cos(a), np.sin(a)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])


class Geo:
    def __init__(self):
        self.polys, self.solids, self.props = [], [], []
        self.basis, self.origin = np.eye(3), np.zeros(3)
        self.sid = 0

    @contextmanager
    def at(self, x=0, y=0, z=0, yaw=0, scale=1.0, tilt=None):
        """Everything built inside is moved, turned (degrees) and scaled."""
        keep = self.basis, self.origin
        b = yaw_matrix(yaw) * scale
        if tilt is not None:
            a = np.radians(tilt)
            b = b @ np.array([[1, 0, 0], [0, np.cos(a), -np.sin(a)], [0, np.sin(a), np.cos(a)]])
        self.origin = self.origin + self.basis @ np.array([x, y, z], float)
        self.basis = self.basis @ b
        yield self
        self.basis, self.origin = keep

    def smooth(self):
        self.sid += 1
        return self.sid

    def poly(self, pts, col, pat=PLAIN, mat="world", uv=None, uv2=None, sid=0, gloss=0.0):
        p = np.asarray(pts, float) @ self.basis.T + self.origin
        self.polys.append((p, rgb(col), mat, uv, uv2 if uv2 is not None else (pat, gloss), sid))

    def grid(self, a, b, c, d, col, cell=2.5, **kw):
        """Quad a-b-c-d split into cells, so shading has vertices to live on. kw uv = corner uvs."""
        a, b, c, d = (np.asarray(v, float) for v in (a, b, c, d))
        nu = max(1, int(round(max(np.linalg.norm(b - a), np.linalg.norm(c - d)) / cell)))
        nv = max(1, int(round(max(np.linalg.norm(d - a), np.linalg.norm(c - b)) / cell)))
        uv = kw.pop("uv", None)
        at = lambda q, s, t: (q[0] * (1 - s) + q[1] * s) * (1 - t) + (q[3] * (1 - s) + q[2] * s) * t
        q = (a, b, c, d)
        tc = None if uv is None else [np.asarray(x, float) for x in uv]
        for i in range(nu):
            for j in range(nv):
                st = [(i / nu, j / nv), ((i + 1) / nu, j / nv), ((i + 1) / nu, (j + 1) / nv), (i / nu, (j + 1) / nv)]
                self.poly([at(q, *k) for k in st], col, uv=None if tc is None else [at(tc, *k) for k in st], **kw)

    # --- solids -----------------------------------------------------------------------------------
    def solid_box(self, c, size, surface="concrete", yaw=0.0, layer=1):
        b = self.basis @ yaw_matrix(yaw)
        k = np.linalg.norm(b[:, 0])
        self.solids.append({"shape": "box", "c": (self.basis @ np.asarray(c, float) + self.origin).tolist(), "b": (b / k).T.ravel().tolist(),
                            "s": (np.asarray(size, float) * k).tolist(), "surface": surface, "layer": layer})

    def solid_cyl(self, c, r, h, surface="concrete", layer=1):
        k = np.linalg.norm(self.basis[:, 0])
        self.solids.append({"shape": "cylinder", "c": (self.basis @ np.asarray(c, float) + self.origin).tolist(), "r": r * k, "h": h * k,
                            "b": (self.basis / k).T.ravel().tolist(), "surface": surface, "layer": layer})

    def solid_hull(self, pts, surface="concrete", layer=1):
        p = np.asarray(pts, float) @ self.basis.T + self.origin
        self.solids.append({"shape": "hull", "p": p.round(4).ravel().tolist(), "surface": surface, "layer": layer})

    def solid_mesh(self, faces, surface="concrete", layer=1):
        """faces: list of polygons (local points); becomes a trimesh."""
        tris = []
        for f in faces:
            f = np.asarray(f, float) @ self.basis.T + self.origin
            for k in range(1, len(f) - 1):
                tris += [f[0], f[k], f[k + 1]]
        self.solids.append({"shape": "mesh", "p": np.asarray(tris).round(4).ravel().tolist(), "surface": surface, "layer": layer})

    # --- shapes -----------------------------------------------------------------------------------------
    def box(self, x, y, z, sx, sy, sz, col, yaw=0, top=None, taper=1.0, solid=None, skip="b", cell=None, pat=PLAIN, mat="world", gloss=0.0, top_pat=None):
        """x, z = centre, y = underside."""
        r = yaw_matrix(yaw)
        o = np.array([x, y, z], float)
        c = lambda i, j, k: o + r @ np.array([i * sx / 2 * (taper if j else 1), j * sy, k * sz / 2 * (taper if j else 1)])
        faces = {"s": [(-1, 0, 1), (1, 0, 1), (1, 1, 1), (-1, 1, 1)], "n": [(1, 0, -1), (-1, 0, -1), (-1, 1, -1), (1, 1, -1)],
                 "e": [(1, 0, 1), (1, 0, -1), (1, 1, -1), (1, 1, 1)], "w": [(-1, 0, -1), (-1, 0, 1), (-1, 1, 1), (-1, 1, -1)],
                 "t": [(-1, 1, 1), (1, 1, 1), (1, 1, -1), (-1, 1, -1)], "b": [(-1, 0, -1), (1, 0, -1), (1, 0, 1), (-1, 0, 1)]}
        for n, f in faces.items():
            if n in skip:
                continue
            kw = dict(pat=pat if n != "t" or top_pat is None else top_pat, mat=mat, gloss=gloss)
            q = [c(*v) for v in f]
            (self.grid(*q, top if n == "t" and top is not None else col, cell=cell, **kw) if cell else self.poly(q, top if n == "t" and top is not None else col, **kw))
        if solid:
            self.solid_box((x, y + sy / 2, z), (sx, sy, sz), solid, yaw)

    def cyl(self, x, y, z, r, h, col, segs=8, r2=None, top=None, solid=None, smooth=True, cap="t", phase=.5, pat=PLAIN, gloss=0.0, mat="world"):
        r2 = r if r2 is None else r2
        a = 2 * np.pi * (np.arange(segs) + phase) / segs
        lo = np.stack([x + r * np.cos(a), np.full(segs, y), z + r * np.sin(a)], 1)
        hi = np.stack([x + r2 * np.cos(a), np.full(segs, y + h), z + r2 * np.sin(a)], 1)
        sid = self.smooth() if smooth else 0
        for i in range(segs):
            j = (i + 1) % segs
            self.poly([lo[j], lo[i], hi[i], hi[j]] if r2 > 1e-4 else [lo[j], lo[i], hi[i]], col, sid=sid, pat=pat, gloss=gloss, mat=mat)
        if "t" in cap and r2 > 1e-4:
            self.poly(hi[::-1], top if top is not None else col, pat=pat, gloss=gloss, mat=mat)
        if "b" in cap:
            self.poly(lo, col, gloss=gloss, mat=mat)
        if solid:
            self.solid_cyl((x, y + h / 2, z), max(r, r2), h, solid)

    def lathe(self, x, y, z, rows, col, segs=12, cols=None, sharp=False, gloss=0.0, mat="world"):
        """rows: (radius, height) from the bottom up."""
        a = 2 * np.pi * (np.arange(segs) + .5) / segs
        sid = 0 if sharp else self.smooth()
        for k in range(len(rows) - 1):
            (r0, h0), (r1, h1) = rows[k], rows[k + 1]
            c = cols[k] if cols else col
            for i in range(segs):
                j = (i + 1) % segs
                p = lambda r, h, t: (x + r * np.cos(a[t]), y + h, z + r * np.sin(a[t]))
                q = [p(r0, h0, j), p(r0, h0, i), p(r1, h1, i), p(r1, h1, j)]
                if r0 < 1e-4:
                    q = q[1:]
                elif r1 < 1e-4:
                    q = q[:3]
                self.poly(q, c, sid=sid, gloss=gloss, mat=mat)

    def tube(self, pts, r, col, segs=6, cap=True, gloss=0.0, mat="world", smooth=True):
        pts = [np.asarray(p, float) for p in pts]
        rings, ref = [], np.array([0, 1.0, 0])
        for i, p in enumerate(pts):
            d = pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]
            d /= np.linalg.norm(d)
            if abs(d @ ref) > .95:
                ref = np.array([0, 0, 1.0])
            u = np.cross(d, ref)
            u /= np.linalg.norm(u)
            v = np.cross(u, d)
            rr = r[i] if hasattr(r, "__len__") else r
            a = 2 * np.pi * (np.arange(segs) + .5) / segs
            rings.append(p + rr * (np.outer(np.cos(a), u) + np.outer(np.sin(a), v)))
        sid = self.smooth() if smooth else 0
        for q, w in zip(rings, rings[1:]):
            for i in range(segs):
                j = (i + 1) % segs
                self.poly([q[j], q[i], w[i], w[j]], col, sid=sid, gloss=gloss, mat=mat)
        if cap:
            self.poly(rings[0], col, gloss=gloss, mat=mat)
            self.poly(rings[-1][::-1], col, gloss=gloss, mat=mat)

    def blob(self, x, y, z, rx, ry, rz, col, rings=5, segs=8, jitter=0.0, rng=None, mat="world", under=None):
        """Faceted ellipsoid; under = colour of its lower half."""
        g = np.zeros((rings + 1, segs, 3))
        for i in range(rings + 1):
            t = np.pi * i / rings
            for k in range(segs):
                a = 2 * np.pi * (k + .5 * (i % 2)) / segs
                j = 1 + (rng.uniform(-jitter, jitter) if jitter and 0 < i < rings else 0)
                g[i, k] = (x + rx * j * np.sin(t) * np.cos(a), y + ry * j * np.cos(t), z + rz * j * np.sin(t) * np.sin(a))
        for i in range(rings):
            for k in range(segs):
                j = (k + 1) % segs
                c = under if under is not None and i >= rings / 2 else col
                a, b, d, e = g[i, k], g[i, j], g[i + 1, k], g[i + 1, j]
                if i == 0:
                    self.poly([g[0, 0], e, d], c, mat=mat)
                elif i == rings - 1:
                    self.poly([a, b, g[rings, 0]], c, mat=mat)
                elif i % 2:
                    self.poly([a, b, e], c, mat=mat)
                    self.poly([a, e, d], c, mat=mat)
                else:
                    self.poly([a, b, d], c, mat=mat)
                    self.poly([b, e, d], c, mat=mat)

    def prism(self, profile, z0, z1, col, end=None, pat=PLAIN, sid=0, cell=None, solid=None, gloss=0.0, closed=True, mat="world"):
        """Profile in (x, y), counter-clockwise seen from +Z, pulled from z0 to z1."""
        p = [np.asarray(q, float) for q in profile]
        n = len(p)
        for i in range(n if closed else n - 1):
            a, b = p[i], p[(i + 1) % n]
            q = [(a[0], a[1], z1), (a[0], a[1], z0), (b[0], b[1], z0), (b[0], b[1], z1)]
            (self.grid(*q, col, cell=cell, pat=pat, sid=sid, gloss=gloss, mat=mat) if cell else self.poly(q, col, pat=pat, sid=sid, gloss=gloss, mat=mat))
        if closed:
            self.poly([(a[0], a[1], z1) for a in p], end if end is not None else col, gloss=gloss, mat=mat)
            self.poly([(a[0], a[1], z0) for a in p[::-1]], end if end is not None else col, gloss=gloss, mat=mat)
        if solid:
            self.solid_hull([(a[0], a[1], z) for a in p for z in (z0, z1)], solid)

    def floor(self, x0, x1, z0, z1, y, col, cell=2.5, pat=PLAIN, gloss=0.0, thick=1.0, solid="concrete", edge=None, bevel=0.0):
        """Ground slab with its top at y; bevel slopes the rim so balls and feet ride over it."""
        b = bevel
        self.grid((x0 + b, y, z1 - b), (x1 - b, y, z1 - b), (x1 - b, y, z0 + b), (x0 + b, y, z0 + b), col, cell=cell, pat=pat, gloss=gloss)
        if b:
            e, d = edge or col, y - .10
            rim = [((x0, d, z1), (x1, d, z1), (x1 - b, y, z1 - b), (x0 + b, y, z1 - b)), ((x1, d, z0), (x0, d, z0), (x0 + b, y, z0 + b), (x1 - b, y, z0 + b)),
                   ((x1, d, z1), (x1, d, z0), (x1 - b, y, z0 + b), (x1 - b, y, z1 - b)), ((x0, d, z0), (x0, d, z1), (x0 + b, y, z1 - b), (x0 + b, y, z0 + b))]
            for q in rim:
                self.grid(*q, e, cell=6)
        if solid:
            if b:
                self.solid_hull([(x, h, z) for h, k in ((y, b), (y - .10, 0), (y - thick, 0)) for x in (x0 + k, x1 - k) for z in (z0 + k, z1 - k)], solid)
            else:
                self.solid_box(((x0 + x1) / 2, y - thick / 2, (z0 + z1) / 2), (x1 - x0, thick, z1 - z0), solid)

    def disc(self, x, y, z, r, col, r0=0.0, segs=32, pat=PLAIN, gloss=0.0, a0=0.0, a1=360.0):
        """Flat ring or disc: painted markings."""
        a = np.radians(np.linspace(a0, a1, segs + 1))
        for i in range(segs):
            p = lambda q, t: (x + q * np.cos(a[t]), y, z + q * np.sin(a[t]))
            self.poly([p(r, i + 1), p(r, i), p(r0, i), p(r0, i + 1)] if r0 > 0 else [p(r, i + 1), p(r, i), (x, y, z)], col, pat=pat, gloss=gloss)

    def line(self, x0, z0, x1, z1, y, w, col):
        d = np.array([x1 - x0, z1 - z0], float)
        d /= np.linalg.norm(d)
        n = np.array([-d[1], d[0]]) * w / 2
        self.poly([(x0 + n[0], y, z0 + n[1]), (x1 + n[0], y, z1 + n[1]), (x1 - n[0], y, z1 - n[1]), (x0 - n[0], y, z0 - n[1])], col)

    def place(self, prop, x, y, z, yaw=0.0, scale=1.0):
        o = self.basis @ np.array([x, y, z], float) + self.origin
        turn = np.degrees(np.arctan2(self.basis[0, 2], self.basis[2, 2]))
        self.props.append({"prop": prop, "p": o.round(3).tolist(), "yaw": round(float(yaw + turn), 1), "scale": round(float(scale), 3)})


# --- baking and export ---------------------------------------------------------------------------------------
def triangles(polys):
    return [(p[0][[0, k, k + 1]]) for p in polys for k in range(1, len(p[0]) - 1)]


def bake_ao(polys, occluders, rays=40, reach=4.5, floor=.36):
    """Per-corner sky visibility; returns one factor array per polygon."""
    import bpy  # noqa: F401  (mathutils only becomes importable once bpy is loaded)
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    pts, faces = [], []
    for p in occluders:
        faces.append(tuple(range(len(pts), len(pts) + len(p))))
        pts += [tuple(v) for v in p]
    tree = BVHTree.FromPolygons(pts, faces)
    i = np.arange(rays) + .5
    r, th = np.sqrt(i / rays), np.pi * (1 + 5 ** .5) * i
    hemi = np.stack([r * np.cos(th), r * np.sin(th), np.sqrt(1 - i / rays)], 1)
    cast = tree.ray_cast

    def shade(part):
        cache, out = {}, []
        for pol in part:
            out.append(corners(pol, cache))
        return out

    def corners(pol, cache):
        p, n = pol[0], normal(pol[0])
        mid = p.mean(0)
        ref = np.array([0, 1.0, 0]) if abs(n[1]) < .9 else np.array([1.0, 0, 0])
        u = np.cross(n, ref)
        u /= np.linalg.norm(u)
        dirs = hemi @ np.stack([u, np.cross(n, u), n])
        ao = []
        for v in p:
            key = (*np.round(v, 2), *np.round(n, 1))
            if key not in cache:
                o = Vector(v + n * .03 + (mid - v) * .02)
                dark = 0.0
                for d in dirs:
                    hit = cast(o, Vector(d), reach)[3]
                    if hit is not None:
                        dark += 1 - (hit / reach) ** 1.5
                cache[key] = 1 - (1 - floor) * min(dark / rays * 1.15, 1.0)
            ao.append(cache[key])
        return np.array(ao)

    k = max(os.cpu_count() or 1, 1)
    if len(polys) < 4000 or k == 1:
        return shade(polys)
    order = sorted(range(len(polys)), key=lambda i: (round(polys[i][0][0][0] / 24), round(polys[i][0][0][2] / 24)))  # neighbours share cached corners
    parts = [order[len(order) * i // k:len(order) * (i + 1) // k] for i in range(k)]
    global _shade
    _shade = lambda ids: shade([polys[i] for i in ids])
    with multiprocessing.get_context("fork").Pool(k) as pool:
        done = pool.map(_run, parts)
    out = [None] * len(polys)
    for ids, vals in zip(parts, done):
        for i, v in zip(ids, vals):
            out[i] = v
    return out


def _run(ids):
    return _shade(ids)




def normal(p):
    n = np.zeros(3)
    for k in range(1, len(p) - 1):
        n += np.cross(p[k] - p[0], p[k + 1] - p[0])
    l = np.linalg.norm(n)
    return n / l if l > 1e-12 else np.array([0, 1.0, 0])


def arrays(polys, ao=None, origin=(0, 0, 0)):
    """Indexed vertex arrays for one surface."""
    normals = [normal(p[0]) for p in polys]
    soft = {}
    for p, n in zip(polys, normals):
        if p[5]:
            for v in p[0]:
                k = (p[5], *np.round(v, 3))
                soft[k] = soft.get(k, 0) + n
    rows, idx = [], []
    for q, (p, n) in enumerate(zip(polys, normals)):
        base = len(rows)
        for i, v in enumerate(p[0]):
            m = n
            if p[5]:
                m = soft[(p[5], *np.round(v, 3))]
                l = np.linalg.norm(m)
                m = m / l if l > 1e-6 else n
            uv = p[3][i] if p[3] is not None else (0, 0)
            rows.append((*(v - origin), *m, *(p[1] * (ao[q][i] if ao is not None else 1.0)), *uv, *p[4]))
        idx += [base + j for k in range(1, len(p[0]) - 1) for j in (0, k, k + 1)]
    rows = np.asarray(rows, np.float64)
    _, first, inv = np.unique(np.round(rows, 4), axis=0, return_index=True, return_inverse=True)
    return rows[first], inv.ravel()[np.asarray(idx)]


def write_glb(path, meshes):
    """meshes: {name: {"origin": (x, y, z), "surfaces": {material: (rows, indices)}}}"""
    blob, views, acc, mats = bytearray(), [], [], []
    doc = {"asset": {"version": "2.0", "generator": "Zfreestyle world kit"}, "scene": 0, "scenes": [{"nodes": []}], "nodes": [], "meshes": []}

    def push(a, kind, target, comp, normalized=False, bounds=False):
        while len(blob) % 4:
            blob.append(0)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": a.nbytes, "target": target})
        blob.extend(a.tobytes())
        e = {"bufferView": len(views) - 1, "componentType": comp, "count": len(a), "type": kind}
        if normalized:
            e["normalized"] = True
        if bounds:
            e["min"], e["max"] = a.min(0).tolist(), a.max(0).tolist()
        acc.append(e)
        return len(acc) - 1

    for name, m in meshes.items():
        prims = []
        for mat, (rows, idx) in m["surfaces"].items():
            if mat not in mats:
                mats.append(mat)
            col = np.concatenate([np.clip(rows[:, 6:9], 0, 1), np.ones((len(rows), 1))], 1)
            prims.append({"material": mats.index(mat), "indices": push(idx.astype(np.uint32), "SCALAR", 34963, 5125), "attributes": {
                "POSITION": push(rows[:, 0:3].astype("<f4"), "VEC3", 34962, 5126, bounds=True), "NORMAL": push(rows[:, 3:6].astype("<f4"), "VEC3", 34962, 5126),
                "COLOR_0": push((col * 65535).astype("<u2"), "VEC4", 34962, 5123, True),
                "TEXCOORD_0": push(rows[:, 9:11].astype("<f4"), "VEC2", 34962, 5126), "TEXCOORD_1": push(rows[:, 11:13].astype("<f4"), "VEC2", 34962, 5126)}})
        doc["meshes"].append({"name": name, "primitives": prims})
        doc["nodes"].append({"name": name, "mesh": len(doc["meshes"]) - 1, "translation": [float(v) for v in m["origin"]]})
        doc["scenes"][0]["nodes"].append(len(doc["nodes"]) - 1)
    while len(blob) % 4:
        blob.append(0)
    doc.update(materials=[{"name": m, "pbrMetallicRoughness": {"metallicFactor": 0}} for m in mats], accessors=acc, bufferViews=views, buffers=[{"byteLength": len(blob)}])
    js = json.dumps(doc, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(blob)) + struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(blob), 0x004E4942) + bytes(blob))
