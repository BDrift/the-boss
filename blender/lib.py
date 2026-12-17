"""Shared helpers for the procedural Blender models of The Boss.

Run a model script with Blender (or the `bpy` Python module), e.g.
    blender -b -P blender/build_boss.py
    python blender/build_boss.py           (with `pip install bpy`)

Conventions (Blender space): Z is up, the creature faces -Y (glTF/Godot +Z),
1 unit = 1 meter, feet at Z = 0. Character "L" is +X.

Every creature is made of simple parts (metaball blobs, tubes, primitives) that
are auto-skinned to an armature: each vertex is weighted to the closest of the
bones that part is allowed to use. Animations are keyed on the armature and
exported as separate glTF animations ("idle", "walk", "attack").
"""

import math
import os
import sys

import bpy  # noqa: I001  (bpy must be imported before bmesh)
import bmesh
from mathutils import Matrix, Quaternion, Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
EXPORT_DIR = os.path.join(ROOT, "assets", "models")
FPS = 30


# --------------------------------------------------------------------- scene

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scn = bpy.context.scene
    scn.render.fps = FPS
    scn.frame_start = 0
    return scn


_MATS = {}


def mat(name, color, rough=0.7, metal=0.0, emit=None, emit_strength=0.0):
    """Creates (or returns) a simple Principled material."""
    if name in _MATS:
        return _MATS[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if emit is not None:
        bsdf.inputs["Emission Color"].default_value = (*emit, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emit_strength
    m.diffuse_color = (*color, 1.0)
    _MATS[name] = m
    return m


def _new_obj(name, me):
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def _finish(obj, material, bones):
    if material is not None:
        obj.data.materials.append(material)
    obj["bones"] = list(bones) if bones else []
    return obj


# ---------------------------------------------------------------- primitives

def ellipsoid(name, loc, size, material, bones=(), segs=12, rings=8, rot=(0, 0, 0)):
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    bmesh.ops.rotate(bm, matrix=_euler(rot), verts=bm.verts)
    bmesh.ops.translate(bm, vec=Vector(loc), verts=bm.verts)
    bm.to_mesh(me)
    bm.free()
    return _finish(_new_obj(name, me), material, bones)


def box(name, loc, size, material, bones=(), rot=(0, 0, 0), bevel=0.0, taper=1.0):
    """Box with full size `size`. `taper` scales the top face (for wedges/plates)."""
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        if v.co.z > 0:
            v.co.x *= taper
            v.co.y *= taper
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    if bevel > 0:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=1, affect="EDGES")
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bmesh.ops.rotate(bm, matrix=_euler(rot), verts=bm.verts)
    bmesh.ops.translate(bm, vec=Vector(loc), verts=bm.verts)
    bm.to_mesh(me)
    bm.free()
    return _finish(_new_obj(name, me), material, bones)


def cylinder(name, loc, r1, r2, depth, material, bones=(), segs=10, rot=(0, 0, 0)):
    """Cone/cylinder along local Z, centered on loc."""
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=r1, radius2=r2, depth=depth)
    bmesh.ops.rotate(bm, matrix=_euler(rot), verts=bm.verts)
    bmesh.ops.translate(bm, vec=Vector(loc), verts=bm.verts)
    bm.to_mesh(me)
    bm.free()
    return _finish(_new_obj(name, me), material, bones)


def tube(name, points, radii, material, bones=(), sides=8, cap=True, flat=1.0):
    """A tapered tube through `points` with a radius per point.
    Radius 0 at the end gives a sharp tip (horns, claws, teeth, tails).
    `flat` < 1 squashes the cross-section (for blades, wing spars...)."""
    pts = [Vector(p) for p in points]
    n = len(pts)
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    rings = []
    # Parallel transport frame.
    t0 = (pts[1] - pts[0]).normalized()
    up = Vector((0, 0, 1)) if abs(t0.z) < 0.9 else Vector((1, 0, 0))
    nrm = t0.cross(up).normalized()
    for i in range(n):
        if i == 0:
            t = (pts[1] - pts[0]).normalized()
        elif i == n - 1:
            t = (pts[-1] - pts[-2]).normalized()
        else:
            t = (pts[i + 1] - pts[i - 1]).normalized()
        nrm = (nrm - t * nrm.dot(t)).normalized()
        bin_ = t.cross(nrm).normalized()
        r = radii[i]
        if r <= 1e-4:
            rings.append([bm.verts.new(pts[i])])
            continue
        ring = []
        for s in range(sides):
            a = 2 * math.pi * s / sides
            off = nrm * math.cos(a) * r + bin_ * math.sin(a) * r * flat
            ring.append(bm.verts.new(pts[i] + off))
        rings.append(ring)
    for i in range(n - 1):
        a, b = rings[i], rings[i + 1]
        if len(a) == 1 and len(b) == 1:
            continue
        if len(b) == 1:
            for s in range(sides):
                bm.faces.new((a[s], a[(s + 1) % sides], b[0]))
        elif len(a) == 1:
            for s in range(sides):
                bm.faces.new((a[0], b[(s + 1) % sides], b[s]))
        else:
            for s in range(sides):
                bm.faces.new((a[s], a[(s + 1) % sides], b[(s + 1) % sides], b[s]))
    if cap:
        if len(rings[0]) > 1:
            bm.faces.new(list(reversed(rings[0])))
        if len(rings[-1]) > 1:
            bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(me)
    bm.free()
    return _finish(_new_obj(name, me), material, bones)


