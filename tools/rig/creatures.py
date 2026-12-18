import math
from rigkit import mirror, S

def biped(p):
    """p: dict of joint positions. Returns bone list."""
    b = [
        ("pelvis", p["pelvis"], p["spine0"], None),
        ("spine", p["spine0"], p["chest0"], "pelvis"),
        ("chest", p["chest0"], p["neck0"], "spine"),
        ("neck", p["neck0"], p["head0"], "chest"),
        ("head", p["head0"], p["head1"], "neck"),
        ("shoulder.L", p["clav"], p["shoulder"], "chest"),
        ("upperarm.L", p["shoulder"], p["elbow"], "shoulder.L"),
        ("forearm.L", p["elbow"], p["wrist"], "upperarm.L"),
        ("hand.L", p["wrist"], p["handtip"], "forearm.L"),
        ("thigh.L", p["hip"], p["knee"], "pelvis"),
        ("shin.L", p["knee"], p["ankle"], "thigh.L"),
        ("foot.L", p["ankle"], p["toe"], "shin.L"),
    ]
    if "tail" in p:
        pts = p["tail"]; par = "pelvis"
        for i in range(len(pts) - 1):
            b.append((f"tail{i+1}", pts[i], pts[i+1], par)); par = f"tail{i+1}"
    if "wing" in p:
        w = p["wing"]
        b.append(("wing1.L", w[0], w[1], "chest"))
        b.append(("wing2.L", w[1], w[2], "wing1.L"))
    return mirror(b)

def side_masks(P, names, tail_fn=None, wing_fn=None):
    x = P[:, 0]
    m = {}
    tail = tail_fn(P) if tail_fn else None
    wing = wing_fn(P) if wing_fn else None
    for n in names:
        ok = x == x
        if n.endswith(".L"): ok = x > -0.03
        if n.endswith(".R"): ok = x < 0.03
        if tail is not None:
            ok = ok & (tail if n.startswith("tail") else ~tail | (n == "pelvis"))
        if wing is not None:
            if n.startswith("wing"): ok = ok & wing
            elif n not in ("chest", "spine"): ok = ok & ~wing
        m[n] = ok
    return m

