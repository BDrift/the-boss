"""Procedural rig + animation kit for Trellis statues (bpy, Blender 5).
Mesh space: creature faces -Y, Z up, height ~1 (centered at 0)."""
import bpy, math, numpy as np
from mathutils import Vector, Quaternion, Matrix

FPS = 30

def load_mesh(path):
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    for a in list(bpy.data.actions): bpy.data.actions.remove(a)
    bpy.ops.import_scene.gltf(filepath=path)
    me = [o for o in bpy.data.objects if o.type == 'MESH'][0]
    for o in list(bpy.data.objects):
        if o is not me: bpy.data.objects.remove(o)
    # bake world transform into mesh so armature space == mesh space
    me.data.transform(me.matrix_world); me.matrix_world = Matrix.Identity(4)
    me.name = "Body"
    return me

def mirror(bones):
    out = []
    for b in bones:
        out.append(b)
        if b[0].endswith(".L"):
            n, h, t, p = b
            out.append((n[:-2] + ".R", (-h[0], h[1], h[2]), (-t[0], t[1], t[2]),
                        p[:-2] + ".R" if p and p.endswith(".L") else p))
    return out

def build_armature(bones):
    arm = bpy.data.armatures.new("Skeleton")
    ob = bpy.data.objects.new("Skeleton", arm)
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode='EDIT')
    for n, h, t, p in bones:
        eb = arm.edit_bones.new(n); eb.head = h; eb.tail = t; eb.roll = 0
    for n, h, t, p in bones:
        if p:
            eb = arm.edit_bones[n]; eb.parent = arm.edit_bones[p]
            eb.use_connect = (Vector(arm.edit_bones[p].tail) - Vector(h)).length < 1e-4
    bpy.ops.object.mode_set(mode='OBJECT')
    return ob

def seg_dist(P, a, b):
    ab = b - a; t = np.clip(((P - a) @ ab) / max(ab @ ab, 1e-9), 0, 1)
    return np.linalg.norm(P - (a + t[:, None] * ab), axis=1)

def skin(me, arm, allowed_fn, power=6.0, smooth_iters=6, keep=4):
    """allowed_fn(P) -> dict bone_name -> bool mask over vertices."""
    P = np.array([v.co[:] for v in me.data.vertices])
    names = [b.name for b in arm.data.bones]
    D = np.stack([seg_dist(P, np.array(arm.data.bones[n].head_local), np.array(arm.data.bones[n].tail_local)) for n in names], 1)
    masks = allowed_fn(P)
    M = np.stack([masks.get(n, np.ones(len(P), bool)) for n in names], 1)
    W = np.where(M, 1.0 / (D + 0.01) ** power, 0.0)
    bad = W.sum(1) == 0
    W[bad] = 1.0 / (D[bad] + 0.01) ** power
    W /= W.sum(1, keepdims=True)
    # smooth over mesh edges
    E = np.array([e.vertices[:] for e in me.data.edges])
    deg = np.bincount(E.ravel(), minlength=len(P)).astype(float)[:, None] + 1
    for _ in range(smooth_iters):
        S = W.copy()
        np.add.at(S, E[:, 0], W[E[:, 1]]); np.add.at(S, E[:, 1], W[E[:, 0]])
        W = 0.5 * W + 0.5 * S / deg
        W = np.where(M | bad[:, None], W, 0.0); W /= W.sum(1, keepdims=True)
    # keep top-k
    idx = np.argsort(-W, 1)[:, keep:]
    np.put_along_axis(W, idx, 0, 1); W /= W.sum(1, keepdims=True)
    for j, n in enumerate(names):
        vg = me.vertex_groups.new(name=n)
        nz = np.nonzero(W[:, j] > 0.003)[0]
        for i in nz: vg.add([int(i)], float(W[i, j]), 'REPLACE')
    me.parent = arm
    mod = me.modifiers.new("Armature", 'ARMATURE'); mod.object = arm
    return W, names

# ---------- animation helpers ----------
AX = {"x": Vector((1, 0, 0)), "y": Vector((0, 1, 0)), "z": Vector((0, 0, 1))}

def local_q(arm, bone, rots):
    """rots: list of (axis, degrees) in armature space -> bone-local quaternion."""
    B = arm.data.bones[bone].matrix_local.to_3x3()
    R = Matrix.Identity(3)
    for axis, deg in rots:
        R = Quaternion(AX[axis], math.radians(deg)).to_matrix() @ R
    return (B.inverted() @ R @ B).to_quaternion()

def make_action(arm, name, frames, pose_fn, loop=True):
    """pose_fn(t in [0,1)) -> dict bone -> (rots list, loc Vector|None) (armature-space)."""
    act = bpy.data.actions.new(name)
    arm.animation_data_create(); arm.animation_data.action = act
    for pb in arm.pose.bones: pb.rotation_mode = 'QUATERNION'
    for f in range(frames + 1):
        t = f / frames
        pose = pose_fn(t)
        for pb in arm.pose.bones:
            rots, loc = pose.get(pb.name, ([], None))
            pb.rotation_quaternion = local_q(arm, pb.name, rots)
            if loc is not None:
                B = arm.data.bones[pb.name].matrix_local.to_3x3()
                pb.location = B.inverted() @ Vector(loc)
            else:
                pb.location = (0, 0, 0)
            pb.keyframe_insert("rotation_quaternion", frame=f + 1)
            pb.keyframe_insert("location", frame=f + 1)
    act.use_fake_user = True
    tr = arm.animation_data.nla_tracks.new(); tr.name = name
    st = tr.strips.new(name, 1, act); st.name = name
    arm.animation_data.action = None
    return act

def S(t, k=1.0, ph=0.0):
    return math.sin(2 * math.pi * (k * t + ph))

def export(path):
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', export_animations=True,
        export_animation_mode='NLA_TRACKS', export_force_sampling=True, export_frame_range=False,
        export_image_format='WEBP', export_apply=False, export_yup=True, export_skins=True,
        export_all_influences=False)
