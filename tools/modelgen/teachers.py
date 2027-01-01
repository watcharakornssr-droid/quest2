"""ตัวละครที่เล่นได้ 4 คน: ครูดาว ครูโอ๊ต ครูอ๊อด ครูตูน (ปั้นตามรูปอ้างอิงของแต่ละคน)
ใช้: python teachers.py <โฟลเดอร์ผลลัพธ์> [ชื่อตัวละคร ...]
แกน: +z = ด้านหน้า, +x = ซ้ายมือของตัวละคร (อยู่ขวาของภาพเมื่อมองจากด้านหน้า)"""
import sys
import numpy as np
from sdf import *
from models import lin
from people import *
import anims

def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)

# ------------------------------------------------------------------ ส่วนประกอบใช้ร่วมกัน
def crop(h, side, top, y0=1.70, y1=1.765, rough=0.0012):
    """ผมสั้น: ข้างบาง ด้านบนหนาขึ้นเรื่อย ๆ"""
    def f(P):
        u = P[:, 1] - h.hl(P)
        up = ss(y0, y1, P[:, 1])
        t = side * ss(-0.002, 0.02, u) + (top - side) * up * ss(0.0, 0.025, u)
        n = np.sin(P[:, 0] * 330 + 2 * np.sin(P[:, 2] * 60)) * np.sin(P[:, 2] * 150 + P[:, 0] * 90)
        return h.skull(P) - (t - 0.0018) + rough * n * up
    h.add(h.gr(f, 0.0004, 75), prio=0, k=0.003)

def tufts(h, items, r=0.011, k=0.007):
    """ปอยผมตั้ง: (x, z, เอนซ้ายขวา, เอนหน้าหลัง, ยาว)"""
    for x, z, lx, lz, ln in items:
        y = np.linspace(1.68, 1.82, 281)
        s = h.skull(np.stack([np.full(281, x), y, np.full(281, z)], 1))
        if not (s < 0).any():      # นอกกะโหลก
            continue
        a = np.array((x, y[np.nonzero(s < 0)[0][-1]] + 0.004, z))
        if a[1] < h.hl(a[None])[0] + 0.016:      # ไม่ให้มีปอยงอกใต้ไรผม
            continue
        d = np.array((lx, 1.0, lz)); d /= np.linalg.norm(d)
        h.add(cone(a, a + d * ln, r, r * 0.5), "hair", k, 3)

def specs(h, mat, w=0.0235, hh=0.0155, power=4.0, r=0.0018, y=1.657, z=0.1015):
    """แว่น: power 2 = กลม, 4+ = เหลี่ยมมน"""
    a = np.linspace(0, 2 * np.pi, 32, endpoint=False)
    c, s = np.cos(a), np.sin(a)
    px, py = np.sign(c) * np.abs(c) ** (2 / power) * w, np.sign(s) * np.abs(s) ** (2 / power) * hh
    for g in (1, -1):
        X = g * 0.0325 + px
        h.m.tube(np.stack([X, y + py, z - 9.0 * np.clip(np.abs(X) - 0.03, 0, 1) ** 2], 1), r, mat, "Head", closed=True)
        h.m.tube([(g * (0.0325 + w), y + 0.004, z - 0.006), (g * 0.074, y + 0.005, 0.072), (g * 0.0885, y + 0.004, -0.012)], r * 0.95, mat, "Head")
    b = 0.0325 - w
    h.m.tube([(-b, y + 0.003, z), (0, y + 0.006, z + 0.002), (b, y + 0.003, z)], r, mat, "Head")

def normal(T, x, y):
    p = np.array([[x, y, front_z(T, x, y)]]); e = 1e-3
    g = np.array([(T(p + e * v) - T(p - e * v))[0] for v in np.eye(3)])
    return p[0], g / np.linalg.norm(g)

def disc(m, p, n, r, mat, bone, seg=28):
    """แผ่นกลมคม ๆ แนบผิว (ตรา หน้าปัดนาฬิกา)"""
    n = np.asarray(n, float); a = np.cross((0, 1, 0), n); a /= np.linalg.norm(a); b = np.cross(n, a)
    t = np.linspace(0, 2 * np.pi, seg, endpoint=False)
    v = np.r_[[p], p + r * (np.cos(t)[:, None] * a + np.sin(t)[:, None] * b)]
    m._crisp(v, np.tile(n, (seg + 1, 1)), [(0, 1 + i, 1 + (i + 1) % seg) for i in range(seg)], mat, bone)

