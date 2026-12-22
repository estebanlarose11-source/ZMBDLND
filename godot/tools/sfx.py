#!/usr/bin/env python3
"""Fabrique tous les sons du jeu (aucun enregistrement d'un autre jeu : tout est synthétisé ici, numpy + scipy).

Armes : chaque tir est fait de couches, comme un vrai bruitage de film :
  - le claquement supersonique de la balle (onde en N) pour les fusils et pistolets-mitrailleurs rapides,
  - le souffle de la bouche du canon (bruit très court, très fort, saturé),
  - le « boum » grave (une sinusoïde qui plonge), le corps (bruit grave qui s'éteint),
  - la mécanique de l'arme (culasse, glissière, pompe : petits chocs de métal aux fréquences propres),
  - la réverbération d'un bunker en béton (réponse impulsionnelle fabriquée : premières réflexions, queue
    qui s'éteint plus vite dans les aigus) et deux échos de couloir.
4 versions par arme (jamais deux tirs identiques).
Zombies : voix fabriquées (source glottique irrégulière + formants qui glissent + raclement), grognements, cris,
attaques, râles. Pas, impacts, douilles, portes, courant, caisse mystère, ambiance du bunker, musique du titre.

    python3 godot/tools/sfx.py          → godot/assets/sfx/*.wav (+ .ogg pour les boucles)
"""
import os
import subprocess
import wave

import numpy as np
import scipy.signal as ss

SR = 48000
OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'sfx')
os.makedirs(OUT, exist_ok=True)
R = np.random.default_rng(1940)


# ------------------------------------------------------------------ outils
def N(d):
    return int(round(d * SR))


def tt(n):
    return np.arange(n) / SR


def noise(n, rng=None):
    return (rng or R).standard_normal(n)


def sos(kind, f, order=2):
    if kind == 'band':
        return ss.butter(order, f, btype='band', fs=SR, output='sos')
    return ss.butter(order, f, btype=kind, fs=SR, output='sos')


def lp(x, f, o=2):
    return ss.sosfilt(sos('low', min(f, SR * 0.45), o), x)


def hp(x, f, o=2):
    return ss.sosfilt(sos('high', f, o), x)


def bp(x, lo, hi, o=2):
    return ss.sosfilt(sos('band', [lo, min(hi, SR * 0.45)], o), x)


def peaking(x, f, q, db):
    a = 10 ** (db / 40)
    w = 2 * np.pi * f / SR
    al = np.sin(w) / (2 * q)
    b = [1 + al * a, -2 * np.cos(w), 1 - al * a]
    d = [1 + al / a, -2 * np.cos(w), 1 - al / a]
    return ss.lfilter(b, d, x)


def shelf_low(x, f, db):
    a = 10 ** (db / 40)
    w = 2 * np.pi * f / SR
    s = 1.0
    al = np.sin(w) / 2 * np.sqrt((a + 1 / a) * (1 / s - 1) + 2)
    c = np.cos(w)
    b = [a * ((a + 1) - (a - 1) * c + 2 * np.sqrt(a) * al), 2 * a * ((a - 1) - (a + 1) * c), a * ((a + 1) - (a - 1) * c - 2 * np.sqrt(a) * al)]
    d = [(a + 1) + (a - 1) * c + 2 * np.sqrt(a) * al, -2 * ((a - 1) + (a + 1) * c), (a + 1) + (a - 1) * c - 2 * np.sqrt(a) * al]
    return ss.lfilter(b, d, x)


def sat(x, drive):
    return np.tanh(x * drive) / np.tanh(drive)


def env(n, a, d, shape=1.0):
    """Attaque linéaire de a secondes, puis décroissance exponentielle (constante d)."""
    t = tt(n)
    e = np.exp(-np.maximum(t - a, 0) / d) ** shape
    if a > 0:
        e = np.where(t < a, t / a, e)
    return e


def place(buf, x, at):
    i = N(at)
    if i >= len(buf):
        return buf
    m = min(len(x), len(buf) - i)
    buf[i:i + m] += x[:m]
    return buf


def fade(x, fin=0.002, fout=0.02):
    x = x.copy()
    a, b = N(fin), N(fout)
    if a:
        x[:a] *= np.linspace(0, 1, a)
    if b:
        x[-b:] *= np.linspace(1, 0, b) ** 2
    return x


def smooth_noise(n, rate, rng=None):
    """Bruit lent (variations douces à environ `rate` Hz)."""
    k = max(2, int(n / SR * rate) + 2)
    pts = (rng or R).standard_normal(k)
    return np.interp(np.linspace(0, k - 1, n), np.arange(k), pts)


def modal(n, freqs, decays, amps, rng=None):
    """Choc de métal : somme de sinusoïdes amorties aux fréquences propres (non harmoniques)."""
    t = tt(n)
    x = np.zeros(n)
    for f, d, a in zip(freqs, decays, amps):
        ph = (rng or R).uniform(0, 2 * np.pi)
        x += a * np.sin(2 * np.pi * f * t + ph) * np.exp(-t / d)
    return x


def click(n, f0, decay, rng=None, ratios=(1, 1.71, 2.43, 3.13, 4.37, 5.66)):
    rng = rng or R
    fs = [f0 * r * rng.uniform(0.97, 1.03) for r in ratios]
    ds = [decay * rng.uniform(0.6, 1.2) / (1 + i * 0.35) for i in range(len(ratios))]
    am = [rng.uniform(0.4, 1.0) / (1 + i * 0.25) for i in range(len(ratios))]
    x = modal(n, fs, ds, am, rng)
    x += hp(noise(n, rng), 2500) * env(n, 0.0002, 0.0015) * 0.8
    return x


def norm(x, peak=0.95):
    m = np.max(np.abs(x)) + 1e-12
    return x * (peak / m)


# ------------------------------------------------------------------ réverbération du bunker
def ir_bunker(rt60=1.3, length=None, er_gain=0.7, seed=7, small=False):
    rng = np.random.default_rng(seed)
    length = length or rt60 * 1.25
    n = N(length)
    t = tt(n)
    chans = []
    for ch in range(2):
        w = rng.standard_normal(n)
        lo = lp(w, 400)
        mi = bp(w, 400, 3000)
        hi = hp(w, 3000)
        late = (lo * np.exp(-6.91 * t / (rt60 * 1.2)) + mi * np.exp(-6.91 * t / rt60) * 0.8
                + hi * np.exp(-6.91 * t / (rt60 * 0.38)) * 0.55)
        late *= 1 - np.exp(-t / (0.006 if small else 0.014))
        er = np.zeros(n)
        taps = 8 if small else 14
        for k in range(taps):
            d = rng.uniform(0.003, 0.018 if small else 0.048)
            g = rng.uniform(0.25, 1.0) * (1 - d / 0.06) * (1 if rng.random() < 0.5 else -1)
            i = N(d)
            if i < n:
                er[i] += g
        er = lp(er, 6000)
        # échos des couloirs (béton) : deux retours plus loin, plus sourds
        if not small:
            for d, g in ((0.085 + ch * 0.011, 0.35), (0.165 + ch * 0.017, 0.2), (0.26 + ch * 0.009, 0.1)):
                i = N(d)
                if i < n:
                    er[i] += g
            er = er + lp(er, 2500) * 0.0
        x = er * er_gain + late * 0.08
        chans.append(x)
    ir = np.stack(chans)
    ir /= np.sqrt(np.sum(ir ** 2) / 2)
    return ir


IR_BIG = ir_bunker(1.6, seed=11)
IR_MID = ir_bunker(1.1, seed=12)
IR_SMALL = ir_bunker(0.55, seed=13, small=True)
IR_ROOM = ir_bunker(0.35, seed=14, small=True)


def verb(dry, ir, wet, dur=None, width=1.0, pre_lp=9000):
    """Sec au centre + réverbération stéréo. Renvoie (2, n)."""
    n = len(dry) + ir.shape[1]
    if dur:
        n = N(dur)
    src = lp(dry, pre_lp)
    w = np.stack([ss.fftconvolve(src, ir[c])[:n] for c in range(2)])
    out = np.zeros((2, n))
    m = min(len(dry), n)
    d = 0.00025 * width
    out[0, :m] += dry[:m]
    sh = N(d)
    out[1, sh:m] += dry[:m - sh] if sh else dry[:m]
    out += w * wet
    out[:, -N(0.08):] *= np.linspace(1, 0, N(0.08)) ** 2
    return out


# ------------------------------------------------------------------ écriture
def write(name, x, peak=0.95):
    x = np.asarray(x, dtype=np.float64)
    x = norm(x, peak)
    path = os.path.join(OUT, name + '.wav')
    if x.ndim == 1:
        data = (np.clip(x, -1, 1) * 32767).astype('<i2').tobytes()
        ch = 1
    else:
        data = (np.clip(x.T, -1, 1) * 32767).astype('<i2').tobytes()
        ch = 2
    with wave.open(path, 'wb') as w:
        w.setnchannels(ch)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data)
    return path


def write_ogg(name, x, peak=0.9):
    p = write(name, x, peak)
    o = os.path.join(OUT, name + '.ogg')
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', p, '-c:a', 'libvorbis', '-q:a', '6', o], check=True)
    os.remove(p)


# ------------------------------------------------------------------ armes
def n_wave(n, dur, rng):
    """Claquement de la balle qui passe le mur du son : onde en N très courte."""
    m = max(4, N(dur))
    w = np.linspace(1, -1, m)
    x = np.zeros(n)
    x[:m] = w
    x = hp(x, 700)
    return x


def mech_action(n, kind, rng):
    """Bruit de la mécanique juste après le tir."""
    x = np.zeros(n)
    if kind == 'slide':          # glissière du pistolet : recule et revient
        place(x, click(N(0.05), 2600, 0.012, rng), 0.0)
        place(x, click(N(0.06), 1900, 0.018, rng) * 0.9, 0.018)
    elif kind == 'bolt_light':   # culasse légère (pistolet-mitrailleur rapide)
        place(x, click(N(0.04), 2300, 0.01, rng), 0.0)
        place(x, click(N(0.04), 1700, 0.012, rng) * 0.6, 0.011)
    elif kind == 'bolt_heavy':   # culasse lourde
        place(x, click(N(0.06), 1400, 0.02, rng) * 1.1, 0.0)
        place(x, click(N(0.06), 1100, 0.025, rng) * 0.8, 0.02)
    elif kind == 'mg':           # culasse et bande de la mitrailleuse
        place(x, click(N(0.03), 2100, 0.008, rng), 0.0)
        place(x, click(N(0.03), 3100, 0.006, rng) * 0.5, 0.006)
    return x


def bolt_cycle(rng):
    """Fusil à verrou : lever, tirer, pousser, abaisser (environ 0,45 s)."""
    n = N(0.6)
    x = np.zeros(n)
    place(x, click(N(0.05), 1600, 0.014, rng) * 0.8, 0.0)
    s = bp(noise(N(0.12), rng), 1200, 5000) * env(N(0.12), 0.02, 0.05) * 0.35
    place(x, s, 0.06)
    place(x, click(N(0.05), 2200, 0.012, rng) * 0.6, 0.17)
    place(x, bp(noise(N(0.1), rng), 1000, 4500) * env(N(0.1), 0.015, 0.04) * 0.3, 0.24)
    place(x, click(N(0.07), 1300, 0.02, rng) * 1.0, 0.33)
    place(x, click(N(0.05), 1800, 0.016, rng) * 0.7, 0.4)
    return x


def pump_cycle(rng):
    n = N(0.5)
    x = np.zeros(n)
    sc = bp(noise(N(0.09), rng), 700, 3500) * env(N(0.09), 0.01, 0.04) * 0.5
    place(x, sc, 0.0)
    place(x, click(N(0.07), 900, 0.025, rng) * 1.1, 0.08)
    place(x, sc * 0.8, 0.17)
    place(x, click(N(0.08), 1200, 0.03, rng) * 1.3, 0.25)
    return x


def gunshot(p, seed):
    rng = np.random.default_rng(seed)
    j = lambda v, k=0.06: v * rng.uniform(1 - k, 1 + k)
    n = N(p['len'])
    t = tt(n)
    dry = np.zeros(n)
    # souffle de la bouche du canon : bruit, attaque immédiate, très court
    bl = noise(n, rng) * env(n, 0.00015, j(p['blast']))
    bl = peaking(bl, j(p['blast_f']), 0.8, 6) + hp(bl, 4000) * 0.4
    dry += bl * p['blast_amp']
    # claquement supersonique
    if p.get('nw'):
        dry += n_wave(n, j(p['nw']), rng) * p.get('nw_amp', 1.6)
    # boum grave : sinusoïde qui plonge
    f = p['f1'] + (j(p['f0']) - p['f1']) * np.exp(-t / 0.025)
    ph = 2 * np.pi * np.cumsum(f) / SR
    boom = (np.sin(ph) + 0.25 * np.sin(2 * ph)) * env(n, 0.0008, j(p['boom'], 0.1))
    dry += boom * p['boom_amp']
    # corps : bruit grave qui s'éteint
    body = lp(noise(n, rng), j(p['body_lp'])) * env(n, 0.0005, j(p['body'], 0.1))
    dry += body * p['body_amp']
    # résonance du métal de l'arme
    dry += bp(noise(n, rng), p.get('ring', 2400) * 0.85, p.get('ring', 2400) * 1.15) * env(n, 0.0003, 0.006) * 0.6
    dry = sat(dry * p.get('gain', 1.0), p['drive'])
    dry = shelf_low(dry, 120, p.get('sub', 4))
    # mécanique
    if p.get('mech'):
        dry += mech_action(n, p['mech'], rng) * p.get('mech_amp', 0.12)
    out = verb(dry, p.get('ir', IR_MID), p['wet'], dur=p['len'])
    if p.get('cycle'):
        c = p['cycle'](rng) * p.get('cycle_amp', 0.18)
        cc = verb(c, IR_SMALL, 0.25, dur=len(c) / SR)
        for ch in range(2):
            place(out[ch], cc[ch], p['cycle_at'])
    return out


