#!/usr/bin/env python3
"""La voix du lieutenant Roussel et de la docteure Valcourt à la radio (en français).

Chaque message est dit par une voix de synthèse libre (Piper, voix « pierre » du jeu de données UPMC / MaryTTS,
CC BY-SA 4.0), puis passé dans une « radio numérique militaire de 2026 » : bande étroite (300 à 3 400 Hz),
compression, un léger grain numérique, très peu de souffle, double bip d'ouverture et bip de fin d'émission. Les fichiers produits (assets/radio/,
versionnés) sont donc eux aussi sous CC BY-SA 4.0 (voir CREDITS.md).

    python3 godot/tools/radio.py              → godot/assets/radio/<id>.ogg + godot/data/radio.json
    python3 godot/tools/radio.py intro labo   → seulement ces messages

Il faut piper-tts (pip install piper-tts) et la voix fr_FR-upmc-medium (huggingface.co/rhasspy/piper-voices,
fr/fr_FR/upmc/medium : .onnx et .onnx.json) ; chemins dans PIPER_PY et PIPER_VOICE.

Chaque ligne : id, texte dit (nombres en toutes lettres), texte affiché (sous-titre). Le texte affiché ne doit dire que
ce que la voix dit.
"""
import json
import os
import subprocess
import sys
import tempfile
import wave

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', 'assets', 'radio')
DATA = os.path.join(HERE, '..', 'data', 'radio.json')
PY = os.environ.get('PIPER_PY', 'python3')
VOICE = os.environ.get('PIPER_VOICE', 'fr_FR-upmc-medium.onnx')
SPEAKER = '1'           # 0 = jessica (la docteure Valcourt), 1 = pierre (le lieutenant Roussel)

V = '0'                 # la docteure Valcourt (voix « jessica ») ; sans 4e élément : Roussel (« pierre »)
S = 'S'                 # le survivant du gymnase : voix « pierre » plus grave et plus lente (ffmpeg)