def ray_z(T, X, Y):
    """ความลึก z ของผิวเสื้อด้านหน้าที่ (x, y) หลายจุดพร้อมกัน"""
    z = np.linspace(0, 0.26, 261); X, Y = np.ravel(X), np.ravel(Y)
    P = np.stack([np.repeat(X, 261), np.repeat(Y, 261), np.tile(z, len(X))], 1)
    return z[np.argmax(T(P).reshape(-1, 261) > 0, 1)]

def grad(T, P, e=1e-3):
    g = np.stack([T(P + e * v) - T(P - e * v) for v in np.eye(3)], 1)
    return g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)

def sheet(m, G, N, thick, mat, bone):
    """แผ่นผ้าขอบคมมีความหนา: G, N = ตารางจุด/แนวตั้งฉาก (nu, nv, 3)"""
    nu, nv = G.shape[:2]; A = G.reshape(-1, 3); NN = N.reshape(-1, 3)
    ix = lambda i, j: i * nv + j
    F = [q for i in range(nu - 1) for j in range(nv - 1) for q in ((ix(i, j), ix(i + 1, j), ix(i, j + 1)), (ix(i + 1, j), ix(i + 1, j + 1), ix(i, j + 1)))]
    m._crisp(A, NN, F, mat, bone)
    rim = [ix(i, 0) for i in range(nu)] + [ix(nu - 1, j) for j in range(1, nv)] + [ix(i, nv - 1) for i in range(nu - 2, -1, -1)] + [ix(0, j) for j in range(nv - 2, 0, -1)]
    e = A[rim]; k = len(rim); mid = A.mean(0)
    t = np.roll(e, -1, 0) - np.roll(e, 1, 0)
    o = np.cross(t, NN[rim]); o /= np.maximum(np.linalg.norm(o, axis=1, keepdims=True), 1e-9)
    if ((e - mid) * o).sum() < 0:
        o = -o
    F = [q for i in range(k) for q in ((i, (i + 1) % k, k + i), ((i + 1) % k, k + (i + 1) % k, k + i))]
    m._crisp(np.r_[e, e - NN[rim] * thick], np.r_[o, o], F, mat, bone)

def patch(m, T, quad, lift, mat, bone, thick=0.006, nu=9, nv=9):
    """ชิ้นผ้าสี่เหลี่ยม (4 มุมบนระนาบ xy) แนบผิวเสื้อด้านหน้า"""
    q = np.array(quad, float)
    u, v = np.meshgrid(np.linspace(0, 1, nu), np.linspace(0, 1, nv), indexing="ij"); u, v = u[..., None], v[..., None]
    xy = (q[0] * (1 - u) + q[1] * u) * (1 - v) + (q[3] * (1 - u) + q[2] * u) * v
    X, Y = xy[..., 0].ravel(), xy[..., 1].ravel()
    P = np.stack([X, Y, ray_z(T, X, Y)], 1); n = grad(T, P)
    sheet(m, (P + n * lift).reshape(nu, nv, 3), n.reshape(nu, nv, 3), thick, mat, bone)

def rect(x0, x1, y0, y1):
    return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]

def collar(m, T, mat, tip=(0.062, 1.375), gap=0.012, lift=0.013, y_front=1.452):
    """ปกเสื้อพับรอบคอ: ขอบในติดคอ ขอบนอกพาดบ่า ปลายปกแหลมด้านหน้า"""
    n, k = 34, 7
    u = np.linspace(0, 1, n)
    for g in (1, -1):
        ph = np.interp(u, [0, 1], [np.arcsin(gap / 0.056), np.pi])
        I = np.stack([0.056 * np.sin(ph), np.interp(u, [0, 0.45, 1], [y_front, 1.488, 1.508]), -0.013 + 0.056 * np.cos(ph)], 1)
        O = np.stack([np.interp(u, [0, 0.3, 0.5, 0.78, 1], [tip[0], 0.094, 0.094, 0.07, 0.0]),
                      np.interp(u, [0, 0.3, 0.5, 1], [tip[1], 1.448, 1.478, 1.462]),
                      np.interp(u, [0, 0.3, 0.5, 0.78, 1], [0.1, 0.045, -0.013, -0.082, -0.1])], 1)
        w = np.linspace(0, 1, k)[None, :, None]
        G = I[:, None] * (1 - w) + O[:, None] * w + np.array((0, 0.012, 0)) * np.sin(w * np.pi) * ss(0.2, 0.5, u)[:, None, None]
        P = G.reshape(-1, 3)
        for _ in range(4):                       # ให้ปกแนบเหนือผิวเสื้อพอดี
            d = T(P); fr = ss(0.45, 0.2, np.repeat(u, k))
            P = P + grad(T, P) * (np.maximum(lift - d, 0) + fr * np.minimum(lift - d, 0) * np.tile(np.linspace(0, 1, k), n))[:, None]
        G = P.reshape(n, k, 3)
        N = np.cross(np.gradient(G, axis=0), np.gradient(G, axis=1)); N /= np.maximum(np.linalg.norm(N, axis=2, keepdims=True), 1e-9)
        if (N[..., 1] + N[..., 2] * (G[..., 2] > 0)).sum() < 0:
            N = -N
        G = G * (g, 1, 1); N = N * (g, 1, 1)
        sheet(m, G, N, 0.006, mat, "Chest")

