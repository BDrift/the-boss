import sys; import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, numpy as np
from rigkit import *
from creatures import biped, side_masks, anims
name = sys.argv[-1]
SPEC = {}
SPEC["brute"] = dict(
  joints=dict(pelvis=(0,-0.12,-0.14), spine0=(0,-0.1,0.0), chest0=(0,-0.1,0.18), neck0=(0,-0.15,0.3), head0=(0,-0.24,0.36), head1=(0,-0.3,0.5),
    clav=(0.08,-0.1,0.28), shoulder=(0.24,-0.1,0.27), elbow=(0.34,-0.12,0.08), wrist=(0.42,-0.15,-0.05), handtip=(0.45,-0.2,-0.2),
    hip=(0.12,-0.12,-0.14), knee=(0.17,-0.15,-0.31), ankle=(0.2,-0.12,-0.45), toe=(0.2,-0.3,-0.5),
    tail=[(0,-0.02,-0.12),(0,0.12,-0.1),(0,0.25,-0.17),(0,0.36,-0.26),(0,0.47,-0.37)]),
  tail_fn=lambda P: (P[:,1] > 0.03) & (np.abs(P[:,0]) < 0.14) & (P[:,2] < 0.02),
  style=dict(tails=4, impact=0.47, attack="slam", stride=26, lean=8))
SPEC["boss"] = dict(
  joints=dict(pelvis=(0,-0.15,-0.1), spine0=(0,-0.15,0.02), chest0=(0,-0.15,0.15), neck0=(0,-0.17,0.28), head0=(0,-0.2,0.32), head1=(0,-0.24,0.45),
    clav=(0.06,-0.15,0.22), shoulder=(0.2,-0.15,0.2), elbow=(0.28,-0.17,0.03), wrist=(0.33,-0.2,-0.1), handtip=(0.35,-0.25,-0.18),
    hip=(0.1,-0.15,-0.12), knee=(0.12,-0.2,-0.3), ankle=(0.15,-0.15,-0.45), toe=(0.15,-0.28,-0.5),
    tail=[(0,-0.05,-0.15),(0.05,0.1,-0.3),(0.15,0.2,-0.4),(0.3,0.3,-0.42),(0.35,0.33,-0.28)],
    wing=[(0.08,-0.05,0.25),(0.28,-0.05,0.42),(0.47,-0.05,0.05)]),
  tail_fn=lambda P: (P[:,1] > 0.0) & (P[:,2] < -0.12) & ~((np.abs(P[:,0])>0.07)&(np.abs(P[:,0])<0.2)&(P[:,1]<0.08)),
  wing_fn=lambda P: (((np.abs(P[:,0]) > 0.17) & (P[:,1] > -0.12) & (P[:,2] > -0.1)) | (np.abs(P[:,0]) > 0.39)) & (P[:,2] > -0.12),
  style=dict(tails=4, wings=True, impact=0.4, attack="claw", stride=24, lean=6, extra=True))
SPEC["gargoyle"] = dict(
  joints=dict(pelvis=(0,-0.08,-0.15), spine0=(0,-0.1,0.0), chest0=(0,-0.12,0.12), neck0=(0,-0.15,0.22), head0=(0,-0.2,0.28), head1=(0,-0.32,0.35),
    clav=(0.05,-0.13,0.18), shoulder=(0.17,-0.13,0.15), elbow=(0.27,-0.18,0.0), wrist=(0.3,-0.25,-0.12), handtip=(0.3,-0.3,-0.22),
    hip=(0.08,-0.08,-0.18), knee=(0.12,-0.15,-0.3), ankle=(0.15,-0.1,-0.45), toe=(0.15,-0.25,-0.5),
    tail=[(0,0.0,-0.2),(0.05,0.15,-0.35),(0.15,0.27,-0.42),(0.3,0.37,-0.42),(0.4,0.42,-0.35)],
    wing=[(0.08,0.0,0.22),(0.25,0.0,0.45),(0.47,0.0,-0.1)]),
  tail_fn=lambda P: (P[:,1] > 0.02) & (P[:,2] < -0.15) & ~((np.abs(P[:,0])>0.06)&(np.abs(P[:,0])<0.2)&(P[:,1]<0.06)),
  wing_fn=lambda P: (((np.abs(P[:,0]) > 0.17) & (P[:,1] > -0.12) & (P[:,2] > -0.15)) | (np.abs(P[:,0]) > 0.4)) & (P[:,2] > -0.2),
  style=dict(tails=4, wings=True, fly=True, impact=0.27, attack="claw", walk_frames=20))
sp = SPEC[name]
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
me = load_mesh(f"{ROOT}/assets/trellis/figures/{name}.glb")
bones = biped(sp["joints"])
arm = build_armature(bones)
names = [b[0] for b in bones]
skin(me, arm, lambda P: side_masks(P, names, sp.get("tail_fn"), sp.get("wing_fn")))
for an, (frames, fn) in anims(sp["style"]).items():
    make_action(arm, an, frames, fn)
bpy.context.scene.render.fps = FPS
bpy.ops.wm.save_as_mainfile(filepath=f"/tmp/rig_out/{name}_rig.blend")
export(f"/tmp/rig_out/{name}.glb")
print("DONE", name, len(names))
