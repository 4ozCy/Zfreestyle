"""Turns motion captures into the library the players move with -> assets/characters/motion.res

Usage: python tools/motion_library.py CMU_DIR 100STYLE_DIR /tmp/motion.bin && godot --headless -s tools/build_motion.gd -- /tmp/motion.bin
Sources: mocap.cs.cmu.edu (BVH conversion by B. Hahne) and 100STYLE (Mason, Starke, Komura 2022, CC BY 4.0).
"""
import csv
import json
import sys
from pathlib import Path

import numpy as np
from scipy.ndimage import gaussian_filter1d, maximum_filter1d, median_filter
from scipy.signal import butter, hilbert, sosfiltfilt

import rig
from bvh import Clip
from mocap_clips import CHILD, MIRROR, N, SRC, align, fk, ortho, resample, to_quat

FPS = 30
XSENS = {"Hips": "Hips", "Spine": "Chest", "Chest": "Chest2", "UpperChest": "Chest4", "Neck": "Neck", "Head": "Head"}
for _s in ("Left", "Right"):
    XSENS.update({_s + a: _s + b for a, b in (("Shoulder", "Collar"), ("UpperArm", "Shoulder"), ("LowerArm", "Elbow"), ("Hand", "Wrist"),
                                              ("UpperLeg", "Hip"), ("LowerLeg", "Knee"), ("Foot", "Ankle"), ("Toes", "Toe"))})
ROOT_BLUR = .15  # seconds
FEET = [rig.INDEX["LeftFoot"], rig.INDEX["RightFoot"]]
TOES = [rig.INDEX["LeftToes"], rig.INDEX["RightToes"]]


def blur(x, k):
    """Gaussian along the first axis; past its ends the motion goes on as it was, so speeds stay right there."""
    n = min(int(3 * k) + 1, len(x) - 1)
    t = np.arange(1, n + 1).reshape((-1,) + (1,) * (x.ndim - 1))
    m = min(3, len(x) - 1)
    pad = np.concatenate([x[0] - t[::-1] * (x[m] - x[0]) / m, x, x[-1] + t * (x[-1] - x[-1 - m]) / m])
    return gaussian_filter1d(pad, k, axis=0, mode="nearest")[n:-n]


def despike(rot, reach):
    """Ankles and wrists jump by a right angle for some frames when a marker was lost: those frames are bridged. Shoes stay straight, the game bends them."""
    for i in range(1, N):  # and whole limbs turn round and back again
        up = rot[:, rig.PARENT[i]]
        local = np.swapaxes(up, 1, 2) @ rot[:, i]
        jump = np.flatnonzero(np.einsum("nij,nij->n", local[1:], local[:-1]) < 1 + 2 * np.cos(np.radians(100)))
        for a, b in zip(jump, jump[1:]):
            if b - a <= reach:
                k = (np.arange(1, b - a + 1) / (b - a + 1))[:, None, None]
                rot[a + 1:b + 1, i] = up[a + 1:b + 1] @ ortho(local[a] * (1 - k) + local[b + 1] * k)
    for limb, end in (("LowerLeg", "Foot"), ("LowerArm", "Hand")):
        for s in ("Left", "Right"):
            up, i = rot[:, rig.INDEX[s + limb]], rig.INDEX[s + end]
            local = np.swapaxes(up, 1, 2) @ rot[:, i]
            far = lambda from_: np.degrees(np.arccos(np.clip((np.einsum("nij,nij->n", local, from_) - 1) / 2, -1, 1)))
            off = far(ortho(median_filter(local, (4 * reach + 1, 1, 1), mode="nearest"))) > 25
            if end == "Foot":
                off |= far(np.broadcast_to(ortho(np.median(local, 0)[None]), local.shape)) > 55
            off = maximum_filter1d(off, reach)
            good = np.flatnonzero(~off)
            if off.any() and len(good) > 1:
                n = np.arange(len(rot))
                flat = np.stack([np.interp(n, good, local[good].reshape(-1, 9)[:, k]) for k in range(9)], 1).reshape(-1, 3, 3)
                rot[:, i] = np.where(off[:, None, None], up @ ortho(flat), rot[:, i])
            if end == "Foot":
                rot[:, rig.INDEX[s + "Toes"]] = rot[:, i]


