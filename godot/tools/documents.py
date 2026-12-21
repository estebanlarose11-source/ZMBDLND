#!/usr/bin/env python3
"""Étape 22 : l'histoire racontée par le décor. Les 20 documents à trouver (notes, rapports, mails imprimés, carnets,
photos, affiches, dictaphones), les écritures sur les murs.

    python3 godot/tools/documents.py            → godot/data/documents.json, godot/assets/docs/*.png, godot/assets/dicta/*.ogg
    python3 godot/tools/documents.py textures   → sans refaire les voix

Tout est inventé pour le jeu (2026, en français, aucune marque, aucune personne réelle) et reste cohérent avec la radio
(tools/radio.py) : le protocole RG-7 du laboratoire 1 (docteure Valcourt), le sujet 01 devenu le Colosse, l'entrée
du centre dynamitée par l'armée, la pharmacie réquisitionnée, le commissariat qui scelle les égouts, le dernier carré
du métro, le barrage du lieutenant Roussel et l'ultimatum de l'état-major (l'hélicoptère du terrain vague).

Voix des dictaphones : Piper, voix fr_FR-upmc-medium (« jessica » 0, « pierre » 1, CC BY-SA 4.0, comme la radio),
puis « petit dictaphone à cassette » : bande 180 à 6 000 Hz, souffle de bande, léger pleurage, clic de touche au début
et à la fin. Fichiers produits : CC BY-SA 4.0 (voir CREDITS.md).

Chaque document : id, sorte, titre (court, pour la liste), entête (qui, quand), texte affiché, place dans le jeu
(x, z, orientation, « sur » = posé sur le meuble qui est là, « sol », « mur » = punaisé à hauteur d'yeux), quête, et
pour un dictaphone : texte dit (nombres en lettres), voix. « fouille » : il est dans ce meuble (fouille.gd), on le
trouve en le fouillant.
"""
import json
import math
import os
import pathlib
import random
import subprocess
import sys
import tempfile
import wave

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = pathlib.Path(__file__).resolve().parent.parent
FONTS = ROOT / 'assets' / 'fonts'
OUT = ROOT / 'assets' / 'docs'
DICTA = ROOT / 'assets' / 'dicta'
DATA = ROOT / 'data' / 'documents.json'
PY = os.environ.get('PIPER_PY', 'python3')
VOICE = os.environ.get('PIPER_VOICE', '/opt/piper/fr_FR-upmc-medium.onnx')
rng = random.Random(2211)

