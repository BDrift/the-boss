"""Reusable animation sets for the biped demons and the hero.

All creatures share bone names (root, hips, chest, head, jaw, upperarm_L,
forearm_L, hand_L, thigh_L, shin_L, foot_L, tail1-3, wing_L, wingtip_L, ...).
Missing bones are simply skipped.

Rotation directions (world axes, creature facing -Y):
  x < 0 on a thigh / upper arm swings it forward, x < 0 on the chest leans back.
  y < 0 on a left wing raises it (mirrored for the right side).
"""

import math

import lib


def _has(arm, name):
    return name in arm.data.bones


def _sym(arm, name, rot):
    """Pose entries for name_L and the mirrored name_R."""
    out = {}
    if _has(arm, name + "_L"):
        out[name + "_L"] = {"r": rot}
    if _has(arm, name + "_R"):
        out[name + "_R"] = {"r": [(ax, -ang if ax in ("y", "z") else ang) for ax, ang in rot]}
    return out


def _merge(arm, *dicts, **bones):
    out = {}
    for d in dicts:
        out.update(d)
    for k, v in bones.items():
        if _has(arm, k):
            out[k] = v
    return out


def _all(arm):
    return [b.name for b in arm.data.bones]


def idle(arm, breath=0.04, flap=0.0, flap_speed=1, hover=0.0, sway=1.0, jaw=0.15):
    keys = {}
    n = 60
    steps = 8 if flap else 2
    for i in range(steps + 1):
        f = round(n * i / steps)
        ph = 2 * math.pi * f / n
        k = 0.5 - 0.5 * math.cos(ph)               # 0..1..0 slow breath
        fl = math.sin(ph * flap_speed)             # wing flap
        keys[f] = _merge(
            arm,
            _sym(arm, "wing", [("y", -flap * fl - 0.1 * k), ("x", 0.15 * flap * math.cos(ph * flap_speed))]),
            _sym(arm, "wingtip", [("y", -flap * 0.6 * math.sin(ph * flap_speed - 0.8))]),
            _sym(arm, "upperarm", [("x", -0.08 * k * sway), ("y", 0.06 * k)]),
            _sym(arm, "forearm", [("x", -0.12 * k * sway)]),
            root={"t": (0, 0, -breath * k + hover * fl)},
            chest={"r": [("x", -0.06 * k)]},
            head={"r": [("x", 0.06 * k), ("z", 0.12 * sway * math.sin(ph))]},
            jaw={"r": [("x", jaw * (0.5 + 0.5 * k))]},
            tail1={"r": [("z", 0.3 * math.sin(ph))]},
            tail2={"r": [("z", 0.35 * math.sin(ph - 0.6))]},
            tail3={"r": [("z", 0.4 * math.sin(ph - 1.2)), ("x", 0.15 * k)]},
        )
    return lib.animate(arm, "idle", keys, _all(arm))


def walk(arm, frames=24, swing=0.5, arm_swing=0.4, bob=0.06, lean=0.15, flap=0.0, waddle=0.1, jaw=0.2):
    keys = {}
    for i in range(9):
        f = round(frames * i / 8)
        ph = 2 * math.pi * f / frames
        sw = math.cos(ph)
        lift_l = max(0.0, math.sin(ph))
        lift_r = max(0.0, -math.sin(ph))
        b = abs(math.sin(ph))
        keys[f] = _merge(
            arm,
            _sym(arm, "wing", [("y", -0.15 - flap * math.sin(2 * ph)), ("z", 0.05 * sw)]),
            _sym(arm, "wingtip", [("y", -flap * 0.6 * math.sin(2 * ph - 0.8))]),
            root={"t": (waddle * 0.5 * sw, 0, -bob * (1 - b))},
            hips={"r": [("y", waddle * sw), ("z", waddle * sw)]},
            chest={"r": [("x", lean), ("z", -1.5 * waddle * sw)]},
            head={"r": [("x", -lean * 0.7), ("z", waddle * sw)]},
            jaw={"r": [("x", jaw)]},
            thigh_L={"r": [("x", -swing * sw - 0.3 * swing * lift_l)]},
            shin_L={"r": [("x", 1.0 * swing * lift_l)]},
            foot_L={"r": [("x", -0.5 * swing * lift_l)]},
            thigh_R={"r": [("x", swing * sw - 0.3 * swing * lift_r)]},
            shin_R={"r": [("x", 1.0 * swing * lift_r)]},
            foot_R={"r": [("x", -0.5 * swing * lift_r)]},
            upperarm_L={"r": [("x", arm_swing * sw)]},
            upperarm_R={"r": [("x", -arm_swing * sw)]},
            forearm_L={"r": [("x", -0.25 - 0.2 * sw)]},
            forearm_R={"r": [("x", -0.25 + 0.2 * sw)]},
            tail1={"r": [("z", -0.3 * sw)]},
            tail2={"r": [("z", -0.35 * sw)]},
            tail3={"r": [("z", -0.4 * sw)]},
        )
    return lib.animate(arm, "walk", keys, _all(arm))


