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
