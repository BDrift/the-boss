"""Renders the 2D sprites from the 3D figures and props, with Blender.

EASY WAY: double-click  tools/sprites/render_sprites.bat
(or in a terminal, from the project folder:
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --factory-startup -P tools/sprites/render_sprites.py
 and add  -- --only hero,imp   to render just some figures, or  -- --props-only  /  -- --figures-only)

It uses the SAME files and numbers as the 3D game, so you never have to set anything twice:
  - the figures: models/trellis/<name>.tscn says which .glb to use, how big it is and where the
    feet are. If that .glb has a skeleton with "idle", "walk" and "attack" animations, every
    animation is rendered frame by frame. Change the .glb in the 3D game -> run this again.
  - the camera angle: the Camera3D in scenes/main.tscn (the 3D game's camera).
  - the props: models/props/<name>.tscn (size) and where they stand in scenes/arena.tscn.

What comes out (inside the 2D project, so the 2D game uses it at once):
  2d/sprites/figures/<name>/idle.webp, walk.webp, attack.webp   one row per direction (8 rows),
                                                             one column per animation frame
  2d/sprites/figures/<name>/sprite.json                      frame size, where the feet are, speeds
  2d/sprites/props/<name>_<n>.webp  and  2d/sprites/props/props.json   the props and where they stand

Direction rows: row 0 looks down (towards you), row 1 down-right, row 2 right, row 3 up-right,
row 4 up (away from you), row 5 up-left, row 6 left, row 7 down-left.
The 2D script (2d/scripts/sprite_model.gd) picks the row from the way the unit looks.
"""
import bpy
import json
import math
import os
import re
import shutil
import sys
import tempfile
import time

import numpy as np
from mathutils import Matrix, Vector

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "2d", "sprites")

# ----------------------------------------------------------------------------- settings
## Pixels per meter in the sprite pictures. The 2D game shows 48 pixels per meter and zooms in
## 1.25x, so 80 keeps the figures sharp. Higher = sharper but bigger files.
PPM = 80
## The figures to render: the names of the scenes in models/trellis/.
FIGURES = ["boss", "hero", "imp", "minion", "brute", "gargoyle"]
## Frames per animation. Animations the .glb doesn't have are skipped.
ANIMS = {"idle": 8, "walk": 10, "attack": 10}
## Looping animations (the last frame flows into the first).
LOOPING = {"idle", "walk"}
## 8 directions. Direction i looks at angle i * 45 degrees, where 0 = down on the screen
## (towards you), 90 = right, 180 = up (away from you), 270 = left.
DIRECTIONS = 8
## How much room the figure gets around itself while rendering (attacks reach out).
FIGURE_ROOM = 1.7
## Light: how strong the main light (from the top left) and the ambient light are.
SUN_ENERGY = 4.5
AMBIENT = 1.0
## Anti-aliasing samples (higher = smoother edges, slower).
SAMPLES = 16
## Picture quality of the saved sprites (WebP, 0-100). 90 looks the same as the original and is
## about 9 times smaller than PNG. 100 = lossless (3 times smaller than PNG).
WEBP_QUALITY = 90

# Godot (x, y, z) -> Blender (x, -z, y). Both are right-handed with an "up" axis.
G2B = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))


# ----------------------------------------------------------------------------- reading Godot scenes
def res_path(res: str) -> str:
    return os.path.join(ROOT, res.replace("res://", "").replace("/", os.sep))


def read_tscn(rel: str) -> dict:
    """A small .tscn reader: ext_resources by id, and nodes with their properties."""
    ext, nodes, cur = {}, [], None
    for line in open(os.path.join(ROOT, rel), encoding="utf-8"):
        line = line.rstrip("\n")
        if line.startswith("[ext_resource"):
            m_id = re.search(r'id="([^"]+)"', line)
            m_path = re.search(r'path="([^"]+)"', line)
            if m_id and m_path:
                ext[m_id.group(1)] = m_path.group(1)
            cur = None
        elif line.startswith("[node"):
            attrs = dict(re.findall(r'(\w+)=("[^"]*"|\w+\([^)]*\))', line))
            cur = {k: v.strip('"') for k, v in attrs.items()}
            cur["props"] = {}
            inst = re.search(r'instance=ExtResource\("([^"]+)"\)', line)
            cur["instance"] = ext.get(inst.group(1)) if inst else None
            nodes.append(cur)
        elif line.startswith("["):
            cur = None
        elif cur is not None and " = " in line:
            key, value = line.split(" = ", 1)
            cur["props"][key.strip()] = value.strip()
    return {"ext": ext, "nodes": nodes}


