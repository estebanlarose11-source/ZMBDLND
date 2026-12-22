#!/usr/bin/env python3
"""Finition des voix : prises brutes (Doublage/produire.py, un .wav par réplique) → OGG du jeu.

    python3 tools/voix.py <dossier des prises>

Coupe les silences, met tout au même volume, ajoute l'effet (radio, dictaphone, mégaphone), écrit le fichier demandé par
Doublage/textes.json, met les vraies durées dans data/radio.json et data/julien.json, et calcule les formes de la
bouche (data/levres.json : [instant, forme, force], une par son). Liste les prises douteuses (trop courtes, trop longues).
"""
import json, os, re, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
import numpy as np, soundfile as sf
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); BRUT = sys.argv[1]
L = json.load(open(R + '/../Doublage/textes.json'))
FILTRES = {
    None: 'highpass=f=70,acompressor=threshold=-20dB:ratio=2.5:attack=6:release=120',
    'radio': 'highpass=f=300,lowpass=f=3450,acompressor=threshold=-24dB:ratio=5:attack=3:release=70,volume=3dB,alimiter=limit=0.9',
    'dicta': 'highpass=f=145,lowpass=f=5500,acompressor=threshold=-22dB:ratio=3.5',
    'megaphone': 'highpass=f=320,lowpass=f=3000,acompressor=threshold=-24dB:ratio=6,aecho=0.8:0.6:90|190:0.25|0.12',
    'spectre': 'asetrate=48000*0.80,aresample=48000,atempo=1.12,highpass=f=60,tremolo=f=5.5:d=0.25,aecho=0.8:0.75:70|140|260|420:0.45|0.35|0.28|0.18,acompressor=threshold=-24dB:ratio=3',
}
VOLUME = {None: -17.5, 'radio': -18, 'dicta': -19, 'megaphone': -16, 'spectre': -16}
SONS = [('eau', 'O', 2), ('oin', 'O', 2), ('ain', 'aa', 2), ('ein', 'E', 2), ('ien', 'E', 2), ('ou', 'U', 2), ('oi', 'O', 2), ('on', 'O', 2), ('an', 'aa', 2),
    ('en', 'aa', 2), ('in', 'E', 2), ('un', 'E', 2), ('au', 'O', 2), ('eu', 'U', 2), ('ai', 'E', 2), ('ei', 'E', 2), ('ch', 'CH', 1.3), ('ph', 'FF', 1.1),
    ('qu', 'KK', 1), ('gn', 'nn', 1), ('a', 'aa', 2), ('à', 'aa', 2), ('â', 'aa', 2), ('é', 'E', 1.8), ('è', 'E', 2), ('ê', 'E', 2), ('e', 'E', .7), ('i', 'I', 1.8),
    ('î', 'I', 1.8), ('y', 'I', 1.5), ('o', 'O', 2), ('ô', 'O', 2), ('u', 'U', 1.8), ('û', 'U', 1.8), ('ù', 'U', 1.8), ('p', 'PP', 1), ('b', 'PP', 1), ('m', 'PP', 1.1),
    ('f', 'FF', 1.1), ('v', 'FF', 1), ('t', 'DD', .9), ('d', 'DD', .9), ('n', 'nn', .9), ('l', 'nn', .9), ('s', 'SS', 1.1), ('ç', 'SS', 1.1), ('z', 'SS', 1),
    ('c', 'KK', .9), ('k', 'KK', .9), ('g', 'KK', .9), ('j', 'CH', 1.1), ('r', 'RR', .9), ('x', 'SS', 1.1)]
MUETTES = re.compile(r"(?<=\w)(es|ent|s|t|d|x|p|e)(?=[\s,.;:!?…'-]|$)")

def sons(t):
    t = MUETTES.sub('', t.lower().replace('’', "'")); out = []; i = 0
    while i < len(t):
        if t[i] in ',;:.!?…–': out.append((None, 3.0)); i += 1; continue
        for g, f, d in SONS:
            if t.startswith(g, i): out.append((f, d)); i += len(g); break
        else: i += 1
    return out

