"""The Boss: a chubby, stylized goat demon with ram horns, bat wings, long
claws, hooves, a spade tail, a toothy maw and glowing eyes.
Output: assets/models/boss.glb (animations: idle, walk, attack)."""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib  # noqa: E402
from lib import blob, both, cylinder, ellipsoid, tube, tri_sheet, mat  # noqa: E402

lib.reset()

SKIN = mat("DemonSkin", (0.26, 0.055, 0.045), 0.65)
BELLY = mat("DemonBelly", (0.34, 0.12, 0.085), 0.8)
FUR = mat("DemonFur", (0.085, 0.065, 0.06), 0.95)
BONE = mat("Bone", (0.78, 0.68, 0.52), 0.55)
HORN = mat("Horn", (0.24, 0.18, 0.14), 0.5)
HOOF = mat("Hoof", (0.06, 0.05, 0.05), 0.35)
EYE = mat("EyeGlow", (1.0, 0.6, 0.15), 0.3, emit=(1.0, 0.3, 0.02), emit_strength=3.0)
MOUTH = mat("Maw", (0.3, 0.02, 0.02), 0.5, emit=(0.8, 0.08, 0.02), emit_strength=1.5)
WING = mat("WingMembrane", (0.12, 0.03, 0.03), 0.6)
GOLD = mat("Gold", (0.85, 0.6, 0.2), 0.3, metal=1.0)

BONES = [
    ("root", (0, 0, 0), (0, 0, 0.6), None),
    ("hips", (0, 0.1, 1.5), (0, 0.0, 2.1), "root"),
    ("chest", (0, 0.0, 2.1), (0, -0.25, 3.0), "hips"),
    ("head", (0, -0.4, 3.1), (0, -1.05, 3.35), "chest"),
    ("jaw", (0, -0.6, 3.02), (0, -1.15, 2.88), "head"),
    ("tail1", (0, 0.7, 1.5), (0, 1.3, 1.1), "hips"),
    ("tail2", (0, 1.3, 1.1), (0.1, 1.9, 0.8), "tail1"),
    ("tail3", (0.1, 1.9, 0.8), (0.35, 2.45, 0.95), "tail2"),
]
for s, x in (("_L", 1), ("_R", -1)):
    BONES += [
        ("upperarm" + s, (1.15 * x, -0.15, 2.75), (1.6 * x, -0.35, 1.95), "chest"),
        ("forearm" + s, (1.6 * x, -0.35, 1.95), (1.72 * x, -0.85, 1.3), "upperarm" + s),
        ("hand" + s, (1.72 * x, -0.85, 1.3), (1.78 * x, -1.1, 0.9), "forearm" + s),
        ("thigh" + s, (0.62 * x, 0.0, 1.45), (0.78 * x, -0.45, 0.85), "hips"),
        ("shin" + s, (0.78 * x, -0.45, 0.85), (0.78 * x, 0.08, 0.35), "thigh" + s),
        ("foot" + s, (0.78 * x, 0.08, 0.35), (0.78 * x, -0.1, 0.0), "shin" + s),
        ("wing" + s, (0.55 * x, 0.55, 2.8), (1.35 * x, 1.0, 3.45), "chest"),
        ("wingtip" + s, (1.35 * x, 1.0, 3.45), (2.7 * x, 1.25, 3.7), "wing" + s),
    ]
arm = lib.armature("BossRig", BONES)

# ---------------------------------------------------------------- body
blob("Torso", [
    ("ell", (0, -0.22, 1.95), (1.0, 0.95, 1.0), 1.0),   # big round belly
    ("ell", (0, -0.05, 2.62), (1.35, 0.9, 0.8), 1.0),   # chest
    ("ball", (1.1, -0.08, 2.8), 0.62),                  # shoulders
    ("ball", (-1.1, -0.08, 2.8), 0.62),
    ("ball", (0, 0.18, 1.5), 0.8),                      # hips
    ("cap", (0, -0.1, 2.9), (0, -0.45, 3.15), 0.42),    # neck
    ("ball", (0, 0.35, 2.85), 0.6),                     # hunched back
], SKIN, bones=["hips", "chest", "head"], resolution=0.07, faces=2200)

