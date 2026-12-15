#!/usr/bin/env python3
"""La voix du lieutenant Roussel à la radio (en français).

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
SPEAKER = '1'           # 0 = jessica, 1 = pierre

L = [
    # ---------------------------------------------------------------- acte 1
    ('intro',
     "Ici le lieutenant Roussel, vous m'entendez ? La sortie s'est effondrée derrière vous. La seule autre issue, "
     "c'est le monte-charge de secours, tout au fond du complexe. Abattez ces choses pour gagner des points, puis "
     "ouvrez la porte des galeries de service.",
     "Ici le lieutenant Roussel, vous m'entendez ? La sortie s'est effondrée derrière vous. La seule autre issue, "
     "c'est le monte-charge de secours, tout au fond du complexe. Abattez ces choses pour gagner des points, puis "
     "ouvrez la porte des galeries de service."),
    ('r_galeries',
     "Il vous faut sept cent cinquante points pour la porte des galeries de service, au fond du sas.",
     "Il vous faut 750 points pour la porte des galeries de service, au fond du sas."),
    ('labo',
     "Les galeries sont ouvertes. Suivez-les jusqu'au laboratoire un, celui de la docteure Valcourt. "
     "La porte coûte mille deux cent cinquante points.",
     "Les galeries sont ouvertes. Suivez-les jusqu'au laboratoire 1, celui de la docteure Valcourt. "
     "La porte coûte 1 250 points."),
    ('r_labo',
     "Le laboratoire un est au bout des galeries. Mille deux cent cinquante points pour sa porte.",
     "Le laboratoire 1 est au bout des galeries. 1 250 points pour sa porte."),
    ('couloirs',
     "Vous êtes dans le laboratoire. Au nord, il y a quatre couloirs. D'après les plans, un seul mène plus loin. "
     "Les autres sont effondrés.",
     "Vous êtes dans le laboratoire. Au nord, il y a quatre couloirs. D'après les plans, un seul mène plus loin. "
     "Les autres sont effondrés."),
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
     "La salle forte. La caisse mystère vous donne une arme au hasard, pour neuf cent cinquante points. "
     "Équipez-vous bien, la suite sera plus dure.",
     "La salle forte. La caisse mystère vous donne une arme au hasard, pour 950 points. "
     "Équipez-vous bien, la suite sera plus dure."),
    ('r_forte',
     "Tentez la caisse mystère de la salle forte. Neuf cent cinquante points.",
     "Tentez la caisse mystère de la salle forte. 950 points."),
    # ---------------------------------------------------------------- acte 2
    ('technique',
     "Avec le courant, la porte du secteur technique a dû se débloquer. Elle est dans le sas, à droite de "
     "l'entrée. C'est par là qu'on rejoint la salle des machines. Deux mille points.",
     "Avec le courant, la porte du secteur technique a dû se débloquer. Elle est dans le sas, à droite de "
     "l'entrée. C'est par là qu'on rejoint la salle des machines. 2 000 points."),
    ('r_technique',
     "Retournez dans le sas : la porte du secteur technique, deux mille points.",
     "Retournez dans le sas : la porte du secteur technique, 2 000 points."),
    ('vannes',
     "La salle des machines. Le monte-charge n'a plus de force : il faut relancer la grande turbine. "
     "Ouvrez les trois vannes rouges, autour de la salle.",
     "La salle des machines. Le monte-charge n'a plus de force : il faut relancer la grande turbine. "
     "Ouvrez les trois vannes rouges, autour de la salle."),
    ('r_vannes',
     "Il reste des vannes rouges à ouvrir dans la salle des machines.",
     "Il reste des vannes rouges à ouvrir dans la salle des machines."),
    ('tenir',
     "La turbine démarre ! Elle doit monter en pression. Tenez soixante secondes, ils vont venir en masse !",
     "La turbine démarre ! Elle doit monter en pression. Tenez 60 secondes, ils vont venir en masse !"),
    ('portail',
     "La pression est bonne, la turbine tourne ! Le grand portail s'ouvre. Vous allez sortir dans la ville.",
     "La pression est bonne, la turbine tourne ! Le grand portail s'ouvre. Vous allez sortir dans la ville."),
    ('r_portail',
     "Le grand portail de la salle des machines est ouvert. Sortez dans la ville.",
     "Le grand portail de la salle des machines est ouvert. Sortez dans la ville."),
    ('ville',
     "Vous êtes dehors. Le convoi d'évacuation a été attaqué dans cette rue. Les démineurs de l'armée avaient mis "
     "trois charges de démolition dans les véhicules. Retrouvez-les : il nous les faut pour refermer la Brèche.",
     "Vous êtes dehors. Le convoi d'évacuation a été attaqué dans cette rue. Les démineurs de l'armée avaient mis "
     "trois charges de démolition dans les véhicules. Retrouvez-les : il nous les faut pour refermer la Brèche."),
    ('r_charges3',
     "Les trois charges sont quelque part dans les véhicules du convoi. Fouillez la ville.",
     "Les trois charges sont quelque part dans les véhicules du convoi. Fouillez la ville."),
    ('r_charges2',
     "Encore deux charges. Elles sont dans la ville, dans les véhicules abandonnés.",
     "Encore deux charges. Elles sont dans la ville, dans les véhicules abandonnés."),
    ('r_charges1',
     "Plus qu'une charge à trouver dans la ville !",
     "Plus qu'une charge à trouver dans la ville !"),
    ('charge',
     "Une charge de plus. Attention, c'est fragile.",
     "Une charge de plus. Attention, c'est fragile."),
    ('retour',
     "Vous avez les trois charges. Revenez au complexe par le grand portail. La Brèche nous attend.",
     "Vous avez les trois charges. Revenez au complexe par le grand portail. La Brèche nous attend."),
    ('r_retour',
     "Revenez à la salle des machines par le grand portail, avec les charges.",
     "Revenez à la salle des machines par le grand portail, avec les charges."),
    ('suite',
     "Bien reçu. Tenez la position. On prépare la descente vers la Brèche.",
     "Bien reçu. Tenez la position. On prépare la descente vers la Brèche."),
    # ---------------------------------------------------------------- au fil de la partie
    ('blesse',
     "Vous êtes touché ! Reculez et mettez-vous à l'abri.",
     "Vous êtes touché ! Reculez et mettez-vous à l'abri."),
    ('menace',
     "Ils sont de plus en plus nombreux. Tenez bon, ne restez pas dans un coin !",
     "Ils sont de plus en plus nombreux. Tenez bon, ne restez pas dans un coin !"),
]


def synth(text, path):
    subprocess.run([PY, '-m', 'piper', '-m', VOICE, '-s', SPEAKER, '--length-scale', '0.96', '-f', path],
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
        for key, said, shown in L:
            if only and key not in only and key in old:
                out.append(old[key])
                continue
            raw = os.path.join(tmp, key + '.wav')
            synth(said, raw)
            t = radio(raw, os.path.join(OUT, key + '.ogg'))
            out.append({'id': key, 'txt': shown, 'dur': round(t, 2)})
            print(f'{key:12s} {t:5.1f} s')
    with open(DATA, 'w', encoding='utf-8') as f:
        json.dump(out, f, ensure_ascii=False, indent=1)


if __name__ == '__main__':
    main()
