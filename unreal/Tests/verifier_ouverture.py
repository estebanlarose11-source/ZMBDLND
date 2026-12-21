"""Contrôle du chapitre 1 hors éditeur, sans écriture (Python 3 + Pillow)."""
import ast
import sys
import types
import wave
from pathlib import Path
from PIL import Image

ue = Path(__file__).resolve().parents[1]
content = ue / "ZMBLAND/Content"
data = content / "Data"
assets = ue / "Import"
carte = assets / "Carte"
sys.path.insert(0, str(content / "Python"))
sys.path.insert(0, str(ue / "Outils"))
sys.modules["unreal"] = types.ModuleType("unreal")
from ZMB_TOUT_IMPORTER import glb, lire
from glb_sans_webp import lire_glb


def verifier():
    for path in (content / "Python").glob("*.py"):
        ast.parse(path.read_text(encoding="utf-8-sig"), filename=str(path))
    for path in data.glob("*.json"):
        lire(path)
    layout = lire(carte / "layout_ue.json")
    total = 0
    for dossier in (carte, assets / "Sources", assets / "Ramassage"):
        for path in dossier.rglob("*.glb"):
            glb(path)
            total += 1
    entrees = layout["morceaux"] + list(layout["modeles"].values())
    groupes = [m for m in layout["multiples"] if m["poses"]]
    for e in entrees + groupes:
        assert (carte / e["fichier"]).is_file(), e
    print(total, "GLB contrôlés,", len(entrees), "morceaux et modèles,", len(groupes), "groupes")

    mats = lire(data / "materiaux.json")
    jeux = set()
    for cle, spec in mats.items():
        if not spec.get("tex"):
            continue
        for nom in (spec["tex"], spec.get("tex_repli")):
            if not nom:
                continue
            prefixe = assets / "Textures/ph/tex"
            fichiers = [next((p for p in (prefixe / (nom + "_" + suffixe + ext)
                                         for ext in (".jpg", ".png")) if p.exists()), None)
                        for suffixe in ("diff", "nor", "arm")]
            if all(fichiers):
                jeux.update(fichiers)
                break
        else:
            raise ValueError("Jeu PBR incomplet : " + cle)
    for path in jeux:
        with Image.open(path) as im:
            im.load()
    sas, _ = lire_glb(carte / "SM_Sas_Accueil_PBR.glb")
    assert len(sas["meshes"]) == 1
    assert {m["name"] for m in sas["materials"]} == {"ZM_" + k for k in mats if k.startswith("sas01_")}
    assert all("TEXCOORD_0" in p["attributes"] for p in sas["meshes"][0]["primitives"])
    print(len(jeux), "images PBR décodées,", len(sas["materials"]), "surfaces du sas")

    jeu = lire(data / "jeu.json")
    badge = next(p for p in jeu["fouille"] if p["id"] == "sas_technicien")
    porte = next(p for p in jeu["portes"] if p["id"] == "d1")
    assert badge["objet"] == porte["objet"] == "badge_service"
    assert porte["zones"] == ["sas", "galeries"]
    corps, _ = lire_glb(assets / "Sources/zombies3d" / (badge["corps"] + ".glb"))
    assert corps["skins"] and corps["images"] and any("death" in a["name"].lower() for a in corps["animations"])
    for cle in ("d01", "d02"):
        assert any(p["id"] == cle for p in jeu["documents"])
        with Image.open(assets / "Documents" / (cle + ".png")) as im:
            im.verify()
    sons = assets / "Sons"
    assert "S_Ventilation" in (sons / "boucles.txt").read_text().splitlines()
    for nom in ("Ventilation", "Conduite", "Badge_Accorde", "Badge_Refuse", "Porte_Coulissante",
                "Goutte_01", "Goutte_02", "Goutte_03"):
        with wave.open(str(sons / ("S_" + nom + ".wav")), "rb") as wav:
            if nom == "Porte_Coulissante":
                assert abs(wav.getnframes() / wav.getframerate() - porte["ouverture"]) < .01
            assert wav.getparams()[:3] == (1, 2, 48000), nom
            assert wav.getnframes() > 0 and len(wav.readframes(wav.getnframes())) == 2 * wav.getnframes()
    print("Sas, technicien, badge, porte, deux documents et huit sons vérifiés")


if __name__ == "__main__":
    verifier()