def tri_sheet(name, tris, material, bones=(), thickness=0.03):
    """A thin sheet built from explicit triangles (wing membranes, capes, banners)."""
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    for tri in tris:
        vs = [bm.verts.new(Vector(p)) for p in tri]
        bm.faces.new(vs)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-4)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(me)
    bm.free()
    obj = _new_obj(name, me)
    mod = obj.modifiers.new("solid", "SOLIDIFY")
    mod.thickness = thickness
    mod.offset = 0
    _apply_mods(obj)
    return _finish(obj, material, bones)


def poly_sheet(name, outline, material, bones=(), thickness=0.03):
    """A thin flat-ish sheet from an outline of 3D points (wing membranes, capes)."""
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    vs = [bm.verts.new(Vector(p)) for p in outline]
    bm.faces.new(vs)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bm.to_mesh(me)
    bm.free()
    obj = _new_obj(name, me)
    mod = obj.modifiers.new("solid", "SOLIDIFY")
    mod.thickness = thickness
    mod.offset = 0
    _apply_mods(obj)
    return _finish(obj, material, bones)


def spiral_points(base, out_dir, turns=1.1, r0=0.45, r1=0.12, steps=18, side=1.0,
                  tilt=0.0, splay=0.0):
    """Points for a ram horn seen from the side: starts at `base`, sweeps back,
    curls down behind and comes forward under itself, drifting outward in X.
    `tilt` rotates the curl around X, `splay` turns it outward around Z."""
    base = Vector(base)
    pts = []
    for i in range(steps + 1):
        t = i / steps
        th = t * turns * 2 * math.pi
        r = r0 + (r1 - r0) * t
        rel = Vector((out_dir * side * t, math.sin(th) * r, math.cos(th) * r - r0))
        pts.append(rel)
    rm = Matrix.Rotation(tilt, 3, "X")
    rz = Matrix.Rotation(-splay * side, 3, "Z")
    return [base + rz @ (rm @ p) for p in pts]


# ------------------------------------------------------------------ metaballs

def blob(name, elements, material, bones=(), resolution=0.06, faces=1500, threshold=0.6, true_radius=False):
    """Organic shape from metaball elements, converted to a low-poly mesh.

    elements: list of tuples
        ("ball", center, radius)
        ("ell", center, (sx, sy, sz), radius)      ellipsoid
        ("cap", p1, p2, radius)                    capsule between two points
        ("neg", center, radius)                    subtracts
    With true_radius=True the radii are the real surface radii of single
    elements (a lone metaball is only ~0.575 x its radius).
    """
    k = 1.0 / 0.575 if true_radius else 1.0
    mb = bpy.data.metaballs.new(name + "_mb")
    mb.resolution = resolution
    mb.render_resolution = resolution
    mb.threshold = threshold
    ob = _new_obj("MB" + name.replace("_", ""), mb)
    for e in elements:
        kind = e[0]
        if kind == "ball" or kind == "neg":
            el = mb.elements.new(type="BALL")
            el.co = Vector(e[1])
            el.radius = e[2] * k
            if kind == "neg":
                el.use_negative = True
        elif kind == "ell":
            el = mb.elements.new(type="ELLIPSOID")
            el.co = Vector(e[1])
            el.size_x, el.size_y, el.size_z = e[2]
            el.radius = e[3] * k
            if len(e) > 4:
                el.rotation = _euler(e[4]).to_quaternion()
        elif kind == "cap":
            p1, p2 = Vector(e[1]), Vector(e[2])
            el = mb.elements.new(type="CAPSULE")
            el.co = (p1 + p2) / 2
            el.radius = e[3] * k
            el.size_x = (p2 - p1).length / 2
            el.rotation = Vector((1, 0, 0)).rotation_difference((p2 - p1).normalized())
        el.stiffness = 2.0
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    bpy.data.objects.remove(ob)
    me.name = name
    obj = _new_obj(name, me)
    ratio = faces / max(len(me.polygons), 1)
    if ratio < 1.0:
        mod = obj.modifiers.new("dec", "DECIMATE")
        mod.ratio = ratio
        _apply_mods(obj)
    return _finish(obj, material, bones)