def load(path, t0=0.0, t1=1e9, pace=1):
    """Global rotations relative to the T-pose (frames, bones, 3, 3) and the hips, at 30 frames a second."""
    c = Clip(path)
    c.dt *= pace
    j = c.index
    cmu = "LowerBack" in j
    names, first = (SRC, 1) if cmu else (XSENS, 0)
    knee, foot = (c.offsets[j[names["LeftLowerLeg"]]], c.offsets[j[names["LeftFoot"]]])
    rot = np.empty((len(c.root) - first, N, 3, 3))
    for i, n in enumerate(rig.NAMES):
        s = j[names[n]]
        rot[:, i] = c.rot[first:, s]
        if cmu:  # frame 0 is only roughly a T-pose
            rot[:, i] = rot[:, i] @ c.rot[0, s].T
            if n in CHILD:
                rot[:, i] = rot[:, i] @ align(rig.TAIL[i] - rig.HEAD[i], c.pos[0, j[CHILD[n]]] - c.pos[0, s])
    hips = c.pos[first:, 0] * rig.LEG / (np.linalg.norm(knee) + np.linalg.norm(foot))
    a, b = int(t0 / c.dt), min(int(t1 / c.dt), len(rot))
    rot, hips = rot[a:b], hips[a:b]
    despike(rot, int(.09 / c.dt))
    k = .5 / FPS / c.dt  # what 30 frames a second cannot show would only flicker
    rot, hips = ortho(blur(rot, k)), blur(hips, k)
    rot, hips = resample(rot, hips, int(len(rot) * c.dt * FPS))
    return rot, hips


def soles(rot, hips):
    """Heels and balls of both feet: (frames, foot, heel or ball, xyz)."""
    pos = fk(rot, hips)
    return np.stack([np.stack([pos[:, f] + rot[:, f] @ np.array([0, -.075, -.045]), pos[:, t]], 1) for f, t in zip(FEET, TOES)], 1)


def root_path(rot, hips, flips=False):
    """Where the body is and which way it faces, without the swaying of single steps. Head over heels only left and right stay where they are."""
    way = np.cross(rot[:, 0] @ np.array([1.0, 0, 0]), [0, 1.0, 0]) if flips else rot[:, 0] @ np.array([0, 0, 1.0])
    return blur(hips[:, [0, 2]], ROOT_BLUR * FPS), blur(np.unwrap(np.arctan2(way[:, 0], way[:, 2])), ROOT_BLUR * FPS)


def floor_height(low):
    """Standing feet are the lowest thing that keeps coming back."""
    return np.percentile(low, 8)


def contacts(sole):
    """Which foot stands: some part of it is on the floor and does not move."""
    speed = np.linalg.norm(np.gradient(sole, axis=0), axis=-1) * FPS
    on = ((speed < .55) & (sole[..., 1] < .045)).any(-1)
    for f in range(2):  # neither holes nor flashes of a single frame
        for v in (True, False):
            for k in range(1, len(on) - 1):
                if on[k - 1, f] == v == on[k + 1, f]:
                    on[k, f] = v
    return on


def stride(sole):
    """Phase of the gait, 0 = left foot furthest in front and .5 = the right one, and strides per second."""
    v = np.linalg.norm(np.gradient(sole.mean(2)[..., [0, 2]], axis=0), axis=-1) * FPS
    s = v[:, 0] - v[:, 1]  # the leg that swings is the fast one
    amount = blur(np.abs(s), .25 * FPS)
    n = int(1.0 * FPS)
    s = np.pad(s, n, mode="reflect", reflect_type="odd")
    a = hilbert(sosfiltfilt(butter(2, [.45, 3.2], "band", fs=FPS, output="sos"), s))[n:-n]
    phase = np.maximum.accumulate(np.unwrap(np.angle(a)) / (2 * np.pi)) + .75
    rate = np.clip(blur(np.gradient(phase) * FPS, 2), 0, 2.4) * np.clip(amount / .35, 0, 1)
    return phase % 1.0, rate


def turned(v, yaw):
    """Ground vectors (.., x z) seen from a body facing yaw (0 = +Z, positive = to its left)."""
    c, s = np.cos(yaw), np.sin(yaw)
    return np.stack([v[..., 0] * c - v[..., 1] * s, v[..., 0] * s + v[..., 1] * c], -1)


HORIZON = [.2, .4, .7]  # seconds ahead
GROUPS = [("travel", 6, 1.3), ("facing", 6, 1.3), ("feet", 6, .75), ("feet_speed", 6, .9), ("hips_speed", 3, .9)]


