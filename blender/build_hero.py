"""The Hero: a chunky stylized knight (about 1.9 m) with a great helm, red
plume, blue tabard and cape. The gear the hero learns is made of separate
meshes the game shows and hides by name: BasicSword, HolySword, Shield,
Amulet, Hammer, Bow.
Output: assets/models/hero.glb (animations: idle, walk, attack)."""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import anims  # noqa: E402
import lib  # noqa: E402
from lib import both, box, cylinder, ellipsoid, mat, tri_sheet, tube  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

lib.reset()

STEEL = mat("Steel", (0.7, 0.72, 0.78), 0.38, metal=0.55)
DARK = mat("DarkSteel", (0.16, 0.16, 0.19), 0.5, metal=0.6)
CHAIN = mat("Chainmail", (0.3, 0.3, 0.33), 0.6, metal=0.7)
GOLD = mat("HeroGold", (0.95, 0.68, 0.22), 0.3, metal=1.0)
TABARD = mat("Tabard", (0.08, 0.2, 0.65), 0.75)
CAPE = mat("Cape", (0.5, 0.05, 0.05), 0.85)
LEATHER = mat("Leather", (0.25, 0.14, 0.07), 0.75)
VISOR = mat("VisorGlow", (0.5, 0.8, 1.0), 0.3, emit=(0.4, 0.75, 1.0), emit_strength=3.0)
HOLY = mat("HolyBlade", (1.0, 0.92, 0.6), 0.2, metal=0.5, emit=(1.0, 0.85, 0.4), emit_strength=3.0)
GEM = mat("AmuletGem", (0.2, 1.0, 0.4), 0.2, emit=(0.1, 1.0, 0.3), emit_strength=4.0)
WOOD = mat("Wood", (0.35, 0.2, 0.1), 0.7)

BONES = [
    ("root", (0, 0, 0), (0, 0, 0.3), None),
    ("hips", (0, 0, 0.95), (0, 0, 1.15), "root"),
    ("chest", (0, 0, 1.15), (0, 0, 1.55), "hips"),
    ("head", (0, 0, 1.58), (0, 0, 1.9), "chest"),
    ("cape", (0, 0.22, 1.5), (0, 0.32, 0.7), "chest"),
]
for s, x in (("_L", 1), ("_R", -1)):
    BONES += [
        ("upperarm" + s, (0.27 * x, 0, 1.47), (0.33 * x, 0.0, 1.15), "chest"),
        ("forearm" + s, (0.33 * x, 0.0, 1.15), (0.35 * x, -0.1, 0.9), "upperarm" + s),
        ("hand" + s, (0.35 * x, -0.1, 0.9), (0.35 * x, -0.15, 0.78), "forearm" + s),
        ("thigh" + s, (0.12 * x, 0, 0.95), (0.13 * x, -0.02, 0.52), "hips"),
        ("shin" + s, (0.13 * x, -0.02, 0.52), (0.13 * x, 0.02, 0.1), "thigh" + s),
        ("foot" + s, (0.13 * x, 0.02, 0.1), (0.13 * x, -0.14, 0.0), "shin" + s),
    ]
arm = lib.armature("HeroRig", BONES)

# ---------------------------------------------------------------- body
ellipsoid("ChestPlate", (0, -0.02, 1.33), (0.28, 0.21, 0.25), STEEL, ["chest"], segs=14, rings=10)
ellipsoid("ChestRidge", (0, -0.12, 1.35), (0.06, 0.12, 0.2), STEEL, ["chest"], segs=8, rings=6)
cylinder("Waist", (0, 0, 1.08), 0.2, 0.22, 0.2, CHAIN, ["hips", "chest"], segs=12)
cylinder("Gorget", (0, 0, 1.57), 0.12, 0.15, 0.1, DARK, ["chest"], segs=12)
tube("Belt", [(math.sin(a) * 0.23, -math.cos(a) * 0.21, 1.0) for a in [i * 2 * math.pi / 20 for i in range(21)]],
     [0.035] * 21, LEATHER, ["hips"], sides=5, cap=False)