# ------------------------------------------------------------------- helpers

def _euler(rot):
    from mathutils import Euler
    return Euler(rot, "XYZ").to_matrix()


def _apply_mods(obj):
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(obj.evaluated_get(dg))
    old = obj.data
    obj.modifiers.clear()
    obj.data = me
    bpy.data.meshes.remove(old)


def scale_about(obj, pivot, factor):
    """Scales a part's mesh around a pivot point (e.g. to enlarge a head)."""
    pv = Vector(pivot)
    for v in obj.data.vertices:
        v.co = pv + (v.co - pv) * factor


def mirror_x(obj, name=None, bone_map=None):
    """Copies a part to the other side (X -> -X), renaming L/R bones."""
    me = obj.data.copy()
    for v in me.vertices:
        v.co.x = -v.co.x
    me.flip_normals()
    new = _new_obj(name or obj.name.replace("_L", "_R"), me)
    bones = [swap_lr(b) for b in obj["bones"]]
    new["bones"] = bones
    return new


def swap_lr(name):
    if name.endswith("_L"):
        return name[:-2] + "_R"
    if name.endswith("_R"):
        return name[:-2] + "_L"
    return name


def both(fn, *args, **kw):
    """Calls fn(side=+1, suffix='_L') and fn(side=-1, suffix='_R')."""
    return [fn(1.0, "_L", *args, **kw), fn(-1.0, "_R", *args, **kw)]


# ------------------------------------------------------------------ armature

def armature(name, bones):
    """bones: list of (name, head, tail, parent or None)."""
    arm = bpy.data.armatures.new(name)
    obj = _new_obj(name, arm)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    for bname, head, tail, parent in bones:
        eb = arm.edit_bones.new(bname)
        eb.head = Vector(head)
        eb.tail = Vector(tail)
        eb.roll = 0.0
        if parent:
            eb.parent = arm.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    for pb in obj.pose.bones:
        pb.rotation_mode = "QUATERNION"
    return obj


def _seg_dist(p, a, b):
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / max(ab.length_squared, 1e-9)))
    return (a + ab * t - p).length


def skin_and_join(arm_obj, name, keep_separate=(), power=5.0, smooth_parts=None):
    """Weights every part to its allowed bones and joins them into one mesh.
    Parts named in keep_separate become their own skinned mesh objects
    (for gear the game shows/hides)."""
    arm = arm_obj.data
    segs = {b.name: (b.head_local.copy(), b.tail_local.copy()) for b in arm.bones}
    parts = [o for o in bpy.context.scene.objects if o.type == "MESH" and "bones" in o.keys()]
    for o in parts:
        bones = list(o["bones"]) or [arm.bones[0].name]
        groups = {b: o.vertex_groups.new(name=b) for b in bones}
        for v in o.data.vertices:
            p = o.matrix_world @ v.co
            if len(bones) == 1:
                groups[bones[0]].add([v.index], 1.0, "REPLACE")
                continue
            ds = sorted(((max(_seg_dist(p, *segs[b]), 1e-3), b) for b in bones))[:2]
            w = [1.0 / (d ** power) for d, _ in ds]
            tot = sum(w)
            for (d, b), wi in zip(ds, w):
                groups[b].add([v.index], wi / tot, "REPLACE")
    separate = [o for o in parts if o.name in keep_separate]
    joined = [o for o in parts if o.name not in keep_separate]
    result = [_join(joined, name)] + separate
    for o in result:
        o.parent = arm_obj
        mod = o.modifiers.new("Armature", "ARMATURE")
        mod.object = arm_obj
    return result


def _join(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    obj.name = name
    obj.data.name = name
    return obj


def shade(obj, angle=40.0):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(angle))


# ---------------------------------------------------------------- animation

def _bone_q(arm_obj, bone, axis_angles):
    """World-axis rotations -> local pose quaternion for `bone`."""
    b = arm_obj.data.bones[bone]
    rest = b.matrix_local.to_3x3().to_quaternion()
    q = Quaternion()
    for axis, ang in axis_angles:
        ax = {"x": (1, 0, 0), "y": (0, 1, 0), "z": (0, 0, 1)}[axis] if isinstance(axis, str) else axis
        q = Quaternion(Vector(ax), ang) @ q
    return rest.inverted() @ q @ rest


def _bone_loc(arm_obj, bone, offset):
    b = arm_obj.data.bones[bone]
    return b.matrix_local.to_3x3().inverted() @ Vector(offset)


