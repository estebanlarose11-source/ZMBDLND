"""Contrôle hors éditeur, depuis la racine du dépôt. Python 3 et Pillow."""
import io
import json
import sys
import types
from pathlib import Path
from PIL import Image

root = Path(__file__).resolve().parents[1] / "ZMBLAND"
sys.path.insert(0, str(root / "Content/Python"))
sys.path.insert(0, str(root.parent / "Outils"))
sys.modules["unreal"] = types.ModuleType("unreal")
from ZMB_TOUT_IMPORTER import glb, sources_ramassage, lire
from glb_sans_webp import lire_glb

sources = sources_ramassage(root)
images = 0
for ident, path in sources.items():
    glb(path)
    data, binary = lire_glb(path)
    assert len(data["meshes"]) == 1 and data["materials"], ident
    assert data["images"], ident
    for image in data["images"]:
        view = data["bufferViews"][image["bufferView"]]
        start = view.get("byteOffset", 0)
        with Image.open(io.BytesIO(binary[start:start + view["byteLength"]])) as img:
            assert img.format in ("JPEG", "PNG"), path
            img.load()
            images += 1
print(len(sources), "modèles,", images, "images décodées")
textures = root.parent / "Import/Textures/ph/tex"
for key, mat in lire(root / "Content/Data/materiaux.json").items():
    if mat.get("tex"):
        assert any((textures / (name + "_diff." + ext)).exists()
                   for name in (mat["tex"], mat.get("tex_repli")) if name
                   for ext in ("jpg", "png")), key
print("Toutes les textures diffuses déclarées par tex ont une source ou un repli.")

# Simuler l'éditeur pour tester la mise à jour du registre sans modifier le projet.
from tempfile import TemporaryDirectory
from ZMB_TOUT_IMPORTER import ramassage, unreal


class Mesh:
    def __init__(self, path):
        self.path = path

    def get_path_name(self):
        return self.path

    def get_editor_property(self, key):
        return [self] if key == "static_materials" else self


unreal.StaticMesh = Mesh
presents = {"/Game/Perso/XD"}


def dupliquer(source, dest):
    presents.add(dest)
    return Mesh(dest)


unreal.EditorAssetLibrary = types.SimpleNamespace(
    does_asset_exist=lambda path: path in presents, load_asset=Mesh, duplicate_asset=dupliquer,
    save_loaded_asset=lambda *a: True)
importes = []


def importer(src, dest, force, cls):
    importes.append(src)
    presents.add(dest + "/Modele")
    return cls(dest + "/Modele.Modele")


carte = types.SimpleNamespace(DEST="/Game/ZMB/_Import", nom_propre=lambda k: k.replace("/", "_"), importer=importer,
                              proteger_mesh=lambda m: None)
with TemporaryDirectory() as dossier:
    registre = Path(dossier) / "assets_ue.json"
    registre.write_text('{"armes":{"armes/xd":"/Game/Perso/XD"}}')
    erreurs = []
    for tour in range(2):
        avant = registre.read_bytes()
        assert ramassage(carte, registre, sources, erreurs.append, print) == len(sources)
        reg = lire(registre)
        assert not erreurs and reg["armes"]["armes/xd"] == "/Game/Perso/XD"
        assert all(reg[k.split("/")[0]][k] for k in sources)
        assert reg["butin"]["butin/trousse"] == "/Game/ZMB/Butin/SM_Trousse"
    assert not any("xd_sol" in s for s in importes), "une arme déjà présente ne doit pas être réimportée"
    assert registre.read_bytes() == avant, "registre réécrit sans raison (bloque le git pull suivant)"
    carte.importer = lambda *args: None
    ramassage(carte, registre, sources, erreurs.append, lambda _: None)
    assert len(erreurs) == len(sources) - 3 and lire(registre) == reg
print("Simulation OK, import répété et échec simulé avec conservation du registre.")

# Contrôler aussi les erreurs que le rapport doit faire remonter après l'import.
from ZMB_TOUT_IMPORTER import verifier_rendu

with TemporaryDirectory() as dossier:
    d = Path(dossier)
    reg.setdefault("ph", {})["ph/ammo_box"] = "/Game/Test/Ammo"
    (d / "assets_ue.json").write_text(json.dumps(reg))
    (d / "materiaux.json").write_text('{"coque_f_sas":{"tex":"Concrete034"}}')
    unreal.EditorAssetLibrary.does_asset_exist = lambda path: True
    acteurs = [types.SimpleNamespace(tags=["zmb_sas_accueil_v1"])]
    carte.eas = types.SimpleNamespace(get_all_level_actors=lambda: acteurs)
    carte.mel = types.SimpleNamespace(get_material_instance_texture_parameter_value=lambda *a: types.SimpleNamespace(get_name=lambda: "Texture"))
    erreurs, alertes = [], []
    verifier_rendu(carte, d, sources, print, erreurs.append, alertes.append)
    assert not erreurs and not alertes
    acteurs.append(types.SimpleNamespace(tags=["zmb_gris"], get_folder_path=lambda: "ZMB/Gris"))
    carte.mel.get_material_instance_texture_parameter_value = lambda *a: None
    reg["armes"].pop("armes/xd")
    (d / "assets_ue.json").write_text(json.dumps(reg))
    verifier_rendu(carte, d, sources, lambda msg: None, erreurs.append, alertes.append)
    assert len(erreurs) == 2 and len(alertes) == 1
    assert "armes/xd" in erreurs[0] and "maquette" in erreurs[1] and "ORM" in alertes[0]
print("Rapport simulé OK, maquette, textures et vue manquante détectées.")
