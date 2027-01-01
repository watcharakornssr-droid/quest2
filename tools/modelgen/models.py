import sys, time, math
import numpy as np
from sdf import *
import anims

OUT = sys.argv[1] if len(sys.argv) > 1 else "out"
ONLY = sys.argv[2:]

def lin(hexs):
    h = hexs.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c]

def human_bones(m, sc=1.0, sh=0.185, hip=0.095, hy=0.97):
    P = lambda x, y, z: (x * sc, y * sc, z * sc)
    m.bone("Hips", None, P(0, hy, 0))
    m.bone("Spine", "Hips", P(0, 1.08, 0))
    m.bone("Chest", "Spine", P(0, 1.28, -0.01))
    m.bone("Neck", "Chest", P(0, 1.49, -0.02))
    m.bone("Head", "Neck", P(0, 1.575, 0.0))
    for s, n in ((1, "L"), (-1, "R")):
        m.bone("UpperArm_" + n, "Chest", P(s * sh, 1.445, -0.03))
        m.bone("LowerArm_" + n, "UpperArm_" + n, P(s * (sh + 0.07), 1.175, -0.04))
        m.bone("Hand_" + n, "LowerArm_" + n, P(s * (sh + 0.125), 0.945, -0.025))
    for s, n in ((1, "L"), (-1, "R")):
        m.bone("UpperLeg_" + n, "Hips", P(s * hip, 0.93, 0))
        m.bone("LowerLeg_" + n, "UpperLeg_" + n, P(s * (hip + 0.01), 0.52, 0.01))
        m.bone("Foot_" + n, "LowerLeg_" + n, P(s * (hip + 0.015), 0.09, -0.015))

# ================================================================= SURVIVOR
def merge(A, B):
    o = len(A["v"])
    out = {}
    for k in ("v", "n", "c", "j", "w", "mat"):
        out[k] = np.concatenate([A[k], B[k]])
    out["f"] = np.concatenate([A["f"], B["f"] + o])
    return out