box("Buckle", (0, -0.235, 1.0), (0.09, 0.03, 0.07), GOLD, ["hips"])
# Tabard front and back, with gold trim.
for side, y in (("Front", -0.2), ("Back", 0.19)):
    box("Tabard" + side, (0, y, 0.8), (0.3, 0.03, 0.42), TABARD, ["hips"], taper=1.0)
    tube("TabardTrim" + side, [(-0.15, y * 1.06, 0.59), (0.15, y * 1.06, 0.59)], [0.02, 0.02], GOLD, ["hips"], sides=4)
box("TabardChest", (0, -0.215, 1.3), (0.26, 0.02, 0.28), TABARD, ["chest"], taper=0.8)
# Gold sun emblem on the chest.
ellipsoid("Emblem", (0, -0.235, 1.33), (0.06, 0.015, 0.06), GOLD, ["chest"], segs=10, rings=6)
for i in range(8):
    a = i * math.pi / 4
    tube("EmblemRay%d" % i, [(math.cos(a) * 0.06, -0.235, 1.33 + math.sin(a) * 0.06),
                             (math.cos(a) * 0.1, -0.235, 1.33 + math.sin(a) * 0.1)], [0.012, 0.0], GOLD, ["chest"],
         sides=4)


def limbs(x, s):
    # Big round pauldrons with gold rims.
    ellipsoid("Pauldron" + s, (0.3 * x, 0, 1.5), (0.16, 0.16, 0.11), STEEL, ["upperarm" + s, "chest"], segs=12, rings=8)
    tube("PauldronRim" + s, [(0.3 * x + math.cos(a) * 0.16, math.sin(a) * 0.16, 1.45) for a in
                             [i * 2 * math.pi / 16 for i in range(17)]], [0.018] * 17, GOLD, ["upperarm" + s],
         sides=4, cap=False)
    cylinder("UpperArm" + s, (0.31 * x, 0, 1.3), 0.075, 0.07, 0.3, CHAIN, ["upperarm" + s], segs=8, rot=(0, 0.18 * x, 0))
    ellipsoid("Elbow" + s, (0.33 * x, 0.0, 1.15), (0.08, 0.08, 0.07), STEEL, ["upperarm" + s, "forearm" + s], segs=8, rings=6)
    tube("Gauntlet" + s, [(0.33 * x, -0.01, 1.12), (0.34 * x, -0.06, 1.0), (0.35 * x, -0.1, 0.9)], [0.07, 0.075, 0.085],
         STEEL, ["forearm" + s], sides=8)
    ellipsoid("Fist" + s, (0.35 * x, -0.13, 0.84), (0.065, 0.07, 0.07), DARK, ["hand" + s], segs=8, rings=6)
    cylinder("Thigh" + s, (0.125 * x, -0.01, 0.74), 0.1, 0.085, 0.42, CHAIN, ["thigh" + s], segs=8)
    ellipsoid("Knee" + s, (0.13 * x, -0.06, 0.52), (0.085, 0.07, 0.075), STEEL, ["thigh" + s, "shin" + s], segs=8, rings=6)
    tube("Greave" + s, [(0.13 * x, -0.02, 0.48), (0.13 * x, 0.0, 0.28), (0.13 * x, 0.02, 0.1)], [0.08, 0.075, 0.07],
         STEEL, ["shin" + s], sides=8)
    box("Boot" + s, (0.13 * x, -0.06, 0.05), (0.13, 0.26, 0.1), DARK, ["foot" + s], bevel=0.02)


both(lambda x, s: limbs(x, s))

# ---------------------------------------------------------------- head
tube("Helm", [(0, 0, 1.6), (0, 0, 1.68), (0, 0, 1.82), (0, 0, 1.9), (0, 0, 1.94)], [0.15, 0.17, 0.17, 0.15, 0.0],
     STEEL, ["head"], sides=12)
