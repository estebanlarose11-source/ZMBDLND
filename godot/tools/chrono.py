#!/usr/bin/env python3
"""Mesure : entoure chaque ligne du corps d'une fonction d'un chronomètre (pour l'essai --fluide). Travaille sur une copie :
python3 tools/chrono.py <copie du dossier godot> main.gd:_process fx.gd:tick …"""
import sys, re
R = sys.argv[1]
for a in sys.argv[2:]:
    f, fn = a.split(':'); p = f'{R}/scripts/{f}'; L = open(p).read().split('\n')
    i = next(k for k, l in enumerate(L) if re.match(rf'(static )?func {fn}\(', l)); j = i + 1
    while j < len(L) and (L[j].startswith('\t') or L[j].strip() == '' or L[j].startswith('#')): j += 1
    out = []
    for k in range(i + 1, j):
        l = L[k]; s = l.strip(); prof = globals().get('prof', 0)
        dans = prof > 0; prof += sum(l.count(c) for c in '([{') - sum(l.count(c) for c in ')]}'); t = re.match(r'\t*', l).group()
        appel = re.match(r'^(var \w+(: \w+)? :?= )?[\w.]+(\[[^\]]*\]\.\w+)?\(.*\)\s*(#.*)?$', s) and not s.startswith(('if', 'for', 'while', 'return', 'await', 'super'))
        if appel and not dans and prof == 0: out += [f'{t}var _c{k} := Time.get_ticks_usec()', l, f'{t}Chrono.n("{f}:{k+1} {re.sub(r"[^\w.() ]", "", s)[:46]}", _c{k})']
        else: out.append(l)
    L[i + 1:j] = out
    if 'const Chrono' not in '\n'.join(L): L.append('const Chrono = preload("res://scripts/chrono.gd")')
    open(p, 'w').write('\n'.join(L))
open(f'{R}/scripts/chrono.gd', 'w').write('''extends RefCounted
static var d := {}
static func n(k: String, t: int) -> void:
	var u := Time.get_ticks_usec() - t
	if not d.has(k): d[k] = [0, 0]
	d[k][0] += u; d[k][1] = maxi(d[k][1], u)
''')
