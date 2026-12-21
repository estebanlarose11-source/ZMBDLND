"""Les quartiers autour du bourg (résidences, centre-ville, gare, industrie, bois, camp militaire, mini-golf, bijouterie).

Ils n'étaient que des cubes unis posés par le C++ (AZQuartiers). Ici ils deviennent de vrais bâtiments, écrits comme des
morceaux de la carte : Import/Carte/morceaux/quartiers_*.glb, meubles et voitures dans « poses », herbes dans « multiples ».
Le plan (positions, portes, points de fouille, pistes du golf) reste celui de Extension/construire.py : rien à refaire en C++.

    python3 unreal/Outils/construire_quartiers.py         (Python 3 + numpy ; refait tout, sans doublon)
"""
import collections
import json
import math
import os
import random
import sys

import numpy as np

ICI = os.path.dirname(os.path.abspath(__file__))
RACINE = os.path.dirname(os.path.dirname(ICI))
sys.path[:0] = [ICI, os.path.join(RACINE, "Extension")]
import construire as plan  # noqa: E402
from enseignes_ville import CASES  # noqa: E402
from reparer_carte import CARTE, ecrire, lire, texte_layout  # noqa: E402

G = "Quartiers"
CASE = 64.0
# répétitions de texture par mètre (relevées sur la carte d'origine, avant le facteur « ech » de la matière)
DENS = {"maison_brique": .714, "maison_enduit": 1, "maison_enduit_jaune": .5, "maison_enduit_use": .556, "maison_tuiles": .4, "maison_ardoise": .333,
        "maison_bardage": .5, "maison_planches": .625, "ville_beton": .185, "batiments_ceiling": .336, "batiments_roof": .252, "batiments_super_floor": .294,
        "batiments_ecole_floor": .378, "batiments_plank_in": .5, "batiments_police_floor": .336, "coque_wall": .4, "coque_wall_raw": .5, "kit_rideau": .176,
        "coque_wall_block": .5, "batiments_ecole_in": .5, "batiments_super_in": .5, "coque_f_hangar": .5, "coque_f_gal": .222, "batiments_toile": 1.5,
        "batiments_rideau": 1.5, "batiments_drap": 1.5, "coque_s_quai": .333, "coque_s_gravel": .667, "souterrain_sleeper": 1, "quartier_gazon": .5,
        "quartier_herbe": 1 / 2., "quartier_sousbois": 1 / 3., "quartier_asphalte": 1 / 3., "quartier_paves": 1 / 1.8, "quartier_terre": 1 / 2.5,
        "batiments_matelas": 1.5, "batiments_siege": 2, "maison_rouleau": .667, "rue_bordure": .436, "quartier_vitre": .5}
for _c in ("kaki", "rouge", "bleu", "creme", "grise", "vert"):
    DENS["quartier_tole_" + _c] = .5
SOMMETS = {"quartier_herbe", "quartier_sousbois", "quartier_asphalte", "quartier_paves", "quartier_terre"}
FENETRE = "anon_0de8b621"
MASSIF = {"beton": "ville_beton", "brique": "maison_brique"}


def bruit(x, z, pas):
    """Bruit lisse 0..1, fonction de la seule position : deux dalles voisines ont la même nuance au bord."""
    def h(i, j):
        n = np.sin(i * 127.1 + j * 311.7) * 43758.5453
        return n - np.floor(n)
    x, z = np.asarray(x, float) / pas, np.asarray(z, float) / pas
    i, j = np.floor(x), np.floor(z)
    a, b = x - i, z - j
    a, b = a * a * (3 - 2 * a), b * b * (3 - 2 * b)
    return (h(i, j) * (1 - a) + h(i + 1, j) * a) * (1 - b) + (h(i, j + 1) * (1 - a) + h(i + 1, j + 1) * a) * b


class Chantier:
    """Faces rangées par matière et par case de 64 m, dans un repère local (cx, cz, angle)."""

    def __init__(self):
        self.faces = collections.defaultdict(lambda: collections.defaultdict(list))
        self.poses, self.lumieres = [], []
        self.place(0, 0)

    def place(self, x, z, yaw=0.0, y=0.0, lot=None):
        self.o, self.c, self.s, self.lot = np.array([x, y, z]), math.cos(math.radians(yaw)), math.sin(math.radians(yaw)), lot
        self.yaw = yaw

    def monde(self, p):
        p = np.asarray(p, float).reshape(-1, 3)
        return np.stack([p[:, 0] * self.c + p[:, 2] * self.s, p[:, 1], -p[:, 0] * self.s + p[:, 2] * self.c], 1) + self.o

    def face(self, mat, pts, vers, uv=None, nuance=None, lisse=None):
        """Quadrilatère (ou triangle) tourné vers « vers » (repère local)."""
        p = np.asarray(pts, float)
        n = np.cross(p[1] - p[0], p[2] - p[0])
        if np.dot(n, vers) < 0:
            p = p[::-1]
            uv = None if uv is None else np.asarray(uv)[::-1]
            lisse = None if lisse is None else np.asarray(lisse)[::-1]
            n = -n
        n = n / max(np.linalg.norm(n), 1e-12)
        if uv is None:
            k = DENS.get(mat, 1.0)
            a = np.abs(n)
            uv = (p[:, [0, 2]] if a[1] >= max(a[0], a[2]) else np.stack([p[:, 2] if a[0] > a[2] else p[:, 0], -p[:, 1]], 1)) * k
            if mat in SOMMETS:
                uv = self.monde(p)[:, [0, 2]] * k
        q = self.monde(p)
        o, self.o = self.o, np.zeros(3)
        nn = self.monde(n if lisse is None else lisse)
        self.o = o
        nn = np.repeat(nn, len(p), 0) if len(nn) == 1 else nn
        lot = self.lot or (int(math.floor(q[:, 0].mean() / CASE)), int(math.floor(q[:, 2].mean() / CASE)))
        self.faces[lot][mat].append((q, nn, np.asarray(uv, float), None if mat not in SOMMETS else
                                     np.full(len(p), 1.0) if nuance is None else np.broadcast_to(nuance, len(p))))

    def bloc(self, mat, x, y, z, w, h, d, sans="", yaw=0.0):
        """Boîte posée : (x, z) au centre, y en bas. sans : faces omises parmi « haut bas x- x+ z- z+ »."""
        X, Y, Z = w / 2, h, d / 2
        c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))

        def P(a, b, e):
            return (x + a * c + e * s, y + b, z - a * s + e * c)
        for nom, f, n in (("haut", [(-X, Y, -Z), (X, Y, -Z), (X, Y, Z), (-X, Y, Z)], (0, 1, 0)), ("bas", [(-X, 0, -Z), (X, 0, -Z), (X, 0, Z), (-X, 0, Z)], (0, -1, 0)),
                          ("x-", [(-X, 0, -Z), (-X, 0, Z), (-X, Y, Z), (-X, Y, -Z)], (-c, 0, s)), ("x+", [(X, 0, -Z), (X, 0, Z), (X, Y, Z), (X, Y, -Z)], (c, 0, -s)),
                          ("z-", [(-X, 0, -Z), (X, 0, -Z), (X, Y, -Z), (-X, Y, -Z)], (-s, 0, -c)), ("z+", [(-X, 0, Z), (X, 0, Z), (X, Y, Z), (-X, Y, Z)], (s, 0, c))):
            if nom not in sans.split():
                self.face(mat, [P(*q) for q in f], n)

    def cylindre(self, mat, a, b, r, n=8, r2=None, bouts=True):
        a, b = np.array(a, float), np.array(b, float)
        d = (b - a) / np.linalg.norm(b - a)
        u = np.cross(d, [0, 1, 0] if abs(d[1]) < .9 else [1, 0, 0])
        u /= np.linalg.norm(u)
        v = np.cross(d, u)
        r2 = r if r2 is None else r2
        L, k = np.linalg.norm(b - a), DENS.get(mat, 1.0)
        dirs = [u * math.cos(t) + v * math.sin(t) for t in np.linspace(0, 2 * math.pi, n + 1)]
        for i in range(n):
            e, f = dirs[i], dirs[i + 1]
            t0, t1 = i / n * 2 * math.pi * r * k, (i + 1) / n * 2 * math.pi * r * k
            self.face(mat, [a + e * r, a + f * r, b + f * r2, b + e * r2], e + f, [(t0, 0), (t1, 0), (t1, L * k), (t0, L * k)], lisse=[e, f, f, e])
            if bouts:
                self.face(mat, [a, a + e * r, a + f * r], -d)
                if r2 > 0:
                    self.face(mat, [b, b + e * r2, b + f * r2], d)

    def panneau(self, texte, x, y, z, w, h, vers=(0, 0, -1), ep=.07, cadre="complexe_dark"):
        """Enseigne plate (x, y, z = centre) tournée vers ±X ou ±Z."""
        n = np.array(vers, float)
        t = np.cross([0, 1, 0], n)
        i = [c[0] for c in CASES].index(texte)
        u, v, e = i % 4 / 4, i // 4 / 16, .0015
        m = np.array([x, y, z], float)
        f = m + n * ep / 2
        U, V = t * w / 2, np.array([0, h / 2, 0])
        self.face("quartier_enseignes", [f - U + V, f + U + V, f + U - V, f - U - V], n,
                  [(u + e, v + e), (u + .25 - e, v + e), (u + .25 - e, v + .0625 - e), (u + e, v + .0625 - e)])
        if abs(n[2]) > .5:
            self.bloc(cadre, x, y - h / 2 - .02, z, w + .04, h + .04, ep - .01, sans="z+" if n[2] > 0 else "z-")
            self.bloc(cadre, x, y - h / 2 - .04, z + n[2] * ep / 2, w + .08, .04, .04)
            self.bloc(cadre, x, y + h / 2, z + n[2] * ep / 2, w + .08, .04, .04)
        else:
            self.bloc(cadre, x, y - h / 2 - .02, z, ep - .01, h + .04, w + .04)

    def objet(self, ident, x, y, z, yaw=0.0, e=1.0):
        """Modèle existant de la carte, (x, z) au centre de sa base."""
        (a, b) = GABARITS[ident]
        m = [(a[0] + b[0]) / 2, a[1], (a[2] + b[2]) / 2]
        t = math.radians(yaw + self.yaw)
        c, s = math.cos(t) * e, math.sin(t) * e
        o = self.monde([(x, y, z)])[0] - np.array([m[0] * c + m[2] * s, m[1] * e, -m[0] * s + m[2] * c])
        self.poses.append({"groupe": G, "id": ident, "t": [round(float(k), 5) for k in (c, 0, -s, 0, e, 0, s, 0, c, *o)]})

    def lampe(self, x, y, z, couleur, energie, portee):
        o = self.monde([(x, y, z)])[0]
        self.lumieres.append({"couleur": couleur, "energie": energie, "groupe": G, "nom": "Quartiers_%03d" % len(self.lumieres), "ombres": False,
                              "portee": portee, "t": [1., 0., 0., 0., 1., 0., 0., 0., 1.] + [round(float(k), 4) for k in o], "type": "omni"})


C = Chantier()
GABARITS = {}


# ============================================================================================= éléments de bâtiment
class Mur:
    """Mur droit de a vers b (repère local), percé d'ouvertures (u0, u1, v0, v1). Face extérieure du côté « dehors »."""

    def __init__(self, a, b, h, ep, ext, inte, dehors, trous=(), y=0.0, bas=None):
        self.a, d = np.array([a[0], y, a[1]], float), np.array([b[0] - a[0], 0, b[1] - a[1]], float)
        self.L = np.linalg.norm(d)
        self.d, self.n, self.ep, self.h = d / self.L, np.array(dehors, float), ep, h
        us = sorted({0, self.L, *[u for t in trous for u in t[:2]]})
        vs = sorted({0, h, *[v for t in trous for v in t[2:4]], *([bas[1]] if bas else [])})
        for i in range(len(us) - 1):
            for j in range(len(vs) - 1):
                u, v = (us[i] + us[i + 1]) / 2, (vs[j] + vs[j + 1]) / 2
                if any(t[0] < u < t[1] and t[2] < v < t[3] for t in trous):
                    continue
                q = [(us[i], vs[j]), (us[i + 1], vs[j]), (us[i + 1], vs[j + 1]), (us[i], vs[j + 1])]
                C.face(bas[0] if bas and v < bas[1] else ext, [self.p(*k, ep / 2) for k in q], self.n)
                if inte:
                    C.face(inte, [self.p(*k, -ep / 2) for k in q], -self.n)
        C.face(ext, [self.p(0, h, ep / 2), self.p(self.L, h, ep / 2), self.p(self.L, h, -ep / 2), self.p(0, h, -ep / 2)], (0, 1, 0))
        for u, s in ((0, -1), (self.L, 1)):
            C.face(ext, [self.p(u, 0, ep / 2), self.p(u, 0, -ep / 2), self.p(u, h, -ep / 2), self.p(u, h, ep / 2)], self.d * s)
        for u0, u1, v0, v1 in [t[:4] for t in trous]:                                      # tableaux
            for (a1, b1, a2, b2, n) in ((u0, v0, u0, v1, self.d), (u1, v0, u1, v1, -self.d), (u0, v1, u1, v1, (0, -1, 0)), (u0, v0, u1, v0, (0, 1, 0))):
                if b2 > 0:
                    C.face(ext, [self.p(a1, b1, ep / 2), self.p(a2, b2, ep / 2), self.p(a2, b2, -ep / 2), self.p(a1, b1, -ep / 2)], n)

    def p(self, u, v, w=0.0):
        return self.a + self.d * u + np.array([0, v, 0]) + self.n * w

    def barre(self, mat, u0, u1, v0, v1, w0, w1):
        """Pièce droite dans le repère du mur."""
        m = self.p((u0 + u1) / 2, v0, (w0 + w1) / 2)
        a, b = (u1 - u0), (w1 - w0)
        C.bloc(mat, m[0], m[1], m[2], a if abs(self.d[0]) > .5 else b, v1 - v0, b if abs(self.d[0]) > .5 else a)

    def vitrage(self, u0, u1, v0, v1, w=0.0):
        for s in (1,):
            C.face("quartier_vitre", [self.p(u0, v0, w), self.p(u1, v0, w), self.p(u1, v1, w), self.p(u0, v1, w)], self.n * s)

    def fenetre(self, t, bois="quartier_bois_blanc", etat="verre", carreaux=2, appui="rue_bordure", volets=None):
        u0, u1, v0, v1 = t[:4]
        e = .055
        for a, b, c_, d in ((u0, u1, v0, v0 + e), (u0, u1, v1 - e, v1), (u0, u0 + e, v0, v1), (u1 - e, u1, v0, v1)):
            self.barre(bois, a, b, c_, d, -.04, .04)
        for i in range(1, carreaux):
            u = u0 + (u1 - u0) * i / carreaux
            self.barre(bois, u - .03, u + .03, v0, v1, -.035, .035)
        if v1 - v0 > 1.1 and carreaux < 4:
            self.barre(bois, u0, u1, v0 + (v1 - v0) * .68, v0 + (v1 - v0) * .68 + .04, -.03, .03)
        if appui:
            self.barre(appui, u0 - .08, u1 + .08, v0 - .07, v0, self.ep / 2 - .05, self.ep / 2 + .09)
        if etat == "verre":
            self.vitrage(u0 + e, u1 - e, v0 + e, v1 - e)
        elif etat == "planches":
            for i in range(3):
                y = v0 + (v1 - v0) * (.12 + .3 * i)
                self.barre("maison_planches", u0 - .12, u1 + .1, y, y + .17, self.ep / 2, self.ep / 2 + .035)
        if volets:
            l = min(.62, (u1 - u0) / 2)
            for a in (u0 - l - .02, u1 + .02):
                self.barre(volets, a, a + l, v0, v1, self.ep / 2, self.ep / 2 + .04)

    def porte(self, u0, u1, h, vantail="quartier_bois_brun", cadre="quartier_bois_blanc", ouverte=True):
        """Double porte rabattue à plat contre le mur intérieur : le passage de 2,8 m reste libre."""
        self.barre(cadre, u0 - .1, u0 + .02, 0, h + .1, self.ep / 2 - .02, self.ep / 2 + .04)
        self.barre(cadre, u1 - .02, u1 + .1, 0, h + .1, self.ep / 2 - .02, self.ep / 2 + .04)
        self.barre(cadre, u0 - .1, u1 + .1, h, h + .12, self.ep / 2 - .02, self.ep / 2 + .05)
        if ouverte:
            l = (u1 - u0) / 2 - .02
            for a in (u0 - l - .04, u1 + .04):
                w = -self.ep / 2
                self.barre(vantail, a, a + l, .03, h - .04, w - .06, w - .015)
                self.barre(vantail, a + .14, a + l - .14, .2, 1.0, w - .075, w - .06)
                self.barre("quartier_or", a + (.08 if a < u0 else l - .12), a + (.12 if a < u0 else l - .08), 1.0, 1.16, w - .11, w - .06)