P = math.pi
DOCS = [
    # ------------------------------------------------------------------ quête 1 · le sas, les galeries
    dict(id='d01', kind='rapport', quete=1, at=[8.45, 5.35, 0.15, 'sur'],
         titre="Note de service : confinement",
         entete="CENTRE DE RECHERCHE DE BELLEVIGNE · DIRECTION\nNote de service n° 26-311 · 9 novembre 2026, 4 h 12",
         texte="À tout le personnel.\n\nSuite à un incident dans le secteur B, le centre passe en **confinement de niveau 3**. "
               "Les portes coupe-feu sont verrouillées, les ascenseurs sont coupés.\n\nRestez à votre poste et attendez "
               "les consignes. Ne tentez pas de rejoindre la sortie principale : l'armée en a pris le contrôle.\n\n"
               "Toute personne présentant de la fièvre ou une morsure doit se signaler immédiatement au poste médical "
               "du sas.\n\nCeci n'est pas un exercice.\n\nP. Aubertin, directeur du centre"),
    dict(id='d02', kind='carnet', quete=1, at=[21.1, -22.55, 2.4, 'sol'],
         titre="Carnet d'un technicien",
         entete="Carnet de K. Lemaire, technicien de maintenance",
         texte="7 nov. — Encore les bruits dans les gaines du secteur B. Aubertin dit que c'est le métal qui se dilate. "
               "Le métal, ça ne gratte pas.\n\n8 nov. — Grille de ventilation de la salle 14 arrachée DE L'INTÉRIEUR. "
               "J'ai fait un rapport. Pas de réponse.\n\n9 nov. — Ils ont fermé toutes les portes. On entend courir "
               "au-dessus du faux plafond. Je reste ici avec Samir.\n\nSi quelqu'un lit ça : ils sont dans les gaines. "
               "Ne restez pas sous les grilles."),
    dict(id='d03', kind='dictaphone', quete=1, at=[31.7, -25.45, 0.4, 'sur'], voix='pierre',
         titre="Dictaphone de l'agent Marchal",
         entete="Dictaphone · agent Marchal, sécurité du sas",
         dit="Neuf novembre, six heures. Ici Marchal, sécurité du sas. On devait sortir à cinq heures avec le premier "
             "groupe. L'armée a fait sauter l'entrée. Avec nous dedans. Ils disent que c'est pour contenir la souche. "
             "On était quarante. Je ne sais pas combien on est maintenant. Si quelqu'un trouve ça, dites à ma femme "
             "que j'ai essayé.",
         texte="« 9 novembre, 6 heures. Ici Marchal, sécurité du sas. On devait sortir à 5 heures avec le premier groupe. "
               "L'armée a fait sauter l'entrée. Avec nous dedans. Ils disent que c'est pour contenir la souche. On était "
               "quarante. Je ne sais pas combien on est maintenant. Si quelqu'un trouve ça, dites à ma femme que j'ai "
               "essayé. »"),
    # ------------------------------------------------------------------ quête 2 · le labo, la salle du plan, la salle forte, les machines
    dict(id='d04', kind='rapport', quete=2, at=[41.2, -33.95, 0.1, 'sur'],
         titre="Protocole RG-7, essai n° 31",
         entete="SECTEUR B · LABORATOIRE 1 · CONFIDENTIEL\nProtocole RG-7 · compte rendu d'essai n° 31\nResponsable : Dr I. Valcourt",
         texte="Objet : agent régénérant RG-7 (tiré de la brume de la Brèche), essai sur volontaires militaires (convention avec l'état-major).\n\n"
               "Sujets 01 à 06 : cicatrisation complète en 6 heures, os ressoudés en 48 heures.\n\n"
               "Effets secondaires : fièvre, masse musculaire en hausse (sujet 01 : **+ 31 kg en dix jours**), "
               "insensibilité à la douleur, irritabilité.\n\n"
               "Sujet 04 : épisode violent, a mordu un infirmier. L'infirmier présente les mêmes symptômes 12 heures plus "
               "tard. **L'agent se transmet par la salive.**\n\n"
               "Recommandation : arrêt immédiat de l'essai, destruction des échantillons.\n\nI. V."),
    dict(id='d05', kind='dictaphone', quete=2, at=[52.2, -26.65, -0.5, 'sur'], voix='valcourt',
         titre="Dictaphone de la docteure Valcourt",
         entete="Dictaphone · docteure Valcourt, journal de recherche",
         dit="Journal de recherche, quatre novembre. Aubertin refuse d'arrêter l'essai. L'armée paie, l'armée décide. "
             "Le sujet un ne dort plus. Il fait plus de deux mètres et demi maintenant, et il ne répond plus à son nom. "
             "Ils l'ont descendu dans la cuve du secteur technique. Je travaille sur un vaccin, à partir du sang du "
             "sujet six, le seul qui a résisté. Si je n'arrive pas à le finir ici, je le finirai chez moi.",
         texte="« Journal de recherche, 4 novembre. Aubertin refuse d'arrêter l'essai. L'armée paie, l'armée décide. "
               "Le sujet 01 ne dort plus. Il fait plus de 2,50 m maintenant, et il ne répond plus à son nom. Ils l'ont "
               "descendu dans la cuve du secteur technique. Je travaille sur un vaccin, à partir du sang du sujet 06, le "
               "seul qui a résisté. Si je n'arrive pas à le finir ici, je le finirai chez moi. »"),
    dict(id='d06', kind='mail', quete=2, at=[53.3, -62.5, -0.2, 'sur'],
         titre="Mail du directeur",
         entete="De : P. Aubertin <direction@centre-bellevigne.fr>\nÀ : I. Valcourt <i.valcourt@centre-bellevigne.fr>\n"
                "Objet : RE: Arrêt du protocole RG-7\nDate : 3 novembre 2026, 23 h 47",
         texte="Irène,\n\nJe comprends vos inquiétudes, mais il n'est pas question d'arrêter. L'état-major attend les "
               "résultats du sujet 01 pour la fin du mois, et c'est lui qui finance tout le secteur B.\n\nLes incidents "
               "du sujet 04 resteront internes. Je vous rappelle que vous avez signé une clause de confidentialité.\n\n"
               "Continuez l'essai. Nous en reparlerons après la livraison.\n\nP. A."),
    dict(id='d07', kind='photo', quete=2, at=[43.55, -66.35, 0.5, 'sur'], image='centre',
         titre="Photo du centre",
         entete="Photo · au dos, à l'encre bleue",
         texte="« Le centre, le jour de l'inauguration du secteur B, juin 2025. Samir a pris la photo depuis le parking. "
               "On était si fiers. »"),
    dict(id='d08', kind='carnet', quete=2, at=[22.35, 14.8, 0.3, 'sur'],
         titre="Registre de la salle des machines",
         entete="Registre de la salle des machines · secteur technique",
         texte="2 nov. — Cuve basse vidée et renforcée sur ordre de la direction. Barreaux de 40 mm.\n\n"
               "4 nov. — Livraison du « sujet 01 » sous escorte. Interdit de regarder. Il a fallu six soldats.\n\n"
               "6 nov. — Le sujet 01 a tordu deux barreaux. Ajout de plaques d'acier.\n\n"
               "9 nov. — **La cuve est vide.** Les plaques sont par terre. Une trace mène à la trappe du collecteur, vers "
               "les égouts de la ville. Prévenu l'armée par radio. Eux, ils l'appellent le Colosse."),
    # ------------------------------------------------------------------ quête 3 · la maison de la docteure Valcourt
    dict(id='d09', kind='lettre', quete=3, at=[64.05, 60.35, 0.25, 'sur'],
         titre="Lettre non envoyée",
         entete="Une lettre pliée en deux, jamais envoyée",
         texte="Ma Léa,\n\nSi tu lis ceci, c'est que je n'ai pas pu revenir. Ne t'inquiète pas pour moi : l'armée m'emmène "
               "dans sa zone de recherche, derrière le barrage.\n\nJ'ai laissé le vaccin dans la glacière, sur la table "
               "du bureau. Il n'y a qu'une dose : il manque le stabilisant, et la pharmacie du quartier en a dans sa "
               "réserve. Ne l'ouvre pas, ne le donne à personne d'autre qu'à l'armée.\n\nJe t'aime plus que tout.\n\nMaman"),
    dict(id='d10', kind='photo', quete=3, at=[73.75, 66.0, 0.0, 'sur'], image='mer', fouille='maison_commode',
         titre="Photo de vacances",
         entete="Photo · au dos, au crayon",
         texte="« La mer, août 2024. C'est Léa qui l'a prise, avec mon téléphone : « la mer toute seule, maman, sans "
               "personne dedans ». »"),
    # ------------------------------------------------------------------ quête 4 · la pharmacie
    dict(id='d11', kind='note', quete=4, at=[9.25, 65.08, 0.1, 'sur'],
         titre="Mot du pharmacien",
         entete="Une feuille scotchée sur le comptoir",
         texte="FERMÉ — PLUS DE MÉDICAMENTS\n\nPour ceux qui reviennent : la réserve est fermée à clé, je garde la clé "
               "sur moi. L'armée a tout réquisitionné hier, sauf ce qui reste au fond.\n\nLes gens qui ont été mordus ne "
               "guérissent pas, inutile de demander des antibiotiques.\n\nJe vais chercher ma mère rue des Tanneurs. Je "
               "reviens.\n\nM. Delorme, pharmacien"),
    dict(id='d12', kind='avis', quete=4, at=[14.5, 64.02, 0.0, 'mur'],
         titre="Avis de réquisition",
         entete="RÉPUBLIQUE FRANÇAISE · ÉTAT-MAJOR DE ZONE\nArrêté n° 26-114 · réquisition",
         texte="En application de l'état d'urgence sanitaire, sont réquisitionnés :\n\n— antiviraux et antibiotiques ;\n"
               "— solutions de stabilisation biologique ;\n— poches de sang, matériel de perfusion.\n\n"
               "Les officines du secteur doivent les remettre au point de collecte du camp médical. Toute rétention est "
               "passible de poursuites.\n\nFait le 10 novembre 2026.\nLe commandant de zone"),
    # ------------------------------------------------------------------ quête 5 · l'hôpital
    dict(id='d13', kind='dossier', quete=5, at=[55.3, 100.55, 0.2, 'sur'],
         titre="Fiche d'admission des urgences",
         entete="CENTRE HOSPITALIER · URGENCES\nFiche d'admission · 9 novembre 2026",
         texte="Patient : homme, environ 35 ans, identité inconnue. Morsure profonde à l'avant-bras gauche.\n\n"
               "07 h 40 — admission.\n08 h 15 — fièvre 40,8 °C, agitation.\n09 h 30 — convulsions, perte de connaissance.\n"
               "11 h 02 — arrêt cardiaque, décès constaté par le Dr Ferrand.\n**11 h 21 — le patient s'est relevé.** "
               "Il a mordu l'interne Morel.\n\nNE PAS TRANSFÉRER. ISOLER TOUS LES MORDUS."),
    dict(id='d14', kind='dictaphone', quete=5, at=[58.1, 107.85, 1.0, 'sol'], voix='infirmiere',
         titre="Dictaphone d'une infirmière",
         entete="Dictaphone · Claire Moreau, infirmière aux urgences",
         dit="Ici Claire Moreau, infirmière aux urgences. Il est quatorze heures. On a quatre-vingts mordus dans le hall "
             "et plus aucun lit. L'armée vient de condamner l'entrée des urgences, avec des planches et des barbelés. "
             "Ceux qui sont morts ce matin se sont relevés. Je m'enferme dans la réserve avec les derniers patients.",
         texte="« Ici Claire Moreau, infirmière aux urgences. Il est 14 heures. On a quatre-vingts mordus dans le hall et "
               "plus aucun lit. L'armée vient de condamner l'entrée des urgences, avec des planches et des barbelés. "
               "Ceux qui sont morts ce matin se sont relevés. Je m'enferme dans la réserve avec les derniers patients. »"),
    # ------------------------------------------------------------------ quête 6 · le commissariat
    dict(id='d15', kind='rapport', quete=6, at=[-17.35, 64.35, -0.1, 'sur'],
         titre="Main courante du commissariat",
         entete="COMMISSARIAT CENTRAL · MAIN COURANTE",
         texte="10/11 · 06 h 00 — Appels en continu : agressions, morsures, quartier de l'hôpital.\n\n"
               "10/11 · 09 h 30 — Ordre de la préfecture : sceller les plaques d'égout du centre-ville. Des habitants "
               "signalent des bruits sous la chaussée.\n\n10/11 · 13 h 45 — L'agent Roux a vu « quelque chose de très "
               "grand » dans le collecteur, sous la rue du commissariat. Plaque scellée. Plan et clé rangés au bureau.\n\n"
               "10/11 · 22 h 10 — Plus de nouvelles de la patrouille 3. Armurerie fermée par code. Nous gardons les lieux."),
    dict(id='d16', kind='avis', quete=6, at=[-18.98, 62.0, P / 2, 'mur'],
         titre="Avis de recherche",
         entete="AVIS DE RECHERCHE · PERSONNES DISPARUES",
         texte="Vues pour la dernière fois entre le 9 et le 11 novembre. Toute information : à l'accueil.\n\n"
               "— DELORME Michel, 61 ans, pharmacien, blouse blanche.\n— ROUX Antoine, 29 ans, gardien de la paix, "
               "patrouille 3.\n— MOREAU Claire, 44 ans, infirmière aux urgences.\n— BENALI Samir, 37 ans, technicien au "
               "centre de recherche.\n— Famille GARNIER (4 personnes), rue des Tanneurs.\n\n"
               "Si vous êtes mordu, présentez-vous au camp médical. Ne vous cachez pas."),
    # ------------------------------------------------------------------ quête 7 · les égouts, le métro
    dict(id='d17', kind='note', quete=7, at=[-19.1, 0.6, 0.0, 'sur'], fouille='egout_outils1',
         titre="Fiche d'intervention",
         entete="RÉSEAU D'ASSAINISSEMENT · fiche d'intervention, équipe 2",
         texte="Collecteur principal, secteur nord.\n\n10/11 : grilles du collecteur tordues vers l'extérieur, comme "
               "poussées depuis le tunnel. Empreintes de pieds nus dans la boue : 45 cm de long.\n\nOdeur de sang. Le chef "
               "dit de ne pas aller plus loin. Je laisse ma caisse ici.\n\nCette nuit, le mur entre le collecteur et la "
               "station de métro s'est effondré. Quelque chose est passé à travers."),
    dict(id='d18', kind='dictaphone', quete=7, at=[-67.45, -47.02, 2.0, 'sur'], voix='sergent',
         titre="Dictaphone d'un sergent",
         entete="Dictaphone · sergent Ferrand",
         dit="Sergent Ferrand. On tenait le quai de Bellevigne pour l'évacuation par la rame. La rame n'est jamais partie. "
             "Ils sont arrivés par le tunnel, des dizaines. Lambert et Diallo sont tombés. Il me reste un chargeur. "
             "Le lieutenant Roussel tient le barrage en surface. Il faut lui dire que l'escalier du bout du quai est "
             "encore ouvert. Je vais…",
         texte="« Sergent Ferrand. On tenait le quai de Bellevigne pour l'évacuation par la rame. La rame n'est jamais "
               "partie. Ils sont arrivés par le tunnel, des dizaines. Lambert et Diallo sont tombés. Il me reste un "
               "chargeur. Le lieutenant Roussel tient le barrage en surface. Il faut lui dire que l'escalier du bout du "
               "quai est encore ouvert. Je vais… »"),
    # ------------------------------------------------------------------ quête 8 · le camp de l'armée
    dict(id='d19', kind='rapport', quete=8, at=[24.3, 142.5, 0.3, 'sur'],
         titre="Compte rendu du lieutenant Roussel",
         entete="CAMP MÉDICAL · BARRAGE NORD\nCompte rendu · Lt Roussel · 12 novembre 2026",
         texte="1. Barrage tenu. Ordre maintenu : tir sans sommation sur toute cible à moins de 50 m.\n\n"
               "2. Le Colosse (sujet 01 du centre de recherche) est localisé dans le réseau d'égouts, côté métro. "
               "Résiste aux armes légères. **Viser la tête.**\n\n3. La docteure Valcourt est au camp. Elle affirme qu'un "
               "vaccin existe, resté en ville. Je demande l'autorisation d'aider un civil à le récupérer.\n\n"
               "4. Groupe électrogène à sec. Projecteurs éteints."),
    dict(id='d20', kind='mail', quete=8, at=[23.75, 142.55, -0.4, 'sur'],
         titre="Message de l'état-major",
         entete="MESSAGE · ÉTAT-MAJOR DE ZONE · PRIORITÉ ABSOLUE\nÀ : Lt Roussel, camp médical de Bellevigne",
         texte="Si aucune contre-mesure n'est livrée au camp sous **72 heures**, la zone sera stérilisée.\n\n"
               "L'évacuation des personnels militaires se fera par hélicoptère, depuis le terrain vague au nord du camp. "
               "Aucun civil ne sera embarqué sans autorisation.\n\nFin du message."),
]

