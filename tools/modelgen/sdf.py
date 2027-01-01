"""SDF modelling toolkit: smooth organic meshes via surface nets, baked AO,
skinning weights from part distances, procedural keyframe animation, GLB export."""
import json, struct, math
import numpy as np


def isosurface(vol, res):
    """surface nets (numpy ล้วน ไม่ต้องติดตั้ง scikit-image): จุดกลางช่องที่ผิวตัดผ่าน เชื่อมเป็นสี่เหลี่ยมแล้วผ่าเป็นสามเหลี่ยม"""
    vol = vol.copy()
    for ax in range(3):   # ปิดขอบกริด ไม่ให้เมชเป็นรู
        for i in (0, -1):
            sl = [slice(None)] * 3; sl[ax] = i
            vol[tuple(sl)] = np.maximum(vol[tuple(sl)], 1e-4)
    ins = vol < 0
    n = np.array(vol.shape)
    acc = np.zeros(tuple(n - 1) + (3,)); cnt = np.zeros(tuple(n - 1))
    edges = []
    for ax in range(3):
        lo = [slice(None)] * 3; hi = [slice(None)] * 3
        lo[ax] = slice(0, -1); hi[ax] = slice(1, None)
        I = np.argwhere(ins[tuple(lo)] != ins[tuple(hi)])
        J = I.copy(); J[:, ax] += 1
        va, vb = vol[tuple(I.T)], vol[tuple(J.T)]
        pt = I.astype(float); pt[:, ax] += va / (va - vb)
        u, w = (ax + 1) % 3, (ax + 2) % 3
        for du in (0, 1):
            for dw in (0, 1):
                c = I.copy(); c[:, u] -= du; c[:, w] -= dw
                ok = ((c >= 0) & (c < n - 1)).all(1)
                np.add.at(acc, tuple(c[ok].T), pt[ok]); np.add.at(cnt, tuple(c[ok].T), 1)
        edges.append((I, ax, u, w, va < 0))
    act = cnt > 0
    idx = -np.ones(cnt.shape, int); idx[act] = np.arange(act.sum())
    verts = acc[act] / cnt[act][:, None] * res
    F = []
    for I, ax, u, w, neg in edges:
        ok = (I[:, u] > 0) & (I[:, w] > 0) & (I[:, u] < n[u] - 1) & (I[:, w] < n[w] - 1)
        I, neg = I[ok], neg[ok]
        def at(du, dw):
            c = I.copy(); c[:, u] -= du; c[:, w] -= dw
            return idx[tuple(c.T)]
        q = np.stack([at(1, 1), at(0, 1), at(0, 0), at(1, 0)], 1)
        q[~neg] = q[~neg][:, ::-1]
        F += [q[:, [0, 1, 2]], q[:, [0, 2, 3]]]
    return verts, np.concatenate(F)

# ------------------------------------------------------------------ primitives
def _rot(R, P, c):
    return (P - c) @ R if R is not None else P - c

def rot_xyz(x=0.0, y=0.0, z=0.0):
    cx, sx, cy, sy, cz, sz = math.cos(x), math.sin(x), math.cos(y), math.sin(y), math.cos(z), math.sin(z)
    Rx = np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]])
    Ry = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]])
    Rz = np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])
    return Ry @ Rx @ Rz

def sphere(c, r):
    c = np.asarray(c, float)
    return lambda P: np.linalg.norm(P - c, axis=1) - r

def ellipsoid(c, rad, R=None):
    c = np.asarray(c, float); rad = np.asarray(rad, float)
    def f(P):
        q = _rot(R, P, c)
        k0 = np.linalg.norm(q / rad, axis=1)
        k1 = np.linalg.norm(q / (rad * rad), axis=1)
        return k0 * (k0 - 1.0) / np.maximum(k1, 1e-9)
    return f

def rbox(c, h, r=0.01, R=None):
    """rounded box, centre c, half extents h, rounding r, rotation R (local->world)"""
    c = np.asarray(c, float); h = np.asarray(h, float) - r
    def f(P):
        q = np.abs(_rot(R, P, c)) - h
        return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(axis=1), 0) - r
    return f

