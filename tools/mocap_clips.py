"""Turns raw CMU BVH takes into game-ready clips on the freestyler rig -> tools/clips.npz

Usage: python3 tools/mocap_clips.py /path/to/cmu-mocap
Loops are heading-aligned, made in-place, left/right symmetrised and closed. Output per clip:
global bone rotations as quaternions (frames, bones, xyzw), hips position, fps, ground speed.
"""
import sys
import numpy as np
import rig
from bvh import Clip

SRC = {"Hips": "Hips", "Spine": "LowerBack", "Chest": "Spine", "UpperChest": "Spine1", "Neck": "Neck1", "Head": "Head"}
for s in ("Left", "Right"):
    SRC.update({s + "Shoulder": s + "Shoulder", s + "UpperArm": s + "Arm", s + "LowerArm": s + "ForeArm", s + "Hand": s + "Hand",
                s + "UpperLeg": s + "UpLeg", s + "LowerLeg": s + "Leg", s + "Foot": s + "Foot", s + "Toes": s + "ToeBase"})
# bone direction at rest is corrected from the source T-pose using these source children
CHILD = {"LeftUpperArm": "LeftForeArm", "LeftLowerArm": "LeftHand", "LeftUpperLeg": "LeftLeg", "LeftLowerLeg": "LeftFoot",
         "RightUpperArm": "RightForeArm", "RightLowerArm": "RightHand", "RightUpperLeg": "RightLeg", "RightLowerLeg": "RightFoot"}
N = len(rig.BONES)
MIRROR = [rig.INDEX[n.replace("Left", "@").replace("Right", "Left").replace("@", "Right")] for n in rig.NAMES]


def align(a, b):
    """Smallest rotation taking direction a to direction b."""
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
    v, c = np.cross(a, b), a @ b
    k = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + k + k @ k / (1 + c)


def yaw_mat(a):
    c, s = np.cos(a), np.sin(a)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])


def ortho(m):
    u, _, vt = np.linalg.svd(m)
    d = np.sign(np.linalg.det(u @ vt))
    u[..., :, 2] *= d[..., None]
    return u @ vt


def to_quat(m):
    q = np.empty(m.shape[:-2] + (4,))
    t = np.stack([m[..., 0, 0] - m[..., 1, 1] - m[..., 2, 2], m[..., 1, 1] - m[..., 0, 0] - m[..., 2, 2],
                  m[..., 2, 2] - m[..., 0, 0] - m[..., 1, 1], m[..., 0, 0] + m[..., 1, 1] + m[..., 2, 2]], -1)
    k = np.array([[m[..., 2, 1] - m[..., 1, 2], m[..., 0, 2] - m[..., 2, 0], m[..., 1, 0] - m[..., 0, 1]],
                  [m[..., 0, 1] + m[..., 1, 0], m[..., 0, 2] + m[..., 2, 0], m[..., 1, 2] + m[..., 2, 1]]])
    b = t.argmax(-1)
    s = np.sqrt(np.maximum(1 + np.take_along_axis(t, b[..., None], -1)[..., 0], 1e-12)) * 2
    (wx, wy, wz), (xy, xz, yz) = k
    cases = {0: (s / 4, xy / s, xz / s, wx / s), 1: (xy / s, s / 4, yz / s, wy / s),
             2: (xz / s, yz / s, s / 4, wz / s), 3: (wx / s, wy / s, wz / s, s / 4)}
    for c, vals in cases.items():
        for i in range(4):
            q[..., i] = np.where(b == c, vals[i], q[..., i]) if c else vals[i]
    return q / np.linalg.norm(q, axis=-1, keepdims=True)


def fk(rot, hips):
    """Joint head positions on the target rig from global rotation deltas."""
    pos = np.empty((len(rot), N, 3))
    for i in range(N):
        p = rig.PARENT[i]
        pos[:, i] = hips if p < 0 else pos[:, p] + rot[:, p] @ (rig.HEAD[i] - rig.HEAD[p])
    return pos


def toe_tips(rot, pos):
    return [pos[:, i] + rot[:, i] @ (rig.TAIL[i] - rig.HEAD[i]) for i in (rig.INDEX["LeftToes"], rig.INDEX["RightToes"])]