# Écritures sur les murs (bombe de peinture, craie, marqueur) : texte, couleur, place [x, z, orientation, hauteur, largeur]
TAGS = [
    dict(id='t_gaines', txt="ILS SONT DANS\nLES GAINES", col=(150, 18, 14), at=[15.5, -25.99, 0.0, 1.55, 2.4]),
    dict(id='t_sas', txt="40 PERSONNES ICI\nAIDEZ-NOUS", col=(25, 25, 25), at=[11.0, 0.01, 0.0, 1.7, 2.6]),
    dict(id='t_sujet', txt="NE PAS ENTRER\nSUJET 04", col=(160, 20, 16), at=[57.99, -37.0, -P / 2, 1.6, 2.2]),
    dict(id='t_mordus', txt="MORDU = ISOLÉ", col=(150, 18, 14), at=[-10.01, 63.5, -P / 2, 1.7, 1.8]),
]


# ================================================================== textures
def font(name, size):
    return ImageFont.truetype(str(FONTS / name), size)


def paper(w, h, base, noise=10, stain=True):
    a = np.ones((h, w, 3)) * np.array(base, float)
    a += np.random.default_rng(rng.randint(0, 9999)).normal(0, noise, (h, w, 1))
    yy, xx = np.mgrid[0:h, 0:w]
    if stain:
        for _ in range(rng.randint(1, 3)):
            cx, cy, r = rng.uniform(0, w), rng.uniform(0, h), rng.uniform(30, 120)
            d = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2)
            ring = np.exp(-((d - r) / 6.0) ** 2) * 0.12 + (d < r) * 0.04
            a -= ring[..., None] * np.array([40, 60, 90])
    # pli au milieu et bords salis
    a -= (np.exp(-((yy - h * 0.5) / 2.5) ** 2) * 18)[..., None]
    edge = np.minimum(np.minimum(xx, w - 1 - xx), np.minimum(yy, h - 1 - yy))
    a -= (np.clip(1 - edge / 18.0, 0, 1) ** 2 * 35)[..., None]
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), 'RGB')


