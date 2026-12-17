"""The dungeon arena: a stone island floating over lava, like a diorama.
Cracked floor tiles with magma glowing between them, a summoning circle,
brick walls with crenellations, the hero's door in the north wall, two horde
gates in the low south wall, corner towers, braziers, banners, chains and bones.

The layout matches scripts/arena.gd (walkable area x +-11.4, z +-7.6, hero door
at the north wall z = -8.85, horde gates at x = +-4.5 in the south wall).
Flames, lights, the flowing lava and embers stay as Godot nodes in
scenes/dungeon_arena.tscn.
Output: assets/models/arena.glb (no animations)."""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib  # noqa: E402
from lib import box, cylinder, ellipsoid, mat, tri_sheet, tube  # noqa: E402

lib.reset()
rnd = random.Random(2026)

STONES = [mat("FloorStoneA", (0.26, 0.23, 0.24), 0.9), mat("FloorStoneB", (0.3, 0.27, 0.27), 0.9),
          mat("FloorStoneC", (0.22, 0.2, 0.22), 0.9)]
WALL = [mat("WallStoneA", (0.2, 0.18, 0.21), 0.92), mat("WallStoneB", (0.25, 0.22, 0.24), 0.92)]
DARK = mat("DarkStone", (0.1, 0.09, 0.1), 0.9)
CLIFF = mat("CliffRock", (0.13, 0.1, 0.1), 0.95)
MAGMA = mat("Magma", (1.0, 0.25, 0.02), 0.5, emit=(1.0, 0.2, 0.01), emit_strength=1.8)
RUNE = mat("RuneGlow", (1.0, 0.1, 0.05), 0.4, emit=(1.0, 0.06, 0.02), emit_strength=4.0)
COALS = mat("Coals", (1.0, 0.4, 0.05), 0.5, emit=(1.0, 0.35, 0.02), emit_strength=4.0)
IRON = mat("ArenaIron", (0.12, 0.11, 0.12), 0.5, metal=0.8)
WOOD = mat("DoorWood", (0.16, 0.09, 0.05), 0.85)
BONE = mat("ArenaBone", (0.7, 0.64, 0.52), 0.6)
BANNER = mat("Banner", (0.35, 0.02, 0.03), 0.85)
GOLD = mat("ArenaGold", (0.8, 0.55, 0.15), 0.35, metal=1.0)
DOORWAY = mat("Doorway", (0.02, 0.01, 0.01), 1.0, emit=(0.4, 0.03, 0.0), emit_strength=0.6)


def G(x, y, z):
    """Godot coordinates (x, up, z) -> Blender (x, -z, up)."""
    return (x, -z, y)


# ---------------------------------------------------------------- floor
# Lava fissures (Godot x, z) that crack the floor open.
FISSURES = [
    [(-12.5, -3.5), (-10.0, -2.6), (-8.2, -0.8), (-6.8, 0.2), (-4.6, 0.6)],
    [(12.5, -6.0), (10.4, -4.5), (9.2, -2.2), (7.0, -1.4), (4.9, -0.9)],
    [(2.6, 3.6), (4.2, 5.2), (6.5, 5.9), (8.4, 7.6), (9.6, 9.2)],
    [(-3.0, -3.3), (-4.4, -5.0), (-6.5, -6.0), (-7.6, -8.4)],
]