ellipsoid("BellyPlate", (0, -0.5, 1.88), (0.78, 0.72, 0.82), BELLY, ["hips", "chest"], segs=14, rings=10)
# Shaggy fur loincloth around the hips.
rnd = random.Random(11)
loin = []
for i in range(16):
    ang = 2 * math.pi * i / 16
    loin.append(("ball", (math.cos(ang) * 0.95, 0.05 + math.sin(ang) * 0.85, 1.35 + rnd.uniform(-0.1, 0.1)),
                 rnd.uniform(0.28, 0.38)))
blob("Loincloth", loin, FUR, bones=["hips"], resolution=0.06, faces=900)
for i in range(10):
    ang = math.pi * (1.1 + 0.8 * i / 9)
    cx, cy = math.cos(ang) * 0.95, 0.05 + math.sin(ang) * 0.95
    tube("LoinTuft%d" % i, [(cx, cy, 1.3), (cx * 1.05, cy * 1.05, 1.0), (cx * 1.08, cy * 1.1, 0.82)],
         [0.16, 0.1, 0.0], FUR, ["hips"], sides=5, flat=0.5)
ellipsoid("BeltSkull", (0, -1.05, 1.42), (0.17, 0.12, 0.17), BONE, ["hips"], segs=10, rings=8)
for side in (1, -1):
    ellipsoid("BeltSkullEye%d" % side, (0.065 * side, -1.15, 1.45), (0.045, 0.03, 0.045), HOOF, ["hips"],
              segs=8, rings=6)


def arm_part(x, s):
    blob("Arm" + s, [
        ("ball", (1.05 * x, -0.12, 2.75), 0.42),
        ("cap", (1.15 * x, -0.15, 2.75), (1.6 * x, -0.35, 1.95), 0.42),
        ("cap", (1.6 * x, -0.35, 1.95), (1.72 * x, -0.85, 1.3), 0.4),
        ("ball", (1.68 * x, -0.6, 1.62), 0.47),
        ("ell", (1.74 * x, -0.98, 1.18), (1.15, 1.2, 0.85), 0.36),
    ], SKIN, bones=["upperarm" + s, "forearm" + s, "hand" + s], resolution=0.06, faces=900)
    for i in range(3):
        tube("ShoulderSpike%d%s" % (i, s), [(1.15 * x + 0.12 * i * x, 0.05 + 0.1 * i, 3.15 - 0.12 * i),
                                           (1.35 * x + 0.2 * i * x, 0.15 + 0.1 * i, 3.7 - 0.12 * i)],
             [0.12, 0.0], HORN, ["upperarm" + s, "chest"], sides=6)
    # Spikes on the forearm.
    for i, (dx, dz) in enumerate(((0.0, 0.0), (0.12, -0.18), (-0.12, -0.12))):
        tube("ElbowSpike%d%s" % (i, s), [(1.62 * x + dx * x, -0.2, 1.95 + dz), (1.85 * x + dx * x, 0.25, 2.05 + dz)],
             [0.08, 0.0], HORN, ["forearm" + s], sides=6)
    # Four long curved claws.
    for i, sp in enumerate((-0.18, -0.06, 0.06, 0.18)):
        base = (1.74 * x + sp * x, -1.15, 1.13 - abs(sp) * 0.3)
        pts = [base,
               (base[0] + sp * 0.6 * x, base[1] - 0.25, base[2] - 0.15),
               (base[0] + sp * 0.9 * x, base[1] - 0.38, base[2] - 0.45),
               (base[0] + sp * 1.0 * x, base[1] - 0.3, base[2] - 0.72)]
        tube("Claw%d%s" % (i, s), pts, [0.075, 0.06, 0.04, 0.0], BONE, ["hand" + s], sides=6)
    # Thumb claw.
    tube("Thumb" + s, [(1.5 * x, -1.0, 1.2), (1.38 * x, -1.3, 1.05), (1.35 * x, -1.38, 0.8)],
         [0.07, 0.05, 0.0], BONE, ["hand" + s], sides=6)


