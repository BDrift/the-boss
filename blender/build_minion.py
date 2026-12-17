"""Minion: medium (about 1.7 m) hunched ghoul-demon with long arms and
glowing green poison claws, tusks, swept-back horns and toxic pustules.
Output: assets/models/minion.glb (animations: idle, walk, attack)."""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import anims  # noqa: E402
import lib  # noqa: E402
from lib import blob, both, ellipsoid, mat, tube  # noqa: E402

lib.reset()

SKIN = mat("MinionSkin", (0.26, 0.17, 0.3), 0.6)
DARK = mat("MinionDark", (0.06, 0.04, 0.07), 0.7)
BONE = mat("MinionBone", (0.72, 0.68, 0.55), 0.5)
HORN = mat("MinionHorn", (0.08, 0.06, 0.06), 0.4)
POISON = mat("Poison", (0.35, 1.0, 0.15), 0.3, emit=(0.3, 1.0, 0.1), emit_strength=4.0)
CLOTH = mat("Rags", (0.12, 0.1, 0.07), 0.95)

BONES = [
    ("root", (0, 0, 0), (0, 0, 0.3), None),
    ("hips", (0, 0.05, 0.85), (0, 0.05, 1.05), "root"),
    ("chest", (0, 0.05, 1.05), (0, -0.15, 1.4), "hips"),
    ("head", (0, -0.2, 1.42), (0, -0.45, 1.55), "chest"),
    ("jaw", (0, -0.25, 1.4), (0, -0.52, 1.33), "head"),
    ("tail1", (0, 0.15, 0.85), (0, 0.4, 0.65), "hips"),
    ("tail2", (0, 0.4, 0.65), (0, 0.65, 0.55), "tail1"),
]
for s, x in (("_L", 1), ("_R", -1)):
    BONES += [
        ("upperarm" + s, (0.28 * x, -0.05, 1.35), (0.4 * x, -0.12, 1.0), "chest"),
        ("forearm" + s, (0.4 * x, -0.12, 1.0), (0.46 * x, -0.32, 0.68), "upperarm" + s),
        ("hand" + s, (0.46 * x, -0.32, 0.68), (0.48 * x, -0.44, 0.5), "forearm" + s),
        ("thigh" + s, (0.14 * x, 0.05, 0.85), (0.2 * x, -0.18, 0.5), "hips"),
        ("shin" + s, (0.2 * x, -0.18, 0.5), (0.2 * x, 0.08, 0.2), "thigh" + s),
        ("foot" + s, (0.2 * x, 0.08, 0.2), (0.2 * x, -0.08, 0.0), "shin" + s),
    ]
arm = lib.armature("MinionRig", BONES)

blob("Torso", [
    ("ell", (0, -0.02, 1.25), (1.35, 0.9, 1.0), 0.2),   # rib cage
    ("ball", (0, 0.1, 1.33), 0.16),                     # hunched back
    ("cap", (0, 0.02, 1.05), (0, 0.04, 0.9), 0.12),     # thin waist
    ("ball", (0, 0.05, 0.86), 0.15),                    # pelvis
    ("ball", (0.24, 0.0, 1.35), 0.1),                   # shoulders
    ("ball", (-0.24, 0.0, 1.35), 0.1),
    ("cap", (0, -0.08, 1.38), (0, -0.2, 1.45), 0.08),   # neck
], SKIN, bones=["hips", "chest"], resolution=0.025, faces=1300, true_radius=True)

# Exposed ribs.
for i in range(4):
    z = 1.32 - i * 0.07
    for x in (1, -1):
        tube("Rib%d_%d" % (i, x), [(0.03 * x, -0.21 + i * 0.012, z + 0.02), (0.13 * x, -0.19 + i * 0.01, z),
                                   (0.22 * x, -0.1, z - 0.04)], [0.018, 0.02, 0.012], BONE, ["chest"], sides=5)

# Toxic pustules on the back and shoulders.
rnd = random.Random(4)
for i in range(9):
    a = rnd.uniform(-1.2, 1.2)
    p = (math.sin(a) * 0.2, 0.1 + math.cos(a) * 0.15, rnd.uniform(1.15, 1.42))
    ellipsoid("Pustule%d" % i, p, (0.035,) * 3, POISON, ["chest"], segs=8, rings=5)
# Spine spikes.
for i in range(6):
    t = i / 5
    p0 = (0, 0.2 - 0.04 * t, 1.42 - 0.45 * t)
    tube("Spine%d" % i, [p0, (0, p0[1] + 0.12, p0[2] + 0.07)], [0.035, 0.0], HORN, ["chest", "hips"], sides=5)

# Rag loincloth.
tube("Rags", [(0, -0.14, 0.92), (0, -0.17, 0.75), (0, -0.15, 0.58)], [0.12, 0.1, 0.07], CLOTH, ["hips"],
     sides=6, flat=0.25)
tube("Belt", [(math.sin(a) * 0.17, 0.05 - math.cos(a) * 0.16, 0.92) for a in [i * math.pi / 8 for i in range(17)]],
     [0.025] * 17, CLOTH, ["hips"], sides=5, cap=False)


