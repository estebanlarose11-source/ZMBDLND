"""Simule Content/Python/zmb_import_accueil.py avec un faux Unreal : rien n'est effacé, rien n'est posé deux fois,
une carte incomplète n'est jamais enregistrée. Python 3 seul."""
import json
import sys
import tempfile
import types
from pathlib import Path

ue = Path(__file__).resolve().parents[1]
projet = Path(tempfile.mkdtemp()) / "ZMBLAND"
(projet / "Content/ZMB/Cartes").mkdir(parents=True)
(projet / "Content/ZMB/Cartes/L_LaBreche.umap").write_bytes(b"carte")
(projet / "Saved").mkdir()
(projet / "Content/Python").symlink_to(ue / "ZMBLAND/Content/Python")
(projet / "Content/Data").mkdir()
for f in (ue / "ZMBLAND/Content/Data").glob("*.json"):
    (projet / "Content/Data" / f.name).write_bytes(f.read_bytes())
(projet.parent / "Import").symlink_to(ue / "Import")

assets, acteurs, messages, enregistrements, efface = {}, [], [], [], []


class Objet:
    """Objet du moteur : propriétés libres, méthodes neutres."""

    def __init__(self, chemin="", **p):
        self.chemin = chemin
        self.p = dict(p)

    def get_path_name(self):
        return self.chemin + "." + self.chemin.split("/")[-1]

    def get_name(self):
        return self.chemin.split("/")[-1]

    def get_editor_property(self, k):
        return self.p.get(k)

    def set_editor_property(self, k, v):
        self.p[k] = v


class Texture2D(Objet):
    def blueprint_get_size_x(self):
        return 4

    blueprint_get_size_y = blueprint_get_size_x


class SoundWave(Objet):
    pass


class Instance(Objet):
    def get_base_material(self):
        return Objet("/Game/ZMB/Materiaux/Maitres/M", blend_mode="BLEND_OPAQUE")


class StaticMesh(Objet):
    def set_material(self, i, m):
        self.p["static_materials"][i].p["material_interface"] = m

    def get_bounding_box(self):   # calibrage : x -> y Unreal, etc. Seule la cohérence compte ici
        v = types.SimpleNamespace
        return v(min=v(x=0, y=0, z=0), max=v(x=100., y=300., z=200.))


class Acteur(Objet):
    def __init__(self):
        super().__init__("/acteur")
        self.tags, self.nom = [], ""
        self.static_mesh_component = types.SimpleNamespace(set_static_mesh=lambda m: None,
                                                           set_collision_enabled=lambda m: None)

    def get_actor_label(self):
        return self.nom

    def set_actor_label(self, n):
        self.nom = n

    def get_component_by_class(self, c):
        return Objet()

    def __getattr__(self, k):
        if k.startswith(("set_", "get_")):
            return lambda *a: None
        raise AttributeError(k)


def slots(fichier):
    with open(fichier, "rb") as f:
        n = int.from_bytes(f.read(16)[12:], "little")
        f.read(4)
        js = json.loads(f.read(n))
    return [Objet(material_slot_name=m.get("name", "x"), material_interface=Instance("/Game/ZMB/x/" + m.get("name", "x")))
            for m in js.get("materials", [])]


def importer(taches):
    for t in taches:
        src, dest = t.p["filename"], t.p["destination_path"]
        nom = t.p.get("destination_name") or Path(src).stem
        cls = {".wav": SoundWave, ".glb": StaticMesh}.get(Path(src).suffix, Texture2D)
        o = cls(dest + "/" + nom)
        if cls is StaticMesh:
            o.p["static_materials"] = slots(src)
        assets[o.chemin] = o
        t.p["imported_object_paths"] = [o.chemin]


def dupliquer(a, b):
    assets[b] = StaticMesh(b, **assets[a].p)
    return assets[b]


def creer(nom, dossier, cls, fabrique):
    assets[dossier + "/" + nom] = Instance(dossier + "/" + nom, base_property_overrides=Objet())
    return assets[dossier + "/" + nom]


def param(mi, k, v):
    mi.p[k] = v
    return True


def poser(cls, lieu):
    acteurs.append(Acteur())
    return acteurs[-1]


class Libre(types.ModuleType):
    """Tout nom non décrit (énumérations, classes d'expressions) devient un objet quelconque."""

    def __getattr__(self, k):
        if k.startswith("__"):
            raise AttributeError(k)
        v = type(k, (), {"__init__": lambda self, *a, **kw: self.__dict__.update(kw)})
        for x in ("MOVABLE", "CANDELAS", "NO_COLLISION", "OK", "YES_NO", "YES", "NO", "TC_DEFAULT", "TC_NORMALMAP",
                  "TC_MASKS", "TEXTUREGROUP_UI", "BLEND_OPAQUE", "BLEND_MASKED"):
            setattr(v, x, x)
        setattr(self, k, v)
        return v


class Tache:
    def __init__(self, *a):
        pass

    def __enter__(self):
        return self

    def __exit__(self, *a):
        return False

    def make_dialog(self, x):
        pass

    def should_cancel(self):
        return False

    def enter_progress_frame(self, *a):
        pass


