"""Télécharge les modèles Poly Haven du jeu en pleine qualité (glTF, textures 2K, CC0) et les importe.

Dans l'éditeur : Outils > Exécuter un script Python... > Content/Python/zmb_import_polyhaven.py
(ou `import zmb_import_polyhaven; zmb_import_polyhaven.main()`), puis relancer zmb_import_carte.py.

Les identifiants « ph/<nom> » (119 objets : caisses, bidons, lampes, barrières, mobilier…) et « hdri/<nom> » (2 ciels)
du registre Content/Data/assets_ue.json :
  1. téléchargés depuis api.polyhaven.com / dl.polyhaven.org dans unreal/Import/PolyHaven/<nom>/ (environ 1 Go la
     première fois ; taille et somme MD5 vérifiées ; ce qui est déjà là n'est pas retéléchargé ; dossier hors Git) ;
  2. importés dans /Game/ZMB/Environnement/PolyHaven/<Nom>/ : SM_ (Nanite si tous ses matériaux sont opaques ou
     masqués) ; les ciels en TextureCube ;
  3. inscrits dans le registre, à la place du modèle provisoire de la carte (/Game/ZMB/_Import/Modeles/…, textures
     réduites). Un chemin choisi à la main (un autre dossier) n'est jamais remplacé.
Les originaux ont le même repère que les modèles de la carte (vérifié sur wooden_crate_01, street_lamp_01,
metal_office_desk) : relancer zmb_import_carte.py les pose exactement aux mêmes places.
Journal : Saved/zmb_import_polyhaven.txt. main(reimporter=True) réimporte tout (sans retélécharger).
"""
import hashlib
import json
import os
import time
import urllib.request

import unreal

IMPORT = os.path.normpath(os.path.join(unreal.Paths.project_dir(), "..", "Import"))
CACHE = os.path.join(IMPORT, "PolyHaven")
DATA = os.path.join(unreal.Paths.project_content_dir(), "Data")
DEST = "/Game/ZMB/Environnement/PolyHaven"
PROVISOIRE = "/Game/ZMB/_Import/"
API = "https://api.polyhaven.com/files/"
RESOLUTION = "2k"

eal = unreal.EditorAssetLibrary
at = unreal.AssetToolsHelpers.get_asset_tools()
journal = []


def log(msg):
    journal.append(msg)
    unreal.log("ZMB Poly Haven : " + msg)


def avert(msg):
    journal.append("ATTENTION " + msg)
    unreal.log_warning("ZMB Poly Haven : " + msg)


def nom_propre(s):
    return "".join(p[:1].upper() + p[1:] for p in s.replace("-", "_").split("_") if p)


def lire(url):
    if not url.startswith(("https://api.polyhaven.com/", "https://dl.polyhaven.org/")):
        raise ValueError("adresse inattendue : " + url)
    for essai in range(2):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "zmbland-import"})
            with urllib.request.urlopen(req, timeout=25) as r:
                return r.read()
        except Exception:   # noqa: BLE001
            if essai == 1:
                raise
            time.sleep(2 + 3 * essai)
    return b""


def fichier_verifie(dossier, rel, meta):
    """Télécharge `rel` (dans `dossier`) s'il manque ou ne correspond pas ; renvoie son chemin."""
    p = os.path.normpath(os.path.join(dossier, rel))
    if not p.startswith(os.path.normpath(dossier) + os.sep):
        raise ValueError("chemin hors du dossier : " + rel)
    if os.path.isfile(p) and os.path.getsize(p) == meta["size"]:
        with open(p, "rb") as f:
            if hashlib.md5(f.read()).hexdigest() == meta["md5"]:
                return p
    corps = lire(meta["url"])
    if len(corps) != meta["size"] or hashlib.md5(corps).hexdigest() != meta["md5"]:
        raise ValueError("fichier abîmé : " + rel)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    with open(p, "wb") as f:
        f.write(corps)
    return p


def telecharger(nom, ciel):
    """Le glTF (et ses .bin et textures) ou le .hdr, dans CACHE/<nom>/ ; renvoie le fichier à importer."""
    dossier = os.path.join(CACHE, nom)
    fiche = os.path.join(dossier, "fiche.json")
    if os.path.isfile(fiche):
        with open(fiche, encoding="utf-8") as f:
            d = json.load(f)
    else:
        d = json.loads(lire(API + nom))
        os.makedirs(dossier, exist_ok=True)
        with open(fiche, "w", encoding="utf-8") as f:
            json.dump(d, f)
    if ciel:
        meta = d["hdri"][RESOLUTION]["hdr"]
        return fichier_verifie(dossier, meta["url"].split("/")[-1], meta)
    meta = d["gltf"][RESOLUTION]["gltf"]
    principal = fichier_verifie(dossier, meta["url"].split("/")[-1], meta)
    for rel, m in meta.get("include", {}).items():
        fichier_verifie(dossier, rel, m)
    with open(os.path.join(dossier, "LICENCE.txt"), "w", encoding="utf-8") as f:
        f.write("Poly Haven, CC0 1.0\nhttps://polyhaven.com/a/%s\nhttps://polyhaven.com/license\n" % nom)
    return principal


