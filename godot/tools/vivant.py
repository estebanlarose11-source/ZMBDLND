#!/usr/bin/env python3
"""Étape 24 : le haut-parleur de l'armée qui répète le message d'évacuation au-dessus de la ville.
Voix « pierre » de Piper (fr_FR-upmc-medium, CC BY-SA 4.0), passée dans un mégaphone (bande étroite, saturation),
avec les échos des façades. Sortie : assets/vivant/hautparleur.ogg (et sa durée dans data/vivant.json)."""
import json
import os
import pathlib
import subprocess
import tempfile
import wave

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / 'assets' / 'vivant'
PY = os.environ.get('PIPER_PY', 'python3')
VOICE = os.environ.get('PIPER_VOICE', '/opt/piper/fr_FR-upmc-medium.onnx')

MESSAGE = ("Avis à la population. Ici l'armée. Le quartier est en quarantaine. "
           "Restez à l'intérieur, fermez vos portes et vos fenêtres. "
           "N'approchez pas des barrages : les soldats ont ordre de tirer. "
           "Ne laissez entrer personne qui a été mordu. Je répète : restez à l'intérieur.")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        raw = os.path.join(tmp, 'v.wav')
        subprocess.run([PY, '-m', 'piper', '-m', VOICE, '-s', '1', '--length-scale', '1.12', '-f', raw],
                       input=MESSAGE.encode(), check=True, capture_output=True)
        with wave.open(raw) as w:
            d = w.getnframes() / w.getframerate()
        total = d + 2.2
        fc = (
            "[0:a]aresample=22050,highpass=f=420,lowpass=f=3200,"
            "acompressor=threshold=-24dB:ratio=6:attack=3:release=80:makeup=6,"
            "asoftclip=type=hard:threshold=0.55,equalizer=f=1700:t=q:w=1.2:g=6,volume=0.8,"
            f"apad=whole_dur={total:.3f},asplit=4[a][b][c][d];"
            "[b]adelay=260|260,lowpass=f=2200,volume=0.42[b2];"
            "[c]adelay=610|610,lowpass=f=1700,volume=0.26[c2];"
            "[d]adelay=1050|1050,lowpass=f=1300,volume=0.14[d2];"
            "[a][b2][c2][d2]amix=inputs=4:normalize=0:duration=first,"
            "aecho=0.8:0.6:90|170:0.25|0.15,alimiter=limit=0.92,aformat=channel_layouts=mono[out]"
        )
        dst = str(OUT / 'hautparleur.ogg')
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', raw, '-filter_complex', fc, '-map', '[out]',
                        '-c:a', 'libvorbis', '-q:a', '3', dst], check=True)
    json.dump({'hautparleur': {'dur': round(total, 2), 'texte': MESSAGE}}, open(ROOT / 'data' / 'vivant.json', 'w'),
              ensure_ascii=False, indent=1)
    print(f'hautparleur {total:.1f} s')


if __name__ == '__main__':
    main()
