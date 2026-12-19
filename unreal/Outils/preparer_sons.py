#!/usr/bin/env python3
"""Prépare les sons du jeu pour Unreal (lot U2).

Les sons sont fabriqués par godot/tools/sfx.py et godot/tools/souterrain_sons.py (synthèse, aucun enregistrement
d'un autre jeu) dans godot/assets/sfx/. Ce script les copie dans unreal/Import/Sons/ en WAV 16 bits (Unreal importe
le WAV à coup sûr) : les .ogg (boucles : ambiances, musique) sont convertis avec ffmpeg et listés dans boucles.txt,
pour que zmb_import_sons.py les règle en boucle.

    python3 godot/tools/sfx.py && python3 godot/tools/souterrain_sons.py   # si godot/assets/sfx/ est vide
    python3 unreal/Outils/preparer_sons.py
"""
import os
import shutil
import subprocess
import sys

ICI = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.normpath(os.path.join(ICI, '..', '..', 'godot', 'assets', 'sfx'))
DST = os.path.normpath(os.path.join(ICI, '..', 'Import', 'Sons'))


def main():
    if not os.path.isdir(SRC) or not any(f.endswith('.wav') for f in os.listdir(SRC)):
        sys.exit('godot/assets/sfx/ est vide : lancer d\'abord godot/tools/sfx.py et godot/tools/souterrain_sons.py')
    os.makedirs(DST, exist_ok=True)
    boucles = []
    n = 0
    for f in sorted(os.listdir(SRC)):
        base, ext = os.path.splitext(f)
        if ext == '.wav':
            shutil.copy2(os.path.join(SRC, f), os.path.join(DST, f))
            n += 1
        elif ext == '.ogg':
            out = os.path.join(DST, base + '.wav')
            subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', os.path.join(SRC, f), '-c:a', 'pcm_s16le', out], check=True)
            boucles.append(base)
            n += 1
    with open(os.path.join(DST, 'boucles.txt'), 'w', encoding='utf-8') as fo:
        fo.write('\n'.join(boucles) + '\n')
    print('ok', n, 'sons dans', DST, '·', len(boucles), 'boucles')


if __name__ == '__main__':
    main()