def head(m, F, style=None, nose=1.0, brow=1.0, soft=0.0, wide=1.0, lid=0.0, mouth=None, skin_tint=None, jaw=0.0, arch=False):
    """หัวและใบหน้าแบบละเอียด: กะโหลก โหนกคิ้ว เบ้าตา เปลือกตา ดวงตา (ตาขาว ม่านตา รูม่านตา)
    จมูก (สันจมูก ปีกจมูก รูจมูก) โหนกแก้ม ริมฝีปากบน/ล่าง คาง กราม หู คิ้ว ผม"""
    # wide = ความกว้างหน้า, lid = เปลือกตาปิดลงกี่เมตร (ตาชั้นเดียว/ตายิ้ม), mouth = ปากแบบคมชัด dict(w, lift, open), skin_tint = ฟังก์ชันสีผิวตามตำแหน่ง, jaw = กรามเต็มขึ้น 0..1, arch = คิ้วโค้ง
    H = "Head"
    sk = "skin"
    def add(f, k=0.02, mat=sk, bone=H, **kw):
        m.add(f, mat, bone, k, **kw)
    # ทรงหัวหลัก: วงรีที่เรียวลงที่กรามและคาง + ยื่นบริเวณปาก (บิดพิกัดแทนการแปะก้อน ผิวจึงเรียบไม่เป็นปุ่ม)
    def ss(a, b, x):
        t = np.clip((x - a) / (b - a), 0, 1)
        return t * t * (3 - 2 * t)
    hr = np.array((0.077, 0.108, 0.096) if F else (0.08, 0.112, 0.099)) * (wide, 1, 1)
    taper = 0.2 - 0.05 * soft if F else 0.14
    taper *= 1 - jaw
    slim = ((0.11 - 0.07 * soft) if F else 0.09) * (1 - jaw)   # ทำให้แก้ม/หน้าส่วนล่างด้านหน้าเรียว แต่คงมุมกรามด้านหลังไว้
    def skull(P):
        q = P - np.array((0, 1.657, -0.008))
        y = q[:, 1]
        wx = 1.0 - taper * ss(-0.01, -0.115, y) - slim * ss(0.005, -0.06, y) * ss(0.0, 0.07, q[:, 2])
        wz = 1.0 - 0.12 * ss(0.0, -0.11, y)
        muz = (0.012 if F else 0.014) * (1 - 0.65 * soft) * ss(-0.01, -0.06, y) * (1 - ss(-0.07, -0.15, y)) * np.exp(-(q[:, 0] / 0.12) ** 2)
        brow = 0.006 * ss(0.0, 0.03, y) * (1 - ss(0.04, 0.07, y)) * np.exp(-(q[:, 0] / 0.07) ** 2)
        qq = np.stack([q[:, 0] / wx, y, (q[:, 2] - muz - brow) / wz], 1)
        k0 = np.linalg.norm(qq / hr, axis=1)
        k1 = np.linalg.norm(qq / (hr * hr), axis=1)
        return k0 * (k0 - 1.0) / np.maximum(k1, 1e-9) * 0.8
    add(skull, 0.0)
    # คาง โหนกแก้ม (เล็ก ๆ ผสมนุ่ม)
    add(ellipsoid((0, 1.557 + 0.002 * soft, 0.06 - 0.007 * soft), np.array((0.02, 0.016, 0.017) if F else (0.024, 0.018, 0.019)) * (1 + 0.45 * jaw, 1, 1)), 0.035)
    for sg in (1, -1):
        add(ellipsoid((sg * 0.047, 1.641, 0.055), (0.018, 0.01, 0.013)), 0.03)
        add(ellipsoid((sg * 0.032, 1.622, 0.048), (0.018, 0.019, 0.02)), 0.045)   # แก้มบาง ๆ
    # โหนกคิ้ว
    br = (0.003 if F else 0.0045) * (1 - 0.5 * soft)
    for sg in (1, -1):
        add(cone((sg * 0.01, 1.681, 0.088), (sg * 0.05, 1.685, 0.074), br, br * 0.8), 0.02)
    # เบ้าตา + ลูกตา + เปลือกตา
    ex, ey, ez = 0.031, 1.66, 0.075
    er = (0.0122 if F else 0.0118) 
    lz = -0.0078 * soft   # หน้านุ่ม: ปากไม่ยื่น
    for sg in (1, -1):
        m.sub(ellipsoid((sg * ex, ey, ez + 0.012), (0.018, 0.012, 0.013)), 0.009)
        m.ball((sg * ex, ey, ez), er, "eye", H, 14)
        m.ball((sg * ex, ey - 0.0004, ez + er - 0.0016), 0.0056 + 0.0009 * soft, "iris", H, 12, scale=(1, 1, 0.42))
        m.ball((sg * ex, ey - 0.0004, ez + er - 0.0002), 0.0024 + 0.0006 * soft, "pupil", H, 8, scale=(1, 1, 0.5))
        # เปลือกตาบน/ล่าง (ผู้หญิงมีขอบตาเข้มเหมือนขนตา)
        up = ellipsoid((sg * ex, ey + 0.0052 - lid * 0.6, ez + 0.0035), (er + 0.004, 0.0068, er + 0.0012))
        add(lambda P, up=up: np.maximum(up(P), (ey + 0.0046 - 0.0022 * soft - lid) - P[:, 1]), 0.004, tint=(0.55, 0.42, 0.4) if F else 1.0, prio=2)
        lo = ellipsoid((sg * ex, ey - 0.0058 + lid * 0.3, ez + 0.003), (er + 0.003, 0.005, er + 0.0008))
        add(lambda P, lo=lo: np.maximum(lo(P), P[:, 1] - (ey - 0.006 + lid * 0.5)), 0.004, prio=2)
    # จมูก
    ns = (0.85 if F else 1.0) * nose
    add(cone((0, 1.664, 0.087), (0, 1.627, 0.103 if not F else 0.1), 0.0065 * ns, 0.0095 * ns), 0.012)
    add(sphere((0, 1.622, 0.1 if not F else 0.097), 0.0115 * ns), 0.008)
    for sg in (1, -1):
        add(sphere((sg * 0.0115 * ns, 1.617, 0.091), 0.0085 * ns), 0.008)
        m.sub(ellipsoid((sg * 0.0066 * ns, 1.6115, 0.095 if not F else 0.092), (0.0032, 0.0018, 0.0038)), 0.002)
    # ปาก: ริมฝีปากบน ล่าง ร่องกลางปาก มุมปาก
    lip = (0.88, 0.68, 0.68) if F else (0.9, 0.78, 0.76)
    if mouth is None:
        add(ellipsoid((0, 1.5895, 0.0855 + lz), (0.019 - 0.002 * soft, 0.0052 - 0.0012 * soft, 0.0072 - 0.0012 * soft) if F else (0.02, 0.0046, 0.0068)), 0.006, tint=lip, prio=1)
        add(ellipsoid((0, 1.5785, 0.0825 + lz), (0.017 - 0.002 * soft, 0.006 - 0.001 * soft, 0.008 - 0.0014 * soft) if F else (0.0175, 0.0054, 0.0074)), 0.006, tint=lip, prio=1)
        m.sub(rbox((0, 1.584, 0.092 + lz), (0.018, 0.0006, 0.012), 0.0004), 0.0012)
        for sg in (1, -1):
            m.sub(sphere((sg * 0.02, 1.5845, 0.081 + lz), 0.0022), 0.002)
        m.sub(rbox((0, 1.6, 0.0915 + lz), (0.0028, 0.006, 0.003), 0.002), 0.003)   # ร่องเหนือริมฝีปาก
    else:      # ปากเป็นชิ้นคมชัดแนบผิวหน้า: ริมฝีปากบน/ล่าง + แถวฟันตอนยิ้ม
        m.sub(rbox((0, 1.6, 0.0915 + lz), (0.0028, 0.006, 0.003), 0.002), 0.003)   # ร่องเหนือริมฝีปาก
        def surf(x, y):
            z = np.linspace(0.04, 0.125, 341)
            ins = m.field(np.stack([np.full(341, x), np.full(341, y), z], 1)) < 0
            return z[np.nonzero(ins)[0][-1]]
        n = 17
        u = np.linspace(-1, 1, n); w = mouth.get("w", 0.023); lift = mouth.get("lift", 0.002); op = mouth.get("open", 0.0)
        yu = 1.5855 + lift * u * u - 0.0008 * np.exp(-(u / 0.18) ** 2); yl = yu - op * (1 - np.abs(u) ** 2.4)
        zs = np.array([surf(w * a, b - op * 0.4 * (1 - a * a)) for a, b in zip(u, yu)])
        th = np.sqrt(np.clip(1 - u ** 2, 0, 1)) * 0.85 + 0.15
        full = mouth.get("full", 1.0)
        m.tube(np.stack([u * w, yu + 0.0016 * th * full, zs - 0.0006], 1), 0.0023 * th * full, "lip", H)
        m.tube(np.stack([u * w, yl - 0.0021 * th * full, zs - 0.0006], 1), 0.0029 * th * full, "lip", H)
        if op > 0:
            v = np.r_[np.stack([u * w, yu + 0.0006, zs + 0.0006], 1), np.stack([u * w, yl - 0.0006, zs + 0.0004], 1)]
            f = [q for i in range(n - 1) for q in ((i, i + 1, n + i), (i + 1, n + i + 1, n + i))]
            m._crisp(v, np.tile((0.0, 0.0, 1.0), (2 * n, 1)), f, "teeth", H)
    # หู (ใบหู ขอบใบหู แอ่งหู)
    for sg in (1, -1):
        add(ellipsoid((sg * 0.079, 1.655, -0.012), (0.009, 0.029, 0.019), R=rot_xyz(0, sg * -0.25, 0)), 0.008)
        add(torus((sg * 0.083, 1.657, -0.013), 0.017, 0.0035, Rm=rot_xyz(0, 0, math.pi / 2) @ rot_xyz(0, 0, 0)), 0.003)
        m.sub(sphere((sg * 0.09, 1.652, -0.008), 0.0075), 0.004)
    # คิ้ว
    bt = (0.0026 if F else 0.0036) * brow
    if soft > 0 or arch:      # คิ้วโค้งบาง ไม่ขมวด
        for sg in (1, -1):
            q = [(0.015, 1.6825, 0.0925), (0.027, 1.6862, 0.0905), (0.039, 1.6872, 0.0865), (0.053, 1.683, 0.0775)]
            for a, b, w0, w1 in zip(q, q[1:], (1, 1, .85), (1, .85, .45)):
                add(cone((sg * a[0], a[1], a[2]), (sg * b[0], b[1], b[2]), bt * w0, bt * w1), 0.003, mat="hair", prio=4, tint=1.0 if arch else 0.5)
    else:
        for sg in (1, -1):
            add(cone((sg * 0.014, 1.6805, 0.0925), (sg * 0.036, 1.6855 if F else 1.6835, 0.0885), bt, bt), 0.003, mat="hair", prio=4)
            add(cone((sg * 0.036, 1.6855 if F else 1.6835, 0.0885), (sg * 0.054, 1.681, 0.077), bt, bt * 0.6), 0.003, mat="hair", prio=4)
    # คอ (ลูกกระเดือกสำหรับผู้ชาย)
    m.add(cone((0, 1.45, -0.014), (0, 1.585, -0.012), 0.048 if not F else 0.043, 0.044 if not F else 0.039), sk, "Neck", 0.025)
    if not F:
        m.add(ellipsoid((0, 1.528, 0.04), (0.009, 0.014, 0.01)), sk, "Neck", 0.012)
    # ผม: ทรงสั้นมีร่องเส้นผม / ผู้หญิงผมบ็อบรวบหางม้า
    def grooves(f, amp=0.0006, freq=70.0):
        def g(P):
            ang = np.arctan2(P[:, 0], P[:, 2] + 0.02)
            return f(P) + amp * (np.sin(ang * freq) * 0.6 + np.sin(ang * freq * 2.3 + 1.3) * 0.4)
        return g
    # ผมเป็นชั้นหนาบนกะโหลก ความหนาค่อย ๆ ลดเป็นศูนย์ที่แนวไรผม (ไม่เป็นขอบหมวก)
    def hairline(P):
        x, z = P[:, 0], P[:, 2]
        wf = ss(0.02, 0.075, z)
        wb = ss(-0.03, -0.09, z)
        front = (1.708 if not F else 1.712) + 2.2 * x * x
        side = 1.648 if not F else 1.6
        hl = wf * front + (1 - wf) * side
        return hl * (1 - wb) + (1.575 if not F else 1.55) * wb
    if skin_tint is not None:
        for p in m.parts:
            if p["mat"] == sk and p["op"] == "u" and p["tint"] == 1.0:
                p["tint"] = skin_tint
    if style is not None:      # ทรงผม/หมวก/แว่นกำหนดเองจาก people.py
        style(m, skull, hairline, grooves, ss)
        return
    thick = 0.0085 if not F else 0.011
    def hair_layer(P):
        u = P[:, 1] - hairline(P)
        t = thick * ss(-0.002, 0.03, u) - 0.0018
        return skull(P) - t
    add(grooves(hair_layer, 0.0005, 75), 0.004, mat="hair", prio=0)
    if F:
        add(grooves(ellipsoid((0, 1.6, -0.062), (0.088, 0.1, 0.062)), 0.0007, 80), 0.02, mat="hair", prio=3)
        add(grooves(cone((0, 1.665, -0.1), (0, 1.5, -0.165), 0.034, 0.014), 0.0008, 40), 0.022, mat="hair", prio=3)
        add(sphere((0, 1.66, -0.104), 0.027), 0.02, mat="hair", prio=3)
        add(torus((0, 1.648, -0.112), 0.02, 0.006, Rm=rot_xyz(1.2, 0, 0)), 0.004, mat="strap", prio=4)  # ยางรัดผม
        for sg in (1, -1):
            add(grooves(cone((sg * 0.078, 1.695, 0.03), (sg * 0.074, 1.57, 0.03), 0.02, 0.011), 0.0008, 90), 0.014, mat="hair", prio=3)

