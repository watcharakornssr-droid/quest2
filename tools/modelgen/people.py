"""ตัวละครมนุษย์ทั้งหมด: ตัวที่เล่นได้ 4 ตัว + NPC 6 ตัว ใช้โครงกระดูก/ท่าทางชุดเดียวกัน
แต่ละตัวมีรูปร่าง ทรงผม ชุด และอุปกรณ์ของตัวเอง
ใช้: python people.py <โฟลเดอร์ผลลัพธ์> [ชื่อตัวละคร ...]"""
import sys, math
import numpy as np
from sdf import *
from models import human_bones, head, merge, lin
import anims

SK = (0.0, 0.55)
def mx(*fs):
    return lambda P: np.maximum.reduce([f(P) for f in fs])
def mn(*fs):
    return lambda P: np.minimum.reduce([f(P) for f in fs])
def yb(a, b):
    return lambda P: np.abs(P[:, 1] - (a + b) / 2) - (b - a) / 2
def xb(a, b):
    return lambda P: np.abs(P[:, 0] - (a + b) / 2) - (b - a) / 2
def ax(w):
    return lambda P: np.abs(P[:, 0]) - w
front = lambda P: -P[:, 2]
back = lambda P: P[:, 2]
def off(f, t):
    return lambda P: f(P) - t
def neg(f):
    return lambda P: -f(P)
RX = rot_xyz(math.pi / 2, 0, 0)     # วงแหวนหันไปทาง +z
RZ = rot_xyz(0, 0, math.pi / 2)     # วงแหวนหันไปทาง +x

# ------------------------------------------------------------------ หัว: ทรงผม หมวก แว่น หนวดเครา
class Head:
    def __init__(s, m, skull, hairline, grooves, ss):
        s.m, s.skull, s.hl, s.gr, s.ss = m, skull, hairline, grooves, ss
    def add(s, f, mat="hair", k=0.006, prio=3, **kw):
        s.m.add(f, mat, "Head", k, prio=prio, **kw)
    def layer(s, t=0.0085, mask=None, freq=75, amp=0.0005):
        def f(P):
            u = P[:, 1] - s.hl(P)
            d = s.skull(P) - (t * s.ss(-0.002, 0.03, u) - 0.0018)
            return np.maximum(d, mask(P)) if mask else d
        s.add(s.gr(f, amp, freq), prio=0, k=0.004)
    def shell(s, t, mask, mat, prio=4, k=0.002, **kw):
        s.add(mx(off(s.skull, t), mask), mat, k, prio, **kw)
    def beard(s, t=0.012, full=True, tint=1.0):
        mouth = ellipsoid((0, 1.584, 0.09), (0.025, 0.0125, 0.04))
        top = lambda P: P[:, 1] - np.where(P[:, 2] < 0.035, 1.655, 1.603 - 0.02 * s.ss(0.02, 0.05, np.abs(P[:, 0])) + 0.03 * s.ss(0.05, 0.075, np.abs(P[:, 0])))
        s.add(s.gr(mx(off(s.skull, t), top, lambda P: -0.004 - P[:, 2], neg(mouth)), 0.0008, 60), "hair", 0.006, 2, tint=tint)
        if full:
            s.add(s.gr(ellipsoid((0, 1.545, 0.06), (0.043, 0.036, 0.034)), 0.0012, 60), "hair", 0.02, 2, tint=tint)
    def chin(s, tint=1.0):
        s.add(ellipsoid((0, 1.556, 0.0605), (0.031, 0.0205, 0.025)), "hair", 0.012, 2, tint=tint)
    def moustache(s, r=0.0065, w=0.034, droop=0.012):
        for g in (1, -1):
            s.add(cone((g * 0.003, 1.6035, 0.099), (g * w, 1.602 - droop, 0.083), r, r * 0.5), "hair", 0.004, 4)
    def glasses(s, mat="strap", r=0.02, square=False):
        for g in (1, -1):
            c = np.array((g * 0.032, 1.659, 0.1))
            if square:
                q = [(-1, -.8), (-.8, -1), (.8, -1), (1, -.8), (1, .8), (.8, 1), (-.8, 1), (-1, .8)]
                s.m.tube([c + (x * 0.0235, y * 0.0155, 0) for x, y in q], 0.0026, mat, "Head", closed=True)
            else:
                s.m.ring(c, r, 0.0024, mat, "Head", RX)
            s.m.tube([(g * 0.053, 1.663, 0.099), (g * 0.074, 1.663, 0.07), (g * 0.09, 1.663, -0.01)], 0.0022, mat, "Head")
        s.m.tube([(-0.011, 1.663, 0.101), (0, 1.666, 0.104), (0.011, 1.663, 0.101)], 0.0022, mat, "Head")
    def headphones(s, mat="strap", ring="led"):
        arc = mx(torus((0, 1.672, -0.01), 0.112, 0.0085, RX), lambda P: 1.672 - P[:, 1])
        s.add(arc, mat, 0.0, 6)
        for g in (1, -1):
            s.add(cyl((g * 0.082, 1.655, -0.01), (g * 0.117, 1.655, -0.01), 0.036, 0.01), mat, 0.004, 6)
            s.m.ring((g * 0.117, 1.655, -0.01), 0.024, 0.0045, ring, "Head", RZ)

def h_raiden(h):
    h.layer(0.005)
    h.beard(0.0035, full=False, tint=0.9)
    h.chin(0.9)
    band = 1.712
    h.shell(0.013, lambda P: np.abs(P[:, 1] - band + 0.12 * P[:, 2]) - 0.011, "strap", 6)
    h.shell(0.016, lambda P: band + 0.008 - 0.12 * P[:, 2] - P[:, 1], "accent", 5)
    h.add(ellipsoid((-0.026, 1.752, -0.012), (0.124, 0.034, 0.12), rot_xyz(-0.1, 0, 0.24)), "accent", 0.02, 5)
    h.m.cube((0.04, 1.732, 0.1), (0.011, 0.015, 0.004), "metal", "Head", rot_xyz(-0.35, 0.35, 0))

