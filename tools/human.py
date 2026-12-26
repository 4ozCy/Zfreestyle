"""MakeHuman bodies (CC0) brought onto our skeleton: base mesh, morph targets, weights and clothes that fit them.

MH points at the unpacked data: mpfb/ (the MPFB add-on, only its data folder is read) and data/ (the CC0 asset packs).
Model space as in rig.py: +X left, +Y up, +Z forward, metres.
"""
import gzip
import json
import os
import re

import numpy as np

import rig

MH = os.environ.get("MAKEHUMAN", "makehuman")
FWD = np.array([0, 0, 1.0])

# joints of the bones the capture does not know: name, parent, joint in MakeHuman
EXTRA = [("Fingers", "Hand", None), ("Fingertips", "Fingers", None), ("Thumb", "Hand", "finger-1-1"), ("Thumbtip", "Thumb", "finger-1-2")]


def _obj(path):
    v, vt, f, ft, g, group = [], [], [], [], [], ""
    for line in open(path, encoding="utf-8", errors="replace"):
        p = line.split()
        if not p:
            continue
        if p[0] == "v":
            v.append([float(x) for x in p[1:4]])
        elif p[0] == "vt":
            vt.append([float(x) for x in p[1:3]])
        elif p[0] == "g":
            group = p[1] if len(p) > 1 else ""
        elif p[0] == "f":
            c = [q.split("/") for q in p[1:]]
            f.append([int(q[0]) - 1 for q in c])
            ft.append([int(q[1]) - 1 for q in c])
            g.append(group)
    return np.array(v), np.array(vt), f, ft, g


def _unit(v):
    return v / np.linalg.norm(v)


def _frame(y, z):
    """Columns x, y, z as in rig.rest_basis."""
    y = _unit(y)
    z = _unit(z - y * (z @ y))
    return np.stack([np.cross(y, z), y, z], 1)