def wrap(d, text, f, width):
    out = []
    for para in text.split('\n'):
        words = para.replace('**', '').split(' ')
        ln = ''
        for wd in words:
            t = (ln + ' ' + wd).strip()
            if d.textlength(t, font=f) > width and ln:
                out.append(ln)
                ln = wd
            else:
                ln = t
        out.append(ln)
    return out


def prop_texture(doc):
    """La feuille telle qu'on la voit posée dans le décor (lisible de près : le vrai début du texte)."""
    k = doc['kind']
    W, H = 384, 544
    if k == 'photo':
        return polaroid(doc)
    base = {'note': (236, 226, 170), 'carnet': (232, 228, 214), 'lettre': (238, 234, 222), 'dossier': (226, 236, 240),
            'avis': (240, 238, 230)}.get(k, (238, 236, 230))
    im = paper(W, H, base)
    d = ImageDraw.Draw(im)
    ink = (30, 36, 70) if k in ('note', 'carnet', 'lettre') else (28, 28, 30)
    hand = k in ('note', 'carnet', 'lettre')
    if k == 'carnet':
        for y in range(70, H - 20, 22):
            d.line([(18, y), (W - 18, y)], fill=(150, 175, 210), width=1)
        d.line([(52, 0), (52, H)], fill=(210, 120, 120), width=1)
    y = 26
    if not hand:
        fh = font('Inter-Bold.otf', 15)
        for ln in doc['entete'].split('\n'):
            for l2 in wrap(d, ln, fh, W - 52):
                d.text((26, y), l2, font=fh, fill=(20, 20, 24))
                y += 19
        d.line([(26, y + 4), (W - 26, y + 4)], fill=(60, 60, 60), width=2)
        y += 16
    f = font('LiberationSerif-Italic.ttf', 19) if hand else font('Inter-Regular.otf', 13)
    step = 22 if hand else 17
    x0 = 60 if k == 'carnet' else 26
    for ln in wrap(d, doc['texte'], f, W - x0 - 22):
        if y > H - 30:
            break
        d.text((x0 + (rng.uniform(-1, 1) if hand else 0), y), ln, font=f, fill=ink)
        y += step
    if k == 'rapport' and 'CONFIDENTIEL' in doc['entete']:
        st = Image.new('RGBA', (220, 60), (0, 0, 0, 0))
        sd = ImageDraw.Draw(st)
        sd.rectangle([2, 2, 217, 57], outline=(170, 30, 30, 200), width=4)
        sd.text((14, 12), "CONFIDENTIEL", font=font('Inter-Black.otf', 28), fill=(170, 30, 30, 190))
        st = st.rotate(14, expand=True, resample=Image.BICUBIC)
        im.paste(st, (W - st.width - 12, H - st.height - 40), st)
    if k == 'dossier':
        d.rectangle([0, 0, W - 1, 8], fill=(200, 60, 50))
    return im


