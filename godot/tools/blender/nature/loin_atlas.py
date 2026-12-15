# Assemble les images de loin.py en un atlas (une colonne de 832 × 1024 par sapin) : assets/nature/loin_col.webp (couleur sRGB +
# transparence) et loin_nor.webp (relief, x droite, y haut, z vers nous). Lancer avec le Python de Blender (lit l'EXR).
#   bl/bin/python tools/blender/nature/loin_atlas.py -- <dossier de travail> <assets/nature> sapin sapin2 pin
import bpy, sys, os
import numpy as np
a = sys.argv[sys.argv.index("--") + 1:]
WORK, OUT, NAMES = a[0], a[1], a[2:]

def exr(p):
    im = bpy.data.images.load(p)
    w, h = im.size
    return np.array(im.pixels[:], dtype=np.float32).reshape(h, w, 4)[::-1]   # ligne 0 = haut

def dilate(rgb, alpha, it=24):
    """Couleur poussée dans les trous (pas de liseré sombre quand l'image rapetisse)."""
    m = (alpha > 0.5).astype(np.float32)
    c = rgb * m[..., None]
    for _ in range(it):
        acc = np.zeros_like(c); n = np.zeros_like(m)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            acc += np.roll(c, (dy, dx), (0, 1)); n += np.roll(m, (dy, dx), (0, 1))
        grow = (m == 0) & (n > 0)
        c[grow] = acc[grow] / n[grow][:, None]
        m = np.maximum(m, grow.astype(np.float32))
    return c

cols, nors = [], []
for n in NAMES:
    c = exr(os.path.join(WORK, n + "_col.exr")); nn = exr(os.path.join(WORK, n + "_nor.exr"))
    al = np.clip(c[..., 3], 0, 1)
    rgb = np.where(al[..., None] > 1e-3, c[..., :3] / np.maximum(al[..., None], 1e-3), 0)   # couleur non prémultipliée
    srgb = np.where(rgb <= 0.0031308, rgb * 12.92, 1.055 * np.power(np.clip(rgb, 0, None), 1 / 2.4) - 0.055)
    srgb = dilate(np.clip(srgb, 0, 1), al)
    nv = np.where(al[..., None] > 1e-3, nn[..., :3] / np.maximum(al[..., None], 1e-3), np.array([0, 0, 1.0]))
    nv = nv / np.maximum(np.linalg.norm(nv, axis=-1, keepdims=True), 1e-4)
    nv = dilate(nv * 0.5 + 0.5, al)
    cols.append(np.dstack([srgb, al])); nors.append(nv)
col = (np.concatenate(cols, 1) * 255 + 0.5).clip(0, 255).astype(np.uint8)
nor = (np.concatenate(nors, 1) * 255 + 0.5).clip(0, 255).astype(np.uint8)
np.save(os.path.join(WORK, "atlas_col.npy"), col)
np.save(os.path.join(WORK, "atlas_nor.npy"), nor)
print("ATLAS", col.shape)