def vneck(m, T, shell, low=1.385, top=0.05):
    """สาบคอเปิดเห็นผิว"""
    k = m.mats["skin"]; m.mats["skin2"] = dict(k, color=[v * 0.84 for v in k["color"]])
    shell(0.004, mx(ax(0.042), front), "skin", 1.468, 1.56, prio=5)
    patch(m, T, [(-0.0015, low), (0.0015, low), (top, 1.478), (-top, 1.478)], 0.0105, "skin2", "Chest", 0.004, 9, 13)

def cuffs(m, P_, ar, mat, hem_mat=None):
    """ปลายแขนเสื้อเป็นปลอกผ้าขอบคม"""
    for n in "LR":
        sleeve_patch(m, P_, n, 0.5, 0.79, 0, 360, ar, 0.001, mat, 33)
        q = np.array([on_sleeve(P_, n, 0.79, a, ar, 0.0)[0] for a in np.arange(32) * 11.25])
        m.tube(q, 0.0036, hem_mat or mat, P_[n][4], closed=True)

def on_sleeve(P_, n, t, ang, ar, lift=0.002):
    """จุดบนผิวแขนเสื้อ: t = 0 ไหล่ 1 ศอก, ang = 0 ด้านหน้า 90 ด้านนอก"""
    g, sh, el, wr, U, L, H = P_[n]
    d = (el - sh) / np.linalg.norm(el - sh); f = np.array((0, 0, 1.0)); f -= d * (f @ d); f /= np.linalg.norm(f)
    s = np.array((g, 0, 0.0)); s -= d * (s @ d); s /= np.linalg.norm(s)
    a = np.radians(ang); N = f * np.cos(a) + s * np.sin(a)
    return sh + (el - sh) * t + N * (0.061 * ar + 0.0075 + lift), N

def sleeve_patch(m, P_, n, t0, t1, a0, a1, ar, lift, mat, na=9):
    G = [[on_sleeve(P_, n, t, a, ar, lift) for a in np.linspace(a0, a1, na)] for t in np.linspace(t0, t1, 5)]
    sheet(m, np.array([[p for p, _ in r] for r in G]), np.array([[q for _, q in r] for r in G]), 0.006, mat, P_[n][4])

def tube_y(ys, ax_, az_, z0=0.0):
    """ทรงกระบอกวงรีที่ขนาดเปลี่ยนตามความสูง (ชายเสื้อ กระโปรง)"""
    lo, hi = min(ys), max(ys); o = np.argsort(ys)
    Y, A_, Z_ = np.array(ys)[o], np.array(ax_)[o], np.array(az_)[o]
    def f(P):
        y = P[:, 1]; a, b = np.interp(y, Y, A_), np.interp(y, Y, Z_)
        u, v = P[:, 0], P[:, 2] - z0
        k0 = np.sqrt((u / a) ** 2 + (v / b) ** 2); k1 = np.sqrt((u / a ** 2) ** 2 + (v / b ** 2) ** 2)
        d = k0 * (k0 - 1) / np.maximum(k1, 1e-6)
        d = np.where(k0 < 0.3, -np.minimum(a, b) * 0.7, d)
        return np.maximum(d, np.maximum(lo - y, y - hi))
    return f

