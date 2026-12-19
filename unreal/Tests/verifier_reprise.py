"""Contrôle du lot intégré depuis la racine du dépôt. Aucune écriture."""
import json
from pathlib import Path
racine=Path('unreal/ZMBLAND')
def lire(nom):
    return json.loads((racine/'Content/Data'/f'{nom}.json').read_text(encoding='utf-8-sig'))
jeu=lire('jeu')
docs=lire('documents')['docs']
radio=lire('radio')
pop=lire('population')
def unique(entrees):
    index={x['id']:x for x in entrees}
    if len(index)!=len(entrees):raise ValueError('Identifiants en double')
    return index
f=unique(jeu['fouille'])
d=unique(docs)
r=unique(radio)
if sum(k.startswith('q6_') for k in f)!=180:raise ValueError('Extension incomplète')
for i in range(1,9):
    iddoc=f'e{i:02}'
    sites=[x for x in f.values() if x.get('document')==iddoc]
    if len(sites)!=1 or not d[iddoc]['texte'] or sites[0].get('objet'):raise ValueError(iddoc)
    print(iddoc,sites[0]['id'],d[iddoc]['titre'])
src=racine/'Source/ZMBLAND'
pr=(src/'Progression/ZProgressionSubsystem.cpp').read_text(encoding='utf8')
for cle in ('hopital','victoire','r_lz','lz','lz_dehors','lz_vague','helico_pose','a_bord'):
    if not r[cle]['txt'] or f'Id=="{cle}"' not in pr: raise ValueError(cle)
    if any(m in r[cle]['txt'].lower() for m in ['rotor','hélicoptère','atterrissage','la horde']):raise ValueError(cle)
for p in ('ZRelais.h','ZSurvie.h','ZEntraide.h','Monde/ZSecours.cpp','Monde/ZQuartiers.cpp','Monde/ZPlan.inl','Monde/ZRects.inl','Monde/ZParcours.h'):
    if not (src/p).is_file():raise FileNotFoundError(p)
print(f"{len(f)} points, {len(d)} documents, {len(pop['zombies'])} zombies, 8 liaisons validées")

import re
from collections import Counter
atelier=(src/'Monde/ZAtelier.cpp').read_text(encoding="utf-8")
plans=re.findall(r'\{"(\w+)",\{([^}]+)\},\{([^}]+)\}\}',atelier)
assert len(plans)==5
sites=[]
for arme,cles,pieces in plans:
    emplacement=re.findall(r'"(\w+)"',cles)
    assert len(emplacement)==pieces.count("TEXT(")
    assert all(c in f for c in emplacement)
    sites.extend(emplacement)
assert len(set(sites))==len(sites)==16
armes=lire("armes")["WEAPONS"]
assert all(armes[arme]['craft'] for arme,_,_ in plans)
assert Counter(z['role'] for z in pop['zombies'] if 'role' in z)==dict(patrouille=3,hurleur=1,gonfle=2,rampant=3)
assert sorted(z['rang'] for z in pop['zombies'] if 'rang' in z)==[0,1,2]
fin=(src/'Monde/ZDepart.cpp').read_text(encoding='utf-8')
assert fin.count("case Fin::")==5
assert set(re.findall(r'FoundDocs.Contains\("(e\d+)"\)',fin))=={'e05','e06','e08'}
print("5 recettes, 16 lieux, 9 rôles, 5 dénouements")
