#!/usr/bin/env python3
"""Toutes les répliques du chapitre 1 → Doublage/textes.json (id, rôle, texte, filtre, fichier) et godot/data/{radio,julien,scenes}.json"""
import json, pathlib
R = pathlib.Path(__file__).resolve().parent.parent
U = R / 'unreal/ZMBLAND/Content/Data'; G = R / 'godot/data'
ROLE = {'ROUSSEL': 'Roussel', 'VALCOURT': 'Valcourt', 'JULIEN': 'Julien', 'ÉLISE': 'Elise', 'CAMILLE': 'Camille', 'MARC': 'Marc', 'PILOTE': 'Pilote',
        'OPÉRATEUR': 'Operateur', 'INÈS': 'Ines', 'SAMI': 'Sami'}
# dit face à face (pas de filtre radio)
FACE = {'draps', 'marc_appel', 'marc_ok', 'retrouve', 'poste', 'soin', 'qui_face'}
NOUV = [  # id, qui, texte : scènes et compagnons propres à la version Godot
 ('pro_1', 'JULIEN', "Trois jours que le complexe ne répond plus."),
 ('pro_2', 'ROUSSEL', "Mercier, le monte-charge arrive en bas. Dernière vérification. Vous êtes bien seul ?"),
 ('pro_3', 'JULIEN', "Oui. Seul."),
 ('pro_4', 'ROUSSEL', "Bien. Que ça reste comme ça."),
 ('pro_5', 'JULIEN', "Ma sœur travaille là-dessous. Ça, je le lui ai pas dit."),
 ('pro_6', 'JULIEN', "Merde ! Le plafond !"),
 ('pro_7', 'JULIEN', "Tiens bon, Élise. J'arrive."),
 ('vil_1', 'JULIEN', "Bellevigne… La semaine dernière, y avait des gamins dans cette rue."),
 ('vil_2', 'JULIEN', "Pas un bruit. J'aime pas ça."),
 ('cam_1', 'CAMILLE', "Recule. J'ai une barre de fer, et je sais m'en servir."),
 ('cam_2', 'JULIEN', "Doucement. Je suis tout seul, et je mords pas."),
 ('cam_3', 'CAMILLE', "C'est ce qu'ils disent tous. Juste avant."),
 ('cam_4', 'JULIEN', "Venez avec moi. On va trouver un moyen de sortir d'ici."),
 ('marc_1', 'JULIEN', "Vous êtes blessé ?"),
 ('marc_2', 'MARC', "Que l'amour-propre. Trente ans que je ferme cette réserve à clé, et c'est elle qui m'enferme."),
 ('marc_3', 'MARC', "Allez, passe devant. Je porte la trousse."),
 ('aveu_1', 'VALCOURT', "Monsieur Mercier… Coupez l'autre canal. Votre sœur a essayé de me prévenir."),
 ('aveu_2', 'JULIEN', "Prévenir de quoi ?"),
 ('aveu_3', 'VALCOURT', "Roussel ne laissera repartir personne. Pardonnez-moi. J'aurais dû parler bien avant."),
 ('eli_1', 'JULIEN', "Hé. Je suis là. C'est fini."),
 ('eli_2', 'ÉLISE', "J'ai lu leurs dossiers. Ils cherchent pas des survivants, Julien. Ils cherchent des témoins."),
 ('eli_3', 'JULIEN', "Alors on va leur en donner, des témoins."),
 ('col_1', 'JULIEN', "Oh non… C'est quoi, ce truc ?"),
 ('fin_1', 'JULIEN', "On rentre."),
 ('fin_2', 'ÉLISE', "Commandante… vous saignez ?"),
 ('fin_3', 'PILOTE', "Ce n'est rien. Juste une égratignure."),
 ('fin_4', 'ROUSSEL', "Ici Roussel. Ils ont décollé. Prévenez l'aéroport."),
 ('ines_appel', 'INÈS', "À l'aide ! Je suis dans l'hôpital ! Quelqu'un m'entend ?"),
 ('ines_ok', 'INÈS', "Merci. Je suis secouriste. Reste près de moi, je te soigne si ça tourne mal."),
 ('ines_soin', 'INÈS', "Bouge pas. Voilà, ça va tenir."),
 ('ines_suit', 'INÈS', "Je te suis."), ('ines_reste', 'INÈS', "D'accord, je reste là."),
 ('sami_appel', 'SAMI', "Hé ! À l'école ! Ne me laissez pas là !"),
 ('sami_ok', 'SAMI', "T'es un vrai, toi. Vas-y, avance, je couvre tes arrières."),
 ('sami_pousse', 'SAMI', "Dégage de lui !"),
 ('sami_suit', 'SAMI', "Je bouge avec toi."), ('sami_reste', 'SAMI', "Ça marche, je tiens la position."),
 ('barri_1', 'JULIEN', "Ça tiendra ce que ça tiendra."),
 ('golf_1', 'JULIEN', "Un mini-golf. Au milieu de tout ça. Allez… juste un trou."),
 ('golf_2', 'JULIEN', "Et voilà, dedans ! Élise va jamais me croire."),
 ('bijou_1', 'JULIEN', "Une bijouterie. La semaine dernière, ça valait une fortune. Aujourd'hui, je préfère une boîte de raviolis."),
]
lignes, radio, scenes = [], [], []
for e in json.load(open(U / 'radio.json')):
    q = e['who']; role = ROLE[q.split(' ·')[0]]
    f = None if role == 'Julien' or e['id'] in FACE else 'radio'
    lignes.append(dict(id=e['id'], role=role, txt=e['txt'], filtre=f, fichier=f"radio/{e['id']}.ogg"))
    radio.append({k: e[k] for k in ('id', 'txt', 'dur', 'who')})
for i, q, t in NOUV:
    role = ROLE[q]; f = 'radio' if role in ('Roussel', 'Valcourt') or i in ('ines_appel_radio',) else None
    lignes.append(dict(id=i, role=role, txt=t, filtre=f, fichier=f'radio/{i}.ogg'))
    radio.append(dict(id=i, txt=t, dur=round(len(t) / 15, 2), who=q))
jul = json.load(open(U / 'julien.json'))
for b in jul:
    for l in b['lines']:
        role = l['who']
        lignes.append(dict(id=l['audio'], role=role, txt=l['txt'], filtre=None, fichier=f"repliques/{l['audio']}.ogg", ton=b['tone']))
DIC = {'d03': 'Marchal', 'd05': 'Valcourt', 'd14': 'Claire', 'd18': 'Ferrand'}
for x in json.load(open(R / 'Doublage/repliques.json')):
    k = x['fichier'].split('/')
    if k[0] == 'dicta': lignes.append(dict(id=k[1][:-4], role=DIC[k[1][:-4]], txt=x['texte'], filtre='dicta', fichier=x['fichier']))
    if k[0] == 'vivant': lignes.append(dict(id='hautparleur', role='Armee', txt=x['texte'], filtre='megaphone', fichier=x['fichier']))
json.dump(lignes, open(R / 'Doublage/textes.json', 'w'), ensure_ascii=False, indent=0)
json.dump(radio, open(G / 'radio.json', 'w'), ensure_ascii=False, indent=1)
json.dump(jul, open(G / 'julien.json', 'w'), ensure_ascii=False, indent=0)
print(len(lignes), 'répliques', sum(len(l['txt']) for l in lignes), 'caractères')