def survivor(pal=None, female=False):
    m = Model("Survivor")
    F = female
    ar = 0.86 if F else 1.0   # ความหนาแขน
    human_bones(m)
    m.mat("skin", lin("c08a6a"), 0.0, 0.55)
    m.mat("hair", lin("1c140f"), 0.0, 0.85)
    m.mat("eye", lin("d8d2c8"), 0.0, 0.25)
    m.mat("iris", lin("4a3020"), 0.0, 0.08)
    m.mat("pupil", lin("050505"), 0.0, 0.05)
    m.mat("jacket", lin("5d6650"), 0.0, 0.85)
    m.mat("vest", lin("2c312c"), 0.05, 0.7)
    m.mat("strap", lin("1d1f1f"), 0.0, 0.75)
    m.mat("pants", lin("4a453a"), 0.0, 0.9)
    m.mat("pad", lin("202224"), 0.2, 0.5)
    m.mat("glove", lin("17181a"), 0.0, 0.6)
    m.mat("boot", lin("3a2c20"), 0.0, 0.6)
    m.mat("sole", lin("121212"), 0.0, 0.9)
    m.mat("metal", lin("9aa0a8"), 0.85, 0.35)
    m.mat("pack", lin("5a4c38"), 0.0, 0.9)
    m.mat("led", lin("00e5ff"), 0.0, 0.3, emit=lin("00e5ff"))
    for k, v in (pal or {}).items():
        m.mats[k]["color"] = lin(v)
        if m.mats[k]["emit"]:
            m.mats[k]["emit"] = lin(v)
    H = "Head"
    # --- หัวทำแยกเป็นเมชละเอียดสูง (ความละเอียด 4.5 มม.) แล้วรวมกับตัว
    mh = Model("Head")
    human_bones(mh)
    mh.mats = m.mats
    mh.ao_scale, mh.ao_strength, mh.ao_min, mh.noise = 0.004, 0.9, 0.72, 0.008   # เงาเฉพาะซอกลึก (เบ้าตา รูจมูก ร่องปาก หู)
    head(mh, F)
    m.add(cone((0, 1.44, -0.014), (0, 1.5, -0.014), 0.04, 0.037), "skin", "Neck", 0.02)
    m.add(ellipsoid((0, 1.335, 0.0), (0.148, 0.15, 0.1) if F else (0.168, 0.16, 0.105)), "jacket", "Chest", 0.04)
    m.add(ellipsoid((0, 1.14, 0.0), (0.122, 0.15, 0.085) if F else (0.145, 0.15, 0.095)), "jacket", "Spine", 0.05)
    for s in (1, -1):
        m.add(cone((0, 1.425, -0.012), (s * 0.185, 1.44, -0.03), 0.065 if F else 0.075, 0.052 if F else 0.062), "jacket", "Chest", 0.04)
    m.add(torus((0, 1.475, -0.012), 0.062, 0.02), "jacket", "Chest", 0.015)
    # tactical vest + pouches + straps
    m.add(rbox((0, 1.27, 0.003), (0.145, 0.13, 0.115) if F else (0.163, 0.142, 0.122), 0.045), "vest", "Chest", 0.014, prio=1)
    for x in (-0.075, 0.0, 0.075):
        m.add(rbox((x, 1.19, 0.115), (0.033, 0.042, 0.022), 0.01), "vest", "Spine", 0.004, tint=0.85, prio=2)
        m.add(rbox((x, 1.232, 0.13), (0.034, 0.008, 0.012), 0.004), "strap", "Spine", 0.003, prio=3)
    m.add(rbox((0.08, 1.33, 0.118), (0.035, 0.025, 0.012), 0.006), "strap", "Chest", 0.004, prio=2)
    m.add(rbox((-0.085, 1.34, 0.12), (0.012, 0.006, 0.006), 0.003), "led", "Chest", 0.0, prio=5)
    for s in (1, -1):
        m.add(cone((s * 0.085, 1.39, 0.11), (s * 0.1, 1.455, -0.02), 0.019, 0.019), "strap", "Chest", 0.006, prio=2)
        m.add(cone((s * 0.1, 1.455, -0.02), (s * 0.09, 1.38, -0.115), 0.019, 0.019), "strap", "Chest", 0.006, prio=2)
    # belt
    m.add(rbox((0, 1.02, 0.0), (0.152, 0.024, 0.104), 0.022), "strap", "Hips", 0.005, prio=2)
    m.add(rbox((0, 1.02, 0.103), (0.026, 0.02, 0.008), 0.004), "metal", "Hips", 0.0, prio=4)
    m.add(rbox((0.13, 0.98, 0.04), (0.025, 0.04, 0.035), 0.01), "vest", "Hips", 0.004, prio=3)
    # backpack
    m.add(rbox((0, 1.24, -0.175), (0.138, 0.175, 0.07), 0.045), "pack", "Chest", 0.012, prio=1)
    m.add(rbox((0, 1.16, -0.25), (0.1, 0.07, 0.025), 0.02), "pack", "Chest", 0.006, tint=0.85, prio=2)
    m.add(cyl((-0.15, 1.44, -0.17), (0.15, 1.44, -0.17), 0.048, 0.02), "jacket", "Chest", 0.008, tint=0.7, prio=2)
    for s in (1, -1):
        m.add(rbox((s * 0.06, 1.3, -0.247), (0.005, 0.13, 0.006), 0.003), "strap", "Chest", 0.002, prio=3)
    # pelvis
    m.add(ellipsoid((0, 0.965, 0.0), (0.16, 0.11, 0.105) if F else (0.153, 0.105, 0.1)), "pants", "Hips", 0.03)
    # --- arms
    for s, n in ((1, "L"), (-1, "R")):
        sh = np.array((s * 0.185, 1.445, -0.03)); el = np.array((s * 0.255, 1.175, -0.04)); wr = np.array((s * 0.31, 0.95, -0.025))
        m.add(cone(sh, el, 0.058 * ar, 0.046 * ar), "jacket", "UpperArm_" + n, 0.02)
        m.add(ellipsoid(sh * 0.55 + el * 0.45 + (0, 0, 0.005), (0.05 * ar, 0.08, 0.052 * ar)), "jacket", "UpperArm_" + n, 0.03)
        m.add(cone(el, wr, 0.045 * ar, 0.034 * ar), "jacket", "LowerArm_" + n, 0.015)
        m.add(ellipsoid(el * 0.65 + wr * 0.35, (0.045 * ar, 0.075, 0.045 * ar)), "jacket", "LowerArm_" + n, 0.03)
        m.add(torus(wr + (0, 0.025, 0), 0.032, 0.009), "jacket", "LowerArm_" + n, 0.006, tint=0.8, prio=1)
        m.add(rbox((s * 0.218, 1.36, -0.03), (0.012, 0.03, 0.03), 0.008, R=rot_xyz(0, 0, s * 0.25)), "pad", "UpperArm_" + n, 0.006, prio=2)
        # gloved hand: palm, fingers, thumb
        m.add(rbox((s * 0.325, 0.885, -0.012), (0.018, 0.05, 0.04), 0.017, R=rot_xyz(0, 0, s * 0.18)), "glove", "Hand_" + n, 0.012)
        m.add(cone((s * 0.337, 0.85, 0.002), (s * 0.343, 0.81, 0.018), 0.022, 0.018), "glove", "Hand_" + n, 0.01)
        m.add(cone((s * 0.313, 0.915, 0.025), (s * 0.31, 0.875, 0.048), 0.013, 0.011), "glove", "Hand_" + n, 0.008)
    # --- legs
    for s, n in ((1, "L"), (-1, "R")):
        hp = np.array((s * 0.095, 0.93, 0)); kn = np.array((s * 0.105, 0.52, 0.01)); an = np.array((s * 0.11, 0.11, -0.012))
        m.add(cone(hp, kn, 0.088, 0.056), "pants", "UpperLeg_" + n, 0.03)
        m.add(ellipsoid(hp * 0.6 + kn * 0.4 + (0, 0, 0.012), (0.075, 0.15, 0.078)), "pants", "UpperLeg_" + n, 0.04)
        m.add(cone(kn, an, 0.055, 0.04), "pants", "LowerLeg_" + n, 0.02)
        m.add(ellipsoid((s * 0.105, 0.37, -0.025), (0.052, 0.11, 0.055)), "pants", "LowerLeg_" + n, 0.04)
        m.add(rbox((s * 0.168, 0.73, 0.005), (0.02, 0.06, 0.05), 0.012), "pants", "UpperLeg_" + n, 0.008, tint=0.8, prio=1)
        m.add(rbox((s * 0.105, 0.52, 0.06), (0.044, 0.056, 0.018), 0.014, R=rot_xyz(-0.1, 0, 0)), "pad", "LowerLeg_" + n, 0.006, prio=2)
        # boots
        m.add(cyl((s * 0.11, 0.06, -0.015), (s * 0.11, 0.2, -0.012), 0.052, 0.025), "boot", "Foot_" + n, 0.012, prio=1)
        m.add(rbox((s * 0.11, 0.048, 0.04), (0.05, 0.045, 0.108), 0.035), "boot", "Foot_" + n, 0.02, prio=1)
        m.add(rbox((s * 0.11, 0.016, 0.04), (0.056, 0.016, 0.118), 0.01), "sole", "Foot_" + n, 0.004, prio=2)
    M = m.build(0.0125, bounds=((-0.42, 0.0, -0.3), (0.42, 1.56, 0.2)))
    MH = mh.build(0.0045, pad=0.0, bounds=((-0.125, 1.462, -0.215), (0.125, 1.82, 0.135)))
    M = merge(M, MH)
    return m, M