box("VisorSlit", (0, -0.165, 1.79), (0.2, 0.03, 0.03), DARK, ["head"])
box("VisorNose", (0, -0.165, 1.72), (0.03, 0.03, 0.12), DARK, ["head"])
for x in (1, -1):
    ellipsoid("VisorEye%d" % x, (0.05 * x, -0.17, 1.79), (0.025, 0.01, 0.01), VISOR, ["head"], segs=6, rings=4)
tube("HelmCrest", [(0, -0.17, 1.82), (0, -0.08, 1.95), (0, 0.06, 1.95), (0, 0.16, 1.85)], [0.02] * 4, GOLD, ["head"],
     sides=4)
tube("Plume", [(0, -0.02, 1.95), (0, 0.12, 2.05), (0, 0.3, 2.0), (0, 0.42, 1.85), (0, 0.48, 1.68)],
     [0.05, 0.07, 0.065, 0.045, 0.0], CAPE, ["head"], sides=6, flat=0.45)

# ---------------------------------------------------------------- cape
cape_pts = []
for i in range(5):
    t = i / 4
    w = 0.26 + 0.12 * t
    z = 1.5 - 0.95 * t
    y = 0.21 + 0.12 * t
    cape_pts.append(((-w, y, z), (w, y, z)))
tris = []
for (a0, b0), (a1, b1) in zip(cape_pts, cape_pts[1:]):
    tris += [(a0, b0, b1), (a0, b1, a1)]
tri_sheet("Cape", tris, CAPE, ["chest", "cape"], thickness=0.025)

# ---------------------------------------------------------------- gear
GEAR = []


def gear(name, parts):
    obj = lib._join(parts, name)
    GEAR.append(name)
    return obj


def sword(name, length, blade_mat, guard_mat, width):
    hand = Vector((-0.35, -0.15, 0.82))
    fwd = Vector((0, -1, 0.25)).normalized()
    grip_end = hand - fwd * 0.12
    guard = hand + fwd * 0.08
    tip = guard + fwd * length
    parts = [
        tube(name + "Grip", [grip_end, guard], [0.025, 0.025], LEATHER, ["hand_R"], sides=6),
        ellipsoid(name + "Pommel", tuple(grip_end - fwd * 0.03), (0.04, 0.04, 0.04), guard_mat, ["hand_R"], segs=8, rings=6),
        tube(name + "Guard", [guard + Vector((-0.13, 0, 0)), guard + Vector((0.13, 0, 0))], [0.025, 0.025], guard_mat,
             ["hand_R"], sides=6),
        tube(name + "Blade", [guard, guard + fwd * length * 0.85, tip], [width, width * 0.9, 0.0], blade_mat,
             ["hand_R"], sides=4, flat=0.18),
    ]
    return gear(name, parts)


sword("BasicSword", 0.75, STEEL, DARK, 0.045)
sword("HolySword", 1.0, HOLY, GOLD, 0.065)