def features(rot, hips, sole, at, yaw):
    """What the matcher compares: where the body goes and looks next, and where the feet are and move."""
    n = len(yaw)
    t = np.arange(n)
    ends = [2, n - 3]
    slope = [(at[b] - at[b - 2]) / 2 if b > 2 else (at[2] - at[0]) / 2 for b in ends]
    travel, facing = [], []
    for h in HORIZON:
        k = t + h * FPS
        over = np.maximum(k - (n - 1), 0)[:, None]
        p = np.stack([np.interp(k, t, at[:, i]) for i in range(2)], 1) + over * slope[1]
        travel.append(turned(p - at, yaw))
        d = np.interp(k, t, yaw) - yaw
        facing.append(np.stack([np.sin(d), np.cos(d)], 1))
    local = np.empty((n, 2, 3))
    for f in range(2):
        mid = sole[:, f].mean(1)
        local[:, f, [0, 2]] = turned(mid[:, [0, 2]] - at, yaw)
        local[:, f, 1] = mid[:, 1]
    speed = lambda p: np.concatenate([turned(np.gradient(p[:, [0, 2]], axis=0) * FPS, yaw), np.gradient(p[:, 1:2], axis=0) * FPS], 1)
    return np.concatenate(travel + facing + [local[:, 0], local[:, 1]] + [speed(sole[:, f].mean(1)) for f in range(2)] + [speed(hips)], 1)


def flip(feat):
    """Features of the same motion in a mirror."""
    out = feat.copy()
    out[:, [0, 2, 4, 6, 8, 10]] *= -1  # x of travel and facing
    a, b = feat[:, 12:15] * [-1, 1, 1], feat[:, 15:18] * [-1, 1, 1]
    out[:, 12:15], out[:, 15:18] = b, a
    a, b = feat[:, 18:21] * [-1, 1, 1], feat[:, 21:24] * [-1, 1, 1]
    out[:, 18:21], out[:, 21:24] = b, a
    out[:, 24] *= -1
    return out


ANY, GUARD = 1, 2  # when a take may be used: moving freely, or low in front of an opponent
# Takes and the frames of them (30 a second) that half an hour of simulated play needed; more changed nothing about how well it follows the stick.
TAKES = {ANY: """
    16_08 0-24; 16_33 38-71; 16_35 0-40; 16_39 0-36; 16_43 27-52; 16_45 0-33; 16_46 0-33; 16_48 0-31; 16_57 0-66; 127_04 4-47; 127_05 8-36;
    127_07 0-36; 127_09 0-42; 127_10 13-41; 127_11 0-49; 127_12 28-44; 127_13 0-46; 127_16 2-37; 127_17 10-36; 143_01 7-24; 143_02 0-51; 143_03 0-59;
    143_04 0-41; 143_42 20-116; 104_06 69-84; 104_08 0-23 44-78; 104_09 23-87; 104_10 0-83; 104_53 27-70; 104_54 15-57; 104_56 13-73; 104_57 9-87;
    77_10 36-73 125-172; 77_12 0-41 79-135 154-191; 77_13 87-127 170-346; 78_12 0-24; 133_11 0-29 45-99 215-265; 38_03 0-41; 09_01 0-36;
    Neutral_FW 2759-2797; Neutral_FR 27-58 222-263 376-405 662-702 921-944 1423-1450 1604-1636; Neutral_BR 57-116 336-366 2393-2429;
    Neutral_SR 97-130 1177-1227 1271-1292; Neutral_TR1 261-297 1491-1533 1800-1833 2752-2797; Rushed_FR 12-57 863-954;
    Rushed_TR1 324-363 481-535 674-739 1053-1146 1262-1298 1365-1433
    """, GUARD: """
    78_26 5-45; 78_27 26-62; 78_31 93-132; BentKnees_BR 42-84; BentKnees_SR 807-854 882-932 957-996;
    BentKnees_TR1 138-185 962-1012 1380-1432 2929-2965
    """}
CLIPS = {"idle": ("77_02", .1, 7.7), "stretch": ("42_01", 1.9, 9.3), "hands_hips": ("40_10", 22.6, 27.0), "talk": ("19_08", 1.0, 15.0),
         "listen": ("18_08", 2.0, 9.8), "cheer": ("13_41", .75, 2.75), "sit": ("13_04", 4.6, 8.9),
         # celebrations: these takes were recorded at 60 frames a second, not at the 120 their files say
         "backflip": ("88_01", .2, 2.9, 2), "toprock": ("85_03", 4.25, 8.3, 1), "cossack": ("90_30", 7.6, 19.6, 2)}