# ================================================================= ROBOTS
def robot_mats(m, body, armor, glow, dark="1a1d22"):
    m.mat("body", lin(body), 0.8, 0.38)
    m.mat("armor", lin(armor), 0.65, 0.32)
    m.mat("dark", lin(dark), 0.6, 0.55)
    m.mat("joint", lin("2a2d33"), 0.9, 0.3)
    m.mat("glow", lin(glow), 0.0, 0.3, emit=lin(glow))
    m.mat("lens", lin("0a0a0c"), 0.2, 0.08)

def humanoid_robot(name, sc, body, armor, glow, style):
    m = Model(name)
    robot_mats(m, body, armor, glow)
    big = style in ("boss", "king")
    sh = 0.25 if big else (0.2 if style == "hunter" else 0.23)
    hip = 0.12 if big else 0.1
    human_bones(m, sc, sh=sh, hip=hip)
    P = lambda *a: np.array(a, float) * sc
    def rb(c, h, r, R=None):
        return rbox(P(*c), np.array(h) * sc, r * sc, R)
    def cn(a, b, r1, r2):
        return cone(P(*a), P(*b), r1 * sc, r2 * sc)
    def el(c, r, R=None):
        return ellipsoid(P(*c), np.array(r) * sc, R)
    def sp(c, r):
        return sphere(P(*c), r * sc)
    k = lambda v: v * sc
    # head
    if style == "hunter":
        m.add(el((0, 1.64, 0.0), (0.075, 0.09, 0.1)), "armor", "Head", 0)
        m.add(rb((0, 1.65, 0.07), (0.068, 0.018, 0.035), 0.012), "glow", "Head", 0, prio=3)
        m.add(cn((0, 1.71, -0.02), (0, 1.73, -0.13), 0.03, 0.01), "armor", "Head", k(0.02))
        for s in (1, -1):
            m.add(cn((s * 0.07, 1.66, -0.03), (s * 0.1, 1.7, -0.12), 0.012, 0.004), "armor", "Head", k(0.01))
    elif style == "combat":
        m.add(rb((0, 1.63, 0.0), (0.095, 0.085, 0.1), 0.04), "armor", "Head", 0)
        m.add(rb((0, 1.64, 0.088), (0.075, 0.025, 0.02), 0.012), "lens", "Head", k(0.004), prio=2)
        for s in (1, -1):
            m.add(sp((s * 0.035, 1.64, 0.1), 0.016), "glow", "Head", 0, prio=4)
            m.add(cyl(P(s * 0.1, 1.64, 0), P(s * 0.115, 1.64, 0), k(0.035), k(0.008)), "dark", "Head", k(0.004))
        m.add(cyl(P(0.06, 1.7, -0.03), P(0.06, 1.82, -0.04), k(0.006), k(0.002)), "dark", "Head", 0)
    else:
        m.add(rb((0, 1.62, 0.02), (0.11, 0.09, 0.105), 0.04), "armor", "Head", 0)
        m.add(rb((0, 1.63, 0.11), (0.09, 0.02, 0.02), 0.012), "glow", "Head", k(0.004), prio=3)
        m.add(rb((0, 1.57, 0.1), (0.07, 0.025, 0.03), 0.015), "dark", "Head", k(0.01), prio=1)
        if style == "king":
            for i in range(7):
                a = (i - 3) * 0.32
                x, z = math.sin(a) * 0.1, math.cos(a) * 0.09
                m.add(cn((x, 1.69, z - 0.01), (x * 1.2, 1.8 + 0.05 * (i % 2 == 1) + (0.06 if i == 3 else 0), z * 1.15 - 0.01), 0.022, 0.006), "glow" if i == 3 else "armor", "Head", k(0.012), prio=2)
            m.add(torus(P(0, 1.69, 0.0), k(0.105), k(0.018)), "armor", "Head", k(0.01), prio=1)
    m.add(cn((0, 1.46, -0.01), (0, 1.58, 0), 0.045, 0.04), "joint", "Neck", k(0.01))
    for i in range(3):
        m.add(torus(P(0, 1.48 + i * 0.03, -0.01), k(0.046), k(0.01)), "dark", "Neck", 0)
    # torso
    cw = 0.2 if big else (0.15 if style == "hunter" else 0.18)
    m.add(rb((0, 1.32, 0.0), (cw, 0.15, 0.12), 0.06), "armor", "Chest", k(0.02))
    m.add(rb((0, 1.31, 0.02), (cw * 0.75, 0.11, 0.115), 0.04), "body", "Chest", k(0.02), prio=1)
    m.add(cyl(P(0, 1.3, 0.11), P(0, 1.3, 0.145), k(0.05 if big else 0.04), k(0.01)), "dark", "Chest", k(0.006), prio=2)
    m.add(cyl(P(0, 1.3, 0.12), P(0, 1.3, 0.152), k(0.032 if big else 0.026), k(0.006)), "glow", "Chest", 0, prio=4)
    m.sub(rb((0, 1.385, 0.13), (cw * 0.7, 0.004, 0.03), 0.002), k(0.002))
    m.sub(rb((0, 1.225, 0.13), (cw * 0.6, 0.004, 0.03), 0.002), k(0.002))
    m.add(cn((0, 1.2, -0.01), (0, 1.0, 0), 0.07, 0.08), "joint", "Spine", k(0.02))
    for i in range(3):
        m.add(rb((0, 1.18 - i * 0.055, 0.02), (cw * 0.55 - i * 0.01, 0.022, 0.085), 0.012), "body", "Spine", k(0.008), prio=1)
    m.add(rb((0, 0.97, 0.0), (0.15 if big else 0.13, 0.07, 0.1), 0.04), "armor", "Hips", k(0.015))
    m.add(rb((0, 1.3, -0.12), (cw * 0.7, 0.12, 0.05), 0.03), "dark", "Chest", k(0.02), prio=1)
    for s in (1, -1):
        m.add(cyl(P(s * 0.06, 1.33, -0.17), P(s * 0.06, 1.25, -0.17), k(0.025), k(0.008)), "glow" if style != "combat" else "dark", "Chest", k(0.004), prio=2)
    if big:
        for s in (1, -1):
            m.add(cyl(P(s * 0.12, 1.42, -0.15), P(s * 0.14, 1.62, -0.2), k(0.035), k(0.01)), "dark", "Chest", k(0.01), prio=2)
            m.add(cyl(P(s * 0.14, 1.6, -0.2), P(s * 0.142, 1.63, -0.2), k(0.028), k(0.005)), "glow", "Chest", 0, prio=4)
    # arms
    for s, n in ((1, "L"), (-1, "R")):
        shp = np.array((s * sh, 1.445, -0.03)); elb = np.array((s * (sh + 0.07), 1.175, -0.04)); wr = np.array((s * (sh + 0.125), 0.945, -0.025))
        shr = 0.1 if big else 0.075
        # shoulder armour
        m.add(el(tuple(shp + (s * 0.02, 0.04, 0)), (shr * 1.25, shr * 0.95, shr * 1.2), R=rot_xyz(0, 0, s * 0.35)), "armor", "UpperArm_" + n, k(0.01), prio=1)
        m.add(sp(tuple(shp), 0.05 if big else 0.042), "joint", "UpperArm_" + n, k(0.01))
        m.add(cn(tuple(shp), tuple(elb), 0.045, 0.04), "joint", "UpperArm_" + n, k(0.01))
        m.add(el(tuple(shp * 0.5 + elb * 0.5), (0.055 if big else 0.048, 0.09, 0.055)), "body", "UpperArm_" + n, k(0.01), prio=1)
        m.add(sp(tuple(elb), 0.042), "joint", "LowerArm_" + n, k(0.006))
        fr = 0.075 if big else 0.052
        if style == "boss" and s == -1:
            # heavy arm cannon
            m.add(cyl(P(*(elb + (0, -0.03, 0))), P(*(wr + (0, -0.12, 0))), k(0.085), k(0.02)), "armor", "LowerArm_" + n, k(0.01), prio=1)
            for i in range(3):
                ang = i * 2.1
                o = np.array((math.cos(ang) * 0.04, 0, math.sin(ang) * 0.04))
                m.add(cyl(P(*(wr + o + (0, -0.08, 0))), P(*(wr + o + (0, -0.24, 0))), k(0.022), k(0.006)), "dark", "LowerArm_" + n, k(0.004), prio=2)
            m.add(cyl(P(*(wr + (0, -0.2, 0))), P(*(wr + (0, -0.25, 0))), k(0.03), k(0.006)), "glow", "LowerArm_" + n, 0, prio=4)
            continue
        m.add(cn(tuple(elb), tuple(wr), fr, fr * 0.8), "armor", "LowerArm_" + n, k(0.012), prio=1)
        m.add(rb(tuple(elb * 0.45 + wr * 0.55 + (s * 0.035, 0, 0)), (0.006, 0.05, 0.02), 0.004), "glow", "LowerArm_" + n, 0, prio=4)
        if style == "hunter":
            m.add(rb(tuple(wr + (s * 0.03, -0.12, 0.03)), (0.006, 0.15, 0.02), 0.004, R=rot_xyz(0.25, 0, 0)), "glow", "LowerArm_" + n, k(0.004), prio=3)
        # hand: palm + three fingers + thumb
        hc = wr + (s * 0.012, -0.06, 0.0)
        hs = 1.4 if big else 1.0
        m.add(rb(tuple(hc), (0.022 * hs, 0.042 * hs, 0.04 * hs), 0.012), "dark", "Hand_" + n, k(0.006))
        for fz in (-0.025, 0.0, 0.025):
            m.add(cn(tuple(hc + (s * 0.005, -0.035 * hs, fz * hs)), tuple(hc + (s * 0.012, -0.09 * hs, fz * hs + 0.012)), 0.011 * hs, 0.009 * hs), "joint", "Hand_" + n, k(0.004))
        m.add(cn(tuple(hc + (-s * 0.01, -0.01, 0.04 * hs)), tuple(hc + (-s * 0.012, -0.05 * hs, 0.06 * hs)), 0.011 * hs, 0.009 * hs), "joint", "Hand_" + n, k(0.004))
    # legs
    for s, n in ((1, "L"), (-1, "R")):
        hp = np.array((s * hip, 0.93, 0)); kn = np.array((s * (hip + 0.01), 0.52, 0.01)); an = np.array((s * (hip + 0.015), 0.11, -0.012))
        tr = 0.085 if big else (0.06 if style == "hunter" else 0.072)
        m.add(sp(tuple(hp), 0.06), "joint", "UpperLeg_" + n, k(0.01))
        m.add(cn(tuple(hp), tuple(kn), 0.05, 0.045), "joint", "UpperLeg_" + n, k(0.01))
        m.add(el(tuple(hp * 0.55 + kn * 0.45 + (0, 0, 0.01)), (tr, 0.16, tr * 1.05)), "armor", "UpperLeg_" + n, k(0.01), prio=1)
        m.add(sp(tuple(kn), 0.05), "joint", "LowerLeg_" + n, k(0.006))
        m.add(rb(tuple(kn + (0, 0, 0.045)), (0.042, 0.05, 0.02), 0.014), "body", "LowerLeg_" + n, k(0.004), prio=2)
        m.add(cn(tuple(kn + (0, -0.06, -0.01)), tuple(an + (0, 0.05, 0)), tr * 0.95, tr * 0.7), "armor", "LowerLeg_" + n, k(0.012), prio=1)
        m.add(rb(tuple(kn * 0.5 + an * 0.5 + (0, 0, tr * 0.9)), (0.012, 0.08, 0.006), 0.004), "glow", "LowerLeg_" + n, 0, prio=4)
        fs = 1.25 if big else 1.0
        m.add(rb((s * (hip + 0.015), 0.05, 0.04 * fs), (0.055 * fs, 0.05, 0.12 * fs), 0.03), "body", "Foot_" + n, k(0.015), prio=1)
        m.add(rb((s * (hip + 0.015), 0.012, 0.04 * fs), (0.06 * fs, 0.012, 0.125 * fs), 0.006), "dark", "Foot_" + n, k(0.004), prio=2)
    if style == "king":
        # cape hanging from the shoulders
        def cape(Pp):
            q = Pp / sc
            y = q[:, 1]
            t = np.clip((1.45 - y) / 1.0, 0, 1)
            zc = -0.15 - 0.12 * t - 0.012 * np.sin(q[:, 0] * 40)
            hw = 0.22 + 0.15 * t
            d1 = np.abs(q[:, 2] - zc) - 0.012
            d2 = np.abs(q[:, 0]) - hw
            d3 = np.maximum(y - 1.47, 0.45 - y)
            return np.maximum(np.maximum(d1, d2), d3) * sc
        m.add(cape, "dark", "Chest", k(0.01), tint=(0.5, 0.08, 0.1), prio=1)
    lo = np.array((-0.6, 0.0, -0.4)) * sc
    hi = np.array((0.6, 1.86, 0.3)) * sc
    res = 0.0165 * sc * (1.0 if not big else 0.95)
    return m, m.build(res, bounds=(lo, hi))