def cone(a, b, r1, r2):
    """round cone / capsule from a (radius r1) to b (radius r2)"""
    a = np.asarray(a, float); b = np.asarray(b, float)
    ba = b - a; l2 = ba @ ba; rr = r1 - r2; a2 = l2 - rr * rr; il2 = 1.0 / l2
    def f(P):
        pa = P - a
        y = pa @ ba
        z = y - l2
        v = pa * l2 - np.outer(y, ba)
        x2 = (v * v).sum(1)
        y2 = y * y * l2
        z2 = z * z * l2
        k = np.sign(rr) * rr * rr * x2
        d3 = (np.sqrt(np.maximum(x2 * a2 * il2, 0)) + y * rr) * il2 - r1
        d1 = np.sqrt(x2 + z2) * il2 - r2
        d2 = np.sqrt(x2 + y2) * il2 - r1
        return np.where(np.sign(z) * a2 * z2 > k, d1, np.where(np.sign(y) * a2 * y2 < k, d2, d3))
    return f

def cyl(a, b, r, rr=0.004):
    """capped cylinder between a and b with radius r, edge rounding rr"""
    a = np.asarray(a, float); b = np.asarray(b, float)
    ba = b - a; L = np.linalg.norm(ba); u = ba / L; m = (a + b) / 2
    def f(P):
        q = P - m
        y = q @ u
        x = np.linalg.norm(q - np.outer(y, u), axis=1)
        dx = x - (r - rr); dy = np.abs(y) - (L / 2 - rr)
        return np.minimum(np.maximum(dx, dy), 0) + np.sqrt(np.maximum(dx, 0) ** 2 + np.maximum(dy, 0) ** 2) - rr
    return f

def torus(c, R0, r, Rm=None):
    c = np.asarray(c, float)
    def f(P):
        q = _rot(Rm, P, c)
        xz = np.sqrt(q[:, 0] ** 2 + q[:, 2] ** 2) - R0
        return np.sqrt(xz * xz + q[:, 1] ** 2) - r
    return f

def scaled(fn, s):
    return lambda P: fn(P)

def smin(a, b, k):
    if k <= 0:
        return np.minimum(a, b)
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h - k * h * (1 - h)

def smax(a, b, k):
    return -smin(-a, -b, k)

# ------------------------------------------------------------------ model
def tint_of(t, P):
    """tint เป็นตัวเลข, (r,g,b) หรือฟังก์ชันของตำแหน่ง (ไล่สี ลายผ้า ตอหนวด)"""
    if callable(t):
        return np.asarray(t(P), float)
    return np.asarray(t if isinstance(t, (list, tuple)) else (t, t, t), float)