def sweep(ys, xc, zc, a, b, groove=9, amp=0.0011):
    """ปอยผมแผ่นเรียบ: หน้าตัดวงรีกวาดตามแนวตั้ง (จุดกลาง xc,zc ครึ่งกว้าง a ครึ่งหนา b ที่ความสูง ys) เส้นผมเป็นร่องตามยาว"""
    yy = np.linspace(min(ys), max(ys), 80)
    o = np.argsort(ys)
    def sm(v):
        w = np.interp(yy, np.array(ys)[o], np.array(v)[o])
        k = np.hanning(17); k /= k.sum()
        return np.convolve(np.pad(w, 8, mode="edge"), k, "valid")
    X, Z, A_, B_ = sm(xc), sm(zc), sm(a), sm(b)
    def f(P):
        y = P[:, 1]
        x0, z0, aa, bb = (np.interp(y, yy, v) for v in (X, Z, A_, B_))
        u, v = (P[:, 0] - x0) / aa, (P[:, 2] - z0) / bb
        k0 = np.sqrt(u * u + v * v); k1 = np.sqrt((u / aa) ** 2 + (v / bb) ** 2)
        d = np.where(k0 > 0.05, k0 * (k0 - 1) / np.maximum(k1, 1e-6), -np.minimum(aa, bb))
        d = d + amp * np.sin(u * groove) * np.clip(1 - 0.15 * np.abs(u), 0, 1) + amp * 0.5 * np.sin(u * groove * 2.3 + 1)
        return np.maximum(d * 0.85, np.maximum(yy[0] - y, y - yy[-1]))
    return f

def h_maya(h):
    # ผมบลอนด์ยาวแสกกลาง ปล่อยลงหน้าอกสองข้างและกลางหลัง
    def w(P):      # ครึ่งความกว้างช่องเปิดหน้า: แหลมที่รอยแสก กว้างออกตรงแก้ม
        return 0.069 * np.sqrt(np.clip((1.75 - P[:, 1]) / 0.075, 0, 1))
    cap = ellipsoid((0, 1.65, -0.012), (0.088, 0.127, 0.107))
    face = lambda P: np.where(P[:, 2] > 0.012, w(P) - np.abs(P[:, 0]), -1.0)
    def comb(P):   # เส้นผมหวีออกจากรอยแสกกลาง
        return 0.0007 * np.sin(np.arctan2(P[:, 2] + 0.012, 1.80 - P[:, 1] + 0.03) * 60) + 0.0004 * np.sin(P[:, 2] * 380 + 1)
    h.layer(0.006, mask=face)
    h.add(lambda P: mx(off(cap, 0.006), face, lambda P: 1.57 - P[:, 1])(P) + comb(P), "hair", 0.012, 2)
    h.m.sub(cone((0, 1.796, -0.06), (0, 1.764, 0.08), 0.0022, 0.0022), 0.008)
    def lock(f, tint=1.0, k=0.014):
        for b, lo, hi in (("Head", 1.54, 1.9), ("Neck", 1.45, 1.55), ("Chest", 1.0, 1.46)):
            h.m.add(mx(f, yb(lo, hi)), "hair", b, k if b == "Head" else 0.0, prio=2, tint=tint)
    Y = [1.757, 1.725, 1.67, 1.60, 1.52, 1.44, 1.36, 1.28, 1.20, 1.165]
    for g in (1, -1):
        lock(sweep(Y, [g * v for v in (.04, .066, .079, .085, .09, .094, .096, .095, .092, .09)],
                   [.018, .022, .026, .028, .04, .074, .106, .122, .121, .118],
                   [.004, .013, .017, .023, .031, .036, .037, .034, .024, .008],
                   [.006, .024, .032, .034, .031, .023, .019, .017, .012, .005], 9))
    Yb = [1.74, 1.66, 1.57, 1.48, 1.40, 1.30, 1.20, 1.13, 1.09]
    lock(sweep(Yb, [0] * 9, [-.05, -.068, -.075, -.092, -.115, -.125, -.123, -.118, -.115],
               [.06, .083, .094, .103, .112, .113, .104, .08, .045],
               [.05, .055, .05, .042, .031, .027, .023, .015, .006], 24, 0.0013), 0.93, 0.02)

def h_joe(h):
    h.beard(0.014)
    h.moustache(0.009, 0.036)
    h.layer(0.003, mask=lambda P: P[:, 1] - 1.70)     # หัวล้านด้านบน
    h.shell(0.008, lambda P: np.abs(P[:, 1] - 1.722 + 0.1 * P[:, 2]) - 0.009, "strap", 6)
    for g in (1, -1):
        h.add(cyl((g * 0.034, 1.722, 0.07), (g * 0.037, 1.727, 0.118), 0.029, 0.006), "metal", 0.0, 6)
        h.add(cyl((g * 0.037, 1.727, 0.112), (g * 0.0372, 1.7272, 0.1205), 0.0225, 0.002), "accent", 0.0, 12)

def h_kim(h):
    h.layer(0.012)
    h.add(h.gr(mx(off(h.skull, 0.018), lambda P: 1.585 - P[:, 1], lambda P: P[:, 2] - 0.012), 0.0015, 50), "hair", 0.008, 2)
    # หมวกปีกกว้างนักสำรวจ
    brim = lambda P: ellipsoid((0, 1.722, -0.005), (0.205, 0.0125, 0.2))(P - np.stack([0 * P[:, 0], 0.9 * P[:, 0] ** 2, 0 * P[:, 0]], 1))
    h.add(lambda P: brim(P) * 0.7, "accent", 0.0, 6)
    h.add(mx(ellipsoid((0, 1.735, -0.008), (0.101, 0.105, 0.116)), lambda P: 1.72 - P[:, 1]), "accent", 0.012, 5)
    h.m.sub(ellipsoid((0, 1.855, -0.005), (0.022, 0.03, 0.09)), 0.02)
    h.add(mx(off(ellipsoid((0, 1.735, -0.008), (0.101, 0.105, 0.116)), 0.004), yb(1.73, 1.752)), "strap", 0.0, 9)

def h_doctor(h):
    h.layer(0.011)
    h.add(h.gr(sphere((0, 1.775, -0.07), 0.046), 0.0016, 30), "hair", 0.01, 3)
    h.add(torus((0, 1.752, -0.052), 0.03, 0.006, rot_xyz(-0.7, 0, 0)), "accent", 0.0, 6)
    h.glasses("accent")