GUNS = {
    # armes de 2026 : détonation plus sèche (claquement aigu de la balle), moins de « boum » que les armes de 1944
    'xd': dict(len=1.15, blast=0.0032, blast_f=2400, blast_amp=1.0, nw=0.00022, nw_amp=1.2, f0=240, f1=72, boom=0.028, boom_amp=0.85,
               body_lp=2800, body=0.026, body_amp=0.85, drive=2.7, mech='slide', mech_amp=0.15, wet=0.42, ir=IR_MID, ring=3200),
    'deagle': dict(len=1.7, blast=0.0048, blast_f=1700, blast_amp=1.1, nw=0.0004, nw_amp=1.7, f0=150, f1=46, boom=0.065, boom_amp=1.35,
                   body_lp=2200, body=0.06, body_amp=1.15, drive=3.8, mech='slide', mech_amp=0.17, wet=0.46, ir=IR_BIG, ring=2200, sub=6),
    'kdw': dict(len=0.85, blast=0.003, blast_f=2500, blast_amp=1.0, nw=0.00026, nw_amp=1.3, f0=185, f1=62, boom=0.03, boom_amp=0.9,
                body_lp=2900, body=0.026, body_amp=0.85, drive=3.0, mech='bolt_light', mech_amp=0.12, wet=0.3, ir=IR_MID, ring=3100),
    'scorpion': dict(len=0.8, blast=0.0026, blast_f=2800, blast_amp=1.0, nw=0.00024, nw_amp=1.3, f0=200, f1=66, boom=0.026, boom_amp=0.8,
                     body_lp=3200, body=0.022, body_amp=0.8, drive=3.0, mech='bolt_light', mech_amp=0.12, wet=0.28, ir=IR_MID, ring=3500),
    'm4a1': dict(len=1.1, blast=0.0032, blast_f=2400, blast_amp=1.0, nw=0.00038, nw_amp=1.7, f0=170, f1=56, boom=0.04, boom_amp=1.05,
                 body_lp=2800, body=0.036, body_amp=0.95, drive=3.3, mech='bolt_light', mech_amp=0.1, wet=0.34, ir=IR_MID, ring=2700),
    'ak74': dict(len=1.25, blast=0.0038, blast_f=2100, blast_amp=1.0, nw=0.00042, nw_amp=1.8, f0=150, f1=50, boom=0.05, boom_amp=1.2,
                 body_lp=2500, body=0.05, body_amp=1.05, drive=3.5, mech='bolt_heavy', mech_amp=0.12, wet=0.36, ir=IR_BIG, ring=2300, sub=6),
    'm134': dict(len=0.6, blast=0.0024, blast_f=2700, blast_amp=1.0, nw=0.00032, nw_amp=1.6, f0=160, f1=55, boom=0.026, boom_amp=1.0,
                 body_lp=3400, body=0.022, body_amp=0.95, drive=4.2, mech='mg', mech_amp=0.08, wet=0.24, ir=IR_MID, ring=3000),
    'sniper': dict(len=2.4, blast=0.0045, blast_f=1900, blast_amp=1.05, nw=0.0006, nw_amp=2.3, f0=110, f1=38, boom=0.085, boom_amp=1.4,
                   body_lp=2300, body=0.085, body_amp=1.2, drive=4.0, wet=0.46, ir=IR_BIG, ring=1800, sub=7,
                   cycle=bolt_cycle, cycle_at=0.55, cycle_amp=0.18),
    'spas12': dict(len=1.8, blast=0.0075, blast_f=1200, blast_amp=1.1, f0=95, f1=34, boom=0.095, boom_amp=1.5,
                    body_lp=1600, body=0.08, body_amp=1.3, drive=4.2, mech='bolt_heavy', mech_amp=0.14, wet=0.42, ir=IR_BIG, ring=1400, sub=8),
    'saiga': dict(len=1.7, blast=0.007, blast_f=1300, blast_amp=1.1, nw=0.0003, nw_amp=1.2, f0=100, f1=36, boom=0.085, boom_amp=1.45,
                  body_lp=1800, body=0.075, body_amp=1.25, drive=4.2, mech='bolt_heavy', mech_amp=0.14, wet=0.4, ir=IR_BIG, ring=1600, sub=8),
}
LEVEL = {'xd': 0.82, 'deagle': 0.97, 'kdw': 0.8, 'scorpion': 0.78, 'm4a1': 0.88, 'ak74': 0.93, 'm134': 0.9, 'sniper': 0.97,
         'spas12': 0.97, 'saiga': 0.96, 'fulg': 0.85, 'souffleur': 0.9}


def fulgurant(seed):
    """Le Fulgurant : décharge électrique (sifflement qui plonge, crépitement, coup de tonnerre sourd)."""
    rng = np.random.default_rng(seed)
    n = N(1.4)
    t = tt(n)
    f = 1900 * np.exp(-t / 0.08) + 110
    ph = 2 * np.pi * np.cumsum(f) / SR
    saw = 2 * ((ph / (2 * np.pi)) % 1) - 1
    x = lp(saw, 6000) * env(n, 0.001, 0.12) * 0.5
    f2 = 700 * np.exp(t / 0.12)
    f2 = np.minimum(f2, 3000)
    sq = np.sign(np.sin(2 * np.pi * np.cumsum(f2) / SR)) * env(n, 0.001, 0.07) * 0.15
    cr = np.zeros(n)
    for k in range(120):
        at = abs(rng.normal(0, 0.12))
        place(cr, hp(noise(N(0.004), rng), 2000) * rng.uniform(0.2, 1) * np.exp(-at / 0.2), at)
    th = lp(noise(n, rng), 160) * env(n, 0.005, 0.25) * 2.5
    th += np.sin(2 * np.pi * (70 * np.exp(-t / 0.2) + 35) * t) * env(n, 0.002, 0.2) * 0.9
    dry = sat(x + sq + cr * 0.7 + th, 2.0)
    return verb(dry, IR_BIG, 0.4, dur=1.4)


def souffleur(seed):
    """Le Souffleur : coup sourd de la turbine, puis bourrasque qui part au loin dans les couloirs."""
    rng = np.random.default_rng(seed)
    n = N(2.4)
    t = tt(n)
    th = np.sin(2 * np.pi * np.cumsum(95 * np.exp(-t / 0.15) + 28) / SR) * env(n, 0.003, 0.25) * 1.4
    puff = lp(noise(n, rng), 900) * env(n, 0.001, 0.06) * 1.2
    gust = noise(n, rng)
    # bourrasque : bande de bruit qui monte puis redescend (le vent qui file)
    out = np.zeros(n)
    blk = 512
    zi = None
    for i in range(0, n, blk):
        k = t[i]
        fc = 380 + 2600 * (1 - np.exp(-k / 0.25)) * np.exp(-max(k - 0.35, 0) / 0.6)
        b, a = ss.iirpeak(min(fc, 20000), 1.2, fs=SR)
        if zi is None:
            zi = ss.lfilter_zi(b, a) * 0
        y, zi = ss.lfilter(b, a, gust[i:i + blk], zi=zi)
        out[i:i + blk] = y
    out *= env(n, 0.03, 0.55) * 1.6
    hiss = hp(noise(n, rng), 3000) * env(n, 0.01, 0.3) * 0.25
    clank = click(N(0.1), 900, 0.04, rng) * 0.5
    dry = sat(th + puff + out + hiss, 1.6)
    place(dry, clank, 0.0)
    return verb(dry, IR_BIG, 0.5, dur=2.4)


# ------------------------------------------------------------------ rechargements et mécanique
def scrape(d, lo, hi, a, dd, rng):
    n = N(d)
    return bp(noise(n, rng), lo, hi) * env(n, a, dd)


def small_room(x, wet=0.22):
    return verb(x, IR_SMALL, wet, dur=len(x) / SR + 0.4)


def make_reloads():
    rng = np.random.default_rng(3)
    for k in range(3):
        n = N(0.25)
        x = np.zeros(n)
        place(x, click(N(0.05), 2100, 0.012, rng) * 0.8, 0.0)
        place(x, scrape(0.12, 1500, 5000, 0.01, 0.04, rng) * 0.5, 0.02)
        write(f'mag_out_{k}', small_room(x))
        x = np.zeros(n)
        place(x, scrape(0.06, 1200, 4500, 0.005, 0.02, rng) * 0.4, 0.0)
        place(x, lp(noise(N(0.04), rng), 400) * env(N(0.04), 0.0005, 0.01) * 0.8, 0.05)
        place(x, click(N(0.06), 1500, 0.018, rng) * 1.0, 0.05)
        place(x, click(N(0.04), 2600, 0.01, rng) * 0.5, 0.062)
        write(f'mag_in_{k}', small_room(x))
    # pistolet : glissière
    for k in range(2):
        x = np.zeros(N(0.3))
        place(x, scrape(0.07, 1500, 5000, 0.02, 0.03, rng) * 0.5, 0.0)
        place(x, click(N(0.06), 2000, 0.02, rng), 0.08)
        place(x, click(N(0.05), 2800, 0.012, rng) * 0.6, 0.095)
        write(f'slide_{k}', small_room(x))
    # pistolet-mitrailleur : levier d'armement
    for k in range(2):
        x = np.zeros(N(0.35))
        place(x, scrape(0.1, 1000, 4000, 0.03, 0.04, rng) * 0.5, 0.0)
        place(x, click(N(0.05), 1500, 0.015, rng) * 0.8, 0.1)
        place(x, click(N(0.07), 1200, 0.025, rng) * 1.1, 0.18)
        write(f'charge_{k}', small_room(x))
    write('bolt', small_room(bolt_cycle(rng)))
    write('pump', small_room(pump_cycle(rng)))
    for k in range(3):    # cartouche de fusil à pompe
        x = np.zeros(N(0.2))
        place(x, scrape(0.06, 600, 3000, 0.01, 0.025, rng) * 0.6, 0.0)
        place(x, click(N(0.05), 1100, 0.02, rng) * 0.9, 0.055)
        write(f'shell_{k}', small_room(x))
    # mitrailleuse : capot, bande, capot
    x = np.zeros(N(1.0))
    place(x, click(N(0.1), 800, 0.04, rng) * 1.2, 0.0)
    for i in range(14):
        place(x, click(N(0.02), rng.uniform(2500, 4000), 0.006, rng) * rng.uniform(0.2, 0.5), 0.25 + i * 0.025 + rng.uniform(0, 0.01))
    place(x, click(N(0.12), 700, 0.05, rng) * 1.4, 0.7)
    write('belt', small_room(x))
    # Fulgurant : il se recharge en sifflant
    n = N(0.9)
    t = tt(n)
    x = np.sin(2 * np.pi * np.cumsum(300 + 2200 * t / 0.9) / SR) * env(n, 0.3, 0.4) * 0.3
    x += bp(noise(n, rng), 3000, 8000) * env(n, 0.2, 0.3) * 0.15
    place(x, click(N(0.06), 1800, 0.02, rng), 0.85)
    write('zap_charge', small_room(x))
    # Souffleur : il se remet en pression
    n = N(1.2)
    x = hp(noise(n, rng), 2500) * env(n, 0.1, 0.35) * 0.4
    x += np.sin(2 * np.pi * np.cumsum(60 + 120 * tt(n)) / SR) * env(n, 0.2, 0.5) * 0.3
    place(x, click(N(0.1), 700, 0.04, rng), 0.0)
    place(x, click(N(0.1), 1000, 0.04, rng), 1.0)
    write('wind_charge', small_room(x))
    # détente à vide
    x = click(N(0.08), 3200, 0.008, rng) * 0.6
    write('dry', small_room(x, 0.15))
    # changer d'arme, viser : tissu et métal
    for k in range(2):
        x = np.zeros(N(0.45))
        place(x, bp(noise(N(0.25), rng), 400, 3500) * env(N(0.25), 0.06, 0.07) * 0.35, 0.0)
        place(x, click(N(0.06), 1600, 0.02, rng) * 0.6, 0.2)
        write(f'swap_{k}', small_room(x))
    x = bp(noise(N(0.2), rng), 500, 3000) * env(N(0.2), 0.04, 0.05) * 0.4
    write('ads', small_room(x, 0.1))


# ------------------------------------------------------------------ corps, pas, impacts
def make_foley():
    rng = np.random.default_rng(5)
    for k in range(8):           # pas sur le béton : talon, puis la pointe et un peu de gravier
        x = np.zeros(N(0.3))
        heel = lp(noise(N(0.05), rng), 900) * env(N(0.05), 0.001, 0.012) * 0.9
        heel += np.sin(2 * np.pi * rng.uniform(80, 110) * tt(N(0.05))) * env(N(0.05), 0.001, 0.015) * 0.5
        place(x, heel, 0.0)
        toe = bp(noise(N(0.05), rng), 1500, 7000) * env(N(0.05), 0.001, 0.008) * 0.5
        place(x, toe, rng.uniform(0.05, 0.08))
        for i in range(6):
            place(x, hp(noise(N(0.003), rng), 4000) * rng.uniform(0.05, 0.2), rng.uniform(0.0, 0.12))
        write(f'step_{k}', small_room(x, 0.12))
    x = np.zeros(N(0.4))
    place(x, lp(noise(N(0.1), rng), 300) * env(N(0.1), 0.002, 0.03) * 1.2, 0.0)
    place(x, bp(noise(N(0.15), rng), 1000, 6000) * env(N(0.15), 0.002, 0.02) * 0.4, 0.01)
    write('land', small_room(x, 0.15))
    x = bp(noise(N(0.25), rng), 400, 2500) * env(N(0.25), 0.02, 0.05) * 0.5
    write('jump', small_room(x, 0.1))
    for k in range(4):           # chair touchée : coup mou et mouillé
        n = N(0.3)
        x = lp(noise(n, rng), 700) * env(n, 0.0005, 0.025) * 1.0
        x += np.sin(2 * np.pi * rng.uniform(100, 150) * tt(n)) * env(n, 0.0005, 0.03) * 0.6
        sq = bp(noise(n, rng), 600, 2500) * env(n, 0.005, 0.04) * (0.6 + 0.4 * np.sin(2 * np.pi * 40 * tt(n))) * 0.35
        write(f'flesh_{k}', small_room(sat(x + sq, 1.5), 0.15))
    for k in range(3):           # tir à la tête : craquement d'os et éclaboussure
        n = N(0.45)
        x = lp(noise(n, rng), 900) * env(n, 0.0005, 0.03) * 1.0
        for i in range(5):
            place(x, hp(noise(N(0.004), rng), 1500) * rng.uniform(0.4, 1.0), rng.uniform(0.0, 0.03))
        sp = bp(noise(n, rng), 800, 4000) * env(n, 0.01, 0.08) * 0.4
        place(x, sp, 0.02)
        write(f'flesh_head_{k}', small_room(sat(x, 1.6), 0.15))
    for k in range(2):           # couteau : lame qui fend l'air
        n = N(0.3)
        g = noise(n, rng)
        y = np.zeros(n)
        zi = None
        for i in range(0, n, 256):
            fc = 700 + 3800 * min(1, i / n * 2.2)
            b, a = ss.iirpeak(fc, 2.0, fs=SR)
            if zi is None:
                zi = np.zeros(2)
            yy, zi = ss.lfilter(b, a, g[i:i + 256], zi=zi)
            y[i:i + 256] = yy
        write(f'knife_{k}', small_room(y * env(n, 0.06, 0.06), 0.12))
    for k in range(2):           # couteau dans la chair
        n = N(0.35)
        x = lp(noise(n, rng), 1200) * env(n, 0.001, 0.04) * 0.9
        x += bp(noise(n, rng), 1500, 5000) * env(n, 0.001, 0.01) * 0.4
        place(x, bp(noise(N(0.2), rng), 400, 1800) * env(N(0.2), 0.02, 0.05) * 0.5, 0.04)
        write(f'stab_{k}', small_room(sat(x, 1.5), 0.15))
    for k in range(5):           # balle dans le béton : claquement, éclats, poussière
        n = N(0.5)
        x = hp(noise(n, rng), 1800) * env(n, 0.0002, 0.003) * 1.2
        x += bp(noise(n, rng), 300, 1500) * env(n, 0.0005, 0.012) * 0.6
        for i in range(25):
            at = abs(rng.normal(0.02, 0.05))
            place(x, bp(noise(N(0.004), rng), 2000, 9000) * rng.uniform(0.05, 0.3) * np.exp(-at / 0.08), at)
        x += hp(noise(n, rng), 5000) * env(n, 0.01, 0.07) * 0.08
        write(f'hit_wall_{k}', verb(x, IR_MID, 0.25, dur=0.9))
    for k in range(3):           # ricochet : sifflement qui plonge
        n = N(0.7)
        t = tt(n)
        f0 = rng.uniform(2400, 3600)
        f = f0 * np.exp(-t / rng.uniform(0.4, 0.7))
        x = np.sin(2 * np.pi * np.cumsum(f) / SR) * env(n, 0.005, 0.15) * 0.5
        x += bp(noise(n, rng), 2000, 6000) * env(n, 0.001, 0.06) * 0.3
        x[:N(0.004)] += hp(noise(N(0.004), rng), 2000)
        write(f'ric_{k}', verb(x, IR_MID, 0.3, dur=1.1))
    for k in range(4):           # douille qui tombe sur le béton
        n = N(0.5)
        x = np.zeros(n)
        at = 0.0
        g = 1.0
        for b in range(rng.integers(2, 4)):
            place(x, modal(N(0.15), [rng.uniform(4000, 5200), rng.uniform(6500, 7800), rng.uniform(9000, 11000)], [0.05, 0.03, 0.02], [1, 0.6, 0.4], rng) * g, at)
            at += rng.uniform(0.07, 0.15) * g
            g *= 0.5
        write(f'casing_{k}', small_room(x, 0.12))
    # coup reçu par le joueur
    for k in range(3):
        n = N(0.45)
        x = lp(noise(n, rng), 500) * env(n, 0.001, 0.05) * 1.2
        v = voice(0.3, [(0, 150), (0.3, 110)], [(0, 'uh'), (0.3, 'uh')], growl=0.1, breath=0.5, rng=rng, fry=0.0)
        v = norm(v, 1.0) * env(len(v), 0.01, 0.1)
        place(x, sat(v, 2) * 0.5, 0.01)
        write(f'hurt_{k}', small_room(sat(x, 1.4), 0.12))
    # griffe du zombie qui frappe
    for k in range(3):
        n = N(0.4)
        x = bp(noise(n, rng), 600, 3000) * env(n, 0.03, 0.03) * 0.4
        place(x, lp(noise(N(0.1), rng), 800) * env(N(0.1), 0.001, 0.02) * 1.0, 0.05)
        write(f'zhit_{k}', small_room(sat(x, 1.4), 0.15))
    # coeur
    n = N(0.6)
    x = np.zeros(n)
    for at, g in ((0.0, 1.0), (0.2, 0.7)):
        b = lp(noise(N(0.15), rng), 90) * env(N(0.15), 0.01, 0.04) + np.sin(2 * np.pi * 50 * tt(N(0.15))) * env(N(0.15), 0.01, 0.05)
        place(x, b * g, at)
    write('heart', x)
    # corps qui s'écrase sur un mur (Le Souffleur)
    for k in range(2):
        n = N(0.7)
        x = lp(noise(n, rng), 300) * env(n, 0.001, 0.08) * 1.4
        x += np.sin(2 * np.pi * 60 * tt(n)) * env(n, 0.001, 0.1)
        x += bp(noise(n, rng), 800, 3000) * env(n, 0.005, 0.05) * 0.3
        write(f'thud_{k}', verb(sat(x, 1.8), IR_MID, 0.3, dur=1.0))
    # grille d'aération arrachée (un zombie sort)
    for k in range(3):
        n = N(1.0)
        x = np.zeros(n)
        for i in range(10):
            at = rng.uniform(0, 0.6)
            place(x, click(N(0.08), rng.uniform(500, 1400), 0.03, rng) * rng.uniform(0.3, 1.0), at)
        x += lp(noise(n, rng), 200) * env(n, 0.05, 0.3) * 0.6
        write(f'vent_{k}', verb(x, IR_MID, 0.3, dur=1.4))


