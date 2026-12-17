#!/usr/bin/env python3
"""Les ambiances du souterrain (étape 14 bis e), faites à partir de bruit filtré (aucun enregistrement extérieur).

    python3 godot/tools/souterrain_sons.py     → godot/assets/sfx/amb_egouts.ogg, amb_metro.ogg, goutte_0..2.wav

- égouts : l'eau qui coule dans la cunette (bruit filtré qui ondule), gouttes qui tombent dans l'eau, écho de la voûte ;
- métro : grondement grave du tunnel, souffle d'air, gouttes, grincements métalliques lointains.
Les boucles se raccordent sans clic (fondu enchaîné du début sur la fin).
"""
import pathlib, subprocess, numpy as np
from scipy.signal import butter, sosfilt

SR = 44100
OUT = pathlib.Path(__file__).resolve().parent.parent / 'assets' / 'sfx'
rng = np.random.default_rng(23)


def bp(x, lo, hi, order=2):
    return sosfilt(butter(order, [lo, hi], btype='band', fs=SR, output='sos'), x)


def lp(x, f, order=2):
    return sosfilt(butter(order, f, btype='low', fs=SR, output='sos'), x)


def slow(n, rate, seed):
    """Variation lente (0 → 1) : bruit très filtré."""
    r = np.random.default_rng(seed)
    k = max(4, int(n / SR * rate))
    pts = r.random(k + 3)
    xs = np.linspace(0, k, n)
    return np.interp(xs, np.arange(k + 3), pts)


def reverb(x, decay=1.6, wet=0.35):
    """Écho d'une voûte : réponse impulsionnelle de bruit qui décroît."""
    n = int(SR * decay)
    ir = rng.standard_normal(n) * np.exp(-np.linspace(0, 7, n))
    ir = lp(ir, 3500)
    ir[0] = 0
    y = np.convolve(x, ir)[:len(x)] / np.sqrt(np.sum(ir ** 2)) * 0.25
    return x * (1 - wet) + y * wet


def drip(pitch, dur=0.25):
    t = np.arange(int(SR * dur)) / SR
    f = pitch * (1 + 1.8 * np.exp(-t * 40))                    # la goutte : un « plic » qui descend
    s = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 22)
    s += rng.standard_normal(len(t)) * np.exp(-t * 300) * 0.3   # l'impact
    return s


def drips(n, every, seed, lo=700, hi=1600, gain=0.5):
    r = np.random.default_rng(seed)
    out = np.zeros(n)
    t = 0
    while True:
        t += int(r.exponential(every) * SR) + 2000
        if t >= n - SR: break
        d = drip(r.uniform(lo, hi)) * r.uniform(0.3, 1.0) * gain
        out[t:t + len(d)] += d
    return out


def loop(x, fade=2.0):
    k = int(SR * fade)
    w = np.linspace(0, 1, k)
    y = x[:-k].copy()
    y[:k] = x[:k] * w + x[-k:] * (1 - w)
    return y


def save(x, name):
    x = x / (np.max(np.abs(x)) + 1e-9) * 0.7
    wav = OUT / (name + '.wav')
    import wave
    with wave.open(str(wav), 'w') as w:
        w.setnchannels(x.shape[1] if x.ndim > 1 else 1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype('<i2').tobytes())
    if name.startswith('amb_'):
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', str(wav), '-c:a', 'libvorbis', '-q:a', '4', str(OUT / (name + '.ogg'))], check=True)
        wav.unlink()


def stereo(a, b):
    return np.stack([a, b], axis=1)


def egouts(sec=34):
    n = SR * (sec + 2)
    ch = []
    for s in (1, 2):
        w = rng.standard_normal(n)
        flow = bp(w, 180, 1400) * (0.55 + 0.45 * slow(n, 1.5, s))          # l'eau qui coule
        bub = bp(rng.standard_normal(n), 900, 3800) * (slow(n, 6, s + 10) ** 3) * 0.6   # clapotis
        low = lp(rng.standard_normal(n), 120) * 2.5                            # grondement du collecteur
        d = drips(n, 2.2, 40 + s)
        ch.append(reverb(flow + bub + low + d, 1.8, 0.4))
    return stereo(loop(ch[0]), loop(ch[1]))


def metro(sec=40):
    n = SR * (sec + 2)
    ch = []
    for s in (1, 2):
        rum = lp(rng.standard_normal(n), 70, 3) * 6.0 * (0.6 + 0.4 * slow(n, 0.4, s))   # tunnel
        air = bp(rng.standard_normal(n), 300, 2200) * 0.25 * (0.5 + 0.5 * slow(n, 0.7, s + 5))
        d = drips(n, 4.0, 60 + s, 500, 1100, 0.35)
        creak = np.zeros(n)
        r = np.random.default_rng(80 + s)
        for _ in range(3):                      # grincements métalliques lointains
            t0 = int(r.uniform(2, sec - 3) * SR)
            L = int(r.uniform(0.6, 1.4) * SR)
            t = np.arange(L) / SR
            f = r.uniform(300, 700) + 80 * np.sin(t * r.uniform(3, 9))
            c = np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR)) * np.sin(np.pi * t / t[-1]) ** 2 * 0.08
            creak[t0:t0 + L] += bp(c, 400, 3000)
        ch.append(reverb(rum + air + d + creak, 2.6, 0.5))
    return stereo(loop(ch[0]), loop(ch[1]))


if __name__ == '__main__':
    save(egouts(), 'amb_egouts')
    save(metro(), 'amb_metro')
    for i, p in enumerate([900, 1250, 1600]):
        save(reverb(np.concatenate([drip(p), np.zeros(SR // 2)]), 1.2, 0.45), f'goutte_{i}')
    print('ok')