def watch(m, P_, n, strap, face="screen", square=False, r=0.022):
    g, sh, el, wr, U, L, H = P_[n]
    c = wr + (el - wr) * 0.13
    m.add(torus(c, 0.031, 0.0085, rot_xyz(0, 0, g * 0.24)), strap, L, 0.0, prio=6)
    d = np.array((g * 0.97, 0.22, 0.12)); d /= np.linalg.norm(d)
    if square:
        m.cube(c + d * 0.04, (0.006, r, r * 0.85), "strap", L, rot_xyz(0, 0, g * 0.24))
        m.cube(c + d * 0.0465, (0.0006, r * 0.8, r * 0.66), face, L, rot_xyz(0, 0, g * 0.24))
    else:
        m.add(cyl(c + d * 0.026, c + d * 0.044, r, 0.003), "strap", L, 0.0, prio=8)
        disc(m, c + d * 0.0452, d, r * 0.78, face, L)

def placket(m, T, mat, y0, y1, ys, btn, w=0.013, lift=0.0125):
    """สาบเสื้อ + กระดุม"""
    for lo, hi, bn in ((y0, min(1.05, y1), "Hips"), (max(y0, 1.05), min(1.23, y1), "Spine"), (max(y0, 1.23), y1, "Chest")):
        if hi > lo:
            patch(m, T, rect(-w, w, lo, hi), lift, mat, bn, 0.006, 5, 11)
    for y in ys:
        p, n = normal(T, 0.0, y)
        m.ball(p + n * (lift + 0.001), 0.0066, btn, "Chest" if y > 1.23 else ("Spine" if y > 1.05 else "Hips"), 8, (1, 1, 0.5))

def loose(m, T, mat, ys, W, D):
    """ตัวเสื้อปล่อยชายนอกกางเกง: ทรงต่อเนื่องจากอกถึงชาย คืนผิวรวมไว้ใช้แนบกระเป๋า/กระดุม"""
    f = tube_y(ys, W, D)
    for b, lo, hi in (("Hips", 0.5, 1.06), ("Spine", 1.04, 1.24), ("Chest", 1.22, 1.6)):
        m.add(mx(f, yb(lo, hi)), mat, b, 0.0, prio=4)
    a = np.linspace(0, 2 * np.pi, 48, endpoint=False)      # ขอบชายเสื้อ
    m.tube(np.stack([W[0] * np.sin(a), 0 * a + ys[0] + 0.001, D[0] * np.cos(a)], 1), 0.0038, "dark", "Hips", closed=True)
    return lambda P: np.minimum(T(P), f(P))

def smile_tint(blush=0.0, stubble=0.0):
    """สีผิวหน้า: แก้มระเรื่อ และตอหนวดเคราสีเข้มจาง ๆ"""
    def f(P):
        x, y, z = np.abs(P[:, 0]), P[:, 1], P[:, 2]
        c = np.ones((len(P), 3))
        b = blush * np.exp(-((x - 0.043) / 0.017) ** 2 - ((y - 1.625) / 0.014) ** 2) * (z > 0.03)
        c *= 1 - b[:, None] * np.array((0.02, 0.28, 0.26))
        jaw = ss(1.625, 1.59, y - 0.35 * np.clip(x - 0.045, 0, 1)) * ss(-0.02, 0.01, z) * ss(1.53, 1.55, y)
        lipz = np.exp(-(x / 0.03) ** 2) * np.exp(-((y - 1.602) / 0.007) ** 2) * (z > 0.06)
        s = stubble * np.clip(np.maximum(jaw, lipz), 0, 1) * (0.88 + 0.12 * np.sin(P[:, 0] * 900) * np.sin(y * 870))
        return c * (1 - s[:, None] * np.array((0.62, 0.58, 0.52)))
    return f

# ------------------------------------------------------------------ ครูอ๊อด: โปโลดำ ผมสั้นไถข้าง แว่นดำ ตอหนวด ยิ้ม
def h_aod(h):
    crop(h, 0.0042, 0.0165, 1.705, 1.76, 0.0018)
    rng = np.random.default_rng(4)
    tufts(h, [(x, z, 0.35 * np.sign(x) * abs(x) / 0.05 + rng.uniform(-.2, .2), 0.35 + rng.uniform(-.2, .2), 0.02)
              for z in (0.062, 0.035, 0.005, -0.03) for x in (-0.045, -0.022, 0.0, 0.022, 0.045)], 0.0105, 0.009)
    specs(h, "strap", 0.0245, 0.0165, 3.2, 0.0023)