def fausse_fenetre(x, y, z, w, h, n, case, cadre="quartier_bois_blanc", appui="rue_bordure"):
    """Fenêtre d'étage peinte sur l'image ville/fenetres_bc.png, avec un vrai cadre en relief."""
    n = np.array(n, float)
    t = np.cross([0, 1, 0], n)
    m = np.array([x, y, z]) + n * .012
    U, V = t * w / 2, np.array([0, h, 0])
    a, b, e = case % 4 / 4, case // 4 / 4, .004
    C.face(FENETRE, [m - U + V, m + U + V, m + U, m - U], n, [(a + e, b + e), (a + .25 - e, b + e), (a + .25 - e, b + .25 - e), (a + e, b + .25 - e)])
    for dx, dy, l, k in ((0, -.09, w + .22, .09), (0, h, w + .16, .08), (-w / 2 - .04, 0, .08, h), (w / 2 + .04, 0, .08, h)):
        c = np.array([x, y, z]) + t * dx + n * .03
        C.bloc(appui if dy < 0 else cadre, c[0], y + dy, c[2], l if abs(n[2]) > .5 else (.16 if dy < 0 else .07), k, (.16 if dy < 0 else .07) if abs(n[2]) > .5 else l)


def toit_pente(mat, w, d, y, haut, debord=.45, pignon=None, axe="x", dessous="maison_planches", ep=.14):
    """Deux pentes ; faîtage selon l'axe donné."""
    def P(a, b, e):
        return (a, b, e) if axe == "x" else (e, b, a)
    L, D = (w, d) if axe == "x" else (d, w)
    pente = haut / (D / 2)
    A, B = L / 2 + debord, D / 2 + debord
    k = DENS.get(mat, 1.0)
    lg = math.hypot(B, B * pente)
    for s in (-1, 1):
        y0 = y - debord * pente
        q = [P(-A, y + haut + ep, 0), P(A, y + haut + ep, 0), P(A, y0 + ep, s * B), P(-A, y0 + ep, s * B)]
        C.face(mat, q, (0, 1, 0), [(0, 0), (2 * A * k, 0), (2 * A * k, lg * k), (0, lg * k)])
        C.face(dessous, [P(-A, y + haut, 0), P(A, y + haut, 0), P(A, y0, s * B), P(-A, y0, s * B)], (0, -1, 0))
        C.face(dessous, [P(-A, y0, s * B), P(A, y0, s * B), P(A, y0 + ep, s * B), P(-A, y0 + ep, s * B)], P(0, 0, s))
        for e in (-1, 1):
            C.face(dessous, [P(e * A, y + haut, 0), P(e * A, y + haut + ep, 0), P(e * A, y0 + ep, s * B), P(e * A, y0, s * B)], P(e, 0, 0))
        g = P(0, y0 + .02, s * (B + .05))                                                  # gouttière
        C.bloc("complexe_dark", g[0], g[1], g[2], *((2 * A, .1, .1) if axe == "x" else (.1, .1, 2 * A)))
    f = P(0, y + haut + ep - .03, 0)
    C.bloc(mat, f[0], f[1], f[2], *((2 * A, .09, .26) if axe == "x" else (.26, .09, 2 * A)))
    if pignon:
        for e in (-1, 1):
            C.face(pignon, [P(e * L / 2, y, -D / 2), P(e * L / 2, y, D / 2), P(e * L / 2, y + haut, 0)], P(e, 0, 0))


def cheminee(x, z, y, h, mat="maison_brique"):
    C.bloc(mat, x, y, z, .8, h, .6)
    C.bloc("rue_bordure", x, y + h, z, .96, .12, .76)
    for s in (-.18, .18):
        C.cylindre("maison_tuiles", (x + s, y + h + .1, z), (x + s, y + h + .5, z), .1, 6)