def leg_part(x, s):
    blob("Leg" + s, [
        ("ball", (0.62 * x, 0.0, 1.45), 0.5),
        ("cap", (0.62 * x, 0.0, 1.45), (0.78 * x, -0.45, 0.85), 0.42),
        ("cap", (0.78 * x, -0.45, 0.85), (0.78 * x, 0.08, 0.38), 0.24),
        ("cap", (0.78 * x, 0.08, 0.38), (0.78 * x, -0.05, 0.12), 0.2),
    ], SKIN, bones=["thigh" + s, "shin" + s, "foot" + s], resolution=0.06, faces=700)
    # Shaggy goat fur "trousers": a lumpy fur blob plus hanging tufts.
    rnd = random.Random(7 if x > 0 else 8)
    balls = []
    for t in [i / 9 for i in range(10)]:
        if t < 0.55:
            a, b = (0.62 * x, 0.0, 1.45), (0.78 * x, -0.45, 0.85)
            tt, r = t / 0.55, 0.42
        else:
            a, b = (0.78 * x, -0.45, 0.85), (0.78 * x, 0.08, 0.38)
            tt, r = (t - 0.55) / 0.45, 0.3
        c = [pa + (pb - pa) * tt for pa, pb in zip(a, b)]
        for k in range(3):
            ang = rnd.uniform(0, 2 * math.pi)
            off = (math.cos(ang) * r * 0.75, math.sin(ang) * r * 0.75, rnd.uniform(-0.08, 0.08))
            balls.append(("ball", tuple(ci + oi for ci, oi in zip(c, off)), r * rnd.uniform(0.55, 0.75)))
    blob("LegFur" + s, balls, FUR, bones=["thigh" + s, "shin" + s], resolution=0.06, faces=900)
    for i in range(7):
        ang = 2 * math.pi * i / 7
        ox, oy = math.cos(ang) * 0.3, math.sin(ang) * 0.3
        tube("Tuft%d%s" % (i, s), [(0.78 * x + ox, 0.08 + oy, 0.5), (0.78 * x + ox * 1.3, 0.08 + oy * 1.3, 0.3),
                                   (0.78 * x + ox * 1.25, 0.08 + oy * 1.25, 0.18)],
             [0.12, 0.08, 0.0], FUR, ["shin" + s], sides=5, flat=0.5)
    # Cloven hoof.
    for k in (-1, 1):
        cylinder("Hoof%d%s" % (k, s), (0.78 * x + k * 0.1, -0.1, 0.1), 0.13, 0.17, 0.2, HOOF,
                 ["foot" + s], segs=8, rot=(0.25, 0, 0))


both(lambda x, s: arm_part(x, s))
both(lambda x, s: leg_part(x, s))