def anims(st):
    """st: style dict. Returns {name: (frames, fn)}"""
    A = st.get("amp", 1.0); tails = st.get("tails", 0); wings = st.get("wings", False)
    fly = st.get("fly", False)
    def tail_sway(t, k, amp):
        return {f"tail{i+1}": ([("z", amp * (0.6 + 0.3 * i) * S(t, k, -0.12 * i)), ("x", 1.5 * S(t, 2 * k, -0.1 * i))], None) for i in range(tails)}
    def wing_flap(t, k, amp, base=0.0):
        o = {}
        for s, sg in (("L", 1), ("R", -1)):
            f = amp * S(t, k)
            o[f"wing1.{s}"] = ([("y", sg * (base + f)), ("z", sg * 5 * S(t, k, 0.25))], None)
            o[f"wing2.{s}"] = ([("y", sg * 0.6 * (base + amp * S(t, k, -0.12)))], None)
        return o

    def idle(t):
        br = S(t)
        o = {
            "spine": ([("x", -1.5 * br)], None),
            "chest": ([("x", -2.5 * br)], None),
            "neck": ([("x", 2 * br), ("z", 3 * S(t, 1, 0.3))], None),
            "head": ([("z", 4 * S(t, 1, 0.1))], None),
            "upperarm.L": ([("x", 3 * br), ("y", -3 * br)], None),
            "upperarm.R": ([("x", 3 * br), ("y", 3 * br)], None),
            "forearm.L": ([("x", -4 * br)], None),
            "forearm.R": ([("x", -4 * br)], None),
            "pelvis": ([], (0, 0, -0.006 * A * (br + 1))),
        }
        o.update(tail_sway(t, 1, 10))
        if wings: o.update(wing_flap(t, 2 if fly else 1, 16 if fly else 5, 0))
        if fly:
            for s in "LR":
                o[f"thigh.{s}"] = ([("x", -15 + 4 * S(t, 2))], None)
                o[f"shin.{s}"] = ([("x", 25 + 4 * S(t, 2, 0.2))], None)
                o[f"foot.{s}"] = ([("x", 30)], None)
        return o

    def walk(t):
        if fly:
            o = idle(t)
            o.update(wing_flap(t, 2, 22, 5))
            o["spine"] = ([("x", -12)], None); o["chest"] = ([("x", -6)], None)
            o["neck"] = ([("x", 12)], None)
            for s in "LR":
                o[f"thigh.{s}"] = ([("x", 25 + 4 * S(t, 2))], None)
                o[f"shin.{s}"] = ([("x", 35)], None)
            o.update(tail_sway(t, 2, 8))
            o["pelvis"] = ([], (0, 0, 0.01 * S(t, 2)))
            return o
        sw = st.get("stride", 28) * A; s1 = S(t); s2 = S(t, 1, 0.5)
        lean = st.get("lean", 6)
        o = {
            "pelvis": ([("z", 6 * s1)], (0, 0, -0.012 * A + 0.012 * A * abs(S(t, 1, 0.25)))),
            "spine": ([("x", -lean), ("z", -4 * s1)], None),
            "chest": ([("z", -5 * s1)], None),
            "neck": ([("x", lean * 0.7), ("z", 4 * s1)], None),
            "thigh.L": ([("x", -sw * s1)], None),
            "thigh.R": ([("x", sw * s1)], None),
            "shin.L": ([("x", max(0, 40 * S(t, 1, 0.3)) * A)], None),
            "shin.R": ([("x", max(0, 40 * S(t, 1, 0.8)) * A)], None),
            "foot.L": ([("x", -10 * s1)], None),
            "foot.R": ([("x", 10 * s1)], None),
            "upperarm.L": ([("x", 0.8 * sw * s1)], None),
            "upperarm.R": ([("x", -0.8 * sw * s1)], None),
            "forearm.L": ([("x", -15 - 10 * s1)], None),
            "forearm.R": ([("x", -15 + 10 * s1)], None),
        }
        o.update(tail_sway(t, 1, 8))
        if wings: o.update(wing_flap(t, 1, 6, 0))
        return o

    imp_t = st.get("impact", 0.47)
    style = st.get("attack", "slam")

    def attack(t):
        # 0..imp: wind up, imp: hit, then recover to idle pose at t=1
        if t < imp_t:
            u = t / imp_t; w = math.sin(u * math.pi / 2) ** 2  # ease in
            k = w
        else:
            u = (t - imp_t) / (1 - imp_t); k = None
        o = idle(0)
        def lerp(a, b, f): return a + (b - a) * f
        if style == "slam":   # both arms overhead then smash down (brute)
            up = (-150, 30, -25, 10)   # upperarm x, forearm x, spine x, neck x
            down = (-20, -10, 25, -10)
            if k is not None: v = [lerp(0, up[i], k) for i in range(4)]
            else:
                f1 = min(1, u * 4); f2 = max(0, (u - 0.35) / 0.65)
                v = [lerp(lerp(up[i], down[i], f1), 0, f2) for i in range(4)]
            for s, sg in (("L", 1), ("R", -1)):
                o[f"upperarm.{s}"] = ([("x", v[0]), ("y", -sg * 10)], None)
                o[f"forearm.{s}"] = ([("x", v[1])], None)
            o["spine"] = ([("x", v[2] * 0.5)], None); o["chest"] = ([("x", v[2] * 0.5)], None)
            o["neck"] = ([("x", v[3])], None)
        elif style == "claw":  # right arm swipe across (imp/gargoyle/boss)
            wind = (-110, -40, 35)  # upperarm.R x, z yaw, spine z
            hit = (-60, 60, -30)
            if k is not None: v = [lerp(0, wind[i], k) for i in range(3)]
            else:
                f1 = min(1, u * 4); f2 = max(0, (u - 0.35) / 0.65)
                v = [lerp(lerp(wind[i], hit[i], f1), 0, f2) for i in range(3)]
            o["upperarm.R"] = ([("x", v[0]), ("z", v[1])], None)
            o["forearm.R"] = ([("x", -30 * (abs(v[0]) / 110))], None)
            o["spine"] = ([("z", v[2] * 0.5), ("x", -abs(v[2]) * 0.2)], None)
            o["chest"] = ([("z", v[2] * 0.5)], None)
            o["upperarm.L"] = ([("x", -v[0] * 0.3)], None)
        if wings:
            spread = (k if k is not None else max(0, 1 - u * 1.5)) * 35
            o.update(wing_flap(0.25, 1, 0, spread))
        o.update(tail_sway(t, 1, 10 + 15 * (k or 0)))
        return o

    def ease(u): return math.sin(min(max(u, 0.0), 1.0) * math.pi / 2) ** 2
    def lerp2(a, b, f): return a + (b - a) * f

    def claw_left(t):
        # Mirror of the right claw swipe: the left arm swipes across (combo hit 2).
        if t < imp_t: k = ease(t / imp_t); u = None
        else: k = None; u = (t - imp_t) / (1 - imp_t)
        wind = (-110, 40, -35); hit = (-60, -60, 30)
        if k is not None: v = [lerp2(0, wind[i], k) for i in range(3)]
        else:
            f1 = min(1, u * 4); f2 = max(0, (u - 0.35) / 0.65)
            v = [lerp2(lerp2(wind[i], hit[i], f1), 0, f2) for i in range(3)]
        o = idle(0)
        o["upperarm.L"] = ([("x", v[0]), ("z", v[1])], None)
        o["forearm.L"] = ([("x", -30 * (abs(v[0]) / 110))], None)
        o["spine"] = ([("z", v[2] * 0.5), ("x", -abs(v[2]) * 0.2)], None)
        o["chest"] = ([("z", v[2] * 0.5)], None)
        o["upperarm.R"] = ([("x", -v[0] * 0.3)], None)
        if wings:
            spread = (k if k is not None else max(0, 1 - u * 1.5)) * 25
            o.update(wing_flap(0.25, 1, 0, spread))
        o.update(tail_sway(t, 1, 10 + 15 * (k or 0)))
        return o

    slam_imp = 0.5
    def big_slam(t):
        # Rears up with both fists high and wings wide, then crashes down,
        # crouching into the impact, and slowly stands up again.
        if t < slam_imp:
            k = ease(t / slam_imp); up = k; down = 0.0; rec = 0.0
        else:
            u = (t - slam_imp) / (1 - slam_imp); up = 1.0; down = min(1, u * 5); rec = ease((u - 0.4) / 0.6)
        o = idle(0)
        arm_x = lerp2(lerp2(0, -165, up), -15, down); fore_x = lerp2(lerp2(0, 40, up), -5, down)
        spine_x = lerp2(lerp2(0, -22, up), 30, down); neck_x = lerp2(lerp2(0, 15, up), -15, down)
        crouch = down * (1 - rec)
        arm_x = lerp2(arm_x, 0, rec); fore_x = lerp2(fore_x, 0, rec); spine_x = lerp2(spine_x, 0, rec); neck_x = lerp2(neck_x, 0, rec)
        for s_, sg in (("L", 1), ("R", -1)):
            o[f"upperarm.{s_}"] = ([("x", arm_x), ("y", -sg * 15 * up * (1 - rec))], None)
            o[f"forearm.{s_}"] = ([("x", fore_x)], None)
            o[f"thigh.{s_}"] = ([("x", -35 * crouch)], None)
            o[f"shin.{s_}"] = ([("x", 60 * crouch)], None)
            o[f"foot.{s_}"] = ([("x", -25 * crouch)], None)
        o["spine"] = ([("x", spine_x * 0.5)], None)
        o["chest"] = ([("x", spine_x * 0.5)], None)
        o["neck"] = ([("x", neck_x)], None)
        o["pelvis"] = ([], (0, 0, 0.03 * up * (1 - down) - 0.07 * crouch))
        if wings:
            spread = 45 * up * (1 - down) - 20 * crouch
            o.update(wing_flap(0.25, 1, 0, spread))
        o.update(tail_sway(t, 1, 10 + 20 * up))
        return o

    def roar(t):
        # Throws the head back, arms wide, wings spread, and shakes.
        k = ease(t / 0.25) * (1 - ease((t - 0.75) / 0.25))
        shake = 3 * S(t, 9) * k
        o = idle(0)
        o["neck"] = ([("x", -20 * k + shake)], None)
        o["head"] = ([("x", -25 * k), ("z", shake)], None)
        o["chest"] = ([("x", -12 * k)], None)
        o["spine"] = ([("x", -6 * k)], None)
        for s_, sg in (("L", 1), ("R", -1)):
            o[f"upperarm.{s_}"] = ([("x", -40 * k), ("y", -sg * 55 * k)], None)
            o[f"forearm.{s_}"] = ([("x", -30 * k)], None)
        if wings: o.update(wing_flap(0.25, 1, 0, 50 * k))
        o.update(tail_sway(t, 3, 15 * k + 5))
        return o

    walk_frames = st.get("walk_frames", 30)
    out = {"idle": (60, idle), "walk": (walk_frames, walk), "attack": (30, attack)}
    if st.get("extra"):
        out.update({"attack_left": (30, claw_left), "slam": (48, big_slam), "roar": (45, roar)})
    return out
