#!/usr/bin/env python3
"""Montage de la bande-démo : colle les plans filmés par tools/bande.sh (un MP4 par plan), coupe chacun, ajoute des
fondus au noir et, dans la version « textes », les titres qui expliquent le jeu (police Bebas Neue du jeu).

    python3 tools/bande_montage.py <dossier> [police.ttf]

Sort <dossier>/ZMBLAND-gameplay.mp4 (avec les textes) et <dossier>/ZMBLAND-gameplay-sans-texte.mp4 (pour un montage).
La police : Bebas Neue du jeu (assets/fonts/BebasNeue.woff2) convertie en .ttf (fontTools), sinon Inter Black.
"""
import os
import subprocess
import sys

OUT = os.path.abspath(sys.argv[1])
HERE = os.path.dirname(os.path.abspath(__file__))
FONT = sys.argv[2] if len(sys.argv) > 2 else os.path.join(HERE, "..", "assets", "fonts", "Inter-Black.otf")
SMALL = os.path.join(HERE, "..", "assets", "fonts", "Inter-SemiBold.otf")
FADE = 0.3

# plan, début (s), fin (s), textes [(début, fin, petit titre doré, grand titre, sous-titre)] (temps dans le morceau gardé)
CLIPS = [
    ("titre", 0.0, 4.6, []),
    ("sas", 0.4, 9.6, [(0.6, 4.6, "2026 · SURVIVAL-HORROR", "ENFERMÉ DANS UN COMPLEXE DE RECHERCHE", "La sortie s'est effondrée. Le lieutenant Roussel vous guide à la radio."),
                       (5.0, 8.9, "SANS MANCHES", "LA MENACE MONTE SANS ARRÊT", "Chaque zombie abattu rapporte des Z-Dollars : portes, armes, sérums.")]),
    ("labo", 2.6, 9.2, [(0.4, 6.8, "QUÊTE 1", "SORTIR DU CONFINEMENT", "Les galeries de service, puis le laboratoire de la docteure Valcourt.")]),
    ("plan", 0.8, 11.6, [(0.6, 10.2, "QUÊTE 2", "RÉTABLIR LE COURANT", "3 pièces cachées à poser sur le mur du plan : un passage secret s'ouvre.")]),
    ("forte", 0.6, 11.6, [(0.4, 5.2, "LA SALLE FORTE", "LA CAISSE MYSTÈRE", "Une arme au hasard… parfois une arme rare."),
                          (6.0, 10.7, "LE CRAFT", "L'ÉTABLI", "Des pièces à ramasser partout, dedans et dehors : 8 armes à fabriquer.")]),
    ("bricole", 0.0, 14.5, []),           # textes : les noms des armes (BRICOLE plus bas, d'après le plan)
    ("machines", 2.4, 9.6, [(0.4, 6.8, "QUÊTE 2", "LA PURGE DU RÉACTEUR", "Ouvrir les 3 vannes rouges, puis tenir pendant la purge.")]),
    ("ville", 1.0, 10.0, [(0.4, 8.6, "QUÊTE 3", "LA VILLE", "Le confinement est levé : dehors, la ville de 2026 est envahie.")]),
    ("maison", 0.0, 6.8, [(0.4, 6.4, "QUÊTES 3 ET 4", "LE VACCIN", "Chez la docteure Valcourt, puis jusqu'au camp médical.")]),
    ("colosse", 0.0, 14.0, []),           # textes : COLOSSE plus bas
    ("colosse", 17.6, 21.6, []),          # l'écran de victoire
]
# les armes de l'établi, dans l'ordre du plan « bricole » (temps dans le morceau gardé)
BRICOLE = [(0.3, 3.0, "ARME BRICOLÉE", "LANCE-SCIE", "La lame rebondit de zombie en zombie."),
           (3.4, 6.6, "ARME BRICOLÉE", "CHALUMEAU", "Ils prennent feu."),
           (6.9, 9.4, "ARME BRICOLÉE", "CANON À IMPULSION", "Une onde qui balaie tout le groupe."),
           (9.7, 13.3, "L'ARME ULTIME", "LE BÂTON ÉLECTRIQUE", "L'éclair saute d'un zombie à l'autre.")]
COLOSSE = [(0.4, 4.8, "QUÊTE 5 · LE BOSS", "LE COLOSSE", "Il sort des égouts. Les balles ne le ralentissent pas."),
           (6.9, 10.6, "SON POINT FAIBLE", "LE BÂTON ÉLECTRIQUE", "Il l'étourdit et le fait tomber.")]


def dur(path):
    r = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", path],
                       capture_output=True, text=True)
    return float(r.stdout.strip() or 0)


