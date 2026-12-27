"""Small mesh kit shared by the asset builders. Geometry is written in model space
(+X left, +Y up, +Z forward) and converted to Blender's Z-up axes when the object is made."""
import bpy
import bmesh
import numpy as np


def to_blender(v):
    return (v[0], -v[2], v[1])


class Mesh:
    """Accumulates verts / faces / per-face material / per-vertex bone weights."""

    def __init__(self):
        self.v, self.f, self.m, self.w = [], [], [], []

    def add(self, verts, faces, mat, weights=None):
        base = len(self.v)
        self.v += [tuple(map(float, p)) for p in verts]
        self.f += [tuple(base + i for i in f) for f in faces]
        self.m += [mat] * len(faces)
        self.w += weights if isinstance(weights, list) else [weights or {}] * len(verts)
        return base

    def mirrored(self):
        out = Mesh()
        swap = lambda n: n.replace("Left", "@").replace("Right", "Left").replace("@", "Right")
        out.v = [(-x, y, z) for x, y, z in self.v]
        out.f = [tuple(reversed(f)) for f in self.f]
        out.m = list(self.m)
        out.w = [{swap(b): k for b, k in w.items()} for w in self.w]
        return out

    def join(self, o):
        base = len(self.v)
        self.v += o.v
        self.f += [tuple(base + i for i in f) for f in o.f]
        self.m += o.m
        self.w += o.w
        return self

    def with_mirror(self):
        return self.join(self.mirrored())

    def object(self, name, materials, armature=None, smooth_deg=None, merge=0.0):
        me = bpy.data.meshes.new(name)
        me.from_pydata([to_blender(p) for p in self.v], [], self.f)
        used = sorted(set(self.m))
        for m in used:
            me.materials.append(materials[m])
        me.polygons.foreach_set("material_index", [used.index(m) for m in self.m])
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        if armature:
            groups = {}
            for i, w in enumerate(self.w):
                total = sum(w.values()) or 1
                for b, k in w.items():
                    if k > 0:
                        groups.setdefault(b, ob.vertex_groups.new(name=b) if b not in groups else None)
                        groups[b].add([i], k / total, "REPLACE")
            ob.parent = armature
            ob.modifiers.new("Armature", "ARMATURE").object = armature
        bm = bmesh.new()
        bm.from_mesh(me)
        if merge:
            bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=merge)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(me)
        bm.free()
        if smooth_deg is not None:
            me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
            me.set_sharp_from_angle(angle=np.radians(smooth_deg))
        return ob


def ring(center, u, v, segs, power=2.0, back=None, phase=0.0):
    """Closed superellipse loop. u, v are radius vectors; back overrides v for the negative half."""
    c, u, v = map(np.asarray, (center, u, v))
    b = v if back is None else np.asarray(back)
    out = []
    for k in range(segs):
        a = 2 * np.pi * (k + phase) / segs
        x, y = np.cos(a), np.sin(a)
        x = np.sign(x) * abs(x) ** (2 / power)
        y = np.sign(y) * abs(y) ** (2 / power)
        out.append(c + u * x + (v if y >= 0 else b) * y)
    return out


def loft(mesh, rings, mat, weights, cap=(True, True), mats=None):
    """Skins consecutive loops. weights: one dict per ring or a function(point, ring_index)."""
    segs = len(rings[0])
    verts = [p for r in rings for p in r]
    if callable(weights):
        w = [weights(p, i) for i, r in enumerate(rings) for p in r]
    else:
        w = [weights[i] for i, r in enumerate(rings) for _ in r]
    base = mesh.add(verts, [], mat, w)
    for i in range(len(rings) - 1):
        for k in range(segs):
            a, b = i * segs + k, i * segs + (k + 1) % segs
            mesh.f.append(tuple(base + j for j in (a, b, b + segs, a + segs)))
            mesh.m.append(mats[i] if mats else mat)
    for end, on in enumerate(cap):
        if on:
            o = base + (len(rings) - 1) * segs * end
            mesh.f.append(tuple(o + k for k in range(segs)))
            mesh.m.append((mats[-1 if end else 0] if mats else mat))


def box(mesh, center, size, mat, weights=None, basis=None, taper=1.0):
    """Axis-aligned or oriented box; taper scales the +Y face."""
    s = np.asarray(size) / 2
    b = np.eye(3) if basis is None else np.asarray(basis)
    pts = []
    for y in (-1, 1):
        k = taper if y > 0 else 1.0
        for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            pts.append(np.asarray(center) + b @ (s * [x * k, y, z * k]))
    mesh.add(pts, [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], mat, weights)


def blob(mesh, center, radii, mat, weights=None, subdiv=1, jitter=0.0, rng=None):
    """Icosphere, optionally roughened."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1.0)
    v = np.array([p.co[:] for p in bm.verts])
    f = [tuple(p.index for p in q.verts) for q in bm.faces]
    bm.free()
    if jitter:
        v = v * (1 + rng.uniform(-jitter, jitter, (len(v), 1)))
    mesh.add(v * np.asarray(radii) + np.asarray(center), f, mat, weights)


def tube(mesh, pts, radii, mat, weights, segs=6, cap=(True, True), flat=1.0):
    """Round tube through points; flat squashes it along its binormal."""
    pts = [np.asarray(p, dtype=float) for p in pts]
    rings, ref = [], np.array([0, 1.0, 0])
    for i, p in enumerate(pts):
        d = pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]
        d /= np.linalg.norm(d)
        if abs(d @ ref) > .95:
            ref = np.array([0, 0, 1.0])
        u = np.cross(d, ref)
        u /= np.linalg.norm(u)
        r = radii[i] if hasattr(radii, "__len__") else radii
        rings.append(ring(p, u * r, np.cross(u, d) * r * flat, segs))
    loft(mesh, rings, mat, weights if callable(weights) or isinstance(weights, list) else [weights] * len(pts), cap)


def material(name, rgb, rough=.8, metal=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    lin = [c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4 for c in rgb]
    b.inputs["Base Color"].default_value = (*lin, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    m.diffuse_color = (*lin, 1)
    return m


def hex_rgb(h):
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))
