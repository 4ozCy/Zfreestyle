"""The two pictures everybody is painted with: cells packed on a square sheet, filled from MakeHuman's textures or by position on the body.

Colours are kept as sqrt(amount / 4), so .5 leaves the colour of the slot as it is and the shader can make it up to four times as bright.
uv has v upwards, pictures have row 0 at the top.
"""
import numpy as np
from PIL import Image
from scipy import ndimage


def linear(c):
    c = np.asarray(c, dtype=float)
    return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)


def keep(amount):
    return np.sqrt(np.clip(amount, 0, 4) / 4)


def picture(path):
    im = np.asarray(Image.open(path).convert("RGBA"), dtype=float) / 255
    return im


def cut(im, box, size):
    """The part of a picture inside the uv box (u0, v0, u1, v1), brought to size (w, h)."""
    h, w = im.shape[:2]
    u0, v0, u1, v1 = box
    out = Image.fromarray(np.uint8(np.clip(im, 0, 1) * 255 + .5)).resize(size, Image.LANCZOS, (u0 * w, (1 - v1) * h, u1 * w, (1 - v0) * h))
    return np.asarray(out, dtype=float) / 255


class Cell:
    """A rectangle on a sheet. at(uv) turns 0..1 inside the cell into the uv of the sheet."""

    def __init__(self, sheet, x, y, w, h):
        self.sheet, self.x, self.y, self.w, self.h = sheet, x, y, w, h

    def at(self, uv):
        n = self.sheet.size
        uv = np.asarray(uv, dtype=float)
        return np.stack([(self.x + uv[..., 0] * self.w) / n, 1 - (self.y + (1 - uv[..., 1]) * self.h) / n], -1)

    def put(self, rgba, normal=None):
        s, rows, cols = self.sheet, slice(self.y, self.y + self.h), slice(self.x, self.x + self.w)
        s.px[rows, cols] = rgba
        if normal is not None:
            s.normal[rows, cols] = normal[..., :3]

    def positions(self, uv, v, faces, corners):
        """Where on the body every pixel lies: points of v spread over the triangles in uv (0..1 in the cell). nan = nowhere."""
        out = np.full((self.h, self.w, v.shape[1]), np.nan)
        for f, c in zip(faces, corners):
            for k in range(1, len(f) - 1):
                p = np.asarray(uv)[[c[0], c[k], c[k + 1]]] * [self.w, self.h]
                p[:, 1] = self.h - p[:, 1]
                q = v[[f[0], f[k], f[k + 1]]]
                lo, hi = np.floor(p.min(0) - 1).astype(int), np.ceil(p.max(0) + 1).astype(int)
                lo, hi = np.maximum(lo, 0), np.minimum(hi, [self.w, self.h])
                if (hi <= lo).any():
                    continue
                x, y = np.meshgrid(np.arange(lo[0], hi[0]) + .5, np.arange(lo[1], hi[1]) + .5)
                e1, e2 = p[1] - p[0], p[2] - p[0]
                det = e1[0] * e2[1] - e1[1] * e2[0]
                if abs(det) < 1e-9:
                    continue
                a = ((x - p[0, 0]) * e2[1] - (y - p[0, 1]) * e2[0]) / det
                b = ((y - p[0, 1]) * e1[0] - (x - p[0, 0]) * e1[1]) / det
                on = (a >= -.02) & (b >= -.02) & (a + b <= 1.02)
                out[lo[1]:hi[1], lo[0]:hi[0]][on] = (q[0] + a[..., None] * (q[1] - q[0]) + b[..., None] * (q[2] - q[0]))[on]
        return out


class Sheet:
    def __init__(self, size=2048):
        self.size, self.px = size, np.full((size, size, 4), .5)
        self.normal = np.tile([.5, .5, 1.0], (size, size, 1))
        self.free = [(0, 0, size, size)]

    def cell(self, w, h):
        """The free rectangle that fits best, what is left of it is cut in two."""
        fits = [f for f in self.free if f[2] >= w and f[3] >= h]
        if not fits:
            raise ValueError(f"no room for {w} x {h}")
        x, y, fw, fh = f = min(fits, key=lambda f: (min(f[2] - w, f[3] - h), f[1]))
        self.free.remove(f)
        if fw - w > fh - h:
            self.free += [(x + w, y, fw - w, fh), (x, y + h, w, fh - h)]
        else:
            self.free += [(x, y + h, fw, fh - h), (x + w, y, fw - w, h)]
        return Cell(self, x, y, w, h)


def spread(rgb, known):
    """Colours of the nearest known pixel everywhere else, so that small mipmaps do not bleed."""
    if known.all() or not known.any():
        return rgb
    at = ndimage.distance_transform_edt(~known, return_distances=False, return_indices=True)
    return rgb[tuple(at)]


def bumps(height, strength):
    """Normal map of a height picture, y up."""
    gy, gx = np.gradient(height)
    n = np.stack([-gx * strength, gy * strength, np.ones_like(height)], -1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True) * .5 + .5


def noise(shape, blur, seed):
    n = ndimage.gaussian_filter(np.random.default_rng(seed).normal(size=shape), blur, mode="wrap")
    return n / n.std()
