"""Procedural keyframe animations for the humanoid rig (rotations in parent space,
rest pose = identity, character faces +Z, left = +X).
x>0 on a leg/arm swings it backward; x<0 forward. knee bend = +x, elbow bend = -x."""
import math
S, C = math.sin, math.cos
TAU = math.tau

def ease(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)

def seg(t, a, b):
    return ease((t - a) / (b - a)) if b > a else float(t >= b)

def _base():
    return {}, {}

def lerp_pose(a, b, k):
    out = {}
    for key in set(a) | set(b):
        va = a.get(key, (0, 0, 0)); vb = b.get(key, (0, 0, 0))
        out[key] = tuple(va[i] + (vb[i] - va[i]) * k for i in range(3))
    return out

GUN_R = {"UpperArm_R": (-1.42, 0.12, 0.0), "LowerArm_R": (-0.12, 0, 0), "Hand_R": (0.05, 0, 0)}
GUN_L = {"UpperArm_L": (-1.25, -0.55, 0.0), "LowerArm_L": (-0.55, 0, -0.5), "Hand_L": (0.1, 0, 0)}

def humanoid(robot=False, heavy=1.0):
    """returns dict name -> (duration, fps, fn)"""
    A = {}
    arm_in = 0.06  # bring A-pose arms slightly closer to the body

    def idle(t, d=2.6):
        p = TAU * t / d
        r = {
            "Spine": (0.02 * S(p), 0, 0), "Chest": (-0.025 * S(p), 0.03 * S(p * 0.5), 0),
            "Neck": (0.02 * S(p + 1), 0, 0), "Head": (0.03 * S(p * 0.5 + 0.5), 0.12 * S(p * 0.5), 0.02 * S(p * 0.5)),
            "UpperArm_L": (0.03 * S(p), 0, -arm_in - 0.02 * S(p)), "UpperArm_R": (0.03 * S(p), 0, arm_in + 0.02 * S(p)),
            "LowerArm_L": (-0.18, 0, 0), "LowerArm_R": (-0.22, 0, 0),
            "Hand_L": (0.05, 0, 0), "Hand_R": (0.05, 0, 0),
            "UpperLeg_L": (-0.03, 0, 0.02), "UpperLeg_R": (0.04, 0, -0.03),
            "LowerLeg_L": (0.06, 0, 0), "LowerLeg_R": (0.05, 0, 0),
            "Foot_L": (-0.03, 0, 0), "Foot_R": (-0.06, 0, 0),
        }
        return r, {"Hips": (0, -0.008 + 0.006 * S(p), 0)}

    def loco(t, d, amp, lean, bob, kneeup, arm, elbow):
        p = TAU * t / d
        sw = S(p)
        r = {
            "Hips": (lean * 0.3, 0.09 * sw * (1 if not robot else 0.5), 0.04 * S(p * 2)),
            "Spine": (lean * 0.5, -0.05 * sw, 0), "Chest": (lean * 0.4, -0.12 * sw, 0),
            "Neck": (-lean * 0.5, 0.05 * sw, 0), "Head": (-lean * 0.4, 0.05 * sw, 0),
            "UpperLeg_L": (-amp * sw - lean * 0.6, 0, 0), "UpperLeg_R": (amp * sw - lean * 0.6, 0, 0),
            "LowerLeg_L": (kneeup * max(0.0, S(p + 1.9)) + 0.12, 0, 0), "LowerLeg_R": (kneeup * max(0.0, S(p + 1.9 + math.pi)) + 0.12, 0, 0),
            "Foot_L": (-0.25 * S(p + 0.6) * amp, 0, 0), "Foot_R": (0.25 * S(p + 0.6) * amp, 0, 0),
            "UpperArm_L": (arm * sw, 0, -arm_in), "UpperArm_R": (-arm * sw, 0, arm_in),
            "LowerArm_L": (-elbow - 0.25 * elbow * max(0, -sw), 0, 0), "LowerArm_R": (-elbow - 0.25 * elbow * max(0, sw), 0, 0),
            "Hand_L": (0.1, 0, 0), "Hand_R": (0.1, 0, 0),
        }
        return r, {"Hips": (0, bob * abs(C(p)) - bob * 0.7, 0)}

    def walk(t):
        return loco(t, 1.05 * heavy, 0.5, 0.06, 0.035, 0.75, 0.38, 0.28)

    def run(t):
        return loco(t, 0.68 * heavy, 0.85, 0.22, 0.07, 1.45, 0.85, 1.25)

    def with_gun(fn):
        def g(t):
            r, tr = fn(t)
            r = dict(r)
            r.update(GUN_R); r.update(GUN_L)
            ch = r.get("Chest", (0, 0, 0))
            r["Chest"] = (ch[0], ch[1] * 0.3 + 0.18, ch[2])
            r["Neck"] = (r.get("Neck", (0, 0, 0))[0], -0.1, 0)
            r["Head"] = (r.get("Head", (0, 0, 0))[0], -0.08, 0)
            return r, tr
        return g

    def attack(t, d=0.62):
        # overhead diagonal slash with the right hand
        k1 = seg(t, 0.0, 0.22)   # wind-up
        k2 = seg(t, 0.22, 0.36)  # strike
        k3 = seg(t, 0.40, d)     # recover
        wind = {"UpperArm_R": (-2.6, 0.3, 0.25), "LowerArm_R": (-0.9, 0, 0), "Hand_R": (-0.3, 0, 0), "Chest": (-0.12, -0.45, 0), "Spine": (-0.05, -0.2, 0),
                "UpperArm_L": (-0.5, 0, -0.35), "LowerArm_L": (-0.9, 0, 0), "UpperLeg_L": (-0.35, 0, 0), "LowerLeg_L": (0.3, 0, 0), "UpperLeg_R": (0.25, 0, 0), "LowerLeg_R": (0.2, 0, 0)}
        hit = {"UpperArm_R": (-0.55, -0.35, 0.55), "LowerArm_R": (-0.2, 0, 0), "Hand_R": (0.35, 0, 0), "Chest": (0.28, 0.5, 0), "Spine": (0.15, 0.25, 0),
               "UpperArm_L": (0.4, 0, -0.15), "LowerArm_L": (-0.5, 0, 0), "UpperLeg_L": (-0.6, 0, 0), "LowerLeg_L": (0.55, 0, 0), "UpperLeg_R": (0.35, 0, 0), "LowerLeg_R": (0.35, 0, 0), "Head": (0.1, -0.3, 0)}
        rest = idle(0)[0]
        if t < 0.22:
            r = lerp_pose(rest, wind, k1)
        elif t < 0.40:
            r = lerp_pose(wind, hit, k2)
        else:
            r = lerp_pose(hit, rest, k3)
        dip = -0.06 * (S(math.pi * min(1, t / 0.5)))
        return r, {"Hips": (0, dip, 0.08 * k2 * (1 - k3))}

    def punch(t, d=0.45):
        k1 = seg(t, 0, 0.12); k2 = seg(t, 0.12, 0.2); k3 = seg(t, 0.25, d)
        guard = {"UpperArm_R": (-0.6, 0, 0.35), "LowerArm_R": (-2.0, 0, 0), "UpperArm_L": (-0.9, 0, -0.35), "LowerArm_L": (-1.9, 0, 0), "Chest": (0.05, -0.3, 0)}
        jab = {"UpperArm_R": (-1.5, -0.25, 0.1), "LowerArm_R": (-0.1, 0, 0), "UpperArm_L": (-0.7, 0, -0.35), "LowerArm_L": (-2.0, 0, 0), "Chest": (0.12, 0.45, 0), "Spine": (0.08, 0.15, 0),
               "UpperLeg_L": (-0.4, 0, 0), "LowerLeg_L": (0.4, 0, 0), "UpperLeg_R": (0.3, 0, 0), "LowerLeg_R": (0.25, 0, 0)}
        rest = idle(0)[0]
        r = lerp_pose(rest, guard, k1) if t < 0.12 else (lerp_pose(guard, jab, k2) if t < 0.25 else lerp_pose(jab, rest, k3))
        return r, {"Hips": (0, -0.03 * k1 * (1 - k3), 0.06 * k2 * (1 - k3))}

    def shoot(t, d=0.32):
        k = math.exp(-t * 14) * S(min(1, t * 30) * math.pi / 2)
        r, tr = with_gun(idle)(t)
        r["UpperArm_R"] = (GUN_R["UpperArm_R"][0] - 0.35 * k, GUN_R["UpperArm_R"][1], 0)
        r["LowerArm_R"] = (GUN_R["LowerArm_R"][0] - 0.3 * k, 0, 0)
        r["UpperArm_L"] = (GUN_L["UpperArm_L"][0] - 0.25 * k, GUN_L["UpperArm_L"][1], 0)
        r["Chest"] = (r["Chest"][0] - 0.08 * k, r["Chest"][1], 0)
        r["Head"] = (-0.06 * k, -0.08, 0)
        return r, tr

    def hit(t, d=0.42):
        k = S(math.pi * min(1, t / d)) * math.exp(-t * 2)
        r = dict(idle(0)[0])
        r.update({"Spine": (-0.25 * k, 0.15 * k, 0), "Chest": (-0.3 * k, 0.2 * k, 0), "Head": (-0.4 * k, 0, 0.1 * k),
                  "UpperArm_L": (0.4 * k, 0, -0.1 + 0.5 * k), "UpperArm_R": (0.4 * k, 0, 0.1 - 0.5 * k),
                  "LowerArm_L": (-0.6 * k - 0.2, 0, 0), "LowerArm_R": (-0.6 * k - 0.2, 0, 0),
                  "UpperLeg_L": (-0.15 * k, 0, 0), "LowerLeg_L": (0.3 * k, 0, 0), "LowerLeg_R": (0.2 * k, 0, 0)})
        return r, {"Hips": (0, -0.05 * k, -0.12 * k)}

    def death(t, d=1.3):
        back = -1 if not robot else 1  # people fall backward, robots topple forward
        k1 = seg(t, 0.0, 0.35); k2 = seg(t, 0.3, 0.95); k3 = seg(t, 0.9, 1.2)
        if not robot:
            r = {"Hips": (-1.5 * k2, 0.15 * k1, 0), "Spine": (-0.2 * k1 + 0.15 * k2, 0, 0), "Chest": (-0.25 * k1 + 0.1 * k2, 0.1, 0),
                 "Head": (-0.5 * k1 + 0.45 * k2 - 0.1 * k3, 0.3 * k3, 0),
                 "UpperArm_L": (0.4 * k1 - 1.6 * k2, 0, 0.9 * k2), "UpperArm_R": (0.4 * k1 - 1.4 * k2, 0, -1.0 * k2),
                 "LowerArm_L": (-0.8 * k1 + 0.5 * k2, 0, 0), "LowerArm_R": (-0.9 * k1 + 0.6 * k2, 0, 0),
                 "UpperLeg_L": (-0.6 * k1 + 0.5 * k2 - 0.2 * k3, 0, 0.1), "UpperLeg_R": (-0.2 * k1 + 0.4 * k2, 0, -0.15),
                 "LowerLeg_L": (1.2 * k1 - 0.6 * k2, 0, 0), "LowerLeg_R": (0.6 * k1 - 0.3 * k2, 0, 0), "Foot_L": (0.3 * k2, 0, 0), "Foot_R": (0.4 * k2, 0, 0)}
            return r, {"Hips": (0, -0.35 * k1 - 0.5 * k2 - 0.02 * k3, -0.25 * k2)}
        r = {"Hips": (1.45 * k2, 0, 0.05 * k1), "Spine": (0.3 * k1 - 0.1 * k2, 0, 0), "Chest": (0.2 * k1, 0.15, 0), "Head": (0.4 * k1 - 0.2 * k2, 0.4 * k3, 0),
             "UpperArm_L": (-0.5 * k1 - 0.9 * k2, 0, -0.2), "UpperArm_R": (-0.5 * k1 - 1.1 * k2, 0, 0.3),
             "LowerArm_L": (-0.5 * k1, 0, 0), "LowerArm_R": (-0.7 * k1, 0, 0),
             "UpperLeg_L": (-1.3 * k1 + 1.1 * k2, 0, 0), "UpperLeg_R": (-1.0 * k1 + 0.9 * k2, 0, 0),
             "LowerLeg_L": (2.0 * k1 - 1.6 * k2, 0, 0), "LowerLeg_R": (1.6 * k1 - 1.3 * k2, 0, 0)}
        return r, {"Hips": (0, -0.45 * k1 - 0.38 * k2, 0.3 * k2)}

    def jump(t, d=0.9):
        k1 = seg(t, 0, 0.12); k2 = seg(t, 0.12, 0.3); k3 = seg(t, 0.3, 0.75)
        crouch = {"UpperLeg_L": (-0.7, 0, 0), "UpperLeg_R": (-0.6, 0, 0), "LowerLeg_L": (1.2, 0, 0), "LowerLeg_R": (1.1, 0, 0), "Foot_L": (-0.4, 0, 0), "Foot_R": (-0.4, 0, 0),
                  "Spine": (0.3, 0, 0), "UpperArm_L": (0.5, 0, -0.1), "UpperArm_R": (0.5, 0, 0.1), "LowerArm_L": (-0.4, 0, 0), "LowerArm_R": (-0.4, 0, 0)}
        air = {"UpperLeg_L": (-1.1, 0, 0.05), "UpperLeg_R": (-0.25, 0, -0.05), "LowerLeg_L": (1.5, 0, 0), "LowerLeg_R": (0.9, 0, 0), "Foot_L": (0.3, 0, 0), "Foot_R": (0.4, 0, 0),
               "Spine": (0.08, 0, 0), "UpperArm_L": (-1.2, 0, -0.6), "UpperArm_R": (-0.9, 0, 0.7), "LowerArm_L": (-0.9, 0, 0), "LowerArm_R": (-0.7, 0, 0), "Head": (-0.1, 0, 0)}
        rest = idle(0)[0]
        r = lerp_pose(rest, crouch, k1) if t < 0.12 else lerp_pose(crouch, air, k2)
        return r, {"Hips": (0, -0.22 * k1 * (1 - k2), 0)}

    def wave(t, d=2.0):
        r, tr = idle(t)
        r = dict(r)
        p = TAU * t / 0.8
        r["UpperArm_R"] = (-0.3, 0.2, 2.6)
        r["LowerArm_R"] = (-0.2, 0, 0.45 * S(p))
        r["Hand_R"] = (0, 0, 0.2 * S(p))
        r["Head"] = (0.05, 0.1, 0.06)
        return r, tr

    A["Idle"] = (2.6, 30, idle)
    A["Walk"] = (1.05 * heavy, 30, walk)
    A["Run"] = (0.68 * heavy, 30, run)
    A["Attack"] = (0.62, 30, attack)
    A["Hit"] = (0.42, 30, hit)
    A["Death"] = (1.3, 30, death)
    if not robot:
        A["Punch"] = (0.45, 30, punch)
        A["Shoot"] = (0.32, 30, shoot)
        A["IdleGun"] = (2.6, 30, with_gun(idle))
        A["WalkGun"] = (1.05, 30, with_gun(walk))
        A["RunGun"] = (0.68, 30, with_gun(run))
        A["Jump"] = (0.9, 30, jump)
        A["Wave"] = (2.0, 30, wave)
    else:
        A["Punch"] = (0.45, 30, punch)
    return A
