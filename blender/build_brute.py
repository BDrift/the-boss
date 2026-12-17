"""Brute: large (about 2.8 m) tank demon. Huge hunched shoulders, giant fists,
charcoal skin with glowing lava cracks, iron armour with spikes, bull horns.
Output: assets/models/brute.glb (animations: idle, walk, attack)."""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import anims  # noqa: E402
import lib  # noqa: E402
from lib import blob, both, box, cylinder, ellipsoid, mat, tube  # noqa: E402

lib.reset()

SKIN = mat("BruteSkin", (0.2, 0.15, 0.14), 0.65)
LAVA = mat("LavaCrack", (1.0, 0.3, 0.03), 0.4, emit=(1.0, 0.22, 0.0), emit_strength=3.0)
IRON = mat("Iron", (0.22, 0.2, 0.2), 0.45, metal=0.9)
HORN = mat("BruteHorn", (0.6, 0.52, 0.4), 0.5)
EYE = mat("BruteEye", (1.0, 0.5, 0.1), 0.3, emit=(1.0, 0.4, 0.02), emit_strength=6.0)
CLOTH = mat("BruteLoin", (0.2, 0.05, 0.04), 0.9)

BONES = [
    ("root", (0, 0, 0), (0, 0, 0.4), None),
    ("hips", (0, 0.1, 1.2), (0, 0.05, 1.55), "root"),
    ("chest", (0, 0.05, 1.55), (0, -0.2, 2.3), "hips"),
    ("head", (0, -0.35, 2.2), (0, -0.75, 2.32), "chest"),
    ("jaw", (0, -0.45, 2.08), (0, -0.82, 2.02), "head"),
]
for s, x in (("_L", 1), ("_R", -1)):
    BONES += [
        ("upperarm" + s, (0.85 * x, -0.1, 2.25), (1.1 * x, -0.25, 1.55), "chest"),
        ("forearm" + s, (1.1 * x, -0.25, 1.55), (1.15 * x, -0.55, 0.95), "upperarm" + s),
        ("hand" + s, (1.15 * x, -0.55, 0.95), (1.15 * x, -0.72, 0.62), "forearm" + s),
        ("thigh" + s, (0.4 * x, 0.1, 1.2), (0.48 * x, -0.15, 0.65), "hips"),
        ("shin" + s, (0.48 * x, -0.15, 0.65), (0.48 * x, 0.05, 0.18), "thigh" + s),
        ("foot" + s, (0.48 * x, 0.05, 0.18), (0.48 * x, -0.15, 0.0), "shin" + s),
    ]
arm = lib.armature("BruteRig", BONES)

blob("Torso", [
    ("ell", (0, -0.1, 1.95), (1.5, 1.0, 0.85), 0.55),     # massive chest
    ("ball", (0, 0.3, 2.15), 0.5),                         # hunched back hump
    ("ball", (0.7, -0.05, 2.2), 0.38),                     # traps / shoulders
    ("ball", (-0.7, -0.05, 2.2), 0.38),
    ("ell", (0, -0.15, 1.5), (1.1, 0.95, 0.9), 0.45),      # gut
    ("ball", (0, 0.12, 1.25), 0.38),                       # hips
], SKIN, bones=["hips", "chest"], resolution=0.05, faces=1800, true_radius=True)


def limbs(x, s):
    blob("Arm" + s, [
        ("ball", (0.9 * x, -0.08, 2.22), 0.3),
        ("cap", (0.85 * x, -0.1, 2.25), (1.1 * x, -0.25, 1.55), 0.19),
        ("cap", (1.1 * x, -0.25, 1.55), (1.15 * x, -0.55, 0.95), 0.17),
        ("ball", (1.12 * x, -0.38, 1.32), 0.23),             # huge forearm
        ("ell", (1.15 * x, -0.7, 0.72), (1.05, 1.0, 1.1), 0.22),   # giant fist
    ], SKIN, bones=["upperarm" + s, "forearm" + s, "hand" + s], resolution=0.04, faces=1000, true_radius=True)
    # Knuckle spikes and iron bracer.
    for i, sp in enumerate((-0.12, 0.0, 0.12)):
        tube("Knuckle%d%s" % (i, s), [(1.15 * x + sp * x, -0.88, 0.8), (1.15 * x + sp * x, -1.02, 0.82)],
             [0.05, 0.0], IRON, ["hand" + s], sides=6)
    cylinder("Bracer" + s, (1.14 * x, -0.47, 1.15), 0.25, 0.22, 0.3, IRON, ["forearm" + s], segs=10,
             rot=(0.45, 0, 0))
    blob("Leg" + s, [
        ("ball", (0.4 * x, 0.1, 1.2), 0.3),
        ("cap", (0.4 * x, 0.1, 1.2), (0.48 * x, -0.15, 0.65), 0.26),
        ("cap", (0.48 * x, -0.15, 0.65), (0.48 * x, 0.05, 0.18), 0.2),
        ("ell", (0.48 * x, -0.12, 0.1), (1.0, 1.4, 0.6), 0.2),
    ], SKIN, bones=["thigh" + s, "shin" + s, "foot" + s], resolution=0.04, faces=800, true_radius=True)
    for i, sp in enumerate((-0.1, 0.0, 0.1)):
        tube("Toe%d%s" % (i, s), [(0.48 * x + sp, -0.34, 0.06), (0.48 * x + sp * 1.2, -0.42, 0.0)],
             [0.05, 0.0], HORN, ["foot" + s], sides=5)
    # Bull horns pointing forward.
    tube("Horn" + s, [(0.2 * x, -0.48, 2.42), (0.45 * x, -0.45, 2.5), (0.65 * x, -0.55, 2.68),
                      (0.68 * x, -0.78, 2.85)], [0.11, 0.09, 0.055, 0.0], HORN, ["head"], sides=8)
    ellipsoid("Eye" + s, (0.1 * x, -0.73, 2.28), (0.05, 0.025, 0.03), EYE, ["head"], segs=8, rings=6)
    tube("Brow" + s, [(0.2 * x, -0.66, 2.36), (0.1 * x, -0.75, 2.33), (0.02 * x, -0.78, 2.28)],
         [0.05, 0.045, 0.03], SKIN, ["head"], sides=5)
    tube("Tusk" + s, [(0.15 * x, -0.78, 2.05), (0.2 * x, -0.86, 2.18), (0.18 * x, -0.82, 2.3)],
         [0.045, 0.03, 0.0], HORN, ["jaw"], sides=6)