def h_office(h):
    h.layer(0.012)
    top = lambda P: (1.716 + 0.25 * P[:, 0]) - P[:, 1]
    h.add(h.gr(mx(off(h.skull, 0.022), top), 0.0014, 40), "hair", 0.01, 2)
    h.add(h.gr(cone((0.052, 1.735, 0.07), (-0.05, 1.748, 0.075), 0.015, 0.021), 0.0012, 50), "hair", 0.014, 3)
    h.glasses("strap", square=True)

def h_elder(h):
    h.layer(0.014, mask=lambda P: P[:, 1] - 1.697)
    for g in (1, -1):
        h.add(h.gr(ellipsoid((g * 0.083, 1.665, -0.04), (0.022, 0.034, 0.045)), 0.0018, 30), "hair", 0.01, 2)
    h.moustache(0.011, 0.044, 0.02)
    h.beard(0.009)
    h.add(h.gr(cone((0, 1.545, 0.07), (0, 1.475, 0.075), 0.034, 0.012), 0.0014, 40), "hair", 0.015, 2)
    h.glasses("metal", 0.018)

def h_builder(h):
    h.layer(0.006)
    h.beard(0.003, full=False)
    h.chin()
    dome = off(ellipsoid((0, 1.70, -0.008), (0.098, 0.105, 0.118)), 0.006)
    h.add(mx(dome, lambda P: 1.712 - P[:, 1]), "accent", 0.0, 6)
    h.add(lambda P: ellipsoid((0, 1.713, 0.018), (0.122, 0.011, 0.156))(P) * 0.7, "accent", 0.006, 6)
    h.add(mx(off(dome, 0.008), ax(0.013), lambda P: 1.73 - P[:, 1]), "accent", 0.003, 6, tint=0.85)

def h_student(h):
    h.layer(0.011)
    # หมวกแก๊ป + ผมเปียสองข้าง
    h.shell(0.017, lambda P: 1.712 - 0.12 * P[:, 2] - P[:, 1], "accent", 6)
    h.add(lambda P: ellipsoid((0, 1.722, 0.115), (0.072, 0.009, 0.075), rot_xyz(0.18, 0, 0))(P) * 0.7, "accent", 0.004, 6, tint=0.85)
    h.add(sphere((0, 1.786, -0.008), 0.01), "accent", 0.002, 6, tint=0.7)
    for g in (1, -1):
        p = [(0.09, 1.60, -0.035), (0.105, 1.555, -0.01), (0.11, 1.51, 0.02), (0.108, 1.475, 0.045)]
        h.add(cone((g * 0.08, 1.67, -0.04), (g * 0.09, 1.60, -0.035), 0.022, 0.016), "hair", 0.01, 2)
        for i, (x, y, z) in enumerate(p):
            h.add(h.gr(ellipsoid((g * x, y, z), (0.02, 0.026, 0.02)), 0.0012, 30), "hair", 0.004, 3)
        h.m.ball((g * 0.108, 1.458, 0.05), 0.013, "accent", "Head", 10)

def h_medic(h):
    def f(P):
        bump = 0.0035 * np.sin(P[:, 0] * 260) * np.sin(P[:, 1] * 250) * np.sin(P[:, 2] * 240)
        e = ellipsoid((0, 1.728, -0.022), (0.132, 0.112, 0.13))(P)
        return np.maximum(e + bump, np.maximum((h.hl(P) + 0.004) - P[:, 1], P[:, 2] - 0.088))
    h.add(f, "hair", 0.006, 2)
    # หน้ากากอนามัย
    m = mx(off(h.skull, 0.012), lambda P: np.abs(P[:, 1] - 1.592) - 0.036, lambda P: 0.022 - P[:, 2])
    h.add(mn(m, mx(off(sphere((0, 1.62, 0.1), 0.0125), 0.006), yb(1.56, 1.628))), "white", 0.006, 7)
    for g in (1, -1):
        h.add(cone((g * 0.068, 1.612, 0.04), (g * 0.09, 1.645, -0.02), 0.002, 0.002), "white", 0.0, 7)