# Chaque ligne : (id, texte dit, texte affiché[, locuteur]). Les 8 quêtes de la carte agrandie (étape 14 bis f).
L = [
    # ---------------------------------------------------------------- quête 1 · sortir du confinement
    ('intro',
     "Ici le lieutenant Roussel, vous m'entendez ? Le complexe est en confinement et la sortie s'est effondrée "
     "derrière vous. La porte des galeries de service s'ouvre au badge. Un technicien est mort dans le sas : il "
     'avait le sien sur lui. Fouillez-le.',
     "Ici le lieutenant Roussel, vous m'entendez ? Le complexe est en confinement et la sortie s'est effondrée "
     "derrière vous. La porte des galeries de service s'ouvre au badge. Un technicien est mort dans le sas : il "
     'avait le sien sur lui. Fouillez-le.'),
    ('r_galeries',
     "La porte des galeries s'ouvre au badge. Le technicien, dans le sas : fouillez-le.",
     "La porte des galeries s'ouvre au badge. Le technicien, dans le sas : fouillez-le."),
    ('labo',
     'Les galeries sont ouvertes. Le laboratoire un est au bout. Sa porte a un digicode, et le code change '
     'chaque semaine : le personnel le notait quelque part, dans un casier ou sur un bureau.',
     'Les galeries sont ouvertes. Le laboratoire 1 est au bout. Sa porte a un digicode, et le code change '
     'chaque semaine : le personnel le notait quelque part, dans un casier ou sur un bureau.'),
    ('r_labo',
     'Le digicode du laboratoire un, au bout des galeries. Cherchez le code dans les casiers.',
     'Le digicode du laboratoire 1, au bout des galeries. Cherchez le code dans les casiers.'),
    # ---------------------------------------------------------------- quête 2 · la purge du réacteur
    ('couloirs',
     'Vous êtes dans le laboratoire. Pour lever le confinement, il faut purger le réacteur du secteur '
     'technique, et pour ça, il faut du courant. Au nord, il y a quatre couloirs, portes bloquées sans courant '
     ": il vous faut un pied-de-biche. Il y en avait dans les caisses des galeries, à l'ouest. Un seul couloir "
     'mène à la salle du plan.',
     'Vous êtes dans le laboratoire. Pour lever le confinement, il faut purger le réacteur du secteur '
     'technique, et pour ça, il faut du courant. Au nord, il y a quatre couloirs, portes bloquées sans courant '
     ": il vous faut un pied-de-biche. Il y en avait dans les caisses des galeries, à l'ouest. Un seul couloir "
     'mène à la salle du plan.'),
    ('r_couloirs',
     'Les quatre couloirs sont au nord du labo. Forcez les portes au pied-de-biche : un seul mène à la salle du '
     'plan.',
     'Les quatre couloirs sont au nord du labo. Forcez les portes au pied-de-biche : un seul mène à la salle du '
     'plan.'),
    ('pieces',
     "C'est la salle du plan. Le secteur n'a plus de courant : il manque trois pièces dans l'armoire électrique. "
     "Un fusible haute tension, une carte de commande et une batterie de secours. Elles sont quelque part dans le "
     "complexe. Fouillez partout, même les culs-de-sac.",
     "C'est la salle du plan. Le secteur n'a plus de courant : il manque trois pièces dans l'armoire électrique. "
     "Un fusible haute tension, une carte de commande et une batterie de secours. Elles sont quelque part dans le "
     "complexe. Fouillez partout, même les culs-de-sac."),
    ('r_pieces3',
     "Il vous manque les trois pièces : le fusible haute tension, la carte de commande et la batterie de secours. "
     "Fouillez tout le complexe.",
     "Il vous manque les trois pièces : le fusible haute tension, la carte de commande et la batterie de secours. "
     "Fouillez tout le complexe."),
    ('r_pieces2',
     "Encore deux pièces à trouver. Regardez dans les couloirs et au fond des culs-de-sac.",
     "Encore deux pièces à trouver. Regardez dans les couloirs et au fond des culs-de-sac."),
    ('r_pieces1',
     "Plus qu'une pièce ! Elle est quelque part dans le complexe.",
     "Plus qu'une pièce ! Elle est quelque part dans le complexe."),
    ('piece',
     "Bien joué. Gardez-la, elle se branche sur le mur du plan.",
     "Bien joué. Gardez-la, elle se branche sur le mur du plan."),
    # ---------------------------------------------------------------- craft (pièces de bric-à-brac, établi)
    ('craft_1',
     "Ce bric-à-brac peut servir. Il y a un établi dans la salle forte, à côté de la caisse. Avec les bonnes pièces, "
     "vous pourrez y bricoler des armes.",
     "Ce bric-à-brac peut servir. Il y a un établi dans la salle forte, à côté de la caisse. Avec les bonnes pièces, "
     "vous pourrez y bricoler des armes."),
    ('craft_baton',
     "Ces pièces viennent de mon laboratoire. Montez-les ensemble à l'établi : le Bâton électrique. Même le Colosse "
     "ne tiendra pas debout.",
     "Ces pièces viennent de mon laboratoire. Montez-les ensemble à l'établi : le Bâton Électrique. Même le Colosse "
     "ne tiendra pas debout.", V),
    ('poser',
     "Vous avez les trois pièces. Retournez à la salle du plan et branchez-les sur le mur.",
     "Vous avez les trois pièces. Retournez à la salle du plan et branchez-les sur le mur."),
    ('r_poser',
     "Les pièces se branchent sur le grand mur de la salle du plan.",
     "Les pièces se branchent sur le grand mur de la salle du plan."),
    ('courant',
     'Le courant est revenu ! Et un pan de mur vient de descendre dans la salle du plan. Allez voir.',
     'Le courant est revenu ! Et un pan de mur vient de descendre dans la salle du plan. Allez voir.'),
    ('r_secret',
     "Le passage s'est ouvert dans le mur de la salle du plan. Passez-le.",
     "Le passage s'est ouvert dans le mur de la salle du plan. Passez-le."),
    ('forte',
     'La salle forte. Il y a un établi : avec les pièces que vous trouverez, vous pourrez bricoler vos propres '
     'armes. Le chef technicien est mort ici. Son badge ouvre la porte du secteur technique, dans le sas.',
     'La salle forte. Il y a un établi : avec les pièces que vous trouverez, vous pourrez bricoler vos propres '
     'armes. Le chef technicien est mort ici. Son badge ouvre la porte du secteur technique, dans le sas.'),
    ('r_technique',
     'Le badge du chef technicien ouvre la porte du secteur technique, dans le sas.',
     'Le badge du chef technicien ouvre la porte du secteur technique, dans le sas.'),
    ('vannes',
     "La salle des machines. Le réacteur est en surpression : tant qu'il n'est pas purgé, le grand portail reste "
     "verrouillé. Ouvrez les trois vannes de purge rouges, autour de la salle.",
     "La salle des machines. Le réacteur est en surpression : tant qu'il n'est pas purgé, le grand portail reste "
     "verrouillé. Ouvrez les trois vannes de purge rouges, autour de la salle."),
    ('r_vannes',
     "Il reste des vannes de purge à ouvrir dans la salle des machines.",
     "Il reste des vannes de purge à ouvrir dans la salle des machines."),
    ('tenir',
     "La purge commence ! Tenez soixante secondes. Avec ce bruit, ils vont tous venir !",
     "La purge commence ! Tenez 60 secondes. Avec ce bruit, ils vont tous venir !"),
    # ---------------------------------------------------------------- quête 3 · le vaccin
    ('portail',
     "La purge est terminée, le confinement est levé ! Le grand portail s'ouvre. Sortez dans la ville.",
     "La purge est terminée, le confinement est levé ! Le grand portail s'ouvre. Sortez dans la ville."),
    ('r_portail',
     "Le grand portail de la salle des machines est ouvert. Sortez dans la ville.",
     "Le grand portail de la salle des machines est ouvert. Sortez dans la ville."),
    ('ville',
     "Ici la docteure Valcourt, depuis la zone de recherche de l'armée. Écoutez-moi bien. Avant l'évacuation, "
     "j'ai mis au point un vaccin. Il est resté chez moi, dans une glacière médicale. Ma maison est à quelques rues "
     "d'ici, une maison en planches au bord du terrain vague. Je vous la marque sur votre carte.",
     "Ici la docteure Valcourt, depuis la zone de recherche de l'armée. Écoutez-moi bien. Avant l'évacuation, "
     "j'ai mis au point un vaccin. Il est resté chez moi, dans une glacière médicale. Ma maison est à quelques rues "
     "d'ici, une maison en planches au bord du terrain vague. Je vous la marque sur votre carte.", V),
    ('r_maison',
     "Ma maison est marquée sur votre carte. La porte d'entrée donne sur la rue.",
     "Ma maison est marquée sur votre carte. La porte d'entrée donne sur la rue.", V),
    ('maison',
     "Vous y êtes. La glacière est sur la table du bureau, au fond. Faites attention : je ne sais pas ce qui est "
     "entré depuis mon départ.",
     "Vous y êtes. La glacière est sur la table du bureau, au fond. Faites attention : je ne sais pas ce qui est "
     "entré depuis mon départ.", V),
    ('r_glaciere',
     "La glacière médicale est dans le bureau du fond, sur la table.",
     "La glacière médicale est dans le bureau du fond, sur la table.", V),
    # ---------------------------------------------------------------- quête 4 · la pharmacie (étape 14 bis f)
    ('pharmacie',
     "Une seule dose ? Alors mes notes disent vrai : il manque le stabilisant. Il y en a dans la réserve de la pharmacie du quartier, mais elle est fermée à clé. Le pharmacien gardait la clé sur lui. Il erre encore dans les rues, en blouse blanche.",
     "Une seule dose ? Alors mes notes disent vrai : il manque le stabilisant. Il y en a dans la réserve de la pharmacie du quartier, mais elle est fermée à clé. Le pharmacien gardait la clé sur lui. Il erre encore dans les rues, en blouse blanche.", V),
    ('r_pharmacien',
     "Le pharmacien porte une blouse blanche. Il a la clé de la réserve sur lui : abattez-le.",
     "Le pharmacien porte une blouse blanche. Il a la clé de la réserve sur lui : abattez-le."),
    ('cle_tombee',
     "Il a lâché quelque chose en tombant. C'est la clé de la réserve, ramassez-la !",
     "Il a lâché quelque chose en tombant. C'est la clé de la réserve, ramassez-la !"),
    ('cle',
     "C'est la bonne clé. La réserve est derrière le comptoir de la pharmacie. Le stabilisant est dans une mallette blanche à bande bleue.",
     "C'est la bonne clé. La réserve est derrière le comptoir de la pharmacie. Le stabilisant est dans une mallette blanche à bande bleue.", V),
    ('r_reserve',
     "La réserve est derrière le comptoir. Cherchez la mallette blanche à bande bleue.",
     "La réserve est derrière le comptoir. Cherchez la mallette blanche à bande bleue.", V),
    # ---------------------------------------------------------------- quête 5 · l'hôpital
    ('hopital',
     "Vous l'avez. Maintenant, il faut finir le vaccin. La machine de synthèse est dans mon labo de recherche, à l'hôpital. L'entrée des urgences est condamnée par l'armée : passez par l'arrière, le quai de livraison. Attention, c'est tout près du barrage, et la horde est là.",
     "Vous l'avez. Maintenant, il faut finir le vaccin. La machine de synthèse est dans mon labo de recherche, à l'hôpital. L'entrée des urgences est condamnée par l'armée : passez par l'arrière, le quai de livraison. Attention, c'est tout près du barrage, et la horde est là.", V),
    ('r_hopital',
     "Le quai de livraison est à l'arrière de l'hôpital, côté barrage. Le labo de recherche est à l'autre bout du bâtiment.",
     "Le quai de livraison est à l'arrière de l'hôpital, côté barrage. Le labo de recherche est à l'autre bout du bâtiment."),
    ('machine',
     "C'est mon labo. Mettez la dose et le stabilisant dans la machine de synthèse, et lancez-la. Elle met une minute et demie, et elle fait du bruit. Beaucoup de bruit.",
     "C'est mon labo. Mettez la dose et le stabilisant dans la machine de synthèse, et lancez-la. Elle met une minute et demie, et elle fait du bruit. Beaucoup de bruit.", V),
    ('r_machine',
     "La machine de synthèse est contre le mur du labo, avec l'écran. Mettez-y la dose et le stabilisant.",
     "La machine de synthèse est contre le mur du labo, avec l'écran. Mettez-y la dose et le stabilisant.", V),
    ('tenir_machine',
     "Ils entendent la machine, ils arrivent de partout ! Tenez le labo jusqu'à la fin de la synthèse !",
     "Ils entendent la machine, ils arrivent de partout ! Tenez le labo jusqu'à la fin de la synthèse !"),
    ('machine_finie',
     "La synthèse est terminée ! Prenez le flacon dans la machine. Cette fois, c'est le vrai vaccin.",
     "La synthèse est terminée ! Prenez le flacon dans la machine. Cette fois, c'est le vrai vaccin.", V),
    ('r_machine_finie',
     "Le vaccin fini est dans la machine, derrière la vitre. Prenez-le.",
     "Le vaccin fini est dans la machine, derrière la vitre. Prenez-le.", V),
    # ---------------------------------------------------------------- quête 6 · le commissariat
    ('commissariat',
     "Bien joué. Le problème, c'est le barrage : mes hommes tirent sur tout ce qui approche, je ne peux pas vous faire passer. Il reste les égouts. La police a scellé les plaques. Le plan des égouts et la clé sont au commissariat.",
     "Bien joué. Le problème, c'est le barrage : mes hommes tirent sur tout ce qui approche, je ne peux pas vous faire passer. Il reste les égouts. La police a scellé les plaques. Le plan des égouts et la clé sont au commissariat."),
    ('r_commissariat',
     "Le plan des égouts et la clé de la plaque sont sur un bureau du commissariat.",
     "Le plan des égouts et la clé de la plaque sont sur un bureau du commissariat."),
    # ---------------------------------------------------------------- quête 7 · le souterrain
    ('egouts',
     "Vous avez le plan. La plaque est dans la rue, juste devant le commissariat. Descendez, et suivez le collecteur jusqu'à la station de métro.",
     "Vous avez le plan. La plaque est dans la rue, juste devant le commissariat. Descendez, et suivez le collecteur jusqu'à la station de métro."),
    ('r_egouts',
     "La plaque d'égout est dans la rue, devant le commissariat.",
     "La plaque d'égout est dans la rue, devant le commissariat."),
    ('sous',
     "Vous êtes dans les égouts. Suivez le grand collecteur. Plus loin, un mur s'est effondré sur la station de métro. Gardez votre lampe allumée.",
     "Vous êtes dans les égouts. Suivez le grand collecteur. Plus loin, un mur s'est effondré sur la station de métro. Gardez votre lampe allumée."),
    ('r_sous',
     "Suivez le collecteur jusqu'au mur effondré : la station de métro est derrière.",
     "Suivez le collecteur jusqu'au mur effondré : la station de métro est derrière."),
    ('metro',
     "La station Bellevigne. Traversez le quai, passez par la rame s'il le faut. Un seul escalier est ouvert : il ressort derrière le barrage, à côté du camp.",
     "La station Bellevigne. Traversez le quai, passez par la rame s'il le faut. Un seul escalier est ouvert : il ressort derrière le barrage, à côté du camp."),
    ('r_metro',
     "Un seul escalier de la station est ouvert, au bout du quai. Il ressort derrière le barrage.",
     "Un seul escalier de la station est ouvert, au bout du quai. Il ressort derrière le barrage."),
    # ---------------------------------------------------------------- à côté : le survivant, le jerrican
    ('survivant',
     "Qui est là ? N'entrez pas ! Vous n'êtes pas l'un d'eux. Écoutez, moi je ne sors pas d'ici. Au commissariat, l'armurerie est fermée par un code : quatre, zéro, sept, un. Prenez ce qu'il y a dedans.",
     "Qui est là ? N'entrez pas ! Vous n'êtes pas l'un d'eux. Écoutez, moi je ne sors pas d'ici. Au commissariat, l'armurerie est fermée par un code : 4071. Prenez ce qu'il y a dedans.", S),
    ('jerrican',
     "Du carburant ! Le groupe électrogène du camp est à sec. Apportez ce jerrican au camp, et on rallume les projecteurs.",
     "Du carburant ! Le groupe électrogène du camp est à sec. Apportez ce jerrican au camp, et on rallume les projecteurs."),
    ('projecteurs',
     "Les projecteurs sont allumés. Si quelque chose sort des égouts, au moins, on le verra venir.",
     "Les projecteurs sont allumés. Si quelque chose sort des égouts, au moins, on le verra venir."),
    # ---------------------------------------------------------------- quête 8 · le camp et le Colosse
    ('camp',
     "Vous êtes passé derrière le barrage ! Le camp médical est juste là. Déposez le vaccin dans le sas de dépôt, sur la façade du module blanc.",
     "Vous êtes passé derrière le barrage ! Le camp médical est juste là. Déposez le vaccin dans le sas de dépôt, sur la façade du module blanc.", V),
    ('r_depot',
     "Le sas de dépôt est sur la façade du module blanc du camp, juste derrière le barrage.",
     "Le sas de dépôt est sur la façade du module blanc du camp, juste derrière le barrage.", V),
    ('depot_ok',
     "Je l'ai ! Le vaccin est intact. Merci. Nous commençons tout de suite.",
     "Je l'ai ! Le vaccin est intact. Merci. Nous commençons tout de suite.", V),
    ('colosse',
     "Attention ! Quelque chose d'énorme arrive par les égouts. C'est le Colosse. Abattez-le, et tous ceux qui "
     "restent. Après ça, la zone sera libérée.",
     "Attention ! Quelque chose d'énorme arrive par les égouts. C'est le Colosse. Abattez-le, et tous ceux qui "
     "restent. Après ça, la zone sera libérée."),
    ('r_colosse',
     "Ne restez pas à portée du Colosse, et visez la tête !",
     "Ne restez pas à portée du Colosse, et visez la tête !"),
    ('victoire',
     "Le Colosse est tombé ! Bravo. L'hélicoptère arrive, mais il ne se posera pas au milieu de ces choses. Rejoignez le terrain vague, après les tentes du camp : j'y ai fait tirer une fusée verte.",
     "Le Colosse est tombé ! Bravo. L'hélicoptère arrive, mais il ne se posera pas au milieu de ces choses. Rejoignez le terrain vague, après les tentes du camp : j'y ai fait tirer une fusée verte."),
    # ---------------------------------------------------------------- la vraie fin · l'extraction (étape 13)
    ('r_lz',
     "La zone d'atterrissage est sur le terrain vague, après les tentes du camp. Suivez la fumée verte.",
     "La zone d'atterrissage est sur le terrain vague, après les tentes du camp. Suivez la fumée verte."),
    ('lz',
     "Vous y êtes, le pilote vous voit. Tenez la zone jusqu'à ce qu'il se pose, et restez près de la fumée verte !",
     "Vous y êtes, le pilote vous voit. Tenez la zone jusqu'à ce qu'il se pose, et restez près de la fumée verte !"),
    ('lz_dehors',
     "Revenez dans la zone ! Il ne se posera pas sans vous.",
     "Revenez dans la zone ! Il ne se posera pas sans vous."),
    ('lz_vague',
     "Le bruit du rotor les attire tous. Ils arrivent de partout, tenez bon !",
     "Le bruit du rotor les attire tous. Ils arrivent de partout, tenez bon !"),
    ('helico_pose',
     "Il est posé ! Montez à bord, vite !",
     "Il est posé ! Montez à bord, vite !"),
    ('a_bord',
     "Merci. Grâce à vous, le vaccin va sauver des milliers de gens. Rentrez, maintenant.",
     "Merci. Grâce à vous, le vaccin va sauver des milliers de gens. Rentrez, maintenant.", V),
    # ---------------------------------------------------------------- au fil de la partie
    ('blesse',
     "Vous êtes touché ! Reculez et mettez-vous à l'abri.",
     "Vous êtes touché ! Reculez et mettez-vous à l'abri."),
    ('menace',
     "Ils sont de plus en plus nombreux. Tenez bon, ne restez pas dans un coin !",
     "Ils sont de plus en plus nombreux. Tenez bon, ne restez pas dans un coin !"),
]