def drone():
    m = Model("Drone")
    robot_mats(m, "c9ced6", "e6e9ee", "ff2a2a", "202328")
    m.bone("Root", None, (0, 0, 0))
    m.bone("Body", "Root", (0, 1.9, 0))
    m.bone("Fin_L", "Body", (0.42, 1.9, -0.05))
    m.bone("Fin_R", "Body", (-0.42, 1.9, -0.05))
    m.bone("Claw", "Body", (0, 1.55, 0.05))
    c = np.array((0, 1.9, 0))
    m.add(sphere(c, 0.42), "armor", "Body", 0)
    m.sub(torus(c, 0.42, 0.012), 0.003)
    m.sub(torus(c, 0.42, 0.012, Rm=rot_xyz(math.pi / 2, 0, 0)), 0.003)
    m.add(cyl(c + (0, 0, 0.3), c + (0, 0, 0.44), 0.2, 0.03), "dark", "Body", 0.01, prio=2)
    m.add(sphere(c + (0, 0, 0.34), 0.15), "lens", "Body", 0, prio=3)
    m.add(sphere(c + (0, 0, 0.44), 0.075), "glow", "Body", 0, prio=5)
    m.add(torus(c + (0, 0, 0.44), 0.17, 0.018, Rm=rot_xyz(math.pi / 2, 0, 0)), "body", "Body", 0.004, prio=4)
    m.add(torus(c, 0.44, 0.03), "body", "Body", 0.01, prio=1)
    for i in range(6):
        a = i * math.tau / 6
        m.add(sphere(c + (math.sin(a) * 0.44, 0, math.cos(a) * 0.44), 0.02), "glow", "Body", 0, prio=5)
    m.add(cyl(c + (0, 0.35, -0.05), c + (0, 0.62, -0.08), 0.012, 0.004), "dark", "Body", 0.004)
    m.add(sphere(c + (0, 0.63, -0.08), 0.025), "glow", "Body", 0, prio=5)
    for s, n in ((1, "L"), (-1, "R")):
        fc = c + (s * 0.5, 0, -0.05)
        m.add(cyl(c + (s * 0.35, 0, -0.05), fc + (s * 0.08, 0, 0), 0.08, 0.02), "body", "Fin_" + n, 0.01, prio=1)
        m.add(rbox(fc + (s * 0.12, 0.05, -0.05), (0.02, 0.18, 0.24), 0.015, R=rot_xyz(0.2, 0, s * 0.25)), "armor", "Fin_" + n, 0.01, prio=2)
        m.add(cyl(fc + (s * 0.13, -0.1, -0.12), fc + (s * 0.13, -0.17, -0.12), 0.045, 0.01), "dark", "Fin_" + n, 0.005, prio=2)
        m.add(cyl(fc + (s * 0.13, -0.165, -0.12), fc + (s * 0.13, -0.18, -0.12), 0.03, 0.005), "glow", "Fin_" + n, 0, prio=4)
    # underside claw
    m.add(cyl(c + (0, -0.38, 0.02), c + (0, -0.5, 0.04), 0.07, 0.02), "dark", "Claw", 0.01, prio=1)
    for i in range(3):
        a = i * math.tau / 3
        o = np.array((math.sin(a) * 0.05, 0, math.cos(a) * 0.05))
        m.add(cone(c + (0, -0.5, 0.04) + o, c + (0, -0.66, 0.04) + o * 1.8, 0.018, 0.008), "body", "Claw", 0.006)
    return m, m.build(0.021, bounds=((-0.72, 1.15, -0.55), (0.72, 2.6, 0.55)))