# Les photos : de vrais panoramas Poly Haven (CC0), recadrés en perspective comme une photo d'appareil.
PHOTOS = {'centre': ('overcast_industrial_courtyard', 302.0, 9.0, 78.0), 'mer': ('fish_hoek_beach', 196.0, 1.5, 58.0)}
PH = ROOT / 'assets' / 'ph' / 'photos'


def persp(name, yaw, pitch, fov, w, h):
    src = PH / f'{name}.jpg'
    if not src.exists():
        PH.mkdir(parents=True, exist_ok=True)
        subprocess.run(['curl', '-s', '-o', str(src),
                        f'https://dl.polyhaven.org/file/ph-assets/HDRIs/extra/Tonemapped%20JPG/{name}.jpg'], check=True)
    eq = np.asarray(Image.open(src).convert('RGB')).astype(float) / 255.0
    H, W = eq.shape[:2]
    f = 0.5 * w / math.tan(math.radians(fov) / 2)
    xs, ys = np.meshgrid(np.arange(w) - w / 2 + 0.5, np.arange(h) - h / 2 + 0.5)
    d = np.dstack([xs, -ys, np.full_like(xs, f)])
    d /= np.linalg.norm(d, axis=2, keepdims=True)
    cp, sp = math.cos(math.radians(pitch)), math.sin(math.radians(pitch))
    y2 = d[..., 1] * cp + d[..., 2] * sp
    z2 = -d[..., 1] * sp + d[..., 2] * cp
    lon = np.arctan2(d[..., 0], z2) + math.radians(yaw)
    lat = np.arcsin(np.clip(y2, -1, 1))
    u = ((lon / (2 * math.pi)) % 1.0) * (W - 1)
    v = (0.5 - lat / math.pi) * (H - 1)
    return eq[v.astype(int), u.astype(int)]