class Model:
    def __init__(self, name):
        self.name = name
        self.parts = []      # dict(f, mat, bone, k, op, tint, prio)
        self.mats = {}       # name -> dict(color, metal, rough, emit)
        self.bones = []      # (name, parent, head pos)
        self.balls = []
        self.crisp = []      # ชิ้นเล็กขอบคม (แถบไฟ แว่น หัวเข็มขัด): (v, n, f, mat, bone)

    def mat(self, name, color, metal=0.0, rough=0.7, emit=None):
        self.mats[name] = dict(color=color, metal=metal, rough=rough, emit=emit)

    def bone(self, name, parent, pos):
        self.bones.append((name, parent, np.asarray(pos, float)))

    def add(self, f, mat, bone, k=0.02, tint=1.0, prio=0, op="u"):
        self.parts.append(dict(f=f, mat=mat, bone=bone, k=k, op=op, tint=tint, prio=prio))

    def ball(self, c, r, mat, bone, seg=10, scale=(1, 1, 1)):
        """crisp extra sphere mesh (eyes, small lights) appended after meshing"""
        self.balls.append((np.asarray(c, float), r, mat, bone, seg, np.asarray(scale, float)))

    def tube(self, pts, r, mat, bone, closed=False, seg=8):
        """ท่อขอบคมตามแนวจุด (แถบนีออน กรอบแว่น)"""
        P = np.asarray(pts, float); n = len(P)
        r = np.broadcast_to(np.asarray(r, float), (n,))      # รัศมีเดียวหรือรายจุด (ปลายเรียว)
        if closed:
            T = np.roll(P, -1, 0) - np.roll(P, 1, 0)
        else:
            T = np.gradient(P, axis=0)
        T /= np.linalg.norm(T, axis=1, keepdims=True)
        ref = np.array((0, 0, 1.0)) if np.abs(T[:, 2]).max() < 0.9 else np.array((1.0, 0, 0)) if np.abs(T[:, 0]).max() < 0.9 else np.array((0, 1.0, 0))
        U = np.cross(T, ref); U /= np.linalg.norm(U, axis=1, keepdims=True)
        V = np.cross(T, U)
        a = np.linspace(0, 2 * np.pi, seg, endpoint=False)
        N = (U[:, None] * np.cos(a)[None, :, None] + V[:, None] * np.sin(a)[None, :, None])
        v = (P[:, None] + N * r[:, None, None]).reshape(-1, 3); N = N.reshape(-1, 3); F = []
        for i in range(n if closed else n - 1):
            j = (i + 1) % n
            for k in range(seg):
                l = (k + 1) % seg
                F += [(i * seg + k, i * seg + l, j * seg + k), (i * seg + l, j * seg + l, j * seg + k)]
        if not closed:
            for i, sg in ((0, -1), (n - 1, 1)):
                b = len(v); v = np.r_[v, P[i:i + 1] + T[i] * sg * r[i] * 0.5]; N = np.r_[N, T[i:i + 1] * sg]
                F += [(b, i * seg + k, i * seg + (k + 1) % seg) for k in range(seg)]
        self._crisp(v, N, F, mat, bone)

    def ring(self, c, R0, r, mat, bone, Rm=None, n=24):
        a = np.linspace(0, 2 * np.pi, n, endpoint=False)
        q = np.stack([np.cos(a) * R0, 0 * a, np.sin(a) * R0], 1)
        self.tube(np.asarray(c) + (q @ Rm.T if Rm is not None else q), r, mat, bone, closed=True)

    def cube(self, c, h, mat, bone, R=None):
        v, N, F = [], [], []
        for ax in range(3):
            for sg in (1, -1):
                e = np.zeros(3); e[ax] = sg
                a, b = np.zeros(3), np.zeros(3); a[(ax + 1) % 3] = 1; b[(ax + 2) % 3] = 1
                i = len(v)
                v += [(e + x * a + y * b) * h for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))]; N += [e] * 4
                F += [(i, i + 1, i + 2), (i, i + 2, i + 3)]
        v, N = np.array(v), np.array(N)
        if R is not None:
            v, N = v @ R.T, N @ R.T
        self._crisp(v + np.asarray(c, float), N, F, mat, bone)

    def _crisp(self, v, N, F, mat, bone):
        F = np.array(F)
        fn = np.cross(v[F[:, 1]] - v[F[:, 0]], v[F[:, 2]] - v[F[:, 0]])
        bad = (fn * N[F].sum(1)).sum(1) < 0
        F[bad] = F[bad][:, ::-1]
        self.crisp.append((v, N, F, mat, bone))

    def sub(self, f, k=0.004, bone=None):
        self.parts.append(dict(f=f, mat=None, bone=bone, k=k, op="s", tint=1.0, prio=0))

    def mirror(self, fn_builder):
        for s in (1, -1):
            fn_builder(s)

    # field ----------------------------------------------------------
    def field(self, P, want=False):
        d = None
        per = []
        for p in self.parts:
            dp = p["f"](P)
            if p["op"] == "u":
                d = dp.copy() if d is None else smin(d, dp, p["k"])
            else:
                d = smax(d, -dp, p["k"])
            per.append(dp)
        if want:
            return d, np.stack(per, 1)
        return d

    def field_chunks(self, P, chunk=200000):
        out = np.empty(len(P))
        for i in range(0, len(P), chunk):
            out[i:i + chunk] = self.field(P[i:i + chunk])
        return out

    def build(self, res, pad=0.05, bounds=None):
        # bounds from sampling a coarse grid if not given
        lo, hi = np.asarray(bounds[0], float) - pad, np.asarray(bounds[1], float) + pad
        n = np.ceil((hi - lo) / res).astype(int) + 1
        xs = [lo[i] + np.arange(n[i]) * res for i in range(3)]
        G = np.stack(np.meshgrid(*xs, indexing="ij"), -1).reshape(-1, 3)
        # กริดหยาบก่อน แล้วคำนวณละเอียดเฉพาะบล็อกที่อยู่ใกล้ผิว (เร็วกว่าคำนวณทุกจุดหลายเท่า)
        B = 4
        bn = (n + B - 1) // B
        cs = [lo[i] + (np.arange(bn[i]) * B + (B - 1) / 2) * res for i in range(3)]
        cd = self.field_chunks(np.stack(np.meshgrid(*cs, indexing="ij"), -1).reshape(-1, 3)).reshape(bn)
        near_b = np.abs(cd) < res * B * 1.9
        up = lambda a: a.repeat(B, 0).repeat(B, 1).repeat(B, 2)[:n[0], :n[1], :n[2]]
        vol = up(cd).reshape(-1).copy(); fine = up(near_b).reshape(-1)
        vol[fine] = self.field_chunks(G[fine])
        vol = vol.reshape(n)
        verts, faces = isosurface(vol, res)
        verts += lo
        # normals from SDF gradient
        e = res * 0.5
        nrm = np.zeros_like(verts)
        for i in range(3):
            o = np.zeros(3); o[i] = e
            nrm[:, i] = self.field_chunks(verts + o) - self.field_chunks(verts - o)
        nrm /= np.maximum(np.linalg.norm(nrm, axis=1, keepdims=True), 1e-9)
        # winding: make face normal agree with gradient
        a, b, c = verts[faces[:, 0]], verts[faces[:, 1]], verts[faces[:, 2]]
        fn = np.cross(b - a, c - a)
        if (fn * (nrm[faces[:, 0]] + nrm[faces[:, 1]] + nrm[faces[:, 2]])).sum(1).mean() < 0:
            faces = faces[:, ::-1]
        # snap vertices exactly onto surface (one Newton step)
        verts = verts - nrm * self.field_chunks(verts)[:, None]
        # per-part distances at vertices
        _, D = self.field(verts, want=True)
        # material per vertex: nearest union part
        U = [i for i, p in enumerate(self.parts) if p["op"] == "u"]
        Du = D[:, U] - np.array([self.parts[i]["prio"] * 0.004 for i in U])
        near = np.array(U)[np.argmin(Du, 1)]
        # AO by marching along the normal
        ao = np.zeros(len(verts))
        scale = getattr(self, "ao_scale", None) or (0.018 if res < 0.02 else res * 1.2)
        for k in range(1, 6):
            h = scale * k
            ao += (h - self.field_chunks(verts + nrm * h)) / (2 ** k)
        ao = np.clip(1.0 - getattr(self, "ao_strength", 3.2) * ao / scale, getattr(self, "ao_min", 0.28), 1.0)
        # skin weights
        bone_names = [b[0] for b in self.bones]
        W = np.zeros((len(verts), len(bone_names)))
        dmin = D[:, U].min(1, keepdims=True)
        sharp = 0.018
        for j, i in enumerate(U):
            bn = self.parts[i]["bone"]
            if bn is None:
                continue
            w = np.exp(-np.maximum(D[:, i:i + 1] - dmin, 0) / sharp)[:, 0]
            W[:, bone_names.index(bn)] += w
        top = np.argsort(-W, 1)[:, :4]
        tw = np.take_along_axis(W, top, 1)
        tw[tw < 0.02 * tw[:, :1]] = 0
        tw /= np.maximum(tw.sum(1, keepdims=True), 1e-9)
        # vertex colour: AO * part tint * tiny noise
        tint = np.array([self.parts[i]["tint"] for i in range(len(self.parts))], dtype=object)
        col = np.ones((len(verts), 3))
        for i in set(near.tolist()):
            t = self.parts[i]["tint"]
            m = near == i
            col[m] *= tint_of(t, verts[m])
        rng = np.random.default_rng(len(verts))
        nz = 1.0 + (np.sin(verts @ np.array([41.0, 37.0, 53.0])) * 0.5 + np.sin(verts @ np.array([-17.0, 91.0, 23.0])) * 0.5) * getattr(self, "noise", 0.035)
        col *= (ao * nz)[:, None]
        # colour per vertex, softly blended between nearby parts (no jagged material seams)
        cb = max(res * 0.25, 0.0015)
        acc = np.zeros((len(verts), 3)); ws = np.zeros(len(verts))
        for i in U:
            p = self.parts[i]
            base = np.asarray(self.mats[p["mat"]]["color"], float)
            t = p["tint"]
            base = base * tint_of(t, verts)
            w = np.exp(-np.maximum(D[:, i] - dmin[:, 0], 0) / cb)
            acc += w[:, None] * base; ws += w
        col = acc / ws[:, None] * (ao * nz)[:, None]
        mats = [self.parts[i]["mat"] for i in near]
        out = dict(v=verts, n=nrm, f=faces, c=col, j=top, w=tw, mat=np.array(mats, dtype=object), ao=ao)
        for (c, r, mt, bn, seg, scl) in self.balls:
            th, ph = np.meshgrid(np.linspace(0, np.pi, seg + 1), np.linspace(0, 2 * np.pi, 2 * seg + 1), indexing="ij")
            dirs = np.stack([np.sin(th) * np.sin(ph), np.cos(th), np.sin(th) * np.cos(ph)], -1).reshape(-1, 3)
            v = c + dirs * r * scl
            nn = dirs / scl; nn /= np.linalg.norm(nn, axis=1, keepdims=True)
            cols = 2 * seg + 1
            ff = []
            for a_ in range(seg):
                for b_ in range(2 * seg):
                    i0 = a_ * cols + b_; i1 = i0 + 1; i2 = i0 + cols; i3 = i2 + 1
                    ff += [(i0, i2, i1), (i1, i2, i3)]
            ff = np.array(ff) + len(out["v"])
            jj = np.zeros((len(v), 4), int); ww = np.zeros((len(v), 4)); ww[:, 0] = 1
            if bn is not None:
                jj[:, 0] = bone_names.index(bn)
            cc = np.tile(np.asarray(self.mats[mt]["color"], float), (len(v), 1))
            out["v"] = np.r_[out["v"], v]; out["n"] = np.r_[out["n"], nn]; out["f"] = np.r_[out["f"], ff]
            out["c"] = np.r_[out["c"], cc]; out["j"] = np.r_[out["j"], jj]; out["w"] = np.r_[out["w"], ww]
            out["mat"] = np.r_[out["mat"], np.array([mt] * len(v), dtype=object)]
        for (v, nn, ff, mt, bn) in self.crisp:
            jj = np.zeros((len(v), 4), int); ww = np.zeros((len(v), 4)); ww[:, 0] = 1
            jj[:, 0] = bone_names.index(bn)
            out["f"] = np.r_[out["f"], ff + len(out["v"])]
            out["v"] = np.r_[out["v"], v]; out["n"] = np.r_[out["n"], nn]
            out["c"] = np.r_[out["c"], np.tile(np.asarray(self.mats[mt]["color"], float), (len(v), 1))]
            out["j"] = np.r_[out["j"], jj]; out["w"] = np.r_[out["w"], ww]
            out["mat"] = np.r_[out["mat"], np.array([mt] * len(v), dtype=object)]
        return out


