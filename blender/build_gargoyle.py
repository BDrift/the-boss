"""Gargoyle: a flying stone demon with huge bat wings, a beaked snout,
swept horns and glowing violet eyes and runes. Built at ground level; the
Godot scene lifts it into the air.
Output: assets/models/gargoyle.glb (animations: idle, walk, attack)."""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import anims  # noqa: E402
import lib  # noqa: E402
from lib import blob, both, ellipsoid, mat, tri_sheet, tube  # noqa: E402

lib.reset()

STONE = mat("GargoyleStone", (0.45, 0.46, 0.52), 0.8)
STONE_DARK = mat("GargoyleStoneDark", (0.16, 0.16, 0.19), 0.85)
WING = mat("GargoyleWing", (0.2, 0.18, 0.24), 0.8)
RUNE = mat("GargoyleRune", (0.75, 0.25, 1.0), 0.3, emit=(0.7, 0.2, 1.0), emit_strength=5.0)

BONES = [
    ("root", (0, 0, 0), (0, 0, 0.3), None),
    ("hips", (0, 0.2, 0.55), (0, 0.0, 0.75), "root"),
    ("chest", (0, 0.0, 0.75), (0, -0.3, 1.0), "hips"),
    ("head", (0, -0.32, 1.02), (0, -0.6, 1.08), "chest"),
    ("jaw", (0, -0.42, 0.98), (0, -0.66, 0.93), "head"),
    ("tail1", (0, 0.35, 0.5), (0, 0.7, 0.4), "hips"),
    ("tail2", (0, 0.7, 0.4), (0, 1.0, 0.5), "tail1"),
    ("tail3", (0, 1.0, 0.5), (0, 1.2, 0.68), "tail2"),
]
for s, x in (("_L", 1), ("_R", -1)):
    BONES += [
        ("upperarm" + s, (0.2 * x, -0.2, 0.9), (0.3 * x, -0.42, 0.72), "chest"),
        ("forearm" + s, (0.3 * x, -0.42, 0.72), (0.3 * x, -0.62, 0.62), "upperarm" + s),
        ("hand" + s, (0.3 * x, -0.62, 0.62), (0.3 * x, -0.74, 0.55), "forearm" + s),
        ("thigh" + s, (0.15 * x, 0.2, 0.55), (0.22 * x, 0.0, 0.35), "hips"),
        ("shin" + s, (0.22 * x, 0.0, 0.35), (0.22 * x, 0.25, 0.18), "thigh" + s),
        ("foot" + s, (0.22 * x, 0.25, 0.18), (0.22 * x, 0.18, 0.0), "shin" + s),
        ("wing" + s, (0.15 * x, 0.1, 0.95), (0.6 * x, 0.2, 1.3), "chest"),
        ("wingtip" + s, (0.6 * x, 0.2, 1.3), (1.5 * x, 0.3, 1.4), "wing" + s),
    ]
arm = lib.armature("GargoyleRig", BONES)

blob("Torso", [
    ("ell", (0, -0.12, 0.85), (1.2, 1.1, 0.9), 0.24),
    ("ball", (0, 0.15, 0.62), 0.18),
    ("ball", (0.17, -0.15, 0.92), 0.13),
    ("ball", (-0.17, -0.15, 0.92), 0.13),
    ("cap", (0, -0.2, 0.95), (0, -0.33, 1.03), 0.09),
], STONE, bones=["hips", "chest"], resolution=0.025, faces=900, true_radius=True)
# Glowing rune cracks on the chest.
for x in (1, -1):
    tube("Rune%d" % x, [(0.03 * x, -0.37, 0.95), (0.1 * x, -0.35, 0.88), (0.06 * x, -0.36, 0.8),
                        (0.13 * x, -0.32, 0.72)], [0.016, 0.016, 0.016, 0.0], RUNE, ["chest"], sides=4)
# Stone spikes along the spine.
for i in range(5):
    t = i / 4
    p0 = (0, 0.05 + 0.25 * t, 1.05 - 0.4 * t)
    tube("Spine%d" % i, [p0, (0, p0[1] + 0.08, p0[2] + 0.14)], [0.045, 0.0], STONE_DARK, ["chest", "hips"], sides=5)