def w_aod(m, T, shell, P_, A):
    vneck(m, T, shell, 1.41, 0.036)
    collar(m, T, "knit", (0.066, 1.385), 0.013)
    placket(m, T, "knit", 1.275, 1.425, [1.3, 1.345, 1.39], "strap", 0.015)
    cuffs(m, P_, 0.9, "knit")
    shell(0.002, A, "top", 0.99, 1.07, prio=4, k=0.01)
    belt(m, T, shell, A, "strap", 1.0, "strap")
    m.cube((0, 1.0, front_z(T, 0, 1.0) + 0.0225), (0.019, 0.013, 0.0015), "metal", "Hips")
    # โลโก้สีเงินบนอก (รูปทรงเรขาคณิตกลาง ๆ ไม่ใช่เครื่องหมายการค้า)
    x, y = -0.085, 1.33
    for g in (1, -1):
        patch(m, T, [(x + g * 0.002, y - 0.002), (x + g * 0.018, y - 0.012), (x + g * 0.018, y + 0.012), (x + g * 0.002, y + 0.002)], 0.004, "metal", "Chest", 0.004, 4, 4)
    watch(m, P_, "L", "teal", "screen")
    # ไมโครโฟนเหน็บเข็มขัด
    a, b = np.array((-0.178, 0.885, 0.045)), np.array((-0.183, 1.03, 0.05))
    m.tube([a, b], [0.0115, 0.0155], "strap", "Hips", seg=16)
    m.ball(b + (0, 0.02, 0), 0.0245, "metal", "Hips", 12)
    m.ring(b + (0, 0.014, 0), 0.0235, 0.004, "strap", "Hips")

# ------------------------------------------------------------------ ครูโอ๊ต: เสื้อช็อปเทาน้ำเงินปกส้ม แว่นเหลี่ยม ผมหนายุ่งนิด ๆ
def h_oat(h):
    crop(h, 0.0095, 0.023, 1.69, 1.755, 0.0022)
    rng = np.random.default_rng(11)
    it = []
    for z in (0.066, 0.042, 0.012, -0.022, -0.055):
        for x in (-0.054, -0.027, 0.0, 0.027, 0.054):
            it.append((x, z, 12 * x + rng.uniform(-.45, .45), (0.75 if z > 0.05 else 0.1) + rng.uniform(-.35, .35), 0.026 + rng.uniform(-.004, .005)))
    tufts(h, it, 0.0155, 0.011)
    specs(h, "strap", 0.0255, 0.0135, 5.0, 0.0017)

def w_oat(m, T, shell, P_, A):
    T = loose(m, T, "top", [0.865, 0.95, 1.02, 1.1, 1.2, 1.3], [0.184, 0.18, 0.174, 0.166, 0.157, 0.125], [0.132, 0.129, 0.124, 0.118, 0.11, 0.085])
    vneck(m, T, shell, 1.378)
    collar(m, T, "accent", (0.078, 1.368), 0.024)
    placket(m, T, "dark", 0.872, 1.372, [0.93, 1.01, 1.09, 1.17, 1.25, 1.33], "metal", 0.014, 0.0075)
    cuffs(m, P_, 0.87, "top", "dark")
    # กระเป๋าอกคาดส้ม + ปากกา (ซ้ายมือ)
    patch(m, T, rect(0.045, 0.122, 1.235, 1.325), 0.006, "dark", "Chest")
    patch(m, T, rect(0.043, 0.124, 1.308, 1.334), 0.0095, "accent", "Chest")
    p, n = normal(T, 0.066, 1.33)
    m.tube([p + n * 0.012 + (0, -0.016, 0), p + n * 0.013 + (0, 0.026, 0)], 0.0036, "white", "Chest")
    # กระเป๋าล่างใบใหญ่สองข้าง
    for g in (1, -1):
        x0, x1 = sorted((g * 0.034, g * 0.138))
        patch(m, T, rect(x0, x1, 0.9, 1.03), 0.006, "dark", "Hips")
        patch(m, T, rect(x0 - 0.002, x1 + 0.002, 1.012, 1.034), 0.0095, "top", "Hips")
    # แขนเสื้อ: แถบกระเป๋าส้มข้างซ้าย ตราวงจรข้างขวา
    sleeve_patch(m, P_, "L", 0.14, 0.47, 25, 85, 0.87, 0.003, "accent")
    sleeve_patch(m, P_, "L", 0.12, 0.18, 23, 87, 0.87, 0.006, "dark")
    p, n = on_sleeve(P_, "R", 0.4, 38, 0.87, 0.003)
    for i, (r, c) in enumerate(((0.019, "logo"), (0.0145, "logo2"), (0.0065, "strap"))):
        disc(m, p + n * 0.0012 * i, n, r, c, "UpperArm_R")
    for a in np.arange(6) * np.pi / 3:
        m.ball(p + n * 0.001 + (0.021 * np.cos(a), 0.021 * np.sin(a), 0.021 * np.cos(a) * 0.75), 0.0035, "logo", "UpperArm_R", 6)
    watch(m, P_, "L", "strap", "screen", square=True)
    g, sh, el, wr, U, L, H = P_["R"]
    m.ring(wr + (el - wr) * 0.1, 0.031, 0.0022, "white", L, rot_xyz(0, 0, -0.24))        # สายสิญจน์