# ------------------------------------------------------------------ ตัว
def person(name, c):
    F = c.get("female", False)
    W, D = c.get("w", 1.0), c.get("d", 1.0)
    ar, lr = c.get("arm", 0.86 if F else 1.0), c.get("leg", 0.92 if F else 1.0)
    m = Model(name)
    human_bones(m)
    base = dict(skin="c08a6a", hair="1c140f", eye="d8d2c8", iris="4a3020", pupil="050505", top="5d6650", inner="d8d8d8", vest="2c312c",
                strap="1d1f1f", pants="4a453a", pad="202224", glove="17181a", boot="3a2c20", sole="121212", metal="9aa0a8",
                pack="5a4c38", led="00e5ff", accent="aa3030", white="e8ecee", lip="a8655a", teeth="f4f0e8")
    base.update(c["pal"])
    met = dict(metal=(0.85, 0.35), pad=(0.2, 0.5), glove=(0, 0.6), boot=(0, 0.6), hair=(0, 0.85), skin=SK, eye=(0, 0.25), iris=(0, 0.08), pupil=(0, 0.05), lip=(0, 0.45), teeth=(0, 0.3))
    for k, v in base.items():
        a, b = met.get(k, (0.0, 0.85))
        m.mat(k, lin(v), a, b, emit=lin(v) if k == "led" else None)
    # ลำตัว: รวมเป็นผิวเดียว แล้วใช้เป็นแบบตัดเสื้อผ้าทุกชั้น (shell)
    tp = [(ellipsoid((0, 1.335, 0), ((0.15 if F else 0.168) * W, 0.155, (0.1 if F else 0.106) * D)), "Chest", 0.0),
          (ellipsoid((0, 1.14, 0), ((0.115 if F else 0.145) * W * c.get("waist", 1.0), 0.16, (0.083 if F else 0.095) * D)), "Spine", 0.05),
          (ellipsoid((0, 0.985, 0), ((0.156 if F else 0.15) * W, 0.105, 0.1 * D)), "Hips", 0.04)]
    if F:
        for g in (1, -1):
            tp.append((ellipsoid((g * 0.062, 1.318, 0.058), (0.066, 0.06, 0.052)), "Chest", 0.03))
    if c.get("belly"):
        tp.append((ellipsoid((0, 1.12, 0.05), (0.145 * W, 0.14, 0.08 + c["belly"])), "Spine", 0.05))
    for g in (1, -1):
        tp.append((cone((0, 1.425, -0.012), (g * 0.185, 1.44, -0.03), 0.064 if F else 0.073, (0.05 if F else 0.06) * (0.4 + 0.6 * ar)), "Chest", 0.04))
    def T(P):
        d = None
        for f, _, k in tp:
            d = f(P) if d is None else smin(d, f(P), k)
        return d
    def bone_y(y):
        return "Chest" if y > 1.23 else ("Spine" if y > 1.05 else "Hips")
    def shell(t, mask, mat, y0, y1, prio=2, k=0.003, tint=1.0):
        """ชั้นเสื้อผ้าหนา t ตามรูปตัว แบ่งตามกระดูกแต่ละช่วงความสูง"""
        for b, lo, hi in (("Hips", 0.8, 1.05), ("Spine", 1.05, 1.23), ("Chest", 1.23, 1.6)):
            if y1 > lo and y0 < hi:
                m.add(mx(off(T, t), yb(max(y0, lo - 0.012), min(y1, hi + 0.012)), mask), mat, b, k, prio=prio, tint=tint)
    any_ = lambda P: np.full(len(P), -1.0)
    topm = c.get("body_mat", "top")
    for f, b, k in tp:
        m.add(f, c.get("hips_mat", "pants") if b == "Hips" else (c.get("waist_mat", topm) if b == "Spine" else topm), b, max(k, 0.03))
    m.add(cone((0, 1.44, -0.014), (0, 1.5, -0.014), 0.043 if F else 0.047, 0.04 if F else 0.045), "skin", "Neck", 0.012)
    if c.get("hem", True):
        shell(0.006, any_, topm, 0.965, 1.08, prio=1, k=0.01)
    # แขน
    sl = c.get("sleeve", "long")
    hand = c.get("hand", "skin")
    P_ = {}
    for g, n in ((1, "L"), (-1, "R")):
        sh = np.array((g * 0.185, 1.445, -0.03)); el = np.array((g * 0.255, 1.175, -0.04)); wr = np.array((g * 0.31, 0.95, -0.025))
        U, L, H = "UpperArm_" + n, "LowerArm_" + n, "Hand_" + n
        sm = c.get("sleeve_mat", topm)
        a1 = sm if sl != "none" else "skin"; a2 = sm if sl == "long" else "skin"
        q = 1.0 if sl == "long" else 0.86
        m.add(cone(sh, el, 0.056 * ar, 0.045 * ar * q), a1 if sl == "long" else "skin", U, 0.02)
        m.add(ellipsoid(sh * 0.55 + el * 0.45 + (0, 0, 0.005), (0.049 * ar, 0.08, 0.051 * ar)), a1 if sl == "long" else "skin", U, 0.03)
        if sl == "short":
            fit = 0.0 if c.get("tight") else 1.0
            m.add(cone(sh, sh * 0.45 + el * 0.55, (0.055 + 0.005 * fit) * ar + 0.006 - 0.002 * fit, (0.053 + 0.005 * fit) * ar + 0.006), sm, U, 0.012, prio=2)
            m.add(torus(sh * 0.45 + el * 0.55, 0.055 * ar + (0.0 if fit else 0.003), 0.007, rot_xyz(0, 0, g * 0.25)), sm, U, 0.004, tint=0.8, prio=3)
        m.add(cone(el, wr, 0.044 * ar * q, 0.033 * (0.5 + 0.5 * ar) * (1.0 if sl == "long" else 0.85)), a2, L, 0.015)
        m.add(ellipsoid(el * 0.68 + wr * 0.32, (0.044 * ar * q, 0.075, 0.045 * ar * q)), a2, L, 0.03)
        if sl == "long":
            m.add(torus(wr + (0, 0.025, 0), 0.032, 0.0085), sm, L, 0.006, tint=0.8, prio=1)
        hs = 0.9 if F else 1.0
        m.add(rbox((g * 0.325, 0.885, -0.012), (0.018 * hs, 0.05, 0.04 * hs), 0.017 * hs, R=rot_xyz(0, 0, g * 0.18)), hand, H, 0.012)
        m.add(cone((g * 0.337, 0.85, 0.002), (g * 0.343, 0.81, 0.018), 0.021 * hs, 0.017 * hs), hand, H, 0.01)
        m.add(cone((g * 0.313, 0.915, 0.025), (g * 0.31, 0.875, 0.048), 0.013 * hs, 0.011 * hs), hand, H, 0.008)
        P_[n] = (g, sh, el, wr, U, L, H)
    # ขา
    leg = c.get("legs", "pants")
    for g, n in ((1, "L"), (-1, "R")):
        hp = np.array((g * 0.093, 0.93, 0)); kn = np.array((g * 0.105, 0.52, 0.01)); an = np.array((g * 0.11, 0.11, -0.012))
        U, L, Ft = "UpperLeg_" + n, "LowerLeg_" + n, "Foot_" + n
        lo = "skin" if leg in ("shorts", "bare") else "pants"
        m.add(cone(hp, kn, 0.087 * lr, 0.055 * lr), lo, U, 0.03)
        m.add(ellipsoid(hp * 0.6 + kn * 0.4 + (0, 0, 0.012), (0.074 * lr, 0.15, 0.077 * lr)), "skin" if leg == "bare" else "pants", U, 0.04)
        if leg == "shorts":
            m.add(cone(hp, hp * 0.3 + kn * 0.7, 0.094 * lr, 0.083 * lr), "pants", U, 0.02, prio=3)
            m.add(cone((g * 0.108, 0.33, -0.015), an, 0.054 * lr, 0.043), "inner", L, 0.008, prio=2)
            m.add(torus((g * 0.107, 0.335, -0.015), 0.05 * lr, 0.009), "inner", L, 0.004, prio=3, tint=0.8)
        wide = 1.18 if leg == "wide" else 1.0
        m.add(cone(kn, an, 0.054 * lr * wide, 0.039 * wide * wide), lo, L, 0.02)
        m.add(ellipsoid((g * 0.105, 0.37, -0.025), (0.051 * lr * wide, 0.11, 0.054 * lr * wide)), lo, L, 0.04)
        if c.get("shoe", "boot") == "boot":
            m.add(cyl((g * 0.11, 0.06, -0.015), (g * 0.11, 0.215, -0.012), 0.052, 0.025), "boot", Ft, 0.012, prio=1)
            m.add(torus((g * 0.11, 0.212, -0.012), 0.047, 0.01), "boot", Ft, 0.004, prio=2, tint=0.75)
        if c.get("shoe") == "bare":
            m.add(cone(an, (g * 0.11, 0.05, -0.03), 0.034, 0.031), "skin", Ft, 0.012)
            m.add(cone((g * 0.11, 0.055, -0.01), (g * 0.116, 0.024, 0.09), 0.033, 0.022), "skin", Ft, 0.02)
            m.add(ellipsoid((g * 0.116, 0.02, 0.07), (0.041, 0.02, 0.045)), "skin", Ft, 0.02)
            for i, (tx, tz, tr) in enumerate(((-.026, .128, .0135), (-.006, .13, .0105), (.01, .124, .01), (.024, .115, .0095), (.036, .104, .009))):
                m.add(cone((g * (0.116 + tx), 0.018, 0.09), (g * (0.116 + tx), 0.0125, tz), tr, tr), "skin", Ft, 0.004)
            P_["leg" + n] = (g, hp, kn, an, U, L, Ft)
            continue
        m.add(rbox((g * 0.11, 0.048, 0.04), (0.048, 0.043, 0.106), 0.035), "boot", Ft, 0.02, prio=1)
        so = "inner" if c.get("shoe") == "sneaker" else "sole"
        m.add(rbox((g * 0.11, 0.016, 0.04), (0.054, 0.017, 0.115), 0.01), so, Ft, 0.004, prio=2)
        P_["leg" + n] = (g, hp, kn, an, U, L, Ft)
    c["wear"](m, T, shell, P_, any_)
    mh = Model("Head"); human_bones(mh); mh.mats = m.mats
    mh.ao_scale, mh.ao_strength, mh.ao_min, mh.noise = 0.004, 0.9, 0.72, 0.008
    head(mh, F, style=lambda *a: c["head"](Head(*a)), nose=c.get("nose", 1.0), brow=c.get("brow", 1.0), soft=c.get("soft", 0.0), **c.get("face", {}))
    m.ao_strength = c.get("ao", 3.2)
    M = m.build(c.get("res", 0.0115), bounds=((-0.42, 0.0, -0.36), (0.42, 1.55, 0.26)))
    bx = c.get("hb", 0.15)
    MH = mh.build(c.get("hres", 0.0045), pad=0.0, bounds=((-bx, c.get("hy0", 1.45), -max(bx, 0.16)), (bx, 1.86, max(bx, 0.15))))
    return m, merge(M, MH)