def drone_anims():
    S, C = math.sin, math.cos
    def idle(t, d=2.0):
        p = math.tau * t / d
        return {"Body": (0.05 * S(p), 0.15 * S(p * 0.5), 0.04 * C(p)), "Fin_L": (0, 0, 0.1 * S(p * 2)), "Fin_R": (0, 0, -0.1 * S(p * 2)), "Claw": (0.1 * S(p), 0, 0)}, {"Body": (0, 0.08 * S(p), 0)}
    def move(t, d=1.0):
        p = math.tau * t / d
        return {"Body": (0.3, 0.05 * S(p), 0.06 * S(p)), "Fin_L": (0.2, 0, 0.25 + 0.15 * S(p * 2)), "Fin_R": (0.2, 0, -0.25 - 0.15 * S(p * 2)), "Claw": (-0.4, 0, 0)}, {"Body": (0, 0.06 * S(p * 2), 0)}
    def attack(t, d=0.6):
        k1 = anims.seg(t, 0, 0.15); k2 = anims.seg(t, 0.15, 0.3); k3 = anims.seg(t, 0.32, d)
        lunge = k2 * (1 - k3)
        return {"Body": (-0.3 * k1 * (1 - k2) + 0.5 * lunge, 0, 0), "Claw": (-1.0 * lunge, 0, 0), "Fin_L": (0, 0, 0.6 * lunge), "Fin_R": (0, 0, -0.6 * lunge)}, {"Body": (0, -0.1 * lunge, -0.25 * k1 * (1 - k2) + 0.6 * lunge)}
    def hit(t, d=0.4):
        k = math.exp(-t * 7)
        return {"Body": (-0.35 * k, 0.3 * k * S(t * 40), 0.2 * k)}, {"Body": (0, 0.05 * k, -0.2 * k)}
    def death(t, d=1.2):
        k = anims.seg(t, 0, 0.8)
        return {"Body": (1.8 * k, 0.6 * k, 0.9 * k), "Fin_L": (0, 0, -0.7 * k), "Fin_R": (0, 0, 0.7 * k), "Claw": (0.8 * k, 0, 0)}, {"Body": (0, -1.45 * k * k, 0.2 * k)}
    return {"Idle": (2.0, 30, idle), "Walk": (1.0, 30, move), "Run": (1.0, 30, move), "Attack": (0.6, 30, attack), "Hit": (0.4, 30, hit), "Death": (1.2, 30, death)}