def node_path(node: dict) -> str:
    parent = node.get("parent")
    if parent is None:
        return "."
    return node["name"] if parent == "." else parent + "/" + node["name"]


def godot_transform(text) -> Matrix:
    """Transform3D(xx, xy, xz, yx, yy, yz, zx, zy, zz, ox, oy, oz): the basis is written row by row."""
    if not text:
        return Matrix.Identity(4)
    inside = text[text.index("(") + 1:text.rindex(")")]
    v = [float(x) for x in inside.split(",")]
    return Matrix(((v[0], v[1], v[2], v[9]), (v[3], v[4], v[5], v[10]), (v[6], v[7], v[8], v[11]), (0, 0, 0, 1)))


def to_float(text, default: float) -> float:
    try:
        return float(text)
    except (TypeError, ValueError):
        return default


# ----------------------------------------------------------------------------- Blender scene
def camera_direction() -> Vector:
    """The 3D game's camera looks along its -Z axis. Returns that direction in Blender space."""
    scene = read_tscn("scenes/main.tscn")
    for node in scene["nodes"]:
        if node.get("type") == "Camera3D":
            basis = godot_transform(node["props"].get("transform")).to_3x3()
            forward = -(basis @ Vector((0, 0, 1)))
            return (G2B.to_3x3() @ forward).normalized()
    pitch = math.radians(55.0)
    return Vector((0, math.cos(pitch), -math.sin(pitch)))


def new_scene(view_dir: Vector):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    for engine in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
        try:
            scene.render.engine = engine
            break
        except TypeError:
            continue
    try:
        scene.eevee.taa_render_samples = SAMPLES
    except AttributeError:
        pass
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.resolution_percentage = 100
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"

    world = bpy.data.worlds.new("World")
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs[0].default_value = (0.42, 0.40, 0.46, 1.0)
    bg.inputs[1].default_value = AMBIENT
    scene.world = world

    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy = SUN_ENERGY
    sun.data.color = (1.0, 0.93, 0.85)
    # From the top left, a bit from the front (like the 3D game's main light).
    sun.rotation_euler = (math.radians(40), math.radians(-30), math.radians(-35))
    scene.collection.objects.link(sun)
    rim = bpy.data.objects.new("Rim", bpy.data.lights.new("Rim", "SUN"))
    rim.data.energy = 1.4
    rim.data.color = (1.0, 0.55, 0.35)  # warm fire light from behind, like the dungeon braziers
    rim.rotation_euler = (math.radians(-55), 0.0, math.radians(20))
    scene.collection.objects.link(rim)

    cam = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    cam.data.type = "ORTHO"
    cam.data.clip_start = 0.1
    cam.data.clip_end = 400.0
    cam.rotation_euler = view_dir.to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(cam)
    scene.camera = cam
    return scene, cam