# Moves done while the ball is high up. The rate of each take was checked with gravity: a body in the air falls at 9.8 m/s2.
MOVES = {"jump_spin": ("75_09", 2.62, 3.55, 2), "cartwheel": ("90_11", 0, 1.0, 2), "side_flip": ("90_08", 2.38, 3.4, 1.55), "tornado_kick": ("90_06", 3.08, 4.2, 1),
         "butterfly": ("87_01", 1.5, 2.95, 1), "b_twist": ("85_02", 4.0, 5.7, 1), "high_backflip": ("88_01", .5, 1.85, 2), "handspring": ("90_14", 4.72, 6.3, 1.3),
         "pirouette": ("88_10", 4.15, 5.3, 2), "l_kick": ("85_14", 10.12, 11.3, 1), "roll": ("90_34", 1.95, 3.5, .8), "split_leap": ("05_08", 2.3, 3.2, 1)}
CLIPS |= {"balance": ("49_18", 2.0, 8.0)} | MOVES
# Two takes in one: slipping backwards with one leg kicked up over the head, and rocking up from the back on to the feet.
# While the body is off the floor it goes slower and higher than the actor did, so that it falls like a body again: seconds of the take -> of the clip.
BICYCLE = {"kick": ("90_17", [2.72, 3.03, 3.52, 3.62], [0, .31, .97, 1.09]), "jump": (.33, .33, .97), "up": ("90_34", 3.34, 4.45), "over": .24, "contact": 3.22}


def bicycle(cmu):
    """The overhead kick, see kick(). The back stays to the goal until it is down."""
    name, take, clip = BICYCLE["kick"]
    high, off, on = BICYCLE["jump"]
    parts = []
    for file in (name, BICYCLE["up"][0]):
        rot, hips = load(f"{cmu}/{file}.bvh")
        parts.append((rot, hips - [0, floor_height(soles(rot, hips)[..., 1].min((1, 2))), 0]))
    rot, hips = parts[0]
    t = np.arange(int(clip[-1] * FPS)) / FPS
    rot, hips = sample(rot, hips, np.interp(t, clip, take) * FPS)
    u = np.clip((t - off) / (on - off), 0, 1)
    hips[:, 1] += 4 * high * u * (1 - u)
    a, b = (int(x * FPS) for x in BICYCLE["up"][1:])
    rot2, hips2 = parts[1][0][a:b].copy(), parts[1][1][a:b].copy()
    # the same way round, and lying where the fall has ended
    head = lambda r, h: (fk(r, h)[:, rig.INDEX["Head"]] - h)[0, [0, 2]]
    n = int(BICYCLE["over"] * FPS)
    v, w = head(rot[-n:], hips[-n:]), head(rot2, hips2)
    turn = np.arctan2(v[0], v[1]) - np.arctan2(w[0], w[1])
    c, s_ = np.cos(turn), np.sin(turn)
    m = np.array([[c, 0, s_], [0, 1, 0], [-s_, 0, c]])
    rot2, hips2 = m @ rot2, (hips2 - hips2[0] * [1, 0, 1]) @ m.T
    hips2 += hips[-n] * [1, 0, 1]
    k = np.arange(1, n + 1)[:, None] / (n + 1)
    k = k * k * (3 - 2 * k)
    rot = np.concatenate([rot[:-n], ortho(rot[-n:] * (1 - k[..., None, None]) + rot2[:n] * k[..., None, None]), rot2[n:]])
    hips = np.concatenate([hips[:-n], hips[-n:] * (1 - k) + hips2[:n] * k, hips2[n:]])
    # the actor bounces up from a mat; here the seat stays down until the feet take over
    low = np.minimum(hips[:, 1] - .10, soles(rot, hips)[..., 1].min((1, 2)))
    down = np.arange(len(low)) > on * FPS
    hips[:, 1] -= np.convolve(np.pad(np.where(down, low, 0), 3, mode="edge"), np.ones(7) / 7, "valid")
    flip = np.diag([-1.0, 1, 1])
    rot, hips = (flip @ rot @ flip)[:, MIRROR], hips * [-1, 1, 1]
    a, b = np.arctan2(rot[[0, -1], 0, 0, 2], rot[[0, -1], 0, 2, 2])
    yaw = a + ((b - a + np.pi) % (2 * np.pi) - np.pi) * np.clip((np.arange(len(rot)) - 1.0 * FPS) / (len(rot) - 1.0 * FPS), 0, 1)
    return rot, hips, round(float(np.interp(BICYCLE["contact"], take, clip)) * FPS), yaw