# ------------------------------------------------------------------ voix
FORM = {'uh': (560, 1050, 2450), 'aa': (760, 1180, 2550), 'oh': (470, 820, 2400), 'oo': (360, 760, 2300),
        'eh': (580, 1700, 2500), 'ee': (330, 2100, 2800), 'ah': (850, 1300, 2600)}


def voice(d, f0pts, vowels, growl=0.5, breath=0.3, rng=None, fry=0.3, jit=0.04):
    """Voix fabriquée : source glottique (impulsions irrégulières) → 3 formants qui glissent."""
    rng = rng or R
    n = N(d)
    t = tt(n)
    f0 = np.interp(t, [a for a, _ in f0pts], [b for _, b in f0pts])
    f0 = f0 * (1 + jit * smooth_noise(n, 18, rng) + 0.02 * smooth_noise(n, 5, rng))
    ph = np.cumsum(f0) / SR
    g = ph % 1.0
    # impulsion de Rosenberg dérivée (riche en harmoniques)
    op = 0.6
    pulse = np.where(g < op, 0.5 * (1 - np.cos(np.pi * g / op)), np.cos(np.pi * (g - op) / (2 * (1 - op))))
    src = np.diff(pulse, prepend=pulse[0]) * SR / np.maximum(f0, 30) * 0.15
    # raclement : une impulsion sur deux plus faible (doublement de période), à-coups de friture vocale
    half = (np.floor(ph) % 2)
    src *= 1 - growl * 0.6 * half
    src *= 1 + fry * np.clip(smooth_noise(n, 35, rng), -1, 1)
    src += noise(n, rng) * breath * (0.4 + 0.6 * np.abs(smooth_noise(n, 8, rng)))
    # formants qui glissent d'une voyelle à l'autre
    vt = [a for a, _ in vowels]
    F = [np.interp(t, vt, [FORM[v][k] for _, v in vowels]) for k in range(3)]
    out = np.zeros(n)
    blk = 256
    zis = [np.zeros(2) for _ in range(3)]
    for i in range(0, n, blk):
        seg = src[i:i + blk]
        acc = np.zeros(len(seg))
        for k, (bw, gk) in enumerate(((90, 1.0), (120, 0.6), (180, 0.3))):
            fc = F[k][i]
            b, a = ss.iirpeak(fc, fc / bw, fs=SR)
            y, zis[k] = ss.lfilter(b, a, seg, zi=zis[k])
            acc += y * gk
        out[i:i + blk] = acc
    out += lp(src, 300) * 0.25            # poitrine
    return out


def zvoice(kind, rng):
    if kind == 'groan':
        d = rng.uniform(0.9, 1.7)
        f = rng.uniform(62, 98)
        vs = [(0, rng.choice(['oo', 'uh', 'oh'])), (d * 0.4, rng.choice(['aa', 'uh', 'ah'])), (d, rng.choice(['oh', 'uh', 'oo']))]
        x = voice(d, [(0, f * 0.9), (d * 0.3, f * 1.15), (d, f * 0.7)], vs, growl=0.7, breath=0.45, rng=rng, fry=0.6, jit=0.08)
        x *= env(len(x), 0.15, d * 0.45) * (0.7 + 0.3 * np.abs(smooth_noise(len(x), 6, rng)))
        x = sat(x * 2.0, 2.2)
    elif kind == 'run':
        d = rng.uniform(0.6, 1.0)
        f = rng.uniform(260, 420)
        x = voice(d, [(0, f * 0.8), (0.12, f * 1.2), (d, f * 0.75)], [(0, 'eh'), (0.15, 'ah'), (d, 'aa')], growl=0.5, breath=1.3, rng=rng, fry=0.5, jit=0.09)
        x *= env(len(x), 0.04, d * 0.4)
        x = sat(x * 3.0, 3.0)
    elif kind == 'atk':
        d = rng.uniform(0.45, 0.7)
        f = rng.uniform(110, 170)
        x = voice(d, [(0, f), (0.1, f * 1.4), (d, f * 0.8)], [(0, 'uh'), (0.08, 'aa'), (d, 'ah')], growl=0.9, breath=0.9, rng=rng, fry=0.8, jit=0.1)
        x *= env(len(x), 0.02, d * 0.35)
        x = sat(x * 3.5, 3.0)
    else:  # die : râle qui gargouille et s'éteint
        d = rng.uniform(1.0, 1.5)
        f = rng.uniform(85, 120)
        x = voice(d, [(0, f * 1.3), (d, f * 0.45)], [(0, 'aa'), (d * 0.5, 'oh'), (d, 'oo')], growl=0.8, breath=0.7, rng=rng, fry=0.9, jit=0.12)
        x *= env(len(x), 0.01, d * 0.35)
        gur = 1 + 0.6 * np.sin(2 * np.pi * np.cumsum(14 + 10 * smooth_noise(len(x), 4, rng)) / SR)
        x = sat(x * gur * 2.0, 2.5)
    x = hp(x, 70)
    return x


def make_zombies():
    rng = np.random.default_rng(13)
    for kind, nm, k in (('groan', 'groan', 10), ('run', 'zrun', 5), ('atk', 'zatk', 5), ('die', 'zdie', 5)):
        for i in range(k):
            write(f'{nm}_{i}', zvoice(kind, rng), 0.9)


# ------------------------------------------------------------------ décor, interface
def make_world():
    rng = np.random.default_rng(21)
    # porte blindée : moteur, chaîne, gros choc à la fin
    n = N(2.6)
    t = tt(n)
    mot = np.sin(2 * np.pi * np.cumsum(55 + 25 * np.minimum(t / 1.5, 1)) / SR)
    mot = sat(mot * 2, 2) * env(n, 0.1, 2.0) * (t < 1.6) * 0.35
    mot += bp(noise(n, rng), 300, 900) * env(n, 0.1, 1.5) * (t < 1.6) * 0.4
    ch = np.zeros(n)
    for i in range(40):
        place(ch, click(N(0.03), rng.uniform(1500, 3000), 0.01, rng) * rng.uniform(0.1, 0.3), rng.uniform(0.1, 1.5))
    end = click(N(0.6), 300, 0.25, rng, ratios=(1, 1.52, 2.27, 3.1)) * 1.5 + lp(noise(N(0.6), rng), 200) * env(N(0.6), 0.001, 0.1) * 2
    x = mot + ch
    place(x, end, 1.55)
    write('door', verb(sat(x, 1.4), IR_BIG, 0.45, dur=3.0))
    # pan de mur qui descend : béton qui frotte, grondement, choc
    n = N(3.2)
    t = tt(n)
    gr = lp(noise(n, rng), 500) * (0.6 + 0.4 * np.abs(smooth_noise(n, 25, rng))) * env(n, 0.2, 3.0) * (t < 2.5)
    gr += lp(noise(n, rng), 80) * env(n, 0.3, 2.0) * 1.2 * (t < 2.5)
    end = lp(noise(N(0.6), rng), 150) * env(N(0.6), 0.001, 0.15) * 2.5
    place(gr, end, 2.45)
    for i in range(30):
        place(gr, bp(noise(N(0.01), rng), 1000, 5000) * rng.uniform(0.05, 0.2), rng.uniform(0, 2.6))
    write('wall_slide', verb(sat(gr, 1.5), IR_BIG, 0.4, dur=3.6))
    # le courant revient : générateur qui démarre, relais, bourdonnement
    n = N(3.6)
    t = tt(n)
    f = 18 + 82 * np.minimum(t / 2.4, 1) ** 1.5
    gen = np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR)) * 0.3
    gen = lp(gen, 900) * env(n, 0.3, 3.0)
    gen += bp(noise(n, rng), 120, 900) * env(n, 0.3, 2.0) * 0.3
    for i in range(9):
        place(gen, click(N(0.05), 2000, 0.01, rng) * 0.6, 0.5 + i * rng.uniform(0.15, 0.3))
    place(gen, lp(noise(N(0.5), rng), 260) * env(N(0.5), 0.002, 0.1) * 1.5, 2.4)
    hum = (np.sin(2 * np.pi * 100 * t) + 0.5 * np.sin(2 * np.pi * 200 * t) + 0.2 * np.sin(2 * np.pi * 300 * t)) * 0.15 * (t > 2.4) * env(n, 2.4, 1.0)
    write('power', verb(sat(gen + hum, 1.3), IR_BIG, 0.35, dur=4.0))
    for k in range(3):
        x = click(N(0.06), rng.uniform(1800, 2600), 0.01, rng) * 0.8
        write(f'relay_{k}', small_room(x))
    # pièce posée sur le plan
    x = click(N(0.3), 600, 0.08, rng, ratios=(1, 1.6, 2.3, 3.4)) + lp(noise(N(0.3), rng), 600) * env(N(0.3), 0.001, 0.02)
    place(x, modal(N(0.6), [1200, 1800], [0.3, 0.2], [0.2, 0.1], rng), 0.05)
    write('clunk', verb(x, IR_MID, 0.3, dur=1.0))
    # pièce ramassée : petit carillon
    n = N(1.2)
    x = np.zeros(n)
    for i, f in enumerate((784, 988, 1319)):
        place(x, bell(f, 0.9, rng) * 0.5, i * 0.07)
    x += bp(noise(n, rng), 2000, 6000) * env(n, 0.005, 0.03) * 0.15
    write('pickup', verb(x, IR_SMALL, 0.3, dur=1.4))
    # achat : mécanisme + accord brillant
    n = N(1.2)
    x = click(n, 1100, 0.04, rng) * 0.5
    for i, f in enumerate((1047, 1319, 1568, 2093)):
        place(x, bell(f, 0.8, rng) * 0.3, 0.03 + i * 0.03)
    write('buy', verb(x, IR_SMALL, 0.3, dur=1.4))
    # refus : buzzer
    n = N(0.45)
    t = tt(n)
    x = np.sign(np.sin(2 * np.pi * np.where(t < 0.16, 150, 120) * t)) * ((t < 0.14) | ((t > 0.17) & (t < 0.38)))
    write('deny', small_room(lp(x, 1500) * 0.4, 0.1))
    # sérum : on décapsule, on boit, ça monte
    n = N(1.8)
    t = tt(n)
    x = np.zeros(n)
    place(x, click(N(0.06), 3000, 0.01, rng) * 0.6, 0.0)
    for i in range(4):
        g = lp(noise(N(0.14), rng), 500) * env(N(0.14), 0.02, 0.04) * 0.7
        place(x, g, 0.2 + i * 0.18)
    rise = np.sin(2 * np.pi * np.cumsum(220 * 4 ** np.clip((t - 0.9) / 0.8, 0, 1)) / SR) * env(n, 0.95, 0.4) * (t > 0.9) * 0.25
    x += rise
    write('drink', verb(x, IR_SMALL, 0.3, dur=2.0))
    # caisse mystère : couvercle, boîte à musique qui tourne de plus en plus lentement, accord final
    dur = 3.8
    n = N(dur + 2.0)
    x = np.zeros(n)
    place(x, scrape(0.4, 400, 1500, 0.05, 0.15, rng) * 0.4, 0.0)
    notes = [523, 659, 784, 659, 587, 740, 880, 740, 523, 659, 784, 1047]
    u, i = 0.1, 0
    while u < dur:
        place(x, bell(notes[i % len(notes)], 0.6, rng) * 0.35, u)
        place(x, click(N(0.02), 4000, 0.003, rng) * 0.05, u)
        u += 0.09 + (u / dur) * 0.22
        i += 1
    for f in (392, 523, 659, 1047):
        place(x, bell(f, 1.6, rng) * 0.35, dur)
    place(x, hp(noise(N(1.5), rng), 5000) * env(N(1.5), 0.05, 0.4) * 0.08, dur)
    write('box', verb(x, IR_MID, 0.35, dur=dur + 2.0))
    # alarme : sirène à deux tons
    n = N(3.2)
    t = tt(n)
    f = np.zeros(n)
    for k in range(3):
        m = (t >= k * 0.9) & (t < k * 0.9 + 0.7)
        f[m] = 620 - 180 * (t[m] - k * 0.9) / 0.7
    on = (f > 0).astype(float)
    ph = 2 * np.pi * np.cumsum(f) / SR
    sir = (np.sign(np.sin(ph)) * 0.6 + 0.4 * (2 * ((ph / (2 * np.pi)) % 1) - 1)) * lp(on, 60)
    sir = lp(sir, 2500)
    sir += np.sin(2 * np.pi * np.cumsum(70 * np.exp(-t / 0.4) + 32) / SR) * env(n, 0.01, 0.4) * 0.8
    write('alarm', verb(sir * 0.6, IR_BIG, 0.5, dur=3.8))
    # début de partie : accord sombre qui monte, coup grave
    n = N(5.0)
    t = tt(n)
    x = np.zeros(n)
    for f in (73.4, 110, 146.8, 174.6):
        for det in (-0.004, 0.004):
            ph = 2 * np.pi * f * (1 + det) * t
            x += (2 * ((ph / (2 * np.pi)) % 1) - 1)
    cut = 180 + 1200 * np.sin(np.pi * np.clip(t / 4.2, 0, 1))
    y = np.zeros(n)
    zi = np.zeros(2)
    for i in range(0, n, 512):
        b, a = ss.butter(2, cut[i], fs=SR)
        yy, zi = ss.lfilter(b, a, x[i:i + 512], zi=zi)
        y[i:i + 512] = yy
    y *= env(n, 0.9, 1.6) * 0.15
    y += np.sin(2 * np.pi * np.cumsum(90 * np.exp(-t / 0.3) + 28) / SR) * env(n, 0.01, 0.5) * 0.9
    y += lp(noise(n, rng), 220) * env(n, 0.01, 0.4) * 0.6
    write('sting', verb(y, IR_BIG, 0.4, dur=5.0))
    # interface
    write('tick', click(N(0.05), 1900, 0.01, rng) * 0.5)
    write('tick_kill', modal(N(0.12), [900, 1800], [0.03, 0.02], [1, 0.4], rng))
    write('ui_move', click(N(0.05), 2500, 0.008, rng) * 0.4)
    write('ui_ok', verb(bell(880, 0.4, rng) * 0.5 + click(N(0.9), 1200, 0.02, rng) * 0.3, IR_SMALL, 0.2, dur=1.0))