def fissure_dist(x, z):
    best = 99.0
    for line in FISSURES:
        for (ax, az), (bx, bz) in zip(line, line[1:]):
            dx, dz = bx - ax, bz - az
            t = max(0.0, min(1.0, ((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz)))
            best = min(best, math.hypot(ax + dx * t - x, az + dz * t - z))
    return best


TILE = 1.5
for ix in range(-8, 8):
    for iz in range(-6, 6):
        cx, cz = (ix + 0.5) * TILE, (iz + 0.5) * TILE
        if abs(cx) > 12.3 or abs(cz) > 8.7:
            continue
        if math.hypot(cx, cz - 0.3) < 3.4:
            continue  # summoning circle goes here
        fd = fissure_dist(cx, cz)
        if fd < 0.45:
            continue  # broken tile: the lava shows through
        h = 0.18 + rnd.uniform(-0.02, 0.03)
        m = rnd.choice(STONES)
        rot = (rnd.uniform(-0.015, 0.015), rnd.uniform(-0.015, 0.015), rnd.uniform(-0.03, 0.03))
        if fd < 1.3 or rnd.random() < 0.06:
            # Cracked tile: two tilted halves with a gap.
            for k in (-1, 1):
                box("Tile", G(cx + k * TILE * 0.245, -h / 2 - 0.02, cz), (TILE * 0.44, TILE - 0.1, h), m,
                    rot=(rot[0] + k * 0.04, rot[1], rot[2] + k * 0.05), bevel=0.03)
        else:
            box("Tile", G(cx, -h / 2, cz), (TILE - 0.06, TILE - 0.06, h), m, rot=rot, bevel=0.04)

# Dark grout under the tiles, glowing lava only along the fissures.
box("Grout", G(0, -0.2, 0), (25.0, 17.8, 0.05), DARK)
for line in FISSURES:
    pts = [G(x, -0.15, z) for x, z in line]
    tube("Fissure", pts, [0.75] * len(pts), MAGMA, sides=6, flat=0.08)

# Summoning circle: raised disc with glowing runes and a pentagram.
cylinder("CircleDisc", G(0, -0.06, 0.3), 3.35, 3.35, 0.16, STONES[2], segs=48)
for r in (3.05, 2.6):
    tube("RuneRing", [G(math.cos(a) * r, 0.03, 0.3 + math.sin(a) * r) for a in
                      [i * 2 * math.pi / 64 for i in range(65)]], [0.05] * 65, RUNE, sides=4, cap=False)
star = [G(math.cos(a) * 2.6, 0.03, 0.3 + math.sin(a) * 2.6) for a in
        [-math.pi / 2 + i * 4 * math.pi / 5 for i in range(6)]]
for a, b in zip(star, star[1:]):
    tube("Pentagram", [a, b], [0.045, 0.045], RUNE, sides=4)
for i in range(12):
    a = i * 2 * math.pi / 12
    box("Rune", G(math.cos(a) * 2.83, 0.02, 0.3 + math.sin(a) * 2.83), (0.18, 0.06, 0.04), RUNE,
        rot=(0, 0, -a + rnd.uniform(-0.4, 0.4)))

# ---------------------------------------------------------------- island cliff
for i in range(70):
    # Rocks around the rim of the floor, hanging down into the lava.
    t = i / 70
    per = 2 * (24.6 + 17.6)
    d = t * per
    if d < 24.6:
        x, z = -12.3 + d, -8.8
    elif d < 24.6 + 17.6:
        x, z = 12.3, -8.8 + (d - 24.6)
    elif d < 2 * 24.6 + 17.6:
        x, z = 12.3 - (d - 24.6 - 17.6), 8.8
    else:
        x, z = -12.3, 8.8 - (d - 2 * 24.6 - 17.6)
    x += rnd.uniform(-0.3, 0.3) + (0.5 if x > 0 else -0.5) * (abs(x) > 12)
    z += rnd.uniform(-0.3, 0.3) + (0.5 if z > 0 else -0.5) * (abs(z) > 8.7)
    size = (rnd.uniform(1.0, 1.8), rnd.uniform(1.0, 1.8), rnd.uniform(1.5, 3.2))
    rock = ellipsoid("Cliff", G(x, -size[2] * 0.75, z), size, CLIFF, segs=7, rings=5,
                     rot=(rnd.uniform(0, 1), rnd.uniform(0, 1), rnd.uniform(0, 3)))
for i in range(14):
    # A few stalagmite-ish spikes outside the walls.
    x = rnd.choice((-1, 1)) * rnd.uniform(13.2, 15)
    z = rnd.uniform(-9, 9)
    tube("Spire", [G(x, -2.5, z), G(x + rnd.uniform(-0.3, 0.3), rnd.uniform(0.5, 2.5), z)],
         [rnd.uniform(0.4, 0.7), 0.0], CLIFF, sides=6)

# ---------------------------------------------------------------- walls


def brick_wall(name, x0, x1, z, height, depth=0.9, axis="x", crenel=True, gaps=()):
    """Stacked bricks along X (or Z). `gaps` are (center, half_width) to leave open."""
    row_h = 0.42
    rows = max(1, round(height / row_h))
    length = abs(x1 - x0)
    for r in range(rows):
        pos = 0.0
        if r % 2:
            pos = -0.45
        while pos < length:
            bl = rnd.uniform(0.8, 1.35)
            a, b = max(pos, 0.0), min(pos + bl, length)
            pos += bl
            if b - a < 0.15:
                continue
            c = x0 + (a + b) / 2 * (1 if x1 > x0 else -1)
            if any(abs(c - gc) < gw for gc, gw in gaps):
                continue
            inset = rnd.uniform(-0.04, 0.04)
            y = r * row_h + row_h / 2
            size = (b - a - 0.05, depth + inset, row_h - 0.04)
            m = rnd.choice(WALL)
            if axis == "x":
                box(name, G(c, y, z), size, m, bevel=0.03, rot=(0, 0, rnd.uniform(-0.01, 0.01)))
            else:
                box(name, G(z, y, c), (size[1], size[0], size[2]), m, bevel=0.03)
    if crenel:
        top = rows * row_h
        n = int(length / 1.1)
        for i in range(n):
            c = x0 + (i + 0.5) * length / n * (1 if x1 > x0 else -1)
            if i % 2 or any(abs(c - gc) < gw + 0.3 for gc, gw in gaps):
                continue
            if axis == "x":
                box(name + "Crenel", G(c, top + 0.28, z), (0.7, depth + 0.1, 0.56), rnd.choice(WALL), bevel=0.04)
            else:
                box(name + "Crenel", G(z, top + 0.28, c), (depth + 0.1, 0.7, 0.56), rnd.choice(WALL), bevel=0.04)
        if axis == "x":
            box(name + "Cap", G((x0 + x1) / 2, top - 0.02, z), (length, depth + 0.2, 0.08), DARK)
        else:
            box(name + "Cap", G(z, top - 0.02, (x0 + x1) / 2), (depth + 0.2, length, 0.08), DARK)


brick_wall("NorthWall", -12.4, 12.4, -9.3, 2.9, gaps=[(0, 1.6)])
brick_wall("WestWall", -8.9, 8.5, -12.75, 2.1, axis="z")
brick_wall("EastWall", -8.9, 8.5, 12.75, 2.1, axis="z")
brick_wall("SouthWall", -12.4, 12.4, 9.15, 0.84, crenel=False, gaps=[(-4.5, 1.25), (4.5, 1.25)])

# Corner towers.
for cx, cz, hgt in ((-12.75, -9.3, 4.2), (12.75, -9.3, 4.2), (-12.75, 9.15, 2.2), (12.75, 9.15, 2.2)):
    cylinder("Tower", G(cx, hgt / 2, cz), 1.15, 1.25, hgt, WALL[0], segs=10)
    cylinder("TowerRim", G(cx, hgt + 0.1, cz), 1.35, 1.25, 0.25, DARK, segs=10)
    for i in range(5):
        a = i * 2 * math.pi / 5
        box("TowerMerlon", G(cx + math.cos(a) * 1.15, hgt + 0.45, cz + math.sin(a) * 1.15), (0.45, 0.45, 0.5),
            WALL[1], bevel=0.04, rot=(0, 0, -a))

# ---------------------------------------------------------------- hero door (north)
for sx in (-1, 1):
    box("DoorPillar", G(sx * 1.95, 1.8, -9.2), (0.9, 1.2, 3.6), WALL[1], bevel=0.06)
    box("DoorPillarBase", G(sx * 1.95, 0.25, -9.0), (1.15, 1.4, 0.5), DARK, bevel=0.05)
    ellipsoid("PillarSkull", G(sx * 1.95, 3.0, -8.58), (0.22, 0.2, 0.24), BONE, segs=10, rings=8)
    for k in (-1, 1):
        ellipsoid("PillarSkullEye", G(sx * 1.95 + k * 0.08, 3.04, -8.4), (0.05, 0.03, 0.05), RUNE, segs=6, rings=4)
# Arch of wedge stones over the door.
for i in range(9):
    a = math.pi * i / 8
    box("ArchStone", G(math.cos(a) * 1.75, 2.6 + math.sin(a) * 1.1, -9.15), (0.55, 1.1, 0.5), WALL[0], bevel=0.05,
        rot=(0, -(a - math.pi / 2), 0))
box("Keystone", G(0, 3.75, -8.95), (0.5, 0.7, 0.7), DARK, bevel=0.05)
ellipsoid("KeySkull", G(0, 3.75, -8.6), (0.3, 0.25, 0.3), BONE, segs=10, rings=8)
for k in (-1, 1):
    ellipsoid("KeySkullEye", G(k * 0.11, 3.8, -8.36), (0.07, 0.04, 0.07), RUNE, segs=6, rings=4)
    tube("KeySkullHorn", [G(k * 0.22, 3.95, -8.6), G(k * 0.5, 4.2, -8.6), G(k * 0.62, 4.0, -8.5)],
         [0.07, 0.05, 0.0], DARK, sides=6)
# Heavy wooden double door, slightly open, with iron bands and studs.
for sx in (-1, 1):
    box("DoorWing", G(sx * 0.72, 1.45, -9.05), (1.35, 0.18, 2.9), WOOD, bevel=0.02, rot=(0, 0, sx * 0.12))
    for z in (0.5, 1.4, 2.3):
        box("DoorBand", G(sx * 0.72, z, -8.95), (1.38, 0.08, 0.12), IRON, rot=(0, 0, sx * 0.12))
    for z in (0.5, 1.4, 2.3):
        for k in (-0.4, 0.0, 0.4):
            ellipsoid("DoorStud", G(sx * 0.72 + k, z, -8.9), (0.05, 0.05, 0.05), IRON, segs=6, rings=4)
box("DoorDark", G(0, 1.5, -9.35), (2.6, 0.2, 3.0), DOORWAY)
box("DoorStep", G(0, 0.06, -8.45), (3.4, 0.9, 0.16), DARK, bevel=0.04)

# ---------------------------------------------------------------- horde gates (south)
for gx in (-4.5, 4.5):
    for sx in (-1, 1):
        box("GatePillar", G(gx + sx * 1.2, 0.95, 9.15), (0.6, 1.1, 1.9), WALL[1], bevel=0.05)
        tube("GateHorn", [G(gx + sx * 1.2, 1.9, 9.0), G(gx + sx * 1.45, 2.4, 8.9), G(gx + sx * 1.35, 2.75, 9.05)],
             [0.12, 0.08, 0.0], BONE, sides=6)
    box("GateLintel", G(gx, 1.75, 9.15), (2.9, 1.0, 0.35), DARK, bevel=0.05)
    box("GatePit", G(gx, 0.7, 9.45), (1.9, 0.2, 1.4), DOORWAY)
    for k in range(5):
        tube("GateBar", [G(gx - 0.8 + k * 0.4, 1.55, 9.3), G(gx - 0.8 + k * 0.4, 0.9, 9.3)], [0.04, 0.04], IRON, sides=5)
    ellipsoid("GateSkull", G(gx, 1.82, 8.95), (0.2, 0.18, 0.2), BONE, segs=8, rings=6)

# ---------------------------------------------------------------- braziers (fire is a Godot node)
for bx, bz in ((-10.8, -7.2), (10.8, -7.2), (-11.4, 0.3), (11.4, 0.3), (-10.8, 7.3), (10.8, 7.3)):
    cylinder("BrazierBase", G(bx, 0.12, bz), 0.42, 0.5, 0.24, DARK, segs=8)
    cylinder("BrazierPost", G(bx, 0.85, bz), 0.12, 0.17, 1.3, IRON, segs=8)
    for i in range(3):
        a = i * 2 * math.pi / 3
        tube("BrazierLeg", [G(bx, 1.3, bz), G(bx + math.cos(a) * 0.45, 0.25, bz + math.sin(a) * 0.45)],
             [0.04, 0.05], IRON, sides=5)
    cylinder("BrazierBowl", G(bx, 1.68, bz), 0.6, 0.28, 0.35, IRON, segs=10)
    cylinder("BrazierCoals", G(bx, 1.82, bz), 0.5, 0.5, 0.06, COALS, segs=10)
    for i in range(6):
        a = i * 2 * math.pi / 6
        tube("BrazierSpike", [G(bx + math.cos(a) * 0.58, 1.84, bz + math.sin(a) * 0.58),
                              G(bx + math.cos(a) * 0.72, 2.12, bz + math.sin(a) * 0.72)], [0.05, 0.0], IRON, sides=4)

# ---------------------------------------------------------------- decoration
# Banners on the north wall.
for bx in (-7.0, 7.0):
    tube("BannerPole", [G(bx - 0.75, 2.7, -8.75), G(bx + 0.75, 2.7, -8.75)], [0.05, 0.05], IRON, sides=6)
    top_l, top_r = G(bx - 0.65, 2.68, -8.78), G(bx + 0.65, 2.68, -8.78)
    bot_l, bot_r, tip = G(bx - 0.65, 0.9, -8.78), G(bx + 0.65, 0.9, -8.78), G(bx, 0.45, -8.78)
    tri_sheet("Banner", [(top_l, top_r, bot_r), (top_l, bot_r, bot_l), (bot_l, bot_r, tip)], BANNER, thickness=0.03)
    # Gold horned sigil.
    ellipsoid("Sigil", G(bx, 1.75, -8.82), (0.22, 0.03, 0.22), GOLD, segs=12, rings=6)
    for k in (-1, 1):
        tube("SigilHorn", [G(bx + k * 0.15, 1.9, -8.82), G(bx + k * 0.35, 2.15, -8.82), G(bx + k * 0.3, 2.4, -8.82)],
             [0.05, 0.035, 0.0], GOLD, sides=5)
# Hanging chains on the side walls.
for cz in (-4.0, 4.0):
    for cx in (-12.25, 12.25):
        for i in range(8):
            ellipsoid("Chain", G(cx, 2.1 - i * 0.16, cz), (0.05, 0.03, 0.08), IRON, segs=6, rings=4,
                      rot=(0, 0, (i % 2) * math.pi / 2))
        cylinder("Shackle", G(cx, 0.75, cz), 0.12, 0.12, 0.08, IRON, segs=8, rot=(math.pi / 2, 0, 0))


def skull(x, z, s=1.0, rot=0.0):
    ellipsoid("Skull", G(x, 0.13 * s, z), (0.14 * s, 0.17 * s, 0.13 * s), BONE, segs=8, rings=6, rot=(0, 0, rot))
    for k in (-1, 1):
        ellipsoid("SkullEye", G(x + k * 0.05 * s, 0.15 * s, z + 0.14 * s), (0.035 * s, 0.03 * s, 0.035 * s), DARK,
                  segs=6, rings=4)


def bone(x, z, rot):
    a = G(x - math.cos(rot) * 0.3, 0.05, z - math.sin(rot) * 0.3)
    b = G(x + math.cos(rot) * 0.3, 0.05, z + math.sin(rot) * 0.3)
    tube("Bone", [a, b], [0.035, 0.035], BONE, sides=5)
    ellipsoid("BoneEnd", a, (0.06, 0.06, 0.05), BONE, segs=6, rings=4)
    ellipsoid("BoneEnd", b, (0.06, 0.06, 0.05), BONE, segs=6, rings=4)


for cx, cz in ((-11.0, -5.5), (11.2, 4.8), (-10.6, 5.0), (8.5, -7.8), (-8.0, -7.9), (11.0, -3.5)):
    for i in range(3):
        bone(cx + rnd.uniform(-0.6, 0.6), cz + rnd.uniform(-0.5, 0.5), rnd.uniform(0, math.pi))
    skull(cx + rnd.uniform(-0.3, 0.3), cz + rnd.uniform(-0.3, 0.3), rnd.uniform(0.9, 1.3), rnd.uniform(-0.6, 0.6))

# ---------------------------------------------------------------- merge by material and export
by_mat = {}
for o in list(lib.bpy.context.scene.objects):
    if o.type == "MESH" and o.data.materials:
        by_mat.setdefault(o.data.materials[0].name, []).append(o)
for name, objs in by_mat.items():
    obj = lib._join(objs, "Arena_" + name)
    lib.shade(obj, 30)

lib.export("arena")

if lib.arg("preview"):
    out = os.path.join(lib.ROOT, "..", "previews")
    lib.render_preview(os.path.join(out, "arena.png"), target=(0, 0, 0), dist=22, height=20, angle=0, samples=16, ground=False)
