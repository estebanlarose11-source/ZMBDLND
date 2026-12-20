# -*- coding: utf-8 -*-
"""Remplace les images WebP intégrées dans des .glb par des PNG (images avec transparence) ou des JPEG qualité 95.

Pourquoi : l'importeur glTF d'Unreal 5.6 (Interchange) ne lit pas l'extension EXT_texture_webp. Les .glb exportés par
Godot la marquent « obligatoire », sans image de secours : Unreal crée alors des textures vides, les matériaux
M_Default / M_Transmission d'Interchange pointent sur elles (« Texture not valid! UE-23902! Parameter (NormalTexture) »)
et l'éditeur finit par planter dans le rendu (EXCEPTION_ACCESS_VIOLATION, RHI / SlateRHIRenderer).

Utilisation (Python 3 + Pillow) :
    python3 unreal/Outils/glb_sans_webp.py unreal/Import            # convertit tout ce qui contient du WebP
    python3 unreal/Outils/glb_sans_webp.py --verifier unreal/Import # ne change rien, liste les fichiers à convertir
La géométrie, les animations et les matériaux ne changent pas : seules les images et leurs références sont refaites.
"""
import io
import json
import os
import struct
import sys

from PIL import Image

EXT = "EXT_texture_webp"


def lire_glb(chemin):
    b = open(chemin, "rb").read()
    if b[:4] != b"glTF" or struct.unpack("<I", b[4:8])[0] != 2:
        raise ValueError("pas un glTF binaire 2.0")
    if struct.unpack("<I", b[8:12])[0] != len(b):
        raise ValueError("fichier tronqué (Git LFS ?)")
    pos, js, binaire = 12, None, b""
    while pos < len(b):
        long, typ = struct.unpack("<II", b[pos:pos + 8])
        data = b[pos + 8:pos + 8 + long]
        if typ == 0x4E4F534A:
            js = json.loads(data.decode("utf-8"))
        elif typ == 0x004E4942:
            binaire = data
        pos += 8 + long
    return js, binaire


def ecrire_glb(chemin, js, binaire):
    texte = json.dumps(js, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    texte += b" " * (-len(texte) % 4)
    binaire += b"\0" * (-len(binaire) % 4)
    total = 12 + 8 + len(texte) + (8 + len(binaire) if binaire else 0)
    with open(chemin + ".tmp", "wb") as f:
        f.write(b"glTF" + struct.pack("<II", 2, total))
        f.write(struct.pack("<II", len(texte), 0x4E4F534A) + texte)
        if binaire:
            f.write(struct.pack("<II", len(binaire), 0x004E4942) + binaire)
    os.replace(chemin + ".tmp", chemin)


def a_du_webp(js):
    return EXT in js.get("extensionsUsed", []) or any(i.get("mimeType") == "image/webp" for i in js.get("images", []))


def convertir(chemin):
    js, binaire = lire_glb(chemin)
    if not a_du_webp(js):
        return False
    vues = js.get("bufferViews", [])
    nouvelles = {}
    for i, im in enumerate(js.get("images", [])):
        if im.get("mimeType") != "image/webp":
            continue
        if "bufferView" not in im:
            raise ValueError("image WebP externe non gérée (image %d)" % i)
        v = vues[im["bufferView"]]
        o = v.get("byteOffset", 0)
        img = Image.open(io.BytesIO(binaire[o:o + v["byteLength"]]))
        img.load()
        alpha = img.mode in ("RGBA", "LA") or (img.mode == "P" and "transparency" in img.info)
        if alpha:
            img = img.convert("RGBA")
            if img.getextrema()[3][0] == 255:
                alpha = False
        sortie = io.BytesIO()
        if alpha:
            img.convert("RGBA" if alpha else "RGB").save(sortie, "PNG", optimize=True)
            im["mimeType"] = "image/png"
        else:
            img.convert("RGB").save(sortie, "JPEG", quality=95, subsampling=0, optimize=True)
            im["mimeType"] = "image/jpeg"
        nouvelles[im["bufferView"]] = sortie.getvalue()
    for t in js.get("textures", []):
        e = t.get("extensions", {})
        if EXT in e:
            if "source" not in t:
                t["source"] = e[EXT]["source"]
            del e[EXT]
            if not e:
                t.pop("extensions")
    for cle in ("extensionsUsed", "extensionsRequired"):
        if cle in js:
            js[cle] = [x for x in js[cle] if x != EXT]
            if not js[cle]:
                js.pop(cle)
    # on recompose le tampon binaire, chaque vue alignée sur 4 octets
    neuf = bytearray()
    for k, v in enumerate(vues):
        if v.get("buffer", 0) != 0:
            continue
        o = v.get("byteOffset", 0)
        data = nouvelles.get(k, binaire[o:o + v["byteLength"]])
        neuf += b"\0" * (-len(neuf) % 4)
        v["byteOffset"] = len(neuf)
        v["byteLength"] = len(data)
        neuf += data
    js["buffers"][0]["byteLength"] = len(neuf)
    ecrire_glb(chemin, js, bytes(neuf))
    js2, bin2 = lire_glb(chemin)
    if a_du_webp(js2) or len(bin2) < len(neuf):
        raise ValueError("vérification après écriture : échec")
    return True


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    verifier = "--verifier" in sys.argv
    faits, erreurs = 0, 0
    for racine in args or ["."]:
        for dossier, _, fichiers in os.walk(racine):
            for nom in sorted(fichiers):
                if not nom.lower().endswith(".glb"):
                    continue
                p = os.path.join(dossier, nom)
                try:
                    if verifier:
                        js, _ = lire_glb(p)
                        if a_du_webp(js):
                            print("WebP :", p)
                            faits += 1
                    elif convertir(p):
                        print("converti :", p)
                        faits += 1
                except Exception as ex:   # noqa: BLE001
                    print("ERREUR", p, ":", ex)
                    erreurs += 1
    print("%d fichier(s) %s, %d erreur(s)" % (faits, "avec WebP" if verifier else "convertis", erreurs))
    sys.exit(1 if erreurs or (verifier and faits) else 0)


if __name__ == "__main__":
    main()