def limbs(x, s):
    blob("Arm" + s, [
        ("cap", (0.26 * x, -0.03, 1.35), (0.4 * x, -0.12, 1.0), 0.065),
        ("cap", (0.4 * x, -0.12, 1.0), (0.46 * x, -0.32, 0.68), 0.055),
        ("ball", (0.42 * x, -0.2, 0.88), 0.07),          # forearm muscle
        ("ell", (0.47 * x, -0.37, 0.6), (1.0, 1.3, 0.7), 0.075),
    ], SKIN, bones=["upperarm" + s, "forearm" + s, "hand" + s], resolution=0.02, faces=600, true_radius=True)
    # Three long glowing poison claws.
    for i, sp in enumerate((-0.05, 0.0, 0.05)):
        b = (0.47 * x + sp * x, -0.42, 0.58)
        pts = [b, (b[0] + sp * 0.5 * x, b[1] - 0.1, b[2] - 0.05), (b[0] + sp * 0.8 * x, b[1] - 0.16, b[2] - 0.17),
               (b[0] + sp * x, b[1] - 0.12, b[2] - 0.3)]
        tube("Claw%d%s" % (i, s), pts, [0.025, 0.02, 0.012, 0.0], POISON, ["hand" + s], sides=6)
    # Elbow spike.
    tube("ElbowSpike" + s, [(0.41 * x, -0.08, 1.0), (0.48 * x, 0.08, 1.04)], [0.03, 0.0], HORN, ["forearm" + s], sides=5)
    blob("Leg" + s, [
        ("ball", (0.14 * x, 0.05, 0.85), 0.09),
        ("cap", (0.14 * x, 0.05, 0.85), (0.2 * x, -0.18, 0.5), 0.08),
        ("cap", (0.2 * x, -0.18, 0.5), (0.2 * x, 0.08, 0.2), 0.05),
        ("cap", (0.2 * x, 0.08, 0.2), (0.2 * x, -0.06, 0.04), 0.045),
        ("ell", (0.2 * x, -0.1, 0.03), (0.9, 1.6, 0.5), 0.05),
    ], SKIN, bones=["thigh" + s, "shin" + s, "foot" + s], resolution=0.02, faces=600, true_radius=True)
    for i, sp in enumerate((-0.04, 0.0, 0.04)):
        tube("Toe%d%s" % (i, s), [(0.2 * x + sp, -0.16, 0.03), (0.2 * x + sp * 1.3, -0.23, 0.0)],
             [0.018, 0.0], HORN, ["foot" + s], sides=5)
    # Head details.
    ellipsoid("Eye" + s, (0.07 * x, -0.47, 1.56), (0.035, 0.02, 0.022), POISON, ["head"], segs=8, rings=6)
    tube("Brow" + s, [(0.13 * x, -0.41, 1.62), (0.07 * x, -0.48, 1.6), (0.02 * x, -0.5, 1.56)],
         [0.025, 0.022, 0.012], SKIN, ["head"], sides=5)
    tube("Horn" + s, [(0.08 * x, -0.32, 1.68), (0.12 * x, -0.22, 1.76), (0.15 * x, -0.06, 1.8), (0.17 * x, 0.1, 1.76)],
         [0.04, 0.032, 0.02, 0.0], HORN, ["head"], sides=7)
    # Tusks from the lower jaw.
    tube("Tusk" + s, [(0.08 * x, -0.47, 1.36), (0.1 * x, -0.52, 1.44), (0.09 * x, -0.5, 1.5)],
         [0.022, 0.015, 0.0], BONE, ["jaw"], sides=5)
    for i in range(3):
        tube("Fang%d%s" % (i, s), [(0.03 * x + 0.02 * i * x, -0.54 + 0.03 * i, 1.46), (0.03 * x + 0.02 * i * x, -0.54 + 0.03 * i, 1.41)],
             [0.01, 0.0], BONE, ["head"], sides=4)


blob("Head", [
    ("ell", (0, -0.32, 1.57), (0.9, 1.3, 0.85), 0.12),
    ("ell", (0, -0.45, 1.52), (1.0, 0.8, 0.7), 0.08),
    ("neg", (0.07, -0.5, 1.575), 0.035),
    ("neg", (-0.07, -0.5, 1.575), 0.035),
], SKIN, bones=["head"], resolution=0.015, faces=700, true_radius=True)
blob("Jaw", [
    ("cap", (0, -0.3, 1.4), (0, -0.5, 1.38), 0.06),
    ("ball", (0.06, -0.33, 1.41), 0.05),
    ("ball", (-0.06, -0.33, 1.41), 0.05),
], SKIN, bones=["jaw"], resolution=0.015, faces=300, true_radius=True)
ellipsoid("Maw", (0, -0.47, 1.44), (0.06, 0.06, 0.03), POISON, ["head"], segs=10, rings=6)
both(lambda x, s: limbs(x, s))

tube("Tail", [(0, 0.15, 0.85), (0, 0.3, 0.72), (0, 0.45, 0.62), (0, 0.6, 0.56), (0, 0.72, 0.55)],
     [0.05, 0.04, 0.03, 0.02, 0.0], SKIN, ["tail1", "tail2"], sides=6)

(body,) = lib.skin_and_join(arm, "MinionBody")
lib.shade(body, 45)

anims.idle(arm, breath=0.02, sway=1.3, jaw=0.25)
anims.walk(arm, frames=22, swing=0.55, arm_swing=0.5, bob=0.04, lean=0.25, waddle=0.08)
anims.claw_attack(arm, impact=9, total=20, both=True, lunge=0.2)
lib.export("minion")

if lib.arg("preview"):
    out = os.path.join(lib.ROOT, "..", "previews")
    lib.render_preview(os.path.join(out, "minion.png"), target=(0, 0, 0.9), dist=4, height=1.4, angle=-30, samples=16)
