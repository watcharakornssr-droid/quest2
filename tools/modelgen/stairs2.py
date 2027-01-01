"""วางบันไดทุกขอบชันในเมือง: หาขอบลาน (ความต่างระดับ 1.5-14 ม.) ทั้งหมด แล้ววางบันไดเป็นระยะรอบขอบ"""
import json, base64, math, sys
import numpy as np

TAN = math.tan(math.radians(36))
W = float(__import__("os").environ.get("SW", "2.4"))

def run(ci, spacing=26.0):
    path = '/home/claude/QuestSurvivalGodot/system/data/city_%d.json' % ci
    M = json.load(open(path)); h = M['hm']
    x0, z0, cs, n = h['x0'], h['z0'], h['cs'], h['n']
    hm = np.frombuffer(base64.b64decode(h['d']), '<i2').reshape(n, n) / 100.0
    cols = np.array(M['cols'], float)
    b = M['b']; gate = M['gate']
    B = (b[0] + 3, b[1] + 3, b[2] - 3, gate[1] - 4)   # ภายในกำแพง

    def g(x, z):
        x = np.asarray(x, float); z = np.asarray(z, float)
        u = (x - x0) / cs; v = (z - z0) / cs
        i = np.clip(np.floor(u).astype(int), 0, n - 2); j = np.clip(np.floor(v).astype(int), 0, n - 2)
        fu = np.clip(u - i, 0, 1); fv = np.clip(v - j, 0, 1)
        return (hm[i, j] * (1 - fu) + hm[i + 1, j] * fu) * (1 - fv) + (hm[i, j + 1] * (1 - fu) + hm[i + 1, j + 1] * fu) * fv

    def blocked(x, z, m=0.4):
        x = np.atleast_1d(np.asarray(x, float)); z = np.atleast_1d(np.asarray(z, float))
        out = np.zeros(x.shape, bool)
        for c in cols:
            dx = x - c[0]; dz = z - c[1]
            out |= (np.abs(dx * c[4] - dz * c[5]) < c[2] + m) & (np.abs(dx * c[5] + dz * c[4]) < c[3] + m)
        out |= (x < B[0]) | (x > B[2]) | (z < B[1]) | (z > B[3])
        return out

    # จุดขอบชัน: ความชันสูงบนกริด 1 ม.
    xs = np.arange(B[0], B[2], 1.0); zs = np.arange(B[1], B[3], 1.0)
    X, Z = np.meshgrid(xs, zs, indexing='ij'); X = X.ravel(); Z = Z.ravel()
    e = 1.0
    gx = (g(X + e, Z) - g(X - e, Z)) / (2 * e); gz = (g(X, Z + e) - g(X, Z - e)) / (2 * e)
    sl = np.hypot(gx, gz)
    edge = (sl > 0.9) & ~blocked(X, Z, 0.2)
    print('city', ci, 'edge points', edge.sum())
    cands = []
    for x, z, ax, az, s in zip(X[edge], Z[edge], gx[edge], gz[edge], sl[edge]):
        ux, uz = ax / s, az / s       # ชี้ขึ้นเนิน
        # เดินขึ้นจนพื้นราบ = จุดบนสุด, เดินลงจนราบ = พื้นล่าง
        t = 0.0
        while t < 10 and abs(g(x + ux * (t + 0.5), z + uz * (t + 0.5)) - g(x + ux * (t + 1.0), z + uz * (t + 1.0))) > 0.12:
            t += 0.5
        tx, tz = x + ux * (t + 0.5), z + uz * (t + 0.5)
        ty = float(g(tx + ux * 1.5, tz + uz * 1.5))
        t = 0.0
        while t < 10 and abs(g(x - ux * (t + 0.5), z - uz * (t + 0.5)) - g(x - ux * (t + 1.0), z - uz * (t + 1.0))) > 0.12:
            t += 0.5
        lx, lz = x - ux * (t + 1.0), z - uz * (t + 1.0)
        by = float(g(lx, lz))
        rise = ty - by
        if rise < float(__import__("os").environ.get("MINR", "1.5")) or rise > float(__import__("os").environ.get("MAXR", "14")):
            continue
        L = rise / TAN
        # ทางลาดเริ่มจากขอบบน (tx,tz) ลงไปทางล่าง
        ts = np.arange(-1.6, L + 1.3, 0.4)
        ok = True
        for off in (-W / 2 - 0.1, -W / 4, 0.0, W / 4, W / 2 + 0.1):
            px = tx - ux * ts + (-uz) * off; pz = tz - uz * ts + ux * off
            if blocked(px, pz, 0.15).any():
                ok = False; break
            gg = g(px, pz)
            ramp = ty - rise * np.clip(ts / L, 0, 1)
            top = ts < -0.5
            if (np.abs(gg[top] - ty) > 0.7).any():
                ok = False; break
            if (gg[ts >= 0] > ramp[ts >= 0] + 0.35).any():
                ok = False; break
            foot = ts > L + 0.5
            if (np.abs(gg[foot] - by) > 0.7).any():
                ok = False; break
        if not ok:
            continue
        cands.append((tx, tz, ty, ux, uz, by, rise))
    print('  valid candidates', len(cands))
    # ---- บันไดเลียบกำแพง: ใช้เมื่อทางเดินด้านล่างแคบเกินกว่าจะวางบันไดตั้งฉาก
    WP = 1.9
    par = []
    for x, z, ax, az, s in zip(X[edge], Z[edge], gx[edge], gz[edge], sl[edge]):
        dx, dz = -ax / s, -az / s          # ชี้ลงเนิน
        t = 0.0
        while t < 6 and abs(g(x + dx * (t + 0.5), z + dz * (t + 0.5)) - g(x + dx * (t + 1.0), z + dz * (t + 1.0))) > 0.12:
            t += 0.5
        fx, fz = x + dx * (t + 0.5), z + dz * (t + 0.5)     # เชิงกำแพง
        by = float(g(fx + dx * 0.8, fz + dz * 0.8))
        t = 0.0
        while t < 6 and abs(g(x - dx * (t + 0.5), z - dz * (t + 0.5)) - g(x - dx * (t + 1.0), z - dz * (t + 1.0))) > 0.12:
            t += 0.5
        kx, kz = x - dx * (t + 0.5), z - dz * (t + 0.5)     # ขอบบน
        ty = float(g(kx - dx * 1.0, kz - dz * 1.0))
        rise = ty - by
        if rise < 1.5 or rise > 8:
            continue
        L = rise / TAN
        off = 0.2 + WP / 2
        ax_, az_ = fx + dx * off, fz + dz * off             # ปลายบนของทางลาด (ชิดกำแพง)
        for sg in (1, -1):
            ux, uz = -dz * sg, dx * sg                       # ทิศจากล่างขึ้นบน (เลียบกำแพง)
            ts = np.arange(-L - 1.0, 2.7, 0.5)
            ok = True
            for lo in (-WP / 2, 0.0, WP / 2, WP / 2 + 0.75):
                # lo วัดจากเส้นกลางออกไปทางทางเดิน (ทิศ d)
                px = ax_ + ux * ts + dx * lo; pz = az_ + uz * ts + dz * lo
                if blocked(px, pz, 0.15).any():
                    ok = False; break
                if lo <= WP / 2 and (np.abs(g(px, pz) - by) > 0.6).any():
                    ok = False; break
            if not ok:
                continue
            # ชานพักต้องต่อกับลานด้านบนได้
            tt = np.arange(0.3, 2.4, 0.5)
            px = kx - dx * 1.0 + ux * tt; pz = kz - dz * 1.0 + uz * tt
            qx = ax_ + ux * tt; qz = az_ + uz * tt
            if blocked(px, pz, 0.3).any() or (np.abs(g(px, pz) - ty) > 0.6).any():
                continue
            # ฝั่งลาน อยู่ทางแกน X ท้องถิ่น (uz,-ux) ด้านไหน
            side = 1 if (-dx * uz + -dz * -ux) > 0 else -1
            bw = float(np.hypot(ax_ - kx, az_ - kz)) - WP / 2 + 1.2
            par.append((ax_, az_, ty, ux, uz, by, rise, side, bw))
    print('  parallel candidates', len(par))
    # เลือกแบบเว้นระยะ: บนขอบเดียวกัน (ระดับเดียวกัน) ห่างกัน >= spacing, บันไดทุกอันห่างกัน >= 7 ม.
    rng = np.random.default_rng(ci)
    order = list(range(len(cands)))
    # ให้ความสำคัญกับจุดที่ใกล้ศูนย์กลางความชัน (ทิศตรง) ก่อน: เรียงตามมุมรอบศูนย์กลางเมืองเพื่อกระจายตัว
    cen = M.get('cen', [(b[0] + b[2]) / 2, (b[1] + b[3]) / 2])
    order.sort(key=lambda i: (round(cands[i][2]), math.atan2(cands[i][1] - cen[1], cands[i][0] - cen[0])))
    chosen = []
    for i in order:
        c = cands[i]
        mid = np.array([c[0] - c[3] * (c[6] / TAN) / 2, c[1] - c[4] * (c[6] / TAN) / 2])
        okk = True
        for o in chosen:
            om = np.array([o[0] - o[3] * (o[6] / TAN) / 2, o[1] - o[4] * (o[6] / TAN) / 2])
            dd = np.linalg.norm(mid - om)
            same = abs(o[2] - c[2]) < 1.0 and abs(o[5] - c[5]) < 1.0
            if dd < 7.0 or (same and dd < spacing):
                okk = False; break
        if okk:
            chosen.append(c)
    for c in []:  # บันไดเลียบกำแพงยังไม่ใช้ (ไม่มีทางเดินกว้างพอ)
        L = c[6] / TAN
        mid = np.array([c[0] - c[3] * L / 2, c[1] - c[4] * L / 2])
        okk = True
        for o in chosen:
            oL = o[6] / TAN
            om = np.array([o[0] - o[3] * oL / 2, o[1] - o[4] * oL / 2])
            dd = np.linalg.norm(mid - om)
            same = abs(o[2] - c[2]) < 1.0 and abs(o[5] - c[5]) < 1.0
            if dd < 9.0 or (same and dd < spacing):
                okk = False; break
        if okk:
            chosen.append(c)
    stairs = []
    for c in chosen:
        if len(c) == 9:
            tx, tz, ty, ux, uz, by, rise, side, bw = c
            L = rise / TAN
            stairs.append([round(tx - ux * L, 2), round(tz - uz * L, 2), round(by, 2), round(tx, 2), round(tz, 2), round(ty, 2), WP, side, round(bw, 2)])
            continue
        tx, tz, ty, ux, uz, by, rise = c
        L = rise / TAN
        bx, bz = tx - ux * L, tz - uz * L
        stairs.append([round(bx, 2), round(bz, 2), round(by, 2), round(tx, 2), round(tz, 2), round(ty, 2), W])
    print('  stairs', len(stairs), 'parallel', sum(1 for q in stairs if len(q) > 7))
    M['stairs'] = stairs
    if '--write' in sys.argv:
        json.dump(M, open(path, 'w'), separators=(',', ':'))
    return stairs

for ci in ([int(a) for a in sys.argv[1:] if a.isdigit()] or (0, 1, 2)):
    run(ci)
