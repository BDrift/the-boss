"""Builds scenes/dungeon_arena.tscn from scenes/arena.tscn:
keeps the living parts of the original arena (lights, brazier flames, flowing
lava, embers) and replaces all of its placeholder meshes with the Blender
dungeon (assets/models/arena.glb).
Run again after changing scenes/arena.tscn:  python blender/make_arena_scene.py"""

import os
import re

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "scenes", "arena.tscn")
DST = os.path.join(ROOT, "scenes", "dungeon_arena.tscn")

# Nodes (by path) whose placeholder look is replaced by the Blender model.
DROP_TYPES = ("MeshInstance3D", "MultiMeshInstance3D")
KEEP_MESH_NAMES = ("Lava",)  # meshes that are animated by a script


def parse(text):
    blocks = re.split(r"\n(?=\[)", text.strip())
    return [b.strip("\n") for b in blocks]


def header(block):
    return block.split("\n", 1)[0]


def attr(head, key):
    m = re.search(key + r'="([^"]*)"', head)
    return m.group(1) if m else None


def main():
    blocks = parse(open(SRC).read())
    nodes, subs, exts = [], {}, []
    for b in blocks:
        h = header(b)
        if h.startswith("[node"):
            nodes.append(b)
        elif h.startswith("[sub_resource"):
            subs[attr(h, "id")] = b
        elif h.startswith("[ext_resource"):
            exts.append(b)

    kept, dropped_paths = [], set()
    for b in nodes:
        h = header(b)
        name, typ, parent = attr(h, "name"), attr(h, "type"), attr(h, "parent")
        path = name if parent in (None, ".") else parent + "/" + name
        if parent and any(parent == d or parent.startswith(d + "/") for d in dropped_paths):
            dropped_paths.add(path)
            continue
        flames = "/Flames" in ("/" + (parent or "")) or name == "Flames"
        if typ in DROP_TYPES and name not in KEEP_MESH_NAMES and not flames:
            dropped_paths.add(path)
            continue
        kept.append(b)

    # Keep only the sub-resources the kept nodes still use (and what those use).
    used, todo = set(), []
    for b in kept:
        todo += re.findall(r'SubResource\("([^"]+)"\)', b)
    while todo:
        rid = todo.pop()
        if rid in used or rid not in subs:
            continue
        used.add(rid)
        todo += re.findall(r'SubResource\("([^"]+)"\)', subs[rid])

    root = kept[0].split("\n")
    out = ['[gd_scene format=3]', '']
    out += exts
    out.append('[ext_resource type="PackedScene" path="res://assets/models/arena.glb" id="dungeon_glb"]')
    out.append("")
    for rid, b in subs.items():
        if rid in used:
            out += [b, ""]
    out += ["\n".join(root), "",
            '[node name="DungeonModel" parent="." instance=ExtResource("dungeon_glb")]', ""]
    for b in kept[1:]:
        out += [b, ""]
    with open(DST, "w", newline="\n") as f:
        f.write("\n".join(out))
    print("wrote", DST, "with", len(kept), "nodes and", len(used), "sub-resources")


if __name__ == "__main__":
    main()
