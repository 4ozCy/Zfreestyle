"""Freestyler skeleton. Model space: +X = character's left, +Y = up, +Z = forward (metres).

Bone names follow Godot's SkeletonProfileHumanoid. The second axis is the direction the
bone's local Z points at rest; local Y always runs along the bone.
"""
import numpy as np

UP, FWD = (0, 1, 0), (0, 0, 1)
_side = [  # name, parent, head, tail, z axis - written for the left (+X) side
    ("Shoulder", "UpperChest", (.025, 1.430, -.005), (.185, 1.435, -.0164), FWD),
    ("UpperArm", "Shoulder", (.185, 1.435, -.0164), (.465, 1.435, -.0164), FWD),
    ("LowerArm", "UpperArm", (.465, 1.435, -.0164), (.720, 1.435, -.0164), FWD),
    ("Hand", "LowerArm", (.720, 1.435, -.0164), (.900, 1.435, -.0164), FWD),
    ("UpperLeg", "Hips", (.092, .930, .000), (.092, .500, .000), FWD),
    ("LowerLeg", "UpperLeg", (.092, .500, .000), (.092, .085, .000), FWD),
    ("Foot", "LowerLeg", (.092, .085, .000), (.092, .025, .130), UP),
    ("Toes", "Foot", (.092, .025, .130), (.092, .025, .205), UP),
]
BONES = [
    ("Hips", None, (0, .970, 0), (0, 1.060, 0), FWD),
    ("Spine", "Hips", (0, 1.060, 0), (0, 1.180, 0), FWD),
    ("Chest", "Spine", (0, 1.180, 0), (0, 1.310, 0), FWD),
    ("UpperChest", "Chest", (0, 1.310, 0), (0, 1.480, -.015), FWD),
    ("Neck", "UpperChest", (0, 1.480, -.015), (0, 1.619, .0143), FWD),
    ("Head", "Neck", (0, 1.619, .0143), (0, 1.844, .0143), FWD),
]
_center = {"UpperChest", "Hips"}
for _s, _k in (("Left", 1), ("Right", -1)):
    for _n, _p, _h, _t, _z in _side:
        BONES.append((_s + _n, _p if _p in _center else _s + _p,
                      (_h[0] * _k, _h[1], _h[2]), (_t[0] * _k, _t[1], _t[2]), _z))

NAMES = [b[0] for b in BONES]
INDEX = {n: i for i, n in enumerate(NAMES)}
PARENT = [INDEX[b[1]] if b[1] else -1 for b in BONES]
HEAD = np.array([b[2] for b in BONES], dtype=float)
TAIL = np.array([b[3] for b in BONES], dtype=float)
LEG = .845


def rest_basis(i):
    y = TAIL[i] - HEAD[i]
    y = y / np.linalg.norm(y)
    z = np.array(BONES[i][4], dtype=float)
    z = z - y * (z @ y)
    z /= np.linalg.norm(z)
    return np.stack([np.cross(y, z), y, z], axis=1)


REST = np.array([rest_basis(i) for i in range(len(BONES))])


def length(name):
    return np.linalg.norm(TAIL[INDEX[name]] - HEAD[INDEX[name]])