def bell(f, d, rng):
    n = N(d + 0.5)
    return modal(n, [f, f * 2.01, f * 3.98, f * 5.4], [d * 0.6, d * 0.3, d * 0.15, d * 0.08], [1, 0.35, 0.12, 0.05], rng)


# ------------------------------------------------------------------ boucles : ambiance du bunker, tension, musique du titre
def loopify(x, xf=2.0):
    """Boucle sans coupure : la fin se fond dans le début."""
    k = N(xf)
    if x.ndim == 1:
        x = x[None]
    head = x[:, :k]
    body = x[:, k:].copy()
    body[:, -k:] = body[:, -k:] * np.linspace(1, 0, k) + head * np.linspace(0, 1, k)
    return body


def make_loops():
    rng = np.random.default_rng(33)
    d = 42.0
    n = N(d)
    t = tt(n)
    ch = []
    for c in range(2):
        rum = lp(noise(n, rng), 70) * 1.2 * (0.8 + 0.2 * smooth_noise(n, 0.2, rng))
        ven = bp(noise(n, rng), 180, 700) * 0.25 * (0.7 + 0.3 * smooth_noise(n, 0.15, rng))
        air = bp(noise(n, rng), 1500, 4000) * 0.02
        ch.append(rum + ven + air)
    x = np.stack(ch)
    hum = (np.sin(2 * np.pi * 50 * t) + 0.6 * np.sin(2 * np.pi * 100 * t + 1) + 0.25 * np.sin(2 * np.pi * 150 * t + 2)) * 0.035
    x += hum
    # loin dans le complexe : coups de métal, grincements, gouttes
    ev = np.zeros(n)
    for i in range(14):
        at = rng.uniform(1, d - 4)
        k = rng.integers(0, 3)
        if k == 0:
            e = click(N(1.2), rng.uniform(180, 400), 0.35, rng, ratios=(1, 1.47, 2.09, 2.83)) * 0.25
        elif k == 1:
            m = N(rng.uniform(0.8, 1.6))
            tm = tt(m)
            f0 = rng.uniform(300, 700)
            e = np.sin(2 * np.pi * np.cumsum(f0 * (1 + 0.3 * smooth_noise(m, 3, rng))) / SR) * env(m, 0.2, 0.4) * 0.05
            e += bp(noise(m, rng), f0, f0 * 2) * env(m, 0.2, 0.4) * 0.05
        else:
            e = modal(N(0.4), [rng.uniform(1500, 3000)], [0.05], [0.1], rng)
        place(ev, lp(e, 3000), at)
    w = verb(ev, IR_BIG, 1.0, dur=d)
    x += w * 0.6
    write_ogg('amb_bunker', loopify(x))
    # tension : battement grave qui pulse (son volume suit la menace)
    d = 16.0
    n = N(d)
    t = tt(n)
    pul = np.zeros(n)
    for k in range(int(d / 0.9)):
        b = lp(noise(N(0.4), rng), 80) * env(N(0.4), 0.02, 0.1) + np.sin(2 * np.pi * 45 * tt(N(0.4))) * env(N(0.4), 0.02, 0.12)
        place(pul, b, k * 0.9)
    dr = sum(np.sin(2 * np.pi * f * t + rng.uniform(0, 6)) for f in (55, 55.4, 82.5, 110.3)) * 0.12
    dr *= 0.6 + 0.4 * np.sin(2 * np.pi * t / 8.0) ** 2
    hi = bp(noise(n, rng), 2500, 5000) * 0.015 * (0.5 + 0.5 * np.sin(2 * np.pi * t / 4.0))
    x = np.stack([pul + dr + hi, pul + dr * 0.95 + hi])
    write_ogg('tension', loopify(x, 1.0))
    # musique du titre : nappe sombre, notes graves lointaines
    d = 48.0
    n = N(d)
    t = tt(n)
    chords = [(55, 82.4, 110, 130.8), (49, 73.4, 98, 116.5), (43.6, 65.4, 87.3, 130.8), (46.2, 69.3, 92.5, 110)]
    pad = np.zeros((2, n))
    seg = d / len(chords)
    for i, chd in enumerate(chords):
        a = N(i * seg)
        m = N(seg + 4)
        tm = tt(m)
        e = np.sin(np.pi * np.clip(tm / (seg + 4), 0, 1)) ** 1.5
        for c in range(2):
            s = np.zeros(m)
            for f in chd:
                for det in (-0.003, 0.0, 0.003):
                    ph = 2 * np.pi * f * (1 + det + c * 0.001) * tm + rng.uniform(0, 6)
                    s += 2 * ((ph / (2 * np.pi)) % 1) - 1
            s = lp(s, 500 + 300 * np.sin(i)) * e * 0.05
            end = min(n, a + m)
            pad[c, a:end] += s[:end - a]
            if a + m > n:
                pad[c, :a + m - n] += s[end - a:]
    mel = np.zeros(n)
    notes = [220, 196, 174.6, 164.8, 196, 146.8]
    for k in range(10):
        place(mel, bell(notes[k % len(notes)] * 2, 2.5, rng) * 0.25, 2 + k * 4.6 + rng.uniform(0, 0.4))
    w = verb(mel, IR_BIG, 1.2, dur=d)
    x = pad + w * 0.5
    x += np.stack([lp(noise(n, rng), 60), lp(noise(n, rng), 60)]) * 0.3
    write_ogg('title', loopify(x, 3.0))


# ------------------------------------------------------------------ acte 2 : feu, turbine, vannes, grand portail, tonnerre
def make_act2():
    rng = np.random.default_rng(1944)
    # feu de bidon : grondement des flammes et crépitements
    d = 9.0
    n = N(d)
    roar = lp(noise(n, rng), 300) * (0.7 + 0.3 * smooth_noise(n, 2.0, rng)) * 0.8
    roar += bp(noise(n, rng), 300, 1500) * 0.12 * (0.6 + 0.4 * smooth_noise(n, 4.0, rng))
    cr = np.zeros(n)
    for k in range(int(d * 22)):
        at = rng.uniform(0, d - 0.05)
        m = N(rng.uniform(0.002, 0.012))
        e = hp(noise(m, rng), 1500) * env(m, 0.0002, m / SR * 0.4) * rng.uniform(0.1, 0.8)
        place(cr, e, at)
    write_ogg('fire', loopify(roar + cr, 1.0), 0.8)
    # turbine : grondement, sifflement des pales, harmoniques (le jeu monte la hauteur avec la pression)
    d = 12.0
    n = N(d)
    t = tt(n)
    f = 46.0
    hum = sum(a * np.sin(2 * np.pi * f * k * t + rng.uniform(0, 6)) for k, a in ((1, 0.5), (2, 0.35), (3, 0.2), (4, 0.12), (6, 0.06)))
    whine = np.sin(2 * np.pi * 1100 * t + 0.4 * np.sin(2 * np.pi * 0.5 * t)) * 0.035 + np.sin(2 * np.pi * 1660 * t) * 0.02
    air = bp(noise(n, rng), 200, 2400) * 0.25 * (0.8 + 0.2 * np.sin(2 * np.pi * f / 8 * t))
    rum = lp(noise(n, rng), 90) * 0.8
    x = (hum * 0.5 + whine + air + rum)
    w = verb(x, IR_BIG, 0.5, dur=d)
    write_ogg('turbine', loopify(w, 1.5), 0.85)
    # vanne : volant qui grince, puis la vapeur qui siffle
    for v in range(2):
        r2 = np.random.default_rng(70 + v)
        d = 2.6
        n = N(d)
        sq = np.zeros(n)
        for k in range(4):
            m = N(r2.uniform(0.18, 0.3))
            f0 = r2.uniform(500, 900)
            e = np.sin(2 * np.pi * np.cumsum(f0 * (1 + 0.15 * smooth_noise(m, 20, r2))) / SR)
            e = sat(e * 2.0, 1.5) * env(m, 0.03, 0.08) * 0.25
            e += click(m, r2.uniform(250, 400), 0.08, r2) * 0.4
            place(sq, e, k * 0.28)
        st = hp(noise(n, r2), 2500) * np.clip((tt(n) - 1.0) / 0.2, 0, 1) * np.exp(-np.clip(tt(n) - 1.2, 0, None) * 1.5) * 0.35
        write(f'valve_{v}', verb(sq + st, IR_MID, 0.35, dur=d), 0.9)
    # grand portail : moteur, chaînes, raclement du métal, choc final
    d = 6.5
    n = N(d)
    t = tt(n)
    mot = (np.sin(2 * np.pi * 62 * t) * 0.3 + lp(noise(n, rng), 160) * 0.6) * np.clip(t / 0.4, 0, 1) * np.clip((5.2 - t) / 0.5, 0, 1)
    chain = np.zeros(n)
    for k in range(int(5.0 / 0.07)):
        place(chain, click(N(0.12), rng.uniform(1800, 3200), 0.04, rng) * rng.uniform(0.1, 0.3), 0.3 + k * 0.07 + rng.uniform(0, 0.02))
    scr = bp(noise(n, rng), 300, 1200) * 0.2 * (0.6 + 0.4 * smooth_noise(n, 3, rng)) * np.clip((5.0 - t) / 0.3, 0, 1)
    bang = np.zeros(n)
    place(bang, click(N(1.5), 110, 0.9, rng, ratios=(1, 1.39, 2.17, 2.9)), 5.2)
    place(bang, lp(noise(N(0.6), rng), 120) * env(N(0.6), 0.002, 0.2) * 2.0, 5.2)
    write('gate', verb(mot + chain + scr + bang, IR_BIG, 0.6, dur=d), 0.95)
    # tonnerre au loin (2 versions)
    for v in range(2):
        r2 = np.random.default_rng(90 + v)
        d = 7.0
        n = N(d)
        t = tt(n)
        x = np.zeros(n)
        for k in range(r2.integers(3, 6)):
            at = r2.uniform(0.0, 1.8)
            m = N(r2.uniform(2.5, 4.5))
            e = lp(noise(m, r2), r2.uniform(120, 300)) * env(m, r2.uniform(0.02, 0.2), r2.uniform(0.8, 1.6)) * r2.uniform(0.5, 1.0)
            place(x, e, at)
        x += lp(noise(n, r2), 60) * np.exp(-t / 2.5) * 0.6
        write(f'thunder_{v}', np.stack([x, np.roll(x, N(0.02))]), 0.9)


def make_guns():
    for g, p in GUNS.items():
        for k in range(4):
            x = gunshot(p, 100 + k * 17 + hash(g) % 1000)
            write(f'shot_{g}_{k}', x, 0.97 * LEVEL[g])
    for k in range(3):
        write(f'shot_fulg_{k}', fulgurant(500 + k), 0.97 * LEVEL['fulg'])
    for k in range(2):
        write(f'shot_souffleur_{k}', souffleur(600 + k), 0.97 * LEVEL['souffleur'])


# ------------------------------------------------------------------ acte 2 en plein jour : le vent dans la vallée
def make_wind():
    """Le dehors en plein jour (15 décembre 2026) : vent par rafales, sapins qui bruissent, un sifflement par moments,
    des corbeaux au loin avec l'écho de la vallée. Remplace la pluie."""
    rng = np.random.default_rng(2026)
    d = 40.0
    n = N(d)
    gust_c = np.clip(0.55 + 0.45 * smooth_noise(n, 0.09, rng) + 0.15 * smooth_noise(n, 0.5, rng), 0.12, 1.3)
    ch = []
    for c in range(2):
        g = np.clip(gust_c + 0.08 * smooth_noise(n, 0.3, rng), 0.1, 1.4)
        low = lp(noise(n, rng), 170) * 0.55 * g
        mid = bp(noise(n, rng), 260, 1100) * 0.22 * g ** 1.6
        f = 640 + 160 * smooth_noise(n, 0.05, rng)
        whistle = np.zeros(n)
        seg = N(0.5)
        for a in range(0, n, seg):
            b = min(n, a + seg + N(0.05))
            fc = float(f[a])
            whistle[a:b] += bp(noise(b - a, rng), fc, fc * 1.05) * np.hanning(b - a)
        whistle *= 0.06 * np.clip(g - 0.7, 0.0, None) ** 1.5 * 3.0
        rustle = bp(noise(n, rng), 2400, 9000) * 0.075 * g ** 2.2 * (0.7 + 0.3 * smooth_noise(n, 3.0, rng))
        ch.append(low + mid + whistle + rustle)
    x = np.stack(ch)
    # corbeaux au loin : « croa » rauque (dent de scie + souffle, formants), écho de la vallée
    birds = np.zeros(n)
    for at in (6.5, 21.0, 33.5):
        t0 = at
        for k in range(int(rng.integers(2, 4))):
            m = N(rng.uniform(0.22, 0.3))
            t = np.arange(m) / SR
            f0 = np.linspace(rng.uniform(430, 470), rng.uniform(340, 380), m)
            ph = np.cumsum(f0) / SR
            saw = 2.0 * (ph % 1.0) - 1.0
            v = saw * 0.6 + noise(m, rng) * 0.5
            v = bp(v, 700, 2400) + bp(v, 1300, 1700) * 0.6
            v *= env(m, 0.015, m / SR * 0.6) * (1.0 + 0.4 * np.sin(2 * np.pi * 28 * t))
            place(birds, v * 0.05, t0)
            t0 += rng.uniform(0.42, 0.6)
    birds = lp(birds, 3200)
    echo = np.zeros(n)
    sh = N(0.38)
    echo[sh:] = birds[:-sh] * 0.28
    birds = birds + lp(echo, 1800)
    x += np.stack([birds * 0.8, birds])
    write_ogg('amb_wind', loopify(x, 3.0), 0.8)



# ------------------------------------------------------------------ survival-horror : bruits lointains au hasard
def _far(x, wet=0.75, cut=2200):
    """Un bruit « loin dans le complexe » : beaucoup de réverbération, aigus coupés, en mono (joué en 3D)."""
    w = verb(x, IR_BIG, wet, dur=len(x) / SR + 1.6)
    return lp(w.mean(axis=0), cut)


