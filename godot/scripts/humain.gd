class_name Humain
extends Node3D
## Un humain vivant du jeu : Élise, Camille, Marc, Valcourt, Roussel, la pilote, Inès, Sami, Julien (cinématiques).
## Avatars réalistes (assets/humains, tools/humains.py, licence MIT) : gestes filmés sur de vrais acteurs, visage animé.
##  - la bouche suit ce qu'il dit (data/levres.json : une forme de bouche par son) ;
##  - il cligne des yeux, regarde le joueur (tête et regard), change d'expression (`humeur`).

const PERSOS := {
	"julien": "h", "marc": "h", "valcourt": "h", "roussel": "h", "sami": "h", "hubert": "h", "soldat": "h",
	"elise": "f", "camille": "f", "pilote": "f", "ines": "f", "lina": "f",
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
static var tous: Array = []             # ceux qui sont dans la scène
static var _levres := {}

var id := ""
var skel: Skeleton3D
var corps: MeshInstance3D
var ap: AnimationPlayer
var formes := {}                     # nom → numéro de la forme du visage
var humeur := "neutre"
var regarde = null                   # Vector3 : ce qu'il regarde (null : droit devant)
var geste := ""
var vise = null                      # Vector3 : il pointe son arme vers ce point (les deux bras)
var _vise_k := 0.0
var blesse := 0.0                    # à terre (0 à 1) : une main sur le ventre, l'autre au sol derrière lui, une jambe tendue
var arme: Node3D
var epaule := false                  # un fusil : crosse à l'épaule, l'autre main sous le canon
var lame = null                      # Vector3 : où pointe l'arme de corps à corps (sinon : la visée)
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

## Chapitre 2 : un personnage de plus à partir d'un corps du jeu (autres couleurs d'habits, autre taille) : nom → [corps, teinte des habits,
## taille, teinte de la tête].
const VARIANTES := {
	"kerven": ["hubert", Color(0.42, 0.5, 0.66), 1.02, Color(1.0, 0.95, 0.9)],
	"sv_a": ["ines", Color(0.95, 0.72, 0.5), 0.98, Color(1, 1, 1)], "sv_b": ["sami", Color(0.6, 0.75, 0.55), 1.0, Color(1, 0.96, 0.92)],
	"sv_c": ["camille", Color(0.55, 0.7, 0.95), 0.96, Color(0.92, 0.85, 0.8)], "sv_d": ["marc", Color(0.85, 0.55, 0.45), 1.01, Color(0.95, 0.88, 0.82)],
	"sv_e": ["sami", Color(0.8, 0.55, 0.4), 1.03, Color(0.82, 0.7, 0.62)],
}

static func existe(nom: String) -> bool:
	return VARIANTES.has(nom) or ResourceLoader.exists("res://assets/humains/%s.glb" % nom)

static func creer(nom: String) -> Humain:
	var h := Humain.new()
	h.id = nom
	h.name = "Humain_" + nom
	h._monter()
	return h

func _enter_tree() -> void: tous.append(self)
func _exit_tree() -> void: tous.erase(self)

func _monter() -> void:
	var va: Array = VARIANTES.get(id, [])
	var sc := load("res://assets/humains/%s.glb" % (va[0] if va else id)) as PackedScene
	var m: Node3D = sc.instantiate()
	if va: m.scale *= float(va[2])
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
	if va:                                            # ses habits à lui
		for i in corps.mesh.get_surface_count():
			var b := corps.mesh.surface_get_material(i) as BaseMaterial3D
			if b == null: continue
			var c := b.duplicate() as BaseMaterial3D
			var tete: bool = b.resource_name.ends_with("_head") or b.resource_name.ends_with("_opacity")
			c.albedo_color = b.albedo_color * (va[3] if tete else va[1])
			corps.set_surface_override_material(i, c)
	ap = AnimationPlayer.new()
	m.add_child(ap)
	ap.root_node = ap.get_path_to(m)
	var g: String = PERSOS.get(va[0] if va else id, "h")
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
	_vise_k = move_toward(_vise_k, 1.0 if vise is Vector3 else 0.0, dt * 4.5)
	_corriger.call_deferred()

func _corriger() -> void:
	if not is_inside_tree(): return
	_tourner_tete()
	if _vise_k > 0.01 and blesse < 0.05: _viser()
	if blesse > 0.05: _a_terre()
	if arme != null: _tenir_arme()
	# lire la pose après l'avoir changée fait croire au moteur qu'elle est déjà dessinée (bras baissés, arme dans le vide)
	if arme != null or blesse > 0.05 or _vise_k > 0.01 or _tete.length() >= 0.004: skel.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)