# a full-power kick at a ball: seconds in the take, when the laces are where they hit each ball
KICK = {"take": "74_04", "start": .86, "end": 1.95, "half_volley": 1.28, "volley": 1.335, "side_volley": 1.325}
# a side volley is that kick with the body tipped over the standing leg and the hip opened: degrees around the way of the ball
TIP = {"Hips": 38, "Spine": 42, "Chest": 46, "UpperChest": 50, "Neck": 36, "Head": 26, "LeftUpperLeg": 62, "LeftLowerLeg": 65, "LeftFoot": 68, "LeftToes": 68}
OPEN = (42, -28)  # and it starts turned away from the goal and ends turned past it


def kick(cmu, name):
    """Rotations and hips of a kick with the left leg, the frame it hits the ball in and which way the body faces: the ball's way at that moment."""
    rot, hips = load(f"{cmu}/{KICK['take']}.bvh")
    hips = hips - [0, floor_height(soles(rot, hips)[..., 1].min((1, 2))), 0]
    flip = np.diag([-1.0, 1, 1])
    rot, hips = (flip @ rot @ flip)[:, MIRROR], hips * [-1, 1, 1]
    hit = round((KICK[name] - KICK["start"]) * FPS)
    t = KICK[name] + (np.arange(round((KICK["end"] - KICK["start"]) * FPS)) - hit) / FPS
    rot, hips = sample(rot, hips, t * FPS)
    foot, stand = FEET
    ankle = fk(rot, hips)[:, foot]
    way = ankle[hit + 1] - ankle[hit - 1]
    goal = np.arctan2(way[0], way[2])
    if name == "side_volley":
        about = lambda axis, deg: ortho(np.eye(3) + np.sin(np.radians(deg))[:, None, None] * skew(axis) + (1 - np.cos(np.radians(deg)))[:, None, None] * skew(axis) @ skew(axis))
        smooth = lambda a, b: (lambda u: u * u * (3 - 2 * u))(np.clip((t - a) / (b - a), 0, 1))
        over = smooth(1.02, 1.27) * (1 - smooth(1.40, 1.68))
        pivot = fk(rot, hips)[np.searchsorted(t, 1.30), stand]
        turn = about([0, 1.0, 0], OPEN[0] * (1 - smooth(1.06, 1.33)) + OPEN[1] * smooth(1.33, 1.62))
        rot = turn[:, None] @ rot
        hips = np.einsum("fij,fj->fi", turn, hips - pivot * [1, 0, 1]) + pivot * [1, 0, 1]
        pos = fk(rot, hips)
        axis = np.array([np.sin(goal), 0, np.cos(goal)])  # a left foot kicks: over to the right
        hips = pos[:, stand] + np.einsum("fij,fj->fi", about(axis, 15 * over), hips - pos[:, stand])
        for bone in range(N):
            if bone not in (rig.INDEX["RightUpperLeg"], rig.INDEX["RightLowerLeg"], stand, TOES[1]):
                deg = TIP.get(rig.NAMES[bone], TIP["UpperChest"])
                rot[:, bone] = about(axis, deg * over) @ rot[:, bone]
        up, low = rig.INDEX["RightUpperLeg"], rig.INDEX["RightLowerLeg"]
        old, new = pos, fk(rot, hips)
        a, b = np.linalg.norm(old[0, low] - old[0, up]), np.linalg.norm(old[0, stand] - old[0, low])
        for f in range(len(rot)):  # the standing leg keeps its foot where it was
            hip, end = new[f, up], old[f, stand]
            if np.linalg.norm(end - hip) > (a + b) * .995:
                drop = np.linalg.norm(end - hip) - (a + b) * .995
                hips[f, 1] -= drop
                hip = hip - [0, drop, 0]
            d = end - hip
            u = d / np.linalg.norm(d)
            along = (a * a - b * b + d @ d) / (2 * np.linalg.norm(d))
            bow = old[f, low] - old[f, up]
            bow = bow - u * (bow @ u)
            knee = hip + u * along + bow / np.linalg.norm(bow) * np.sqrt(max(a * a - along * along, 0))
            for bone, was, now in ((up, old[f, low] - old[f, up], knee - hip), (low, old[f, stand] - old[f, low], end - knee)):
                rot[f, bone] = align(was, now) @ rot[f, bone]
        way = fk(rot, hips)[[hit - 1, hit + 1], foot]
        goal = np.arctan2(*(way[1] - way[0])[[0, 2]])
    face = np.unwrap(np.arctan2(rot[:, 0, 0, 2], rot[:, 0, 2, 2]))
    k = np.arange(len(rot))
    ease = lambda u: u * u * (3 - 2 * u)
    near = lambda x: goal + (x - goal + np.pi) % (2 * np.pi) - np.pi
    yaw = near(face[0]) + (goal - near(face[0])) * ease(np.clip(k / hit, 0, 1)) + (near(face[-1]) - goal) * ease(np.clip((k - hit) / (len(k) - 1 - hit), 0, 1))
    return rot, hips, hit, yaw