# ---------------------------------------------------------------- head
blob("Skull", [
    ("ell", (0, -0.62, 3.32), (0.46, 0.52, 0.44), 1.0),
    ("ell", (0, -1.08, 3.17), (0.2, 0.42, 0.15), 1.0),    # long flat goat snout
    ("ell", (0, -1.38, 3.13), (0.17, 0.12, 0.13), 1.0),   # nose
    ("neg", (0.07, -1.52, 3.15), 0.06),                   # nostrils
    ("neg", (-0.07, -1.52, 3.15), 0.06),
    ("neg", (0.25, -1.0, 3.4), 0.13),                     # eye sockets
    ("neg", (-0.25, -1.0, 3.4), 0.13),
], BONE, bones=["head"], resolution=0.035, faces=1400)
cylinder("SkullBack", (0, -0.35, 3.3), 0.4, 0.3, 0.4, SKIN, ["head"], segs=12, rot=(1.4, 0, 0))
blob("Jaw", [
    ("cap", (0, -0.68, 2.98), (0, -1.28, 2.9), 0.13),
    ("ball", (0.12, -0.7, 3.03), 0.13),
    ("ball", (-0.12, -0.7, 3.03), 0.13),
], BONE, bones=["jaw"], resolution=0.03, faces=500)
ellipsoid("MawGlow", (0, -1.0, 3.0), (0.15, 0.38, 0.08), MOUTH, ["head"], segs=10, rings=6)
# Goatee.
tube("Beard", [(0, -1.0, 2.9), (0, -0.95, 2.6), (0, -0.85, 2.35)], [0.13, 0.09, 0.0], FUR, ["jaw"], sides=6)
for side in (1, -1):
    ellipsoid("Socket%d" % side, (0.25 * side, -0.98, 3.4), (0.13, 0.08, 0.1), HOOF, ["head"], segs=10, rings=6)
    ellipsoid("Eye%d" % side, (0.25 * side, -1.04, 3.39), (0.07, 0.05, 0.045), EYE, ["head"], segs=10, rings=6)
    # Angry brow ridge slanting down towards the snout.
    tube("Brow%d" % side, [(0.42 * side, -0.88, 3.58), (0.25 * side, -1.02, 3.5), (0.08 * side, -1.1, 3.4)],
         [0.08, 0.075, 0.05], BONE, ["head"], sides=6)
    # Upper fangs and lower teeth.
    for i, (y, ln) in enumerate(((-1.38, 0.16), (-1.25, 0.3), (-1.12, 0.18), (-0.99, 0.2), (-0.88, 0.14))):
        xx = 0.1 + 0.03 * i
        tube("FangU%d_%d" % (i, side), [(xx * side, y, 3.07), (xx * side, y - 0.03, 3.0 - ln)],
             [0.04, 0.0], BONE, ["head"], sides=5)
        tube("FangL%d_%d" % (i, side), [(xx * 0.9 * side, y + 0.06, 2.93), (xx * 0.9 * side, y + 0.03, 2.95 + ln * 0.8)],
             [0.035, 0.0], BONE, ["jaw"], sides=5)
    # Drooping goat ears.
    tube("Ear%d" % side, [(0.38 * side, -0.55, 3.42), (0.62 * side, -0.62, 3.36), (0.78 * side, -0.7, 3.22)],
         [0.1, 0.09, 0.0], SKIN, ["head"], sides=6, flat=0.35)
    # Big curled ram horns with ridges.
    pts = lib.spiral_points((0.3 * side, -0.62, 3.62), out_dir=0.5, turns=1.1, r0=0.42, r1=0.14,
                            steps=26, side=side, tilt=0.25, splay=0.35)
    radii = [0.18 * (1 - 0.8 * t) * (1 + 0.1 * math.sin(t * 60)) for t in [i / 26 for i in range(27)]]
    radii[-1] = 0.0
    tube("RamHorn%d" % side, pts, radii, HORN, ["head"], sides=9)
    # Second pair: short spikes pointing up.
    tube("SpikeHorn%d" % side, [(0.13 * side, -0.78, 3.62), (0.22 * side, -0.7, 3.95), (0.3 * side, -0.5, 4.2)],
         [0.08, 0.05, 0.0], HORN, ["head"], sides=7)

# Make the head bigger and more menacing (Hades-like proportions).
HEAD_PARTS = [o for o in lib.bpy.context.scene.objects if o.type == "MESH" and
              any(b in ("head", "jaw") for b in o.get("bones", [])) and o.name != "Torso"]
for o in HEAD_PARTS:
    lib.scale_about(o, (0, -0.45, 3.15), 1.35)

# ---------------------------------------------------------------- mane + spine
rnd = random.Random(3)
mane = []
for i in range(22):
    a = rnd.uniform(-0.15, 1.15) * math.pi
    r = rnd.uniform(0.55, 0.8)
    mane.append(("ball", (math.cos(a) * r, 0.05 + math.sin(a) * r * 0.75, rnd.uniform(2.75, 3.25)),
                 rnd.uniform(0.22, 0.32)))
blob("Mane", mane, FUR, bones=["chest"], resolution=0.06, faces=900)
for i in range(9):
    a = math.pi * (0.05 + 0.9 * i / 8)
    cx, cy = math.cos(a) * 0.7, math.sin(a) * 0.55 + 0.1
    tube("ManeTuft%d" % i, [(cx, cy, 3.1), (cx * 1.45, cy * 1.5 + 0.15, 3.35), (cx * 1.7, cy * 1.8 + 0.35, 3.3)],
         [0.16, 0.08, 0.0], FUR, ["chest"], sides=5, flat=0.5)
for i in range(6):
    t = i / 5
    p0 = (0, 0.55 + 0.25 * t, 3.0 - 1.2 * t)
    tube("SpineSpike%d" % i, [p0, (0, p0[1] + 0.35 - 0.1 * t, p0[2] + 0.18)],
         [0.1 - 0.04 * t, 0.0], HORN, ["chest", "hips"], sides=6)

