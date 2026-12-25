#!/usr/bin/env python3
"""Refait dans export_presets.cfg la liste des images emballées à part (« Windows textures ») : toutes celles que le préréglage
« Windows » laisse de côté. Un nouveau personnage est donc toujours complet dans le jeu installé (panne de la version 20 : Lina).
tex4k n'est pas livré (trop lourd). Lancé par tools/windows.sh."""
import glob, os, re
os.chdir(os.path.dirname(os.path.abspath(__file__)) + '/..')
L = sorted(f for m in ('assets/humains/*.jpg', 'assets/humains/*.png', 'assets/zombies3d/*.jpg', 'assets/zombies3d/*.webp', 'assets/zombies3d/*.png', 'assets/ph/tex/*')
           for f in glob.glob(m) if os.path.exists(f + '.import'))
t = open('export_presets.cfg').read(); i = t.index('[preset.1]')
vieux = set(re.findall(r'res://([^"]+)', t[i:]))
u = re.sub(r'export_files=PackedStringArray\(.*?\)\n', lambda _: 'export_files=PackedStringArray(%s)\n' % ', '.join(f'"res://{f}"' for f in L), t[i:], count=1, flags=re.S)
open('export_presets.cfg', 'w').write(t[:i] + u)
print(f'{len(L)} images à part · ajoutées {sorted(set(L) - vieux)} · retirées {sorted(vieux - set(L))}')
