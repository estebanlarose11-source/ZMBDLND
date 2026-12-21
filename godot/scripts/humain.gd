class_name Humain
extends Node3D
## Un humain vivant du jeu : Élise, Camille, Marc, Valcourt, Roussel, la pilote, Inès, Sami, Julien (cinématiques).
## Avatars réalistes (assets/humains, tools/humains.py, licence MIT) : gestes filmés sur de vrais acteurs, visage animé.
##  - la bouche suit ce qu'il dit (data/levres.json : une forme de bouche par son) ;
##  - il cligne des yeux, regarde le joueur (tête et regard), change d'expression (`humeur`).

const PERSOS := {
	"julien": "h", "marc": "h", "valcourt": "h", "roussel": "h", "sami": "h", "soldat": "h",
	"elise": "f", "camille": "f", "pilote": "f", "ines": "f",
}
const HUMEURS := {
	"neutre": {}, "inquiet": {"inquiet": 0.55, "triste_g": 0.25, "triste_d": 0.25, "plisse_g": 0.1, "plisse_d": 0.1},
	"dur": {"fronce_g": 0.6, "fronce_d": 0.6, "plisse_g": 0.3, "plisse_d": 0.3},
	"triste": {"inquiet": 0.8, "triste_g": 0.5, "triste_d": 0.5, "yeux_b": 0.2},
	"sourire": {"sourire_g": 0.5, "sourire_d": 0.5, "plisse_g": 0.25, "plisse_d": 0.25},
	"peur": {"grand_g": 0.7, "grand_d": 0.7, "inquiet": 0.7, "bouche": 0.08},
	"rage": {"fronce_g": 0.9, "fronce_d": 0.9, "rage_g": 0.5, "rage_d": 0.5},
}
static var _libs := {}
static var _levres := {}

var id := ""
var skel: Skeleton3D
var corps: MeshInstance3D
var ap: AnimationPlayer
var formes := {}                     # nom → numéro de la forme du visage
var humeur := "neutre"
var regarde = null                   # Vector3 : ce qu'il regarde (null : droit devant)
var geste := ""
var _w := {}                         # poids actuels des formes
var _clin := 2.0
var _clin_t := -1.0
var _son: Node                       # le lecteur (AudioStreamPlayer ou 3D) de la réplique en cours
var _piste: Array = []               # formes de la bouche de la réplique : [t, forme, force]
var _t := 0.0
var _dur := 0.0
var _tete := Vector2.ZERO
var _oeil := Vector2.ZERO
var _oeil_t := 0.0
var _dehors := false

static func existe(nom: String) -> bool:
	return ResourceLoader.exists("res://assets/humains/%s.glb" % nom)

static func creer(nom: String) -> Humain:
	var h := Humain.new()
	h.id = nom
	h.name = "Humain_" + nom
	h._monter()
	return h

func _monter() -> void:
	var sc := load("res://assets/humains/%s.glb" % id) as PackedScene
	var m: Node3D = sc.instantiate()
	add_child(m)
	skel = m.find_children("*", "Skeleton3D", true, false)[0]
	corps = m.find_children("*", "MeshInstance3D", true, false)[0]
	corps.layers = 4
	corps.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	corps.custom_aabb = AABB(Vector3.ONE * -130.0, Vector3.ONE * 260.0)      # en centimètres, autour du bassin
	for i in corps.mesh.get_blend_shape_count():
		formes[String(corps.mesh.get_blend_shape_name(i))] = i
	for s in corps.mesh.get_surface_count():
		var mt := corps.mesh.surface_get_material(s) as BaseMaterial3D
		if mt == null or mt.has_meta("humain"): continue
		mt.set_meta("humain", true)
		var n := mt.resource_name
		if n.ends_with("_opacity") or mt.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS     # mèches et cils
			mt.cull_mode = BaseMaterial3D.CULL_DISABLED
			mt.roughness = 0.62
		elif n.ends_with("_head"):
			mt.subsurf_scatter_enabled = true
			mt.subsurf_scatter_strength = 0.22
			mt.subsurf_scatter_skin_mode = true
	ap = AnimationPlayer.new()
	m.add_child(ap)
	ap.root_node = ap.get_path_to(m)
	var g: String = PERSOS.get(id, "h")
	if not _libs.has(g): _libs[g] = _lib(g)
	ap.add_animation_library("", _libs[g])
	jouer("repos")
	ap.seek(randf() * 2.0)

static func _lib(g: String) -> AnimationLibrary:
	var s: Node = (load("res://assets/humains/anims_%s.glb" % g) as PackedScene).instantiate()
	var src: AnimationPlayer = s.find_children("*", "AnimationPlayer", true, false)[0]
	var l := AnimationLibrary.new()
	for n in src.get_animation_list():
		var a: Animation = src.get_animation(n)
		a.loop_mode = Animation.LOOP_NONE if n in ["saccroupir", "se_relever", "signe"] else Animation.LOOP_LINEAR
		l.add_animation(n, a)
	s.free()
	return l

## Joue un geste en fondu ; « v » = vitesse du geste.
func jouer(nom: String, fondu := 0.35, v := 1.0) -> void:
	if not ap.has_animation(nom): nom = "repos"
	if geste != nom:
		geste = nom
		ap.play(nom, fondu)
	ap.speed_scale = v