## L'arme suit la main : canon vers la cible quand il vise, sinon dans le prolongement de l'avant-bras.
func _tenir_arme() -> void:
	var h := _bp(skel.find_bone("Bip01 R Hand"))
	var f := _bp(skel.find_bone("Bip01 R Finger2"))
	var bras := (h - _bp(skel.find_bone("Bip01 R Forearm"))).normalized()
	var dir := bras.lerp(_but, G.smooth(_vise_k)).normalized()
	if lame is Vector3: dir = (lame as Vector3).normalized()
	var haut := Vector3.UP if absf(dir.y) < 0.92 else global_transform.basis.z
	arme.global_transform = Transform3D(Basis.looking_at(dir, haut), h.lerp(f, 0.75))

## Met une arme dans sa main droite (modèle du jeu, sans bras).
func armer(gun_id: String) -> void:
	if arme != null: return
	arme = Node3D.new()
	arme.top_level = true
	add_child(arme)
	var m: Dictionary = G.weapons.gun_instance(gun_id, false)
	arme.add_child(m.g)
	epaule = not gun_id in ["xd", "deagle", "scorpion", "kdw"]
	# la poignée au creux de la main : arrière bas de l'arme (repère de l'arme posée : canon vers -Z, centrée)
	var pg: Vector3 = m.a.rh if m.has("a") and m.a.has("rh") else Vector3(0.0, -0.035, absf(m.muzzle.z) * 0.62)
	m.g.position = -pg
	for g in m.g.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).layers = 4
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

## Une batte, une hache… : le manche dans la main, la tête de l'arme vers « lame ».
func armer_melee(id: String) -> void:
	if arme != null: return
	var n: Node3D = G.melee.modele(id)
	if n == null: return
	arme = Node3D.new()
	arme.top_level = true
	add_child(arme)
	arme.add_child(n)
	epaule = false
	n.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3.ZERO) * n.transform
	for g in n.find_children("*", "GeometryInstance3D", true, false): (g as GeometryInstance3D).layers = 4

## Les bras se tendent vers la cible, l'arme aussi, par-dessus le geste en cours.
var _but := Vector3.FORWARD
func _viser() -> void:
	var o := global_transform * Vector3(0, 1.42, 0)
	if vise is Vector3: _but = ((vise as Vector3) - o).normalized()
	var k := G.smooth(_vise_k)
	var rt := _but.cross(Vector3.UP).normalized()
	var main := o + _but * 0.5 - Vector3(0, 0.05, 0) + rt * 0.03
	for c in [["Bip01 R", 1.0], ["Bip01 L", -1.0]]:
		var ep := skel.find_bone(c[0] + " UpperArm"); var co := skel.find_bone(c[0] + " Forearm"); var ma := skel.find_bone(c[0] + " Hand")
		if ep < 0 or co < 0 or ma < 0: continue
		var tgt: Vector3 = main + rt * 0.035 * float(c[1])
		if epaule: tgt = o + _but * (0.27 if c[1] > 0.0 else 0.54) + rt * (0.13 if c[1] > 0.0 else 0.06) - Vector3(0, 0.08, 0)
		var a := _bp(ep); var b := _bp(co); var h := _bp(ma)
		var l1 := a.distance_to(b); var l2 := b.distance_to(h)
		var v := tgt - a
		var d := clampf(v.length(), 0.1, (l1 + l2) * 0.985)
		var dir := v.normalized()
		var x := (d * d + l1 * l1 - l2 * l2) / (2.0 * d)
		var hh := sqrt(maxf(0.0, l1 * l1 - x * x))
		var pole: Vector3 = Vector3.DOWN + rt * float(c[1]) * 0.45
		pole = (pole - dir * pole.dot(dir)).normalized()
		_diriger(ep, co, a + dir * x + pole * hh, k)
		_diriger(co, ma, a + dir * d, k)