def photo_image(kind, w=512, h=400):
    name, yaw, pitch, fov = PHOTOS[kind]
    arr = persp(name, yaw, pitch, fov, w, h)
    yy, xx = np.mgrid[0:h, 0:w] / np.array([h, w])[:, None, None]
    # tirage papier un peu passé : contraste doux, jaunissement, grain, vignette
    arr = 0.08 + arr * 0.86
    arr = arr * np.array([1.03, 0.98, 0.86]) + np.array([0.03, 0.02, 0.0])
    arr += np.random.default_rng(7).normal(0, 0.025, arr.shape)
    v = 1 - 0.45 * (((xx - 0.5) * 1.3) ** 2 + ((yy - 0.5) * 1.4) ** 2)
    arr *= v[..., None]
    im = Image.fromarray((np.clip(arr, 0, 1) * 255).astype(np.uint8), 'RGB').filter(ImageFilter.GaussianBlur(0.6))
    return im


def photo_image_dessin(kind, w=512, h=400):
    """Une vieille photo un peu floue : la façade du centre de recherche, ou deux silhouettes au bord de la mer."""
    yy, xx = np.mgrid[0:h, 0:w] / np.array([h, w])[:, None, None]
    if kind == 'centre':
        sky = np.dstack([0.55 + 0.25 * yy, 0.66 + 0.2 * yy, 0.82 + 0.1 * yy])
        a = sky.copy()
        bld = (yy > 0.32) & (yy < 0.82)
        a[bld] = [0.72, 0.72, 0.70]
        for k in range(9):                                    # rangées de fenêtres
            x0 = 0.06 + k * 0.1
            win = bld & (xx > x0) & (xx < x0 + 0.06) & (((yy > 0.38) & (yy < 0.48)) | ((yy > 0.54) & (yy < 0.64)))
            a[win] = [0.25, 0.32, 0.38]
        door = (yy > 0.62) & (yy < 0.82) & (xx > 0.42) & (xx < 0.58)
        a[door] = [0.18, 0.2, 0.22]
        a[yy > 0.82] = [0.42, 0.42, 0.40]
        for k in range(5):                                    # l'équipe devant la porte
            cx = 0.28 + k * 0.11
            body = ((xx - cx) / 0.028) ** 2 + ((yy - 0.86) / 0.08) ** 2 < 1
            head = ((xx - cx) / 0.016) ** 2 + ((yy - 0.755) / 0.022) ** 2 < 1
            a[body] = [0.92, 0.92, 0.9] if k != 4 else [0.15, 0.15, 0.2]   # blouses blanches ; le directeur en costume
            a[head] = [0.78, 0.6, 0.5]
        a[(yy > 0.24) & (yy < 0.3) & (xx > 0.25) & (xx < 0.75)] = [0.85, 0.85, 0.83]   # bandeau (sans texte lisible)
    else:
        sky = np.dstack([0.62 + 0.2 * yy, 0.74 + 0.12 * yy, 0.86 + 0.05 * yy])
        a = sky.copy()
        sea = yy > 0.45
        a[sea] = np.dstack([0.18 + 0.2 * yy, 0.38 + 0.2 * yy, 0.5 + 0.15 * yy])[sea]
        foam = (yy > 0.66) & (yy < 0.69 + 0.01 * np.sin(xx * 40))
        a[foam] = [0.9, 0.92, 0.92]
        sand = yy > 0.7
        a[sand] = np.dstack([0.78 - 0.1 * yy, 0.68 - 0.1 * yy, 0.5 - 0.08 * yy])[sand]
        for cx, sc in ((0.46, 1.0), (0.55, 0.55)):            # une mère et sa petite fille, de dos
            body = ((xx - cx) / (0.035 * sc)) ** 2 + ((yy - (0.86 - 0.1 * (1 - sc))) / (0.13 * sc)) ** 2 < 1
            head = ((xx - cx) / (0.02 * sc)) ** 2 + ((yy - (0.7 - 0.0 * sc) - 0.12 * (1 - sc)) / (0.028 * sc)) ** 2 < 1
            a[body] = [0.75, 0.25, 0.22] if sc < 1 else [0.2, 0.3, 0.45]
            a[head] = [0.3, 0.2, 0.15]
    im = Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8), 'RGB').filter(ImageFilter.GaussianBlur(2.2))
    arr = np.asarray(im).astype(float) / 255.0
    # couleurs passées, grain, vignette
    arr = arr * np.array([1.02, 0.96, 0.84]) + np.array([0.05, 0.04, 0.02])
    arr += np.random.default_rng(7).normal(0, 0.035, arr.shape)
    v = 1 - 0.55 * (((xx - 0.5) * 1.3) ** 2 + ((yy - 0.5) * 1.4) ** 2)
    arr *= v[..., None]
    return Image.fromarray((np.clip(arr, 0, 1) * 255).astype(np.uint8), 'RGB')


