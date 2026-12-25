class_name Flux
extends Node
## Les textures en deux temps (tools/fluide.py) : le jeu démarre avec des versions de 256 points, et les grandes arrivent
## pendant le menu et la partie, les plus proches du joueur d'abord. Un fil lit le disque ; le fil principal ne fait
## qu'envoyer l'image prête à la carte graphique, un peu par image. Quand la place prévue est pleine, les plus loin
## redeviennent légères. Depuis l'éditeur (pas de data/hd.json) : rien à faire, tout est déjà en grand.

static var CASE := 12.0                    # le monde en cases : où sert chaque texture
const BUDGET := [800, 1100, 1800, 6000]           # Mo de grandes textures selon la qualité
const TOUJOURS := ["assets/armes", "assets/melee", "assets/game"]
## Les personnages bougent : tout de suite s'ils sont à l'écran ou pas loin, sinon quand il reste de la place.
const PERSOS := {"assets/humains": 40.0, "assets/zombies3d": 80.0}

static var index := {}                # texture → [fichier HD, place, octets, l, h, l légère, h légère, format, .ctex]
static var debut := 0                 # octets de TheLastBreath.pck lus au lancement, d'un seul trait
static var suite: Array = []           # chapitre 2 : les morceaux du paquet qu'il lit au lancement [de, à]
static var _lu := false

var T: Array = []                     # {tex, e, cases, d, hd, dem, sur}
var _par := {}                        # chemin → entrée de T
var _tour: Array = []                 # nœuds à regarder
var _mat_tex := {}                    # matière → textures suivies
var _i := 0
var _scan_t := 0.0
var _dist_i := 0
var octets := 0                       # grandes textures en place
var envois := 0
var _fil: Thread
var _verrou := Mutex.new()
var _feu := Semaphore.new()
var _dem: Array = []                  # demandes : [entrée, en grand ?]
var _pret: Array = []                 # réponses : [entrée, en grand ?, Image]
var _fin := false
var _q := -1
var _un_sur_deux := false
var _moy := 0.03
var _vulkan := RenderingServer.get_current_rendering_method() != "gl_compatibility"
var _dit := 2.0 if OS.has_environment("ZB_FLUX") else 0.0

static func dossier() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hd="): return a.substr(5)
	return OS.get_executable_path().get_base_dir()

static func lire_index() -> void:
	if _lu: return
	_lu = true
	if not FileAccess.file_exists("res://data/hd.json"): return
	var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/hd.json"))
	if j is Dictionary: index = j.textures; debut = int(j.debut); suite = j.get("suite", [])

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	lire_index()
	if index.is_empty(): set_process(false); return
	_suivre(index.size())
	_tour = [get_tree().root]
	_fil = Thread.new(); _fil.start(_lecteur, Thread.PRIORITY_LOW)

func _exit_tree() -> void:
	if _fil == null: return
	_fin = true; _feu.post(); _fil.wait_to_finish(); _fil = null

## Les textures déjà chargées par le jeu et pas encore suivies.
var _noms: Array = []
var _nom_i := -1
func _suivre(n: int) -> void:
	if _noms.is_empty(): _noms = index.keys()
	for _k in mini(n, _noms.size()):
		_nom_i = (_nom_i + 1) % _noms.size()
		var p: String = _noms[_nom_i]
		if _par.has(p) or not ResourceLoader.has_cached(p): continue
		var t := ResourceLoader.get_cached_ref(p) as Texture2D
		if t == null: continue
		var s := false
		for k in TOUJOURS: s = s or p.contains(k)
		var e := {"tex": t, "e": index[p], "cases": {}, "d": 6.0 if s else 9000.0, "hd": false, "dem": false, "sur": s}
		_taille(e)
		for k in PERSOS:
			if p.contains(k): e.perso = PERSOS[k]; e.d = PERSOS[k]
		_par[p] = e; T.append(e)

# ------------------------------------------------------------------ où sert chaque texture
func _matiere(m: Material) -> Array:
	if m == null: return []
	if _mat_tex.has(m): return _mat_tex[m]
	var l: Array = []
	if m is BaseMaterial3D:
		for k in BaseMaterial3D.TEXTURE_MAX: _note(l, m.get_texture(k))
	elif m is ShaderMaterial and m.shader:
		for u in m.shader.get_shader_uniform_list():
			var v = m.get_shader_parameter(u.name)
			if v is Texture2D: _note(l, v)
	_mat_tex[m] = l
	if m.next_pass: l.append_array(_matiere(m.next_pass))
	return l

func _note(l: Array, t: Texture2D) -> void:
	if t and _par.has(t.resource_path): l.append(_par[t.resource_path])