# ------------------------------------------------------------------ ครูดาว: เสื้อแดงตราวิทยาลัย กระโปรงดำ ผมยาวไล่สีน้ำตาลแดง
HAIR_D, HAIR_L = "21140f", "a65c2c"
def ombre(P):
    t = ss(1.63, 1.36, P[:, 1] + 0.012 * np.sin(P[:, 0] * 160))[:, None] * 0.9
    r = np.array(lin(HAIR_L)) / np.array(lin(HAIR_D))
    return (1 - t) + t * r

def h_daw(h):
    px = 0.016      # รอยแสกเยื้องซ้ายมือ
    def w(P):
        return 0.072 * np.sqrt(np.clip((1.747 - P[:, 1]) / 0.07, 0, 1))
    cap = ellipsoid((0, 1.65, -0.012), (0.087, 0.127, 0.107))
    face = lambda P: np.where(P[:, 2] > 0.012, w(P) - np.abs(P[:, 0] - px * ss(1.66, 1.74, P[:, 1])), -1.0)
    comb = lambda P: 0.0007 * np.sin(np.arctan2(P[:, 2] + 0.012, 1.83 - P[:, 1]) * 60) + 0.0004 * np.sin(P[:, 2] * 380 + 1)
    h.layer(0.006, mask=face)
    h.add(lambda P: mx(off(cap, 0.005), face, lambda P: 1.57 + 0.05 * ss(-0.045, 0.0, P[:, 2]) - P[:, 1])(P) + comb(P), "hair", 0.012, 2, tint=ombre)
    h.m.sub(cone((px, 1.796, -0.05), (px, 1.762, 0.08), 0.0018, 0.0018), 0.007)
    def lock(f, k=0.014):
        for b, lo, hi in (("Head", 1.54, 1.9), ("Neck", 1.45, 1.55), ("Chest", 1.0, 1.46)):
            h.m.add(mx(f, yb(lo, hi)), "hair", b, k if b == "Head" else 0.0, prio=2, tint=ombre)
    Y = [1.757, 1.725, 1.67, 1.60, 1.53, 1.47, 1.42, 1.37, 1.335]
    for g, s in ((1, 0.92), (-1, 1.05)):
        lock(sweep(Y, [g * v + (px if i < 2 else 0) for i, v in enumerate((.04, .066, .079, .086, .094, .101, .104, .102, .098))],
                   [.018, .022, .024, .024, .034, .056, .078, .1, .106],
                   [v * s for v in (.004, .013, .017, .023, .031, .037, .038, .03, .012)],
                   [.006, .024, .032, .034, .031, .026, .022, .016, .006], 9))
    Yb = [1.74, 1.66, 1.57, 1.48, 1.42, 1.36, 1.31, 1.28]
    lock(sweep(Yb, [0] * 8, [-.05, -.068, -.075, -.092, -.112, -.122, -.125, -.124],
               [.06, .083, .094, .103, .108, .104, .09, .06], [.05, .055, .05, .042, .031, .025, .016, .007], 24, 0.0013), 0.02)