def polaroid(doc):
    W, H = 384, 460
    im = paper(W, H, (236, 234, 226), noise=5, stain=False)
    ph = photo_image(doc['image'], 344, 330)
    im.paste(ph, (20, 20))
    return im


def tag_texture(t):
    """Peinture à la bombe : lettres épaisses, bords qui bavent, coulures."""
    W, H = 1024, 384
    lines = t['txt'].split('\n')
    m = Image.new('L', (W, H), 0)
    d = ImageDraw.Draw(m)
    f = font('BebasNeue.woff2', 150 if len(lines) > 1 else 190)
    y = 20 if len(lines) > 1 else 90
    for ln in lines:
        tw = d.textlength(ln, font=f)
        x = (W - tw) / 2 + rng.uniform(-30, 30)
        # écrit à main levée : chaque lettre un peu de travers
        for ch in ln:
            cw = d.textlength(ch, font=f)
            lt = Image.new('L', (int(cw) + 40, 200), 0)
            ImageDraw.Draw(lt).text((20, 10), ch, font=f, fill=255)
            lt = lt.rotate(rng.uniform(-6, 6), resample=Image.BICUBIC)
            m.paste(255, (int(x) - 20, int(y + rng.uniform(-6, 6))), lt)
            x += cw + 4
        y += 165
    a = np.asarray(m).astype(float) / 255.0
    rs = np.random.default_rng(rng.randint(0, 999))
    # coulures sous les lettres
    cols = np.where(a[:-1].max(axis=0) > 0.5)[0]
    for c in rs.choice(cols, size=min(len(cols), 28), replace=False):
        rows = np.where(a[:, c] > 0.5)[0]
        if len(rows) == 0:
            continue
        r0 = rows.max()
        ln = int(rs.uniform(15, 90))
        a[r0:min(H, r0 + ln), max(0, c - 1):c + 2] = np.maximum(a[r0:min(H, r0 + ln), max(0, c - 1):c + 2],
                                                               np.linspace(0.9, 0.0, min(H, r0 + ln) - r0)[:, None])
    soft = np.asarray(Image.fromarray((a * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(3.5))).astype(float) / 255.0
    spray = np.clip(soft * 0.55 + a * 0.6, 0, 1) * (0.82 + 0.18 * rs.random(a.shape))
    rgb = np.ones((H, W, 3)) * np.array(t['col'], float)
    out = np.dstack([rgb, spray * 255 * 0.92]).astype(np.uint8)
    return Image.fromarray(out, 'RGBA')


# ================================================================== voix des dictaphones
def synth(text, path, speaker):
    subprocess.run([PY, '-m', 'piper', '-m', VOICE, '-s', speaker, '--length-scale', '1.0', '-f', path],
                   input=text.encode(), check=True, capture_output=True)


def dur(path):
    with wave.open(path) as w:
        return w.getnframes() / w.getframerate()


def dictaphone(src, dst):
    d = dur(src)
    total = d + 0.7
    end = int((total - 0.12) * 1000)
    fc = (
        f"[0:a]aresample=22050,adelay=300|300,apad=whole_dur={total:.3f},"
        "highpass=f=180,lowpass=f=6000,vibrato=f=0.9:d=0.012,"
        "acompressor=threshold=-20dB:ratio=4:attack=5:release=120:makeup=4,"
        "asoftclip=type=tanh:threshold=0.8,volume=0.9[v];"
        f"anoisesrc=color=pink:amplitude=0.022:sample_rate=22050:duration={total:.3f},highpass=f=900,lowpass=f=7000[n];"
        f"anoisesrc=color=brown:amplitude=0.02:sample_rate=22050:duration={total:.3f},lowpass=f=120[m];"
        "anoisesrc=color=white:amplitude=0.5:sample_rate=22050:duration=0.03,highpass=f=800,afade=t=out:st=0.005:d=0.025[k1];"
        f"anoisesrc=color=white:amplitude=0.5:sample_rate=22050:duration=0.03,highpass=f=800,afade=t=out:st=0.005:d=0.025,"
        f"adelay={end}|{end}[k2];"
        "[v][n][m][k1][k2]amix=inputs=5:normalize=0:duration=first,alimiter=limit=0.93,aformat=channel_layouts=mono[out]"
    )
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', src, '-filter_complex', fc, '-map', '[out]',
                    '-c:a', 'libvorbis', '-q:a', '3', dst], check=True)
    return total