def etages(w, d, y, n, mat, rng, h=3.05, cadre="quartier_bois_blanc", bandeau="rue_bordure", pas=2.5, balcon=False):
    """Étages au-dessus du rez-de-chaussée : murs pleins, bandeaux de pierre, fenêtres à rideaux, sombres ou cassées."""
    for k in range(n):
        Y = y + k * h
        C.bloc(mat, 0, Y, 0, w, h, d, sans="haut bas")
        C.bloc(bandeau, 0, Y - .1, 0, w + .2, .2, d + .2)
        for (long, prof, vx) in ((w, d, 0), (d, w, 1)):
            nb = int((long - 1.0) // pas)
            for s in (-1, 1):
                for i in range(nb):
                    u = (i - (nb - 1) / 2) * (long - 1.2) / nb
                    case = rng.choice([0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15])
                    nrm = (0, 0, s) if not vx else (s, 0, 0)
                    pos = (u, s * prof / 2) if not vx else (s * prof / 2, u)
                    fausse_fenetre(pos[0], Y + .85, pos[1], 1.15, 1.55, nrm, case, cadre)
                    if balcon and not vx and i % 2 == 0:
                        C.bloc("rue_bordure", pos[0], Y + .55, pos[1] + s * .4, 1.8, .12, .8)
                        for j in range(9):
                            C.bloc("complexe_dark", pos[0] - .85 + j * .2125, Y + .67, pos[1] + s * .78, .025, .85, .025, sans="haut bas")
                        C.bloc("complexe_dark", pos[0], Y + 1.5, pos[1] + s * .78, 1.8, .05, .05)
    return y + n * h


def toit_plat(w, d, y, mat, rng):
    C.bloc("batiments_roof", 0, y, 0, w, .12, d, sans="bas")
    for s in (-1, 1):
        C.bloc(mat, 0, y, s * (d / 2 - .1), w, .7, .2)
        C.bloc(mat, s * (w / 2 - .1), y, 0, .2, .7, d - .4)
        C.bloc("rue_bordure", 0, y + .7, s * (d / 2 - .1), w + .16, .1, .36)
        C.bloc("rue_bordure", s * (w / 2 - .1), y + .7, 0, .36, .1, d - .56)
    for _ in range(3):
        x, z = rng.uniform(-w / 3, w / 3), rng.uniform(-d / 3, d / 3)
        C.bloc("quartier_tole_grise", x, y + .12, z, 1.3, .8, .9)


def dalle(w, d, sol, plafond, y):
    """Sol et plafond intérieurs."""
    X, Z = w / 2 - .1, d / 2 + .1
    C.face(sol, [(-X, .015, -Z), (X, .015, -Z), (X, .015, Z), (-X, .015, Z)], (0, 1, 0))
    C.face(plafond, [(-X, y, -Z), (X, y, -Z), (X, y, Z), (-X, y, Z)], (0, -1, 0))


def coffrage(w, d, h, ep, ext, inte, haut_porte=2.5, fen=None, fen_x=None, bas=None, porte=None, cadre="quartier_bois_blanc", rng=None, volets=None, casse=.2,
             carreaux=2, appui="rue_bordure"):
    """Quatre murs, deux portes de 2,8 m face à face (±Z), fenêtres réelles."""
    murs = {}
    for s in (-1, 1):
        t = [(w / 2 - 1.4, w / 2 + 1.4, 0, haut_porte)] + [(w / 2 + a, w / 2 + b, c_, d_) for a, b, c_, d_ in (fen or ())]
        m = murs["z", s] = Mur((-w / 2, s * d / 2), (w / 2, s * d / 2), h, ep, ext, inte, (0, 0, s), t, bas=bas)
        m.porte(w / 2 - 1.4, w / 2 + 1.4, haut_porte, *(porte or ("quartier_bois_brun", "quartier_bois_blanc")))
        for f in t[1:]:
            m.fenetre(f, cadre, "planches" if rng.random() < casse else "verre", carreaux, appui, volets)
        t = [(d / 2 + a, d / 2 + b, c_, d_) for a, b, c_, d_ in (fen_x or ())]
        m = murs["x", s] = Mur((s * w / 2, -d / 2 + ep / 2), (s * w / 2, d / 2 - ep / 2), h, ep, ext, inte, (s, 0, 0), [(a - ep / 2, b - ep / 2, c_, e_) for a, b, c_, e_ in t], bas=bas)
        for f in t:
            m.fenetre((f[0] - ep / 2, f[1] - ep / 2, f[2], f[3]), cadre, "planches" if rng.random() < casse else "verre", carreaux, appui, volets)
    return murs


def cloison(x0, z0, x1, z1, h, mat, porte=None, plinthe="quartier_bois_blanc"):
    """Cloison intérieure, avec un passage (début, fin) de 2,15 m de haut si demandé."""
    n = (1, 0, 0) if abs(x1 - x0) < 1e-6 else (0, 0, 1)
    m = Mur((x0, z0), (x1, z1), h, .12, mat, mat, n, [(porte[0], porte[1], 0, 2.15)] if porte else [])
    if porte:
        for s in (-1, 1):
            m.barre(plinthe, porte[0] - .08, porte[0], 0, 2.23, s * .06 - .015, s * .06 + .015)
            m.barre(plinthe, porte[1], porte[1] + .08, 0, 2.23, s * .06 - .015, s * .06 + .015)
            m.barre(plinthe, porte[0] - .08, porte[1] + .08, 2.15, 2.23, s * .06 - .015, s * .06 + .015)
    return m


# ============================================================================================= mobilier
def lit(x, z, yaw, drap="batiments_drap_vert"):
    o, c, s, a = C.o, C.c, C.s, C.yaw
    m = C.monde([(x, 0, z)])[0]
    C.place(m[0], m[2], a + yaw, lot=C.lot)
    C.bloc("quartier_bois_brun", 0, .1, 0, 1.5, .22, 2.0)
    C.bloc("batiments_matelas", 0, .32, 0, 1.42, .2, 1.94)
    C.bloc(drap, .02, .5, .28, 1.5, .07, 1.36, yaw=2)
    C.bloc("batiments_drap", -.36, .52, -.72, .58, .13, .38, yaw=-6)
    C.bloc("batiments_drap", .34, .52, -.7, .58, .13, .38, yaw=9)
    C.bloc("quartier_bois_brun", 0, .1, -1.03, 1.56, .95, .07)
    C.o, C.c, C.s, C.yaw = o, c, s, a


def table(x, z, w=1.3, d=.8, mat="quartier_bois_brun", h=.74):
    C.bloc(mat, x, h - .04, z, w, .04, d)
    for a in (-1, 1):
        for b in (-1, 1):
            C.bloc(mat, x + a * (w / 2 - .06), 0, z + b * (d / 2 - .06), .06, h - .04, .06, sans="haut bas")


def meuble(x, z, w, h, d, sx, mat="quartier_bois_brun", portes=2, tiroirs=0, plateau=None):
    """Meuble contre un mur ±X (sx = côté du mur), façade vers la pièce : portes en relief, boutons."""
    C.bloc(mat, x, .06, z, d, h - .06, w)
    C.bloc(plateau or mat, x - sx * .02, h, z, d + .06, .035, w + .06)
    f = x - sx * (d / 2)
    for i in range(portes):
        l = w / portes
        zc = z - w / 2 + l * (i + .5)
        bas = .1 + tiroirs * .2
        C.bloc(mat, f - sx * .012, .1, zc, .024, h - bas - .08, l - .05)
        C.bloc("quartier_or", f - sx * .035, .1 + (h - bas) * .5, zc + (l / 2 - .09) * (1 if i % 2 == 0 else -1), .03, .1, .025)
        for t in range(tiroirs):
            C.bloc(mat, f - sx * .012, h - .06 - .2 * (t + 1) + .02, zc, .024, .17, l - .05)
            C.bloc("quartier_or", f - sx * .035, h - .06 - .2 * (t + 1) + .1, zc, .03, .02, .12)


def comptoir(x, z, w, d, facade, plateau="rue_bordure", h=1.02):
    C.bloc(facade, x, 0, z, w - .1, h - .05, d - .1)
    C.bloc(plateau, x, h - .05, z, w, .05, d)


def point_de_fouille(sorte, x, z, sx, groupe):
    """Le meuble qu'on fouille, à l'endroit exact du plan. sx : côté du mur (-1 ouest, 1 est)."""
    yaw = -90 * sx
    if sorte == "casier":
        C.objet("bureau/casiers", x, 0, z, 0 if sx < 0 else 180)
    elif sorte == "classeur":
        C.objet("bureau/classeur", x + sx * .05, 0, z, yaw)
    elif sorte == "bureau":
        if groupe == 0:
            meuble(x, z, 1.25, .8, .62, sx, "quartier_bois_brun", 3, 1)
        else:
            C.objet("ph/metal_office_desk", x - sx * .02, 0, z, yaw, .82)
            C.objet("labo/ordinateur", x + sx * .1, .65, z - .1, yaw, .6)
            C.objet("labo/chaise_bureau", x - sx * .85, 0, z + 1.0, 160)
    elif sorte == "armoire":
        meuble(x, z, 1.25, 1.94, .66, sx, "quartier_bois_brun", 2, 0)
    elif sorte == "commode":
        C.objet("ph/painted_wooden_cabinet", x + sx * .02, 0, z, yaw, .92)
    elif sorte == "chevet":
        meuble(x + sx * .1, z, .55, .6, .45, sx, "quartier_bois_brun", 1, 1)
    elif sorte == "comptoir":
        meuble(x, z, 1.25, 1.0, .66, sx, "quartier_bois_vert" if groupe == 2 else "quartier_bois_brun", 3, 1, "rue_bordure")
        C.bloc("complexe_dark", x + sx * .05, 1.035, z + .2, .34, .16, .32)
        C.bloc("complexe_dark", x + sx * .13, 1.19, z + .2, .06, .16, .26)
    elif sorte == "outils":
        meuble(x, z, 1.25, .5, .6, sx, "quartier_tole_bleu", 2, 0, "complexe_dark")
        C.objet("ph/metal_tool_chest", x, .53, z, yaw, .9)
    elif sorte == "medic":
        table(x, z, .55, .9, "quartier_bois_blanc", .55)
        C.objet("ph/medical_box", x, .55, z, yaw)
        C.objet("bureau/trousse_murale", x + sx * .42, 1.35, z, yaw)
    elif sorte in ("caisse_mil", "munitions"):
        C.objet("ph/wooden_military_crate", x, 0, z, yaw)
        C.objet("ph/wooden_military_crate", x + sx * .05, .47, z + .04, yaw + 5, .92)
        C.objet("ph/ammo_box", x - sx * .1, .9, z + .2, yaw + 25)
    else:
        C.objet("ph/wooden_crate_01", x, 0, z - .25, yaw)
        C.objet("ph/wooden_crate_01", x, 0, z + .3, yaw + 7)
        C.objet("ph/cardboard_box_01", x, .33, z, yaw + 12)


def desordre(w, d, rng, ids, n):
    """Quelques objets le long des murs, jamais dans l'axe des portes ni devant un meuble à fouiller."""
    for _ in range(n):
        s = rng.choice((-1, 1))
        z = rng.choice((-1, 1)) * (d / 2 - .55)
        C.objet(rng.choice(ids), s * rng.uniform(4.4, w / 2 - 1.6), 0, z, rng.uniform(0, 360))


def plafonnier(x, y, z, l=1.2, allume=False):
    C.bloc("batiments_blanc", x, y - .07, z, .2, .07, l)
    C.bloc("quartier_lumiere" if allume else "batiments_tube_eteint", x, y - .1, z, .09, .035, l - .1)


# ============================================================================================= les six familles
def maison(i, nom, rng):
    w, d, h = 14, 12, 3.8
    boutique = nom in ("Garage", "Épicerie", "Garage nord", "Atelier vélo")
    ext = ["maison_enduit", "maison_brique", "maison_enduit_jaune", "maison_enduit_use", "maison_enduit", "maison_brique", "maison_enduit_use", "maison_bardage", "maison_enduit_jaune"][i % 9]
    volets = ["quartier_bois_vert", "quartier_bois_bleu", None, "quartier_bois_rouge", None, "quartier_bois_blanc", "quartier_bois_bleu", None, "quartier_bois_vert"][i % 9]
    inte = ["batiments_ecole_in", "coque_wall", "batiments_super_in"][i % 3]
    murs = coffrage(w, d, h, .24, ext, inte, 2.4, [(-5.4, -3.2, .9, 2.25), (3.2, 5.4, .9, 2.25)], [(-5.2, -4.0, 1.0, 2.2), (3.9, 5.1, 1.0, 2.2)], ("maison_soubassement", .5),
                    ("quartier_bois_" + ("vert", "brun", "rouge", "bleu")[i % 4], "quartier_bois_blanc"), rng=rng, volets=volets)
    dalle(w, d, ["batiments_plank_in", "batiments_ecole_floor"][i % 2], "coque_wall", 2.85)
    y = h
    if i % 3 != 1:
        y = etages(w, d, h, 1, ext, rng, 2.8)
    C.bloc("rue_bordure", 0, y - .06, 0, w + .16, .14, d + .16)
    axe = "x" if i % 2 else "z"
    tuile = "maison_tuiles" if i % 5 not in (1, 4) else "maison_ardoise"
    haut = 3.6 if axe == "x" else 3.9
    toit_pente(tuile, w, d, y, haut, .5, ext, axe)
    for s in (-1, 1):                                                                     # lucarne de pignon
        if axe == "x":
            fausse_fenetre(s * w / 2, y + .7, 0, 1.0, 1.2, (s, 0, 0), rng.randrange(12))
        else:
            fausse_fenetre(0, y + .7, s * d / 2, 1.0, 1.2, (0, 0, s), rng.randrange(12))
    cheminee(*((w * .3, 0) if axe == "x" else (0, d * .3)), y + haut - .9, 1.7)
    for s in (-1, 1):                                                                     # marquise et perron
        C.bloc(tuile, 0, 2.72, s * (d / 2 + .6), 3.6, .1, 1.3)
        for a in (-1.65, 1.65):
            C.bloc("quartier_bois_blanc", a, 0, s * (d / 2 + 1.15), .12, 2.72, .12)
        C.objet("ph/planter_box_0%d" % (1 + i % 2), 2.3, 0, s * (d / 2 + .5), 0)
    C.objet("rue/boite_lettres", 2.2, 0, -d / 2 - 2.6, 180)
    if boutique:
        t = nom.upper()
        for s in (-1, 1):
            C.panneau(t, -4.3, 2.75, s * (d / 2 + .17), 3.0, .75, (0, 0, s))
    # intérieur : un couloir et quatre pièces
    p = "quartier_bois_blanc"
    if not boutique:
        for s in (-1, 1):
            cloison(s * 2.2, -5.88, s * 2.2, 5.88, 2.85, inte, None if False else (2.3, 3.6)) if False else None
            for z0, z1, q in ((-5.88, 0, (2.3, 3.6)), (0, 5.88, (2.28, 3.58))):
                cloison(s * 2.2, z0, s * 2.2, z1, 2.85, inte, q)
            cloison(s * 2.26, 0, s * 6.88, 0, 2.85, inte)
        lit(-3.9, 5.0 - .05, 180) if i % 2 else lit(-3.3, 4.75, 180, "batiments_rideau")
        # cuisine (sud-est), salon (nord-est), bureau (nord-ouest)
        C.bloc("quartier_bois_blanc", 4.3, 0, 5.56, 3.0, .86, .6)
        C.bloc("rue_bordure", 4.3, .86, 5.55, 3.06, .04, .64)
        C.bloc("kit_inox", 4.9, .9, 5.55, .8, .02, .45)
        C.bloc("quartier_bois_blanc", 4.3, 1.0 + .55, 5.72, .01, .01, .01)
        table(4.0, 1.5)
        C.objet("ph/plastic_monobloc_chair_01", 3.2, 0, 1.4, 80)
        C.objet("ph/plastic_monobloc_chair_01", 4.7, 0, 1.0, 215)
        C.objet("ph/modern_arm_chair_01", 3.3, 0, -1.0, 200)
        C.objet("ph/wooden_bookshelf_worn", 4.6, 0, -.42, 180)
        C.objet("ph/wooden_bookshelf_worn", -4.6, 0, -.42, 180)
        C.objet("ph/SchoolDesk_01", -3.6, 0, -5.4, 0)
        C.objet("ph/wall_clock", 2.33 if i % 2 else -2.33, 1.8, -.9, 90 if i % 2 else -90)
        C.bloc("batiments_tapis", 0, .016, 0, 1.4, .012, 6)
        C.bloc("batiments_tapis", 4.5, .016, -3.0, 2.2, .012, 1.8)
        C.objet("ph/trashbag", 5.9, 0, 1.2, 40)
    elif "GARAGE" in nom.upper():
        C.objet("ville/compacte", -3.6, 0, 0, 5)
        C.objet("bricole/etabli", 4.4, 0, 5.4, 180)
        C.objet("ph/worn_metal_rack", 4.0, 0, -5.4, 0)
        for k in range(3):
            C.objet("ph/old_tyre", 5.2, .19 + .21 * k - .2, 5.2 - .0, 0) if False else None
        C.objet("ph/barrel_03", 3.0, 0, 5.2, 0)
        C.objet("ph/metal_jerrycan", 2.4, 0, 5.4, 20)
    elif nom == "Épicerie":
        for z in (-1.2, 1.2):
            C.objet("magasin/gondole_basse", 3.6, 0, z, 90)
            C.objet("magasin/gondole_basse", -3.6, 0, z, 90)
        C.objet("magasin/frigo", 4.4, 0, 5.3, 180)
        C.objet("magasin/etal", -3.4, 0, -5.2, 0)
    else:
        for k in range(3):
            C.objet("rue/velo", 3.0 + k * .8, 0, 0, 10 + k * 4)
        C.objet("bricole/etabli", -3.8, 0, 5.4, 180)
        C.objet("ph/worn_metal_rack", -3.6, 0, -5.4, 0)
    for s in (-1, 1):
        plafonnier(0, 2.85, s * 3)
    # jardin : muret, grille, allée
    for s in (-1, 1):
        x = s * 8.6
        C.bloc("maison_brique", x, 0, 0, .3, .55, 14)
        C.bloc("rue_bordure", x, .55, 0, .38, .07, 14.1)
        for k in range(57):
            C.bloc("jardin_fer", x, .62, -6.9 + k * .246, .02, .62, .02, sans="bas")
        C.bloc("jardin_fer", x, 1.1, 0, .03, .03, 13.9)


VITRINES = {"Mairie": "MAIRIE", "Banque": "BANQUE", "Café": "CAFÉ DU MARCHÉ", "Horlogerie": "HORLOGERIE", "Restaurant": "RESTAURANT", "Quincaillerie": "QUINCAILLERIE",
            "Librairie": "LIBRAIRIE", "Boulangerie": "BOULANGERIE", "Bijouterie": "BIJOUTERIE"}
DEVANT = {"Mairie": "quartier_bois_blanc", "Banque": "quartier_bois_bleu", "Café": "quartier_bois_rouge", "Horlogerie": "quartier_bois_vert", "Restaurant": "quartier_bois_vert",
          "Quincaillerie": "quartier_bois_brun", "Librairie": "quartier_bois_bleu", "Boulangerie": "quartier_bois_brun", "Bijouterie": "quartier_bois_noir"}


def store(x, z, s, w, toile, y=3.05):
    """Store de magasin en toile, sorti."""
    n = max(4, int(w / .5))
    for i in range(n):
        a, b = x - w / 2 + w * i / n, x - w / 2 + w * (i + 1) / n
        m = toile if i % 2 else "batiments_drap"
        q = [(a, y, z), (b, y, z), (b, y - .55, z + s * 1.3), (a, y - .55, z + s * 1.3)]
        C.face(m, q, (0, 1, 0))
        C.face(m, [np.array(k) - (0, .012, 0) for k in q], (0, -1, 0))
        C.face(m, [q[3], q[2], (b, y - .78, z + s * 1.3), (a, y - .78, z + s * 1.3)], (0, 0, s))
        C.face(m, [(a, y - .55, z + s * 1.29), (b, y - .55, z + s * 1.29), (b, y - .78, z + s * 1.29), (a, y - .78, z + s * 1.29)], (0, 0, -s))


def commerce(i, nom, rng):
    w, d, h = 16, 12, 4.4
    ext = ["maison_enduit", "maison_brique", "maison_enduit_jaune", "maison_enduit_use", "maison_brique", "maison_enduit", "maison_brique", "maison_enduit_jaune", "maison_enduit"][i % 9]
    bois = DEVANT[nom]
    inte = "batiments_super_in" if i % 2 else "batiments_ecole_in"
    vit = [(-7.3, -2.1, .55, 2.55), (2.1, 7.3, .55, 2.55)]
    murs = coffrage(w, d, h, .3, ext, inte, 2.5, vit, [(-5.0, -4.0, 1.4, 2.4), (3.9, 4.9, 1.4, 2.4)], ("maison_soubassement", .45), (bois, bois), bois, rng, casse=.12, carreaux=4, appui=None)
    dalle(w, d, {"Bijouterie": "coque_s_quai", "Mairie": "coque_s_quai", "Banque": "coque_s_quai"}.get(nom, "batiments_ecole_floor" if i % 2 else "batiments_plank_in"), "coque_wall", 3.35)
    # devanture en bois : soubassement, pilastres, bandeau, corniche, enseigne
    for s in (-1, 1):
        z = s * (d / 2 + .15)
        for a in (-1, 1):
            C.bloc(bois, a * 4.7, 0, z + s * .05, 5.5, .55, .1)
            for k in range(4):
                C.bloc(bois, a * (2.72 + k * 1.32), .1, z + s * .11, 1.1, .36, .03)
            for u in (1.75, 7.6):
                C.bloc(bois, a * u, 0, z + s * .08, .3, 2.75, .16)
                C.bloc(bois, a * u, 0, z + s * .1, .38, .25, .22)
        C.bloc(bois, 0, 2.72, z + s * .08, 15.7, .82, .16)
        C.bloc(bois, 0, 3.54, z + s * .16, 15.9, .12, .36)
        C.bloc("quartier_or", 0, 2.76, z + s * .165, 15.5, .02, .012)
        C.panneau(VITRINES[nom], 0, 3.13, z + s * .19, 3.0, .75, (0, 0, s))
    n = [3, 2, 2, 2, 1, 2, 1, 2, 3][i % 9]
    y = etages(w, d, h, n, ext, rng, 3.05, balcon=i % 3 == 0)
    C.bloc("rue_bordure", 0, y - .05, 0, w + .7, .22, d + .7)
    if i % 3 == 2:
        toit_plat(w, d, y + .17, ext, rng)
    else:
        toit_pente("maison_ardoise" if i % 2 else "maison_tuiles", w, d, y + .1, 3.4, .35, ext)
        for a in (-5, 0, 5):                                                                # lucarnes
            for s in (-1, 1):
                C.bloc(ext, a, y + .75, s * 3.5, 1.3, 1.55, 1.9)
                C.bloc("maison_ardoise", a, y + 2.3, s * 3.55, 1.6, .12, 2.2)
                fausse_fenetre(a, y + 1.0, s * 4.45, .85, 1.05, (0, 0, s), rng.randrange(12))
        cheminee(-6.6, 1.2, y + 1.9, 2.4)
        cheminee(6.6, -1.2, y + 1.9, 2.4)
    for s in (-1, 1):
        C.cylindre("complexe_dark", (s * 7.8, .1, -d / 2 - .22), (s * 7.8, y, -d / 2 - .22), .055, 6)
    for a in (-4.6, 0, 4.6):
        plafonnier(a, 3.35, -2.6, allume=nom == "Bijouterie")
        plafonnier(a, 3.35, 2.6, allume=nom == "Bijouterie")
    INTERIEURS[nom](rng)
    if nom in ("Café", "Restaurant", "Boulangerie", "Librairie"):
        for s in (-1, 1):
            for a in (-1, 1):
                store(a * 4.7, s * (d / 2 + .35), s, 5.4, {"Café": "ville_rouge", "Restaurant": "batiments_drap_vert", "Boulangerie": "batiments_orange", "Librairie": "batiments_bleu"}[nom], 2.75)


def vitrine_bijoux(x, z, w, d, yaw, rng, h=.98):
    """Présentoir : socle de bois noir, filets dorés, cage de verre, velours, bagues, colliers et montres."""
    sauv = C.o, C.c, C.s, C.yaw
    m = C.monde([(x, 0, z)])[0]
    C.place(m[0], m[2], C.yaw + yaw, lot=C.lot)
    C.bloc("quartier_bois_noir", 0, 0, 0, w, .6, d)
    C.bloc("quartier_or", 0, .06, 0, w + .012, .025, d + .012)
    C.bloc("quartier_or", 0, .59, 0, w + .02, .02, d + .02)
    C.bloc("quartier_velours", 0, .61, 0, w - .06, .03, d - .06)
    for a in (-1, 1):
        for b in (-1, 1):
            C.bloc("quartier_or", a * (w / 2 - .01), .61, b * (d / 2 - .01), .02, h - .61, .02)
    X, Z = w / 2, d / 2
    C.face("quartier_vitre", [(-X, h, -Z), (X, h, -Z), (X, h, Z), (-X, h, Z)], (0, 1, 0))
    casse = rng.random() < .3
    for s in (-1, 1):
        if not (casse and s > 0):
            C.face("quartier_vitre", [(-X, .61, s * Z), (X, .61, s * Z), (X, h, s * Z), (-X, h, s * Z)], (0, 0, s))
        C.face("quartier_vitre", [(s * X, .61, -Z), (s * X, .61, Z), (s * X, h, Z), (s * X, h, -Z)], (s, 0, 0))
    for a, b, l, p in ((-X, -Z, .02, .02),):
        for s in (-1, 1):
            C.bloc("quartier_or", 0, h - .01, s * Z, w, .02, .02)
            C.bloc("quartier_or", s * X, h - .01, 0, .02, .02, d)
    n = int((w - .2) / .22)
    for k in range(n):
        u = -w / 2 + .2 + k * .22
        if rng.random() < .3:
            continue                                                                       # emplacements vides : le magasin a été pillé
        g = rng.randrange(3)
        if g == 0:                                                                         # bague dans son écrin
            C.bloc("quartier_noir", u, .64, .08, .07, .035, .07)
            for t in range(6):
                a0, a1 = t * math.pi / 3, (t + 1) * math.pi / 3
                C.cylindre("quartier_or", (u + .013 * math.cos(a0), .69 + .013 * math.sin(a0), .08), (u + .013 * math.cos(a1), .69 + .013 * math.sin(a1), .08), .0028, 4, bouts=False)
        elif g == 1:                                                                       # collier sur un buste de velours
            C.cylindre("quartier_noir", (u, .64, -.05), (u, .86, -.08), .06, 8, .03)
            for t in range(8):
                a0, a1 = t * math.pi / 4, (t + 1) * math.pi / 4
                C.cylindre("quartier_or", (u + .055 * math.sin(a0), .77 - .05 * math.cos(a0), -.07 + .045 * math.cos(a0)),
                           (u + .055 * math.sin(a1), .77 - .05 * math.cos(a1), -.07 + .045 * math.cos(a1)), .004, 4, bouts=False)
        else:                                                                              # montre sur un coussin
            C.bloc("quartier_noir", u, .64, 0, .09, .05, .12)
            C.cylindre("quartier_or", (u, .69, 0), (u, .70, 0), .022, 10)
            C.cylindre("batiments_blanc", (u, .70, 0), (u, .7015, 0), .018, 10)
    C.o, C.c, C.s, C.yaw = sauv


def bijouterie(rng):
    vitrine_bijoux(-4.4, -4.9, 4.6, .7, 0, rng)
    vitrine_bijoux(4.4, -4.9, 4.6, .7, 0, rng)
    vitrine_bijoux(-4.4, 4.9, 4.6, .7, 180, rng)
    vitrine_bijoux(4.4, 4.9, 4.6, .7, 180, rng)
    for x in (-3.4, 3.4):                                                                  # deux îlots centraux
        vitrine_bijoux(x, 0, 2.4, .8, 0, rng)
    for s in (-1, 1):                                                                      # niches murales, filets dorés
        C.bloc("quartier_bois_noir", s * 7.72, 1.35, 0, .22, 1.5, 3.4)
        for k in range(3):
            C.bloc("quartier_velours", s * 7.6, 1.45 + k * .46, 0, .03, .36, 3.2)
            C.bloc("quartier_or", s * 7.57, 1.42 + k * .46, 0, .1, .02, 3.2)
            for j in range(9):
                if rng.random() < .65:
                    C.cylindre("quartier_or", (s * 7.56, 1.5 + k * .46, -1.4 + j * .35), (s * 7.53, 1.62 + k * .46, -1.4 + j * .35), .035, 8, .02)
        C.panneau("ACHAT D'OR", s * 5.2, 2.75, -5.82 * s, 1.6, .4, (0, 0, s))
    # lustre de laiton
    for a in range(8):
        t = a * math.pi / 4
        C.cylindre("quartier_or", (0, 2.75, 0), (.55 * math.cos(t), 2.65, .55 * math.sin(t)), .012, 5)
        C.cylindre("quartier_lumiere", (.55 * math.cos(t), 2.65, .55 * math.sin(t)), (.55 * math.cos(t), 2.8, .55 * math.sin(t)), .03, 6)
    C.cylindre("quartier_or", (0, 2.7, 0), (0, 3.35, 0), .015, 6)
    C.bloc("batiments_tapis", 0, .016, 0, 1.6, .012, 9)
    C.lampe(0, 2.45, 0, [1.0, .82, .55], .9, 9.0)
    C.lampe(-5, 2.3, -3.5, [1.0, .86, .65], .45, 6.0)
    C.lampe(5, 2.3, 3.5, [1.0, .86, .65], .45, 6.0)


def coffre_fort(x, z, sx, h=1.16):
    C.bloc("complexe_dark", x, .04, z, .72, h - .04, 1.1)
    f = x - sx * .36
    C.bloc("quartier_tole_vert", f - sx * .025, .12, z, .05, h - .2, .94)
    C.cylindre("kit_inox", (f - sx * .05, h * .62, z + .12), (f - sx * .09, h * .62, z + .12), .07, 14)
    for a in range(3):
        t = a * math.pi / 3
        C.cylindre("kit_inox", (f - sx * .1, h * .4 + .13 * math.sin(t), z + .13 * math.cos(t)), (f - sx * .1, h * .4 - .13 * math.sin(t), z - .13 * math.cos(t)), .012, 6)
    for y in (.3, h - .3):
        C.cylindre("kit_inox", (f - sx * .03, y - .08, z - .5), (f - sx * .03, y + .08, z - .5), .025, 8)


def horlogerie(rng):
    for s in (-1, 1):
        for k in range(5):
            C.objet("ph/wall_clock", s * 7.8, 1.5 + .45 * (k % 2), -1.4 + k * .7, -90 * s)
        vitrine_bijoux(s * 4.4, -4.9, 4.4, .65, 0, rng)
    for x in (-5.6, -4.4, 4.6):                                                             # horloges de parquet
        C.bloc("quartier_bois_brun", x, 0, 5.55, .5, 1.95, .34)
        C.bloc("quartier_bois_brun", x, 1.95, 5.5, .62, .1, .46)
        C.cylindre("batiments_blanc", (x, 1.65, 5.38), (x, 1.65, 5.36), .17, 14)
        C.bloc("quartier_vitre", x, .5, 5.37, .3, .85, .01)
        C.cylindre("quartier_or", (x, .7, 5.375), (x, .7, 5.36), .08, 10)
    C.bloc("complexe_dark", 2.6, 0, 0, 1.15, 1.16, 1.05)                                    # le coffre à ouvrir (document e03)
    C.bloc("quartier_tole_vert", 2.6, .1, -.54, .95, .95, .05)
    C.cylindre("kit_inox", (2.75, .7, -.565), (2.75, .7, -.62), .08, 14)
    C.cylindre("kit_inox", (2.42, .4, -.6), (2.42, .75, -.6), .018, 6)
    comptoir(-3.4, 0, 2.4, .7, "quartier_bois_vert")


def cafe(rng):
    comptoir(-3.6, 0, 4.2, .75, "quartier_bois_rouge")
    C.objet("ph/CoffeeCart_01", -3.9, 0, 2.0, 180)
    for x, z in ((3.4, -4.4), (5.9, -4.6), (3.6, 0), (5.8, .3), (3.5, 4.4), (-3.4, -4.4)):
        C.objet("ph/outdoor_table_chair_set_01", x, 0, z, rng.uniform(0, 360))


def restaurant(rng):
    for x, z in ((3.3, -3.9), (5.4, 0), (3.2, 1.0), (3.4, 4.5), (-3.3, -4.2), (-3.4, 4.4)):
        table(x, z, 1.1, .9)
        C.bloc("batiments_drap", x, .742, z, 1.2, .012, 1.0)
        for s in (-1, 1):
            C.objet("ph/plastic_monobloc_chair_01", x + s * .95, 0, z + rng.uniform(-.2, .2), 90 * -s + 180 + rng.uniform(-25, 25))
    comptoir(-4.2, 0, 3.0, .7, "quartier_bois_vert")


def quincaillerie(rng):
    for x in (-3.4, 3.4):
        for z in (-1.5, 1.5):
            C.objet("magasin/gondole_basse", x, 0, z, 90)
    for x in (-5, 5):
        C.objet("bricole/etabli", x, 0, 5.4, 180)
        C.objet("ph/worn_metal_rack", x, 0, -5.4, 0)
    C.objet("ph/propane_tank", 3.6, 0, 5.4, 0)
    C.objet("ph/barrel_03", -3.2, 0, 5.2, 0)


def librairie(rng):
    for z in (-5.45, 5.45):
        for x in (-5.6, -4.0, 4.0, 5.6):
            C.objet("ph/wooden_bookshelf_worn", x, 0, z, 0 if z < 0 else 180)
    for x in (-3.6, 3.6):
        C.objet("ph/wooden_bookshelf_worn", x, 0, .3, 0)
        C.objet("ph/wooden_bookshelf_worn", x, 0, -.3, 180)
        table(x, 2.9, 1.5, .9)
        C.objet("recit/pile_papiers", x, .74, 2.9, rng.uniform(0, 360))
        C.objet("ph/binder_notebook", x + .4, .74, 2.8, 30)


def boulangerie(rng):
    for x in (-4.6, -3.2):
        C.objet("magasin/vitrine_frais", x, 0, 0, 0)
    comptoir(4.4, 0, 3.4, .75, "quartier_bois_brun")
    for k in range(3):                                                                     # étagères à pain
        C.bloc("maison_planches", 4.6, .7 + k * .5, 5.55, 4.2, .04, .45)
        for j in range(11):
            if rng.random() < .6:
                C.cylindre("maison_planches", (2.8 + j * .36, .8 + k * .5, 5.4), (2.8 + j * .36, .8 + k * .5, 5.72), .045, 6)
    for x in (2.55, 6.65):
        C.bloc("quartier_bois_brun", x, 0, 5.55, .06, 2.1, .45)


def mairie(rng):
    comptoir(-4.0, 0, 3.4, .75, "quartier_bois_brun")
    for x in (3.3, 5.3):
        C.objet("souterrain/banc", x, 0, 0, 0)
    for x in (-5, 5):
        C.objet("bureau/classeur", x, 0, 5.4, 180)
        C.objet("ph/wooden_bookshelf_worn", x, 0, -5.4, 0)
    for s in (-1, 1):                                                                      # drapeaux de façade, unis
        for a in (-2.2, 2.2):
            C.cylindre("quartier_or", (a, 4.0, s * 6.3), (a, 5.3, s * 7.2), .025, 6)
            C.bloc("batiments_bleu" if a < 0 else "ville_rouge", a, 4.35, s * 7.0, .02, .8, .55)


def banque(rng):
    comptoir(-3.9, 0, 3.6, .8, "quartier_bois_brun")
    for k in range(3):
        C.bloc("quartier_vitre", -5.0 + k * 1.15, 1.04, 0, 1.05, .8, .02)
    C.bloc("complexe_dark", 4.6, 0, 5.45, 2.6, 2.7, .7)                                     # porte de la salle forte
    C.cylindre("kit_inox", (4.6, 1.35, 5.1), (4.6, 1.35, 4.9), 1.0, 28)
    for a in range(4):
        t = a * math.pi / 4
        C.cylindre("complexe_dark", (4.6 + .42 * math.cos(t), 1.35 + .42 * math.sin(t), 4.82), (4.6 - .42 * math.cos(t), 1.35 - .42 * math.sin(t), 4.82), .025, 8)
    C.objet("souterrain/banc", 4.2, 0, -1.6, 0)
    C.objet("ph/security_camera_01", 7.6, 2.8, 5.4, 225)


INTERIEURS = {"Mairie": mairie, "Banque": banque, "Café": cafe, "Horlogerie": horlogerie, "Restaurant": restaurant, "Quincaillerie": quincaillerie,
              "Librairie": librairie, "Boulangerie": boulangerie, "Bijouterie": bijouterie}
ENSEIGNE = {"Hangar": "HANGAR 8", "Magasin de pièces": "MAGASIN DE PIÈCES", "Maintenance voies": "VOIES", "Cabane": "CABANE DU BOIS"}


def usine(i, nom, rng):
    w, d, h = 18, 14, 5.6
    tole = ["quartier_tole_grise", "quartier_tole_bleu", "quartier_tole_creme", "kit_rideau", "quartier_tole_rouge", "quartier_tole_vert"][i % 6]
    coffrage(w, d, h, .3, tole, "coque_wall_block", 3.1, [(-8.2, -2.6, 3.7, 4.8), (2.6, 8.2, 3.7, 4.8)], [(-5.8, -2.4, 3.7, 4.8), (2.4, 5.8, 3.7, 4.8)], ("coque_wall_block", 1.2),
             ("quartier_tole_grise", "complexe_dark"), "complexe_dark", rng, casse=.0, carreaux=5, appui=None)
    dalle(w, d, "coque_f_hangar", tole, 5.5)
    toit_pente("kit_rideau" if i % 2 else "quartier_tole_grise", w, d, h, 1.5, .3, tole, "x", "complexe_dark", .1)
    for a in (-6, 0, 6):
        C.cylindre("quartier_tole_grise", (a, h + 1.4, 0), (a, h + 2.1, 0), .35, 10)
        C.cylindre("quartier_tole_grise", (a, h + 2.1, 0), (a, h + 2.4, 0), .55, 10, .1)
        for s in (-1, 1):                                                                   # fermes
            C.bloc("complexe_dark", a, 0, s * (d / 2 - .3), .22, h, .22)
        C.bloc("complexe_dark", a, 4.9, 0, .16, .22, d - .6)
        for k in range(6):
            z = -d / 2 + .6 + k * (d - 1.2) / 6
            C.cylindre("complexe_dark", (a, 4.95 if k % 2 else 5.45, z), (a, 5.45 if k % 2 else 4.95, z + (d - 1.2) / 6), .035, 5)
    for s in (-1, 1):
        for a in (-8.7, -3, 3, 8.7):
            C.bloc("complexe_dark", a, 0, s * (d / 2 + .2), .16, h, .1)
        C.bloc("complexe_dark", 0, 3.1, s * (d / 2 + .3), 3.3, .5, .4)
        C.panneau(ENSEIGNE.get(nom, nom.upper()), 0, 4.45, s * (d / 2 + .24), 3.6, .9, (0, 0, s))
        C.objet("ph/industrial_caged_sconce", 1.9, 3.0, s * (d / 2 + .3), 0 if s > 0 else 180, .5)
    C.cylindre("maison_brique", (6, h, 4), (6, h + 5.4, 4), .62, 12, .48)                     # cheminée
    C.cylindre("rue_bordure", (6, h + 5.4, 4), (6, h + 5.6, 4), .56, 12)
    for x, z, t in ((-3.6, 0, 0), (3.8, 1.5, 90), (3.8, -4.4, 0)):
        C.objet("bricole/etabli", x, 0, z, t)
    C.objet("ph/old_military_compressor", -4.8, 0, -5.4, 80)
    C.objet("ph/industrial_storage_cart", 4.6, 0, 5.2, 10)
    C.objet("ph/hand_truck", -3.4, 0, 5.8, 190)
    # machine : bâti, carter, pupitre
    C.bloc("quartier_tole_vert", -4.6, 0, 2.6, 2.6, 1.0, 1.2)
    C.bloc("quartier_tole_vert", -5.3, 1.0, 2.6, 1.0, .9, 1.1)
    C.cylindre("kit_inox", (-4.8, 1.35, 2.6), (-3.5, 1.35, 2.6), .13, 12)
    C.bloc("complexe_dark", -3.6, 1.0, 2.6, .35, .6, .7)
    desordre(w, d, rng, ["ph/barrel_03", "ph/Barrel_01", "ph/industrial_pastic_container", "ph/wooden_crate_01", "ph/cement_bag", "ph/metal_jerrycan"], 7)
    for a in (-5, 5):
        for z in (-3.5, 3.5):
            plafonnier(a, 4.9, z, 1.6)


def gare(i, nom, rng):
    w, d, h = 16, 12, 4.6
    coffrage(w, d, h, .32, "maison_brique", "batiments_super_in", 2.6, [(-6.9, -5.3, .9, 3.2), (-4.3, -2.7, .9, 3.2), (2.7, 4.3, .9, 3.2), (5.3, 6.9, .9, 3.2)],
             [(-5.2, -3.9, 1.0, 3.0), (3.9, 5.2, 1.0, 3.0)], ("maison_soubassement", .7), ("quartier_bois_bleu", "rue_bordure"), "quartier_bois_bleu", rng, casse=.15, carreaux=2)
    dalle(w, d, "batiments_ecole_floor", "coque_wall", 3.9)
    y = h
    if i == 0:
        y = etages(w, d, h, 1, "maison_brique", rng, 3.2, "quartier_bois_bleu")
    for s in (-1, 1):
        for a in (-8, 8):
            C.bloc("rue_bordure", a, 0, s * d / 2, .5, y, .5)
        C.panneau(ENSEIGNE.get(nom, nom.upper()), 0, 3.35, s * (d / 2 + .22), 3.8, .9, (0, 0, s))
    C.bloc("rue_bordure", 0, y - .1, 0, w + .5, .25, d + .5)
    toit_pente("maison_ardoise", w, d, y + .12, 3.2, .5, "maison_brique")
    if i == 0:                                                                             # fronton et grande horloge
        for s in (-1, 1):
            C.bloc("maison_brique", 0, y, s * (d / 2 - .4), 3.4, 3.4, .9)
            C.bloc("rue_bordure", 0, y + 3.4, s * (d / 2 - .4), 3.8, .2, 1.2)
            C.cylindre("rue_bordure", (0, y + 1.8, s * (d / 2 + .05)), (0, y + 1.8, s * (d / 2 + .12)), 1.15, 28)
            C.cylindre("batiments_blanc", (0, y + 1.8, s * (d / 2 + .1)), (0, y + 1.8, s * (d / 2 + .14)), 1.0, 28)
            for t in range(12):
                a = t * math.pi / 6
                C.bloc("quartier_noir", .85 * math.sin(a), y + 1.75 + .85 * math.cos(a), s * (d / 2 + .15), .06, .1, .02)
            for a, l in ((math.radians(305), .55), (math.radians(60), .8)):                  # 10 h 10
                C.cylindre("quartier_noir", (0, y + 1.8, s * (d / 2 + .16)), (l * math.sin(a) * -s, y + 1.8 + l * math.cos(a), s * (d / 2 + .16)), .03, 5)
    for x in (-3.6, 3.6):
        for z in (-1.6, 1.6):
            C.objet("souterrain/banc", x, 0, z, 90 if z < 0 else 90)
    comptoir(4.4, 5.0, 4.0, .7, "quartier_bois_bleu")
    for k in range(3):
        C.bloc("quartier_vitre", 3.2 + k * 1.2, 1.03, 5.0, 1.1, .9, .02)
    for k, a in enumerate((-5.0, -3.4)):                                                    # affiches de la ligne
        j = (1, 2, 3, 5)[(i + k) % 4]
        C.face("sous_affiche_%d" % j, [(a + .5, 2.5, 5.83), (a - .5, 2.5, 5.83), (a - .5, 1.1, 5.83), (a + .5, 1.1, 5.83)], (0, 0, -1), [(0, 0), (1, 0), (1, 1), (0, 1)])
    C.objet("ph/wall_clock", -7.8, 2.4, 0, 90, 1.5)
    C.objet("ph/metal_trash_can", -3.2, 0, 5.2, 0, .8)
    for z in (-3, 3):
        plafonnier(0, 3.9, z, 1.6)


def cabane(i, nom, rng):
    w, d, h = 12, 10, 3.4
    fen = [(-4.9, -3.1, 1.0, 2.1), (3.1, 4.9, 1.0, 2.1)]
    fx = [(-4.1, -3.4, 1.2, 2.0), (3.3, 4.0, 1.2, 2.0)]
    coffrage(w, d, h, .2, "maison_planches", "batiments_plank_in", 2.4, fen, fx, ("maison_soubassement", .3), ("quartier_bois_vert", "quartier_bois_brun"), "quartier_bois_brun", rng, appui="maison_planches")
    r = .15
    for k in range(int((h - .3) / (2 * r))):                                                # rondins horizontaux
        y = .3 + r + k * 2 * r
        for s in (-1, 1):
            for long, prof, trous in ((w, d, [(-1.5, 1.5, 0, 2.5)] + [(a - .1, b + .1, c_ - .1, e + .1) for a, b, c_, e in fen]), (d, w, [(a - .1, b + .1, c_ - .1, e + .1) for a, b, c_, e in fx])):
                bouts = [-long / 2 - .25]
                for t in sorted(t for t in trous if t[2] < y < t[3]):
                    bouts += [t[0], t[1]]
                bouts.append(long / 2 + .25)
                for a, b in zip(bouts[::2], bouts[1::2]):
                    q = s * (prof / 2 + .12)
                    C.cylindre("maison_planches", (a, y, q) if long == w else (q, y, a), (b, y, q) if long == w else (q, y, b), r, 7)
    dalle(w, d, "batiments_plank_in", "maison_planches", 2.95)
    toit_pente("maison_bardage" if i % 2 else "maison_ardoise", w, d, h, 3.3, .8, "maison_planches", "x", "maison_planches", .16)
    cheminee(4.4, -1.6, h + 1.4, 2.6, "maison_soubassement")
    for s in (-1, 1):                                                                       # auvent
        C.bloc("maison_planches", 0, 2.75, s * (d / 2 + .95), 5.0, .12, 1.9)
        for a in (-2.4, 2.4):
            C.cylindre("maison_planches", (a, 0, s * (d / 2 + 1.75)), (a, 2.75, s * (d / 2 + 1.75)), .1, 8)
        C.panneau(ENSEIGNE.get(nom, nom.upper()), 0, 3.05, s * (d / 2 + 1.6), 2.6, .65, (0, 0, s), cadre="maison_planches")
    C.objet("ph/barrel_stove", 3.4, 0, 0, -90)
    C.cylindre("complexe_dark", (3.4, .85, 0), (3.4, 2.95, 0), .08, 8)
    for z in (-1.0, 1.2):
        C.objet("camp/lit_camp", -3.4, 0, z, 90)
    table(3.6, 3.9, 1.4, .7, "maison_planches")
    C.objet("ph/plastic_monobloc_chair_01", 3.2, 0, 3.1, 0)
    for k in range(9):                                                                      # réserve de bûches
        C.cylindre("maison_planches", (6.45, .15 + (k // 5) * .26, -1.0 + (k % 5) * .28 + (k // 5) * .14), (7.0, .15 + (k // 5) * .26, -1.0 + (k % 5) * .28 + (k // 5) * .14), .13, 7)
    plafonnier(0, 2.95, 0, .8)


def militaire(i, nom, rng):
    w, d, h = 16, 12, 3.8
    ext = "ville_beton" if i in (1, 7) else "quartier_tole_kaki"
    coffrage(w, d, h, .24, ext, "coque_wall_raw", 2.5, [(-6.6, -4.9, 1.3, 2.3), (-3.9, -2.2, 1.3, 2.3), (2.2, 3.9, 1.3, 2.3), (4.9, 6.6, 1.3, 2.3)], [(-.8, .8, 1.5, 2.3)],
             ("ville_beton", .6), ("quartier_tole_kaki", "complexe_dark"), "complexe_dark", rng, casse=.15, carreaux=3, appui=None)
    dalle(w, d, "coque_f_gal", "coque_wall_raw", 3.3)
    toit_pente("quartier_tole_kaki", w, d, h, 1.5, .4, ext, "x", "complexe_dark", .1)
    for s in (-1, 1):
        C.panneau({"Dépôt": "DÉPÔT 2"}.get(nom, nom.upper()), 0, 3.1, s * (d / 2 + .18), 2.8, .7, (0, 0, s))
        C.objet("ph/industrial_caged_sconce", 2.0, 2.7, s * (d / 2 + .22), 0 if s > 0 else 180, .45)
    for z in (-3, 3):
        plafonnier(0, 3.3, z, 1.6)
    if nom in ("Dortoir", "Infirmerie"):
        for k in range(4):
            for s in (-1, 1):
                if abs(-4.4 + k * 2.9) > .5:
                    C.objet("camp/lit_camp" if nom == "Dortoir" else "hopital/lit", s * 3.6, 0, -4.4 + k * 2.9, 90 if nom == "Dortoir" else 0)
        if nom == "Infirmerie":
            C.objet("hopital/perfusion", 3.6, 0, -2.9, 0)
            C.objet("hopital/brancard", -3.8, 0, 2.9 - 1.45, 0)
    elif nom == "Cantine":
        for s in (-1, 1):
            for z in (-3.6, 0, 3.6):
                table(s * 3.7, z, 2.2, .8, "quartier_tole_grise")
                for t in (-1, 1):
                    C.bloc("maison_planches", s * 3.7, .42, z + t * .68, 2.2, .05, .3)
                    C.bloc("complexe_dark", s * 3.7, 0, z + t * .68, .08, .42, .26)
    elif nom in ("Transmissions", "Commandement", "Poste militaire"):
        for s in (-1, 1):
            table(s * 3.8, 0, 2.6, 1.3, "quartier_tole_kaki")
            C.objet("ph/vintage_radio_transceiver", s * 3.6, .74, 0, 20)
            C.objet("ph/binder_notebook", s * 4.5, .74, .3, 60)
            C.objet("ph/worn_metal_rack", s * 4.6, 0, -5.4, 0)
            C.objet("bureau/classeur", s * 4.4, 0, 5.4, 180)
        C.cylindre("complexe_dark", (6.6, h, 0), (6.6, h + 9, 0), .06, 6, .03)
        for k in range(4):
            C.cylindre("complexe_dark", (5.9, h + 4 + k * 1.2, 0), (7.3, h + 4 + k * 1.2, 0), .02, 5)
    else:
        for s in (-1, 1):
            for z in (-1.6, 1.0):
                C.objet("ph/wooden_military_crate", s * 3.4, 0, z, rng.uniform(-10, 10))
                C.objet("ph/wooden_military_crate", s * 3.4, .47, z, rng.uniform(-10, 10))
            C.objet("ph/worn_metal_rack", s * 4.6, 0, -5.4, 0)
            C.objet("bricole/etabli", s * 4.4, 0, 5.4, 180)
    desordre(w, d, rng, ["ph/metal_jerrycan", "ph/barrel_03", "ph/old_tyre" if False else "ph/wooden_crate_01", "ph/plastic_container"], 3)


# ============================================================================================= sols et rues
P = .5                                                                                     # maille du plan de sol (m)
X0, Z0, X1, Z1 = -197, -85, 253, 315
HERBE, BOIS, ROUTE, TROTTOIR, COUR, TERRE, VIDE = 1, 2, 3, 4, 5, 6, 0
MAT_SOL = {HERBE: "quartier_herbe", BOIS: "quartier_sousbois", ROUTE: "quartier_asphalte", TROTTOIR: "quartier_paves", COUR: "quartier_asphalte", TERRE: "quartier_terre"}
HAUT_SOL = {HERBE: -.02, BOIS: -.02, ROUTE: .012, TROTTOIR: .085, COUR: .0, TERRE: -.01}
TAILLE = [(14, 12), (18, 14), (16, 12), (16, 12), (12, 10), (16, 12)]


def carte_des_sols():
    M = np.zeros((int((Z1 - Z0) / P), int((X1 - X0) / P)), np.uint8)
    zz, xx = np.mgrid[0:M.shape[0], 0:M.shape[1]] * P + P / 2
    xx, zz = xx + X0, zz + Z0
    dedans = (xx < -76) | (xx > 132) | (zz > 192)
    M[dedans] = HERBE
    foret = ((xx < -78) & (zz < 17)) | (zz > 224) | ((xx < -115) & (zz > 124) & (zz < 190))
    M[dedans & foret & (bruit(xx, zz, 13) + .25 * bruit(xx, zz, 3) > .45)] = BOIS
    M[(xx > 132) & (zz < 17)] = COUR
    for x, z, w, d in plan.routes:                                                          # trottoirs d'abord, chaussées ensuite
        if x < -78 and z == 0 or z > 224 and d < w or z == 251:
            continue
        b = 2.2
        k = (abs(xx - x) < w / 2 + b) & (abs(zz - z) < d / 2 + b) & (M == HERBE) & (zz < 224)
        M[k] = TROTTOIR
    M[(xx > 175) & (xx < 246) & (zz > 32) & (zz < 114) & (M == HERBE)] = TROTTOIR              # place du centre-ville
    M[(xx > 175) & (xx < 246) & (zz > 133) & (zz < 184) & (M == HERBE)] = TROTTOIR             # abords de la gare
    for x, z, w, d in plan.routes:
        k = (abs(xx - x) < w / 2) & (abs(zz - z) < d / 2) & dedans
        M[k] = TERRE if (x < -78 and z == 0) else ROUTE
    for x, z, nom, g in plan.sites:
        w, d = TAILLE[g]
        if g == 0:                                                                          # allée jusqu'à la rue
            M[(abs(xx - x) < .9) & (abs(zz - z) < d / 2 + 5) & np.isin(M, (HERBE,))] = COUR
        if g == 5:
            M[(abs(xx - x) < w / 2 + 5) & (abs(zz - z) < d / 2 + 5) & (M != ROUTE)] = COUR
        if g == 4:
            M[(abs(xx - x) < w / 2 + 3) & (abs(zz - z) < d / 2 + 3) & (M != ROUTE)] = TERRE
        M[(abs(xx - x) < w / 2 - .1) & (abs(zz - z) < d / 2 - .1)] = VIDE
    M[(xx > -181) & (xx < -157) & (zz > -72) & (zz < -34)] = TROTTOIR                         # mini-golf : allées pavées
    M[(xx > -192) & (xx < -184) & (zz > -58) & (zz < -48)] = TROTTOIR
    M[(xx > -186) & (xx < -180) & (zz > -54.5) & (zz < -51.5)] = TROTTOIR
    for z in (-67, -53, -39):
        M[(abs(xx + 169) < 10) & (abs(zz - z) < 3)] = VIDE
    for z in (128, 164):
        M[(xx > 174) & (xx < 248) & (abs(zz - z) < 2.6) & (M != ROUTE)] = TERRE
    M[abs(zz - 119) < .4] = VIDE
    return M


def sols(M):
    C.place(0, 0)
    B = 8                                                                                   # dalles de 4 m au plus

    def rect(i0, j0, i1, j1, t):
        x0, x1, z0, z1 = X0 + j0 * P, X0 + j1 * P, Z0 + i0 * P, Z0 + i1 * P
        q = np.array([(x0, z0), (x1, z0), (x1, z1), (x0, z1)])
        n = .72 + .28 * bruit(q[:, 0], q[:, 1], 9) + .16 * (bruit(q[:, 0], q[:, 1], 31) - .5)
        if t == COUR:
            n = n * .86
        elif t in (HERBE, BOIS):
            n = .62 + .5 * bruit(q[:, 0], q[:, 1], 11) * bruit(q[:, 0], q[:, 1], 37) + .1
        C.face(MAT_SOL[t], [(a, HAUT_SOL[t], b) for a, b in q], (0, 1, 0), nuance=np.clip(n, 0, 1))
    for bi in range(0, M.shape[0], B):
        for bj in range(0, M.shape[1], B):
            S = M[bi:bi + B, bj:bj + B]
            if (S == S[0, 0]).all():
                if S[0, 0]:
                    rect(bi, bj, bi + S.shape[0], bj + S.shape[1], S[0, 0])
                continue
            pris = S == VIDE
            for i in range(S.shape[0]):
                for j in range(S.shape[1]):
                    if pris[i, j]:
                        continue
                    t, a, b = S[i, j], i + 1, j + 1
                    while b < S.shape[1] and S[i, b] == t and not pris[i, b]:
                        b += 1
                    while a < S.shape[0] and (S[a, j:b] == t).all() and not pris[a, j:b].any():
                        a += 1
                    pris[i:a, j:b] = True
                    rect(bi + i, bj + j, bi + a, bj + b, t)
    # bordures : là où un trottoir touche plus bas que lui
    T = M == TROTTOIR
    for di, dj, n in ((1, 0, (0, 0, 1)), (-1, 0, (0, 0, -1)), (0, 1, (1, 0, 0)), (0, -1, (-1, 0, 0))):
        V = np.roll(M, (-di, -dj), (0, 1))
        L = T & (V != TROTTOIR) & (V != VIDE)
        for a in range(L.shape[0] if di else L.shape[1]):
            ligne = L[a] if di else L[:, a]
            if not ligne.any():
                continue
            b = np.flatnonzero(np.diff(np.r_[0, ligne.astype(int), 0]))
            for s, e in zip(b[::2], b[1::2]):
                for s2 in range(s, e, 16):
                    e2 = min(e, s2 + 16)
                    c = (a + (1 if (di > 0 or dj > 0) else 0)) * P
                    if di:
                        x, z, w, d = X0 + (s2 + e2) / 2 * P, Z0 + c - n[2] * .07, (e2 - s2) * P, .16
                    else:
                        x, z, w, d = X0 + c - n[0] * .07, Z0 + (s2 + e2) / 2 * P, .16, (e2 - s2) * P
                    C.bloc("rue_bordure", x, -.03, z, w, .135, d, sans="bas")


def marquage(M):
    """Lignes blanches et passages piétons."""
    C.place(0, 0)

    def est(x, z):
        i, j = int((z - Z0) / P), int((x - X0) / P)
        return 0 <= i < M.shape[0] and 0 <= j < M.shape[1] and M[i, j] == ROUTE

    def trait(x, z, w, d):
        C.face("batiments_blanc", [(x - w / 2, .019, z - d / 2), (x + w / 2, .019, z - d / 2), (x + w / 2, .019, z + d / 2), (x - w / 2, .019, z + d / 2)], (0, 1, 0))
    for x, z, w, d in plan.routes:
        if min(w, d) < 6 or z > 224:
            continue
        h = w > d
        L, l = max(w, d), min(w, d)
        t = -L / 2 + 3
        while t < L / 2 - 3:
            px, pz = (x + t, z) if h else (x, z + t)
            ailleurs = any(o != (x, z, w, d) and abs(px - o[0]) < o[2] / 2 + 4 and abs(pz - o[1]) < o[3] / 2 + 4 for o in plan.routes)
            if est(px, pz) and not ailleurs:
                trait(px, pz, *((3, .14) if h else (.14, 3)))
            t += 7.5
        for o in plan.routes:                                                              # passage avant chaque croisement
            if o == (x, z, w, d) or (o[2] > o[3]) == h or min(o[2], o[3]) < 6:
                continue
            for s in (-1, 1):
                c = (o[0] if h else o[1]) + s * ((o[2] if h else o[3]) / 2 + 2.6)
                if abs(c - (x if h else z)) > L / 2 - 1.2:
                    continue
                for k in range(int(l / .95)):
                    e = -l / 2 + .55 + k * .95
                    if est(*((c, z + e) if h else (x + e, c))):
                        trait(*((c, z + e, 2.4, .5) if h else (x + e, c, .5, 2.4)))


def murs_de_ville(rng):
    """Murs du périmètre, barrages de l'armée : panneaux de béton, poteaux, barbelés."""
    for m, x, z, y, w, d, h, col, _ in plan.pieces:
        if m not in ("beton", "barrage") or h > 4.5 or max(w, d) < 17 or (m == "beton" and h != 3.3 and h != 4.4):
            continue
        long = max(w, d)
        axe = w > d
        n = max(1, int(round(long / 3.0)))
        for k in range(n):
            t = -long / 2 + (k + .5) * long / n
            px, pz = (x + t, z) if axe else (x, z + t)
            C.place(px, pz, 0 if axe else 90)
            C.bloc("ville_beton", 0, 0, 0, long / n - .02, h, .28 if m == "beton" else .5, sans="bas")
            C.bloc("ville_beton", long / n / 2, 0, 0, .34, h + .12, .55 if m == "beton" else .9, sans="bas")
            if m == "barrage" and h > 4:
                C.bloc("ville_beton", 0, 0, 0, long / n, .55, 1.5, sans="bas")
            if h > 3:
                for j in range(3):
                    C.cylindre("complexe_dark", (-long / n / 2, h + .18 + .16 * j, .08 * j), (long / n / 2, h + .18 + .16 * j, .08 * j), .012, 3, bouts=False)
                C.bloc("complexe_dark", long / n / 2, h + .1, .05, .04, .55, .04)
            if h > 3 and k % 9 == 4:
                for s in (-1, 1):
                    C.panneau("ZONE INTERDITE" if k % 2 else "RESTEZ CHEZ VOUS", 0, 2.1, s * (.19 if m == "beton" else .3), 1.8, .45, (0, 0, s))
    C.place(0, 0)


def conteneur(x, z, w, d, h, rng):
    """Conteneur maritime en tôle nervurée, portes et serrures au bout."""
    C.place(x, z, 0 if w > d else 90)
    L, l = max(w, d), min(w, d)
    m = rng.choice(["quartier_tole_kaki", "quartier_tole_rouge", "quartier_tole_bleu", "quartier_tole_grise", "quartier_tole_vert"])
    C.bloc(m, 0, .12, 0, L - .1, h - .24, l - .12)
    n = int(L / .3)
    for s in (-1, 1):
        for k in range(n):
            C.bloc(m, -L / 2 + .2 + k * (L - .4) / (n - 1), .2, s * (l / 2 - .045), .15, h - .4, .05, sans="haut bas")
        for y in (0, h - .14):
            C.bloc(m, 0, y, s * (l / 2 - .06), L, .14, .12)
        for e in (-1, 1):
            C.bloc(m, e * (L / 2 - .07), 0, s * (l / 2 - .07), .14, h, .14)
        C.bloc(m, L / 2, .15, s * l / 4, .06, h - .3, l / 2 - .1)
        for a in (.3, .75):
            C.cylindre("complexe_dark", (L / 2 + .06, .2, s * l / 2 * a), (L / 2 + .06, h - .2, s * l / 2 * a), .018, 6)
    C.place(0, 0)


def wagon(x, z):
    """Wagon de marchandises : châssis, essieux, planches, portes ouvertes au milieu."""
    C.place(x, z)
    C.bloc("complexe_dark", 0, .5, 0, 16, .1, 2.8)
    C.bloc("complexe_dark", 0, .28, 0, 15.6, .22, .3)
    C.face("maison_planches", [(-8, .605, -1.4), (8, .605, -1.4), (8, .605, 1.4), (-8, .605, 1.4)], (0, 1, 0))
    for a in (-6.6, -4.8, 4.8, 6.6):
        for s in (-1, 1):
            C.cylindre("souterrain_rust", (a, .46, s * .66), (a, .46, s * .8), .44, 16)
        C.cylindre("complexe_dark", (a, .46, -.7), (a, .46, .7), .07, 8)
    for s in (-1, 1):
        for a in (-4.5, 4.5):
            C.bloc("quartier_tole_rouge", a, .6, s * 1.33, 7, 2.5, .08)
            for k in range(6):
                C.bloc("complexe_dark", a - 3.4 + k * 1.36, .6, s * 1.4, .09, 2.5, .06)
        C.bloc("quartier_tole_rouge", s * 2.0, .65, 1.44 * s, 2.0, 2.3, .05)
        C.bloc("quartier_tole_rouge", s * 7.96, .6, 0, .08, 2.5, 2.66)
        for n in range(2):                                                                  # marches
            C.bloc("maison_planches", 0, .3 - .2 * n, s * (1.6 + .38 * n), 2.0, .06, .42)
            C.bloc("complexe_dark", 0, 0, s * (1.6 + .38 * n), 1.8, .3 - .2 * n, .06)
    C.bloc("quartier_tole_grise", 0, 3.1, 0, 16.1, .12, 2.86)
    C.bloc("quartier_tole_grise", 0, 3.2, 0, 16.1, .1, 1.6)
    C.objet("ph/wooden_crate_01", -5, .61, .6, 20)
    C.objet("ph/wooden_crate_01", 4.4, .61, -.6, 70)
    C.place(0, 0)


def voies():
    for z in (128, 164):
        C.place(211, z)
        C.face("coque_s_gravel", [(-37, .03, -1.7), (37, .03, -1.7), (37, .03, 1.7), (-37, .03, 1.7)], (0, 1, 0))
        for s in (-1, 1):
            C.face("coque_s_gravel", [(-37, .03, s * 1.7), (37, .03, s * 1.7), (37, -.03, s * 2.4), (-37, -.03, s * 2.4)], (0, 1, 0))
            C.bloc("souterrain_rust", 0, .06, s * .72, 73, .03, .14)
            C.bloc("souterrain_rust", 0, .09, s * .72, 73, .08, .03)
            C.bloc("kit_inox", 0, .17, s * .72, 73, .03, .07)
        for x in range(-36, 37, 1):
            C.bloc("maison_planches", x, .03, 0, .24, .06, 2.4, sans="bas")
        for e in (-1, 1):                                                                   # butoirs
            C.bloc("ville_beton", e * 37.4, 0, 0, .5, 1.1, 2.2)
            C.bloc("quartier_tole_rouge", e * 37.1, .6, 0, .1, .3, 2.0)
    for x in (186, 210, 234):
        for z in (128, 164):
            wagon(x, z)
    C.place(0, 0)


def mini_golf(rng):
    """Trois pistes : mêmes rebonds que ZParcours.h (bords à ±3 m, butoirs de la 2 et de la 3, trou à x = -160,4)."""
    for n, z in enumerate((-67, -53, -39)):
        C.place(-169, z)
        for i in range(10):
            for j in range(4):
                x0, z0 = -10 + i * 2, -3 + j * 1.5
                C.face("quartier_gazon", [(x0, .064, z0), (x0 + 2, .064, z0), (x0 + 2, .064, z0 + 1.5), (x0, .064, z0 + 1.5)], (0, 1, 0))
        for s in (-1, 1):                                                                   # bordures de brique coiffées de bois
            C.bloc("maison_brique", 0, -.02, s * 3.12, 20.6, .2, .24)
            C.bloc("quartier_bois_blanc", 0, .18, s * 3.12, 20.7, .06, .3)
            C.bloc("maison_brique", s * 10.12, -.02, 0, .24, .2, 6.0)
            C.bloc("quartier_bois_blanc", s * 10.12, .18, 0, .3, .06, 6.0)
        C.bloc("batiments_blanc", -8.6, .065, 0, .06, .004, 1.6)
        for k in range(16):                                                                 # trou, collerette
            a, b = k * math.pi / 8, (k + 1) * math.pi / 8
            C.face("quartier_noir", [(8.6, .068, 0), (8.6 + .2 * math.cos(a), .068, .2 * math.sin(a)), (8.6 + .2 * math.cos(b), .068, .2 * math.sin(b))], (0, 1, 0))
            C.face("batiments_blanc", [(8.6 + r * math.cos(t), .067, r * math.sin(t)) for r, t in ((.2, a), (.225, a), (.225, b), (.2, b))], (0, 1, 0))
        C.cylindre("batiments_blanc", (8.6, .06, 0), (8.6, 2.1, 0), .018, 6)
        m = ("ville_rouge", "batiments_bleu", "batiments_jaune")[n]
        for k in range(4):                                                                  # fanion ondulé
            a, b = k * .15, (k + 1) * .15
            f = lambda t: .05 * math.sin(t * 9)  # noqa: E731
            q = [(8.62 + a, 2.08, f(a)), (8.62 + b, 2.08, f(b)), (8.62 + b, 1.72, f(b)), (8.62 + a, 1.72, f(a))]
            C.face(m, q, (0, 0, 1))
            C.face(m, q, (0, 0, -1))
        C.bloc("maison_planches", -10.7, 0, 2.2, .09, 1.35, .09)
        C.bloc("maison_planches", -10.7, 0, 3.4, .09, 1.35, .09)
        C.panneau("TROU N° %d" % (n + 1), -10.76, 1.25, 2.8, 1.5, .38, (-1, 0, 0))
        C.objet("ph/painted_wooden_bench", -4 + n * 3, 0, 4.4, 180)
        C.objet("ph/planter_box_02", 6, 0, 4.2, 0)
    def butoir(x, za, zb, piste):
        C.place(-169 + x, piste)
        C.bloc("maison_brique", 0, .05, (za + zb) / 2, .14, .17, zb - za)
        C.bloc("quartier_bois_blanc", 0, .22, (za + zb) / 2, .2, .05, zb - za + .04)
    butoir(0, -.85, 2.95, -53)
    butoir(-3, -2.95, .35, -39)
    butoir(3, -.35, 2.95, -39)
    # piste 2 : le moulin, posé sur le butoir, la balle passe à gauche
    C.place(-169, -51.6)
    C.cylindre("maison_enduit", (0, .06, 0), (0, 2.5, 0), 1.15, 14, .8)
    C.cylindre("maison_tuiles", (0, 2.5, 0), (0, 3.35, 0), .98, 14, 0)
    fausse_fenetre(-1.0, 1.35, 0, .45, .6, (-1, 0, 0), 3)
    C.bloc("quartier_bois_rouge", -1.12, .06, .0, .08, 1.0, .6)
    C.cylindre("quartier_bois_brun", (-.7, 2.2, 0), (-1.15, 2.2, 0), .07, 8)
    for a in range(4):
        t = math.radians(20 + 90 * a)
        u, v = math.cos(t), math.sin(t)
        C.cylindre("quartier_bois_brun", (-1.12, 2.2, 0), (-1.12, 2.2 + 1.6 * v, 1.6 * u), .03, 5)
        q = [(-1.13, 2.2 + r * v + e * u, r * u - e * v) for r, e in ((.4, .02), (1.55, .02), (1.55, .36), (.4, .36))]
        C.face("batiments_sable", q, (-1, 0, 0))
        C.face("batiments_sable", [(x + .01, y, zz) for x, y, zz in q], (1, 0, 0))
    # piste 3 : petit château de brique, hors de la trajectoire
    C.place(-166, -35.1)
    for s in (-1, 1):
        C.cylindre("maison_brique", (s * 1.3, 0, 0), (s * 1.3, 1.9, 0), .45, 12)
        C.cylindre("maison_ardoise", (s * 1.3, 1.9, 0), (s * 1.3, 2.7, 0), .6, 12, 0)
    C.bloc("maison_brique", 0, 0, 0, 2.0, 1.3, .4)
    for k in range(4):
        C.bloc("maison_brique", -.75 + k * .5, 1.3, 0, .26, .22, .4)
    # kiosque du collègue
    C.place(-188, -53)
    for a in (-3, 3):
        for b in (-4, 4):
            C.bloc("maison_planches", a, 0, b, .18, 3.0, .18)
    toit_pente("maison_tuiles", 7, 9, 2.95, 1.5, .4, "maison_planches", "z")
    C.face("maison_planches", [(-3.1, .1, -4.1), (3.1, .1, -4.1), (3.1, .1, 4.1), (-3.1, .1, 4.1)], (0, 1, 0))
    C.bloc("maison_planches", -3, .1, 0, .1, 2.8, 8)
    for b in (-1, 1):
        C.bloc("maison_planches", -1.2, .1, b * 4, 3.6, 2.8, .1)
    comptoir(-.6, 0, .7, 4.4, "quartier_bois_vert", "maison_planches", 1.12)
    for k in range(7):                                                                      # clubs au râtelier
        C.cylindre("kit_inox", (-2.85, .5, -1.4 + k * .4), (-2.8, 1.45, -1.4 + k * .4), .009, 5)
        C.bloc("complexe_dark", -2.8, .44, -1.4 + k * .4, .12, .06, .03)
    C.panneau("LE PARCOURS DU COLLÈGUE", 3.5, 2.75, 0, 3.6, .9, (1, 0, 0))
    C.panneau("LOCATION DE CLUBS", -2.93, 2.2, 0, 2.4, .6, (1, 0, 0))
    C.objet("magasin/frigo", -2.2, .1, 3.2, 180)
    # guirlande d'ampoules entre le kiosque et les pistes, arche d'entrée
    C.place(-182.5, -53)
    for s in (-1, 1):
        C.bloc("quartier_bois_blanc", 0, 0, s * 2.2, .22, 3.0, .22)
        C.bloc("quartier_bois_blanc", 0, 3.0, s * 2.2, .34, .12, .34)
    C.panneau("MINI-GOLF", .0, 3.25, 0, 4.2, 1.05, (1, 0, 0), .14)
    C.panneau("MINI-GOLF", -.09, 3.25, 0, 4.2, 1.05, (-1, 0, 0), .04)
    for z0 in (-13, 0, 13):
        C.place(-179.5, -53 + z0)
        C.cylindre("maison_planches", (0, 0, 0), (0, 3.4, 0), .06, 6)
        C.cylindre("maison_planches", (21.5, 0, 0) if z0 else (21.5, 0, 4.2), (21.5, 3.4, 0) if z0 else (21.5, 3.4, 4.2), .06, 6)
        q = 4.2 if not z0 else 0
        pts = [(21.5 * k / 14, 3.35 - .9 * (1 - (k / 7 - 1) ** 2), q * k / 14) for k in range(15)]
        for a, b in zip(pts, pts[1:]):
            C.cylindre("quartier_noir", a, b, .008, 3, bouts=False)
            C.cylindre(rng.choice(["batiments_jaune", "ville_rouge", "batiments_blanc", "batiments_vert"]), (b[0], b[1] - .1, b[2]), (b[0], b[1] - .02, b[2]), .035, 6)
    C.place(0, 0)


def facades_au_loin(rng):
    """Au-delà du mur, la ville continue : immeubles pleins, hors d'atteinte. Au nord-ouest et au sud, des collines boisées."""
    exts = ["maison_enduit", "maison_brique", "maison_enduit_jaune", "maison_enduit_use", "maison_brique"]
    boutiques = ["COIFFURE", "PRESSING", "FLEURISTE", "PRIMEUR", "TABAC PRESSE", "CORDONNERIE", "ANTIQUITÉS", "HÔTEL DU BARRAGE", "CINÉMA LE BELVÉDÈRE", "BOUCHERIE"]

    def rangee(x0, z0, x1, z1, yaw):
        """De (x0, z0) à (x1, z1) ; yaw tourne la façade avant (-Z local) vers le jeu."""
        L = math.hypot(x1 - x0, z1 - z0)
        t = 0
        while t < L - 8:
            w = rng.uniform(10, 17)
            k = (t + w / 2) / L
            C.place(x0 + (x1 - x0) * k, z0 + (z1 - z0) * k, yaw)
            ext = rng.choice(exts)
            n = rng.randint(2, 4)
            y = 3.4
            d = 9
            C.bloc(ext, 0, 0, 0, w, y, d, sans="haut bas")
            y2 = y
            for e in range(n):
                C.bloc(ext, 0, y2, 0, w, 3, d, sans="haut bas z+")
                C.bloc("rue_bordure", 0, y2 - .1, -d / 2, w, .2, .3)
                nb = int(w // 2.6)
                for i in range(nb):
                    fausse_fenetre((i - (nb - 1) / 2) * (w - 1) / nb, y2 + .8, -d / 2, 1.1, 1.5, (0, 0, -1), rng.randrange(16))
                y2 += 3
            if rng.random() < .7:
                toit_pente(rng.choice(["maison_tuiles", "maison_ardoise"]), w, d, y2, 2.8, .25, ext)
                cheminee(w * .3, .6, y2 + 1.4, 2.2)
            else:
                toit_plat(w, d, y2, ext, rng)
            C.panneau(rng.choice(boutiques), 0, 2.9, -d / 2 - .1, min(w - 3, 5), min(w - 3, 5) / 4, (0, 0, -1))
            t += w + (0 if rng.random() < .75 else rng.uniform(1.5, 4))
    rangee(261, -80, 261, 190, 90)
    rangee(-205, 24, -205, 190, -90)
    rangee(134, -93, 252, -93, 180)
    C.place(0, 0)

    def colline(x0, z0, x1, z1, nx, nz, haut):
        xs, zs = np.linspace(x0, x1, nx + 1), np.linspace(z0, z1, nz + 1)
        X, Z = np.meshgrid(xs, zs)
        H = haut(X, Z)
        for i in range(nz):
            for j in range(nx):
                q = [(X[a, b], H[a, b], Z[a, b]) for a, b in ((i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j))]
                xz = np.array(q)
                C.face("quartier_sousbois", q, (0, 1, 0), nuance=np.clip(.5 + .5 * bruit(xz[:, 0], xz[:, 2], 17), 0, 1))
    pente = lambda k: np.clip(k / 60, 0, 1) ** 1.2 * 22  # noqa: E731
    colline(-330, -90, -199, 22, 22, 18, lambda X, Z: pente(-199 - X) * (.6 + .6 * bruit(X, Z, 34)) - .1)
    colline(-330, -200, -74, -87, 34, 18, lambda X, Z: pente(-87 - Z) * (.6 + .6 * bruit(X, Z, 34)) - .1)
    colline(-260, 317, 320, 430, 60, 16, lambda X, Z: pente(Z - 317) * (.5 + .6 * bruit(X, Z, 34)) * .55 - .1)
    for x0, x1, z0, z1 in ((255, 330, -100, 317), (-330, -199, 22, 317), (132, 330, -200, -87)):       # terrain nu
        for x in np.arange(x0, x1, 25):
            for z in np.arange(z0, z1, 25):
                C.face("quartier_herbe", [(x, -.05, z), (min(x + 25, x1), -.05, z), (min(x + 25, x1), -.05, min(z + 25, z1)), (x, -.05, min(z + 25, z1))], (0, 1, 0), nuance=.75)


def vie_de_rue(M, rng, layout):
    """Lampadaires, bancs, voitures abandonnées, poubelles, herbes et papiers. Rien devant une porte ni sur un point de fouille."""
    C.place(0, 0)
    acces = [(b["avant_x"], b["avant_z"]) for b in plan.butin]
    portes = [(x, z + s * (TAILLE[g][1] / 2 + 1.5)) for x, z, _, g in plan.sites for s in (-1, 1)]
    pris = []

    def libre(x, z, r):
        if any(math.hypot(x - a, z - b) < r + 1.6 for a, b in portes + acces) or any(math.hypot(x - a, z - b) < r + c for a, b, c in pris):
            return False
        return not any(abs(x - a) < TAILLE[g][0] / 2 + r + .35 and abs(z - b) < TAILLE[g][1] / 2 + r + .35 for a, b, _, g in plan.sites)

    def sol(x, z):
        i, j = int((z - Z0) / P), int((x - X0) / P)
        return M[i, j] if 0 <= i < M.shape[0] and 0 <= j < M.shape[1] else VIDE

    def poser(ident, x, z, yaw, r, y=None, e=1.0):
        if libre(x, z, r):
            t = sol(x, z)
            C.objet(ident, x, HAUT_SOL.get(t, 0) if y is None else y, z, yaw, e)
            pris.append((x, z, r))
            return True
        return False
    voit = ["ville/berline", "ville/citadine", "ville/compacte", "ville/coupe", "ville/familiale", "ville/monospace", "ville/pickup", "ville/suv", "ville/taxi", "ville/tout_terrain"]
    for x, z, w, d in plan.routes:
        h = w > d
        L, l = max(w, d), min(w, d)
        if z > 224 or (x < -78 and z == 0):
            continue
        for k in range(int(L // 22)):
            t = -L / 2 + 9 + k * 22
            s = 1 if k % 2 else -1
            px, pz = (x + t, z + s * (l / 2 + .7)) if h else (x + s * (l / 2 + .7), z + t)
            if sol(px, pz) == TROTTOIR:
                poser("ph/street_lamp_01", px, pz, 0 if h else 90, .4, e=1.2)
            u = t + rng.uniform(5, 9)
            s = -s
            px, pz = (x + u, z + s * (l / 2 - 1.25)) if h else (x + s * (l / 2 - 1.25), z + u)
            if l >= 6 and rng.random() < .62 and abs(u) < L / 2 - 4 and sol(px, pz) == ROUTE:
                ident = rng.choice(voit)
                poser(ident, px, pz, (90 if h else 0) + AXE_VOITURE.get(ident, 0) + rng.choice((0, 180)) + rng.uniform(-9, 9), 2.0)
            u = t + rng.uniform(10, 14)
            px, pz = (x + u, z + s * (l / 2 + 1.3)) if h else (x + s * (l / 2 + 1.3), z + u)
            if sol(px, pz) == TROTTOIR and rng.random() < .75:
                face = (180 if s > 0 else 0) if h else (-90 if s > 0 else 90)
                poser(*rng.choice([("ph/painted_wooden_bench", px, pz, face, .8), ("rue/poubelle_roulettes", px, pz, face, .6), ("rue/poubelle_roulettes2", px, pz, face, .6),
                                   ("ph/planter_box_02", px, pz, face, .8), ("ph/fire_hydrant", px, pz, face, .5), ("ph/utility_box_02", px, pz, face, .6), ("ph/trashbag", px, pz, face, .4)]))
    poser("ville/bus", 168.5, 96, 3, 2.2)
    poser("rue/abribus", 174.6, 74, -90, 1.6)
    poser("ville/ambulance", -98, 24.0, 90, 2.2)
    poser("ville/police", 150, 86, 80, 2.2)
    for x, z in ((-84, 208.6), (-20, 201), (90, 208.5), (170, 202)):
        poser(rng.choice(voit), x, z, 90 + rng.uniform(-20, 20), 2.0)
    # herbes entre les pavés et sur les pelouses, papiers dans les rues
    lots = collections.defaultdict(list)
    herbe = [m for m in layout["multiples"] if m["nom"].startswith("herbe_")]
    papier = [m for m in layout["multiples"] if m["nom"].startswith("papier_")]
    buis = [m for m in layout["multiples"] if m["nom"] in ("serie_m005", "serie_m006", "serie_m007", "serie_m009", "serie_m011", "serie_m012")]
    routes_p = [r for r in plan.routes]
    n = 0
    while n < 4200:
        x, z = rng.uniform(X0 + 1, X1 - 1), rng.uniform(Z0 + 1, Z1 - 1)
        t = sol(x, z)
        if t == VIDE or (t in (ROUTE, COUR, TROTTOIR) and rng.random() > .12) or (-182 < x < -156 and -73 < z < -33):
            continue
        if any(abs(x - a) < TAILLE[g][0] / 2 + .4 and abs(z - b) < TAILLE[g][1] / 2 + .4 for a, b, _, g in plan.sites):
            continue
        n += 1
        k = rng.random()
        e = rng.uniform(.7, 1.35)
        a = rng.uniform(0, 2 * math.pi)
        c, s = math.cos(a) * e, math.sin(a) * e
        y = HAUT_SOL[t]
        if t in (HERBE, BOIS, TERRE) and k < .1 and buis:
            m = rng.choice(buis)
        elif t in (ROUTE, COUR, TROTTOIR) and k < .55:
            m, y = rng.choice(papier), y + .006
        else:
            m = rng.choice(herbe)
        lots[m["fichier"]].append([round(q, 4) for q in (c, 0, -s, 0, e, 0, s, 0, c, x, y, z)])
    del routes_p
    return lots


# ============================================================================================= assemblage
AXE_VOITURE = {}


def gabarits(layout, ids):
    for i in ids:
        q = [at["POSITION"] for _, at, _ in lire_libre(os.path.join(CARTE, layout["modeles"][i]["fichier"]))]
        q = np.concatenate(q)
        GABARITS[i] = (q.min(0), q.max(0))
        if i.startswith("ville/"):
            # longueur selon X ou en biais : l'analyse en composantes principales donne l'axe
            p = q[:, [0, 2]] - q[:, [0, 2]].mean(0)
            v = np.linalg.svd(p[:: max(1, len(p) // 4000)], full_matrices=False)[2][0]
            AXE_VOITURE[i] = -math.degrees(math.atan2(v[0], v[1]))


def lire_libre(chemin):
    """Positions d'un modèle, transformations des nœuds comprises."""
    from reparer_carte import lire_glb, TYPES, COMP
    d, b = lire_glb(chemin)
    out = []

    def acc(i):
        a = d["accessors"][i]
        v = d["bufferViews"][a["bufferView"]]
        n, t = COMP[a["type"]], np.dtype(TYPES[a["componentType"]])
        pas = v.get("byteStride", n * t.itemsize)
        o = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        brut = np.frombuffer(b, np.uint8, pas * (a["count"] - 1) + n * t.itemsize, o)
        idx = np.arange(a["count"])[:, None] * pas + np.arange(n * t.itemsize)
        return brut[idx].copy().view(t).reshape(-1, n)

    def visite(i, M):
        n = d["nodes"][i]
        if "matrix" in n:
            L = np.array(n["matrix"], float).reshape(4, 4).T
        else:
            L = np.eye(4)
            x, y, z, w = n.get("rotation", (0, 0, 0, 1))
            R = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                          [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
            L[:3, :3] = R * np.array(n.get("scale", (1, 1, 1)))
            L[:3, 3] = n.get("translation", (0, 0, 0))
        M = M @ L
        if "mesh" in n:
            for pr in d["meshes"][n["mesh"]]["primitives"]:
                p = acc(pr["attributes"]["POSITION"]).astype(float)
                out.append(("", {"POSITION": p @ M[:3, :3].T + M[:3, 3]}, None))
        for c in n.get("children", ()):
            visite(c, M)
    for r in d["scenes"][d.get("scene", 0)]["nodes"]:
        visite(r, np.eye(4))
    return out


def principal():
    plan.plan()
    chemin = os.path.join(CARTE, "layout_ue.json")
    layout = json.load(open(chemin, encoding="utf-8"))
    layout["morceaux"] = [m for m in layout["morceaux"] if m["groupe"] != G]
    layout["poses"] = [p for p in layout["poses"] if p["groupe"] != G]
    layout["multiples"] = [m for m in layout["multiples"] if m["groupe"] != G]
    layout["lumieres"] = [m for m in layout["lumieres"] if m["groupe"] != G]
    dossier = os.path.join(CARTE, "morceaux")
    for f in os.listdir(dossier):
        if f.startswith("quartiers_"):
            os.remove(os.path.join(dossier, f))
    src = open(os.path.abspath(__file__), encoding="utf-8").read()
    gabarits(layout, [i for i in layout["modeles"] if '"%s"' % i in src] + ["ph/planter_box_01", "ph/planter_box_02"])

    familles = [maison, usine, commerce, gare, cabane, militaire]
    rangs = collections.Counter()
    for k, (x, z, nom, g) in enumerate(plan.sites):
        rng = random.Random(1000 + k)
        C.place(x, z, lot=(int(math.floor(x / CASE)), int(math.floor(z / CASE))))
        i = rangs[g]
        rangs[g] += 1
        if nom == "Cabane":
            i = 0
        familles[g](i, nom, rng)
        C.place(x, z, lot=C.lot)
        w, d = TAILLE[g]
        for b in plan.butin[4 * k:4 * k + 4]:
            if nom == "Horlogerie" and "coffre" in b["nom"]:
                continue
            sx = -1 if b["x"] < x else 1
            if nom == "Bijouterie" and "coffre" in b["nom"]:
                coffre_fort(b["x"] - x, b["z"] - z, sx)
            else:
                point_de_fouille(b["sorte"], b["x"] - x, b["z"] - z, sx, g)
    rng = random.Random(77)
    M = carte_des_sols()
    sols(M)
    marquage(M)
    murs_de_ville(rng)
    voies()
    mini_golf(rng)
    for m, x, z, y, w, d, h, col, _ in plan.pieces:
        if m == "kaki" and h > 2.6 and w > 11:
            conteneur(x, z, w, d, h, rng)
        elif m == "barrage" and h == 2:                                                      # sacs de sable et blocs du poste sud
            C.place(x, z)
            C.bloc("ville_beton", 0, 0, 0, .6, 2.0, 18)
            for k in range(6):
                C.bloc("ville_beton", 0, 0, -7.5 + k * 3, 1.2, .5, 2.9)
        elif m == "kaki" and w == 3:                                                         # abris de camping : tentes
            C.place(x, z, 20)
            C.face("batiments_sable", [(-1.6, 0, -1.6), (-1.6, 0, 1.6), (0, 1.7, 1.6), (0, 1.7, -1.6)], (-1, 1, 0))
            C.face("batiments_sable", [(1.6, 0, -1.6), (1.6, 0, 1.6), (0, 1.7, 1.6), (0, 1.7, -1.6)], (1, 1, 0))
            for s in (-1, 1):
                for v in (-1, 1):
                    C.face("batiments_sable", [(-1.6, 0, s * 1.6), (1.6, 0, s * 1.6), (0, 1.7, s * 1.6)], (0, 0, v))
    facades_au_loin(rng)
    lots = vie_de_rue(M, rng, layout)

    C.place(0, 0)
    tris = 0
    for (i, j), mats in sorted(C.faces.items()):
        prims = []
        for m, fs in sorted(mats.items()):
            pos, nor, uv, coul, idx, n = [], [], [], [], [], 0
            for p, q, u, c in fs:
                pos.append(p); nor.append(q); uv.append(u)  # noqa: E702
                if c is not None:
                    coul.append(c)
                idx += [(n, n + a, n + a + 1) for a in range(1, len(p) - 1)]
                n += len(p)
            at = {"POSITION": np.concatenate(pos).astype(np.float32), "NORMAL": np.concatenate(nor).astype(np.float32), "TEXCOORD_0": np.concatenate(uv).astype(np.float32)}
            at["NORMAL"] /= np.maximum(np.linalg.norm(at["NORMAL"], axis=1, keepdims=True), 1e-9)
            if coul:
                c = np.concatenate(coul)
                at["COLOR_0"] = np.stack([c, c, c, np.ones_like(c)], 1).astype(np.float32)
            prims.append(["ZM_" + m, at, np.array(idx, np.uint32)])
            tris += len(idx)
        nom = "quartiers_%d_%d" % (i, j)
        ecrire(os.path.join(dossier, nom + ".glb"), prims)
        layout["morceaux"].append({"fichier": "morceaux/%s.glb" % nom, "groupe": G, "matieres": sorted(mats), "ok": True,
                                   "sommets": sum(len(p[1]["POSITION"]) for p in prims)})
    layout["poses"] += C.poses
    layout["lumieres"] += C.lumieres
    for k, (f, poses) in enumerate(sorted(lots.items())):
        layout["multiples"].append({"fichier": f, "groupe": G, "nom": "quartiers_" + os.path.basename(f)[:-4], "poses": poses})
    layout["stats"].update(multi=len(layout["multiples"]), multi_inst=sum(len(m["poses"]) for m in layout["multiples"]), instances=len(layout["poses"]),
                           lumieres=len(layout["lumieres"]))
    with open(chemin, "w", encoding="utf-8") as f:
        f.write(texte_layout(layout))
    print(len(C.faces), "morceaux,", tris, "triangles,", len(C.poses), "meubles et objets,", sum(map(len, lots.values())), "herbes et papiers,", len(C.lumieres), "lampes")


if __name__ == "__main__":
    principal()