def w_daw(m, T, shell, P_, A):
    # กระโปรงทรงสอบ: น้ำหนักกระดูกไล่จากขาซ้ายไปขวา ผ้าจึงยืดตามก้าวเดิน
    sk = tube_y([0.565, 0.66, 0.78, 0.9, 1.0], [0.17, 0.181, 0.187, 0.172, 0.14], [0.088, 0.099, 0.11, 0.104, 0.09], 0.004)
    shade = lambda P: np.where(P[:, 1:2] > 0.572, 0.012, 1.0) * np.ones(3)      # ขาใต้กระโปรงมืดเท่าผ้า ไม่ให้สีผิวซึมทะลุ
    for q in m.parts:
        if q["mat"] == "skin" and q["bone"].startswith("UpperLeg"):
            q["tint"] = shade
    for g, n in ((1, "L"), (-1, "R")):
        m.add(lambda P, g=g: sk(P) + 0.3 * np.clip(-g * P[:, 0], 0, 1), "pants", "UpperLeg_" + n, 0.004, prio=4)
    T = loose(m, T, "top", [0.875, 0.95, 1.02, 1.1, 1.2, 1.3], [0.196, 0.187, 0.171, 0.152, 0.145, 0.12], [0.13, 0.125, 0.115, 0.106, 0.1, 0.085])
    vneck(m, T, shell, 1.352, 0.052)
    collar(m, T, "top", (0.082, 1.355), 0.026)
    placket(m, T, "dark", 0.892, 1.348, [0.94, 1.03, 1.12, 1.21, 1.3], "btn", 0.013, 0.0075)
    cuffs(m, P_, 0.8, "top", "dark")
    # กระเป๋าอกมีฝา + ตราวิทยาลัยทรงกลม
    for g in (1, -1):
        x0, x1 = sorted((g * 0.034, g * 0.116))
        patch(m, T, rect(x0, x1, 1.225, 1.335), 0.004, "dark", "Chest", 0.004)
        patch(m, T, rect(x0 - 0.002, x1 + 0.002, 1.31, 1.34), 0.0085, "top", "Chest", 0.006)
    p, n = normal(T, 0.078, 1.29)
    for i, (r, c) in enumerate(((0.029, "white"), (0.027, "logo"), (0.0195, "gold"), (0.0175, "accent"))):
        disc(m, p + n * (0.0135 + i * 0.0009), n, r, c, "Chest")
    q = p + n * 0.0172      # รูปคนนั่งสีทองกลางตราแบบย่อ
    m.ball(q + (0, 0.0075, 0), 0.0042, "gold", "Chest", 8, (1, 1, 0.4))
    m.ball(q + (0, -0.002, 0), 0.0062, "gold", "Chest", 8, (0.9, 1.1, 0.3))
    m.ball(q + (0, -0.0085, 0), 0.0045, "gold", "Chest", 8, (2.5, 0.9, 0.4))

# ------------------------------------------------------------------ ครูตูน: เชิ้ตฟ้าลายข้าวหลามตัด กางเกงกากี ผมตั้ง แว่นกลม ยิ้มกว้าง
def h_toon(h):
    crop(h, 0.0065, 0.02, 1.70, 1.755, 0.0016)
    rng = np.random.default_rng(7)
    it = []
    for z in (0.066, 0.044, 0.016, -0.015, -0.048):
        for x in (-0.052, -0.027, 0.0, 0.027, 0.052):
            it.append((x + rng.uniform(-.004, .004), z, 9 * x + 0.25 + rng.uniform(-.25, .25), (0.45 if z > 0.05 else -0.15) + rng.uniform(-.25, .25), 0.031 + rng.uniform(-.005, .006) - 0.1 * abs(x)))
    tufts(h, it, 0.0135, 0.008)
    specs(h, "frame", 0.0245, 0.0215, 2.2, 0.0014, 1.656)

def argyle(P):
    """ลายข้าวหลามตัดสีเข้มกว่าพื้นผ้า"""
    arm = np.abs(P[:, 0]) > 0.165
    u = np.where(arm, P[:, 2] + 0.02, np.arctan2(P[:, 0], P[:, 2]) * 0.14) / 0.05
    v = P[:, 1] / 0.062
    row = np.floor(v)
    d = np.abs((u + 0.5 * (row % 2)) % 1 - 0.5) + np.abs(v % 1 - 0.5)
    t = ss(0.4, 0.2, d)
    return (1 - 0.34 * t)[:, None] * np.ones(3)