both(lambda x, s: limbs(x, s))

blob("Head", [
    ("ell", (0, -0.55, 2.27), (1.1, 1.0, 0.85), 0.28),
    ("neg", (0.1, -0.79, 2.3), 0.06),
    ("neg", (-0.1, -0.79, 2.3), 0.06),
], SKIN, bones=["head"], resolution=0.03, faces=500, true_radius=True)
blob("Jaw", [
    ("ell", (0, -0.62, 2.07), (1.3, 1.1, 0.6), 0.2),
], SKIN, bones=["jaw"], resolution=0.03, faces=300, true_radius=True)
ellipsoid("Maw", (0, -0.79, 2.15), (0.13, 0.05, 0.04), LAVA, ["head"], segs=10, rings=6)

# Iron shoulder pauldron with spikes (left) and a chain across the chest.
ellipsoid("Pauldron", (0.85, -0.05, 2.38), (0.42, 0.42, 0.28), IRON, ["upperarm_L", "chest"], segs=12, rings=6)
for i in range(4):
    a = i * 0.6 - 0.9
    tube("PauldronSpike%d" % i, [(0.85 + math.sin(a) * 0.25, -0.05 + math.cos(a) * 0.2, 2.55),
                                 (0.9 + math.sin(a) * 0.4, -0.05 + math.cos(a) * 0.32, 2.85)],
         [0.07, 0.0], IRON, ["upperarm_L", "chest"], sides=6)
chain = [(0.7 - 1.4 * t, -0.62 - 0.12 * math.sin(math.pi * t), 2.25 - 0.75 * t) for t in [i / 14 for i in range(15)]]
for i, p in enumerate(chain):
    ellipsoid("Chain%d" % i, p, (0.06, 0.03, 0.06), IRON, ["chest"], segs=8, rings=4,
              rot=(0, 0.6 if i % 2 else -0.6, 0))
# Loincloth and belt.
tube("Belt", [(math.sin(a) * 0.62, 0.05 - math.cos(a) * 0.55, 1.22) for a in [i * math.pi / 10 for i in range(21)]],
     [0.07] * 21, IRON, ["hips"], sides=6, cap=False)
tube("Loin", [(0, -0.6, 1.2), (0, -0.66, 0.95), (0.03, -0.62, 0.7), (0, -0.6, 0.55)], [0.26, 0.24, 0.2, 0.12], CLOTH, ["hips"], sides=6, flat=0.15)

# Glowing lava cracks across the skin.
rnd = random.Random(9)


def crack(name, start, direction, bones, n=5, step=0.12):
    p = list(start)
    pts = [tuple(p)]
    for _ in range(n):
        p = [p[0] + direction[0] * step + rnd.uniform(-0.05, 0.05),
             p[1] + direction[1] * step,
             p[2] + direction[2] * step + rnd.uniform(-0.05, 0.05)]
        pts.append(tuple(p))
    tube(name, pts, [0.03] * (len(pts) - 1) + [0.0], LAVA, bones, sides=4)


for x in (1, -1):
    s = "_L" if x > 0 else "_R"
    crack("ChestCrack%s" % s, (0.15 * x, -0.86, 2.15), (0.6 * x, 0.25, -0.7), ["chest"])
    crack("GutCrack%s" % s, (0.1 * x, -0.86, 1.6), (0.7 * x, 0.35, -0.5), ["hips", "chest"], n=4)
    crack("ArmCrack%s" % s, (1.15 * x, -0.72, 1.2), (0.05 * x, 0.3, -0.9), ["forearm" + s], n=3, step=0.1)
    crack("BackCrack%s" % s, (0.2 * x, 0.65, 2.3), (0.5 * x, 0.2, -0.8), ["chest"], n=5)

(body,) = lib.skin_and_join(arm, "BruteBody")
lib.shade(body, 40)

anims.idle(arm, breath=0.05, sway=0.8, jaw=0.2)
anims.walk(arm, frames=32, swing=0.4, arm_swing=0.35, bob=0.08, lean=0.15, waddle=0.14)
anims.slam_attack(arm, impact=14, total=30, lunge=0.25)
lib.export("brute")

if lib.arg("preview"):
    out = os.path.join(lib.ROOT, "..", "previews")
    lib.render_preview(os.path.join(out, "brute.png"), target=(0, 0, 1.4), dist=6.5, height=2.2, angle=-30, samples=16)