def load(root, name):
    c = Clip(f"{root}/data/{int(name[:name.index('_')]):03d}/{name}.bvh")
    j = c.index
    leg = np.linalg.norm(c.offsets[j["LeftLeg"]]) + np.linalg.norm(c.offsets[j["LeftFoot"]])
    rot = np.empty((len(c.root) - 1, N, 3, 3))
    for i, n in enumerate(rig.NAMES):
        s = j[SRC[n]]
        delta = c.rot[1:, s] @ c.rot[0, s].T
        if n in CHILD:  # frame 0 is only an approximate T-pose
            delta = delta @ align(rig.TAIL[i] - rig.HEAD[i], c.pos[0, j[CHILD[n]]] - c.pos[0, s])
        rot[:, i] = delta
    return rot, c.pos[1:, 0] * rig.LEG / leg, 1 / c.dt


def ground(rot, hips):
    """Shift so the lowest toe/heel of the take rests on y = 0."""
    pos = fk(rot, hips)
    low = min(t[:, 1].min() for t in toe_tips(rot, pos))
    return hips - [0, low - .02, 0]


def smooth(x, k):
    pad = np.concatenate([x[:1].repeat(k, 0), x, x[-1:].repeat(k, 0)])
    ker = np.hanning(2 * k + 1)
    ker /= ker.sum()
    return np.apply_along_axis(lambda v: np.convolve(v, ker, "valid"), 0, pad)


def resample(rot, hips, frames):
    t = np.linspace(0, len(rot) - 1, frames)
    a = np.floor(t).astype(int)
    b, f = np.minimum(a + 1, len(rot) - 1), t - a
    return (ortho(rot[a] * (1 - f)[:, None, None, None] + rot[b] * f[:, None, None, None]),
            hips[a] * (1 - f)[:, None] + hips[b] * f[:, None])


def gait(root, name, keys, turn=0.0, t0=0.0, t1=1e9):
    """One symmetrical stride cycle, phase 0 = left foot furthest forward."""
    rot, hips, fps = load(root, name)
    ok = hips[:, 1] > .5
    rot, hips = rot[ok], hips[ok]
    rot, hips = rot[int(t0 * fps):int(min(t1 * fps, len(rot)))], hips[int(t0 * fps):int(min(t1 * fps, len(hips)))]
    n = len(rot)
    d = hips[-1] - hips[0]
    align_yaw = yaw_mat(-np.arctan2(d[0], d[2]) + turn)  # turn: direction of travel relative to the body
    rot, hips = align_yaw @ rot, hips @ align_yaw.T
    pos = fk(rot, hips)
    li, ri = rig.INDEX["LeftFoot"], rig.INDEX["RightFoot"]
    s = smooth((pos[:, li] - pos[:, ri]), 4)
    s = s[:, 2] if abs(np.ptp(s[:, 2])) > abs(np.ptp(s[:, 0])) else s[:, 0]
    feat = np.concatenate([(pos - hips[:, None]).reshape(n, -1)], 1)
    feat_v = np.gradient(feat, axis=0) * 8
    best = None
    lo, hi = int(.42 * fps), int(min(1.5 * fps, n - 6))
    for p in range(lo, hi):
        err = np.square(feat[p:] - feat[:-p]).sum(1) + np.square(feat_v[p:] - feat_v[:-p]).sum(1)
        a = int(err[2:len(err) - 2].argmin()) + 2 if len(err) > 5 else 0
        cost = err[a] * (1 + .15 * p / fps)
        if best is None or cost < best[0]:
            best = (cost, a, p)
    _, a, p = best
    rot, hips = rot[a:a + p + 1].copy(), hips[a:a + p + 1].copy()
    speed = np.linalg.norm((hips[-1] - hips[0])[[0, 2]]) / (p / fps)
    t = np.linspace(0, 1, p + 1)
    hips -= t[:, None] * (hips[-1] - hips[0])
    hips[:, [0, 2]] -= hips[:-1, [0, 2]].mean(0)
    gap = rot[:1] @ rot[-1:].swapaxes(-1, -2) - np.eye(3)
    rot = ortho(rot + (gap * t[:, None, None, None]) @ rot)
    rot, hips = rot[:-1], hips[:-1]
    # start the cycle where the left foot leads
    pos = fk(rot, hips)
    lead = (pos[:, li] - pos[:, ri])[:, 2]
    k = int(np.argmax(np.real(np.fft.ifft(np.fft.fft(lead) * np.r_[0, 1, np.zeros(len(lead) - 2)]))))
    rot, hips = np.roll(rot, -k, 0), np.roll(hips, -k, 0)
    rot, hips = np.concatenate([rot, rot[:1]]), np.concatenate([hips, hips[:1]])
    rot, hips = resample(rot, hips, keys * 2 + 1)
    flip = np.diag([-1.0, 1, 1])
    m_rot, m_hips = flip @ rot[:, MIRROR] @ flip, hips * [-1, 1, 1]
    m_rot, m_hips = (np.concatenate([x[:-1][keys:], x[:-1][:keys], x[keys:keys + 1]]) for x in (m_rot, m_hips))
    if turn in (0, np.pi):  # sidesteps are not left/right symmetric
        rot, hips = ortho(rot + m_rot), (hips + m_hips) / 2
    rot, hips = rot[::2], hips[::2]
    return rot, ground(rot, hips), keys / (p / fps), speed


