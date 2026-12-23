class_name Precharge
extends RefCounted
## E4 : le préchargement en parallèle. data/precharge.json (écrit par --check) liste, dans l'ordre du chargement, les
## modèles du catalogue et les matières que la construction du monde demande. Au lancement, on les demande tous au
## lecteur de fichiers, sur un fil à part : pendant que le fil principal construit le complexe, la ville… les
## fichiers suivants sont déjà lus.
## ZB_SANS_PRECHARGE=1 : sans, pour comparer.

const FILE := "res://data/precharge.json"
static var paths: Array = []
static var textures: Array[String] = []      # textures demandées par level.gd (L.tex), dans l'ordre

static func note(p: String) -> void:
	if not textures.has(p): textures.append(p)

static func start(chapitre := 1) -> int:
	if OS.has_environment("ZB_SANS_PRECHARGE"): return 0
	# en OpenGL (« PC léger »), les textures se créent sur le fil du rendu : rien à gagner, on charge comme avant
	Flux.lire_index()
	if Flux.debut > 0:                       # le jeu installé : son fichier est rangé dans l'ordre du lancement, on le lit d'un trait
		_stop = false; _fil = Thread.new(); _fil.start(_trait.bind([[0, Flux.debut]] if chapitre == 1 else Flux.suite))
		return 1
	if chapitre != 1 or RenderingServer.get_current_rendering_method() == "gl_compatibility": return 0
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
	# Lecture seule, sur un fil à part : le système garde les fichiers en mémoire et les load() du jeu ne touchent plus
	# le disque. (Avant : load_threaded_request sur les mêmes ressources que les load() du fil principal. Les deux
	# s'attendaient parfois l'un l'autre et le jeu restait figé sur l'écran de chargement.)
	_stop = false
	_fil = Thread.new()
	_fil.start(_lire.bind(paths.duplicate()))
	return paths.size()

static var _fil: Thread
static var _stop := false

static func _trait(l: Array) -> void:
	var f := FileAccess.open(OS.get_executable_path().get_basename() + ".pck", FileAccess.READ)
	if f == null: f = FileAccess.open(Flux.dossier().path_join("TheLastBreath.pck"), FileAccess.READ)
	if f == null: return
	for r in l:
		f.seek(int(r[0]))
		while not _stop and f.get_position() < int(r[1]): f.get_buffer(1 << 21)

static func _lire(l: Array) -> void:
	for p in l:
		if _stop: return
		var q := String(p)
		if FileAccess.file_exists(q + ".import"):
			var c := ConfigFile.new()
			if c.load(q + ".import") == OK: q = c.get_value("remap", "path", q)
		var f := FileAccess.open(q, FileAccess.READ)
		if f == null: continue
		while not _stop and f.get_position() < f.get_length():
			f.get_buffer(1 << 20)

## Fin du chargement.
static func finish() -> void:
	_stop = true
	if _fil and _fil.is_started(): _fil.wait_to_finish()
	_fil = null
	paths.clear()

## --check : la liste, dans l'ordre où la construction l'a demandée.
static func write() -> void:
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify({"modeles": Cat.used, "textures": textures, "matieres": Mat.used}, "\t"))