# ---------------------------------------------------------------- tail
tail_pts = [(0, 0.7, 1.5), (0, 1.05, 1.25), (0, 1.35, 1.08), (0.05, 1.7, 0.9), (0.12, 1.95, 0.8),
            (0.25, 2.25, 0.85), (0.36, 2.48, 0.97)]
tube("Tail", tail_pts, [0.2, 0.16, 0.13, 0.1, 0.08, 0.06, 0.05], SKIN, ["tail1", "tail2", "tail3"], sides=8)
tube("TailSpade", [(0.33, 2.42, 0.94), (0.45, 2.62, 1.06), (0.56, 2.85, 1.17)], [0.06, 0.24, 0.0],
     HORN, ["tail3"], sides=4, flat=0.25)


# ---------------------------------------------------------------- wings
def wing(x, s):
    root = (0.55 * x, 0.55, 2.8)
    elbow = (1.35 * x, 1.0, 3.45)
    tips = [(2.9 * x, 1.3, 4.05), (3.1 * x, 1.45, 3.0), (2.6 * x, 1.4, 2.05), (1.8 * x, 1.15, 1.75)]
    body_pt = (0.7 * x, 0.75, 2.2)
    bones = ["wing" + s, "wingtip" + s]
    tube("WingArm" + s, [root, elbow], [0.13, 0.09], SKIN, bones, sides=7)
    for i, tip in enumerate(tips):
        mid = tuple(e + (t - e) * 0.5 for e, t in zip(elbow, tip))
        mid = (mid[0], mid[1] + 0.06, mid[2] + 0.05)
        tube("WingFinger%d%s" % (i, s), [elbow, mid, tip], [0.075, 0.05, 0.0], SKIN, bones, sides=6)
    tube("WingThumb" + s, [elbow, (elbow[0] + 0.05 * x, elbow[1] - 0.15, elbow[2] + 0.35)],
         [0.07, 0.0], BONE, bones, sides=6)
    tris = []
    for a, b in zip(tips, tips[1:]):
        scallop = tuple(e + ((p + q) / 2 - e) * 0.72 for e, p, q in zip(elbow, a, b))
        tris += [(elbow, a, scallop), (elbow, scallop, b)]
    last_scallop = tuple(e + ((p + q) / 2 - e) * 0.8 for e, p, q in zip(elbow, tips[-1], body_pt))
    tris += [(elbow, tips[-1], last_scallop), (elbow, last_scallop, body_pt), (root, elbow, body_pt)]
    tri_sheet("WingSkin" + s, tris, WING, bones, thickness=0.035)


both(lambda x, s: wing(x, s))

# ---------------------------------------------------------------- finish
(body,) = lib.skin_and_join(arm, "BossBody")
lib.shade(body, 42)

# ---------------------------------------------------------------- animation
def sym(name_l, rot_l, mirror_axes=("y", "z")):
    """Returns pose dict entries for _L and the mirrored _R."""
    rot_r = [(ax, -ang if ax in mirror_axes else ang) for ax, ang in rot_l]
    return {name_l + "_L": {"r": rot_l}, name_l + "_R": {"r": rot_r}}


def pose(*parts, **bones):
    out = {}
    for p in parts:
        out.update(p)
    for k, v in bones.items():
        out[k] = v
    return out


ALL = [b[0] for b in BONES]

# Idle: slow heavy breathing, wings and tail sway, head looks around.
idle = {}
for f in (0, 30, 60):
    k = 0.0 if f != 30 else 1.0
    idle[f] = pose(
        sym("wing", [("y", -0.12 * k), ("z", 0.1 * k)]),
        sym("wingtip", [("y", -0.15 * k)]),
        sym("upperarm", [("x", -0.08 * k), ("y", 0.05 * k)]),
        sym("forearm", [("x", -0.1 * k)]),
        root={"t": (0, 0, -0.05 * k)},
        chest={"r": [("x", -0.05 * k)]},
        head={"r": [("x", 0.06 * k), ("z", 0.1 * (k - 0.5))]},
        jaw={"r": [("x", 0.22 + 0.1 * k)]},
        tail1={"r": [("z", 0.25 * (k - 0.5))]},
        tail2={"r": [("z", 0.3 * (k - 0.5))]},
        tail3={"r": [("z", 0.4 * (k - 0.5)), ("x", 0.2 * k)]},
    )