def levres(x, sr, txt):
    """Les sons du texte répartis sur les moments où la voix parle ; l'ouverture suit le volume."""
    p = int(sr * .02); n = len(x) // p
    if n < 3: return []
    e = np.sqrt((x[:n * p].reshape(n, p) ** 2).mean(1)); ref = np.percentile(e, 92) + 1e-6
    actif = e > ref * .11
    s = [q for q in sons(txt) if q[0]]
    if not s or not actif.any(): return []
    cum = np.cumsum(actif) / actif.sum(); d = np.cumsum([0] + [q[1] for q in s]) / sum(q[1] for q in s)
    out = []
    for k, (f, _) in enumerate(s):
        i = int(np.searchsorted(cum, d[k])); i = min(i, n - 1)
        out.append([round(i * .02, 2), f.lower(), round(float(np.clip(e[i:i + 5].mean() / ref, .25, 1)) * (.95 if f in ('aa', 'O', 'U', 'E', 'I') else .8), 2)])
    # les silences : la bouche se ferme
    i = 0
    while i < n:
        if not actif[i]:
            j = i
            while j < n and not actif[j]: j += 1
            if j - i > 7: out.append([round(i * .02, 2), 'pp', .15])
            i = j
        else: i += 1
    return sorted(out)

def une(l):
    src = f"{BRUT}/{l['id']}.wav"
    if not os.path.exists(src): return l, None, 'absente'
    x, sr = sf.read(src)
    if x.ndim > 1: x = x.mean(1)
    p = int(sr * .01); n = len(x) // p; e = np.sqrt((x[:n * p].reshape(n, p) ** 2).mean(1)); a = np.where(e > max(e.max() * .025, .0015))[0]
    if len(a) == 0: return l, None, 'muette'
    x = x[max(0, a[0] * p - int(.04 * sr)):min(len(x), a[-1] * p + int(.14 * sr))].astype(np.float32)
    k = int(.012 * sr); x[:k] *= np.linspace(0, 1, k); x[-k:] *= np.linspace(1, 0, k)
    dst = f"{R}/assets/{l['fichier']}"; os.makedirs(os.path.dirname(dst), exist_ok=True); tmp = f"{BRUT}/_{l['id']}.wav"; sf.write(tmp, x, sr)
    f = l.get('filtre')
    r = subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', tmp, '-af', f"{FILTRES[f]},loudnorm=I={VOLUME[f]}:TP=-1.5:LRA=9", '-ac', '1', '-ar', '48000', '-c:a', 'libvorbis', '-q:a', '5', dst], capture_output=True, text=True)
    os.remove(tmp)
    if r.returncode: return l, None, r.stderr[:80]
    dur = len(x) / sr; c = len(re.sub(r'\W', '', l['txt'])) / dur
    return l, (round(dur, 2), levres(x, sr, l['txt'])), ('débit %.0f lettres/s' % c if (c > 24 or c < 6.5) and dur > .8 else None)

with ThreadPoolExecutor(4) as ex: res = list(ex.map(une, L))
D, V = {}, {}
for l, r, pb in res:
    k = os.path.splitext(os.path.basename(l['fichier']))[0]
    if r: D[k] = r[0]; V[k] = r[1]
radio = json.load(open(R + '/data/radio.json'))
for m in radio:
    if m['id'] in D: m['dur'] = D[m['id']]
json.dump(radio, open(R + '/data/radio.json', 'w'), ensure_ascii=False, indent=1)
jul = json.load(open(R + '/data/julien.json'))
for m in jul:
    for q in m['lines']:
        if q.get('audio') in D: q['seconds'] = D[q['audio']]
json.dump(jul, open(R + '/data/julien.json', 'w'), ensure_ascii=False, indent=1)
json.dump(V, open(R + '/data/levres.json', 'w'), ensure_ascii=False, separators=(',', ':'))
pb = [(l['id'], l['role'], p) for l, r, p in res if p]
print(len(D), 'voix prêtes ·', sum(1 for x in pb if x[2] == 'absente'), 'pas encore produites')
for x in pb:
    if x[2] != 'absente': print('  à refaire ?', *x)
