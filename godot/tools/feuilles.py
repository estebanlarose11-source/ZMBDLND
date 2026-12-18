"""Étape 24 : atlas de feuilles mortes que le vent pousse dans les rues (assets/vivant/feuilles.png, 2 × 2).

Pris des vraies photos de feuilles de lierre d'ambientCG (LeafSet017, CC0, déjà dans assets/ph/acg) : on découpe
quatre feuilles, puis on les passe en couleurs d'octobre (brun, ocre, roux) en gardant le détail des nervures."""
import os
import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.join(os.path.dirname(__file__), '..')
SRC = os.path.join(ROOT, 'assets/ph/acg/LeafSet017_')
OUT = os.path.join(ROOT, 'assets/vivant/feuilles.png')
TEINTES = [(0.40, 0.26, 0.13), (0.50, 0.38, 0.18), (0.33, 0.21, 0.11), (0.45, 0.29, 0.14)]   # brun, ocre, terre, roux

col = np.asarray(Image.open(SRC + 'Color.jpg').convert('RGB')).astype(np.float32) / 255
opa = np.asarray(Image.open(SRC + 'Opacity.jpg').convert('L')).astype(np.float32) / 255
lab, n = ndimage.label(opa > 0.5)
boxes = sorted(ndimage.find_objects(lab), key=lambda s: -(s[0].stop - s[0].start) * (s[1].stop - s[1].start))[:6]
pick = [boxes[i] for i in (0, 3, 1, 5)]
rng = np.random.default_rng(24)
atlas = np.zeros((512, 512, 4), np.float32)
for k, (sy, sx) in enumerate(pick):
    c = col[sy, sx]
    a = opa[sy, sx]
    lum = c.mean(axis=2, keepdims=True)
    lum = (lum - lum.mean()) / (lum.std() + 1e-4)                              # le détail : nervures, taches
    t = np.array(TEINTES[k])
    rgb = t * (1.0 + 0.15 * lum)
    # taches sombres de pourriture, bords plus secs
    h, w = a.shape
    yy, xx = np.mgrid[0:h, 0:w]
    sp = ndimage.gaussian_filter(rng.random((h, w)), 9)
    sp = (sp - sp.min()) / (sp.max() - sp.min() + 1e-6)
    rgb *= (1.0 - 0.35 * np.clip((sp - 0.62) * 4, 0, 1))[..., None]
    edge = ndimage.distance_transform_edt(a > 0.5)
    rgb *= (0.8 + 0.2 * np.clip(edge / 14, 0, 1))[..., None]
    im = Image.fromarray((np.dstack([np.clip(rgb, 0, 1), a]) * 255).astype(np.uint8), 'RGBA')
    s = 240 / max(h, w)
    im = im.resize((max(1, int(w * s)), max(1, int(h * s))), Image.LANCZOS)
    tile = Image.new('RGBA', (256, 256), (0, 0, 0, 0))
    tile.paste(im, ((256 - im.width) // 2, (256 - im.height) // 2))
    arr = np.asarray(tile).astype(np.float32) / 255
    # couleur étendue sous les bords transparents (pas de liseré clair au filtrage)
    m = arr[..., 3] > 0.5
    idx = ndimage.distance_transform_edt(~m, return_distances=False, return_indices=True)
    arr[..., :3] = arr[..., :3][idx[0], idx[1]]
    atlas[(k // 2) * 256:(k // 2 + 1) * 256, (k % 2) * 256:(k % 2 + 1) * 256] = arr
os.makedirs(os.path.dirname(OUT), exist_ok=True)
Image.fromarray((atlas * 255).astype(np.uint8), 'RGBA').save(OUT)
print('feuilles', OUT)