def importer(fichier, dossier, classe, reimporter):
    if not reimporter and eal.does_directory_exist(dossier):
        for p in eal.list_assets(dossier, recursive=True, include_folder=False):
            a = eal.load_asset(p)
            if isinstance(a, classe):
                return a
    t = unreal.AssetImportTask()
    t.set_editor_property("filename", fichier)
    t.set_editor_property("destination_path", dossier)
    t.set_editor_property("automated", True)
    t.set_editor_property("replace_existing", True)
    t.set_editor_property("save", True)
    at.import_asset_tasks([t])
    for p in t.get_editor_property("imported_object_paths") or []:
        a = eal.load_asset(p)
        if isinstance(a, classe):
            return a
    return None


def nanite(mesh):
    """Nanite pour un objet opaque ou masqué (le verre et les transparents restent en maillage classique)."""
    try:
        mats = [s.get_editor_property("material_interface") for s in mesh.get_editor_property("static_materials")]
        if not mats or not all(m and m.get_base_material().get_editor_property("blend_mode") in
                               (unreal.BlendMode.BLEND_OPAQUE, unreal.BlendMode.BLEND_MASKED) for m in mats):
            return False
        cfg = mesh.get_editor_property("nanite_settings")
        if not cfg.get_editor_property("enabled"):
            cfg.set_editor_property("enabled", True)
            mesh.set_editor_property("nanite_settings", cfg)
            eal.save_loaded_asset(mesh)
        return True
    except Exception as ex:   # noqa: BLE001
        avert("%s : Nanite non réglé (%s)" % (mesh.get_name(), ex))
        return False


def main(reimporter=False):
    import zmb_import_carte as carte
    journal.clear()
    chemin_reg = os.path.join(DATA, "assets_ue.json")
    with open(chemin_reg, encoding="utf-8") as f:
        reg = json.load(f)
    ids = [(g, k) for g in ("ph", "hdri") for k in sorted(reg.get(g, {}))]
    faits, echecs, gardes = 0, [], []
    pannes = 0
    with unreal.ScopedSlowTask(len(ids), "ZMBLAND : modèles Poly Haven") as tache:
        tache.make_dialog(True)
        for groupe, ident in ids:
            if tache.should_cancel():
                raise InterruptedError("Import Poly Haven annulé")
            nom = ident.split("/", 1)[1]
            tache.enter_progress_frame(1, nom)
            actuel = reg[groupe].get(ident, "")
            classe = unreal.TextureCube if groupe == "hdri" else unreal.StaticMesh
            if (actuel and not actuel.startswith(PROVISOIRE) and eal.does_asset_exist(actuel)
                    and isinstance(eal.load_asset(actuel), classe) and (not reimporter or not actuel.startswith(DEST + "/"))):
                gardes.append(ident)               # posé à la main ailleurs : on n'y touche pas
                continue
            ciel = groupe == "hdri"
            try:
                carte.trace_import("Poly Haven " + nom)
                fichier = telecharger(nom, ciel)
                pannes = 0
            except Exception as ex:   # noqa: BLE001
                echecs.append(nom)
                avert("%s : téléchargement impossible (%s)" % (nom, ex))
                if isinstance(ex, OSError):
                    pannes += 1
                    if pannes >= 3:
                        avert("Poly Haven suspendu après trois erreurs réseau. Relancer pour reprendre.")
                        break
                continue
            dossier = "%s/%s%s" % (DEST, "Ciels/" if ciel else "", nom_propre(nom))
            try:
                asset = importer(fichier, dossier, classe, reimporter)
            except Exception as exc:
                avert("%s : exception import (%s)" % (nom, exc))
                asset = None
            if asset is None:
                echecs.append(nom)
                avert("%s : import sans résultat (%s)" % (nom, fichier))
                continue
            n = False
            if not ciel and not carte.proteger_mesh(asset):
                n = nanite(asset)
            reg[groupe][ident] = asset.get_path_name().split(".")[0]
            faits += 1
            log("%s -> %s%s" % (ident, reg[groupe][ident], " (Nanite)" if n else ""))
    with open(chemin_reg, "w", encoding="utf-8") as f:
        json.dump(reg, f, ensure_ascii=False, indent="\t", sort_keys=True)
        f.write("\n")
    if gardes:
        log("déjà présents : " + ", ".join(gardes))
    if echecs:
        avert("%d échecs : %s (relancer le script : il reprend où il en était)" % (len(echecs), ", ".join(echecs)))
    log("%d sur %d importés ; relancer zmb_import_carte.py pour les poser dans la carte" % (faits, len(ids)))
    with open(os.path.join(unreal.Paths.project_saved_dir(), "zmb_import_polyhaven.txt"), "w", encoding="utf-8") as f:
        f.write("\n".join(journal) + "\n")
    return faits


if __name__ == "__main__":
    main()