# ------------------------------------------------------------------ ชุดและอุปกรณ์
def front_z(T, x, y):
    z = np.linspace(0, 0.3, 601)
    return z[np.argmax(T(np.stack([np.full(601, x), np.full(601, y), z], 1)) > 0)]

def belt(m, T, shell, any_, mat="strap", y=1.01, buckle="metal"):
    shell(0.014, any_, mat, y - 0.02, y + 0.02, prio=5)
    m.cube((0, y, front_z(T, 0, y) + 0.016), (0.024, 0.019, 0.006), buckle, "Hips")

def buttons(m, T, ys, mat, x=0.0):
    for y in ys:
        zz = front_z(T, x, y)
        m.ball((x, y, zz + 0.014), 0.008, mat, "Chest" if y > 1.23 else "Spine", 8, (1, 1, 0.6))

def coat(m, mat, to=0.6, r=1.0, slit=0.05, thick=1.0):
    """ชายเสื้อโค้ทแยกซ้ายขวา ขยับตามขา เปิดด้านหน้า"""
    for g, n in ((1, "L"), (-1, "R")):
        f = cone((g * 0.075, 0.99, -0.005), (g * 0.1, to, -0.012), 0.115 * r, 0.118 * r)
        m.add(mx(f, lambda P, g=g: slit - g * P[:, 0] - 10 * (P[:, 2] < 0.02), lambda P: to - P[:, 1]), mat, "UpperLeg_" + n, 0.012, prio=2)

def w_raiden(m, T, shell, P_, A):
    shell(0.022, lambda P: np.abs(P[:, 0]) - (0.125 + 0.0 * P[:, 1]), "vest", 1.08, 1.42, prio=2)
    for y in (1.14, 1.20, 1.26):
        shell(0.028, ax(0.13), "strap", y - 0.008, y + 0.008, prio=5)
    for x in (-0.08, 0.0, 0.08):
        m.add(rbox((x, 1.165, 0.132), (0.032, 0.046, 0.024), 0.01), "pad", "Spine", 0.003, prio=6)
    m.cube((-0.07, 1.35, front_z(T, -0.07, 1.35) + 0.024), (0.03, 0.009, 0.004), "led", "Chest", rot_xyz(-0.1, -0.35, 0))
    belt(m, T, shell, A)
    for n in "LR":
        g, sh, el, wr, U, L, H = P_[n]
        m.add(ellipsoid(sh + (g * 0.022, 0.0, 0), (0.07, 0.062, 0.075)), "pad", U, 0.006, prio=4)
        m.add(ellipsoid(sh + (g * 0.034, -0.055, 0), (0.058, 0.045, 0.066)), "pad", U, 0.004, prio=4, tint=0.8)
        m.add(rbox(el * 0.5 + wr * 0.5 + (g * 0.03, 0, 0), (0.014, 0.075, 0.034), 0.01, R=rot_xyz(0, 0, g * 0.24)), "pad", L, 0.005, prio=4)
        g, hp, kn, an, U, L, Ft = P_["leg" + n]
        m.add(rbox((g * 0.105, 0.52, 0.062), (0.046, 0.06, 0.02), 0.015), "pad", L, 0.006, prio=4)
        m.add(rbox((g * 0.17, 0.74, 0.0), (0.024, 0.07, 0.055), 0.012), "vest", U, 0.006, prio=3)
    # ดาบสะพายหลังเฉียง
    a, b = np.array((-0.2, 1.52, -0.17)), np.array((0.17, 1.0, -0.17))
    m.add(cone(a * 0.78 + b * 0.22, b, 0.021, 0.018), "pad", "Chest", 0.0, prio=5)
    m.add(cone(a, a * 0.8 + b * 0.2, 0.014, 0.014), "accent", "Chest", 0.0, prio=6)
    m.add(cyl(a * 0.79 + b * 0.21, a * 0.765 + b * 0.235, 0.036, 0.004), "metal", "Chest", 0.0, prio=3)
    m.add(rbox((0, 1.27, -0.125), (0.085, 0.11, 0.035), 0.02), "pack", "Chest", 0.006, prio=3)

