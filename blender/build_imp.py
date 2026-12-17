"""Imp: small (about 1.1 m), weak, fast and nasty. Big grinning head, long ears,
little horns, small bat wings and a spade tail.
Output: assets/models/imp.glb (animations: idle, walk, attack)."""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import anims  # noqa: E402
import lib  # noqa: E402
from lib import blob, both, ellipsoid, mat, tri_sheet, tube  # noqa: E402

lib.reset()

SKIN = mat("ImpSkin", (0.7, 0.12, 0.03), 0.55)
BELLY = mat("ImpBelly", (0.75, 0.3, 0.08), 0.7)
HORN = mat("ImpHorn", (0.05, 0.035, 0.03), 0.35)
BONE = mat("ImpTeeth", (0.9, 0.82, 0.62), 0.5)
EYE = mat("ImpEye", (1.0, 0.9, 0.2), 0.3, emit=(1.0, 0.85, 0.1), emit_strength=4.0)
MOUTH = mat("ImpMaw", (0.15, 0.01, 0.01), 0.5, emit=(1.0, 0.25, 0.0), emit_strength=1.2)
WING = mat("ImpWing", (0.16, 0.03, 0.02), 0.6)

BONES = [
    ("root", (0, 0, 0), (0, 0, 0.2), None),
    ("hips", (0, 0.03, 0.42), (0, 0.0, 0.56), "root"),
    ("chest", (0, 0.0, 0.56), (0, -0.05, 0.76), "hips"),
    ("head", (0, -0.06, 0.78), (0, -0.25, 0.92), "chest"),
    ("jaw", (0, -0.12, 0.8), (0, -0.3, 0.76), "head"),
    ("tail1", (0, 0.12, 0.42), (0, 0.3, 0.3), "hips"),
    ("tail2", (0, 0.3, 0.3), (0, 0.46, 0.34), "tail1"),
    ("tail3", (0, 0.46, 0.34), (0.04, 0.56, 0.5), "tail2"),
]
for s, x in (("_L", 1), ("_R", -1)):
    BONES += [
        ("upperarm" + s, (0.19 * x, -0.02, 0.72), (0.29 * x, -0.06, 0.55), "chest"),
        ("forearm" + s, (0.29 * x, -0.06, 0.55), (0.32 * x, -0.17, 0.42), "upperarm" + s),
        ("hand" + s, (0.32 * x, -0.17, 0.42), (0.33 * x, -0.24, 0.34), "forearm" + s),
        ("thigh" + s, (0.1 * x, 0.0, 0.42), (0.15 * x, -0.12, 0.26), "hips"),
        ("shin" + s, (0.15 * x, -0.12, 0.26), (0.15 * x, 0.02, 0.1), "thigh" + s),
        ("foot" + s, (0.15 * x, 0.02, 0.1), (0.15 * x, -0.08, 0.0), "shin" + s),
        ("wing" + s, (0.08 * x, 0.1, 0.72), (0.3 * x, 0.2, 0.9), "chest"),
        ("wingtip" + s, (0.3 * x, 0.2, 0.9), (0.6 * x, 0.26, 1.02), "wing" + s),
    ]
arm = lib.armature("ImpRig", BONES)

blob("Body", [
    ("ball", (0, -0.05, 0.5), 0.15),        # pot belly
    ("ell", (0, 0.0, 0.66), (1.25, 0.85, 0.9), 0.1),
    ("ball", (0, 0.03, 0.44), 0.09),
    ("cap", (0, -0.02, 0.72), (0, -0.06, 0.8), 0.05),
], SKIN, bones=["hips", "chest"], resolution=0.02, faces=900, true_radius=True)
ellipsoid("Belly", (0, -0.12, 0.5), (0.12, 0.09, 0.12), BELLY, ["hips", "chest"], segs=12, rings=8)


def limbs(x, s):
    blob("Arm" + s, [
        ("cap", (0.17 * x, -0.02, 0.72), (0.29 * x, -0.06, 0.55), 0.038),
        ("cap", (0.29 * x, -0.06, 0.55), (0.32 * x, -0.17, 0.42), 0.034),
        ("ball", (0.325 * x, -0.2, 0.39), 0.045),
    ], SKIN, bones=["upperarm" + s, "forearm" + s, "hand" + s], resolution=0.015, faces=400, true_radius=True)
    for i, sp in enumerate((-0.03, 0.0, 0.03)):
        b = (0.33 * x + sp * x, -0.24, 0.37)
        tube("Claw%d%s" % (i, s), [b, (b[0] + sp * x, b[1] - 0.06, b[2] - 0.03), (b[0] + sp * 1.3 * x, b[1] - 0.07, b[2] - 0.1)],
             [0.015, 0.011, 0.0], HORN, ["hand" + s], sides=5)
    blob("Leg" + s, [
        ("ball", (0.1 * x, 0.0, 0.42), 0.06),
        ("cap", (0.1 * x, 0.0, 0.42), (0.15 * x, -0.12, 0.26), 0.055),
        ("cap", (0.15 * x, -0.12, 0.26), (0.15 * x, 0.02, 0.08), 0.035),
        ("ell", (0.15 * x, -0.05, 0.03), (0.8, 1.6, 0.6), 0.04),
    ], SKIN, bones=["thigh" + s, "shin" + s, "foot" + s], resolution=0.015, faces=400, true_radius=True)
    for i, sp in enumerate((-0.03, 0.03)):
        tube("ToeClaw%d%s" % (i, s), [(0.15 * x + sp, -0.12, 0.02), (0.15 * x + sp * 1.3, -0.17, 0.0)],
             [0.014, 0.0], HORN, ["foot" + s], sides=5)