def take(root, name, t0, t1, fps=20, loop=0.0, face=True, inplace=True, jump=False):
    """A cut from a take. loop = seconds of cross-fade that close it."""
    rot, hips, src = load(root, name)
    a, b = int(t0 * src), int(t1 * src)
    rot, hips = rot[a:b + 1], hips[a:b + 1]
    if face:
        fwd = (rot[:, 0] @ np.array([0, 0, 1.0])).mean(0) if loop else rot[0, 0] @ np.array([0, 0, 1.0])
        y = yaw_mat(-np.arctan2(fwd[0], fwd[2]))
        rot, hips = y @ rot, hips @ y.T
    hips = hips.copy()
    if inplace:
        ref = hips[:, [0, 2]].mean(0) if loop else hips[0, [0, 2]]
        hips[:, [0, 2]] -= ref
    k = int(loop * src)
    if k:
        w = (.5 - .5 * np.cos(np.linspace(0, np.pi, k)))
        head_r, head_h = rot[:k].copy(), hips[:k].copy()
        rot[-k:] = ortho(rot[-k:] * (1 - w)[:, None, None, None] + head_r * w[:, None, None, None])
        hips[-k:] = hips[-k:] * (1 - w)[:, None] + head_h * w[:, None]
        rot, hips = rot[k:], hips[k:]
        rot, hips = np.concatenate([rot, rot[:1]]), np.concatenate([hips, hips[:1]])
    hips = ground(rot, hips)
    if jump:  # the physics body carries the arc, the clip keeps the feet at root height
        pos = fk(rot, hips)
        low = np.minimum(*[t[:, 1] for t in toe_tips(rot, pos)])
        hips[:, 1] -= np.maximum(low - .02, 0)
    rot, hips = resample(rot, hips, max(2, round((len(rot) - 1) / src * fps) + 1))
    return rot, hips, fps, 0.0


def mirror(clip):
    rot, hips, fps, speed = clip
    flip = np.diag([-1.0, 1, 1])
    return flip @ rot[:, MIRROR] @ flip, hips * [-1, 1, 1], fps, speed


def main(root, out):
    side = gait(root, "69_42", 24, np.pi / 2, 1.0, 4.4)
    clips = {
        "walk": gait(root, "35_02", 24), "jog": gait(root, "35_18", 20), "run": gait(root, "16_45", 18),
        "sprint": gait(root, "78_06", 18), "back": gait(root, "41_02", 24, np.pi, 5.8, 8.3),
        "side_left": side, "side_right": mirror(side),
        "idle": take(root, "77_02", 0.1, 7.7, loop=1.0),
        "stretch": take(root, "42_01", 1.9, 9.3),
        "jump": take(root, "16_01", 0.99, 1.42, fps=30, jump=True),
        "land": take(root, "16_01", 1.50, 2.10, fps=30, jump=True),
        "hands_hips": take(root, "40_10", 22.6, 27.0, loop=1.0),
        "talk": take(root, "19_08", 1.0, 15.0, loop=1.0),
        "listen": take(root, "18_08", 2.0, 9.8, loop=1.0),
        "cheer": take(root, "13_41", 0.75, 2.75, loop=0.35),
        "sit": take(root, "13_04", 4.6, 8.9, loop=1.0),
    }
    data = {}
    for n, (rot, hips, fps, speed) in clips.items():
        glob = np.einsum("fbij,bjk->fbik", rot, rig.REST)
        data[n + "/q"], data[n + "/p"], data[n + "/m"] = to_quat(glob), hips, np.array([fps, speed])
        pos = fk(rot, hips)
        print(f"{n:10s} frames {len(rot):4d} len {(len(rot) - 1) / fps:5.2f}s speed {speed:4.2f} "
              f"hipsY {hips[:, 1].min():.3f}-{hips[:, 1].max():.3f} "
              f"loop gap {np.abs(rot[0] - rot[-1]).max():.4f} toeL {toe_tips(rot, pos)[0][:, 1].min():.3f}")
    np.savez_compressed(out, **data)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else "tools/clips.npz")