# ================================================================= WEAPONS
def weapon(i):
    """grip at origin, weapon points along +Z, top along +Y"""
    m = Model("Weapon%d" % i)
    m.mat("grip", lin("1b1c1f"), 0.1, 0.75)
    m.mat("metal", lin("aab0b8"), 0.9, 0.28)
    m.mat("dark", lin("33363c"), 0.8, 0.4)
    m.mat("trim", lin("c8a050"), 0.9, 0.3)
    col = ["cccccc", "ffd21a", "00e5ff", "ff2030", "ff40ff", "ff8a00"][i]
    m.mat("glow", lin(col), 0.0, 0.3, emit=lin(col))
    if i == 1:   # stun baton
        m.add(cyl((0, 0, -0.12), (0, 0, 0.1), 0.02, 0.006), "grip", None, 0)
        for z in np.linspace(-0.1, 0.08, 6):
            m.add(torus((0, 0, z), 0.021, 0.004, Rm=rot_xyz(math.pi / 2, 0, 0)), "grip", None, 0.003)
        m.add(cyl((0, 0, -0.14), (0, 0, -0.11), 0.026, 0.008), "dark", None, 0.004)
        m.add(cyl((0, 0, 0.1), (0, 0, 0.13), 0.034, 0.008), "dark", None, 0.004)
        m.add(cone((0, 0, 0.12), (0, 0, 0.5), 0.022, 0.018), "metal", None, 0.006)
        for z in (0.2, 0.28, 0.36, 0.44):
            m.add(torus((0, 0, z), 0.022, 0.006, Rm=rot_xyz(math.pi / 2, 0, 0)), "glow", None, 0.0, prio=3)
        for a in range(2):
            x = 0.018 * (1 if a else -1)
            m.add(cone((x, 0, 0.48), (x * 1.6, 0, 0.56), 0.008, 0.005), "metal", None, 0.004)
            m.add(sphere((x * 1.6, 0, 0.565), 0.01), "glow", None, 0, prio=4)
        return m, m.build(0.005, bounds=((-0.06, -0.06, -0.16), (0.06, 0.06, 0.6)))
    if i == 2:   # energy pistol (grip along -Y, barrel +Z)
        m.add(rbox((0, -0.06, -0.01), (0.016, 0.06, 0.022), 0.012, R=rot_xyz(-0.25, 0, 0)), "grip", None, 0)
        m.add(rbox((0, 0.02, 0.06), (0.02, 0.028, 0.11), 0.01), "dark", None, 0.006)
        m.add(rbox((0, 0.035, 0.07), (0.018, 0.015, 0.105), 0.008), "metal", None, 0.004, prio=1)
        m.add(cyl((0, 0.02, 0.15), (0, 0.02, 0.22), 0.016, 0.004), "metal", None, 0.004)
        m.add(cyl((0, 0.02, 0.215), (0, 0.02, 0.225), 0.011, 0.002), "glow", None, 0, prio=4)
        for z in (0.17, 0.19):
            m.add(torus((0, 0.02, z), 0.017, 0.003, Rm=rot_xyz(math.pi / 2, 0, 0)), "glow", None, 0, prio=3)
        m.add(cyl((0, -0.02, 0.06), (0, -0.02, 0.12), 0.012, 0.003), "glow", None, 0.002, prio=3)
        m.add(torus((0, -0.03, 0.025), 0.022, 0.004, Rm=rot_xyz(0, 0, math.pi / 2)), "dark", None, 0.002)
        m.sub(rbox((0, 0.052, 0.07), (0.022, 0.003, 0.08), 0.001), 0.001)
        m.add(rbox((0, 0.056, 0.02), (0.006, 0.008, 0.012), 0.003), "dark", None, 0.002)
        return m, m.build(0.0035, bounds=((-0.04, -0.13, -0.05), (0.04, 0.07, 0.24)))
    if i == 3:   # cyber sword
        m.add(cyl((0, 0, -0.13), (0, 0, 0.08), 0.019, 0.006), "grip", None, 0)
        for z in np.linspace(-0.11, 0.06, 8):
            m.add(torus((0, 0, z), 0.019, 0.0045, Rm=rot_xyz(math.pi / 2, 0, 0)), "grip", None, 0.002)
        m.add(sphere((0, 0, -0.15), 0.028), "trim", None, 0.006)
        m.add(rbox((0, 0, 0.1), (0.11, 0.022, 0.022), 0.012), "dark", None, 0.006)
        for s in (1, -1):
            m.add(cone((s * 0.1, 0, 0.1), (s * 0.13, 0, 0.14), 0.02, 0.008), "trim", None, 0.006)
        m.add(sphere((0, 0, 0.1), 0.02), "glow", None, 0, prio=4)
        def blade(P):
            z = P[:, 2]
            t = np.clip((z - 0.12) / 0.82, 0, 1)
            hw = 0.038 * (1 - t ** 3) + 0.002
            th = 0.008 * (1 - t) + 0.002
            dx = np.abs(P[:, 0]) - hw
            dy = np.abs(P[:, 1]) - th * np.clip(1 - np.abs(P[:, 0]) / np.maximum(hw, 1e-4), 0.15, 1)
            dz = np.maximum(0.12 - z, z - 0.95)
            return np.maximum(np.maximum(dx, dy), dz)
        m.add(blade, "metal", None, 0.004)
        def edge(P):
            z = P[:, 2]
            t = np.clip((z - 0.12) / 0.82, 0, 1)
            hw = 0.038 * (1 - t ** 3) + 0.002
            return np.maximum(np.maximum(np.abs(np.abs(P[:, 0]) - hw) - 0.003, np.abs(P[:, 1]) - 0.0035), np.maximum(0.13 - z, z - 0.94))
        m.add(edge, "glow", None, 0, prio=4)
        m.sub(rbox((0, 0.0, 0.45), (0.006, 0.02, 0.28), 0.003), 0.002)
        m.add(rbox((0, 0.0, 0.45), (0.003, 0.004, 0.27), 0.002), "glow", None, 0, prio=4)
        return m, m.build(0.0042, bounds=((-0.15, -0.04, -0.19), (0.15, 0.04, 0.97)))
    if i == 4:   # laser rifle (held at the pistol grip)
        m.add(rbox((0, -0.055, 0.0), (0.017, 0.055, 0.024), 0.012, R=rot_xyz(-0.25, 0, 0)), "grip", None, 0)
        m.add(rbox((0, 0.02, 0.1), (0.028, 0.04, 0.2), 0.016), "dark", None, 0.008)
        m.add(rbox((0, 0.045, 0.1), (0.025, 0.02, 0.18), 0.012), "metal", None, 0.006, prio=1)
        m.add(rbox((0, 0.0, -0.17), (0.02, 0.05, 0.09), 0.02, R=rot_xyz(0.1, 0, 0)), "grip", None, 0.01)
        m.add(rbox((0, -0.035, -0.1), (0.016, 0.03, 0.035), 0.012), "grip", None, 0.01)
        m.add(cyl((0, 0.02, 0.29), (0, 0.02, 0.52), 0.02, 0.005), "metal", None, 0.006)
        for z in (0.33, 0.38, 0.43, 0.48):
            m.add(torus((0, 0.02, z), 0.022, 0.0045, Rm=rot_xyz(math.pi / 2, 0, 0)), "glow", None, 0.0, prio=3)
        m.add(cyl((0, 0.02, 0.515), (0, 0.02, 0.53), 0.014, 0.003), "glow", None, 0, prio=4)
        m.add(cyl((0, 0.1, 0.02), (0, 0.1, 0.16), 0.02, 0.005), "dark", None, 0.004)
        m.add(cyl((0, 0.1, 0.158), (0, 0.1, 0.165), 0.016, 0.002), "glow", None, 0, prio=4)
        m.add(rbox((0, 0.075, 0.09), (0.008, 0.012, 0.03), 0.004), "dark", None, 0.004)
        m.add(rbox((0, -0.035, 0.12), (0.018, 0.03, 0.05), 0.01), "glow", None, 0.004, prio=2)
        m.add(rbox((0, -0.02, 0.24), (0.02, 0.02, 0.05), 0.012), "grip", None, 0.006)
        return m, m.build(0.0048, bounds=((-0.05, -0.12, -0.28), (0.05, 0.14, 0.55)))
    if i == 5:   # power hammer
        m.add(cyl((0, 0, -0.2), (0, 0, 0.7), 0.022, 0.006), "dark", None, 0)
        for z in np.linspace(-0.18, 0.1, 9):
            m.add(torus((0, 0, z), 0.023, 0.005, Rm=rot_xyz(math.pi / 2, 0, 0)), "grip", None, 0.002, prio=1)
        m.add(cyl((0, 0, -0.24), (0, 0, -0.2), 0.03, 0.01), "metal", None, 0.004)
        hc = np.array((0, 0, 0.78))
        m.add(rbox(hc, (0.16, 0.085, 0.085), 0.025), "metal", None, 0.01)
        m.add(rbox(hc, (0.12, 0.09, 0.09), 0.02), "dark", None, 0.004, prio=1)
        for s in (1, -1):
            m.add(cyl(hc + (s * 0.15, 0, 0), hc + (s * 0.2, 0, 0), 0.08, 0.015), "metal", None, 0.006)
            m.add(cyl(hc + (s * 0.198, 0, 0), hc + (s * 0.205, 0, 0), 0.055, 0.003), "glow", None, 0, prio=4)
        for x in (-0.06, 0.0, 0.06):
            m.add(rbox(hc + (x, 0, 0.088), (0.012, 0.06, 0.006), 0.003), "glow", None, 0, prio=4)
            m.add(rbox(hc + (x, 0, -0.088), (0.012, 0.06, 0.006), 0.003), "glow", None, 0, prio=4)
        m.add(cone(hc + (0, 0.08, 0), hc + (0, 0.16, 0), 0.03, 0.01), "metal", None, 0.008)
        return m, m.build(0.006, bounds=((-0.24, -0.11, -0.27), (0.24, 0.2, 0.9)))
    raise ValueError