def synth(text, path, speaker=SPEAKER):
    subprocess.run([PY, '-m', 'piper', '-m', VOICE, '-s', speaker, '--length-scale', '0.96', '-f', path],
                   input=text.encode(), check=True, capture_output=True)


def dur(path):
    with wave.open(path) as w:
        return w.getnframes() / w.getframerate()


def radio(src, dst):
    """Radio numérique : bande étroite, compression, léger grain numérique, double bip d'ouverture, bip de fin."""
    d = dur(src)
    total = d + 0.5
    end = int((total - 0.17) * 1000)
    fc = (
        # la voix : 0,22 s de silence devant (le double bip), passe-bande, compression, grain numérique discret
        f"[0:a]aresample=22050,adelay=220|220,apad=whole_dur={total:.3f},"
        "highpass=f=300,highpass=f=300,lowpass=f=3400,lowpass=f=3400,"
        "acompressor=threshold=-21dB:ratio=6:attack=3:release=80:makeup=6,"
        "acrusher=bits=9:mode=log:mix=0.18:aa=1,"
        "asoftclip=type=tanh:threshold=0.75,volume=0.92[v];"
        # presque pas de souffle : c'est une radio numérique
        f"anoisesrc=color=pink:amplitude=0.008:sample_rate=22050:duration={total:.3f},"
        "highpass=f=400,lowpass=f=3500[n];"
        # double bip d'ouverture (autorisation d'émettre) ; bip de fin et petite coupure
        "sine=f=1480:sample_rate=22050:duration=0.05,volume=0.16,afade=t=out:st=0.04:d=0.01[b1];"
        "sine=f=1980:sample_rate=22050:duration=0.05,volume=0.16,afade=t=out:st=0.04:d=0.01,adelay=70|70[b2];"
        f"sine=f=1250:sample_rate=22050:duration=0.08,volume=0.14,afade=t=out:st=0.06:d=0.02,adelay={end}|{end}[c];"
        f"anoisesrc=color=white:amplitude=0.12:sample_rate=22050:duration=0.05,highpass=f=1200,"
        f"afade=t=out:st=0.01:d=0.04,adelay={end + 95}|{end + 95}[t];"
        "[v][n][b1][b2][c][t]amix=inputs=6:normalize=0:duration=first,alimiter=limit=0.93,"
        "aformat=channel_layouts=mono[out]"
    )
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', src, '-filter_complex', fc, '-map', '[out]',
                    '-c:a', 'libvorbis', '-q:a', '3', dst], check=True)
    return total