def w_maya(m, T, shell, P_, A):
    # เสื้อครอปแขนสั้นรัดรูป + เลกกิ้งเอวสูง เปิดช่วงเอว
    shell(0.007, A, "top", 1.205, 1.5, prio=2, k=0.004)
    shell(0.0135, A, "top", 1.196, 1.222, prio=3, k=0.006, tint=0.9)
    shell(0.009, mx(ax(0.0022), front), "top", 1.216, 1.43, prio=3, tint=0.82)
    m.add(torus((0, 1.472, -0.012), 0.05, 0.0085), "top", "Chest", 0.006, prio=3, tint=0.88)
    shell(0.006, A, "pants", 0.86, 1.025, prio=2, k=0.006)
    shell(0.009, A, "pants", 0.995, 1.03, prio=3, tint=0.88)
    m.sub(ellipsoid((0, 1.095, front_z(T, 0, 1.095) + 0.002), (0.0045, 0.008, 0.008)), 0.006)     # สะดือ
    for n in "LR":
        g, hp, kn, an, U, L, Ft = P_["leg" + n]
        m.add(torus((g * 0.11, 0.15, -0.013), 0.036, 0.0055), "pants", L, 0.004, prio=3, tint=0.82)

def w_joe(m, T, shell, P_, A):
    # เอี๊ยมช่าง + เข็มขัดเครื่องมือ + ประแจใหญ่
    shell(0.014, lambda P: np.where(P[:, 2] > 0, np.abs(P[:, 0]) - 0.115, P[:, 1] - 1.2), "pants", 0.95, 1.34, prio=3, k=0.004)
    shell(0.012, A, "pants", 0.94, 1.12, prio=3, k=0.006)
    shell(0.02, lambda P: np.abs(np.abs(P[:, 0]) - 0.092) - 0.018, "pants", 1.18, 1.6, prio=4, tint=0.85)
    shell(0.026, mx(ax(0.06), front), "pants", 1.2, 1.29, prio=5, tint=0.8)
    for g in (1, -1):
        buttons(m, T, [1.325], "metal", g * 0.092)
    belt(m, T, shell, A, "strap", 1.0)
    for x, z in ((0.165, 0.05), (-0.165, 0.05), (0.1, 0.125)):
        m.add(rbox((x, 0.955, z), (0.032, 0.05, 0.03), 0.01), "pack", "Hips", 0.003, prio=6)
        m.add(cyl((x, 0.98, z), (x, 1.05, z), 0.01, 0.003), "accent", "Hips", 0.0, prio=8)
    a, b = np.array((0.17, 1.47, -0.18)), np.array((-0.14, 1.08, -0.18))
    m.add(cone(a, b, 0.02, 0.02), "metal", "Chest", 0.0, prio=3)
    for q, s in ((a, 1), (b, -1)):
        u = (a - b) / np.linalg.norm(a - b) * s
        R = rot_xyz(math.pi / 2, 0, 0)
        jaw = mx(cyl(q + u * 0.02 - (0, 0, 0.016), q + u * 0.02 + (0, 0, 0.016), 0.052, 0.005), neg(cone(q + u * 0.035, q + u * 0.12, 0.02, 0.024)))
        m.add(jaw, "metal", "Chest", 0.0, prio=3)
    m.add(rbox((0.015, 1.27, -0.14), (0.04, 0.05, 0.03), 0.01), "strap", "Chest", 0.004, prio=5)
    for n in "LR":
        g, hp, kn, an, U, L, Ft = P_["leg" + n]
        m.add(rbox((g * 0.105, 0.53, 0.055), (0.044, 0.065, 0.02), 0.012), "accent", L, 0.004, prio=3)

def w_kim(m, T, shell, P_, A):
    # เสื้อซาฟารีกระเป๋าเยอะ ผ้าพันคอ เป้ใหญ่ + ม้วนถุงนอน + กล้องส่องทางไกล
    for g in (1, -1):
        shell(0.014, mx(xb(*sorted((g * 0.035, g * 0.115))), front), "top", 1.27, 1.345, prio=4, tint=0.8)
        shell(0.02, mx(xb(*sorted((g * 0.03, g * 0.12))), front), "top", 1.332, 1.352, prio=5, tint=0.7)
        shell(0.016, mx(xb(*sorted((g * 0.03, g * 0.125))), front), "top", 1.06, 1.14, prio=4, tint=0.8)
    shell(0.009, mx(ax(0.012), front), "top", 1.0, 1.42, prio=4, tint=0.65)
    belt(m, T, shell, A, "strap", 1.02)
    m.add(torus((0, 1.478, -0.008), 0.064, 0.028), "led2", "Chest", 0.01, prio=4)
    m.add(ellipsoid((0.02, 1.415, 0.085), (0.05, 0.06, 0.025)), "led2", "Chest", 0.012, prio=5, tint=0.85)
    m.add(rbox((0, 1.27, -0.2), (0.145, 0.2, 0.085), 0.05), "pack", "Chest", 0.008, prio=3)
    m.add(rbox((0, 1.17, -0.292), (0.095, 0.075, 0.025), 0.02), "pack", "Chest", 0.004, prio=4, tint=0.75)
    m.add(cyl((-0.19, 1.505, -0.2), (0.19, 1.505, -0.2), 0.055, 0.02), "led2", "Chest", 0.004, prio=4)
    for g in (1, -1):
        m.add(torus((g * 0.1, 1.505, -0.2), 0.056, 0.008, RZ), "strap", "Chest", 0.0, prio=7)
        shell(0.02, lambda P, g=g: np.maximum(np.abs(P[:, 0] - g * 0.115) - 0.017, -P[:, 2] - 0.02), "strap", 1.16, 1.6, prio=5)
        m.add(cyl((g * 0.024, 1.2, 0.128), (g * 0.026, 1.27, 0.135), 0.021, 0.004), "pad", "Chest", 0.003, prio=7)
    m.add(cyl((0.2, 1.1, -0.2), (0.2, 1.24, -0.2), 0.036, 0.01), "metal", "Chest", 0.0, prio=3)