class Body:
    """One person: v are the points in our rest pose, w the weights of BONES, shape() what a garment is fitted to."""

    def __init__(self, targets, height=1.80):
        d = MH + "/mpfb/data/"
        raw, self.uv, self.faces, self.face_uv, self.group = _obj(d + "3dobjs/base.obj")
        for name, k in targets.items():
            for line in gzip.open(d + "targets/" + name + ".target.gz", "rt", errors="replace"):
                p = line.split()
                if len(p) >= 4 and p[0].isdigit():
                    raw[int(p[0])] += np.array([float(x) for x in p[1:4]]) * k
        self.raw = raw
        self.points = {}
        for f, g in zip(self.faces, self.group):
            self.points.setdefault(g, set()).update(f)
        body = sorted(self.points["body"])
        self.scale = height / np.ptp(raw[body, 1])
        self.floor = raw[body, 1].min()
        self._weights(json.load(open(d + "rigs/standard/weights.default.json"))["weights"])
        self._fit()

    def joint(self, name):
        return self.a[sorted(self.points["joint-" + name])].mean(0)

    def _weights(self, table):
        names = sorted(table)
        w = np.zeros((len(self.raw), len(names)))
        for i, n in enumerate(names):
            if table[n]:
                t = np.array(table[n])
                w[t[:, 0].astype(int), i] = t[:, 1]
        total = w.sum(1, keepdims=True)
        w[:, names.index("head")] += (total[:, 0] == 0)  # helpers without weights, only used where they are fitted
        self.fine, self.fw = names, w / np.maximum(w.sum(1, keepdims=True), 1e-9)

    def warp(self, v):
        """Raw points to metres, with hips, knees and ankles at the heights of our skeleton."""
        v = (np.asarray(v) - [0, self.floor, 0]) * self.scale
        out = v.copy()
        out[..., 1] = np.interp(v[..., 1], self.y_from, self.y_to)
        out[..., 2] += np.interp(v[..., 1], self.y_from, self.z_to)
        return out

    def _fit(self):
        self.y_from, self.y_to, self.z_to = [0, 9], [0, 9], [0, 0]
        self.a = self.warp(self.raw)
        j = self.joint
        marks = [j(n) for n in ("l-ankle", "l-knee", "l-upper-leg", "l-shoulder", "head")]
        hip, shoulder, head = (-marks[2][2], -.0164 - marks[3][2], .0143 - marks[4][2])
        self.y_from = [0] + [m[1] for m in marks] + [9]
        self.y_to = [0, .085, .500, .930, 1.440, marks[4][1], 9]
        self.z_to = [hip, hip, hip, hip, shoulder, head, head]
        self.a = self.warp(self.raw)
        moves = {n: np.eye(4) for n in self.fine}
        for s, side in (("l", "Left"), ("r", "Right")):
            self._side(moves, s, side)
        self.moves = np.stack([moves[n] for n in self.fine])
        self.back = np.linalg.inv(self.moves)
        self.v = self.rest(self.a, self.fw)
        self._bones()

    def _side(self, moves, s, side):
        j = lambda n: self.joint(s + "-" + n)
        L, I = s.upper(), rig.INDEX
        head = lambda b: rig.HEAD[I[side + b]]
        rest = lambda b: rig.REST[I[side + b]]

        def move(src, dst, at, to, along=1.0, across=1.0):
            m = np.eye(4)
            m[:3, :3] = dst @ np.diag([across, along, across]) @ src.T
            m[:3, 3] = to - m[:3, :3] @ at
            return m

        sh, el, wr = j("shoulder"), j("elbow"), j("hand")
        up, fore = el - sh, wr - el
        # the elbow bends towards local z, the hand has its thumb side there
        f_up = _frame(up, fore)
        f_low = np.stack([f_up[:, 0], _unit(fore), np.cross(f_up[:, 0], _unit(fore))], 1)
        f_hand = _frame(j("finger-3-1") - wr, j("finger-2-1") - j("finger-5-1"))
        f_hand[:, 0] = np.cross(f_hand[:, 1], f_hand[:, 2])
        turned = _frame(fore, f_hand[:, 2])  # the forearm turns with the hand, half of it near the wrist
        half = _frame(fore, f_low[:, 2] + turned[:, 2])
        arm = move(f_up, rest("UpperArm"), sh, head("UpperArm"), rig.length(side + "UpperArm") / np.linalg.norm(up), .97)
        low = rig.length(side + "LowerArm") / np.linalg.norm(fore)
        small = np.eye(4)
        small[:3, 3] = (head("UpperArm") - sh) * .5
        moves.update({f"shoulder01.{L}": small, f"upperarm01.{L}": arm, f"upperarm02.{L}": arm,
                      f"lowerarm01.{L}": move(_frame(fore, f_low[:, 2] * .8 + turned[:, 2] * .2), rest("LowerArm"), el, head("LowerArm"), low, .97),
                      f"lowerarm02.{L}": move(half, rest("LowerArm"), el, head("LowerArm"), low, .97)})
        hand = move(f_hand, rest("Hand"), wr, head("Hand"), .92, .95)
        for n in self.fine:
            if n.endswith("." + L) and n.startswith(("wrist", "metacarpal", "finger")):
                moves[n] = hand
        hip, knee, ankle = j("upper-leg"), j("knee"), j("ankle")
        down = np.array([0, -1.0, 0])
        for n, a, b, bone in (("upperleg0", hip, knee, "UpperLeg"), ("lowerleg0", knee, ankle, "LowerLeg")):
            m = move(_frame(b - a, FWD), rest(bone), a, head(bone), rig.length(side + bone) / np.linalg.norm(b - a), .97)
            moves[n + "1." + L] = moves[n + "2." + L] = m
        toe = (j("foot-2") - ankle) * [1, 0, 1]
        src, dst = np.stack([np.cross(-down, _unit(toe)), -down, _unit(toe)], 1), np.eye(3)
        foot = np.eye(4)
        foot[:3, :3] = dst @ np.diag([1.0, 1.0, .205 / np.linalg.norm(toe)]) @ src.T
        foot[:3, 3] = head("Foot") - foot[:3, :3] @ ankle
        for n in self.fine:
            if n.endswith("." + L) and n.startswith(("foot", "toe")):
                moves[n] = foot

    def rest(self, a, fw):
        """Points of the MakeHuman pose in our rest pose; posing them back gives exactly the shape they came from."""
        m = np.linalg.inv(np.einsum("vb,bij->vij", fw, self.back))
        return np.einsum("vij,vj->vi", m[:, :3, :3], a) + m[:, :3, 3]

    def _bones(self):
        """Rest frames of all bones, and the weights of the fine bones summed up for them."""
        at = lambda n: self.v[sorted(self.points["joint-" + n])].mean(0)
        self.bones = [(n, rig.PARENT[i], rig.HEAD[i], rig.REST[i]) for i, n in enumerate(rig.NAMES)]
        index = dict(rig.INDEX)

        def add(name, parent, head, basis):
            index[name] = len(self.bones)
            self.bones.append((name, index[parent], head, basis))

        for s, side in (("l", "Left"), ("r", "Right")):
            hand = rig.REST[rig.INDEX[side + "Hand"]]
            for n, parent, joint in EXTRA:
                k = "1" if n == "Fingers" else "2"
                p = at(f"{s}-{joint}") if joint else np.mean([at(f"{s}-finger-{f}-{k}") for f in (2, 3, 4, 5)], 0)
                add(side + n, side + parent, p, hand)
            add(side + "Eye", "Head", at(s + "-eye"), np.eye(3))
        add("Lids", "Head", (at("l-eye") + at("r-eye")) / 2, np.eye(3))
        add("Jaw", "Head", at("mouth") + [0, .012, -.055], np.eye(3))
        down = np.array([[1.0, 0, 0], [0, -1, 0], [0, 0, -1]])
        add("Tail", "Head", np.array([0, 1.655, -.095]), down)  # hair that swings
        add("Tailtip", "Tail", np.array([0, 1.500, -.125]), down)
        self.names = [b[0] for b in self.bones]
        coarse = np.zeros((len(self.fine), len(self.bones)))
        for i, n in enumerate(self.fine):
            coarse[i, index[self.bone_of(n)]] = 1
        self.w = self.fw @ coarse
        self.coarse = coarse

    @staticmethod
    def bone_of(fine):
        n, _, s = fine.partition(".")
        side = {"L": "Left", "R": "Right", "": ""}[s]
        for pattern, bone in (("root|pelvis|spine05", "Hips"), ("spine0[34]", "Spine"), ("spine02", "Chest"), ("spine01|breast", "UpperChest"),
                              ("neck", "Neck"), ("clavicle|shoulder", "Shoulder"), ("upperarm", "UpperArm"), ("lowerarm", "LowerArm"),
                              ("wrist|metacarpal", "Hand"), ("finger1-1", "Thumb"), ("finger1", "Thumbtip"), ("finger.-1", "Fingers"),
                              ("finger", "Fingertips"), ("upperleg", "UpperLeg"), ("lowerleg", "LowerLeg"), ("foot", "Foot"), ("toe", "Toes"),
                              ("eye", "Eye"), ("orbicularis03", "Lids"), ("jaw|tongue|oris0[1257]|risorius|special04", "Jaw")):
            if re.match(pattern, n):
                return bone if bone in ("Hips", "Spine", "Chest", "UpperChest", "Neck", "Lids", "Jaw") else side + bone
        return "Head"


