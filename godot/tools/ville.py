#!/usr/bin/env python3
"""Acte 2 : la ville. Calcule la grille de la ville (1 case = 1 m) à partir du modèle du propriétaire.

    python3 godot/tools/ville.py        → godot/data/ville.json (+ godot/tools/ville-grille.png pour vérifier)

Le modèle (assets/ville/ville.glb, « Low Poly City v2 » de Riyan, CC BY 4.0) est un quartier de maisons de 17 × 17
unités. Dans le jeu : 1 unité = S mètres, posé avec son centre en (OXC, OZC), et les hauteurs « tassées » en bas
(trottoirs, pelouses) pour que le sol reste presque plat (même calcul que le shader city.gdshader : ville_y()).
Pour chaque case : la hauteur de ce qui la couvre (0 = on y marche, sinon maison, clôture, muret…), en décimètres.
"""
import base64
import json
import pathlib
import sys

import numpy as np
import trimesh

ROOT = pathlib.Path(__file__).resolve().parent.parent
S = 20.0
OXC, OZC = 29.0, 85.0
CLIP_Z = 17                      # mur de soutènement du complexe : rien de la ville au sud
X0, X1 = -76, 132                # zone de la grille (cases)
Z0, Z1 = CLIP_Z, 192
LOW, K, SHIFT = 0.06, 0.13, 0.06 - 0.06 * 0.13


def ville_y(y):
    return np.where(y < LOW, y * K, y - SHIFT)


def main():
    sc = trimesh.load(ROOT / 'assets' / 'ville' / 'ville.glb')
    m = sc.to_geometry() if hasattr(sc, 'to_geometry') else sc.dump(concatenate=True)
    V = np.array(m.vertices, dtype=np.float64)
    V[:, 1] = ville_y(V[:, 1]) * S
    V[:, 0] = OXC + V[:, 0] * S
    V[:, 2] = OZC + V[:, 2] * S
    F = np.array(m.faces)
    res = 4                                   # 4 × 4 échantillons par case
    nx, nz = (X1 - X0) * res, (Z1 - Z0) * res
    H = np.full((nz, nx), -1.0)
    for a, b, c in V[F]:
        L = max(np.linalg.norm(b - a), np.linalg.norm(c - a), np.linalg.norm(c - b))
        n = max(2, int(L * res * 2) + 2)
        u, w = np.meshgrid(np.linspace(0, 1, n), np.linspace(0, 1, n))
        k = (u + w) <= 1.0
        u, w = u[k], w[k]
        p = a + np.outer(u, b - a) + np.outer(w, c - a)
        i = np.floor((p[:, 0] - X0) * res).astype(int)
        j = np.floor((p[:, 2] - Z0) * res).astype(int)
        ok = (i >= 0) & (i < nx) & (j >= 0) & (j < nz)
        np.maximum.at(H, (j[ok], i[ok]), p[ok, 1])
    H = np.maximum(H, 0.0)
    # une case est bloquée si au moins 6 échantillons sur 16 dépassent 0,3 m ; sa hauteur = la médiane de ceux-là
    sub = H.reshape(Z1 - Z0, res, X1 - X0, res).transpose(0, 2, 1, 3).reshape(Z1 - Z0, X1 - X0, res * res)
    high = sub > 0.3
    cnt = high.sum(axis=2)
    hmed = np.where(high, sub, np.nan)
    with np.errstate(all='ignore'):
        hv = np.nanmedian(hmed, axis=2)
    cell = np.where(cnt >= 6, np.nan_to_num(hv), 0.0)
    dm = np.clip(np.round(cell * 10), 0, 255).astype(np.uint8)
    out = {'x0': X0, 'z0': Z0, 'nx': X1 - X0, 'nz': Z1 - Z0, 'S': S, 'ox': OXC, 'oz': OZC,
           'h': base64.b64encode(dm.tobytes()).decode()}
    (ROOT / 'data' / 'ville.json').write_text(json.dumps(out))
    blocked = (dm > 3).sum()
    print('ville.json', dm.shape, 'cases bloquées', blocked, 'hauteur max', dm.max() / 10)
    if '--png' in sys.argv or True:
        from PIL import Image
        img = np.stack([dm, dm, dm], -1).astype(np.float32)
        img = np.where(dm[..., None] > 3, np.clip(80 + img * 2, 0, 255), 30)
        im = Image.fromarray(img.astype(np.uint8)).resize(((X1 - X0) * 3, (Z1 - Z0) * 3), Image.NEAREST)
        im.save(ROOT / 'tools' / 'ville-grille.png')


if __name__ == '__main__':
    main()