# ------------------------------------------------------------------ GLB writer
class GLB:
    def __init__(self):
        self.bin = bytearray()
        self.g = {"asset": {"version": "2.0", "generator": "QuestSurvival modelgen"}, "scenes": [{"nodes": []}], "scene": 0,
                  "nodes": [], "meshes": [], "materials": [], "accessors": [], "bufferViews": [], "buffers": []}
        self.mat_index = {}

    def _view(self, data, target=None):
        while len(self.bin) % 4:
            self.bin.append(0)
        off = len(self.bin)
        self.bin += data
        bv = {"buffer": 0, "byteOffset": off, "byteLength": len(data)}
        if target:
            bv["target"] = target
        self.g["bufferViews"].append(bv)
        return len(self.g["bufferViews"]) - 1

    def acc(self, arr, ctype, typ, target=None, minmax=False, normalized=False):
        arr = np.ascontiguousarray(arr)
        v = self._view(arr.tobytes(), target)
        a = {"bufferView": v, "componentType": ctype, "count": int(arr.shape[0]), "type": typ}
        if normalized:
            a["normalized"] = True
        if minmax:
            a["min"] = [float(x) for x in np.atleast_1d(arr.min(0))]
            a["max"] = [float(x) for x in np.atleast_1d(arr.max(0))]
        self.g["accessors"].append(a)
        return len(self.g["accessors"]) - 1

    def material(self, name, m):
        if name in self.mat_index:
            return self.mat_index[name]
        c = m["color"]
        mt = {"name": name, "pbrMetallicRoughness": {"baseColorFactor": [1.0, 1.0, 1.0, 1.0], "metallicFactor": m["metal"], "roughnessFactor": m["rough"]}}
        if m.get("emit"):
            e = m["emit"]
            mt["emissiveFactor"] = [min(1.0, e[0]), min(1.0, e[1]), min(1.0, e[2])]
            mt["extensions"] = {"KHR_materials_emissive_strength": {"emissiveStrength": float(m.get("emit_strength", 4.0))}}
            self.g.setdefault("extensionsUsed", [])
            if "KHR_materials_emissive_strength" not in self.g["extensionsUsed"]:
                self.g["extensionsUsed"].append("KHR_materials_emissive_strength")
        self.g["materials"].append(mt)
        self.mat_index[name] = len(self.g["materials"]) - 1
        return self.mat_index[name]

    def mesh(self, name, M, mats, skinned):
        pos = self.acc(M["v"].astype(np.float32), 5126, "VEC3", 34962, minmax=True)
        nor = self.acc(M["n"].astype(np.float32), 5126, "VEC3", 34962)
        cl = np.clip(M["c"], 0, 1)
        cl = np.where(cl <= 0.0031308, cl * 12.92, 1.055 * np.power(cl, 1 / 2.4) - 0.055)  # Godot reads COLOR_0 as sRGB
        col = self.acc(np.c_[cl, np.ones(len(M["v"]))].astype(np.float32), 5126, "VEC4", 34962)
        attrs = {"POSITION": pos, "NORMAL": nor, "COLOR_0": col}
        if skinned:
            attrs["JOINTS_0"] = self.acc(M["j"].astype(np.uint16), 5123, "VEC4", 34962)
            attrs["WEIGHTS_0"] = self.acc(M["w"].astype(np.float32), 5126, "VEC4", 34962)
        prims = []
        fm = M["mat"][M["f"]]
        # a face takes the material most of its corners have
        fmat = np.where(fm[:, 1] == fm[:, 2], fm[:, 1], fm[:, 0]).astype(str)
        for mn in sorted(set(fmat.tolist())):
            idx = M["f"][fmat == mn].astype(np.uint32).reshape(-1)
            ia = self.acc(idx, 5125, "SCALAR", 34963)
            prims.append({"attributes": attrs, "indices": ia, "material": self.material(mn, mats[mn])})
        self.g["meshes"].append({"name": name, "primitives": prims})
        return len(self.g["meshes"]) - 1

    def node(self, d):
        self.g["nodes"].append(d)
        return len(self.g["nodes"]) - 1

    def save(self, path):
        while len(self.bin) % 4:
            self.bin.append(0)
        self.g["buffers"] = [{"byteLength": len(self.bin)}]
        js = json.dumps(self.g, separators=(",", ":")).encode()
        while len(js) % 4:
            js += b" "
        out = struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(self.bin))
        out += struct.pack("<II", len(js), 0x4E4F534A) + js
        out += struct.pack("<II", len(self.bin), 0x004E4942) + bytes(self.bin)
        open(path, "wb").write(out)


