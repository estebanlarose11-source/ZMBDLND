#!/usr/bin/env python3
"""Décalcomanies du complexe (projetées sur les murs et les sols) → godot/assets/decals/*.png (non versionné).

    python3 godot/tools/decals.py      # après tools/fetch.py (les coulures viennent d'ambientCG, CC0)

- coulures d'humidité et de rouille : ambientCG Leaking001/003/005/006 (couleur + opacité → RGBA) ;
- usure du sol : ambientCG AsphaltDamage001, bords adoucis ;
- fissures (avec leur relief), éclaboussures et traînées de sang, flaques, saleté, traces de suie : dessinées ici.
"""
import pathlib
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

ROOT = pathlib.Path(__file__).resolve().parent.parent
ACG = ROOT / 'assets' / 'ph' / 'acg'
OUT = ROOT / 'assets' / 'decals'
OUT.mkdir(parents=True, exist_ok=True)


def save(name, rgb, a):
    """rgb : H×W×3 (0-1), a : H×W (0-1)."""
    arr = np.dstack([np.clip(rgb, 0, 1), np.clip(a, 0, 1)])
    Image.fromarray((arr * 255 + 0.5).astype(np.uint8), 'RGBA').save(OUT / f'{name}.png', optimize=True)


def save_normal(name, h, k=6.0):
    gy, gx = np.gradient(h)
    n = np.dstack([-gx * k, gy * k, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    Image.fromarray(((n * 0.5 + 0.5) * 255).astype(np.uint8), 'RGB').save(OUT / f'{name}_nor.png', optimize=True)


def fbm(n, rng, octaves=5, base=4):
    out = np.zeros((n, n))
    amp = 1.0
    for o in range(octaves):
        s = base * 2 ** o
        g = rng.random((s + 1, s + 1))
        z = ndimage.zoom(g, n / s, order=3)[:n, :n]
        out += z * amp
        amp *= 0.5
    out -= out.min()
    return out / out.max()


def radial(n, cx=0.5, cy=0.5, sx=0.5, sy=0.5):
    y, x = np.mgrid[0:n, 0:n] / n
    return np.sqrt(((x - cx) / sx) ** 2 + ((y - cy) / sy) ** 2)


# ------------------------------------------------------------------ ambientCG
def from_acg(src, name, darken=1.0, size=None, edge=0):
    c = Image.open(ACG / f'{src}_Color.jpg').convert('RGB')
    o = Image.open(ACG / f'{src}_Opacity.jpg').convert('L')
    if size:
        c = c.resize(size, Image.LANCZOS)
        o = o.resize(size, Image.LANCZOS)
    rgb = np.asarray(c) / 255.0 * darken
    a = np.asarray(o) / 255.0
    if edge:
        h, w = a.shape
        y, x = np.mgrid[0:h, 0:w]
        d = np.minimum(np.minimum(x, w - 1 - x), np.minimum(y, h - 1 - y)) / edge
        a = a * np.clip(d, 0, 1) ** 1.5
    save(name, rgb, a)


# ------------------------------------------------------------------ fissures
def crack(name, seed, n=1024):
    rng = np.random.default_rng(seed)
    im = Image.new('L', (n, n), 0)
    dr = ImageDraw.Draw(im)

    def branch(x, y, ang, length, w, depth):
        pts = [(x, y)]
        for _ in range(int(length / 8)):
            ang += rng.normal(0, 0.35)
            x += np.cos(ang) * 8
            y += np.sin(ang) * 8
            pts.append((x, y))
            if depth < 3 and rng.random() < 0.035:
                branch(x, y, ang + rng.choice([-1, 1]) * rng.uniform(0.5, 1.1), length * rng.uniform(0.25, 0.5), w * 0.6, depth + 1)
        for i in range(len(pts) - 1):
            ww = max(1, int(w * (1 - i / len(pts)) + 0.5))
            dr.line([pts[i], pts[i + 1]], fill=255, width=ww)

    for _ in range(rng.integers(2, 4)):
        a0 = rng.uniform(0, 2 * np.pi)
        branch(n / 2 + rng.normal(0, 30), n / 2 + rng.normal(0, 30), a0, n * rng.uniform(0.3, 0.45), rng.uniform(5, 8), 0)
    line = np.asarray(im) / 255.0
    halo = ndimage.gaussian_filter(line, 9)
    a = np.clip(line * 0.95 + halo * 0.9, 0, 1)
    rgb = np.dstack([np.full((n, n), v) for v in (0.07, 0.065, 0.06)])
    rgb = rgb * (1 - line[..., None] * 0.6) + halo[..., None] * 0.02
    save(name, rgb, a)
    save_normal(name, -ndimage.gaussian_filter(line, 1.5), 14.0)


# ------------------------------------------------------------------ sang
BLOOD = np.array([0.20, 0.018, 0.014])
BLOOD_OLD = np.array([0.10, 0.035, 0.022])


def blob_mask(n, rng, cx, cy, r, rough=0.35):
    y, x = np.mgrid[0:n, 0:n]
    ang = np.arctan2(y - cy, x - cx)
    rad = np.hypot(x - cx, y - cy)
    k = np.zeros_like(ang)
    for f in range(2, 9):
        k += rng.normal(0, rough / f) * np.cos(f * ang + rng.uniform(0, 6.3))
    return np.clip((r * (1 + k) - rad) / 3.0, 0, 1)


def blood_wall(name, seed, n=1024):
    rng = np.random.default_rng(seed)
    a = np.zeros((n, n))
    cx, cy = n * 0.5, n * 0.38
    a = np.maximum(a, blob_mask(n, rng, cx, cy, n * rng.uniform(0.11, 0.16)))
    # gouttelettes projetées autour (dans une direction surtout)
    d0 = rng.uniform(0, 2 * np.pi)
    for _ in range(140):
        ang = d0 + rng.normal(0, 0.9)
        dist = n * rng.uniform(0.1, 0.42) * rng.uniform(0.5, 1.0)
        x = cx + np.cos(ang) * dist
        y = cy + np.sin(ang) * dist
        r = rng.uniform(2, 11) * (1.2 - dist / (n * 0.45))
        if r > 1:
            a = np.maximum(a, blob_mask(n, rng, x, y, r, 0.2) * rng.uniform(0.7, 1.0))
    # coulures vers le bas
    im = Image.fromarray((a * 255).astype(np.uint8))
    dr = ImageDraw.Draw(im)
    for _ in range(rng.integers(5, 10)):
        x = cx + rng.normal(0, n * 0.07)
        y0 = cy + rng.uniform(0, n * 0.1)
        L = rng.uniform(0.15, 0.55) * n
        w = rng.uniform(4, 11)
        pts = [(x + rng.normal(0, 1.5) * i * 0.05, y0 + L * i / 30) for i in range(31)]
        dr.line(pts, fill=230, width=int(w))
        ex, ey = pts[-1]
        dr.ellipse([ex - w * 0.8, ey - w * 0.5, ex + w * 0.8, ey + w * 1.2], fill=240)
    a = np.asarray(im) / 255.0
    a = ndimage.gaussian_filter(a, 1.2)
    t = fbm(n, rng)
    rgb = BLOOD[None, None, :] * (0.7 + 0.6 * t[..., None])
    rgb = rgb * (1 - 0.4 * radial(n, 0.5, 0.38, 0.6, 0.6)[..., None].clip(0, 1)) + BLOOD_OLD * 0.2
    save(name, rgb, a * 0.95)


def blood_floor(name, seed, n=1024, drag=False):
    rng = np.random.default_rng(seed)
    t = fbm(n, rng, 6, 3)
    a = np.clip((1.0 - radial(n, 0.5, 0.5, 0.36, 0.3)) * 1.6 + (t - 0.5) * 1.4, 0, 1)
    a = (a > 0.45) * 1.0
    a = ndimage.gaussian_filter(a, 2.0)
    if drag:   # traînée : quelqu'un a été tiré sur le sol
        im = Image.fromarray((a * 255).astype(np.uint8))
        dr = ImageDraw.Draw(im)
        for k in range(60):
            p = k / 60
            x = n * (0.5 + 0.4 * p)
            y = n * (0.5 + 0.06 * np.sin(p * 5) + rng.normal(0, 0.004))
            w = n * 0.07 * (1 - p * 0.6)
            dr.ellipse([x - w, y - w * 0.45, x + w, y + w * 0.45], fill=int(200 * (1 - p) + 30))
        a = np.maximum(a, ndimage.gaussian_filter(np.asarray(im) / 255.0, 3) * (0.35 + 0.65 * fbm(n, rng, 4, 16)))
    for _ in range(60):
        ang = rng.uniform(0, 6.3)
        dist = n * rng.uniform(0.25, 0.46)
        r = rng.uniform(2, 9)
        a = np.maximum(a, blob_mask(n, rng, n / 2 + np.cos(ang) * dist, n / 2 + np.sin(ang) * dist, r, 0.2))
    rgb = BLOOD[None, None, :] * (0.55 + 0.7 * t[..., None])
    edge = np.clip(ndimage.gaussian_filter(a, 6) - a, 0, 1)
    rgb = rgb * (1 - edge[..., None] * 2)
    save(name, rgb, a * 0.97)


# ------------------------------------------------------------------ saleté, suie
def dirt(name, seed, n=512, col=(0.12, 0.10, 0.08), k=0.6):
    rng = np.random.default_rng(seed)
    t = fbm(n, rng, 6, 3)
    fall = np.clip(1.0 - radial(n), 0, 1) ** 0.8
    a = np.clip((t - 0.35) * 2.0, 0, 1) * fall * k
    rgb = np.dstack([np.full((n, n), c) for c in col]) * (0.7 + 0.6 * t[..., None])
    save(name, rgb, a)

# ------------------------------------------------------------------ sac de ciment d'époque (le modèle Poly Haven a un emballage moderne en anglais)
def sac_ciment():
    """Papier kraft taché, « CIMENT PORTLAND ARTIFICIEL · 50 KG » au pochoir, aux places du texte d'origine (même dépliage)."""
    from PIL import Image, ImageDraw, ImageFont, ImageFilter
    src = ROOT / 'assets/ph/models/cement_bag/textures/cement_bag_diff_1k.jpg'
    if not src.exists():
        return
    o = np.asarray(Image.open(src).convert('L'), dtype=np.float32) / 255.0
    n = o.shape[0]
    rng = np.random.default_rng(77)
    # plis et ombres du sac : la luminosité d'origine très floutée
    folds = np.asarray(Image.fromarray((o * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(18)), dtype=np.float32) / 255.0
    folds = 0.82 + 0.35 * (folds - folds.mean())
    t = fbm(n, rng, 6, 4)
    kraft = np.array([0.60, 0.47, 0.31])
    rgb = kraft[None, None, :] * (0.86 + 0.22 * t[..., None]) * folds[..., None]
    # taches de ciment gris et d'humidité
    st = np.clip((fbm(n, rng, 5, 3) - 0.62) * 3.0, 0, 1)[..., None]
    rgb = rgb * (1 - st * 0.5) + np.array([0.55, 0.54, 0.5]) * st * 0.5
    img = Image.fromarray((np.clip(rgb, 0, 1) * 255).astype(np.uint8))
    ink = (34, 30, 26)
    fb = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', 84)
    fm = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', 54)
    fs = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf', 28)
    def stamp(box, lines, rot):
        w, h = box[2] - box[0], box[3] - box[1]
        L = Image.new('L', (h, w) if rot else (w, h), 0)
        d = ImageDraw.Draw(L)
        y = 6
        for txt, f, sx in lines:
            tw = d.textlength(txt, font=f)
            tmp = Image.new('L', (int(tw) + 4, int(f.size * 1.25)), 0)
            ImageDraw.Draw(tmp).text((2, 0), txt, font=f, fill=255)
            tmp = tmp.resize((max(1, int(tmp.width * sx)), tmp.height))
            if tmp.width > L.width - 30:
                tmp = tmp.resize((L.width - 30, tmp.height))
            L.paste(tmp, ((L.width - tmp.width) // 2, y))
            y += tmp.height + 6
        if rot:
            L = L.rotate(90, expand=True)
        # encre de pochoir un peu usée
        a = np.asarray(L, dtype=np.float32) / 255.0
        wear = np.clip((fbm(a.shape[0], rng, 5, 5)[:, :a.shape[1]] if a.shape[0] >= a.shape[1] else fbm(a.shape[1], rng, 5, 5)[:a.shape[0], :]) * 1.6 - 0.25, 0, 1)
        a = a * (0.55 + 0.45 * wear)
        layer = Image.new('RGB', L.size, ink)
        img.paste(layer, (box[0], box[1]), Image.fromarray((a * 255 * 0.9).astype(np.uint8)))
    big = [('CIMENT', fb, 0.9), ('PORTLAND ARTIFICIEL', fs, 1.0), ('50 KG', fm, 0.85)]
    stamp((70, 150, 350, 560), big, True)            # face avant (texte d'origine couché)
    stamp((700, 420, 1000, 980), big, True)          # face arrière
    stamp((320, 600, 600, 990), [('CIMENT', fb, 0.9), ('50 KG', fm, 0.85)], True)
    img = img.filter(ImageFilter.GaussianBlur(0.6))
    img.save(OUT / 'sac_ciment.png')


def main():
    from_acg('Leaking001', 'leak_0', 0.8)
    from_acg('Leaking003', 'leak_1', 0.8)
    from_acg('Leaking005', 'leak_2', 0.85)
    from_acg('Leaking006', 'rust_drip', 0.9)
    from_acg('AsphaltDamage001', 'floor_patch', 0.55, (512, 512), 90)
    for i in range(3):
        crack(f'crack_{i}', 11 + i)
        blood_wall(f'blood_wall_{i}', 21 + i)
    blood_floor('blood_floor_0', 31)
    blood_floor('blood_floor_1', 32)
    blood_floor('blood_drag', 33, drag=True)
    dirt('dirt_0', 41)
    dirt('dirt_1', 42)
    dirt('soot_0', 43, 1024, (0.03, 0.028, 0.025), 0.85)
    sac_ciment()
    print(len(list(OUT.glob('*.png'))), 'images dans', OUT)


if __name__ == '__main__':
    import sys
    if sys.argv[1:] == ['sac']:
        sac_ciment()
    else:
        main()
