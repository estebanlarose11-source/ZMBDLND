class_name Cat
extends RefCounted
## Le catalogue des modèles (data/assets.json, fait par tools/catalogue.py) : les scripts demandent un modèle par son
## id (« ville/taxi », « zombies3d/civil », « ph/Barrel_01 »…), jamais par son chemin.
## Chaque entrée : fichier, source, licence, auteur, taille du fichier (m), triangles, LOD, collision, qualité min.

static var _d := {}
static var _scenes := {}
static var missing: Array[String] = []       # ids demandés mais absents du catalogue (--check les liste)

static func _load() -> void:
	if not _d.is_empty(): return
	var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/assets.json"))
	_d = j if j is Dictionary else {}

## V1 : modèles écartés (couleurs unies de jouet, rendu « plastique » qui casse le réalisme) ; le jeu prend
## alors son repli (autre modèle ou objet construit). Voir tools/audit_sf.json.
const QUARANTAINE := ["rue/velo2", "magasin/terminal"]

static func has(id: String) -> bool:
	_load()
	return _d.has(id) and not QUARANTAINE.has(id) and ResourceLoader.exists(_d[id].fichier)

static func info(id: String) -> Dictionary:
	_load()
	return _d.get(id, {})

## Le chemin du fichier (pour ResourceLoader, ou un outil) ; "" si l'id n'existe pas.
static func path(id: String) -> String:
	_load()
	if not _d.has(id):
		if not missing.has(id):
			missing.append(id)
			push_warning("catalogue : id inconnu « %s »" % id)
		return ""
	return _d[id].fichier

static var load_us := 0                     # E4 : temps passé à charger les modèles (journal CHARGEMENT)
static var pbr_us := 0
static var used: Array[String] = []          # ids chargés, dans l'ordre (data/precharge.json, par --check)

static func scene(id: String) -> PackedScene:
	if not _scenes.has(id):
		var p := path(id)
		var t0 := Time.get_ticks_usec()
		_scenes[id] = load(p) if p != "" else null
		load_us += Time.get_ticks_usec() - t0
		used.append(id)
		if _scenes[id] and not OS.has_environment("ZB_SANS_PBR"):
			var t1 := Time.get_ticks_usec()
			Pbr.prepare(id, _scenes[id])           # V1 : matériaux Sketchfab remis à niveau (une fois)
			pbr_us += Time.get_ticks_usec() - t1
	return _scenes[id]

static func inst(id: String) -> Node3D:
	var ps := scene(id)
	return ps.instantiate() if ps else null

## Le premier id qui existe parmi plusieurs (ex. un modèle Poly Haven, sinon le mobilier du labo).
static func first(ids: Array) -> String:
	for id in ids:
		if has(id): return id
	return ""

static func ids(prefix := "") -> Array:
	_load()
	return _d.keys().filter(func(k): return k.begins_with(prefix))
