"""Minimal BVH reader for the CMU motion capture set (cgspeed conversion)."""
import numpy as np


def euler_zyx(deg):
    """Channel order Z, Y, X (degrees) -> rotation matrices, shape (..., 3, 3)."""
    z, y, x = np.moveaxis(np.radians(deg), -1, 0)
    cz, sz, cy, sy, cx, sx = np.cos(z), np.sin(z), np.cos(y), np.sin(y), np.cos(x), np.sin(x)
    m = np.empty(z.shape + (3, 3))
    m[..., 0, 0], m[..., 0, 1], m[..., 0, 2] = cz * cy, cz * sy * sx - sz * cx, cz * sy * cx + sz * sx
    m[..., 1, 0], m[..., 1, 1], m[..., 1, 2] = sz * cy, sz * sy * sx + cz * cx, sz * sy * cx - cz * sx
    m[..., 2, 0], m[..., 2, 1], m[..., 2, 2] = -sy, cy * sx, cy * cx
    return m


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
            elif t and t[0] == "OFFSET" and cur is not None:
                offsets[cur] = [float(v) for v in t[1:4]]
            i += 1
        frames = int(lines[i + 1].split()[1])
        self.dt = float(lines[i + 2].split()[2])
        data = np.array([l.split() for l in lines[i + 3:i + 3 + frames]], dtype=float)
        self.offsets = np.array(offsets)
        self.root = data[:, :3]
        self.local = euler_zyx(data[:, 3:].reshape(frames, -1, 3))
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