def animate(arm_obj, name, keys, bones_used=None):
    """keys: {frame: {bone: {"r": [(axis, angle)...], "t": (x, y, z)}}}
    Every bone in the animation gets a key on every listed frame (unlisted = rest)."""
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    arm_obj.animation_data_create()
    arm_obj.animation_data.action = act
    if bones_used is None:
        bones_used = sorted({b for fr in keys.values() for b in fr})
    for frame in sorted(keys):
        pose = keys[frame]
        for bname in bones_used:
            pb = arm_obj.pose.bones[bname]
            spec = pose.get(bname, {})
            pb.rotation_quaternion = _bone_q(arm_obj, bname, spec.get("r", []))
            pb.location = _bone_loc(arm_obj, bname, spec.get("t", (0, 0, 0)))
            pb.keyframe_insert("rotation_quaternion", frame=frame)
            pb.keyframe_insert("location", frame=frame)
    # Smooth easing everywhere.
    for fc in _fcurves(act):
        for kp in fc.keyframe_points:
            kp.interpolation = "BEZIER"
            kp.easing = "AUTO"
    track = arm_obj.animation_data.nla_tracks.new()
    track.name = name
    strip = track.strips.new(name, int(min(keys)), act)
    strip.name = name
    track.mute = True
    arm_obj.animation_data.action = None
    for pb in arm_obj.pose.bones:
        pb.rotation_quaternion = Quaternion()
        pb.location = Vector()
    return act


def _fcurves(act):
    # Blender 4.4+ layered actions; fall back to legacy fcurves.
    try:
        out = []
        for layer in act.layers:
            for strip in layer.strips:
                for bag in strip.channelbags:
                    out.extend(bag.fcurves)
        if out:
            return out
    except AttributeError:
        pass
    return list(act.fcurves)


# -------------------------------------------------------------- export/render

def export(name):
    os.makedirs(EXPORT_DIR, exist_ok=True)
    path = os.path.join(EXPORT_DIR, name + ".glb")
    bpy.ops.object.select_all(action="DESELECT")
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_skins=True,
        export_lights=False,
        export_cameras=False,
        export_extras=False,
        export_def_bones=False,
        export_optimize_animation_size=True,
    )
    print("exported", path)
    return path


def render_preview(path, target=(0, 0, 1), dist=6.0, height=1.5, res=640,
                   pose=None, frame=None, angle=-25.0, samples=24, ground=True):
    """Quick Cycles preview so the model can be checked without opening Godot."""
    scn = bpy.context.scene
    arm = next((o for o in scn.objects if o.type == "ARMATURE"), None)
    if arm and pose:
        arm.animation_data.action = bpy.data.actions[pose]
        scn.frame_set(frame or 0)
    scn.render.engine = "CYCLES"
    scn.cycles.device = "CPU"
    scn.cycles.samples = samples
    scn.cycles.use_denoising = True
    scn.render.resolution_x = res
    scn.render.resolution_y = res
    scn.render.filepath = path
    scn.view_settings.view_transform = "AgX"
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.05, 0.045, 0.06, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 1.0
    scn.world = world
    tgt = Vector(target)
    a = math.radians(angle)
    cam_loc = tgt + Vector((math.sin(a) * dist, -math.cos(a) * dist, height))
    cam = bpy.data.cameras.new("cam")
    cam.lens = 50
    co = _new_obj("cam", cam)
    co.location = cam_loc
    co.rotation_euler = (tgt - cam_loc).to_track_quat("-Z", "Y").to_euler()
    scn.camera = co
    for lname, loc, energy, color in (
        ("key", (-4, -5, 6), 700, (1.0, 0.85, 0.75)),
        ("rim", (4, 5, 4), 900, (0.55, 0.5, 1.0)),
        ("fill", (5, -3, 1), 150, (1.0, 0.5, 0.3)),
    ):
        ld = bpy.data.lights.new(lname, "AREA")
        ld.energy = energy * (dist / 6.0) ** 2
        ld.color = color
        ld.size = 3
        lo = _new_obj(lname, ld)
        lo.location = tgt + Vector(loc) * (dist / 6.0)
        lo.rotation_euler = (tgt - lo.location).to_track_quat("-Z", "Y").to_euler()
    # Ground disc.
    if ground and "PreviewGround" not in bpy.data.objects:
        g = cylinder("PreviewGround", (0, 0, -0.01), 4 * dist / 6, 4 * dist / 6, 0.02,
                     mat("ground", (0.12, 0.11, 0.12), 0.9), segs=48)
        del g["bones"]
    bpy.ops.render.render(write_still=True)
    print("rendered", path)


def arg(name, default=None):
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    for a in argv:
        if a.startswith("--" + name + "="):
            return a.split("=", 1)[1]
        if a == "--" + name:
            return True
    return default