# ================================================================= main
def run(tag, fn):
    if ONLY and tag not in ONLY:
        return
    t = time.time()
    fn()
    print(tag, "%.1fs" % (time.time() - t), flush=True)

VARIANTS = {
    "survivor": {},
    "hero_f": {"jacket": "2f3640", "vest": "4a3a5a", "pants": "2b2d33", "skin": "d6a07e", "hair": "3a2418", "pack": "3a3440", "led": "e040fb", "boot": "2a2226"},
    "npc_a": {"jacket": "3f5f80", "vest": "2a2f38", "pants": "343a44", "skin": "8a5a40", "hair": "0d0b0a", "pack": "3a4048", "led": "76ff03"},
    "npc_b": {"jacket": "8a4a32", "vest": "3a3128", "pants": "3b3a36", "skin": "e0aa88", "hair": "6a4a2a", "pack": "4a4a42", "led": "ffb300"},
}

def do_survivor():
    A = anims.humanoid()
    for tag, pal in VARIANTS.items():
        if ONLY and tag not in ONLY and "survivor" not in ONLY:
            continue
        m, M = survivor(pal, female=(tag == "hero_f"))
        print(" ", tag, "verts", len(M["v"]), "tris", len(M["f"]))
        export(f"{OUT}/{tag}.glb", m, M, A)

ROBOTS = {
    "robot_hunter": (0.9 * 1.6, "343a44", "b8bec8", "ff2a2a", "hunter"),
    "robot_combat": (1.0 * 1.6, "4a5058", "dfe3e8", "ff6a00", "combat"),
    "robot_boss": (1.95, "2b2f36", "8e98a4", "ff1a1a", "boss"),
    "robot_king": (2.1, "1c1d22", "b08d3a", "ff0040", "king"),
}

def do_robot(tag):
    sc, b, a, g, st = ROBOTS[tag]
    m, M = humanoid_robot(tag, sc, b, a, g, st)
    print(" ", tag, "verts", len(M["v"]), "tris", len(M["f"]))
    heavy = 1.25 if st in ("boss", "king") else 1.0
    A = anims.humanoid(robot=True, heavy=heavy)
    # scale hips translations to the rig size
    A2 = {}
    for k, (d, fps, fn) in A.items():
        def g(t, fn=fn):
            r, tr = fn(t)
            return r, {kk: tuple(x * sc for x in v) for kk, v in tr.items()}
        A2[k] = (d, fps, g)
    export(f"{OUT}/{tag}.glb", m, M, A2)

def do_drone():
    m, M = drone()
    print(" drone verts", len(M["v"]), "tris", len(M["f"]))
    export(f"{OUT}/robot_drone.glb", m, M, drone_anims())

def do_weapons():
    for i in range(1, 6):
        m, M = weapon(i)
        print(" weapon", i, "tris", len(M["f"]))
        export(f"{OUT}/weapon_{i}.glb", m, M)

if __name__ == "__main__":
    # ตัวละครมนุษย์ย้ายไปสร้างที่ people.py แล้ว (survivor() ด้านบนเก็บไว้อ้างอิงรุ่นเก่า)
    run("drone", do_drone)
    for t in ROBOTS:
        run(t, lambda t=t: do_robot(t))
    run("weapons", do_weapons)