def head_parts(x, s):
    # Long pointy ears.
    tube("Ear" + s, [(0.13 * x, -0.08, 0.97), (0.25 * x, -0.04, 1.04), (0.36 * x, 0.0, 1.12)],
         [0.05, 0.035, 0.0], SKIN, ["head"], sides=6, flat=0.5)
    # Little curved horns.
    tube("Horn" + s, [(0.07 * x, -0.16, 1.05), (0.1 * x, -0.13, 1.13), (0.13 * x, -0.06, 1.19), (0.14 * x, 0.03, 1.2)],
         [0.035, 0.028, 0.015, 0.0], HORN, ["head"], sides=7)
    # Glowing eyes under angry brows.
    ellipsoid("Eye" + s, (0.075 * x, -0.27, 0.965), (0.04, 0.02, 0.028), EYE, ["head"], segs=10, rings=6)
    tube("Brow" + s, [(0.13 * x, -0.24, 1.02), (0.07 * x, -0.28, 1.0), (0.02 * x, -0.29, 0.97)],
         [0.022, 0.02, 0.012], SKIN, ["head"], sides=5)


blob("Head", [
    ("ell", (0, -0.12, 0.94), (1.05, 0.95, 0.9), 0.16),
    ("ball", (0, -0.19, 0.89), 0.09),        # muzzle
    ("ball", (0.1, -0.19, 0.89), 0.07),     # cheeks
    ("ball", (-0.1, -0.19, 0.89), 0.07),
    ("neg", (0.075, -0.29, 0.965), 0.035),  # eye sockets
    ("neg", (-0.075, -0.29, 0.965), 0.035),
], SKIN, bones=["head"], resolution=0.015, faces=900, true_radius=True)
blob("Jaw", [
    ("ell", (0, -0.23, 0.8), (1.3, 1.0, 0.45), 0.075),
], SKIN, bones=["jaw"], resolution=0.015, faces=300, true_radius=True)
# Wide glowing grin full of teeth.
ellipsoid("Grin", (0, -0.285, 0.845), (0.11, 0.04, 0.03), MOUTH, ["head"], segs=12, rings=6)
for i in range(9):
    a = (i / 8.0 - 0.5) * 2.0
    px = 0.1 * math.sin(a)
    py = -0.31 + 0.06 * (1 - math.cos(a))
    tube("ToothU%d" % i, [(px, py, 0.875), (px, py - 0.005, 0.835)], [0.014, 0.0], BONE, ["head"], sides=4)
    tube("ToothL%d" % i, [(px * 0.95, py + 0.008, 0.81), (px * 0.95, py, 0.85)], [0.013, 0.0], BONE, ["jaw"], sides=4)
both(lambda x, s: limbs(x, s))
both(lambda x, s: head_parts(x, s))

tube("Tail", [(0, 0.12, 0.42), (0, 0.22, 0.34), (0, 0.32, 0.3), (0, 0.42, 0.32), (0.03, 0.5, 0.4), (0.04, 0.55, 0.48)],
     [0.035, 0.03, 0.025, 0.02, 0.016, 0.012], SKIN, ["tail1", "tail2", "tail3"], sides=6)
tube("TailSpade", [(0.04, 0.54, 0.46), (0.05, 0.57, 0.54), (0.06, 0.6, 0.62)], [0.012, 0.06, 0.0],
     HORN, ["tail3"], sides=4, flat=0.25)


def wing(x, s):
    root, elbow = (0.08 * x, 0.1, 0.72), (0.3 * x, 0.2, 0.9)
    tips = [(0.62 * x, 0.27, 1.05), (0.66 * x, 0.3, 0.82), (0.5 * x, 0.27, 0.62)]
    body_pt = (0.12 * x, 0.14, 0.58)
    bones = ["wing" + s, "wingtip" + s]
    tube("WingArm" + s, [root, elbow], [0.025, 0.018], SKIN, bones, sides=5)
    for i, tip in enumerate(tips):
        tube("WingFinger%d%s" % (i, s), [elbow, tip], [0.014, 0.0], SKIN, bones, sides=5)
    tris = []
    for a, b in zip(tips, tips[1:]):
        sc = tuple(e + ((p + q) / 2 - e) * 0.7 for e, p, q in zip(elbow, a, b))
        tris += [(elbow, a, sc), (elbow, sc, b)]
    sc = tuple(e + ((p + q) / 2 - e) * 0.75 for e, p, q in zip(elbow, tips[-1], body_pt))
    tris += [(elbow, tips[-1], sc), (elbow, sc, body_pt), (root, elbow, body_pt)]
    tri_sheet("WingSkin" + s, tris, WING, bones, thickness=0.01)


both(lambda x, s: wing(x, s))

(body,) = lib.skin_and_join(arm, "ImpBody")
lib.shade(body, 45)

anims.idle(arm, breath=0.015, flap=0.25, flap_speed=3, sway=1.4, jaw=0.15)
anims.walk(arm, frames=16, swing=0.7, arm_swing=0.6, bob=0.03, lean=0.3, flap=0.3, waddle=0.12)
anims.claw_attack(arm, impact=8, total=18, side="_R", lunge=0.12)
lib.export("imp")

if lib.arg("preview"):
    out = os.path.join(lib.ROOT, "..", "previews")
    lib.render_preview(os.path.join(out, "imp.png"), target=(0, 0, 0.6), dist=3, height=1.0, angle=-30, samples=16)
