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

# Chaque ligne : (id, texte dit, texte affiché[, locuteur]). Les 5 quêtes de la campagne (15 décembre 2026).
L = [
    # ---------------------------------------------------------------- quête 1 · sortir du confinement
    ('intro',
     "Ici le lieutenant Roussel, vous m'entendez ? Le complexe est en confinement et la sortie s'est effondrée "
     "derrière vous. Abattez ces choses pour gagner des zède-dollars, puis ouvrez la porte des galeries de service.",
     "Ici le lieutenant Roussel, vous m'entendez ? Le complexe est en confinement et la sortie s'est effondrée "
     "derrière vous. Abattez ces choses pour gagner des Ƶ, puis ouvrez la porte des galeries de service."),
    ('r_galeries',
     "Il vous faut sept cent cinquante zède-dollars pour la porte des galeries de service, au fond du sas.",
     "Il vous faut 750 Ƶ pour la porte des galeries de service, au fond du sas."),
    ('labo',
     "Les galeries sont ouvertes. Suivez-les jusqu'au laboratoire un, celui de la docteure Valcourt. "
     "La porte coûte mille deux cent cinquante zède-dollars.",
     "Les galeries sont ouvertes. Suivez-les jusqu'au laboratoire 1, celui de la docteure Valcourt. "
     "La porte coûte 1 250 Ƶ."),
    ('r_labo',
     "Le laboratoire un est au bout des galeries. Mille deux cent cinquante zède-dollars pour sa porte.",
     "Le laboratoire 1 est au bout des galeries. 1 250 Ƶ pour sa porte."),
    # ---------------------------------------------------------------- quête 2 · la purge du réacteur
    ('couloirs',
     "Vous êtes dans le laboratoire. Pour lever le confinement, il faut purger le réacteur du secteur technique, "
     "et pour ça, il faut du courant. Au nord, il y a quatre couloirs : un seul mène à la salle du plan.",
     "Vous êtes dans le laboratoire. Pour lever le confinement, il faut purger le réacteur du secteur technique, "
     "et pour ça, il faut du courant. Au nord, il y a quatre couloirs : un seul mène à la salle du plan."),
    ('r_couloirs',
     "Les quatre couloirs sont au nord du labo. Un seul mène à la salle du plan.",
     "Les quatre couloirs sont au nord du labo. Un seul mène à la salle du plan."),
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
     "Le courant est revenu ! Les distributeurs de sérums marchent de nouveau. Et un pan de mur vient de descendre "
     "dans la salle du plan. Allez voir.",
     "Le courant est revenu ! Les distributeurs de sérums marchent de nouveau. Et un pan de mur vient de descendre "
     "dans la salle du plan. Allez voir."),
    ('r_secret',
     "Le passage s'est ouvert dans le mur de la salle du plan. Passez-le.",
     "Le passage s'est ouvert dans le mur de la salle du plan. Passez-le."),
    ('forte',
     "La salle forte. La caisse mystère vous donne une arme au hasard, pour neuf cent cinquante zède-dollars. "
     "Et l'établi, à côté : avec les pièces que vous trouverez, vous pourrez bricoler vos propres armes. "
     "Quand vous serez prêt, retournez dans le sas : la porte du secteur technique s'est débloquée. "
     "Deux mille zède-dollars.",
     "La salle forte. La caisse mystère vous donne une arme au hasard, pour 950 Ƶ. "
     "Et l'établi, à côté : avec les pièces que vous trouverez, vous pourrez bricoler vos propres armes. "
     "Quand vous serez prêt, retournez dans le sas : la porte du secteur technique s'est débloquée. 2 000 Ƶ."),
    ('r_technique',
     "Retournez dans le sas : la porte du secteur technique, deux mille zède-dollars.",
     "Retournez dans le sas : la porte du secteur technique, 2 000 Ƶ."),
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
    # ---------------------------------------------------------------- quête 4 · livrer le vaccin
    ('vaccin',
     "Vous l'avez ! Apportez-le à la zone de recherche : le camp médical, au nord de la ville, contre le grillage. "
     "Déposez-le dans le sas de dépôt, à côté de la vitre.",
     "Vous l'avez ! Apportez-le à la zone de recherche : le camp médical, au nord de la ville, contre le grillage. "
     "Déposez-le dans le sas de dépôt, à côté de la vitre.", V),
    ('r_depot',
     "Le camp médical est au nord de la ville, contre le grillage. Le sas de dépôt est sur la façade du module blanc.",
     "Le camp médical est au nord de la ville, contre le grillage. Le sas de dépôt est sur la façade du module blanc.", V),
    # ---------------------------------------------------------------- quête 5 · le Colosse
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
     "Le Colosse est tombé ! Bravo. L'hélicoptère arrive, mais il ne se posera pas au milieu de ces choses. Rejoignez l'avenue, au centre de la ville : j'y ai fait tirer une fusée verte.",
     "Le Colosse est tombé ! Bravo. L'hélicoptère arrive, mais il ne se posera pas au milieu de ces choses. Rejoignez l'avenue, au centre de la ville : j'y ai fait tirer une fusée verte."),
    # ---------------------------------------------------------------- la vraie fin · l'extraction (étape 13)
    ('r_lz',
     "La zone d'atterrissage est sur l'avenue, au centre de la ville. Suivez la fumée verte.",
     "La zone d'atterrissage est sur l'avenue, au centre de la ville. Suivez la fumée verte."),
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
            synth(said, raw, who)
            t = radio(raw, os.path.join(OUT, key + '.ogg'))
            out.append({'id': key, 'txt': shown, 'dur': round(t, 2), 'who': 'VALCOURT' if who == V else 'ROUSSEL'})
            print(f'{key:12s} {t:5.1f} s')
    with open(DATA, 'w', encoding='utf-8') as f:
        json.dump(out, f, ensure_ascii=False, indent=1)


if __name__ == '__main__':
    main()