def make_horror():
    """Ambiance survival-horror (décembre 2026) : cris au loin, métal qui gémit, coups contre une porte, souffle grave,
    ferraille qui tombe. Le jeu en joue un au hasard, loin du joueur, toutes les 25 à 60 s (director.gd)."""
    rng = np.random.default_rng(666)
    # cris lointains : une voix qui monte, se brise et retombe
    for i in range(3):
        d = rng.uniform(1.3, 2.0)
        f = rng.uniform(300, 460)
        x = voice(d, [(0, f * 0.8), (d * 0.25, f * 1.35), (d * 0.6, f * 1.1), (d, f * 0.6)],
                  [(0, 'eh'), (d * 0.3, 'aa'), (d, 'ah')], growl=0.3, breath=1.1, rng=rng, fry=0.4, jit=0.07)
        x *= env(len(x), 0.08, d * 0.4)
        x = sat(x * 2.2, 2.0)
        write(f'horror_cri_{i}', _far(hp(x, 200), 0.8, 2600), 0.75)
    # métal qui gémit : une poutre ou un tuyau qui se tord (résonances qui glissent lentement)
    for i in range(2):
        d = rng.uniform(2.6, 3.6)
        n = N(d)
        t = tt(n)
        f0 = rng.uniform(70, 120) * (1 + 0.35 * np.sin(2 * np.pi * rng.uniform(0.15, 0.3) * t) + 0.1 * smooth_noise(n, 3, rng))
        ph = np.cumsum(f0) / SR
        x = sum(a * np.sin(2 * np.pi * k * ph + rng.uniform(0, 6)) for k, a in ((1, 0.6), (2.03, 0.35), (3.1, 0.25), (4.7, 0.15), (6.3, 0.1)))
        x *= np.clip(t / 0.6, 0, 1) * np.clip((d - t) / 0.9, 0, 1) * (0.6 + 0.4 * np.abs(smooth_noise(n, 2, rng)))
        x += bp(noise(n, rng), 600, 1800) * 0.05 * np.abs(smooth_noise(n, 6, rng))
        write(f'horror_metal_{i}', _far(sat(x, 1.4), 0.7, 1800), 0.7)
    # coups contre une porte blindée, quelque part
    for i in range(2):
        d = 4.0
        n = N(d)
        x = np.zeros(n)
        at = 0.1
        for k in range(int(rng.integers(3, 6))):
            m = N(0.9)
            e = click(m, rng.uniform(80, 120), 0.35, rng, ratios=(1, 1.47, 2.09, 2.76))
            e += lp(noise(m, rng), 160) * env(m, 0.001, 0.08) * 1.6
            place(x, e * rng.uniform(0.6, 1.0), at)
            at += rng.uniform(0.35, 0.8)
        write(f'horror_coups_{i}', _far(x, 0.65, 1500), 0.75)
    # souffle grave qui enfle (on sent que quelque chose approche)
    d = 5.0
    n = N(d)
    t = tt(n)
    sw = np.sin(np.pi * np.clip(t / d, 0, 1)) ** 2
    x = (np.sin(2 * np.pi * 38 * t) * 0.5 + np.sin(2 * np.pi * 57 * t + 1) * 0.25 + lp(noise(n, rng), 140) * 0.8) * sw
    x += bp(noise(n, rng), 300, 900) * 0.15 * sw ** 2
    write('horror_souffle_0', _far(x, 0.4, 900), 0.7)
    # ferraille qui tombe dans un couloir
    d = 2.5
    n = N(d)
    x = np.zeros(n)
    at = 0.05
    for k in range(9):
        m = N(0.5)
        place(x, click(m, rng.uniform(900, 2600), rng.uniform(0.05, 0.2), rng) * rng.uniform(0.2, 1.0) * np.exp(-k * 0.25), at)
        at += rng.uniform(0.04, 0.22)
    write('horror_ferraille_0', _far(x, 0.6, 3000), 0.7)


# ------------------------------------------------------------------ armes bricolées à l'établi (craft.gd, bricole.gd)
def _sweep(n, f0, f1, tau):
    t = tt(n)
    f = f1 + (f0 - f1) * np.exp(-t / tau)
    return np.sin(2 * np.pi * np.cumsum(f) / SR)


def craft_shot(kind, seed):
    rng = np.random.default_rng(seed)
    if kind == 'riveteuse':      # riveteuse pneumatique : souffle d'air, claquement d'acier, coup sourd
        n = N(0.7)
        air = hp(noise(n, rng), 1800) * env(n, 0.001, 0.045) * 0.8
        thk = _sweep(n, 180, 70, 0.02) * env(n, 0.001, 0.04) * 1.1
        x = sat(air + thk, 1.6)
        place(x, click(N(0.2), rng.uniform(2300, 2700), 0.05, rng) * 0.8, 0.0)
        return verb(x, IR_MID, 0.25, dur=0.7)
    if kind == 'lancescie':      # moteur qui hurle, la lame part en sifflant, anneau métallique
        n = N(1.3)
        t = tt(n)
        f = np.minimum(300 + 2400 * t, 1100)
        saw = 2 * ((np.cumsum(f) / SR) % 1) - 1
        x = lp(saw, 4000) * env(n, 0.01, 0.25) * 0.35
        x += modal(n, [1830, 2950, 4120, 5300], [0.5, 0.35, 0.25, 0.18], [0.5, 0.4, 0.3, 0.2], rng) * env(n, 0.001, 0.6)
        x += bp(noise(n, rng), 1500, 6000) * env(n, 0.02, 0.15) * 0.4
        return verb(sat(x, 1.4), IR_MID, 0.3, dur=1.3)
    if kind == 'impulsion':      # charge qui monte, coup sourd énorme, souffle
        n = N(1.8)
        pre = np.sin(2 * np.pi * np.cumsum(np.linspace(200, 900, n)) / SR) * np.where(tt(n) < 0.08, tt(n) / 0.08, 0) * 0.25
        th = _sweep(n, 130, 30, 0.12) * env(n, 0.08, 0.3) * 1.5
        puff = lp(noise(n, rng), 700) * env(n, 0.08, 0.12) * 1.3
        return verb(sat(pre + th + puff, 2.0), IR_BIG, 0.45, dur=1.8)
    if kind == 'acide':          # « glop » : poche qui crève, bulles
        n = N(0.7)
        x = _sweep(n, 520, 160, 0.04) * env(n, 0.002, 0.06) * 0.9
        x += lp(noise(n, rng), 1200) * env(n, 0.001, 0.03) * 0.8
        for k in range(8):
            at = rng.uniform(0.03, 0.4)
            m = N(0.05)
            place(x, _sweep(m, rng.uniform(500, 1400), rng.uniform(900, 2200), 0.01) * env(m, 0.002, 0.012) * 0.25, at)
        return verb(x, IR_SMALL, 0.2, dur=0.7)
    if kind == 'chalumeau':      # bouffée de flamme : souffle large, crépitement
        n = N(0.45)
        x = bp(noise(n, rng), 250, 3500) * env(n, 0.02, 0.16) * 0.9
        x += lp(noise(n, rng), 180) * env(n, 0.01, 0.2) * 0.8
        for k in range(20):
            place(x, hp(noise(N(0.003), rng), 2500) * rng.uniform(0.1, 0.4), rng.uniform(0, 0.35))
        return sat(x, 1.3)
    if kind == 'arbalete':       # corde qui claque, bois, sifflement du carreau
        n = N(0.9)
        x = modal(n, [196, 392, 590, 790, 1180], [0.08, 0.06, 0.05, 0.04, 0.03], [0.8, 0.5, 0.35, 0.25, 0.15], rng) * env(n, 0.001, 0.1)
        x += click(n, 700, 0.03, rng) * 0.6
        x += bp(noise(n, rng), 2000, 7000) * env(n, 0.03, 0.08) * 0.25
        return verb(x, IR_MID, 0.22, dur=0.9)
    if kind in ('masse', 'baton'):   # vent du coup ou décharge : crépitement électrique, claquement
        n = N(1.2 if kind == 'baton' else 0.9)
        t = tt(n)
        x = np.zeros(n)
        if kind == 'masse':
            x += bp(noise(n, rng), 300, 2400) * np.exp(-((t - 0.12) / 0.07) ** 2) * 0.6
        cr = np.zeros(n)
        for k in range(160 if kind == 'baton' else 70):
            at = abs(rng.normal(0.1, 0.12 if kind == 'baton' else 0.06))
            place(cr, hp(noise(N(0.004), rng), 1800) * rng.uniform(0.2, 1) * np.exp(-at / 0.25), at)
        x += cr * 0.8
        f = 1500 * np.exp(-t / 0.06) + 120
        sw = 2 * ((np.cumsum(f) / SR) % 1) - 1
        x += lp(sw, 5000) * env(n, 0.08 if kind == 'masse' else 0.001, 0.1) * 0.4
        x += lp(noise(n, rng), 150) * env(n, 0.1, 0.25) * (2.0 if kind == 'baton' else 1.2)
        return verb(sat(x, 1.8), IR_BIG, 0.35, dur=n / SR)
    return np.zeros(N(0.1))


def make_craft():
    lv = {'riveteuse': 0.85, 'lancescie': 0.8, 'impulsion': 0.97, 'acide': 0.75, 'chalumeau': 0.7, 'arbalete': 0.8,
          'masse': 0.85, 'baton': 0.95}
    for kind, l in lv.items():
        for k in range(3):
            write(f'shot_{kind}_{k}', craft_shot(kind, 700 + k * 13 + len(kind)), 0.97 * l)
    rng = np.random.default_rng(77)
    for k in range(2):               # explosion du carreau
        n = N(2.6)
        x = lp(noise(n, rng), 900) * env(n, 0.003, 0.35) * 1.6
        x += _sweep(n, 90, 24, 0.25) * env(n, 0.002, 0.5) * 1.6
        for j in range(40):
            place(x, click(N(0.06), rng.uniform(1200, 3500), 0.02, rng) * rng.uniform(0.05, 0.25), rng.uniform(0.15, 1.4))
        write(f'boom_{k}', verb(sat(x, 2.2), IR_BIG, 0.5, dur=2.6), 0.97)
    for k in range(2):               # acide qui ronge (grésillement, bulles)
        n = N(1.4)
        x = hp(noise(n, rng), 3000) * env(n, 0.03, 0.6) * 0.5 * (1 + 0.4 * smooth_noise(n, 9, rng))
        for j in range(25):
            m = N(0.04)
            place(x, _sweep(m, rng.uniform(400, 1200), rng.uniform(800, 2000), 0.01) * env(m, 0.002, 0.01) * 0.3, rng.uniform(0, 1.1))
        write(f'acid_{k}', x, 0.6)
    for k in range(3):               # lame qui frappe (chair ou mur)
        n = N(0.5)
        x = click(n, rng.uniform(1600, 2400), 0.12, rng) * 0.7 + bp(noise(n, rng), 2000, 8000) * env(n, 0.001, 0.08) * 0.4
        write(f'saw_hit_{k}', verb(x, IR_SMALL, 0.2, dur=0.5), 0.8)


# ------------------------------------------------------------------ zombies spéciaux (étape 11, speciaux.gd)
def make_speciaux():
    """Le hurleur : un cri aigu qui monte et se déchire (2,2 s, joué en 3D sur sa voix). Le gonflé : il éclate (coup
    mou et mouillé, giclée, sifflement du gaz)."""
    rng = np.random.default_rng(1111)
    for i in range(3):
        d = 2.3
        f = rng.uniform(520, 640)
        x = voice(d, [(0, f * 0.7), (0.35, f * 1.3), (1.2, f * 1.75), (1.9, f * 1.5), (d, f * 0.9)],
                  [(0, 'ah'), (0.4, 'aa'), (1.4, 'eh'), (d, 'eh')], growl=0.55, breath=1.4, rng=rng, fry=0.7, jit=0.09)
        x += voice(d, [(0, f * 1.02), (0.4, f * 1.9), (1.3, f * 2.4), (d, f * 1.1)],
                   [(0, 'eh'), (1.0, 'eh'), (d, 'ah')], growl=0.2, breath=0.8, rng=rng, fry=0.4, jit=0.1) * 0.45
        x *= np.clip(tt(len(x)) / 0.12, 0, 1) * np.clip((d - tt(len(x))) / 0.5, 0, 1)
        x = sat(hp(x, 250) * 2.5, 2.6)
        write(f'hurleur_cri_{i}', verb(x, IR_MID, 0.3, dur=d + 0.8), 0.95)
    for i in range(2):
        d = 2.2
        n = N(d)
        x = lp(noise(n, rng), 220) * env(n, 0.004, 0.12) * 2.2                     # coup mou
        x += _sweep(n, 120, 40, 0.12) * env(n, 0.002, 0.2) * 1.4
        x += bp(noise(n, rng), 500, 2500) * env(n, 0.01, 0.18) * 0.9               # giclée
        for j in range(18):
            m = N(0.05)
            place(x, _sweep(m, rng.uniform(300, 900), rng.uniform(150, 400), 0.02) * env(m, 0.001, 0.02) * rng.uniform(0.2, 0.5), rng.uniform(0.05, 0.6))
        x += hp(noise(n, rng), 3500) * env(n, 0.15, 0.9) * 0.25                    # le gaz qui siffle
        write(f'gonfle_boom_{i}', verb(sat(x, 1.6), IR_MID, 0.3, dur=d), 0.95)


# ------------------------------------------------------------------ sensation de tir (étape 12)
def make_tir():
    """Marques de touche : tête (un « tink » métallique clair, qu'on reconnaît sans regarder) et tête qui tombe
    (un coup sec et grave puis le même tintement, plus fort)."""
    rng = np.random.default_rng(1212)
    n = N(0.25)
    x = modal(n, [2650, 3980, 5300], [0.05, 0.03, 0.02], [1, 0.45, 0.2], rng) + click(n, 3200, 0.006, rng) * 0.6
    write('tick_head', x * 0.6)
    n = N(0.4)
    t = tt(n)
    y = np.sin(2 * np.pi * np.cumsum(160 * np.exp(-t / 0.04) + 70) / SR) * env(n, 0.001, 0.09) * 0.9
    y += lp(noise(n, rng), 1200) * env(n, 0.001, 0.03) * 0.5
    y += modal(n, [2200, 3300, 4400], [0.09, 0.05, 0.03], [1, 0.4, 0.2], rng) * 0.7
    write('tick_headkill', verb(y, IR_SMALL, 0.15, dur=0.5) * 0.75)


# ------------------------------------------------------------------ la vraie fin (étape 13, extraction.gd)
def make_extraction():
    """L'hélicoptère (boucle 6 s, jouée en 3D) : coups de pales graves (17 par seconde, un sur deux plus fort), souffle
    du rotor, sifflement de turbine, bourdon du rotor de queue. La fusée verte : allumage et chuintement."""
    rng = np.random.default_rng(1313)
    d = 8.0
    n = N(d)
    t = tt(n)
    x = np.zeros(n)
    f_bl = 17.0
    k = 0
    tb = 0.0
    while tb < d - 0.1:
        m = N(0.05)
        a = 1.0 if k % 2 == 0 else 0.62
        a *= 0.85 + 0.15 * np.sin(2 * np.pi * 0.7 * tb)
        thump = np.sin(2 * np.pi * 55 * tt(m)) * env(m, 0.002, 0.025) * 1.2
        slap = lp(noise(m, rng), 900) * env(m, 0.001, 0.012) * 0.9
        place(x, (thump + slap) * a, tb)
        tb += 1.0 / f_bl * rng.uniform(0.985, 1.015)
        k += 1
    x += bp(noise(n, rng), 200, 1400) * (0.22 + 0.08 * np.sin(2 * np.pi * f_bl / 2 * t))      # souffle du rotor
    wh = np.sin(2 * np.pi * 2350 * t + 0.002 * np.cumsum(rng.standard_normal(n))) * 0.035
    wh += np.sin(2 * np.pi * 4700 * t) * 0.012
    x += wh                                                                                   # turbine
    x += np.sign(np.sin(2 * np.pi * 92 * t)) * 0.04 * (0.7 + 0.3 * np.sin(2 * np.pi * 3 * t))  # rotor de queue
    x = loopify(sat(x * 1.4, 1.5), 1.5)[0]
    write_ogg('helico', x)
    n = N(3.0)
    y = hp(noise(n, rng), 1800) * env(n, 0.02, 2.6) * 0.5 + bp(noise(n, rng), 600, 3000) * env(n, 0.005, 0.3) * 0.8
    y += click(n, 1400, 0.01, rng) * 0.6
    write('fusee', y)