def w_doctor(m, T, shell, P_, A):
    shell(0.012, lambda P: np.where(P[:, 2] > 0, (0.02 + 0.22 * np.clip(P[:, 1] - 1.12, 0, 1)) - np.abs(P[:, 0]), -1.0), "white", 0.93, 1.5, prio=3, k=0.004)
    coat(m, "white", 0.6)
    for g in (1, -1):
        shell(0.02, lambda P, g=g: np.maximum(-P[:, 2], np.abs(g * P[:, 0] - (0.035 + 0.22 * np.clip(P[:, 1] - 1.12, 0, 1))) - 0.015), "white", 1.2, 1.45, prio=5, tint=0.85)
        shell(0.018, mx(xb(*sorted((g * 0.06, g * 0.125))), front), "white", 1.02, 1.09, prio=5, tint=0.85)
    m.cube((0.08, 1.35, front_z(T, 0.08, 1.35) + 0.018), (0.02, 0.027, 0.003), "led", "Chest", rot_xyz(-0.1, 0.4, 0))

def w_office(m, T, shell, P_, A):
    shell(0.012, lambda P: np.where(P[:, 2] > 0, 0.3 * np.clip(P[:, 1] - 1.17, 0, 1) - np.abs(P[:, 0]), -1.0), "top", 0.9, 1.5, prio=3, k=0.004)
    for g in (1, -1):
        shell(0.02, lambda P, g=g: np.maximum(-P[:, 2], np.abs(g * P[:, 0] - (0.016 + 0.3 * np.clip(P[:, 1] - 1.17, 0, 1))) - 0.016), "top", 1.19, 1.44, prio=5, tint=0.6)
    shell(0.014, mx(lambda P: np.abs(P[:, 0]) - (0.012 + 0.09 * np.clip(1.44 - P[:, 1], 0, 0.14)), front), "accent", 1.17, 1.43, prio=6)
    m.add(ellipsoid((0, 1.447, 0.062), (0.018, 0.014, 0.014)), "accent", "Chest", 0.0, prio=8)
    m.add(torus((0, 1.47, -0.012), 0.056, 0.014), "inner", "Chest", 0.004, prio=4)
    buttons(m, T, [1.09, 1.14], "strap")
    shell(0.018, mx(xb(0.07, 0.11), front), "inner", 1.335, 1.355, prio=7)

def w_elder(m, T, shell, P_, A):
    # คาร์ดิแกนไหมพรม + โบว์ไท
    shell(0.016, lambda P: np.where(P[:, 2] > 0, 0.02 + 0.24 * np.clip(P[:, 1] - 1.14, 0, 1) - np.abs(P[:, 0]), -1.0), "vest", 0.93, 1.5, prio=3, k=0.004)
    for y in (0.95, 1.13, 1.17):
        shell(0.021, lambda P: np.where(P[:, 2] > 0, 0.05 - np.abs(P[:, 0]), -1.0), "vest", y - 0.009, y + 0.009, prio=5, tint=0.6)
    m.add(torus((0, 1.47, -0.012), 0.056, 0.014), "inner", "Chest", 0.004, prio=4)
    for g in (1, -1):
        m.add(ellipsoid((g * 0.026, 1.435, 0.088), (0.024, 0.017, 0.012)), "accent", "Chest", 0.0, prio=8)
    m.add(sphere((0, 1.435, 0.094), 0.01), "accent", "Chest", 0.0, prio=9, tint=0.7)

def w_builder(m, T, shell, P_, A):
    # เสื้อกั๊กสะท้อนแสง
    shell(0.016, lambda P: np.where(P[:, 2] > 0, 0.018 + 0.12 * np.clip(P[:, 1] - 1.3, 0, 1) - np.abs(P[:, 0]), -1.0), "vest", 1.0, 1.52, prio=3, k=0.004)
    for y in (1.09, 1.2):
        shell(0.022, lambda P: np.where(P[:, 2] > 0, 0.018 - np.abs(P[:, 0]), -1.0), "white", y - 0.016, y + 0.016, prio=6)
    shell(0.022, lambda P: np.abs(np.abs(P[:, 0]) - 0.095) - 0.016, "white", 1.2, 1.6, prio=6)
    belt(m, T, shell, A, "strap", 0.99)
    m.add(rbox((0.165, 0.95, 0.03), (0.03, 0.05, 0.035), 0.01), "pack", "Hips", 0.003, prio=6)
    m.add(rbox((-0.09, 1.31, 0.14), (0.02, 0.036, 0.013), 0.006), "strap", "Chest", 0.0, prio=8)
    m.add(cyl((-0.1, 1.34, 0.14), (-0.1, 1.41, 0.14), 0.006, 0.002), "strap", "Chest", 0.0, prio=8)

def w_student(m, T, shell, P_, A):
    # ฮู้ดดี้ตัวหลวม + กระเป๋าสะพายข้าง
    shell(0.016, A, "top", 0.955, 1.3, prio=1, k=0.02)
    shell(0.024, A, "top", 0.95, 0.985, prio=3, tint=0.75)
    shell(0.026, mx(lambda P: np.abs(P[:, 0]) - (0.05 + 0.5 * np.clip(1.13 - P[:, 1], 0, 0.1)), front), "top", 1.03, 1.12, prio=4, tint=0.8)
    m.add(torus((0, 1.463, -0.03), 0.08, 0.028, rot_xyz(0.3, 0, 0)), "top", "Chest", 0.012, prio=3)
    m.add(ellipsoid((0, 1.41, -0.115), (0.085, 0.07, 0.04)), "top", "Chest", 0.025, prio=3, tint=0.9)
    for g in (1, -1):
        m.tube([(g * 0.032, y, front_z(T, g * 0.032, y) + 0.012) for y in (1.425, 1.39, 1.36, 1.335)], 0.0045, "white", "Chest")
    shell(0.027, lambda P: np.abs(0.72 * (P[:, 0] + 0.1) - 0.69 * (P[:, 1] - 1.42) * -1) - 0.013, "pack", 1.02, 1.5, prio=6)
    m.add(rbox((0.205, 0.97, -0.01), (0.032, 0.08, 0.1), 0.02), "pack", "Hips", 0.0, prio=6)

