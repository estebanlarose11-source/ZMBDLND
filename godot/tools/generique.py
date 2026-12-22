#!/usr/bin/env python3
"""Le générique de fin (étape 13) : tiré de CREDITS.md (à la racine du dépôt), une ligne par modèle et son auteur.

    python3 godot/tools/generique.py   → godot/data/generique.txt

Format : « = titre », « # section », « nom<tab>auteur », ligne vide = espace.
"""
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, '..', '..', 'CREDITS.md')
OUT = os.path.join(HERE, '..', 'data', 'generique.txt')

out = ['= THE LAST BREATH · LA BRÈCHE', '', '# Un jeu fait pour son propriétaire, en 2026', 'Conception et demandes\tle propriétaire',
       'Programmation, sons, voix, niveaux\tClaude', '']
def flush(item):
    if not item: return
    names = re.findall(r'\*\*(.+?)\*\*', item)
    m = re.search(r'\bpar ([^,(→]+)', item.split('→')[0])
    who = m.group(1).strip() if m else ''
    if not who and names:                       # « **Nom**, auteur, adresse » (licences MIT et Apache)
        who = item.split('**')[2].strip(', ').split(', http')[0].strip()
    if names:
        out.append(' et '.join(names) + '\t' + who)
    elif item.startswith('Voix'):
        out.append('Voix « pierre » (fr_FR-upmc-medium), synthèse Piper\tUniversité Pierre-et-Marie-Curie')
    else:
        src = re.sub(r'\s*\(https?://[^)]*\)', '', item.split(' : ')[0]).strip()
        out.append(src + '\ttextures et modèles libres (CC0)')


item = ''
for line in open(SRC, encoding='utf-8').read().split('\n') + ['']:
    if line.startswith('## '):
        flush(item); item = ''
        out += ['', '# ' + re.sub(r'\s*\(.*$', '', line[3:]).strip()]
    elif line.startswith('- '):
        flush(item); item = line[2:]
    elif item and line.startswith('  ') and line.strip():
        item += ' ' + line.strip()
    else:
        flush(item); item = ''
out += ['', '', '# Merci d\'avoir joué', '']
open(OUT, 'w', encoding='utf-8').write('\n'.join(out) + '\n')
print(len(out), 'lignes →', OUT)