def claw_attack(arm, impact=10, total=22, side="_R", both=False, lunge=0.25, jaw=0.6):
    """A raking claw swipe. Frame `impact` is where the blow lands."""
    sides = ("_L", "_R") if both else (side,)
    windup, strike = {}, {}
    for s in sides:
        sign = 1 if s == "_L" else -1
        if _has(arm, "upperarm" + s):
            windup["upperarm" + s] = {"r": [("x", -2.3), ("y", 0.3 * sign), ("z", 0.3 * sign)]}
            windup["forearm" + s] = {"r": [("x", -0.9)]}
            windup["hand" + s] = {"r": [("x", 0.4)]}
            strike["upperarm" + s] = {"r": [("x", -0.6), ("z", -0.5 * sign)]}
            strike["forearm" + s] = {"r": [("x", -0.2)]}
            strike["hand" + s] = {"r": [("x", -0.5)]}
    up = _merge(arm, windup, _sym(arm, "wing", [("y", -0.5)]),
                root={"t": (0, 0.1, 0.03)}, chest={"r": [("x", -0.25), ("z", 0.2 if side == "_R" else -0.2)]},
                head={"r": [("x", -0.2)]}, jaw={"r": [("x", jaw)]})
    down = _merge(arm, strike, _sym(arm, "wing", [("y", 0.2)]), _sym(arm, "thigh", [("x", -0.15)]),
                  root={"t": (0, -lunge, -0.04)}, chest={"r": [("x", 0.35), ("z", -0.25 if side == "_R" else 0.25)]},
                  head={"r": [("x", 0.1)]}, jaw={"r": [("x", jaw * 1.2)]},
                  tail1={"r": [("z", 0.4)]})
    keys = {0: {}, round(impact * 0.6): up, impact - 2: up, impact: down, impact + 4: down, total: {}}
    return lib.animate(arm, "attack", keys, _all(arm))


def slam_attack(arm, impact=12, total=26, lunge=0.2, jaw=0.5):
    """Both fists raised overhead, then smashed down (for big brutes)."""
    up = _merge(arm, _sym(arm, "upperarm", [("x", -2.6), ("y", 0.2)]), _sym(arm, "forearm", [("x", -0.6)]),
                root={"t": (0, 0.1, 0.05)}, chest={"r": [("x", -0.3)]}, head={"r": [("x", -0.3)]},
                jaw={"r": [("x", jaw)]})
    down = _merge(arm, _sym(arm, "upperarm", [("x", -0.9)]), _sym(arm, "forearm", [("x", -0.3)]),
                  _sym(arm, "thigh", [("x", -0.25)]), _sym(arm, "shin", [("x", 0.35)]),
                  root={"t": (0, -lunge, -0.1)}, chest={"r": [("x", 0.45)]}, head={"r": [("x", 0.15)]},
                  jaw={"r": [("x", jaw)]})
    keys = {0: {}, round(impact * 0.55): up, impact - 3: up, impact: down, impact + 5: down, total: {}}
    return lib.animate(arm, "attack", keys, _all(arm))