# ------------------------------------------------------------------ le bruit compte (étape 20)
def make_bruit():
    """Un zombie qui repère le joueur (une inspiration rauque puis un aboiement qui monte : on le reconnaît sans texte),
    la bouteille qui éclate, la brique qui tombe sur le béton, le lancer, et la sirène d'alarme d'une voiture (boucle de
    4 s : montée-descente rapide puis deux tons, comme une vraie)."""
    rng = np.random.default_rng(2020)
    for i in range(4):
        d = rng.uniform(1.0, 1.25)
        n = N(d)
        ins = bp(noise(N(0.32), rng), 900, 3800) * np.linspace(0.2, 1.0, N(0.32)) ** 2 * 0.5      # il aspire
        f = rng.uniform(120, 150)
        v = voice(d - 0.28, [(0, f), (0.12, f * 2.1), (0.45, f * 2.4), (d - 0.28, f * 1.1)],
                  [(0, 'uh'), (0.1, 'aa'), (0.5, 'ah'), (d - 0.28, 'oh')], growl=0.95, breath=1.0, rng=rng, fry=0.9, jit=0.11)
        v *= env(len(v), 0.03, (d - 0.28) * 0.45)
        x = np.zeros(n)
        place(x, ins, 0.0)
        place(x, sat(v * 3.2, 3.2), 0.26)
        write(f'zrepere_{i}', verb(hp(x, 90), IR_MID, 0.25, dur=d + 0.6), 0.95)
    for i in range(3):
        d = 1.4
        n = N(d)
        x = hp(noise(n, rng), 2500) * env(n, 0.001, 0.06) * 1.3                                   # l'éclat
        x += lp(noise(n, rng), 600) * env(n, 0.001, 0.02) * 0.8                                   # le choc
        for j in range(40):                                                                        # les morceaux
            m = N(0.25)
            fs = rng.uniform(2200, 9000, 3)
            place(x, modal(m, fs, rng.uniform(0.01, 0.05, 3), [1, 0.5, 0.3], rng) * rng.uniform(0.05, 0.4) * np.exp(-j / 18),
                  rng.uniform(0.0, 0.08) + rng.exponential(0.12))
        write(f'verre_{i}', verb(x, IR_SMALL, 0.25, dur=d), 0.95)
    for i in range(2):
        d = 0.9
        n = N(d)
        t = tt(n)
        x = np.sin(2 * np.pi * np.cumsum(90 * np.exp(-t / 0.03) + 55) / SR) * env(n, 0.001, 0.07) * 1.2
        x += bp(noise(n, rng), 300, 2600) * env(n, 0.001, 0.05) * 0.9                             # grain de la brique
        m = N(0.2)
        b = (lp(noise(m, rng), 900) * env(m, 0.001, 0.03) + bp(noise(m, rng), 1500, 5000) * env(m, 0.001, 0.02) * 0.3) * 0.45
        place(x, b, rng.uniform(0.16, 0.22))                                                      # un rebond
        place(x, b * 0.4, rng.uniform(0.3, 0.36))
        write(f'brique_{i}', verb(x, IR_SMALL, 0.2, dur=d), 0.95)
    for i in range(2):
        n = N(0.35)
        t = tt(n)
        w = bp(noise(n, rng), 300, 1800) * np.sin(np.pi * t / 0.35) ** 2 * 0.6
        write(f'lancer_{i}', w, 0.6)
    d = 4.0
    n = N(d)
    t = tt(n)
    f = np.where(t < 2.0, 1050 + 450 * np.sin(2 * np.pi * 3.0 * t),                               # montée-descente
                 np.where((t * 2.5) % 1.0 < 0.5, 1400.0, 900.0))                                   # deux tons
    ph = np.cumsum(f) / SR
    x = np.sign(np.sin(2 * np.pi * ph)) * 0.5 + np.sin(2 * np.pi * ph * 2) * 0.2
    x = bp(x, 500, 5000) * 0.8
    x = loopify(x, 0.05)[0]
    write_ogg('sirene', x)


# ------------------------------------------------------------------ la fouille (étape 21)
def make_fouille():
    """On fouille (1,3 s) : froissements de tissu et de papier, petits chocs d'objets qu'on déplace, un tiroir qui
    glisse. Porte de casier en tôle qui s'ouvre (grincement court, claquement de la tôle) ; tiroir de métal."""
    rng = np.random.default_rng(2121)
    for i in range(3):
        d = 1.35
        n = N(d)
        x = bp(noise(n, rng), 1500, 7000) * (0.15 + 0.85 * np.clip(smooth_noise(n, 11, rng), 0, 1)) * 0.35   # tissu, papier
        for j in range(rng.integers(5, 9)):                                                                 # objets déplacés
            m = N(0.12)
            place(x, modal(m, rng.uniform(500, 2600, 3), rng.uniform(0.01, 0.04, 3), [1, 0.5, 0.3], rng) * rng.uniform(0.2, 0.6),
                  rng.uniform(0.05, d - 0.2))
        m = N(0.35)
        place(x, bp(noise(m, rng), 300, 1500) * env(m, 0.05, 0.2) * 0.4, rng.uniform(0.1, 0.8))              # un tiroir glisse
        write(f'fouille_{i}', small_room(x * env(n, 0.05, d * 0.6), 0.25), 0.8)
    for i in range(2):
        d = 0.9
        n = N(d)
        t = tt(n)
        f = 700 + 500 * np.sin(2 * np.pi * 2.5 * t)
        cr = np.sign(np.sin(2 * np.pi * np.cumsum(f * (1 + 0.1 * smooth_noise(n, 30, rng))) / SR)) * env(n, 0.05, 0.25) * 0.12
        x = bp(cr, 600, 4000)                                                                             # gond qui grince
        m = N(0.5)
        place(x, modal(m, [180, 410, 760, 1220], [0.08, 0.05, 0.04, 0.03], [1, 0.6, 0.4, 0.2], rng) * 0.9, 0.32)   # la tôle
        write(f'casier_{i}', small_room(x, 0.3), 0.85)


def _souffle(n, rng, lo, hi, forms):
    """Un souffle : bruit passé dans les résonances de la bouche et de la gorge, enveloppe en cloche."""
    src = noise(n, rng) * (0.6 + 0.4 * np.abs(smooth_noise(n, 25, rng)))
    x = bp(src, lo, hi) * 0.4
    for f, bw, a in forms:
        x += bp(src, f - bw / 2, f + bw / 2, 2) * a
    t = np.linspace(0, 1, n)
    return x * np.sin(np.pi * t) ** 1.4


def make_souffle():
    """Étape 23 : la respiration du joueur. Après une course : inspiration courte par la bouche, expiration forte (un
    peu de voix dans la gorge) ; plus calme ensuite. Le hoquet quand on relâche le souffle retenu (lunette). La lampe
    qu'on secoue : piles qui cognent dans le tube, ressort, petit claquement de l'interrupteur."""
    rng = np.random.default_rng(2323)
    for i in range(4):                                                        # essoufflé
        d_in, d_ex = rng.uniform(0.26, 0.34), rng.uniform(0.36, 0.48)
        x = np.zeros(N(d_in + d_ex + 0.15))
        place(x, _souffle(N(d_in), rng, 1200, 6500, [(2400, 900, 0.5), (4200, 1200, 0.3)]) * 0.55, 0.0)
        ex = _souffle(N(d_ex), rng, 300, 4500, [(650, 300, 0.9), (1150, 400, 0.6), (2500, 700, 0.35)])
        tn = tt(N(d_ex))
        ex += np.sin(2 * np.pi * np.cumsum(np.full(N(d_ex), rng.uniform(105, 125))) / SR) * 0.05 * np.sin(np.pi * tn / d_ex) ** 3
        place(x, ex, d_in + rng.uniform(0.03, 0.07))
        write(f'souffle_fort_{i}', small_room(x, 0.12), 0.8)
    for i in range(3):                                                        # on reprend son souffle
        d_in, d_ex = rng.uniform(0.7, 0.9), rng.uniform(0.9, 1.2)
        x = np.zeros(N(d_in + d_ex + 0.3))
        place(x, _souffle(N(d_in), rng, 900, 5000, [(1800, 900, 0.4)]) * 0.4, 0.0)
        place(x, _souffle(N(d_ex), rng, 250, 3500, [(600, 300, 0.7), (1100, 400, 0.4)]), d_in + 0.15)
        write(f'souffle_calme_{i}', small_room(x, 0.1), 0.6)
    for i in range(2):                                                        # souffle retenu qu'on relâche
        x = np.zeros(N(1.5))
        place(x, _souffle(N(0.22), rng, 1500, 7000, [(2800, 1000, 0.6)]) * 0.7, 0.0)
        place(x, _souffle(N(1.1), rng, 250, 4000, [(600, 300, 1.0), (1200, 500, 0.6), (2400, 700, 0.3)]), 0.25)
        write(f'souffle_relache_{i}', small_room(x, 0.12), 0.8)
    for i in range(2):                                                        # la lampe secouée
        d = 0.75
        x = np.zeros(N(d))
        for k in range(3):                                                    # trois secousses
            t0 = 0.05 + k * 0.2 + rng.uniform(-0.02, 0.02)
            for j in range(rng.integers(3, 6)):                               # les piles cognent
                m = N(0.05)
                place(x, modal(m, rng.uniform(1800, 4200, 3), rng.uniform(0.004, 0.012, 3), [1, 0.6, 0.4], rng) * rng.uniform(0.3, 0.8),
                      t0 + rng.uniform(0, 0.06))
            m = N(0.08)
            place(x, bp(noise(m, rng), 2500, 9000) * env(m, 0.002, 0.02) * 0.25, t0)          # le ressort
        m = N(0.03)
        place(x, modal(m, [3200, 5100], [0.004, 0.003], [1, 0.5], rng) * 0.6, 0.68)            # l'interrupteur
        write(f'secouer_{i}', small_room(x, 0.15), 0.8)


def _loin(x, rng, lpf=2200, echoes=((0.21, 0.35), (0.47, 0.22), (0.83, 0.12))):
    """Ce qu'on entend de loin dans une ville vide : aigus mangés par la distance, échos sur les façades."""
    y = lp(x, lpf, 2)
    out = np.zeros(len(y) + N(1.2))
    place(out, y, 0.0)
    for d, a in echoes:
        place(out, lp(y, lpf * 0.7) * a, d + rng.uniform(-0.03, 0.03))
    return verb(out, IR_MID, 0.25, dur=len(out) / SR + 0.3)


def make_vivant():
    """Étape 24 : la ville vivante. Corbeaux (cri rauque « kraa », deux à trois fois) et leur envol (battements
    d'ailes) ; au loin : chiens qui aboient, coups de feu d'autres survivants (seuls ou en rafale)."""
    rng = np.random.default_rng(2424)
    for i in range(4):                                                        # cris de corbeau
        x = np.zeros(N(1.6))
        at = 0.0
        for k in range(int(rng.integers(2, 4))):
            d = rng.uniform(0.22, 0.34)
            f = rng.uniform(480, 620)
            v = voice(d, [(0, f * 0.92), (d * 0.3, f * 1.06), (d, f * 0.8)], [(0, 'aa'), (d * 0.5, 'ah'), (d, 'aa')],
                      growl=0.95, breath=0.5, rng=rng, fry=0.9, jit=0.12)
            v = hp(v, 500) * np.sin(np.pi * np.linspace(0, 1, len(v))) ** 0.6
            place(x, v, at)
            at += d + rng.uniform(0.18, 0.32)
        write(f'corbeau_{i}', _loin(x[:N(at + 0.2)], rng, 7000, ((0.19, 0.18), (0.41, 0.09))), 0.85)
    for i in range(2):                                                        # envol
        d = 1.4
        x = np.zeros(N(d))
        t0 = 0.0; per = 0.09
        while t0 < d - 0.15:
            m = N(0.07)
            place(x, bp(noise(m, rng), 180, 1600) * np.sin(np.pi * np.linspace(0, 1, m)) ** 2 * rng.uniform(0.6, 1.0), t0)
            t0 += per * rng.uniform(0.9, 1.1); per *= 1.06
        write(f'envol_{i}', _loin(x * env(N(d), 0.0, 0.9), rng, 6000, ((0.15, 0.12),)), 0.8)
    for i in range(3):                                                        # chiens au loin
        x = np.zeros(N(2.2))
        at = 0.0
        for k in range(int(rng.integers(2, 5))):
            d = rng.uniform(0.12, 0.2)
            f = rng.uniform(300, 430) * (1.0 if i != 2 else 1.35)
            v = voice(d, [(0, f), (d * 0.25, f * 1.3), (d, f * 0.75)], [(0, 'uh'), (d * 0.3, 'aa'), (d, 'uh')],
                      growl=0.6, breath=0.6, rng=rng, fry=0.5, jit=0.08)
            place(x, v * np.sin(np.pi * np.linspace(0, 1, len(v))) ** 0.5, at)
            at += d + rng.uniform(0.25, 0.5)
        write(f'chien_{i}', _loin(x[:N(at + 0.2)], rng, 1800), 0.7)
    for i in range(3):                                                        # coups de feu lointains
        x = np.zeros(N(2.4))
        shots = [1, 3, 6][i]
        at = 0.0
        for k in range(shots):
            m = N(0.12)
            sh = noise(m, rng) * env(m, 0.0005, 0.018) + lp(noise(m, rng), 300) * env(m, 0.002, 0.05) * 1.5
            place(x, sh, at)
            at += rng.uniform(0.11, 0.16) if i == 2 else rng.uniform(0.35, 0.8)
        write(f'tirs_loin_{i}', _loin(x[:N(at + 0.3)], rng, 1500, ((0.31, 0.45), (0.62, 0.3), (1.05, 0.18), (1.5, 0.1))), 0.8)
    for i in range(2):                                                        # sirène deux tons, très loin
        d = 9.0
        n = N(d)
        t = tt(n)
        per = [1.25, 1.1][i]
        f = np.where((t / per) % 1.0 < 0.5, [435.0, 470.0][i], [580.0, 625.0][i])
        ph = np.cumsum(f) / SR
        x = (np.sin(2 * np.pi * ph) + 0.35 * np.sin(4 * np.pi * ph) + 0.15 * np.sin(6 * np.pi * ph)) * 0.5
        x *= np.clip(np.minimum(t / 2.5, (d - t) / 3.0), 0, 1) ** 1.5 * (0.8 + 0.2 * np.sin(2 * np.pi * 0.23 * t))
        write(f'sirene_loin_{i}', _loin(x, rng, 1600, ((0.33, 0.4), (0.71, 0.25), (1.2, 0.12))), 0.6)


# ------------------------------------------------------------------ armes de corps à corps et tronçonneuse (melee.gd)
def _elan(d, f0, f1, rng, grave=0.0):
    """L'air fendu : un souffle dont la hauteur monte puis retombe au passage de l'arme."""
    n = N(d); t = tt(n) / d; x = np.zeros(n); w = noise(n, rng); pas = 480
    for i in range(0, n, pas):
        c = f0 + (f1 - f0) * np.sin(np.pi * min(1, (i / n) * 1.15)) ** 2
        a = max(0, i - 2000); seg = bp(w[a:i + pas], c * 0.7, c * 1.5)
        x[i:i + pas] = seg[-min(pas, n - i):] if i + pas <= n else seg[-(n - i):]
    x *= np.sin(np.pi * np.clip(t * 1.1, 0, 1)) ** 2.2
    if grave: x += lp(noise(n, rng), 260) * np.sin(np.pi * t) ** 3 * grave
    return x