def voices(only):
    DICTA.mkdir(parents=True, exist_ok=True)
    out = {}
    with tempfile.TemporaryDirectory() as tmp:
        for doc in DOCS:
            if doc['kind'] != 'dictaphone' or (only and doc['id'] not in only):
                continue
            raw = os.path.join(tmp, doc['id'] + '.wav')
            v = doc['voix']
            if v == 'valcourt':
                synth(doc['dit'], raw, '0')
            elif v == 'infirmiere':                     # une autre femme : « jessica » un peu plus aiguë, plus rapide
                synth(doc['dit'], raw + '.0.wav', '0')
                subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', raw + '.0.wav', '-af',
                                'asetrate=22050*1.07,aresample=22050,atempo=1.02', raw], check=True)
            elif v == 'sergent':                        # un homme épuisé : « pierre » plus grave, plus lent
                synth(doc['dit'], raw + '.0.wav', '1')
                subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', raw + '.0.wav', '-af',
                                'asetrate=22050*0.9,aresample=22050,atempo=0.98', raw], check=True)
            else:                                       # l'agent Marchal : « pierre » un peu pressé
                synth(doc['dit'], raw + '.0.wav', '1')
                subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', raw + '.0.wav', '-af',
                                'asetrate=22050*0.96,aresample=22050,atempo=1.06', raw], check=True)
            out[doc['id']] = round(dictaphone(raw, str(DICTA / (doc['id'] + '.ogg'))), 2)
            print(f"{doc['id']}  {out[doc['id']]:5.1f} s")
    return out


def main():
    args = sys.argv[1:]
    OUT.mkdir(parents=True, exist_ok=True)
    for doc in DOCS:
        if doc['kind'] == 'dictaphone':
            continue
        prop_texture(doc).save(OUT / f"{doc['id']}.png", optimize=True)
        if doc['kind'] == 'photo':
            photo_image(doc['image']).save(OUT / f"{doc['id']}_photo.png", optimize=True)
    for t in TAGS:
        tag_texture(t).save(OUT / f"{t['id']}.png", optimize=True)
    old = {}
    if DATA.exists():
        old = {d['id']: d.get('dur', 0.0) for d in json.load(open(DATA, encoding='utf-8')).get('docs', [])}
    durs = {} if 'textures' in args else voices(set(a for a in args if a.startswith('d')))
    docs = []
    for doc in DOCS:
        e = {k: v for k, v in doc.items() if k not in ('dit',)}
        if doc['kind'] == 'dictaphone':
            e['dur'] = durs.get(doc['id'], old.get(doc['id'], 0.0))
        docs.append(e)
    with open(DATA, 'w', encoding='utf-8') as f:
        json.dump({'docs': docs, 'tags': TAGS}, f, ensure_ascii=False, indent=1)
    print(f"{len(docs)} documents, {len(TAGS)} écritures")


if __name__ == '__main__':
    main()