def limbs(x, s):
    blob("Arm" + s, [
        ("cap", (0.18 * x, -0.2, 0.9), (0.3 * x, -0.42, 0.72), 0.06),
        ("cap", (0.3 * x, -0.42, 0.72), (0.3 * x, -0.62, 0.62), 0.05),
        ("ball", (0.3 * x, -0.66, 0.59), 0.06),
    ], STONE, bones=["upperarm" + s, "forearm" + s, "hand" + s], resolution=0.018, faces=400, true_radius=True)
    for i, sp in enumerate((-0.04, 0.0, 0.04)):
        b = (0.3 * x + sp * x, -0.7, 0.57)
        tube("Claw%d%s" % (i, s), [b, (b[0], b[1] - 0.08, b[2] - 0.03), (b[0] + sp * x, b[1] - 0.1, b[2] - 0.12)],
             [0.02, 0.014, 0.0], STONE_DARK, ["hand" + s], sides=5)
    blob("Leg" + s, [
        ("ball", (0.15 * x, 0.2, 0.55), 0.09),
        ("cap", (0.15 * x, 0.2, 0.55), (0.22 * x, 0.0, 0.35), 0.08),
        ("cap", (0.22 * x, 0.0, 0.35), (0.22 * x, 0.25, 0.18), 0.05),
        ("ell", (0.22 * x, 0.2, 0.06), (0.9, 1.4, 0.6), 0.05),
    ], STONE, bones=["thigh" + s, "shin" + s, "foot" + s], resolution=0.018, faces=400, true_radius=True)
    for i, sp in enumerate((-0.035, 0.035)):
        tube("Talon%d%s" % (i, s), [(0.22 * x + sp, 0.12, 0.04), (0.22 * x + sp * 1.3, 0.06, -0.02)],
             [0.018, 0.0], STONE_DARK, ["foot" + s], sides=5)
    # Head: horns, eyes, brow.
    tube("Horn" + s, [(0.08 * x, -0.42, 1.14), (0.14 * x, -0.32, 1.22), (0.2 * x, -0.15, 1.25), (0.24 * x, 0.02, 1.2)],
         [0.04, 0.03, 0.018, 0.0], STONE_DARK, ["head"], sides=6)
    ellipsoid("Eye" + s, (0.07 * x, -0.6, 1.1), (0.032, 0.018, 0.02), RUNE, ["head"], segs=8, rings=6)
    tube("Brow" + s, [(0.12 * x, -0.53, 1.15), (0.07 * x, -0.61, 1.13), (0.02 * x, -0.63, 1.1)],
         [0.025, 0.022, 0.012], STONE, ["head"], sides=5)
    tube("Ear" + s, [(0.11 * x, -0.42, 1.1), (0.2 * x, -0.38, 1.15), (0.28 * x, -0.33, 1.22)],
         [0.035, 0.025, 0.0], STONE, ["head"], sides=5, flat=0.4)
    for i in range(3):
        tube("Fang%d%s" % (i, s), [(0.03 * x + 0.025 * i * x, -0.7 + 0.04 * i, 1.0),
                                   (0.03 * x + 0.025 * i * x, -0.7 + 0.04 * i, 0.94)],
             [0.012, 0.0], STONE_DARK, ["head"], sides=4)


blob("Head", [
    ("ell", (0, -0.45, 1.08), (1.0, 1.1, 0.85), 0.12),
    ("ell", (0, -0.62, 1.03), (0.9, 1.3, 0.7), 0.07),     # beaked snout
    ("neg", (0.07, -0.63, 1.11), 0.03),
    ("neg", (-0.07, -0.63, 1.11), 0.03),
], STONE, bones=["head"], resolution=0.014, faces=600, true_radius=True)
blob("Jaw", [("cap", (0, -0.45, 0.97), (0, -0.66, 0.94), 0.05)], STONE, bones=["jaw"], resolution=0.014,
     faces=200, true_radius=True)
ellipsoid("Maw", (0, -0.63, 0.98), (0.05, 0.06, 0.02), RUNE, ["head"], segs=8, rings=5)
both(lambda x, s: limbs(x, s))

tube("Tail", [(0, 0.3, 0.52), (0, 0.5, 0.44), (0, 0.7, 0.4), (0, 0.9, 0.45), (0, 1.05, 0.53), (0, 1.17, 0.64)],
     [0.06, 0.05, 0.04, 0.03, 0.022, 0.015], STONE, ["tail1", "tail2", "tail3"], sides=6)
tube("TailBlade", [(0, 1.15, 0.62), (0, 1.22, 0.72), (0, 1.3, 0.85)], [0.015, 0.09, 0.0], STONE_DARK,
     ["tail3"], sides=4, flat=0.25)


def wing(x, s):
    root, elbow = (0.15 * x, 0.1, 0.95), (0.6 * x, 0.2, 1.3)
    tips = [(1.6 * x, 0.3, 1.55), (1.75 * x, 0.38, 1.05), (1.4 * x, 0.38, 0.55), (0.9 * x, 0.3, 0.4)]
    body_pt = (0.15 * x, 0.25, 0.6)
    bones = ["wing" + s, "wingtip" + s]
    tube("WingArm" + s, [root, elbow], [0.05, 0.035], STONE, bones, sides=6)
    tube("WingClaw" + s, [elbow, (elbow[0] + 0.02 * x, elbow[1] - 0.08, elbow[2] + 0.12)], [0.03, 0.0],
         STONE_DARK, bones, sides=5)
    for i, tip in enumerate(tips):
        mid = tuple(e + (t - e) * 0.5 for e, t in zip(elbow, tip))
        tube("WingFinger%d%s" % (i, s), [elbow, (mid[0], mid[1], mid[2] + 0.04), tip], [0.03, 0.02, 0.0], STONE,
             bones, sides=5)
    tris = []
    for a, b in zip(tips, tips[1:]):
        sc = tuple(e + ((p + q) / 2 - e) * 0.7 for e, p, q in zip(elbow, a, b))
        tris += [(elbow, a, sc), (elbow, sc, b)]
    sc = tuple(e + ((p + q) / 2 - e) * 0.78 for e, p, q in zip(elbow, tips[-1], body_pt))
    tris += [(elbow, tips[-1], sc), (elbow, sc, body_pt), (root, elbow, body_pt)]
    tri_sheet("WingSkin" + s, tris, WING, bones, thickness=0.02)


both(lambda x, s: wing(x, s))

(body,) = lib.skin_and_join(arm, "GargoyleBody")
lib.shade(body, 25)  # Low angle = faceted, chiselled stone.

anims.idle(arm, breath=0.0, flap=0.55, flap_speed=3, hover=0.06, sway=1.0, jaw=0.2)
anims.walk(arm, frames=20, swing=0.15, arm_swing=0.2, bob=0.0, lean=0.3, flap=0.7, waddle=0.05)
anims.claw_attack(arm, impact=8, total=20, both=True, lunge=0.35)
lib.export("gargoyle")

if lib.arg("preview"):
    out = os.path.join(lib.ROOT, "..", "previews")
    lib.render_preview(os.path.join(out, "gargoyle.png"), target=(0, 0, 0.8), dist=5, height=2.0, angle=-30,
                       samples=16, pose="idle", frame=10)