func _noeud(g: GeometryInstance3D) -> void:
	var ms: Array = [g.material_override, g.material_overlay]
	var mesh: Mesh = null
	if g is MeshInstance3D:
		mesh = g.mesh
		for k in g.get_surface_override_material_count(): ms.append(g.get_surface_override_material(k))
	elif g is MultiMeshInstance3D and g.multimesh: mesh = g.multimesh.mesh
	if mesh:
		for k in mesh.get_surface_count(): ms.append(mesh.surface_get_material(k))
	var l: Array = []
	for m in ms: l.append_array(_matiere(m))
	if l.is_empty(): return
	if l.any(func(e): return e.has("perso")):
		if g.is_visible_in_tree() and Vector2(g.global_position.x - G.player.x, g.global_position.z - G.player.z).length() < 60.0:
			for e in l: e.vu = Time.get_ticks_msec()
	var b := g.global_transform * g.get_aabb()
	var x0 := floori(b.position.x / CASE); var x1 := mini(floori(b.end.x / CASE), x0 + 40)
	var z0 := floori(b.position.z / CASE); var z1 := mini(floori(b.end.z / CASE), z0 + 40)
	for e in l:
		for x in range(x0, x1 + 1):
			for z in range(z0, z1 + 1): e.cases[Vector2i(x, z)] = true

func _regarder(us: int) -> void:
	var t0 := Time.get_ticks_usec()
	while _tour.size() > 0 and Time.get_ticks_usec() - t0 < us:
		var n = _tour.pop_back()
		if not is_instance_valid(n) or not n.is_inside_tree(): continue
		_tour.append_array(n.get_children())
		if n is GeometryInstance3D: _noeud(n)

# ------------------------------------------------------------------ le fil qui lit le disque
func _lecteur() -> void:
	var F := {}
	while true:
		_feu.wait()
		if _fin: return
		_verrou.lock()
		var q = _dem.pop_front()
		_verrou.unlock()
		if q == null: continue
		var im := _image(q[0], q[1], F)
		# Vulkan : l'envoi à la carte graphique se fait ici aussi, le jeu n'a plus qu'à échanger l'ancienne et la nouvelle
		var neuf := RenderingServer.texture_2d_create(im) if im and _vulkan else RID()
		_verrou.lock(); _pret.append([q[0], q[1], im, neuf]); _verrou.unlock()

func _image(t: Dictionary, grand: bool, F: Dictionary) -> Image:
	var e: Array = t.e
	var c := FileAccess.open(e[8], FileAccess.READ)
	if c == null: return null
	c.seek(52)
	var bas := c.get_buffer(c.get_length() - 52)
	if not grand: return Image.create_from_data(int(e[5]), int(e[6]), true, int(e[7]) as Image.Format, bas)
	var n := int(e[0])
	if not F.has(n): F[n] = FileAccess.open(dossier().path_join("TheLastBreath-hd%d.bin" % n), FileAccess.READ)
	var f: FileAccess = F[n]
	if f == null: return null
	f.seek(int(e[1]) + int(t.saut))
	var haut := f.get_buffer(int(t.o))
	if haut.size() != int(t.o): return null
	haut.append_array(bas)
	return Image.create_from_data(int(t.l), int(t.h), true, int(e[7]) as Image.Format, haut)

# ------------------------------------------------------------------ à chaque image
func _process(_dt: float) -> void:
	var menu: bool = G.mode != "play"
	if _dit > 0.0:                         # essais : ZB_FLUX=1
		_dit -= _dt
		if _dit <= 0.0: _dit = 2.0; print(Time.get_ticks_msec(), " ", bilan())
	if _q != int(G.settings.quality):      # autre qualité : les textures reviennent à la bonne taille
		_q = int(G.settings.quality)
		for e in T:
			if e.dem: continue
			if e.hd: octets -= int(e.o); e.hd = false
			_taille(e)
	_regarder(4000 if menu else 400)
	_scan_t -= _dt
	if _scan_t <= 0.0:
		_scan_t = 4.0 if menu else 9.0
		if _tour.is_empty(): _mat_tex.clear(); _tour = [get_tree().root]        # ce qui est apparu depuis
	_suivre(300 if menu else 25)
	_distances(400 if menu else 80)
	# envoyer à la carte graphique ce qui est prêt
	var reste := 12_000_000 if menu else (4_000_000 if _vulkan else 1_500_000)
	# en jeu : une grande texture toutes les deux images au plus, et jamais juste après une image déjà lente
	_un_sur_deux = not _un_sur_deux
	_moy = lerpf(_moy, _dt, 0.05)
	if not menu and (_un_sur_deux or _dt > _moy * 1.8): reste = 0
	while reste > 0:
		_verrou.lock(); var r = _pret.pop_front(); _verrou.unlock()
		if r == null: break
		var e: Dictionary = r[0]
		e.dem = false
		if r[1]: _attente -= int(e.o)
		if r[2] == null: e.d = 1e9; e.rate = true; continue
		var neuf: RID = r[3] if r[3].is_valid() else RenderingServer.texture_2d_create(r[2])
		RenderingServer.texture_replace(e.tex.get_rid(), neuf)
		RenderingServer.texture_set_size_override(e.tex.get_rid(), e.tex.get_width(), e.tex.get_height())
		e.hd = r[1]; octets += int(e.o) * (1 if r[1] else -1); envois += 1
		reste -= r[2].get_data_size() if menu else 1 << 30
	_demander()

