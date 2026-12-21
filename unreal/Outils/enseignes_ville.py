"""Enseignes, panneaux et affiches des quartiers : Import/Textures/ville/enseignes.png (2048², 4 colonnes × 16 lignes).
Noms inventés pour le jeu. Polices : Bebas Neue et Inter (licence OFL), dossier en argument.

    python3 unreal/Outils/enseignes_ville.py <dossier des polices>
"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ICI = os.path.dirname(os.path.abspath(__file__))
B, I = "BebasNeue.woff2", "Inter-Bold.otf"
S = "LiberationSerif-Bold.ttf"
# texte : (fond, lettres, police). L'ordre fait la case ; construire_quartiers.py cherche par texte.
CASES = [
    ("BIJOUTERIE", "#0c0b0c", "#d8a745", S), ("HORLOGERIE", "#1d2b26", "#d9c48c", S), ("MAIRIE", "#d9d4c4", "#3a352c", S), ("BANQUE", "#1f3145", "#e8e3d2", I),
    ("CAFÉ DU MARCHÉ", "#5a1f1a", "#f0dfb8", S), ("RESTAURANT", "#2c3a24", "#ead9a4", S), ("QUINCAILLERIE", "#b98a1e", "#1c1a14", B), ("LIBRAIRIE", "#27405a", "#f1ead6", S),
    ("BOULANGERIE", "#7a4a1f", "#f7e7bd", S), ("ÉPICERIE", "#2f5a35", "#f2ecd4", B), ("GARAGE", "#8f2b1f", "#f3efe4", B), ("GARAGE NORD", "#20405e", "#f3efe4", B),
    ("ATELIER VÉLO", "#d3cdb9", "#21506b", B), ("GARE", "#1c3a5a", "#f4f4f0", I), ("BILLETTERIE", "#1c3a5a", "#f4f4f0", I), ("CONSIGNE", "#1c3a5a", "#f4f4f0", I),
    ("BAGAGES", "#1c3a5a", "#f4f4f0", I), ("AIGUILLAGE", "#1c3a5a", "#f4f4f0", I), ("VOIES", "#1c3a5a", "#f4f4f0", I), ("USINE", "#4a4d4b", "#e9e5d8", B),
    ("DÉPÔT", "#4a4d4b", "#e9e5d8", B), ("ATELIER MÉCANIQUE", "#7d2a20", "#efe9da", B), ("ENTREPÔT", "#4a4d4b", "#e9e5d8", B), ("MAINTENANCE", "#c58d1b", "#1b1a16", B),
    ("ARCHIVES", "#d6d2c4", "#2b2b28", I), ("MAGASIN DE PIÈCES", "#24425c", "#efeadc", B), ("HANGAR 8", "#4a4d4b", "#e9e5d8", B), ("VESTIAIRES", "#d6d2c4", "#2b2b28", I),
    ("CABANE DU BOIS", "#4a3320", "#e8d6a8", S), ("ACCUEIL DU CAMPING", "#4a3320", "#e8d6a8", S), ("INFIRMERIE", "#e8e6dd", "#a3241d", I), ("DORTOIR", "#3f4632", "#d8d3b4", B),
    ("POSTE MILITAIRE", "#3f4632", "#d8d3b4", B), ("DÉPÔT 2", "#3f4632", "#d8d3b4", B), ("CANTINE", "#3f4632", "#d8d3b4", B), ("TRANSMISSIONS", "#3f4632", "#d8d3b4", B),
    ("ATELIER", "#3f4632", "#d8d3b4", B), ("COMMANDEMENT", "#3f4632", "#d8d3b4", B), ("RÉSERVE", "#3f4632", "#d8d3b4", B), ("ZONE INTERDITE", "#b3261b", "#f6f2e8", B),
    ("MINI-GOLF", "#1f6b43", "#f7e9b0", B), ("LE PARCOURS DU COLLÈGUE", "#6d4322", "#f3e2b1", B), ("TROU N° 1", "#f0ead6", "#1f6b43", B), ("TROU N° 2", "#f0ead6", "#1f6b43", B),
    ("TROU N° 3", "#f0ead6", "#1f6b43", B), ("LOCATION DE CLUBS", "#f0ead6", "#8a2c1c", B), ("COIFFURE", "#54374c", "#efe3ea", S), ("PRESSING", "#2f6277", "#eef3f2", B),
    ("FLEURISTE", "#33532f", "#f0e2c5", S), ("PRIMEUR", "#3c6b2b", "#f6efcf", B), ("TABAC PRESSE", "#8a2119", "#f4ecd9", B), ("CORDONNERIE", "#3e2a1c", "#e3cda0", S),
    ("ANTIQUITÉS", "#22332f", "#d5b973", S), ("HÔTEL DU BARRAGE", "#1f2a3c", "#e4d3a1", S), ("CINÉMA LE BELVÉDÈRE", "#231518", "#e3b34f", S), ("BOUCHERIE", "#7b1d1b", "#f3ead9", S),
    ("À VENDRE", "#e9e4d5", "#b3261b", B), ("FERMÉ", "#e9e4d5", "#2a2a28", B), ("OUVERT", "#e9e4d5", "#2d5d38", B), ("ACHAT D'OR", "#0c0b0c", "#d8a745", B),
    ("PARKING", "#1d4e8a", "#f2f2ee", I), ("SORTIE", "#20603a", "#f2f2ee", I), ("ÉVACUATION", "#d08a1a", "#1a1814", B), ("RESTEZ CHEZ VOUS", "#d08a1a", "#1a1814", B),
]


def principal(polices):
    W, H = 512, 128
    img = Image.new("RGB", (W * 4, H * 16))
    rng = np.random.default_rng(7)
    for i, (t, fond, encre, police) in enumerate(CASES):
        c = Image.new("RGB", (W * 2, H * 2), fond)
        d = ImageDraw.Draw(c)
        chemin = os.path.join(polices, police)
        n = 170
        while n > 20:
            f = ImageFont.truetype(chemin, n)
            x0, y0, x1, y1 = d.textbbox((0, 0), t, font=f)
            if x1 - x0 < W * 2 * .88 and y1 - y0 < H * 2 * .58:
                break
            n -= 4
        d.rectangle([14, 14, W * 2 - 15, H * 2 - 15], outline=encre, width=5)
        d.text((W - (x0 + x1) / 2, H - (y0 + y1) / 2), t, font=f, fill=encre)
        a = np.asarray(c.resize((W, H), Image.LANCZOS), np.float32) / 255
        # usure : coulures sous les vis, salissures, écaillures
        g = np.asarray(Image.fromarray((rng.random((9, 33)) * 255).astype(np.uint8)).resize((W, H), Image.BICUBIC), np.float32) / 255
        fin = np.asarray(Image.fromarray((rng.random((H, W)) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2)), np.float32) / 255
        coul = np.asarray(Image.fromarray((rng.random((1, W)) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(3)).resize((W, H)), np.float32) / 255
        ombre = 1 - .3 * np.clip(g * 1.5 - .55, 0, 1) - .35 * np.clip(coul * 3 - 1.62, 0, 1) * np.linspace(.2, 1, H)[:, None]
        eclat = (g * .55 + fin * .75 > .93)[..., None]
        a = np.where(eclat, np.float32([.33, .24, .18]), a * ombre[..., None] * np.float32([1, .985, .95]))
        img.paste(Image.fromarray((a.clip(0, 1) * 255).astype(np.uint8)), (i % 4 * W, i // 4 * H))
    img.save(os.path.join(ICI, "..", "Import", "Textures", "ville", "enseignes.png"), optimize=True)


if __name__ == "__main__":
    principal(sys.argv[1])