def w_medic(m, T, shell, P_, A):
    # ชุดสครับคอวี + หูฟังแพทย์ + กระเป๋ายากาชาดเขียว
    shell(0.012, mx(lambda P: np.abs(P[:, 0]) - 0.45 * np.clip(P[:, 1] - 1.36, 0, 1), front), "skin", 1.36, 1.5, prio=4)
    shell(0.013, A, "top", 0.92, 1.1, prio=2, k=0.015)
    shell(0.018, mx(xb(0.035, 0.105), front), "top", 1.28, 1.35, prio=5, tint=0.8)
    m.add(torus((0, 1.468, -0.01), 0.066, 0.008), "strap", "Chest", 0.0, prio=7)
    for g in (1, -1):
        shell(0.02, lambda P, g=g: np.maximum(-P[:, 2], np.abs(g * P[:, 0] - (0.02 + 0.32 * np.clip(P[:, 1] - 1.27, 0, 1))) - 0.007), "strap", 1.27, 1.45, prio=7)
    shell(0.02, mx(ax(0.006), front), "strap", 1.2, 1.285, prio=7)
    m.ball((0, 1.195, front_z(T, 0, 1.195) + 0.016), 0.021, "metal", "Spine", 12, (1, 1, 0.4))
    m.add(rbox((0, 1.25, -0.16), (0.12, 0.13, 0.055), 0.025), "pack", "Chest", 0.006, prio=4)
    for h in ((0.045, 0.015), (0.015, 0.045)):
        m.cube((0, 1.26, -0.216), (h[0], h[1], 0.003), "accent", "Chest")

CAST = {
    # --- ตัวละครผู้เล่นรุ่นแรก (ตัวที่เล่นได้ตอนนี้อยู่ใน teachers.py)
    "survivor": dict(head=h_raiden, wear=w_raiden, w=1.1, d=1.06, arm=1.16, leg=1.1, hand="glove", brow=1.3, hb=0.16,
        pal=dict(skin="b98262", hair="18110d", top="5c6844", vest="2b3324", pants="4d5138", pad="23281f", boot="2a211a", accent="7a1f22", pack="3a4028", led="8bff3a")),
    "hero_f": dict(head=h_maya, wear=w_maya, female=True, w=0.93, waist=0.93, arm=0.8, leg=0.94, hb=0.17, hy0=1.1, sleeve="short", shoe="bare", hem=False,
        ao=1.7, tight=True, soft=1.0, nose=0.85, brow=0.75, waist_mat="skin", hips_mat="skin",
        pal=dict(skin="dca683", hair="c0a078", top="cbbca8", pants="a89478", iris="5a4a3a", boot="b8a68e")),
    "npc_a": dict(head=h_joe, wear=w_joe, w=1.17, d=1.12, belly=0.045, arm=1.18, leg=1.14, sleeve="short", nose=1.2, brow=1.5, hem=False,
        pal=dict(skin="7a4a32", hair="15100d", top="d9d2c0", pants="2f4f86", boot="8a5a24", pack="7a4a22", strap="3a2a1c", accent="ff8a1e", metal="b4bac2")),
    "npc_b": dict(head=h_kim, wear=w_kim, w=0.92, d=0.94, arm=0.88, leg=0.92, legs="shorts", sleeve="short", hb=0.225, nose=0.9,
        pal=dict(skin="e6b48e", hair="b07a34", top="c9ab72", pants="7d6238", boot="6b4426", inner="8a8f6a", pack="3f6a4a", strap="5a3a22", led2="d8482c", accent="8a6236", iris="3a6a4a")),
    # --- NPC
    "civ_1": dict(head=h_doctor, wear=w_doctor, female=True, w=0.96, sleeve_mat="white", shoe="shoe",
        pal=dict(skin="d9a480", hair="14100f", top="2a8a96", pants="2a2f3a", boot="1c1c20", accent="b0203a", led="35c8ff")),
    "civ_2": dict(head=h_office, wear=w_office, w=0.98, shoe="shoe", body_mat="inner", sleeve_mat="top", hem=False,
        pal=dict(skin="e8bd9c", hair="2a1a10", top="26324e", pants="222c44", inner="eef0f4", accent="c8202c", boot="191410")),
    "civ_3": dict(head=h_elder, wear=w_elder, w=1.02, d=1.05, belly=0.03, arm=0.92, leg=0.95, sleeve_mat="vest", body_mat="inner", hem=False, shoe="shoe", nose=1.25, brow=1.8,
        pal=dict(skin="dba88a", hair="d6d6d2", vest="7a3b2a", inner="efe6cf", pants="6a5a44", boot="3a2418", accent="1f6a4a", metal="b08428")),
    "civ_4": dict(head=h_builder, wear=w_builder, w=1.1, d=1.06, arm=1.1, leg=1.08, hand="glove", hb=0.19,
        pal=dict(skin="a06a48", hair="1a120c", top="33507a", vest="ff6a10", pants="37414f", boot="b07a34", glove="c8a24a", accent="ffd21a", white="e6f0c0", pack="4a3a26")),
    "civ_5": dict(head=h_student, wear=w_student, female=True, w=0.95, shoe="sneaker", hem=False, hb=0.19,
        pal=dict(skin="f0c6a6", hair="8a3a1a", top="f0b428", pants="3f5f94", boot="d83a4a", inner="f4f4f4", pack="4a3a6a", accent="2a9d6a", led="ff5a7a", iris="3a7a4a")),
    "civ_6": dict(head=h_medic, wear=w_medic, w=1.0, arm=0.98, sleeve="short", shoe="sneaker", hb=0.17,
        pal=dict(skin="5a3624", hair="0e0b0a", top="1fa39a", pants="1b8f88", boot="eef2f4", inner="d0d8dc", pack="e8ecee", accent="19b85a", white="bfe6f2")),
}

if __name__ == "__main__":
    out = sys.argv[1]; only = sys.argv[2:]
    A = anims.humanoid()
    for k, c in CAST.items():
        if only and k not in only:
            continue
        c["pal"].pop("sleeve", None)
        m, M = person("Survivor", c)
        export(f"{out}/{k}.glb", m, M, A)
        print(k, "verts", len(M["v"]), "tris", len(M["f"]), flush=True)