func _distances(n: int) -> void:
	if T.is_empty(): return
	var p := Vector2(G.player.x, G.player.z) / CASE
	for _k in mini(n, T.size()):
		_dist_i = (_dist_i + 1) % T.size()
		var e: Dictionary = T[_dist_i]
		if e.sur: continue
		if e.has("perso"):
			e.d = 8.0 if Time.get_ticks_msec() - int(e.get("vu", -99999)) < 20000 else float(e.perso)
			continue
		var m := 1e6
		for c: Vector2i in e.cases:
			var d := p.distance_squared_to(Vector2(c) + Vector2(0.5, 0.5))
			if d < m: m = d
		e.d = sqrt(m) * CASE

var _voulues: Array = []               # [distance, n° dans T], la plus proche à la fin
var _loin: Array = []                 # en grand, la plus loin à la fin
var _tri := 0
var _attente := 0                     # octets demandés, pas encore en place

func _demander() -> void:
	_verrou.lock(); var n := _dem.size() + _pret.size(); _verrou.unlock()
	while n < 8:                                     # d'avance : le disque travaille même si les images tardent
		n += 1
		if not _une(): return

## Une demande ; faux s'il n'y a rien à faire.
func _une() -> bool:
	if Time.get_ticks_msec() > _tri:                 # le classement par distance, trois fois par seconde
		_tri = Time.get_ticks_msec() + (330 if G.mode != "play" else 900)
		_voulues.clear(); _loin.clear()
		for i in T.size():
			var e: Dictionary = T[i]
			if e.dem or e.has("rate"): continue
			if e.hd:
				if not e.sur: _loin.append([e.d, i])
			elif e.d < 5000.0: _voulues.append([-e.d, i])
		_voulues.sort(); _loin.sort()
	var max_o: int = BUDGET[clampi(int(G.settings.quality), 0, 3)] * 1048576
	if octets > max_o:
		if _loin.is_empty(): return false
		_ask(T[_loin.pop_back()[1]], false); return true
	if _voulues.is_empty(): return false
	var b: Dictionary = T[_voulues[-1][1]]
	if octets + int(b.o) + _attente <= max_o: _voulues.pop_back(); _ask(b, true); return true
	if not _loin.is_empty() and _loin[-1][0] > b.d + 15.0: _ask(T[_loin.pop_back()[1]], false); return true
	return false

## La taille utile selon la qualité : inutile d'envoyer du 4K à une image de 648 lignes (et c'est ce qui faisait des à-coups).
const COTE := [1024, 1024, 2048, 8192]
const COTE_ARMES := [1024, 2048, 4096, 8192]
const BLOC := {17: 8, 18: 16, 19: 16, 20: 8, 21: 16, 22: 16}
func _taille(t: Dictionary) -> void:
	var e: Array = t.e
	var l := int(e[3]); var h := int(e[4]); var saut := 0
	var c: int = (COTE_ARMES if t.sur else COTE)[clampi(int(G.settings.quality), 0, 3)]
	while maxi(l, h) > c and l / 2 > int(e[5]):
		saut += ((l + 3) / 4) * ((h + 3) / 4) * int(BLOC[int(e[7])]); l /= 2; h /= 2
	t.l = l; t.h = h; t.saut = saut; t.o = int(e[2]) - saut

func _ask(e: Dictionary, grand: bool) -> void:
	e.dem = true
	if grand:
		_taille(e); _attente += int(e.o)
	_verrou.lock(); _dem.append([e, grand]); _verrou.unlock()
	_feu.post()

## Tout ce qui est à moins de `d` mètres est-il net ? (essais)
func bilan(d := 30.0) -> String:
	var a := 0; var b := 0
	for e in T:
		if e.d <= d: a += 1; b += 1 if e.hd else 0
	return "FLUX %d textures suivies · %d/%d nettes à moins de %d m · %d Mo en grand" % [T.size(), b, a, int(d), octets / 1048576]