def skew(v):
    return np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])


def sample(rot, hips, at):
    """At fractions of frames."""
    i = np.clip(at.astype(int), 0, len(rot) - 2)
    k = (at - i)[:, None]
    return ortho(rot[i] * (1 - k[..., None, None]) + rot[i + 1] * k[..., None, None]), hips[i] * (1 - k) + hips[i + 1] * k


SHOTS = {"bicycle_kick": bicycle} | {n: lambda cmu, n=n: kick(cmu, n) for n in ("volley", "half_volley", "side_volley")}


def build(cmu, xsens, out):
    cuts = {r[0]: r for r in csv.reader(open(f"{xsens}/Frame_Cuts.csv"))}
    takes = []
    for use, text in TAKES.items():
        for name, *parts in (t.split() for t in text.split(";")):
            file, t0 = f"{cmu}/{name}.bvh", 0.0
            if not name[0].isdigit():
                style, move = name.split("_")
                file, t0 = f"{xsens}/{name}.bvh", int(cuts[style][cuts["STYLE_NAME"].index(move + "_START")]) / 60
            takes.append((name, file, t0, 1e9, 1, use, [tuple(map(int, p.split("-"))) for p in parts]))
    takes += [(n, None, 0, 0, 1, 0, None) for n in SHOTS] + [(n, f"{cmu}/{f}.bvh", a, b, pace[0] if pace else 1, ANY if n == "idle" else 0, None) for n, (f, a, b, *pace) in CLIPS.items()]
    cols = {k: [] for k in ("quat", "hips", "speed", "contact", "phase", "rate", "feat", "use", "left")}
    names, first, total = [], [], 0
    for name, path, t0, t1, pace, use, parts in takes:
        rot, hips, hit, face = SHOTS[name](cmu) if path is None else (*load(path, t0, t1, pace), 0, None)
        sole = soles(rot, hips)
        low = 0.0 if hit else floor_height((soles(*load(path, pace=pace)) if name in MOVES else sole)[..., 1].min((1, 2)))
        sole[..., 1] -= low
        hips = hips - [0, low, 0]
        at, yaw = root_path(rot, hips, name == "backflip")
        yaw = yaw if face is None else face
        if name in MOVES:  # upside down there is no way it faces: turns evenly from the first to the last frame
            a, b = np.arctan2(rot[[0, -1], 0, 0, 2], rot[[0, -1], 0, 2, 2])
            yaw = a + ((b - a + np.pi) % (2 * np.pi) - np.pi) * np.linspace(0, 1, len(rot))
        c, s_ = np.cos(-yaw), np.sin(-yaw)
        facing = np.zeros((len(yaw), 3, 3))
        facing[:, 0, 0], facing[:, 0, 2], facing[:, 1, 1], facing[:, 2, 0], facing[:, 2, 2] = c, s_, 1, -s_, c
        glob = np.einsum("fij,fbjk,bkl->fbil", facing, rot, rig.REST)
        local = np.stack([glob[:, i] if rig.PARENT[i] < 0 else glob[:, rig.PARENT[i]].swapaxes(-1, -2) @ glob[:, i] for i in range(N)], 1)
        q = to_quat(local)
        for f in range(1, len(q)):
            q[f] *= np.where((q[f] * q[f - 1]).sum(-1, keepdims=True) < 0, -1, 1)
        flat = turned(hips[:, [0, 2]] - at, yaw)
        v = turned(np.gradient(at, axis=0) * FPS, yaw)
        if hit:  # where the ball is when the laces meet it, for the trick library
            foot = rig.INDEX["LeftFoot"]
            ball = fk(rot, hips)[hit, foot] + rot[hit, foot] @ np.array([0, .10, .105]) - [at[hit, 0], 0, at[hit, 1]]
            side, ahead = turned(ball[[0, 2]], yaw[hit])
            print(f"{name}: contact {hit / FPS:.2f} s into the clip, ball at ({side:.2f}, {ball[1]:.2f}, {ahead:.2f}), {len(rot) / FPS:.2f} s long")
        phase, rate = stride(sole)
        n = len(yaw)
        new = {}
        new["quat"] = q
        new["hips"] = np.stack([flat[:, 0], hips[:, 1], flat[:, 1]], 1)
        new["speed"] = np.stack([v[:, 0], v[:, 1], np.gradient(yaw) * FPS], 1)
        new["contact"] = contacts(sole) @ [1, 2]
        new["phase"] = phase
        new["rate"] = rate
        new["feat"] = features(rot, hips, sole, at, yaw)
        going = np.hypot(v[:, 0], v[:, 1]) + np.abs(new["speed"][:, 2]) * .2
        soon = np.array([going[k:k + int(HORIZON[-1] * FPS)].max() for k in range(n)])
        new["use"] = np.where((soon > .15) | (path is None) | (name in CLIPS) | name.endswith("_ID"), use, 0)  # standing around belongs to the idle take
        for a, b in parts or [(0, n)]:
            b = min(b, n)
            for k in new:
                cols[k].append(new[k][a:b])
            cols["left"].append(np.arange(b - a)[::-1])
            names.append(name)
            first.append(total)
            total += b - a
    d = {k: np.concatenate(v) for k, v in cols.items()}
    feat = d["feat"]
    scale, i = np.empty(feat.shape[1]), 0
    seen = feat[d["use"] > 0]
    for _g, k, w in GROUPS:  # one spread per group, so that x and z of the same thing weigh the same
        scale[i:i + k] = w / seen[:, i:i + k].std(0).mean()
        i += k
    d["feat"] = feat * scale
    d["mirror"] = flip(feat) * scale
    search = np.concatenate([d["feat"], d["mirror"]]).astype("<f4")
    with open(out, "wb") as f:  # read by tools/build_motion.gd
        clips = {n: [first[names.index(n)], int(d["left"][first[names.index(n)]]) + 1] for n in [*CLIPS, *SHOTS]}
        head = json.dumps({"frames": total, "width": search.shape[1], "horizon": HORIZON, "clips": clips, "flip": [int(x) for x in MIRROR], "bones": rig.NAMES}).encode()
        f.write(np.array([len(head)], "<i4").tobytes() + head)
        for a, kind in ((d["quat"], "<f4"), (d["hips"], "<f4"), (d["speed"], "<f4"), (d["phase"], "<f4"), (d["rate"], "<f4"), (scale, "<f4"), (search, "<f4"),
                        (d["left"], "<i4"), (d["contact"], "u1"), (d["use"], "u1")):
            f.write(np.ascontiguousarray(a, kind).tobytes())
    print(f"{len(names)} takes, {total} frames, {total / FPS:.0f} s; standing {(d['contact'] > 0).mean():.2f} of the time")
    return d


if __name__ == "__main__" and sys.argv[-1] != "stats":
    build(*sys.argv[1:4])
elif __name__ == "__main__":
    for p in sys.argv[1:-1]:
        rot, hips = load(p)
        at, yaw = root_path(rot, hips)
        v = np.gradient(at, axis=0) * FPS
        s = np.linalg.norm(v, axis=1)
        a = np.linalg.norm(np.gradient(blur(v, 2), axis=0), axis=1) * FPS
        w = np.abs(np.gradient(yaw)) * FPS
        low = soles(rot, hips)[..., 1].min((1, 2))
        print(f"{Path(p).stem:20s}{len(rot) / FPS:6.1f}s  start {s[1]:4.1f} min {s.min():4.1f} med {np.median(s):4.1f} max {s.max():4.1f} end {s[-2]:4.1f}  acc {a.max():4.1f}  turn {np.degrees(np.ptp(yaw)):4.0f} deg max {w.max():4.1f}/s  floor {np.percentile(low, 2):+.2f} {np.percentile(low, 90):+.2f}")