N = types.SimpleNamespace
u = Libre("unreal")
u.Texture2D, u.SoundWave, u.StaticMesh, u.MaterialInstanceConstant = Texture2D, SoundWave, StaticMesh, Instance
u.AssetImportTask = Objet
u.ScopedSlowTask = Tache
u.Name = str
u.log = u.log_warning = u.log_error = lambda m: None
u.Paths = N(project_dir=lambda: str(projet) + "/", project_content_dir=lambda: str(projet / "Content") + "/",
            project_saved_dir=lambda: str(projet / "Saved") + "/", convert_relative_path_to_full=lambda p: p)
u.AssetToolsHelpers = N(get_asset_tools=lambda: N(import_asset_tasks=importer, create_asset=creer))
u.EditorAssetLibrary = N(
    does_asset_exist=lambda p: p.split(".")[0] in assets, load_asset=lambda p: assets.get(p.split(".")[0]),
    does_directory_exist=lambda d: any(k.startswith(d + "/") for k in assets),
    list_assets=lambda d, recursive=True, include_folder=False: [k for k in assets if k.startswith(d + "/")],
    save_directory=lambda *a, **k: True, save_loaded_asset=lambda *a, **k: True, duplicate_asset=dupliquer,
    delete_directory=lambda d: efface.append(d))
u.MaterialEditingLibrary = N(
    set_material_instance_parent=lambda mi, m: None,
    set_material_instance_texture_parameter_value=param, set_material_instance_vector_parameter_value=param,
    set_material_instance_scalar_parameter_value=param,
    get_material_instance_texture_parameter_value=lambda mi, k: mi.p.get(k),
    get_scalar_parameter_names=lambda m: ["EchelleUV"], get_texture_parameter_names=lambda m: [],
    update_material_instance=lambda mi: None)
u.ZEditorOutils = N(attendre_compilation=lambda x: None)
monde = Objet("/Game/ZMB/Cartes/L_LaBreche")
partie, sales = [], []
u.EditorLevelLibrary = N(get_editor_world=lambda: monde, get_pie_worlds=lambda x: partie)
u.EditorLoadingAndSavingUtils = N(get_dirty_map_packages=lambda: sales)
u.EditorActorSubsystem, u.LevelEditorSubsystem = "acteurs", "niveaux"
u.get_editor_subsystem = lambda c: {
    "acteurs": N(get_all_level_actors=lambda: list(acteurs), spawn_actor_from_class=poser,
                 destroy_actor=lambda a: efface.append(a)),
    "niveaux": N(load_level=lambda c: True, save_current_level=lambda: enregistrements.append(len(acteurs)) or True),
}[c]
reponse = ["NO"]
u.EditorDialog = N(show_message=lambda titre, texte, *a: messages.append(texte) or reponse[0])
sys.modules["unreal"] = u
for chemin, cls in (("/Game/ZMB/Cartes/L_LaBreche", Objet), ("/Game/ZMB/Materiaux/Maitres/M_ZMB_Surface", Objet)):
    assets[chemin] = cls(chemin)
assets["/Engine/EngineResources/WhiteSquareTexture"] = Texture2D("/Engine/EngineResources/WhiteSquareTexture")
sys.path.insert(0, str(ue / "ZMBLAND/Content/Python"))
import zmb_import_accueil as leger   # noqa: E402

registre = projet / "Content/Data/assets_ue.json"
origine = registre.read_bytes()
rapport = projet / "Saved/ZMB_ACCUEIL.txt"

# 1. carte tronquée (plantage mémoire) : refus, rien n'est enregistré
acteurs += [Acteur() for _ in range(89)]
assert not leger.main() and not enregistrements and len(acteurs) == 89
assert "Carte incomplète" in rapport.read_text(encoding="utf-8")

# 2. carte complète : sas et trois lumières ajoutés, registre de Git intact, copie de sécurité faite
acteurs += [Acteur() for _ in range(1200)]
assert leger.main(), rapport.read_text(encoding="utf-8")
assert len(acteurs) == 89 + 1200 + 4 and enregistrements == [1293] and not efface
assert "9/9 surfaces PBR" in " ".join(sys.modules["zmb_import_carte"].journal)
assert registre.read_bytes() == origine
assert "/Game/ZMB/Butin/SM_Trousse" in assets and "/Game/ZMB/Butin/SM_Piles" in assets
assert assets["/Game/ZMB/Sons/S_Ventilation"].p.get("looping")
assert list((projet / "Saved/ZMB_Backups").rglob("L_LaBreche.umap"))
assert not any("_sol" in k for k in assets), "aucune arme ne doit être réimportée"

# 3. deuxième passage : rien de plus
nombre = len(assets)
assert leger.main() and len(acteurs) == 1293 and len(enregistrements) == 1 and len(assets) == nombre

# 4. partie en cours ou niveau non enregistré : refus
for liste in (partie, sales):
    liste.append(1)
    assert not leger.main() and len(enregistrements) == 1
    liste.clear()

# 5. l'import intégral demande avant de refaire une carte complète
tout = sys.modules["ZMB_TOUT_IMPORTER"]
assert tout.confirmer_complet(u.EditorAssetLibrary)          # projet neuf : pas de question
assets[tout.TEMOINS[1]] = StaticMesh(tout.TEMOINS[1])
assert not tout.confirmer_complet(u.EditorAssetLibrary)
reponse[0] = "YES"
assert tout.confirmer_complet(u.EditorAssetLibrary)
print("Import léger simulé : ajout, relance, carte incomplète, partie en cours et confirmation vérifiés")