def import_glb(path: str, godot_xform: Matrix) -> bpy.types.Object:
    """Imports a .glb and puts it under an empty "Turntable" with the Godot transform applied."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    # The importer sometimes adds a helper sphere without material: not part of the model.
    for o in list(new):
        if o.type == "MESH" and len(o.data.materials) == 0 and o.find_armature() is None:
            new.remove(o)
            bpy.data.objects.remove(o, do_unlink=True)
    turntable = bpy.data.objects.new("Turntable", None)
    bpy.context.scene.collection.objects.link(turntable)
    holder = bpy.data.objects.new("GodotTransform", None)
    bpy.context.scene.collection.objects.link(holder)
    holder.parent = turntable
    holder.matrix_basis = G2B @ godot_xform @ G2B.inverted()
    for o in new:
        if o.parent is None:
            o.parent = holder
    bpy.context.view_layer.update()
    return turntable


def mesh_points(objects) -> list:
    pts = []
    for o in objects:
        if o.type == "MESH":
            pts += [o.matrix_world @ Vector(c) for c in o.bound_box]
    return pts


def frame_camera(scene, cam, points, room: float = 1.0) -> None:
    """Points the camera at the middle of the points and makes it big enough (square picture)."""
    rot = cam.rotation_euler.to_matrix()
    right, up, fwd = rot.col[0], rot.col[1], -rot.col[2]
    rs = [p.dot(right) for p in points]
    us = [p.dot(up) for p in points]
    half = max(max(rs) - min(rs), max(us) - min(us)) * 0.5 * room + 0.15
    center = right * (max(rs) + min(rs)) * 0.5 + up * (max(us) + min(us)) * 0.5
    cam.location = center - fwd * 150.0
    cam.data.ortho_scale = half * 2.0
    size = int(math.ceil(half * 2.0 * PPM))
    scene.render.resolution_x = size
    scene.render.resolution_y = size


def origin_pixel(scene, cam, point=Vector((0, 0, 0))):
    """Where a 3D point lands in the picture, in pixels from the top left."""
    rot = cam.rotation_euler.to_matrix()
    right, up = rot.col[0], rot.col[1]
    half = cam.data.ortho_scale * 0.5
    d = point - cam.location
    u = (d.dot(right) + half) / (2 * half)
    v = (d.dot(up) + half) / (2 * half)
    return u * scene.render.resolution_x, (1.0 - v) * scene.render.resolution_y


def render_to_array(scene, tmp_dir: str, name: str) -> np.ndarray:
    """Renders one picture and returns it as an array (height, width, 4) of bytes, top row first."""
    path = os.path.join(tmp_dir, name + ".png")
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    img = bpy.data.images.load(path)
    w, h = img.size
    px = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(px)
    bpy.data.images.remove(img)
    arr = np.flipud(px.reshape(h, w, 4))
    return np.clip(arr * 255.0 + 0.5, 0, 255).astype(np.uint8)


def alpha_box(arr: np.ndarray):
    ys, xs = np.nonzero(arr[:, :, 3] > 2)
    if len(xs) == 0:
        return None
    return xs.min(), ys.min(), xs.max() + 1, ys.max() + 1


def union(a, b):
    if a is None:
        return b
    if b is None:
        return a
    return min(a[0], b[0]), min(a[1], b[1]), max(a[2], b[2]), max(a[3], b[3])


def save_image(arr: np.ndarray, path: str) -> None:
    """Saves a picture (WebP for .webp, else PNG)."""
    h, w = arr.shape[:2]
    img = bpy.data.images.new(os.path.basename(path), w, h, alpha=True)
    img.pixels.foreach_set((np.flipud(arr).astype(np.float32) / 255.0).ravel())
    if path.endswith(".webp"):
        scene = bpy.context.scene
        settings = scene.render.image_settings
        old = (settings.file_format, settings.quality)
        settings.file_format = "WEBP"
        settings.color_mode = "RGBA"
        settings.quality = WEBP_QUALITY
        img.save_render(path, scene=scene)
        settings.file_format, settings.quality = old
    else:
        img.filepath_raw = path
        img.file_format = "PNG"
        img.save()
    bpy.data.images.remove(img)


# ----------------------------------------------------------------------------- figures
def figure_info(kind: str) -> dict:
    scene = read_tscn(f"models/trellis/{kind}.tscn")
    root = scene["nodes"][0]["props"]
    glb, xform = None, Matrix.Identity(4)
    parents = {".": Matrix.Identity(4)}
    for node in scene["nodes"][1:]:
        parent_xform = parents.get(node.get("parent", "."), Matrix.Identity(4))
        here = parent_xform @ godot_transform(node["props"].get("transform"))
        parents[node_path(node)] = here
        if node["instance"] and node["instance"].endswith((".glb", ".gltf")):
            glb, xform = node["instance"], here
    return {
        "glb": glb,
        "xform": xform,
        "walk_reference_speed": to_float(root.get("walk_reference_speed"), 3.0),
        "attack_impact_time": to_float(root.get("attack_impact_time"), 0.4),
        "hover_height": to_float(root.get("hover_height"), 0.0),
    }


def set_action(armature, action) -> None:
    ad = armature.animation_data or armature.animation_data_create()
    for track in list(ad.nla_tracks):
        ad.nla_tracks.remove(track)
    ad.action = action
    if hasattr(ad, "action_slot") and getattr(action, "slots", None) and ad.action_slot is None:
        ad.action_slot = action.slots[0]


def render_figure(kind: str, view_dir: Vector, tmp_dir: str) -> None:
    info = figure_info(kind)
    if not info["glb"]:
        print(f"[sprites] {kind}: no .glb found in models/trellis/{kind}.tscn, skipped")
        return
    scene, cam = new_scene(view_dir)
    turntable = import_glb(res_path(info["glb"]), info["xform"])
    objects = [o for o in bpy.data.objects if o.type in ("MESH", "ARMATURE")]
    armature = next((o for o in objects if o.type == "ARMATURE"), None)
    actions = {}
    if armature:
        for action in bpy.data.actions:
            for name in ANIMS:
                if action.name == name or action.name.startswith(name + "_") or action.name.startswith(name + "."):
                    actions.setdefault(name, action)
    if not actions:
        actions = {"idle": None}  # A statue: one picture per direction, the 2D script moves it.

    # Room around the figure, the same for every direction and frame (so the feet stay put).
    pts = mesh_points(objects)
    radius = max(math.hypot(p.x, p.y) for p in pts) * FIGURE_ROOM
    top = max(p.z for p in pts) * 1.12
    box = [Vector((x, y, z)) for x in (-radius, radius) for y in (-radius, radius) for z in (min(0.0, min(p.z for p in pts)), top)]
    frame_camera(scene, cam, box)
    anchor = origin_pixel(scene, cam)
    fps = scene.render.fps / scene.render.fps_base

    frames = {}  # anim -> [direction][frame] -> array
    box_all = None
    started = time.time()
    for name, action in actions.items():
        count = ANIMS[name] if action else 1
        if action:
            set_action(armature, action)
            start, end = action.frame_range
        else:
            start, end = 1.0, 1.0
        length = max((end - start) / fps, 0.05)
        rows = []
        for d in range(DIRECTIONS):
            turntable.rotation_euler = (0.0, 0.0, math.radians(d * 360.0 / DIRECTIONS))
            row = []
            for i in range(count):
                if count == 1:
                    f = start
                elif name in LOOPING:
                    f = start + (end - start) * i / count
                else:
                    f = start + (end - start) * i / (count - 1)
                scene.frame_set(int(math.floor(f)), subframe=f - math.floor(f))
                arr = render_to_array(scene, tmp_dir, f"{kind}_{name}_{d}_{i}")
                box_all = union(box_all, alpha_box(arr))
                row.append(arr)
            rows.append(row)
        frames[name] = {"rows": rows, "frames": count, "length": length, "loop": name in LOOPING}
        print(f"[sprites] {kind}: {name} done ({count} frames x {DIRECTIONS} directions)")

    if box_all is None:
        print(f"[sprites] {kind}: the pictures are empty, skipped")
        return
    size = scene.render.resolution_x
    if box_all[0] <= 0 or box_all[1] <= 0 or box_all[2] >= size or box_all[3] >= size:
        print(f"[sprites] WARNING {kind}: the figure touches the edge of the picture. Raise FIGURE_ROOM.")
    x0, y0 = max(box_all[0] - 2, 0), max(box_all[1] - 2, 0)
    x1, y1 = min(box_all[2] + 2, size), min(box_all[3] + 2, size)
    x0, y0, x1, y1 = int(x0), int(y0), int(x1), int(y1)
    fw, fh = x1 - x0, y1 - y0

    out_dir = os.path.join(OUT, "figures", kind)
    if os.path.isdir(out_dir):
        for old in os.listdir(out_dir):
            if old.endswith((".png", ".webp", ".json")):
                os.remove(os.path.join(out_dir, old))
    os.makedirs(out_dir, exist_ok=True)
    meta_anims = {}
    for name, data in frames.items():
        sheet = np.zeros((fh * DIRECTIONS, fw * data["frames"], 4), dtype=np.uint8)
        for d, row in enumerate(data["rows"]):
            for i, arr in enumerate(row):
                sheet[d * fh:(d + 1) * fh, i * fw:(i + 1) * fw] = arr[y0:y1, x0:x1]
        save_image(sheet, os.path.join(out_dir, name + ".webp"))
        meta_anims[name] = {"file": name + ".webp", "frames": data["frames"], "length": round(data["length"], 4), "loop": data["loop"]}
    meta = {
        "source": info["glb"],
        "ppm": PPM,
        "directions": DIRECTIONS,
        "frame_size": [fw, fh],
        "anchor": [round(anchor[0] - x0, 2), round(anchor[1] - y0, 2)],
        "walk_reference_speed": info["walk_reference_speed"],
        "attack_impact_time": info["attack_impact_time"],
        "hover_height": info["hover_height"],
        # How many screen meters one meter of height becomes (the camera looks down at an angle).
        "up_scale": round(cam.rotation_euler.to_matrix().col[1].z, 4),
        "animations": meta_anims,
    }
    with open(os.path.join(out_dir, "sprite.json"), "w", encoding="utf-8") as f:
        json.dump(meta, f, indent=2)
    print(f"[sprites] {kind}: saved {fw}x{fh} frames to 2d/sprites/figures/{kind} ({time.time() - started:.0f} s)")


# ----------------------------------------------------------------------------- props
def prop_placements() -> list:
    """Every prop in the 3D arena (scenes/arena.tscn): which prop, and its 3D transform."""
    arena = read_tscn("scenes/arena.tscn")
    parents = {".": Matrix.Identity(4)}
    out = []
    for node in arena["nodes"][1:]:
        parent_xform = parents.get(node.get("parent", "."), Matrix.Identity(4))
        here = parent_xform @ godot_transform(node["props"].get("transform"))
        parents[node_path(node)] = here
        inst = node["instance"] or ""
        if inst.startswith("res://models/props/"):
            out.append({"name": node["name"], "prop": os.path.splitext(os.path.basename(inst))[0], "xform": here})
    return out


def prop_mesh(prop: str):
    scene = read_tscn(f"models/props/{prop}.tscn")
    for node in scene["nodes"]:
        if node["instance"] and node["instance"].endswith((".glb", ".gltf")):
            return node["instance"], godot_transform(node["props"].get("transform"))
    return None, None


def render_props(view_dir: Vector, tmp_dir: str) -> None:
    out_dir = os.path.join(OUT, "props")
    if os.path.isdir(out_dir):
        for old in os.listdir(out_dir):
            if old.endswith((".png", ".webp", ".json")):
                os.remove(os.path.join(out_dir, old))
    os.makedirs(out_dir, exist_ok=True)
    sprites, layout, done = {}, [], {}
    for place in prop_placements():
        glb, mesh_xform = prop_mesh(place["prop"])
        if not glb:
            continue
        basis = place["xform"].to_3x3()
        # Same prop turned the same way -> same picture.
        key = place["prop"] + "|" + ",".join(f"{v:.2f}" for row in basis for v in row)
        if key not in done:
            scene, cam = new_scene(view_dir)
            turn = basis.to_4x4()
            import_glb(res_path(glb), turn @ mesh_xform)
            objects = [o for o in bpy.data.objects if o.type == "MESH"]
            frame_camera(scene, cam, mesh_points(objects) + [Vector((0, 0, 0))], room=1.05)
            anchor = origin_pixel(scene, cam)
            arr = render_to_array(scene, tmp_dir, "prop_" + str(len(done)))
            box = alpha_box(arr)
            if box is None:
                continue
            x0, y0, x1, y1 = int(max(box[0] - 2, 0)), int(max(box[1] - 2, 0)), int(box[2] + 2), int(box[3] + 2)
            file = f"{place['prop']}_{sum(1 for k in done if k.startswith(place['prop'] + '|'))}.webp"
            save_image(arr[y0:y1, x0:x1], os.path.join(out_dir, file))
            sprites[file] = {"anchor": [round(anchor[0] - x0, 2), round(anchor[1] - y0, 2)]}
            done[key] = file
            print(f"[sprites] prop {file}")
        origin = place["xform"].translation
        # 3D x/z (meters) = 2D x/y (meters).
        layout.append({"name": place["name"], "sprite": done[key], "position": [round(origin.x, 3), round(origin.z, 3)]})
    with open(os.path.join(out_dir, "props.json"), "w", encoding="utf-8") as f:
        json.dump({"ppm": PPM, "sprites": sprites, "layout": layout}, f, indent=2)
    print(f"[sprites] props: {len(sprites)} pictures, {len(layout)} placed")


# ----------------------------------------------------------------------------- main
def main() -> None:
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    only = None
    for i, arg in enumerate(args):
        if arg == "--only" and i + 1 < len(args):
            only = [s.strip() for s in args[i + 1].split(",") if s.strip()]
    view_dir = camera_direction()
    tmp_dir = tempfile.mkdtemp(prefix="boss_sprites_")
    try:
        if "--props-only" not in args:
            for kind in FIGURES:
                if only is None or kind in only:
                    render_figure(kind, view_dir, tmp_dir)
        if "--figures-only" not in args and only is None:
            render_props(view_dir, tmp_dir)
    finally:
        shutil.rmtree(tmp_dir, ignore_errors=True)
    print("[sprites] done. Open the 2D project in Godot: the new pictures are imported by themselves.")


main()