lib.animate(arm, "idle", idle, ALL)

# Walk: heavy stomping waddle (one cycle = 1 second).
walk = {}
for f in (0, 8, 15, 23, 30):
    ph = (f / 30.0) * 2 * math.pi
    sw = math.cos(ph)              # leg swing
    lift = max(0.0, math.sin(ph))  # left leg lifting
    lift_r = max(0.0, -math.sin(ph))
    bob = abs(math.sin(ph))
    walk[f] = pose(
        sym("wing", [("y", -0.15), ("z", 0.08 * sw)]),
        root={"t": (0.08 * sw, 0, -0.1 * (1 - bob))},
        hips={"r": [("y", 0.08 * sw), ("z", 0.1 * sw)]},
        chest={"r": [("x", 0.12), ("z", -0.15 * sw)]},
        head={"r": [("z", 0.1 * sw), ("x", -0.08)]},
        jaw={"r": [("x", 0.25 + 0.08 * bob)]},
        thigh_L={"r": [("x", -0.45 * sw - 0.25 * lift)]},
        shin_L={"r": [("x", 0.5 * lift)]},
        foot_L={"r": [("x", -0.25 * lift)]},
        thigh_R={"r": [("x", 0.45 * sw - 0.25 * lift_r)]},
        shin_R={"r": [("x", 0.5 * lift_r)]},
        foot_R={"r": [("x", -0.25 * lift_r)]},
        upperarm_L={"r": [("x", 0.35 * sw)]},
        upperarm_R={"r": [("x", -0.35 * sw)]},
        forearm_L={"r": [("x", -0.2 - 0.15 * sw)]},
        forearm_R={"r": [("x", -0.2 + 0.15 * sw)]},
        tail1={"r": [("z", -0.3 * sw)]},
        tail2={"r": [("z", -0.3 * sw)]},
        tail3={"r": [("z", -0.35 * sw)]},
    )
lib.animate(arm, "walk", walk, ALL)

# Attack (ground slam): 0-12 wind-up with arms raised and wings flared,
# 15 = impact, then recover. The game scales the speed so the impact lands on time.
up = pose(
    sym("upperarm", [("x", -2.5), ("y", 0.25)]),
    sym("forearm", [("x", -0.5)]),
    sym("wing", [("y", -0.55), ("z", -0.2)]),
    sym("wingtip", [("y", -0.4)]),
    root={"t": (0, 0.1, 0.12)},
    chest={"r": [("x", -0.3)]},
    head={"r": [("x", -0.35)]},
    jaw={"r": [("x", 0.55)]},
    tail1={"r": [("x", -0.3)]},
    tail2={"r": [("x", -0.3)]},
)
down = pose(
    sym("upperarm", [("x", -0.75), ("y", 0.1)]),
    sym("forearm", [("x", -0.2)]),
    sym("wing", [("y", 0.15), ("z", 0.15)]),
    sym("thigh", [("x", -0.25)]),
    sym("shin", [("x", 0.4)]),
    sym("foot", [("x", -0.15)]),
    root={"t": (0, -0.2, -0.12)},
    chest={"r": [("x", 0.4)]},
    head={"r": [("x", 0.15)]},
    jaw={"r": [("x", 0.6)]},
    tail1={"r": [("x", 0.25)]},
)
attack = {0: {}, 6: up, 12: up, 15: down, 21: down, 32: {}}
lib.animate(arm, "attack", attack, ALL)

lib.export("boss")

if lib.arg("preview"):
    out = os.path.join(lib.ROOT, "..", "previews")
    os.makedirs(out, exist_ok=True)
    lib.render_preview(os.path.join(out, "boss_front.png"), target=(0, 0, 2.2), dist=11, height=6.5, angle=-25)
    lib.render_preview(os.path.join(out, "boss_attack.png"), target=(0, 0, 2.2), dist=11, height=5,
                       angle=-60, pose="attack", frame=8)
    lib.render_preview(os.path.join(out, "boss_face.png"), target=(0, -0.9, 3.3), dist=4, height=0.6,
                       angle=-15, pose="idle", frame=0)
