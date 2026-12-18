"""Builds the dungeon from Kasper's Trellis models and floor/wall pictures.

Run from the project folder:   python tools/gen_dungeon.py
It (re)writes:
  models/props/<name>.tscn            one ready-to-use scene per prop (right size, standing on the ground)
  scenes/dungeon/wall_<type>.tscn     wall pieces (3 m wide, 3 m tall) with the wall pictures on the front
  assets/dungeon/floor_tiles.tres     the floor tiles for the GridMap (paint them in the editor!)
  scenes/arena.tscn                   the arena: floor, walls, gates, door, props, lights, lava

After that, scenes/arena.tscn is a normal scene: open it in Godot and move, add or delete
anything by hand. NOTE: running this script again overwrites scenes/arena.tscn, so only
run it again if you want to start over.
"""
import math, os, random, struct

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
random.seed(7)

def write(rel, text):
    path = os.path.join(ROOT, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    open(path, "w", encoding="utf-8").write(text)

def f(x):
    return f"{x:.4f}".rstrip("0").rstrip(".") if isinstance(x, float) else str(x)

def basis_y(deg, s=1.0):
    r = math.radians(deg); c, si = math.cos(r) * s, math.sin(r) * s
    # Godot Transform3D: basis columns written row by row (xx, xy, xz, yx, yy, yz, zx, zy, zz)
    return [c, 0, si, 0, s, 0, -si, 0, c]

def xform(pos, deg=0.0, s=1.0):
    b = basis_y(deg, s)
    return "Transform3D(" + ", ".join(f(float(v)) for v in b + list(pos)) + ")"

# --------------------------------------------------------------------------- props
# name: (height in meters, light) ; light = (color, energy, range, height fraction) or None
FIRE = (1.0, 0.55, 0.2)
PROPS = {
    "altar_with_book": (1.5, None), "barrels": (1.3, None), "big_pillar": (7.0, None),
    "big_skeleton_pile": (0.9, None), "broken_pillar": (3.2, None), "broken_wall": (2.5, None),
    "cage": (2.6, None), "campfire": (2.0, (FIRE, 2.4, 9.0, 0.85)), "candles": (1.4, ((1.0, 0.75, 0.4), 0.8, 4.0, 0.9)),
    "crates": (1.6, None), "door_and_gate": (4.6, None), "doorway": (4.5, None),
    "dragon_pillar": (5.5, ((1.0, 0.3, 0.1), 1.5, 6.0, 0.6)), "fire_pit": (1.3, (FIRE, 2.4, 9.0, 1.0)), "foot_trap": (0.35, None),
    "half_lava_wall": (1.6, ((1.0, 0.35, 0.05), 1.0, 4.0, 0.5)), "half_wall": (1.0, None), "jars": (1.1, None),
    "lava_wall": (2.5, ((1.0, 0.35, 0.05), 1.2, 5.0, 0.5)), "open_treasure": (1.2, ((1.0, 0.8, 0.3), 0.6, 3.0, 0.7)),
    "pillar": (4.5, None), "portal": (4.2, ((1.0, 0.25, 0.08), 2.5, 7.0, 0.45)), "rock_pile": (0.7, None),
    "rune_stone": (2.4, ((0.9, 0.15, 0.1), 0.5, 3.0, 0.6)), "shackles": (0.15, None), "skeleton_pile": (0.5, None),
    "skull_lamp": (0.9, ((1.0, 0.7, 0.35), 0.9, 4.0, 0.9)), "small_campfire": (0.6, (FIRE, 1.6, 6.0, 1.2)),
    "spike_tree": (1.6, None), "stairs": (1.6, None), "standing_coffin": (2.6, None),
    "standing_torch": (2.4, (FIRE, 2.0, 8.0, 0.95)), "thick_wall": (3.0, None), "throne": (3.6, None),
    "wall_grate": (2.5, None), "wall_lamp": (1.4, ((1.0, 0.6, 0.25), 1.6, 7.0, 0.4)),
    "wall_torch": (1.2, (FIRE, 1.8, 7.0, 0.95)), "weapon_rack": (2.2, None), "well": (1.0, None),
}

# Some Trellis models face sideways. Turn them (degrees around up) so their front faces +Z.
FACING = {"throne": -90}

def read_bboxes():
    """Bounding boxes of the prop .glb files (min/max corners), from tools/prop_bounds.txt."""
    out = {}
    for line in open(os.path.join(ROOT, "tools", "prop_bounds.txt"), encoding="utf-8"):
        parts = line.strip().split("|")
        if len(parts) == 3:
            out[parts[0]] = ([float(v) for v in parts[1].split(",")], [float(v) for v in parts[2].split(",")])
    return out

def make_props():
    bounds = read_bboxes()
    for name, (height, light) in PROPS.items():
        lo, hi = bounds[name]
        s = height / (hi[1] - lo[1])
        cx, cz = (lo[0] + hi[0]) / 2 * s, (lo[2] + hi[2]) / 2 * s
        offset = (-cx, -lo[1] * s, -cz)
        turn = FACING.get(name, 0)
        b = basis_y(turn)
        offset = (b[0] * offset[0] + b[2] * offset[2], offset[1], b[6] * offset[0] + b[8] * offset[2])
        nodes = [f'[node name="{name.title().replace("_", "")}" type="Node3D"]\n'
                 f'editor_description = "Prop from Trellis ({height} m tall). Move, turn and scale it freely."']
        ext = [f'[ext_resource type="PackedScene" path="res://assets/trellis/props/{name}.glb" id="1_glb"]']
        if light:
            ext.append('[ext_resource type="Script" path="res://scripts/fx/brazier_fire.gd" id="2_fire"]')
            nodes[0] += '\nscript = ExtResource("2_fire")\nbase_energy = ' + f(float(light[1]))
        nodes.append(f'[node name="Mesh" parent="." instance=ExtResource("1_glb")]\ntransform = {xform(offset, turn, s)}')
        if light:
            col, energy, rng, hfrac = light
            nodes.append(f'[node name="Light" type="OmniLight3D" parent="."]\n'
                         f'transform = {xform((0.0, height * hfrac, 0.0))}\n'
                         f'light_color = Color({col[0]}, {col[1]}, {col[2]}, 1)\nlight_energy = {energy}\n'
                         f'omni_range = {rng}\nomni_attenuation = 1.3')
        write(f"models/props/{name}.tscn", "[gd_scene format=3]\n\n" + "\n".join(ext) + "\n\n" + "\n\n".join(nodes) + "\n")

# --------------------------------------------------------------------------- walls
WALLS = ["wall_plain", "wall_chains", "wall_window"]

def make_walls():
    for w in WALLS:
        write(f"scenes/dungeon/{w}.tscn", f'''[gd_scene format=3]

[ext_resource type="Texture2D" path="res://assets/dungeon/textures/{w}.webp" id="1_tex"]
[ext_resource type="Texture2D" path="res://assets/dungeon/textures/wall_plain.webp" id="2_tex"]

[sub_resource type="StandardMaterial3D" id="front_mat"]
albedo_texture = ExtResource("1_tex")
roughness = 0.95

[sub_resource type="QuadMesh" id="front"]
size = Vector2(3, 3)

[sub_resource type="StandardMaterial3D" id="body_mat"]
albedo_color = Color(0.45, 0.45, 0.48, 1)
albedo_texture = ExtResource("2_tex")
uv1_scale = Vector3(1, 0.35, 1)
roughness = 0.95

[sub_resource type="BoxMesh" id="body"]
size = Vector3(3, 3, 1)

[node name="{w.title().replace("_", "")}" type="Node3D"]
editor_description = "A wall piece: 3 m wide, 3 m tall. The picture faces forward (+Z, the blue arrow). Snap pieces 3 m apart."

[node name="Front" type="MeshInstance3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 1.5, 0.01)
mesh = SubResource("front")
surface_material_override/0 = SubResource("front_mat")

[node name="Body" type="MeshInstance3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 1.5, -0.5)
mesh = SubResource("body")
surface_material_override/0 = SubResource("body_mat")
''')

# --------------------------------------------------------------------------- floor tiles (MeshLibrary)
TILES = ["floor_plain", "floor_cross", "floor_rune", "floor_moss", "floor_lava", "floor_grate"]

def make_tile_library():
    ext, subs, items = [], [], []
    for i, t in enumerate(TILES):
        ext.append(f'[ext_resource type="Texture2D" path="res://assets/dungeon/textures/{t}.webp" id="t{i}"]')
        mat = f'[sub_resource type="StandardMaterial3D" id="m{i}"]\nalbedo_texture = ExtResource("t{i}")\nroughness = 0.9'
        if t == "floor_lava":
            mat += f'\nemission_enabled = true\nemission = Color(1, 0.3, 0.05, 1)\nemission_energy_multiplier = 0.7\nemission_operator = 1\nemission_texture = ExtResource("t{i}")'
        subs.append(mat)
        subs.append(f'[sub_resource type="PlaneMesh" id="p{i}"]\nmaterial = SubResource("m{i}")\nsize = Vector2(3, 3)')
        items.append(f'item/{i}/name = "{t}"\nitem/{i}/mesh = SubResource("p{i}")\nitem/{i}/mesh_transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0)\nitem/{i}/shapes = []')
    write("assets/dungeon/floor_tiles.tres", '[gd_resource type="MeshLibrary" format=3]\n\n' + "\n".join(ext) + "\n\n" + "\n\n".join(subs) + "\n\n[resource]\n" + "\n".join(items) + "\n")

def cell_ints(x, y, z, item, rot):
    def s32(v): return struct.unpack("<i", struct.pack("<I", v & 0xFFFFFFFF))[0]
    return [s32((x & 0xFFFF) | ((y & 0xFFFF) << 16)), s32(z & 0xFFFF), s32(item | (rot << 16))]

# --------------------------------------------------------------------------- arena
HX, HZ = 27.0, 18.0          # half size of the floor (walls stand right outside)
SOUTH_GATES = [-10.5, 10.5]  # x of the two gates in the south wall
SOUTH_WALL_SCALE = 0.35      # the south wall is this much of full height (camera looks over it)
HALL_N = -36.0               # z of the far north wall of the big hall around the arena
HALL_X = 46.0                # x of the far west/east walls of the big hall
LAVA_TRENCH_Z = -24.5        # z of the glowing lava trench behind the north wall
SIDE_GATE_Z = 1.5            # z of the gates in the west and east walls
Y_ROTATIONS = [0, 16, 10, 22]  # GridMap orientations that only turn around the up axis

def make_arena():
    ext = {}
    def res(path, kind="PackedScene"):
        if path not in ext:
            ext[path] = (f"{len(ext) + 1}_r", kind)
        return ext[path][0]
    nodes = []
    def inst(name, path, pos, deg=0.0, s=1.0, parent="."):
        nodes.append(f'[node name="{name}" parent="{parent}" instance=ExtResource("{res(path)}")]\ntransform = {xform(pos, deg, s)}')
    def group(name, desc):
        nodes.append(f'[node name="{name}" type="Node3D" parent="."]\neditor_description = "{desc}"')

    # Floor tiles (GridMap: select the Floor node and paint tiles in the editor)
    cells = []
    for ix in range(int(-HX // 3), int(HX // 3)):
        for iz in range(int(-HZ // 3), int(HZ // 3)):
            r = random.random()
            item = 0 if r < 0.6 else 1 if r < 0.74 else 2 if r < 0.84 else 3 if r < 0.94 else 4 if r < 0.975 else 5
            if ix in (-1, 0) and iz in (-1, 0):
                item = 0  # under the demon seal
            cells += cell_ints(ix, 0, iz, item, random.choice(Y_ROTATIONS))
    lib = res("res://assets/dungeon/floor_tiles.tres", "MeshLibrary")
    nodes.append(f'[node name="Floor" type="GridMap" parent="."]\neditor_description = "The floor. Select it and paint tiles from the panel at the bottom (floor_tiles.tres)."\n'
                 f'mesh_library = ExtResource("{lib}")\ncell_size = Vector3(3, 1, 3)\ncell_center_y = false\n'
                 'data = {\n"cells": PackedInt32Array(' + ", ".join(str(v) for v in cells) + ')\n}')
    nodes.append('[node name="DemonSeal" type="MeshInstance3D" parent="."]\neditor_description = "The big demon seal in the middle of the arena."\n'
                 'transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0.01, 0)\nmesh = SubResource("seal_mesh")')

    def low_wall(name, path, pos):
        b = basis_y(180)
        b[1], b[4], b[7] = b[1] * SOUTH_WALL_SCALE, b[4] * SOUTH_WALL_SCALE, b[7] * SOUTH_WALL_SCALE
        t = "Transform3D(" + ", ".join(f(float(v)) for v in b + list(pos)) + ")"
        nodes.append(f'[node name="{name}" parent="Walls" instance=ExtResource("{res(path)}")]\ntransform = {t}')

    # Walls
    group("Walls", "Wall pieces (scenes/dungeon/wall_*.tscn), 3 m apart. Duplicate or swap them freely.")
    def wall_type(i):
        r = random.random()
        return "wall_chains" if r < 0.18 else "wall_window" if r < 0.3 else "wall_plain"
    n = 0
    for k in range(int(2 * HX / 3)):
        x = -HX + 1.5 + 3 * k
        if abs(x) > 3.0:  # north wall, door in the middle
            inst(f"North{n}", f"res://scenes/dungeon/{wall_type(k)}.tscn", (x, 0.0, -HZ), 0, parent="Walls"); n += 1
        if all(abs(x - g) > 0.1 for g in SOUTH_GATES):
            # The south wall is low, so the camera can look over it.
            low_wall(f"South{n}", f"res://scenes/dungeon/{wall_type(k)}.tscn", (x, 0.0, HZ)); n += 1
    for k in range(int(2 * HZ / 3)):
        z = -HZ + 1.5 + 3 * k
        if abs(z - SIDE_GATE_Z) > 0.1:
            inst(f"West{n}", f"res://scenes/dungeon/{wall_type(k)}.tscn", (-HX, 0.0, z), 90, parent="Walls"); n += 1
            inst(f"East{n}", f"res://scenes/dungeon/{wall_type(k)}.tscn", (HX, 0.0, z), -90, parent="Walls"); n += 1

    # Gates, door and corners
    group("Gates", "Where the hordes come in (portals) and the hero's door. Gameplay positions are in scripts/arena.gd.")
    P = "res://models/props/"
    inst("HeroDoor", P + "door_and_gate.tscn", (0.0, 0.0, -HZ - 0.3), 0, 1.3, "Gates")
    for i, gx in enumerate(SOUTH_GATES):
        inst(f"PortalSouth{i + 1}", P + "portal.tscn", (gx, 0.0, HZ + 0.2), 0, 1.0, "Gates")  # faces the camera
    inst("PortalWest", P + "portal.tscn", (-HX - 0.2, 0.0, SIDE_GATE_Z), 90, 1.0, "Gates")
    inst("PortalEast", P + "portal.tscn", (HX + 0.2, 0.0, SIDE_GATE_Z), -90, 1.0, "Gates")
    for i, (sx, sz) in enumerate([(-1, -1), (1, -1), (-1, 1), (1, 1)]):
        inst(f"CornerPillar{i + 1}", P + "big_pillar.tscn", (sx * (HX + 0.3), 0.0, sz * (HZ + 0.3)), 0, 1.0, "Gates")
    for sx in (-1, 1):
        inst(f"DoorPillar{'L' if sx < 0 else 'R'}", P + "dragon_pillar.tscn", (sx * 4.0, 0.0, -HZ + 0.6), 0, 1.0, "Gates")

    # Lights along the walls (torches with a flickering light)
    group("Lights", "Torches and fires. Each has its own light.")
    k = 0
    for x in (-23.5, -17.5, 17.5, 23.5):
        inst(f"TorchN{k}", P + "wall_torch.tscn", (x, 1.4, -HZ + 0.25), 0, 1.0, "Lights"); k += 1
    for z in (-12.0, 10.5):
        inst(f"TorchW{k}", P + "wall_torch.tscn", (-HX + 0.25, 1.4, z), 90, 1.0, "Lights"); k += 1
        inst(f"TorchE{k}", P + "wall_torch.tscn", (HX - 0.25, 1.4, z), -90, 1.0, "Lights"); k += 1
    for (x, z) in [(-24.5, -15.5), (24.5, -15.5), (-24.5, 15.5), (24.5, 15.5)]:
        inst(f"FirePit{k}", P + "fire_pit.tscn", (x, 0.0, z), random.uniform(0, 360), 1.0, "Lights"); k += 1
    for (x, z) in [(-8.0, -15.8), (8.0, -15.8), (-14.0, 15.8), (14.0, 15.8), (-25.0, -5.0), (25.0, -5.0), (-25.0, 8.5), (25.0, 8.5)]:
        inst(f"StandingTorch{k}", P + "standing_torch.tscn", (x, 0.0, z), 0, 1.0, "Lights"); k += 1

    # Decoration along the walls (not in the middle, so the fight has room)
    group("Props", "Decoration. Drag more props in from models/props/ and place them anywhere.")
    # The camera looks north, so the showpieces (throne, altar, treasure) stand by the
    # north wall facing the camera. Low and plain things go by the low south wall.
    deco = [
        ("throne", (-13.0, 0.0, -HZ + 1.6), 0), ("altar_with_book", (13.0, 0.0, -HZ + 1.4), 0),
        ("candles", (-15.8, 0.0, -HZ + 1.0), 0), ("candles", (-10.2, 0.0, -HZ + 1.0), 0),
        ("candles", (15.4, 0.0, -HZ + 1.0), 0), ("skull_lamp", (10.5, 0.0, -HZ + 0.9), 0), ("open_treasure", (17.6, 0.0, -HZ + 1.3), -20),
        ("spike_tree", (-6.5, 0.0, -HZ + 1.3), 0), ("spike_tree", (6.5, 0.0, -HZ + 1.3), 0),
        ("rune_stone", (-20.0, 0.0, -HZ + 1.2), 10), ("rune_stone", (20.0, 0.0, -HZ + 1.2), -10),
        ("weapon_rack", (-4.0, 0.0, HZ - 0.8), 180), ("weapon_rack", (4.0, 0.0, HZ - 0.8), 180),
        ("cage", (-17.0, 0.0, HZ - 1.0), 200), ("standing_coffin", (17.0, 0.0, HZ - 0.7), 180),
        ("barrels", (-25.3, 0.0, -10.0), 0), ("crates", (-25.2, 0.0, 12.5), 30), ("jars", (25.3, 0.0, 12.0), 0),
        ("barrels", (25.3, 0.0, -9.5), 0), ("big_skeleton_pile", (-22.0, 0.0, HZ - 1.3), 0), ("skeleton_pile", (22.0, 0.0, HZ - 1.2), 60),
        ("well", (-25.0, 0.0, -1.5), 0), ("broken_pillar", (25.0, 0.0, -1.8), 0),
        ("shackles", (-7.0, 0.05, HZ - 0.5), 0), ("shackles", (7.0, 0.05, HZ - 0.5), 0),
        ("standing_coffin", (-25.6, 0.0, 4.6), 90), ("standing_coffin", (25.6, 0.0, 4.6), -90),
    ]
    # Small stuff scattered over the floor (low, so units walking over it looks fine)
    for i in range(22):
        while True:
            x, z = random.uniform(-HX + 3, HX - 3), random.uniform(-HZ + 3, HZ - 3)
            if abs(x) > 5 or abs(z) > 5:
                break
        deco.append((random.choice(["skeleton_pile", "rock_pile", "rock_pile", "shackles", "big_skeleton_pile"]), (x, 0.0, z), random.uniform(0, 360)))
    for i, (name, pos, deg) in enumerate(deco):
        inst(f"{name.title().replace('_', '')}{i}", P + f"{name}.tscn", pos, deg, 1.0, "Props")

    # The deep dungeon around the arena: a huge dark hall with giant pillars,
    # far walls, a lava trench and a few lonely fires. Seen at the top and sides of the screen.
    group("Surroundings", "The dark dungeon hall around the arena. Only for looks: move, add or delete anything.")
    W = "res://scenes/dungeon/"
    k = 0
    for row in range(2):  # far north wall, two rows of giant wall pieces (9 m each)
        for i in range(11):
            x = -45.0 + 9.0 * i
            kind = "wall_window" if (i in (2, 8) and row == 1) else "wall_chains" if (i % 3 == 1) else "wall_plain"
            inst(f"HallNorth{k}", W + f"{kind}.tscn", (x, 9.0 * row, HALL_N), 0, 3.0, "Surroundings"); k += 1
    for row in range(2):  # far west and east walls
        for i in range(8):
            z = HALL_N + 4.5 + 9.0 * i
            kind = "wall_chains" if (i % 3 == 1) else "wall_plain"
            inst(f"HallWest{k}", W + f"{kind}.tscn", (-HALL_X, 9.0 * row, z), 90, 3.0, "Surroundings"); k += 1
            inst(f"HallEast{k}", W + f"{kind}.tscn", (HALL_X, 9.0 * row, z), -90, 3.0, "Surroundings"); k += 1
    # Giant pillars holding up the darkness
    pillars = [(x, HALL_N + 6.0) for x in (-36.0, -22.0, 22.0, 36.0)] + \
              [(sx * (HALL_X - 6.0), z) for sx in (-1, 1) for z in (-16.0, -2.0, 12.0, 26.0)]
    for i, (x, z) in enumerate(pillars):
        name = "broken_pillar" if i in (2, 7) else "big_pillar"
        inst(f"GiantPillar{i}", P + f"{name}.tscn", (x, 0.0, z), random.uniform(0, 360), 2.2 if name == "big_pillar" else 2.6, "Surroundings")
    # The way down to the deeper dark: a doorway in the far wall, glowing red
    inst("DeepDoorway", P + "doorway.tscn", (0.0, 0.0, HALL_N + 0.8), 0, 2.4, "Surroundings")
    inst("DeepStairs", P + "stairs.tscn", (0.0, 0.0, HALL_N + 5.0), 0, 2.0, "Surroundings")
    for sx in (-1, 1):
        inst(f"DeepDragon{'L' if sx < 0 else 'R'}", P + "dragon_pillar.tscn", (sx * 7.5, 0.0, HALL_N + 2.0), 0, 1.6, "Surroundings")
    # Lonely fires far away (each has its own flickering light)
    for i, (x, z) in enumerate([(-30.0, HALL_N + 3.0), (30.0, HALL_N + 3.0), (-HALL_X + 3.0, -9.0), (HALL_X - 3.0, -9.0),
                                (-HALL_X + 3.0, 19.0), (HALL_X - 3.0, 19.0), (-12.0, HALL_N + 3.0), (12.0, HALL_N + 3.0)]):
        inst(f"FarFire{i}", P + "fire_pit.tscn", (x, 0.0, z), random.uniform(0, 360), 1.3, "Surroundings")
    # Ruins, bones and hanging cages
    ruins = [("broken_wall", (-17.0, -25.5), 10), ("broken_wall", (19.0, -27.0), 170), ("half_lava_wall", (-33.0, -12.0), 80),
             ("lava_wall", (34.0, 6.0), -90), ("half_wall", (-34.0, 18.0), 90), ("thick_wall", (33.0, -20.0), -80),
             ("big_skeleton_pile", (-8.0, -27.5), 0), ("big_skeleton_pile", (31.0, 14.0), 40), ("skeleton_pile", (-31.5, 4.0), 0),
             ("rock_pile", (-26.0, -22.0), 0), ("rock_pile", (8.0, -29.0), 90), ("rock_pile", (36.0, -4.0), 0),
             ("standing_coffin", (-40.0, -20.0), 90), ("standing_coffin", (-40.0, -15.0), 90), ("standing_coffin", (40.0, 2.0), -90),
             ("wall_grate", (-25.0, HALL_N + 0.6), 0), ("wall_grate", (25.0, HALL_N + 0.6), 0)]
    for i, (name, (x, z), deg) in enumerate(ruins):
        inst(f"Ruin{i}", P + f"{name}.tscn", (x, 0.0, z), deg, 1.5, "Surroundings")
    for i, (x, y, z) in enumerate([(-15.0, 6.5, -23.0), (-9.0, 8.0, -29.0), (16.0, 7.0, -24.0), (-33.0, 7.5, 0.0), (33.0, 6.0, 10.0)]):
        inst(f"HangingCage{i}", P + "cage.tscn", (x, y, z), random.uniform(0, 360), 1.2, "Surroundings")

    # Embers and the dark hall floor
    head = "[gd_scene format=3]\n\n" + "\n".join(
        f'[ext_resource type="{kind}" path="{p}" id="{rid}"]' for p, (rid, kind) in ext.items())
    head += '\n[ext_resource type="Script" path="res://scripts/fx/lava_flow.gd" id="lava_script"]\n'
    subs = f'''
[sub_resource type="StandardMaterial3D" id="seal_mat"]
albedo_texture = ExtResource("seal_tex")
roughness = 0.85

[sub_resource type="PlaneMesh" id="seal_mesh"]
material = SubResource("seal_mat")
size = Vector2(6, 6)

[sub_resource type="StandardMaterial3D" id="hall_floor_mat"]
albedo_color = Color(0.6, 0.54, 0.58, 1)
albedo_texture = ExtResource("hall_tex")
uv1_scale = Vector3({f(2 * HALL_X / 3.0)}, {f(80.0 / 3.0)}, 1)
roughness = 0.95

[sub_resource type="PlaneMesh" id="hall_floor_mesh"]
size = Vector2({f(2 * HALL_X)}, 80)

[sub_resource type="PlaneMesh" id="trench_mesh"]
size = Vector2({f(2 * HALL_X)}, 1.8)

[sub_resource type="FastNoiseLite" id="lava_noise"]
noise_type = 3
frequency = 0.02
fractal_octaves = 4

[sub_resource type="Gradient" id="lava_grad"]
offsets = PackedFloat32Array(0, 0.45, 0.65, 1)
colors = PackedColorArray(0.03, 0.0, 0.0, 1, 0.3, 0.02, 0.0, 1, 0.85, 0.22, 0.01, 1, 1.0, 0.6, 0.15, 1)

[sub_resource type="NoiseTexture2D" id="lava_tex"]
width = 512
height = 512
seamless = true
color_ramp = SubResource("lava_grad")
noise = SubResource("lava_noise")

[sub_resource type="StandardMaterial3D" id="trench_mat"]
albedo_color = Color(0.15, 0.02, 0.0, 1)
emission_enabled = true
emission_energy_multiplier = 0.7
emission_texture = SubResource("lava_tex")
uv1_scale = Vector3(14, 0.3, 1)
roughness = 0.4

[sub_resource type="StandardMaterial3D" id="ember_mat"]
shading_mode = 0
vertex_color_use_as_albedo = true
billboard_mode = 3
particles_anim_h_frames = 1
particles_anim_v_frames = 1

[sub_resource type="QuadMesh" id="ember_mesh"]
material = SubResource("ember_mat")
size = Vector2(0.07, 0.07)

[sub_resource type="Gradient" id="ember_grad"]
offsets = PackedFloat32Array(0, 0.2, 0.8, 1)
colors = PackedColorArray(1, 0.6, 0.1, 0, 1, 0.55, 0.1, 1, 1, 0.25, 0.05, 1, 1, 0.1, 0.0, 0)
'''
    head += '[ext_resource type="Texture2D" path="res://assets/dungeon/textures/floor_demon_seal.webp" id="seal_tex"]\n'
    head += '[ext_resource type="Texture2D" path="res://assets/dungeon/textures/floor_plain.webp" id="hall_tex"]\n'
    root = f'''[node name="Arena" type="Node3D"]
editor_description = "The look of the arena, built from Kasper's Trellis models and pictures (tools/gen_dungeon.py made the first version). Purely visual: the walkable size, the hero door and the horde gates are in scripts/arena.gd."

[node name="HallFloor" type="MeshInstance3D" parent="."]
editor_description = "The dark stone floor of the big hall around the arena."
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, -0.03, {f(HALL_N + 40.0)})
mesh = SubResource("hall_floor_mesh")
surface_material_override/0 = SubResource("hall_floor_mat")

[node name="LavaTrench" type="MeshInstance3D" parent="."]
editor_description = "A glowing lava trench behind the north wall."
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0.0, {f(LAVA_TRENCH_Z)})
cast_shadow = 0
mesh = SubResource("trench_mesh")
surface_material_override/0 = SubResource("trench_mat")
script = ExtResource("lava_script")

[node name="Glow0" type="OmniLight3D" parent="LavaTrench"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, -30, 1.5, 0)
light_color = Color(1, 0.35, 0.1, 1)
light_energy = 1.0
omni_range = 11.0

[node name="Glow1" type="OmniLight3D" parent="LavaTrench"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 1.5, 0)
light_color = Color(1, 0.35, 0.1, 1)
light_energy = 1.0
omni_range = 11.0

[node name="Glow2" type="OmniLight3D" parent="LavaTrench"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 30, 1.5, 0)
light_color = Color(1, 0.35, 0.1, 1)
light_energy = 1.0
omni_range = 11.0

[node name="Embers" type="CPUParticles3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0.2, 0)
amount = 220
lifetime = 7.0
preprocess = 7.0
mesh = SubResource("ember_mesh")
emission_shape = 3
emission_box_extents = Vector3({f(HX)}, 0.5, {f(HZ)})
direction = Vector3(0, 1, 0)
spread = 25.0
gravity = Vector3(0.15, 0.25, 0)
initial_velocity_min = 0.3
initial_velocity_max = 0.9
color_ramp = SubResource("ember_grad")
'''
    write("scenes/arena.tscn", head + subs + "\n" + root + "\n" + "\n\n".join(nodes) + "\n")

if __name__ == "__main__":
    make_props(); make_walls(); make_tile_library(); make_arena()
    print("dungeon written")
