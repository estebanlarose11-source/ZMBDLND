# La brute (écorché rouge vif sur Sketchfab) : peau de cadavre gris-vert cireux, ecchymoses dans les creux,
# le sang gardé là où le rouge est très saturé et sombre.  python3 peau.py <baseColor.webp>  (réécrit le fichier)
# python3 peau.py <diffuse.webp> vert : le policier (peau vert vif de dessin animé) → même peau de cadavre, seulement
# là où le vert domine (uniforme, cheveux, veines rouges inchangés).
import sys
import numpy as np
from PIL import Image
p = sys.argv[1]
a = np.asarray(Image.open(p).convert("RGB")).astype(np.float32) / 255
if len(sys.argv) > 2 and sys.argv[2] == "vert":
    from PIL import ImageFilter
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    # zone de peau : là où le vert domine, élargie (pour prendre les veines dedans), bords adoucis
    rel = (g - np.maximum(r, b)) / (g + 0.06)                      # vert même sombre (lèvres, orbites)
    zone = Image.fromarray((np.clip((rel - 0.12) * 4, 0, 1) * 255).astype(np.uint8))
    zone = zone.filter(ImageFilter.MaxFilter(13)).filter(ImageFilter.GaussianBlur(4))
    zone = (np.asarray(zone).astype(np.float32) / 255)[..., None]
    L = (0.3 * r + 0.59 * g + 0.11 * b)
    t = np.clip((L - 0.2) / 0.45, 0, 1)[..., None]
    lo, hi = np.array([0.24, 0.22, 0.21]), np.array([0.66, 0.63, 0.57])
    skin = lo + (hi - lo) * t
    red = np.clip((r - g) * 2.5, 0, 1)[..., None]                 # veines et plaies : rouge sombre
    blood = np.stack([0.25 + 0.35 * r, 0.05 + 0.1 * g, 0.04 + 0 * b], -1)
    skin = skin * (1 - red) + blood * red
    out = a * (1 - zone) + skin * zone
    Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8)).save(p, quality=90)
    sys.exit(0)
r, g, b = a[..., 0], a[..., 1], a[..., 2]
L = 0.3 * r + 0.59 * g + 0.11 * b
mx = a.max(-1); mn = a.min(-1); sat = (mx - mn) / (mx + 1e-4)
skin_hi = np.array([0.62, 0.60, 0.52]); skin_lo = np.array([0.20, 0.19, 0.17])
t = np.clip((L - 0.15) / 0.6, 0, 1)[..., None]
skin = skin_lo + (skin_hi - skin_lo) * t
blood = (np.clip((sat - 0.72) * 4, 0, 1) * np.clip((0.55 - L) * 3, 0, 1))[..., None]
bl = np.stack([0.30 * (0.6 + L), 0.04 + 0 * L, 0.03 + 0 * L], -1)
out = skin * (1 - blood * 0.85) + bl * blood * 0.85
bruise = np.clip((0.35 - L) * 2.5, 0, 1)[..., None] * (1 - blood)
out = out * (1 - 0.35 * bruise) + np.array([0.18, 0.15, 0.2]) * 0.35 * bruise
Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8)).save(p, quality=90)