def heater_shield():
    """Heater shield on the left forearm, facing forward and a bit outward."""
    outline = []
    for i in range(9):
        a = math.pi * i / 8
        outline.append((math.cos(a) * 0.24, 0.0, 0.12 + math.sin(a) * 0.06))
    outline = [(0.24, 0, 0.12), (0.22, 0, -0.12), (0.0, 0, -0.34), (-0.22, 0, -0.12), (-0.24, 0, 0.12),
               (-0.12, 0, 0.17), (0.0, 0, 0.18), (0.12, 0, 0.17)]
    center = Vector((0.0, 0.0, 0.0))
    rot = Matrix.Rotation(math.radians(-35), 3, "Z")
    place = Vector((0.43, -0.2, 0.98))
    pts = [place + rot @ Vector(p) for p in outline]
    tris = [(tuple(place + rot @ center), tuple(pts[i]), tuple(pts[(i + 1) % len(pts)])) for i in range(len(pts))]
    face = tri_sheet("ShieldFace", tris, TABARD, ["forearm_L"], thickness=0.05)
    rim = tube("ShieldRim", [tuple(p) for p in pts + [pts[0]]], [0.022] * (len(pts) + 1), GOLD, ["forearm_L"],
               sides=5, cap=False)
    boss_pos = place + rot @ Vector((0, -0.03, -0.02))
    sboss = ellipsoid("ShieldBoss", tuple(boss_pos), (0.06, 0.03, 0.06), GOLD, ["forearm_L"], segs=10, rings=6,
                      rot=(0, 0, math.radians(-35)))
    cross_v = tube("ShieldCrossV", [tuple(place + rot @ Vector((0, -0.03, 0.13))), tuple(place + rot @ Vector((0, -0.03, -0.27)))],
                   [0.018, 0.018], GOLD, ["forearm_L"], sides=4)
    cross_h = tube("ShieldCrossH", [tuple(place + rot @ Vector((-0.18, -0.03, 0.02))), tuple(place + rot @ Vector((0.18, -0.03, 0.02)))],
                   [0.018, 0.018], GOLD, ["forearm_L"], sides=4)
    return gear("Shield", [face, rim, sboss, cross_v, cross_h])


heater_shield()

chain = [(math.sin(a) * 0.15, -math.cos(a) * 0.13 - 0.02, 1.53 - 0.17 * max(0.0, math.cos(a)))
         for a in [i * 2 * math.pi / 20 for i in range(21)]]
gear("Amulet", [
    tube("AmuletChain", chain, [0.01] * 21, GOLD, ["chest"], sides=4, cap=False),
    ellipsoid("AmuletSetting", (0, -0.245, 1.37), (0.055, 0.02, 0.065), GOLD, ["chest"], segs=10, rings=6),
    ellipsoid("AmuletGem", (0, -0.26, 1.37), (0.04, 0.02, 0.05), GEM, ["chest"], segs=10, rings=6),
])

# Hammer and bow are carried on the back.
h0, h1 = Vector((0.22, 0.3, 0.85)), Vector((-0.12, 0.3, 1.62))
hd = (h1 - h0).normalized()
side = hd.cross(Vector((0, 1, 0))).normalized()
gear("Hammer", [
    tube("HammerHandle", [h0, h1], [0.025, 0.025], WOOD, ["chest"], sides=6),
    tube("HammerHead", [h1 - side * 0.14, h1 + side * 0.14], [0.08, 0.08], DARK, ["chest"], sides=6),
    tube("HammerSpike", [h1 + hd * 0.04, h1 + hd * 0.16], [0.04, 0.0], DARK, ["chest"], sides=5),
])
bow_pts = []
for i in range(9):
    t = i / 8
    a = (t - 0.5) * 2.0
    bow_pts.append((-0.25 + 0.5 * t, 0.34 + 0.1 * math.cos(a * 1.4), 0.85 + 0.85 * t))
gear("Bow", [
    tube("BowLimb", bow_pts, [0.015, 0.02, 0.025, 0.028, 0.03, 0.028, 0.025, 0.02, 0.015], WOOD, ["chest"], sides=5),
    tube("BowString", [bow_pts[0], bow_pts[-1]], [0.005, 0.005], LEATHER, ["chest"], sides=3),
])

parts = lib.skin_and_join(arm, "HeroBody", keep_separate=GEAR)
for p in parts:
    lib.shade(p, 35)

anims.idle(arm, breath=0.015, sway=0.6, jaw=0.0)
anims.walk(arm, frames=24, swing=0.5, arm_swing=0.3, bob=0.04, lean=0.08, waddle=0.05)
anims.claw_attack(arm, impact=7, total=18, side="_R", lunge=0.25, jaw=0.0)
lib.export("hero")

if lib.arg("preview"):
    out = os.path.join(lib.ROOT, "..", "previews")
    lib.render_preview(os.path.join(out, "hero.png"), target=(0, 0, 1.0), dist=4, height=1.5, angle=-30, samples=16)
