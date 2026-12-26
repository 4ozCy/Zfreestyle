"""Minimal BVH reader: three rotations per joint, the root moves."""
import numpy as np


def euler(deg, order):
    """Channels applied in the given order, e.g. "ZYX" (degrees) -> rotation matrices, shape (..., 3, 3)."""
    out = np.eye(3)
    for k, axis in enumerate(order):
        a = np.radians(deg[..., k])
        c, s, i = np.cos(a), np.sin(a), "XYZ".index(axis)
        m = np.zeros(a.shape + (3, 3))
        u, v = (i + 1) % 3, (i + 2) % 3
        m[..., i, i], m[..., u, u], m[..., v, v], m[..., u, v], m[..., v, u] = 1, c, c, -s, s
        out = out @ m
    return out


class Clip:
    def __init__(self, path):
        lines = open(path).read().split("\n")
        self.names, self.parents, offsets, stack = [], [], [], []
        i = 0
        while not lines[i].startswith("MOTION"):
            t = lines[i].split()
            if t and t[0] in ("ROOT", "JOINT"):
                self.names.append(t[1])
                self.parents.append(stack[-1] if stack else -1)
                offsets.append(None)
                cur = len(self.names) - 1
            elif t and t[0] == "End":
                cur = None
            elif t and t[0] == "{":
                stack.append(cur if cur is not None else stack[-1])
            elif t and t[0] == "}":
                stack.pop()
            elif t and t[0] == "CHANNELS":
                order = "".join(c[0] for c in t[-3:])
            elif t and t[0] == "OFFSET" and cur is not None:
                offsets[cur] = [float(v) for v in t[1:4]]
            i += 1
        frames = int(lines[i + 1].split()[1])
        self.dt = float(lines[i + 2].split()[2])
        data = np.array([l.split() for l in lines[i + 3:i + 3 + frames]], dtype=float)
        self.offsets = np.array(offsets)
        self.root = data[:, :3]
        self.local = euler(data[:, 3:].reshape(frames, -1, 3), order)
        self.index = {n: k for k, n in enumerate(self.names)}
        self.fk()

    def fk(self):
        n = len(self.names)
        self.rot = np.empty((len(self.root), n, 3, 3))
        self.pos = np.empty((len(self.root), n, 3))
        for j, p in enumerate(self.parents):
            if p < 0:
                self.rot[:, j], self.pos[:, j] = self.local[:, j], self.root
            else:
                self.rot[:, j] = self.rot[:, p] @ self.local[:, j]
                self.pos[:, j] = self.pos[:, p] + self.rot[:, p] @ self.offsets[j]