def quat_euler(x, y, z):
    """q = qy * qx * qz  (z applied first) -> [x,y,z,w]"""
    def q(ax, a):
        s = math.sin(a / 2)
        return np.array([ax[0] * s, ax[1] * s, ax[2] * s, math.cos(a / 2)])
    def mul(a, b):
        ax, ay, az, aw = a; bx, by, bz, bw = b
        return np.array([aw * bx + ax * bw + ay * bz - az * by, aw * by - ax * bz + ay * bw + az * bx,
                         aw * bz + ax * by - ay * bx + az * bw, aw * bw - ax * bx - ay * by - az * bz])
    return mul(mul(q((0, 1, 0), y), q((1, 0, 0), x)), q((0, 0, 1), z))


def export(path, model, M, anims=None, extra_meshes=()):
    """anims: dict name -> (duration, fps, fn(t)->{bone:(rx,ry,rz)}, {bone:(dx,dy,dz)})"""
    g = GLB()
    skinned = len(model.bones) > 0
    root = g.node({"name": model.name, "children": []})
    g.g["scenes"][0]["nodes"].append(root)
    joint_nodes = []
    if skinned:
        names = [b[0] for b in model.bones]
        gpos = {b[0]: b[2] for b in model.bones}
        for name, parent, pos in model.bones:
            local = pos - (gpos[parent] if parent else np.zeros(3))
            joint_nodes.append(g.node({"name": name, "translation": [float(x) for x in local], "children": []}))
        for i, (name, parent, pos) in enumerate(model.bones):
            if parent:
                g.g["nodes"][joint_nodes[names.index(parent)]]["children"].append(joint_nodes[i])
            else:
                g.g["nodes"][root]["children"].append(joint_nodes[i])
        ibm = np.zeros((len(names), 16), np.float32)
        for i, (name, parent, pos) in enumerate(model.bones):
            m = np.eye(4); m[:3, 3] = -pos
            ibm[i] = m.T.reshape(-1)
        ia = g.acc(ibm, 5126, "MAT4")
        g.g["skins"] = [{"joints": joint_nodes, "inverseBindMatrices": ia, "skeleton": joint_nodes[0]}]
    mi = g.mesh(model.name + "_mesh", M, model.mats, skinned)
    mn = {"name": "Body", "mesh": mi}
    if skinned:
        mn["skin"] = 0
    g.g["nodes"][root]["children"].append(g.node(mn))
    for nm, EM in extra_meshes:
        g.g["nodes"][root]["children"].append(g.node({"name": nm, "mesh": g.mesh(nm, EM, model.mats, False)}))
    if anims:
        g.g["animations"] = []
        names = [b[0] for b in model.bones]
        gpos = {b[0]: b[2] for b in model.bones}
        for an, (dur, fps, fn) in anims.items():
            n = max(2, int(round(dur * fps)) + 1)
            ts = np.linspace(0, dur, n).astype(np.float32)
            frames = [fn(float(t)) for t in ts]
            tin = g.acc(ts.reshape(-1, 1), 5126, "SCALAR", minmax=True)
            samplers, channels = [], []
            for bi, bn in enumerate(names):
                rots = np.array([quat_euler(*fr[0].get(bn, (0, 0, 0))) for fr in frames], np.float32)
                # keep quaternion signs continuous
                for k in range(1, len(rots)):
                    if np.dot(rots[k], rots[k - 1]) < 0:
                        rots[k] = -rots[k]
                ro = g.acc(rots, 5126, "VEC4")
                samplers.append({"input": tin, "output": ro, "interpolation": "LINEAR"})
                channels.append({"sampler": len(samplers) - 1, "target": {"node": joint_nodes[bi], "path": "rotation"}})
                if any(bn in fr[1] for fr in frames):
                    parent = model.bones[bi][1]
                    base = gpos[bn] - (gpos[parent] if parent else 0)
                    tr = np.array([base + np.asarray(fr[1].get(bn, (0, 0, 0))) for fr in frames], np.float32)
                    to = g.acc(tr, 5126, "VEC3")
                    samplers.append({"input": tin, "output": to, "interpolation": "LINEAR"})
                    channels.append({"sampler": len(samplers) - 1, "target": {"node": joint_nodes[bi], "path": "translation"}})
            g.g["animations"].append({"name": an, "samplers": samplers, "channels": channels})
    g.save(path)
    return g