func _a_terre() -> void:
	var g := global_transform.basis.orthonormalized()
	var sol := global_position.y + 0.52 * g.y.y - 0.13
	var bas := func(p: Vector3) -> Vector3: return Vector3(p.x, sol, p.z)
	for c in [["Bip01 R", false], ["Bip01 L", true]]:
		var ep := skel.find_bone(c[0] + " UpperArm"); var co := skel.find_bone(c[0] + " Forearm"); var ma := skel.find_bone(c[0] + " Hand")
		if ep < 0 or co < 0 or ma < 0: continue
		var a := _bp(ep)
		var arriere := Vector3(-g.z.x, 0, -g.z.z).normalized()
		var cote := (Vector3(a.x, 0, a.z) - Vector3(global_position.x, 0, global_position.z))
		cote = (cote - arriere * cote.dot(arriere)).normalized()
		var but: Vector3 = _bp(skel.find_bone("Bip01 Spine1")) + g.z * 0.17 - cote * 0.03 if c[1] else bas.call(a) + arriere * 0.16 + cote * 0.2 + Vector3.UP * 0.06
		_plier(ep, co, ma, but, arriere + cote * 0.8 if not c[1] else cote + Vector3.DOWN * 0.4, blesse)
	for c in [["Bip01 R", 0.86, 0.06], ["Bip01 L", 0.5, 0.05]]:      # une jambe tendue, l'autre genou levé
		var cu := skel.find_bone(c[0] + " Thigh"); var mo := skel.find_bone(c[0] + " Calf"); var pi := skel.find_bone(c[0] + " Foot")
		if cu < 0 or mo < 0 or pi < 0: continue
		var a := _bp(cu)
		var av := Vector3(g.z.x, 0, g.z.z).normalized()
		_plier(cu, mo, pi, bas.call(a) + av * float(c[1]) + Vector3.UP * (0.09 + float(c[2])), Vector3.UP, blesse)

## Deux os (bras ou jambe) : le bout arrive sur « but », le pli va vers « pole ».
func _plier(ep: int, co: int, ma: int, but: Vector3, pole: Vector3, k: float) -> void:
	var a := _bp(ep); var b := _bp(co); var h := _bp(ma)
	var l1 := a.distance_to(b); var l2 := b.distance_to(h)
	var v := but - a
	var d := clampf(v.length(), 0.1, (l1 + l2) * 0.985)
	var dir := v.normalized()
	var x := (d * d + l1 * l1 - l2 * l2) / (2.0 * d)
	var p := (pole - dir * pole.dot(dir)).normalized()
	_diriger(ep, co, a + dir * x + p * sqrt(maxf(0.0, l1 * l1 - x * x)), k)
	_diriger(co, ma, a + dir * d, k)

func _bp(i: int) -> Vector3:
	return skel.global_transform * skel.get_bone_global_pose(i).origin

## Tourne l'os « b » pour que l'os suivant arrive sur « but » (fondu k).
func _diriger(b: int, enfant: int, but: Vector3, k: float) -> void:
	var inv := skel.global_transform.affine_inverse()
	var g := skel.get_bone_global_pose(b)
	var de := (skel.get_bone_global_pose(enfant).origin - g.origin).normalized()
	var vers := (inv * but - g.origin).normalized()
	if de.length() < 0.5 or vers.length() < 0.5: return
	var q := Quaternion.IDENTITY.slerp(Quaternion(de, vers), k)
	var pa := skel.get_bone_parent(b)
	var pb := skel.get_bone_global_pose(pa).basis.orthonormalized() if pa >= 0 else Basis.IDENTITY
	skel.set_bone_pose_rotation(b, (pb.inverse() * (Basis(q) * g.basis.orthonormalized())).get_rotation_quaternion())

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