def main():
    os.makedirs(OUT, exist_ok=True)
    only = set(sys.argv[1:])
    old = {}
    if os.path.exists(DATA):
        old = {m['id']: m for m in json.load(open(DATA, encoding='utf-8'))}
    out = []
    with tempfile.TemporaryDirectory() as tmp:
        for line in L:
            key, said, shown = line[:3]
            who = line[3] if len(line) > 3 else SPEAKER
            if only and key not in only and key in old:
                out.append(old[key])
                continue
            raw = os.path.join(tmp, key + '.wav')
            if who == S:
                # une autre voix d'homme : « pierre » baissée d'environ deux demi-tons, un peu plus lente
                synth(said, raw + '.0.wav', '1')
                subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', raw + '.0.wav', '-af',
                                'asetrate=22050*0.89,aresample=22050,atempo=1.04', raw], check=True)
            else:
                synth(said, raw, who)
            t = radio(raw, os.path.join(OUT, key + '.ogg'))
            out.append({'id': key, 'txt': shown, 'dur': round(t, 2), 'who': {V: 'VALCOURT', S: 'SURVIVANT'}.get(who, 'ROUSSEL')})
            print(f'{key:12s} {t:5.1f} s')
    with open(DATA, 'w', encoding='utf-8') as f:
        json.dump(out, f, ensure_ascii=False, indent=1)


if __name__ == '__main__':
    main()