def w_toon(m, T, shell, P_, A):
    vneck(m, T, shell, 1.418, 0.036)
    collar(m, T, "top", (0.07, 1.375), 0.014)
    placket(m, T, "dark", 1.02, 1.425, [1.06, 1.13, 1.2, 1.27, 1.34, 1.405], "white", 0.014, 0.0075)
    cuffs(m, P_, 0.93, "top", "dark")
    shell(0.002, A, "top", 0.99, 1.07, prio=4, k=0.01)
    belt(m, T, shell, A, "strap", 1.0)
    for x in (-0.085, 0.085):
        patch(m, T, rect(x - 0.006, x + 0.006, 0.972, 1.028), 0.0185, "pants", "Hips", 0.006, 3, 5)
    patch(m, T, rect(0.076, 0.088, 1.325, 1.338), 0.0035, "accent", "Chest", 0.003, 3, 3)
    watch(m, P_, "L", "yellow", "screen")
    for q in m.parts:
        if q["mat"] == "top" and q["tint"] == 1.0:
            q["tint"] = argyle

FINE = dict(res=0.0088, hres=0.0034, hem=False, shoe="shoe", sleeve="short", ao=2.2)
CAST = {
    "kru_daw": dict(FINE, head=h_daw, wear=w_daw, female=True, w=0.98, d=0.97, arm=0.8, leg=0.88, legs="bare", hb=0.155, hy0=1.22, soft=0.75, nose=0.95, brow=0.7,
        face=dict(wide=1.03, jaw=0.45, lid=0.0008, mouth=dict(w=0.0215, lift=0.0028, open=0.0, full=1.1), skin_tint=smile_tint(0.7)),
        pal=dict(skin="e0ac8c", hair=HAIR_D, iris="3a2418", top="a3131f", dark="8a0f1a", pants="15161a", boot="17171a", lip="b9525a", btn="d8552f",
                 accent="d0321e", gold="f0b030", logo="1d2550", white="f4f0e6")),
    "kru_oat": dict(FINE, head=h_oat, wear=w_oat, w=0.98, d=0.97, arm=0.87, leg=0.95, hb=0.15, nose=1.02, brow=1.0,
        face=dict(wide=1.0, jaw=0.6, arch=True, lid=0.0018, mouth=dict(w=0.0215, lift=0.0004, open=0.0), skin_tint=smile_tint(0.35)),
        pal=dict(skin="dba27c", hair="14100f", iris="2e1c12", top="5b6a86", dark="4d5b76", pants="17181c", boot="1b1b1e", lip="b5705f",
                 accent="f2622a", logo="3f58e0", logo2="8a3fe0", screen="0a0c10", metal="c4ccd6", strap="121316")),
    "kru_aod": dict(FINE, head=h_aod, wear=w_aod, w=1.02, d=1.02, arm=0.9, leg=1.0, hb=0.15, nose=1.12, brow=1.25,
        face=dict(wide=1.0, jaw=0.65, arch=True, lid=0.0026, mouth=dict(w=0.0265, lift=0.0055, open=0.0065), skin_tint=smile_tint(0.3, 1.0)),
        pal=dict(skin="bd8460", hair="110e0d", iris="24160e", top="1b1f2a", knit="232838", pants="1d212c", boot="101114", lip="9c5a4c",
                 teal="1f7f8c", screen="0a0c10", metal="b8c0ca", strap="0e0f12")),
    "kru_toon": dict(FINE, head=h_toon, wear=w_toon, w=1.06, d=1.08, belly=0.028, arm=0.93, leg=1.06, hb=0.15, nose=1.1, brow=0.95,
        face=dict(wide=1.04, jaw=0.75, arch=True, lid=0.0034, mouth=dict(w=0.0295, lift=0.0075, open=0.0105), skin_tint=smile_tint(0.6)),
        pal=dict(skin="dda27a", hair="100e0e", iris="24160e", top="2f62a8", dark="28568f", pants="8f7c62", boot="4a3020", lip="bd6a5e",
                 accent="d02a2a", yellow="f0b81c", frame="6b4a34", screen="14161a", metal="ccd2d8", strap="2e211b", white="f4f4f0")),
}

if __name__ == "__main__":
    out = sys.argv[1]; only = sys.argv[2:]
    A = anims.humanoid()
    for k, c in CAST.items():
        if only and k not in only:
            continue
        m, M = person("Survivor", c)
        export(f"{out}/{k}.glb", m, M, A)
        print(k, "verts", len(M["v"]), "tris", len(M["f"]), flush=True)