def esc(t):
    return t.replace("\\", "\\\\").replace("'", "’").replace(":", "\\:").replace("%", "\\%").replace(",", "\\,")


def texts(cards):
    f = []
    for a, b, small, big, sub in cards:
        al = "if(lt(t,%.2f),0,if(lt(t,%.2f),(t-%.2f)/0.35,if(lt(t,%.2f),1,if(lt(t,%.2f),(%.2f-t)/0.35,0))))" % (
            a, a + 0.35, a, b - 0.35, b, b)
        en = "enable='between(t,%.2f,%.2f)'" % (a, b)
        f.append("drawbox=x=0:y=ih-300:w=iw:h=300:color=black@0.42:t=fill:%s" % en)
        f.append("drawtext=fontfile='%s':text='%s':fontsize=34:fontcolor=0xf0b040:x=110:y=h-268:alpha='%s':"
                 "shadowcolor=black@0.8:shadowx=2:shadowy=2:%s" % (FONT, esc(small), al, en))
        f.append("drawtext=fontfile='%s':text='%s':fontsize=82:fontcolor=white:x=106:y=h-232:alpha='%s':"
                 "shadowcolor=black@0.85:shadowx=3:shadowy=3:%s" % (FONT, esc(big), al, en))
        f.append("drawtext=fontfile='%s':text='%s':fontsize=30:fontcolor=0xe8e0c8:x=110:y=h-136:alpha='%s':"
                 "shadowcolor=black@0.9:shadowx=2:shadowy=2:%s" % (SMALL, esc(sub), al, en))
    return f


def cut(name, a, b, cards, out, with_text):
    src = os.path.join(OUT, name + ".mp4")
    b = min(b, dur(src))
    d = b - a
    vf = ["scale=1920:1080:flags=lanczos", "fade=t=in:st=0:d=%.2f" % FADE, "fade=t=out:st=%.2f:d=%.2f" % (d - FADE, FADE)]
    if with_text:
        # bande sombre en dégradé sous les textes, seulement quand il y en a
        vf = vf[:1] + texts(cards) + vf[1:]
    af = "afade=t=in:st=0:d=%.2f,afade=t=out:st=%.2f:d=%.2f" % (FADE, d - FADE, FADE)
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-ss", "%.3f" % a, "-i", src, "-t", "%.3f" % d,
                    "-vf", ",".join(vf), "-af", af, "-c:v", "libx264", "-preset", "slow", "-crf", "16",
                    "-pix_fmt", "yuv420p", "-r", "30", "-c:a", "aac", "-b:a", "192k", "-ar", "48000", out], check=True)
    return d


def end_card(out, with_text):
    vf = "fade=t=in:st=0:d=0.5,fade=t=out:st=3.5:d=0.5"
    if with_text:
        vf = ("drawtext=fontfile='%s':text='ZMBLAND':fontsize=190:fontcolor=white:x=(w-tw)/2:y=(h-th)/2-60,"
              "drawtext=fontfile='%s':text='SURVIVAL-HORROR · PC · 2026':fontsize=44:fontcolor=0xf0b040:x=(w-tw)/2:y=h/2+90,"
              % (FONT, FONT)) + vf
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "lavfi", "-i", "color=c=0x07080a:s=1920x1080:r=30:d=4",
                    "-f", "lavfi", "-i", "anullsrc=r=48000:cl=stereo", "-t", "4", "-vf", vf,
                    "-c:v", "libx264", "-preset", "slow", "-crf", "16", "-pix_fmt", "yuv420p",
                    "-c:a", "aac", "-b:a", "192k", out], check=True)


for with_text, final in [(True, "ZMBLAND-gameplay.mp4"), (False, "ZMBLAND-gameplay-sans-texte.mp4")]:
    parts = []
    total = 0.0
    for i, (name, a, b, cards) in enumerate(CLIPS):
        if not os.path.exists(os.path.join(OUT, name + ".mp4")):
            print("plan manquant :", name)
            continue
        if name == "bricole": cards = BRICOLE
        if name == "colosse" and a == 0.0: cards = COLOSSE
        p = os.path.join(OUT, "cut_%02d_%s_%d.mp4" % (i, name, with_text))
        total += cut(name, a, b, cards, p, with_text)
        parts.append(p)
    p = os.path.join(OUT, "cut_fin_%d.mp4" % with_text)
    end_card(p, with_text)
    total += 4.0
    parts.append(p)
    lst = os.path.join(OUT, "liste_%d.txt" % with_text)
    with open(lst, "w") as fh:
        for p in parts:
            fh.write("file '%s'\n" % p)
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "concat", "-safe", "0", "-i", lst, "-c", "copy",
                    "-movflags", "+faststart", os.path.join(OUT, final)], check=True)
    print("%s : %.1f s" % (final, total))