def posed(v, w, bones, turns, hips=(0, 0, 0)):
    """Linear blend skinning, for clothes that hang in a pose and for pictures. turns: bone -> rotation matrix in model space."""
    globals_, rests = [], []
    for name, parent, head, basis in bones:
        rests.append((basis, head))
        turn = turns.get(name, np.eye(3))
        if parent < 0:
            globals_.append((turn @ basis, head + hips))
        else:
            (pb, ph), (gb, gh) = rests[parent], globals_[parent]
            carry = gb @ pb.T
            globals_.append((turn @ basis if name in turns else carry @ basis, gh + carry @ (head - ph)))
    m = np.zeros((len(bones), 4, 4))
    for i, ((gb, gh), (rb, rh)) in enumerate(zip(globals_, rests)):
        m[i, :3, :3] = gb @ rb.T
        m[i, :3, 3] = gh - m[i, :3, :3] @ rh
        m[i, 3, 3] = 1
    k = np.einsum("vb,bij->vij", w, m)
    return np.einsum("vij,vj->vi", k[:, :3, :3], v) + k[:, :3, 3], k


class Garment:
    """An .mhclo asset: every point hangs on three points of the body."""

    def __init__(self, folder):
        d = f"{MH}/data/{folder}/"
        f = [x for x in os.listdir(d) if x.endswith(".mhclo")][0]
        refs, self.size, self.hides, mode, mesh = [], {}, set(), "", None
        for line in open(d + f, encoding="utf-8", errors="replace"):
            p = line.split()
            if not p or p[0][0] == "#":
                continue
            if p[0] in ("x_scale", "y_scale", "z_scale"):
                self.size["xyz".index(p[0][0])] = (int(p[1]), int(p[2]), float(p[3]))
            elif p[0] == "obj_file":
                mesh = p[1]
            elif p[0] in ("verts", "delete_verts"):
                mode = p[0]
            elif re.match(r"-?[\d.]", p[0]):
                if mode == "verts":
                    q = [float(x) for x in p]
                    refs.append([q[0]] * 3 + [1, 0, 0, 0, 0, 0] if len(q) == 1 else (q + [0, 0, 0])[:9])
                elif mode == "delete_verts":
                    for a, b in re.findall(r"(\d+)(?:\s*-\s*(\d+))?", line):
                        self.hides.update(range(int(a), int(b or a) + 1))
        r = np.array(refs)
        self.on, self.share, self.off = r[:, :3].astype(int), r[:, 3:6], r[:, 6:9]
        self.folder = d
        _, self.uv, self.faces, self.face_uv, _ = _obj(d + mesh)

    def fit(self, body, even=0):
        """Points in the rest pose, their weights, and the points as MakeHuman has them (warped).
        even: how often neighbours share their weights, or cloth tears in the armpit, where they follow arm and chest by turns."""
        s = np.array([abs(body.raw[self.size[k][0], k] - body.raw[self.size[k][1], k]) / self.size[k][2] if k in self.size else 1.0 for k in range(3)])
        raw = (body.raw[self.on] * self.share[:, :, None]).sum(1) + self.off * s
        k = np.clip(self.share, 0, None)
        fw = (body.fw[self.on] * k[:, :, None]).sum(1)
        fw /= fw.sum(1, keepdims=True)
        if even:
            links = [set() for _ in raw]
            for f in self.faces:
                for p, q in zip(f, [*f[1:], f[0]]):
                    links[p].add(q)
                    links[q].add(p)
            n = max(map(len, links))
            near = np.array([list(s) + [i] * (n - len(s)) for i, s in enumerate(links)])
            for _ in range(even):
                fw = fw * .4 + fw[near].mean(1) * .6
        a = body.warp(raw)
        return body.rest(a, fw), fw @ body.coarse, a