## Marche ou course à la vitesse réelle du corps (m/s) : les pieds ne glissent pas.
func marcher(v: float) -> void:
	if v < 0.15: jouer("repos")
	elif v < 2.1: jouer("marche", 0.3, clampf(v / 1.38, 0.5, 1.6))
	else: jouer("course", 0.3, clampf(v / 3.1, 0.7, 1.5))

## Il dit la réplique « ligne » : bouche et gestes. « lecteur » : le son déjà lancé (pour rester calé dessus).
func dire(ligne: String, dur: float, lecteur: Node = null, gestes := true) -> void:
	if _levres.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/levres.json")) if FileAccess.file_exists("res://data/levres.json") else {}
		_levres = j if j is Dictionary else {"": []}
	_piste = _levres.get(ligne, [])
	_son = lecteur
	_t = 0.0
	_dur = dur
	if gestes and geste in ["repos", "regarde", "nerveux", ""]:
		jouer({"dur": "parler_colere", "rage": "parler_colere", "inquiet": "parler_inquiet", "peur": "parler_inquiet"}.get(humeur, "parler"), 0.45)

func parle() -> bool:
	return _dur > 0.0 and _t < _dur

func taire() -> void:
	_dur = 0.0
	if geste.begins_with("parler"): jouer("repos", 0.6)

func _process(dt: float) -> void:
	if dt <= 0.0: return
	var cible: Dictionary = {}
	for k in HUMEURS.get(humeur, {}): cible[k] = HUMEURS[humeur][k]
	# la bouche
	var vit := 9.0
	if _dur > 0.0:
		_t += dt
		if is_instance_valid(_son) and _son.playing: _t = _son.get_playback_position() + AudioServer.get_time_since_last_mix()
		if _t >= _dur: taire()
		else:
			vit = 20.0
			var i := _piste.size() - 1
			while i >= 0 and float(_piste[i][0]) > _t + 0.04: i -= 1
			if i >= 0:
				cible["v_" + String(_piste[i][1])] = float(_piste[i][2])
				cible["bouche"] = maxf(cible.get("bouche", 0.0), 0.12 * float(_piste[i][2]))
	# les paupières
	_clin -= dt
	if _clin <= 0.0:
		_clin = randf_range(1.8, 5.5) if randf() > 0.15 else 0.28
		_clin_t = 0.0
	var ferme := 0.0
	if _clin_t >= 0.0:
		_clin_t += dt
		ferme = clampf(1.0 - absf(_clin_t - 0.07) / 0.07, 0.0, 1.0)
		if _clin_t > 0.15: _clin_t = -1.0
	# le regard et la tête
	var but := Vector2.ZERO
	if regarde is Vector3 and skel.is_inside_tree():
		var o := global_transform * Vector3(0, 1.62, 0)
		var d: Vector3 = global_transform.basis.orthonormalized().inverse() * ((regarde as Vector3) - o)
		but = Vector2(clampf(atan2(d.x, d.z), -1.15, 1.15), clampf(atan2(d.y, Vector2(d.x, d.z).length()), -0.5, 0.45))
		if absf(atan2(d.x, d.z)) > 2.1: but = Vector2.ZERO
	_tete = _tete.lerp(but * 0.72, 1.0 - exp(-4.5 * dt))
	_oeil_t -= dt
	if _oeil_t <= 0.0:
		_oeil_t = randf_range(0.5, 2.4)
		_oeil = Vector2(randf_range(-0.12, 0.12), randf_range(-0.07, 0.07))
	var r := (but - _tete) * 1.4 + _oeil
	cible["yeux_g" if r.x > 0.0 else "yeux_d"] = clampf(absf(r.x), 0.0, 0.7)
	cible["yeux_h" if r.y > 0.0 else "yeux_b"] = maxf(cible.get("yeux_h" if r.y > 0.0 else "yeux_b", 0.0), clampf(absf(r.y), 0.0, 0.5))
	for k in formes:
		var v: float = lerpf(_w.get(k, 0.0), cible.get(k, 0.0), 1.0 - exp(-vit * dt))
		_w[k] = v
		if k == "clin_g" or k == "clin_d": v = maxf(v, ferme)
		corps.set_blend_shape_value(formes[k], v)
	_tourner_tete.call_deferred()

## La tête et le cou se tournent vers ce qu'il regarde (par-dessus le geste).
func _tourner_tete() -> void:
	if _tete.length() < 0.004: return
	for e in [["Bip01 Neck", 0.4], ["Bip01 Head", 0.6]]:
		var b := skel.find_bone(e[0])
		if b < 0: continue
		var gl := skel.get_bone_global_pose(b)
		var inv := (skel.global_transform.basis.orthonormalized().inverse() * global_transform.basis.orthonormalized())
		var up := (inv * Vector3.UP).normalized()
		var dr := (inv * Vector3(cos(_tete.x), 0, -sin(_tete.x))).normalized()
		var q := Basis(up, _tete.x * e[1]) * Basis(dr, -_tete.y * e[1])
		var pa := skel.get_bone_parent(b)
		var pb := skel.get_bone_global_pose(pa).basis if pa >= 0 else Basis.IDENTITY
		skel.set_bone_pose_rotation(b, (pb.orthonormalized().inverse() * (q * gl.basis.orthonormalized())).get_rotation_quaternion())
