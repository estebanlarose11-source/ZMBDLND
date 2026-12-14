"""Sculpture par champ de distance (unions adoucies) → maillage Blender (marching cubes)."""
import bpy, mathutils
from kit import link
import numpy as np


def _smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h - k * h * (1 - h)


def _rot(e):
    return np.array(mathutils.Euler(e).to_matrix(), dtype=np.float32)


class SDF:
    def __init__(self, res, lo=(-0.52, -0.22, -0.02), hi=(0.52, 0.17, 1.83)):
        self.res = res
        self.lo = np.array(lo, np.float32)
        n = np.ceil((np.array(hi) - np.array(lo)) / res).astype(int) + 1
        self.n = n
        xs = [self.lo[i] + np.arange(n[i], dtype=np.float32) * res for i in range(3)]
        self.P = np.stack(np.meshgrid(*xs, indexing='ij'), -1)
        self.d = np.full(n, 1e3, np.float32)

    def _box(self, c, r):
        """sous-grille autour d'une primitive (pour aller vite)"""
        lo = np.floor((np.array(c) - r - self.lo) / self.res).astype(int) - 2
        hi = np.ceil((np.array(c) + r - self.lo) / self.res).astype(int) + 3
        lo = np.maximum(lo, 0); hi = np.minimum(hi, self.n)
        return tuple(slice(lo[i], hi[i]) for i in range(3))

    def add(self, dist, sl, k, sub=False):
        cur = self.d[sl]
        if sub:
            self.d[sl] = -_smin(-cur, dist, k)
        else:
            self.d[sl] = _smin(cur, dist, k)

    def cone(self, a, b, ra, rb, k=0.02, sub=False):
        a, b = np.array(a, np.float32), np.array(b, np.float32)
        c = (a + b) / 2; r = np.linalg.norm(b - a) / 2 + max(ra, rb) + k * 2
        sl = self._box(c, r); P = self.P[sl]
        ba = b - a; t = np.clip(((P - a) @ ba) / (ba @ ba), 0, 1)
        q = P - (a + t[..., None] * ba)
        d = np.linalg.norm(q, axis=-1) - (ra + (rb - ra) * t)
        self.add(d, sl, k, sub)

    def ell(self, c, r, k=0.02, rot=(0, 0, 0), sub=False):
        c = np.array(c, np.float32); r = np.array(r, np.float32)
        sl = self._box(c, r.max() + k * 2); P = self.P[sl] - c
        if any(rot):
            P = P @ _rot(rot)
        k0 = np.linalg.norm(P / r, axis=-1); k1 = np.linalg.norm(P / (r * r), axis=-1)
        d = k0 * (k0 - 1) / np.maximum(k1, 1e-6)
        self.add(d, sl, k, sub)

    def mesh(self, name):
        from skimage import measure
        v, f, nrm, _ = measure.marching_cubes(self.d, 0.0, spacing=(self.res,) * 3)
        v = v + self.lo
        me = bpy.data.meshes.new(name)
        me.from_pydata(v.tolist(), [], f[:, ::-1].tolist())
        me.validate()
        ob = link(bpy.data.objects.new(name, me))
        for p in ob.data.polygons:
            p.use_smooth = True
        return ob