def _mouille(n, rng, k=14, f=(180, 900)):
    """Bruits de chair : petites bulles et succions rapprochées."""
    x = np.zeros(n)
    for _ in range(k):
        m = N(rng.uniform(0.02, 0.07))
        place(x, _sweep(m, rng.uniform(*f), rng.uniform(90, 260), 0.012) * env(m, 0.002, 0.016) * rng.uniform(0.2, 0.7), rng.uniform(0.0, n / SR * 0.6))
    return x


def make_gouttes():
    """Une goutte dans une flaque, sous une grande voûte."""
    rng = np.random.default_rng(77)
    for i in range(4):
        n = N(0.35); f = rng.uniform(850, 1250); t = tt(n)
        x = np.sin(2 * np.pi * np.cumsum(f * (1 + 1.1 * np.exp(-t / 0.012) * -0.35 + 0.9 * t)) / SR) * env(n, 0.001, 0.035)
        x += click(n, f * 2.6, 0.003, rng) * 0.25 + place(np.zeros(n), np.sin(2 * np.pi * f * 1.6 * tt(N(0.05))) * env(N(0.05), 0.001, 0.012), 0.055) * 0.35
        write(f'goutte_{i}', verb(x, ir_bunker(rt60=1.9, seed=20 + i), 0.45, dur=1.6), 0.5)


def make_melee():
    rng = np.random.default_rng(2612)
    for i in range(4):
        write(f'elan_leger_{i}', _elan(rng.uniform(0.22, 0.28), 700, 3400, rng), 0.5)
        write(f'elan_lourd_{i}', _elan(rng.uniform(0.34, 0.42), 320, 1500, rng, 0.8), 0.6)
    for i in range(4):                                        # la lame entre : sifflement bref, chair, os
        n = N(0.55); x = hp(noise(n, rng), 2600) * env(n, 0.001, 0.035) * 0.8
        x += bp(noise(n, rng), 300, 1500) * env(n, 0.003, 0.07) * 1.3 + _mouille(n, rng)
        x += _sweep(n, 170, 60, 0.05) * env(n, 0.001, 0.07) * 1.1
        for k in range(3): place(x, click(N(0.05), rng.uniform(900, 2400), 0.006, rng) * 0.6, rng.uniform(0.0, 0.05))
        write(f'tranche_{i}', verb(sat(x, 1.8), IR_SMALL, 0.12, dur=0.7), 0.95)
    for i in range(4):                                        # l'arme lourde : coup sourd, crâne qui craque
        n = N(0.7); x = _sweep(n, 150, 42, 0.05) * env(n, 0.001, 0.13) * 1.8 + lp(noise(n, rng), 500) * env(n, 0.001, 0.05) * 1.4
        for k in range(rng.integers(6, 11)):
            place(x, click(N(0.06), rng.uniform(700, 2600), rng.uniform(0.004, 0.012), rng) * rng.uniform(0.4, 1.1), rng.exponential(0.03))
        x += _mouille(n, rng, 10)
        write(f'ecrase_{i}', verb(sat(x, 2.0), IR_SMALL, 0.14, dur=0.8), 0.95)
    for i in range(3):                                        # un membre se détache : os qui casse net, succion, giclée
        n = N(1.0); x = click(n, 1300, 0.014, rng) * 1.4 + click(n, 620, 0.03, rng) * 0.9
        for k in range(7): place(x, click(N(0.05), rng.uniform(800, 3000), 0.007, rng) * 0.7, rng.uniform(0.01, 0.13))
        x += bp(noise(n, rng), 260, 1200) * np.clip(tt(n) / 0.05, 0, 1) * env(n, 0.05, 0.12) * 1.1 + _mouille(n, rng, 22)
        x += bp(noise(n, rng), 900, 3800) * env(n, 0.09, 0.3) * 0.28
        write(f'arrache_{i}', verb(sat(x, 1.7), IR_SMALL, 0.15, dur=1.0), 0.95)
    for i in range(2):                                        # le morceau tombe et roule
        n = N(0.4); x = _sweep(n, 120, 55, 0.04) * env(n, 0.001, 0.06) + _mouille(n, rng, 6) * 0.8 + lp(noise(n, rng), 700) * env(n, 0.001, 0.03)
        write(f'morceau_{i}', x, 0.8)
    n = N(1.3)                                                # le club : « ping » de titane ; la poêle : le gong
    write('golf_ping', verb(modal(n, [3150, 4720, 6900, 9300], [0.32, 0.2, 0.1, 0.06], [1, 0.6, 0.35, 0.2], rng) + click(n, 2400, 0.004, rng) * 0.8, IR_SMALL, 0.12, dur=1.2), 0.8)
    n = N(1.8)
    write('poele_gong', verb(modal(n, [388, 655, 1012, 1490, 2230], [0.75, 0.55, 0.4, 0.22, 0.1], [1, 0.8, 0.6, 0.45, 0.3], rng) + click(n, 900, 0.01, rng), IR_SMALL, 0.15, dur=1.7), 0.85)
    for i in range(2):                                        # métal contre mur
        n = N(0.7); f = rng.uniform(0.9, 1.15)
        write(f'metal_mur_{i}', verb(modal(n, [820 * f, 1930 * f, 3360 * f, 5200 * f], [0.12, 0.09, 0.05, 0.03], [1, 0.8, 0.5, 0.3], rng) + lp(noise(n, rng), 1500) * env(n, 0.001, 0.02) * 0.8, IR_SMALL, 0.2, dur=0.8), 0.8)
    # la tronçonneuse : un deux-temps, chaque explosion compte. d (s), tours (Hz, tableau), charge
    def moteur(d, hz, charge, seed):
        r = np.random.default_rng(seed); n = N(d); x = np.zeros(n); p = 0.0; prev = 0.0
        while p < d:
            f = float(hz(p)); m = N(0.03)
            c = np.sin(2 * np.pi * r.uniform(105, 125) * tt(m)) * env(m, 0.001, 0.009) * 1.3 + bp(noise(m, r), 300, 2600) * env(m, 0.0008, 0.005) * (1.0 + charge)
            place(x, c * r.uniform(0.75, 1.1), p); p += 1.0 / f * r.uniform(0.965, 1.035)
        t = tt(n); F = np.array([hz(a) for a in t[::480]]); F = np.interp(t, t[::480], F); ph = 2 * np.pi * np.cumsum(F) / SR
        x += (np.sign(np.sin(ph)) * 0.25 + np.sin(ph * 2.0) * 0.3 + np.sin(ph * 3.01) * 0.18) * (0.5 + charge * 0.6)
        x += bp(noise(n, r), 2500, 8000) * (0.04 + 0.16 * charge) * (0.6 + 0.4 * np.sign(np.sin(ph * 5)))          # la chaîne
        return peaking(sat(x, 2.2 + charge), 1500, 1.2, 5)
    write_ogg('tronco_ralenti', loopify(moteur(4.0, lambda t: 31 + 1.5 * np.sin(t * 9), 0.0, 1), 0.5)[0])
    write_ogg('tronco_fond', loopify(moteur(4.0, lambda t: 128 + 4 * np.sin(t * 23) + 3 * np.sin(t * 7), 0.9, 2), 0.5)[0])
    write_ogg('tronco_coupe', loopify(moteur(3.0, lambda t: 88 + 14 * np.sin(t * 31) + 8 * np.sin(t * 13), 1.0, 3) + bp(noise(N(3.0), rng), 300, 1600) * (0.5 + 0.5 * np.clip(smooth_noise(N(3.0), 18, rng), 0, 1)) * 0.9, 0.4)[0])
    d = 2.3; n = N(d); x = np.zeros(n)                        # deux coups de lanceur, puis elle prend
    for a in (0.0, 0.62):
        m = N(0.34); f = np.linspace(500, 1500, m)
        place(x, bp(noise(m, rng), 500, 3500) * np.sin(np.pi * tt(m) / 0.34) * (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * np.cumsum(f / 14) / SR))) * 0.8, a)
        place(x, moteur(0.2, lambda t: 24, 0.0, 9) * 0.35, a + 0.24)
    y = moteur(1.05, lambda t: 30 + 105 * np.exp(-((t - 0.35) / 0.22) ** 2), 0.5, 5); place(x, y / np.abs(y).max() * np.abs(x).max() * 1.5, 1.22)
    write('tronco_demarre', x, 0.95)


def _bip(freqs, d, forme=0.3, ec=0.05):
    """Petit son de menu : notes carrées adoucies, comme sur les vieilles consoles."""
    n = N(ec * len(freqs) + d); x = np.zeros(n)
    for i, f in enumerate(freqs):
        m = N(d); t = tt(m)
        y = (np.tanh(np.sin(2 * np.pi * f * t) * 3) * forme + np.sin(2 * np.pi * f * t) * (1 - forme) + np.sin(4 * np.pi * f * t) * 0.2) * env(m, 0.002, d * 0.35)
        place(x, y, i * ec)
    return lp(x, 7000)


def make_menu():
    rng = np.random.default_rng(77)
    write('zmbd_ligne', _bip([1180], 0.05), 0.5)
    write('zmbd_choix', _bip([780, 1170], 0.08), 0.6)
    write('zmbd_oui', _bip([660, 990, 1320], 0.12, 0.4), 0.7)
    write('zmbd_non', _bip([520, 350], 0.14, 0.5, 0.07), 0.7)
    write('zmbd_retour', _bip([620, 470], 0.08), 0.6)
    n = N(0.7); w = bp(noise(n, rng), 300, 5000) * env(n, 0.09, 0.14) * 0.5 + _sweep(n, 60, 420, 0.18) * env(n, 0.05, 0.16)
    place(w, _bip([440, 660, 880, 1320], 0.2, 0.4, 0.045) * 0.6, 0.06)
    write('zmbd_ouvre', verb(w, IR_SMALL, 0.2, dur=0.8), 0.85)
    n = N(0.45); w = bp(noise(n, rng), 300, 4000) * env(n, 0.03, 0.1) * 0.5 + _sweep(n, 480, 60, 0.12) * env(n, 0.01, 0.14)
    write('zmbd_ferme', verb(w, IR_SMALL, 0.15, dur=0.5), 0.75)


def _corde(f, d, tau, amps=(1, .5, .25)):
    n = N(d); t = tt(n)
    return sum(a * np.sin(2 * np.pi * f * (i + 1) * t) for i, a in enumerate(amps)) * env(n, 0.004, tau)


