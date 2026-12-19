class_name Precharge
extends RefCounted
## E4 : le préchargement en parallèle. data/precharge.json (écrit par --check) liste, dans l'ordre du chargement, les
## modèles du catalogue et les matières que la construction du monde demande. Au lancement, on les demande tous au
## chargeur de Godot sur ses fils d'exécution : pendant que le fil principal construit le complexe, la ville… les
## fichiers suivants sont déjà lus et décodés. Les load() du jeu les reprennent tels quels (même ressource, même jeu).
## ZB_SANS_PRECHARGE=1 : sans, pour comparer.

const FILE := "res://data/precharge.json"
static var paths: Array = []
static var textures: Array[String] = []      # textures demandées par level.gd (L.tex), dans l'ordre

static func note(p: String) -> void:
	if not textures.has(p): textures.append(p)

static func start() -> int:
	if OS.has_environment("ZB_SANS_PRECHARGE"): return 0
	# en OpenGL (« PC léger »), les textures se créent sur le fil du rendu : rien à gagner, on charge comme avant
	if RenderingServer.get_current_rendering_method() == "gl_compatibility": return 0
	var j = JSON.parse_string(FileAccess.get_file_as_string(FILE)) if FileAccess.file_exists(FILE) else null
	if not (j is Dictionary): return 0
	paths.clear()
	for id in j.get("modeles", []):
		var p := Cat.path(id)
		if p != "" and ResourceLoader.exists(p): paths.append(p)
	for p in j.get("textures", []):
		if ResourceLoader.exists(p): paths.append(p)
	for n in j.get("matieres", []):
		var p := Mat.file(n)
		if ResourceLoader.exists(p): paths.append(p)
	for p in paths:
		ResourceLoader.load_threaded_request(p, "", true)
	return paths.size()

## Fin du chargement : on relâche le suivi des demandes (les ressources restent en mémoire tant que le jeu s'en sert).
static func finish() -> void:
	for p in paths:
		if ResourceLoader.load_threaded_get_status(p) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			ResourceLoader.load_threaded_get(p)
	paths.clear()

## --check : la liste, dans l'ordre où la construction l'a demandée.
static func write() -> void:
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify({"modeles": Cat.used, "textures": textures, "matieres": Mat.used}, "\t"))
