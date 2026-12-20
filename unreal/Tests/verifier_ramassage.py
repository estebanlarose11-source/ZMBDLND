"""Contrôle hors éditeur, depuis la racine du dépôt. Python 3 et Pillow."""
import io
import sys
import types
from pathlib import Path
from PIL import Image

root = Path("unreal/ZMBLAND").resolve()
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
unreal.EditorAssetLibrary = types.SimpleNamespace(does_asset_exist=lambda path: True, load_asset=Mesh)
carte = types.SimpleNamespace(DEST="/Game/ZMB/_Import", nom_propre=lambda k: k.replace("/", "_"),
                              importer=lambda src, dest, force, cls: cls(dest + "/Modele.Modele"))
with TemporaryDirectory() as dossier:
    registre = Path(dossier) / "assets_ue.json"
    registre.write_text('{"armes":{"armes/xd":"/Game/Perso/XD"}}')
    erreurs = []
    for _ in range(2):
        ramassage(carte, registre, sources, erreurs.append, print)
        reg = lire(registre)
        assert not erreurs and reg["armes"]["armes/xd"] == "/Game/Perso/XD"
        assert all(reg[k.split("/")[0]][k] for k in sources)
    carte.importer = lambda *args: None
    ramassage(carte, registre, sources, erreurs.append, print)
    assert len(erreurs) == len(sources) - 1 and lire(registre) == reg
print("Simulation OK, import répété et échec simulé avec conservation du registre.")