def make_bowling():
    rng = np.random.default_rng(1987)
    def bois(f, k=1.0):                                       # une quille : érable plastifié, claquement creux
        n = N(0.35)
        return modal(n, [f, f * 2.32, f * 3.9, f * 5.7], [0.045 * k, 0.028 * k, 0.016, 0.009], [1, .7, .45, .25], rng) + click(n, 2600, 0.003, rng) * 0.5 + lp(noise(n, rng), 900) * env(n, 0.0005, 0.012) * 0.8
    def chute(nb, d, etale):
        x = np.zeros(N(d)); place(x, lp(noise(N(0.3), rng), 260) * env(N(0.3), 0.001, 0.06) * 3.0, 0.0)
        for i in range(nb): place(x, bois(rng.uniform(560, 900), rng.uniform(0.8, 1.6)) * rng.uniform(0.25, 1.0), rng.exponential(etale))
        for i in range(nb): place(x, bois(rng.uniform(500, 800)) * rng.uniform(0.08, 0.3), rng.uniform(0.3, d - 0.5))
        return verb(sat(x, 1.6), IR_BUNKER if 'IR_BUNKER' in globals() else IR_SMALL, 0.22, dur=d + 0.6)
    for i in range(3): write(f'bow_strike_{i}', chute(26, 1.5, 0.10), 0.97)
    for i in range(3): write(f'bow_quilles_{i}', chute(6 + 2 * i, 1.0, 0.14), 0.85)
    n = N(0.5); write('bow_pose', verb(_sweep(n, 120, 48, 0.05) * env(n, 0.001, 0.11) * 1.6 + lp(noise(n, rng), 700) * env(n, 0.001, 0.03), IR_SMALL, 0.2, dur=0.7), 0.9)
    n = N(0.3); write('bow_prend', lp(noise(n, rng), 1400) * env(n, 0.03, 0.05) + _sweep(n, 200, 90, 0.05) * env(n, 0.004, 0.06), 0.6)
    n = N(3.4); t = tt(n); r = lp(noise(n, rng), 420) * (1 + 0.35 * np.sin(2 * np.pi * 7.3 * t)) + bp(noise(n, rng), 500, 1600) * 0.25 + np.sin(2 * np.pi * 62 * t) * 0.2 * (1 + 0.5 * smooth_noise(n, 9, rng))
    write_ogg('bow_roule', loopify(sat(r, 1.5), 0.4)[0], 0.8)
    n = N(1.4); x = sum(lp(noise(N(0.2), rng), 1100)[:0].sum() * 0 for _ in range(1)) + np.zeros(n); place(x, _sweep(N(0.4), 160, 60, 0.06) * env(N(0.4), 0.001, 0.09), 0); x += bp(noise(n, rng), 200, 900) * env(n, 0.05, 0.5) * 0.6
    write('bow_rigole', verb(x, IR_SMALL, 0.25, dur=1.6), 0.8)
    n = N(3.2); t = tt(n); x = np.sign(np.sin(2 * np.pi * 96 * t)) * 0.10 + lp(noise(n, rng), 1800) * 0.16 * (0.6 + 0.4 * np.sin(2 * np.pi * 11 * t))
    x *= np.clip(t / 0.15, 0, 1) * np.clip((3.0 - t) / 0.3, 0, 1)
    for a in (0.05, 1.1, 1.35, 2.3, 2.9): place(x, modal(N(0.4), [310, 720, 1430], [0.07, 0.04, 0.02], [1, .7, .4], rng) * 0.9, a)
    for i in range(10): place(x, bois(rng.uniform(600, 850)) * 0.25, 1.9 + rng.uniform(0, 0.5))
    write('bow_machine', verb(x, IR_SMALL, 0.25, dur=3.5), 0.75)
    x = np.zeros(N(2.2))                                      # la fanfare de l'écran : quatre notes et un accord
    for i, f in enumerate((523, 659, 784)): place(x, lp(np.tanh(_corde(f, 0.5, 0.12) * 2), 5000) * 0.6, i * 0.11)
    for f in (1047, 1319, 1568, 2093): place(x, lp(np.tanh(_corde(f, 1.6, 0.5) * 1.6), 6000) * 0.4, 0.34)
    write('bow_fete', verb(x, IR_SMALL, 0.2, dur=2.4), 0.8)
    n = N(1.2); write('bow_cle', verb(modal(n, [2637, 3951, 5274, 7040], [0.35, .25, .16, .1], [1, .7, .5, .3], rng) + np.roll(modal(n, [3136, 4699, 6272], [0.3, .2, .1], [.7, .5, .3], rng), N(0.09)), IR_SMALL, 0.2, dur=1.4), 0.7)
    n = N(0.6); x = _sweep(n, 150, 45, 0.05) * env(n, 0.001, 0.12) * 1.6 + _mouille(n, rng, 12)
    for k in range(9): place(x, click(N(0.05), rng.uniform(800, 2600), 0.009, rng), rng.exponential(0.035))
    write('bow_os', verb(sat(x, 2), IR_SMALL, 0.12, dur=0.8), 0.95)
    n = N(3.0); t = tt(n); x = lp(noise(n, rng), 340) * 0.9 * np.clip(t / 0.2, 0, 1) * np.clip((2.6 - t) / 0.5, 0, 1) + bp(noise(n, rng), 700, 1500) * 0.12 * (0.5 + 0.5 * np.sin(2 * np.pi * 5 * t))
    f = 210 + 30 * smooth_noise(n, 6, rng); x += np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR)) * 0.05 * np.clip(smooth_noise(n, 3, rng), 0, 1)
    place(x, modal(N(0.5), [190, 420, 860], [0.12, .07, .04], [1, .6, .4], rng) * 1.2, 2.55)
    write('bow_biblio', verb(x, IR_SMALL, 0.3, dur=3.4), 0.9)
    # le disque du jukebox : un disco à nous, 118 à la minute, huit mesures (la mineur, fa, do, sol)
    bt = 60 / 118; d = bt * 32; x = np.zeros((N(d + 1.0)))
    ac = [(220.0, 'm'), (174.6, 'M'), (261.6, 'M'), (196.0, 'M')]
    kick = _sweep(N(0.3), 170, 48, 0.035) * env(N(0.3), 0.001, 0.10) * 1.9; caisse = (hp(noise(N(0.25), rng), 1500) * env(N(0.25), 0.001, 0.06) + _sweep(N(0.25), 260, 180, 0.03) * env(N(0.25), 0.001, 0.05)) * 0.9
    char = hp(noise(N(0.12), rng), 7500) * env(N(0.12), 0.001, 0.018) * 0.35; ouvert = hp(noise(N(0.3), rng), 7000) * env(N(0.3), 0.001, 0.09) * 0.42
    mel = [(0, 12), (1.5, 15), (2, 17), (3, 19), (4, 17), (5.5, 15), (6, 12), (7, 10), (8, 12), (9.5, 15), (10, 19), (11, 22), (12, 24), (14, 22), (15, 19)]
    for b in range(32):
        place(x, kick, b * bt); place(x, char, b * bt); place(x, ouvert, (b + 0.5) * bt)
        if b % 2: place(x, caisse, b * bt)
        rt, q = ac[(b // 4) % 4]; base = rt / 4
        for h, o in ((0, 1), (0.5, 2), (0.75, 1)): place(x, lp(np.tanh(_corde(base * o, 0.24, 0.10, (1, .6, .5, .3)) * 1.8), 1300) * 0.75, (b + h) * bt)
        tr = [1, 1.189 if q == 'm' else 1.26, 1.498]
        for h in (0.5,): place(x, sum(lp(np.tanh(_corde(rt * a, 0.22, 0.06, (1, .5, .5, .3)) * 1.4), 4200) for a in tr) * 0.20, (b + h) * bt)
        if b % 4 == 0:
            m = N(bt * 4); tm = tt(m); nap = sum(np.sin(2 * np.pi * rt * 2 * a * tm + 0.6 * np.sin(2 * np.pi * 5.2 * tm)) + 0.4 * np.sin(2 * np.pi * rt * 4 * a * tm) for a in tr) * np.clip(tm / 0.25, 0, 1) * np.clip((bt * 4 - tm) / 0.2, 0, 1)
            place(x, nap * 0.075, b * bt)
    for r0 in (0, 16):
        for (b, no) in mel: place(x, lp(np.tanh(_corde(220 * 2 ** (no / 12), 0.42, 0.16, (1, .7, .5, .35, .2)) * 1.5), 5200) * 0.30, (b + r0) * bt)
    t = np.arange(len(x)) / SR; x = np.interp(t + 0.0006 * np.sin(2 * np.pi * 0.55 * t), t, x)                    # le disque voile un peu
    x += hp(noise(len(x), rng), 2500) * 0.006
    y = np.concatenate([x[:N(d)], x[:N(d)]]); write_ogg('bow_disco', fade(sat(y, 1.3), 0.01, 1.2), 0.85)
    # ------------------------------------------------------------ les esprits
    def souffle_voix(d, f0, f1, r):
        n = N(d); t = tt(n); f = np.interp(t, [0, d * .35, d], [f0, f1, f0 * .7]) * (1 + 0.03 * smooth_noise(n, 6, r)); ph = 2 * np.pi * np.cumsum(f) / SR
        x = np.sin(ph) * 0.4 + np.sin(ph * 1.503) * 0.25 + np.sin(ph * 2.01) * 0.15
        fc = np.clip(f * 2.2, 200, 6000); b = noise(n, r); lo = bp(b, 300, 900); hi = bp(b, 900, 2600); k = np.clip((fc - 400) / 1800, 0, 1)
        return (x + (lo * (1 - k) + hi * k) * 1.3) * env(n, d * 0.3, d * 0.35)
    IRG = ir_bunker(2.6, seed=31) if True else IR_SMALL
    for i in range(3):
        r = np.random.default_rng(300 + i)
        write(f'esprit_rale_{i}', verb(souffle_voix(r.uniform(1.6, 2.3), r.uniform(190, 260), r.uniform(280, 360), r), IRG, 0.55, dur=3.4), 0.6)
        write(f'esprit_cri_{i}', verb(sat(souffle_voix(0.9, 420, r.uniform(900, 1250), r) * 2, 2.0), IRG, 0.45, dur=2.0), 0.85)
        n = N(1.6); z = souffle_voix(1.5, 700, 1100, r); m = min(len(z), n); y = np.zeros(n); y[:m] = z[:m]; y += _sweep(n, 900, 70, 0.5) * env(n, 0.01, 0.4) * 0.5
        write(f'esprit_meurt_{i}', verb(y, IRG, 0.6, dur=3.0), 0.85)
        n = N(0.5); write(f'esprit_touche_{i}', verb(modal(n, [r.uniform(900, 1200), 2150, 3300], [0.09, .06, .04], [.6, .5, .3], r) * 0.5 + bp(noise(n, r), 800, 4200) * env(n, 0.002, 0.06), IRG, 0.35, dur=1.0), 0.7)
        n = N(1.8); w = np.flip(souffle_voix(1.7, 300, 520, r)); write(f'esprit_vient_{i}', verb(w, IRG, 0.5, dur=2.6), 0.75)
    n = N(1.0); write('esprit_elan', verb(_sweep(n, 70, 320, 0.45) * np.clip(tt(n) / 0.7, 0, 1) + bp(noise(n, rng), 200, 1400) * np.clip(tt(n) / 0.8, 0, 1) ** 2 * 0.8, IRG, 0.35, dur=1.6), 0.8)
    n = N(1.8); t = tt(n); write('esprit_boule', verb(lp(noise(n, rng), 380) * env(n, 0.05, 0.6) + np.sin(2 * np.pi * (110 - 25 * t) * t) * env(n, 0.03, 0.5) * 0.8, IRG, 0.3, dur=2.2), 0.8)
    n = N(4.0); t = tt(n); x = sum(np.sin(2 * np.pi * f * t + p) * a for f, p, a in ((55, 0, 1), (82.6, 1, .6), (110.4, 2, .4), (58.3, 3, .6))) * env(n, 0.6, 1.6)
    for a in (0.0, 0.42): place(x, _sweep(N(0.5), 90, 38, 0.06) * env(N(0.5), 0.002, 0.13) * 3, a)
    write('esprit_seance', verb(x + np.flip(bp(noise(n, rng), 300, 1800) * env(n, 0.01, 0.5)) * 0.5, IRG, 0.5, dur=5.0), 0.95)
    n = N(12.0); t = tt(n); x = sum(np.sin(2 * np.pi * f * t + 3 * np.sin(2 * np.pi * v * t)) * a * (0.6 + 0.4 * np.sin(2 * np.pi * v * 1.7 * t + f)) for f, v, a in ((49, .08, 1), (73.4, .11, .7), (98.6, .07, .4), (147.2, .13, .2), (311, .09, .06), (329.6, .1, .06)))
    x += bp(noise(n, rng), 250, 900) * 0.35 * (0.5 + 0.5 * np.clip(smooth_noise(n, 0.6, rng), -1, 1)); write_ogg('esprit_fond', loopify(x, 2.0)[0], 0.8)
    n = N(1.8); x = lp(noise(n, rng), 900) * 0.2 * env(n, 0.3, 0.6); f = 300 + 160 * tt(n); x += np.sign(np.sin(2 * np.pi * np.cumsum(f * (1 + 0.2 * smooth_noise(n, 14, rng))) / SR)) * 0.10 * env(n, 0.2, 0.5); place(x, modal(N(0.4), [240, 560, 1100], [0.1, .06, .03], [1, .6, .4], rng), 1.2)
    write('esprit_porte', verb(x, IR_SMALL, 0.3, dur=2.2), 0.9)
    for i in range(2): n = N(0.9); write(f'ouija_glisse_{i}', verb((bp(noise(n, rng), 700, 3200) * 0.5 + lp(noise(n, rng), 400) * 0.6) * np.sin(np.pi * np.clip(tt(n) / 0.75, 0, 1)) ** 2, IR_SMALL, 0.2, dur=1.0), 0.5)
    # ------------------------------------------------------------ les boîtes mystères : une boîte à musique un peu fausse, à nous
    def lame(f, d=1.6): n = N(d); return modal(n, [f, f * 2.76, f * 5.4], [.42, .16, .06], [1, .28, .12], rng)
    x = np.zeros(N(5.4)); no = [0, 7, 12, 10, 3, 8, 15, 14, 2, 7, 14, 12, 3, 10, 15, 19, 18, 12, 15, 19, 24, 23, 24]; a = 0.12
    for i, m in enumerate(no): place(x, lame(523.25 * 2 ** ((m + rng.uniform(-.07, .07)) / 12)) * (.5 + .1 * (i % 4 == 0)), a); a += .105 + .0045 * i
    for i, f in enumerate((130.8, 155.6, 174.6, 196, 130.8)): place(x, lame(f, 1.2) * .5, .12 + i * .68)
    n = N(.5); place(x, bp(noise(n, rng), 300, 1600) * env(n, .05, .1) * .5, 0); write('boite_musique', verb(x, IR_SMALL, .25, dur=5.6), .8)
    n = N(1.4); x = np.zeros(n); [place(x, lame(f, 1.2) * .5, .05 * i) for i, f in enumerate((783.99, 1046.5, 1318.5, 1568))]; write('boite_donne', verb(x, IR_SMALL, .25, dur=1.7), .8)
    n = N(.5); write('boite_ferme', verb(_sweep(n, 170, 60, .05) * env(n, .001, .09) * 1.6 + modal(n, [240, 610, 1340], [.06, .04, .02], [1, .6, .4], rng) + lp(noise(n, rng), 900) * env(n, .001, .03), IR_SMALL, .2, dur=.7), .9)
    x = np.zeros(N(2.0)); a = .05                              # le nain ricane
    for i in range(7): y = voice(.15, [(0, 420 - i * 22), (.15, 330 - i * 20)], [(0, 'eh'), (.15, 'ah')], growl=.3, breath=.5, rng=rng, fry=.2, jit=.05); place(x, y * env(len(y), .01, .05) * 3, a); a += .17 + .012 * i
    write('boite_nain', verb(sat(x, 2), IR_SMALL, .2, dur=2.2), .8)
    # ------------------------------------------------------------ l'Aspire Z
    def turbine(n, hz, r):
        t = tt(n); ph = 2 * np.pi * np.cumsum(hz) / SR
        return np.sin(ph) * .35 + np.sin(ph * 2.0) * .22 + np.sin(ph * 6.0) * .16 + np.sin(ph * 12.02) * .10 + bp(noise(n, r), 600, 6500) * .55 * np.clip(hz / 330, 0, 1) + lp(noise(n, r), 300) * .4
    n = N(4.0); t = tt(n); write_ogg('aspire_fond', loopify(sat(turbine(n, 330 + 3 * np.sin(2 * np.pi * 3 * t), rng), 1.6), 0.5)[0], 0.85)
    n = N(1.3); t = tt(n); x = turbine(n, 330 * (1 - np.exp(-t / 0.4)) + 5, rng) * np.clip(t / 0.05, 0, 1) * np.clip((1.3 - t) / 0.35, 0, 1); place(x, click(N(0.05), 1900, .006, rng) * 1.5, 0.0); write('aspire_demarre', sat(x, 1.5), 0.8)
    for i in range(4):                                         # avalé : étranglement, succion mouillée, puis le « ploc » au fond de la cuve
        r = np.random.default_rng(700 + i); n = N(0.95); t = tt(n); f = np.interp(t, [0, .16, .34, .95], [330, 170, 620, 330]) * r.uniform(.92, 1.08)
        x = turbine(n, f, r) * 0.6 * env(n, 0.01, 0.5) + _mouille(n, r, 26) * 1.2 + bp(noise(n, r), 250, 1300) * np.exp(-((t - .22) / .08) ** 2) * 1.6
        x += _sweep(n, 180, 950, 0.12) * np.exp(-((t - .27) / .06) ** 2) * 1.1; place(x, _sweep(N(.4), 150, 46, .05) * env(N(.4), .001, .1) * 2.2, .40)
        for k in range(6): place(x, click(N(.05), r.uniform(700, 2400), .008, r) * .8, r.uniform(.15, .5))
        write(f'aspire_avale_{i}', verb(sat(x, 1.9), IR_SMALL, .1, dur=1.1), .95)
    for i in range(3):                                         # il rote
        r = np.random.default_rng(800 + i); d = r.uniform(.7, 1.2); x = voice(d, [(0, 82), (d * .4, 66), (d, 48)], [(0, 'oh'), (d * .5, 'aa'), (d, 'oo')], growl=1.0, breath=.25, rng=r, fry=1.0, jit=.12); n = len(x)
        x *= env(n, .03, d * .6) * (0.6 + 0.4 * np.sign(np.sin(2 * np.pi * np.cumsum(26 + 8 * smooth_noise(n, 5, r)) / SR))); x = modal(n, [170, 410], [.02, .02], [.0, .0], r) + sat(x * 3, 2.4) + _mouille(n, r, 8) * .3
        write(f'aspire_rot_{i}', verb(x, IR_SMALL, .3, dur=d + .4), .8)
    n = N(1.6); t = tt(n); x = lp(noise(n, rng), 2600) * env(n, .001, .10) * 2.2 + _sweep(n, 220, 38, .07) * env(n, .001, .24) * 2.6 + _mouille(n, rng, 60) * 1.5 + bp(noise(n, rng), 300, 1800) * env(n, .02, .28)
    for k in range(22): place(x, click(N(.05), rng.uniform(600, 2600), .008, rng) * .7, rng.uniform(.05, .9))
    write('aspire_crache', verb(sat(x, 2.2), IR_SMALL, .2, dur=1.9), .98)
    write('aspire_plein', np.concatenate([_bip([880], .09, .6), np.zeros(N(.05)), _bip([880], .09, .6), np.zeros(N(.05)), _bip([620], .2, .6)]), .6)


if __name__ == '__main__':
    import sys
    only = sys.argv[1:] or ['guns', 'reloads', 'foley', 'zombies', 'world', 'loops', 'act2', 'wind', 'horror', 'craft', 'speciaux', 'tir', 'extraction', 'bruit', 'fouille', 'souffle', 'vivant', 'gouttes', 'melee', 'menu', 'bowling']
    for k in only:
        print('…', k, flush=True)
        {'guns': make_guns, 'reloads': make_reloads, 'foley': make_foley, 'zombies': make_zombies, 'world': make_world, 'loops': make_loops, 'act2': make_act2, 'wind': make_wind, 'horror': make_horror, 'craft': make_craft, 'speciaux': make_speciaux, 'tir': make_tir, 'extraction': make_extraction, 'bruit': make_bruit, 'fouille': make_fouille, 'souffle': make_souffle, 'vivant': make_vivant, 'gouttes': make_gouttes, 'melee': make_melee, 'menu': make_menu, 'bowling': make_bowling}[k]()
    print('ok', len(os.listdir(OUT)), 'fichiers')
