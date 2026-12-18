import bpy, sys, numpy as np, mathutils
name, files = sys.argv[-2], sys.argv[-1].split("|")   # files: idle|walk|attack
D="/mnt/user-data/uploads/Trellis/batch/mixamo/"
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
for a in list(bpy.data.actions): bpy.data.actions.remove(a)
def imp(f):
    before=set(bpy.data.objects); acts=set(bpy.data.actions)
    bpy.ops.import_scene.fbx(filepath=D+f+".fbx")
    new=[o for o in bpy.data.objects if o not in before]
    act=[a for a in bpy.data.actions if a not in acts][0]
    return new, act
objs, a_idle = imp(files[0])
arm=[o for o in objs if o.type=='ARMATURE'][0]; me=[o for o in objs if o.type=='MESH'][0]
acts={"idle":a_idle}
for key,f in zip(["walk","attack"],files[1:]):
    o2,a=imp(f); acts[key]=a
    for o in o2: bpy.data.objects.remove(o, do_unlink=True)
arm.name="Skeleton"; me.name="Body"
# --- tail fix: tail vertices follow the hips only
if name in ("imp","minion"):
    M=me.matrix_world
    P=np.array([(M@v.co)[:] for v in me.data.vertices])
    hips=arm.matrix_world@arm.data.bones["mixamorig:Hips"].head_local
    if name=="imp": tail=(P[:,1]>hips.y+0.18)&(P[:,2]<hips.z+0.05)&(np.abs(P[:,0])<0.45)
    else: tail=(P[:,1]>hips.y+0.25)&(P[:,2]<hips.z+0.1)&(np.abs(P[:,0])<0.5)
    idx=np.nonzero(tail)[0].tolist()
    print("TAIL verts",len(idx),"of",len(P), "hips",[round(v,2) for v in hips])
    for vg in me.vertex_groups: vg.remove(idx)
    hv=me.vertex_groups.get("mixamorig:Hips") or me.vertex_groups.new(name="mixamorig:Hips")
    hv.add(idx,1.0,'REPLACE')
# --- texture: keep base color only, no metal
for m in me.data.materials:
    nt=m.node_tree; b=nt.nodes.get("Principled BSDF")
    if b:
        b.inputs["Metallic"].default_value=0.0; b.inputs["Roughness"].default_value=0.85
        for l in list(nt.links):
            if l.to_node==b and l.to_socket.name!="Base Color": nt.links.remove(l)
for img in bpy.data.images:
    if img.size[0]>1024: img.scale(1024,1024)
# --- normalize: height 1, feet at -0.5 (same as the Trellis statues)
s=1/1.8
arm.scale=arm.scale*s; arm.location=(0,0,-0.5)
# --- actions -> NLA tracks named idle/walk/attack
arm.animation_data_create()
for k,a in acts.items():
    a.name=k; a.use_fake_user=True
    tr=arm.animation_data.nla_tracks.new(); tr.name=k; st=tr.strips.new(k,int(a.frame_range[0]),a); st.name=k
arm.animation_data.action=None
bpy.context.scene.render.fps=30
bpy.ops.wm.save_as_mainfile(filepath=f"/tmp/rig_out/{name}_rig.blend")
bpy.ops.export_scene.gltf(filepath=f"/tmp/rig_out/{name}.glb", export_format='GLB', export_animations=True,
    export_animation_mode='NLA_TRACKS', export_force_sampling=True, export_image_format='WEBP', export_yup=True, export_skins=True)
print("DONE",name,{k:a.frame_range[:] for k,a in acts.items()})
