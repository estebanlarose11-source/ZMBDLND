extends Node3D
## Les deux mains de Julien quand il ne tient plus son arme (G.mains) : il fouille un meuble, cloue une planche, se
## soigne. L'arme descend, les bras se tendent et travaillent ; ils suivent la caméra comme l'arme en main.
## Modèle : les bras du corps de Julien (assets/humains/bras.glb), pliés par le calcul (épaule, coude, main, doigts).

const FOV := 62.0
var k := 0.0                            # 0 = rangées, 1 = devant soi
var geste := "fouille"                  # fouille | planche | soin
var force := ""                         # photos : geste imposé
var _t := 0.0
var _sk: Skeleton3D
var _os := {}
var _repos: Array[Transform3D] = []
var _marteau: Node3D
var _bande: MeshInstance3D
var _arme: Node3D                       # l'arme de corps à corps tenue (melee.gd)
var _arme_id := ""
var _sang: StandardMaterial3D

func _ready() -> void:
	if not ResourceLoader.exists("res://assets/humains/bras.glb"): return
	var m: Node3D = load("res://assets/humains/bras.glb").instantiate()
	add_child(m)
	m.position = Vector3(0, -1.70, 0.06)            # les épaules sous les yeux
	m.rotation.y = PI
	_sk = m.find_children("*", "Skeleton3D", true, false)[0]
	for c in ["L", "R"]:
		for o in ["UpperArm", "Forearm", "Hand", "Finger0", "Finger01", "Finger02", "Finger1", "Finger11", "Finger12", "Finger2", "Finger21", "Finger22",
				"Finger3", "Finger31", "Finger32", "Finger4", "Finger41", "Finger42"]:
			_os[c + o] = _sk.find_bone("Bip01 %s %s" % [c, o])
	for i in _sk.get_bone_count(): _repos.append(_sk.get_bone_rest(i))
	for g in m.find_children("*", "MeshInstance3D", true, false):
		g.layers = 2
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.extra_cull_margin = 3.0
		for s in g.mesh.get_surface_count():
			var mt: BaseMaterial3D = g.mesh.surface_get_material(s).duplicate()
			mt.cull_mode = BaseMaterial3D.CULL_DISABLED
			mt.use_fov_override = true; mt.fov_override = FOV
			mt.use_z_clip_scale = true; mt.z_clip_scale = 0.15
			g.set_surface_override_material(s, mt)
	# le marteau (la masse du jeu, à la taille d'un marteau) et le rouleau de bande
	if Cat.has("ph/sledgehammer_01"):
		_marteau = Node3D.new()
		_sk.add_child(_marteau)
		var o: Node3D = Cat.inst("ph/sledgehammer_01")
		_marteau.add_child(o)
		var bb := _boite(o)
		var ax := bb.size.max_axis_index()
		var ech: float = 0.27 / bb.size[ax]
		var axe := Vector3.ZERO; axe[ax] = 1.0
		# la tête en haut : le côté le plus lourd de la boîte (le centre des sommets)
		if _centre(o)[ax] < bb.get_center()[ax]: axe = -axe
		var q := Quaternion(axe, Vector3.UP) if axe.dot(Vector3.UP) > -0.99 else Quaternion(Vector3.RIGHT, PI)
		o.transform = Transform3D(Basis(q).scaled(Vector3.ONE * ech), Vector3.ZERO)
		var bas: Vector3 = o.transform * (bb.get_center() - axe * bb.size[ax] * 0.5)
		o.position -= bas + Vector3(0, 0.06, 0)
		_objet(_marteau)
	_bande = MeshInstance3D.new()
	var cy := CylinderMesh.new(); cy.top_radius = 0.026; cy.bottom_radius = 0.026; cy.height = 0.07; cy.radial_segments = 32
	_bande.mesh = cy
	var bm := StandardMaterial3D.new(); bm.albedo_color = Color(0.82, 0.8, 0.74); bm.roughness = 1.0
	_bande.material_override = bm
	_sk.add_child(_bande)
	_objet(_bande)
	visible = false

func _boite(o: Node3D) -> AABB:
	var r := AABB(); var un := false
	for g in o.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = _rel(g, o) * g.get_aabb()
		r = r.merge(b) if un else b
		un = true
	return r

func _rel(n: Node3D, o: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	while n != o: t = n.transform * t; n = n.get_parent()
	return t

func _centre(o: Node3D) -> Vector3:
	var s := Vector3.ZERO; var n := 0
	for g in o.find_children("*", "MeshInstance3D", true, false):
		var t := _rel(g, o)
		for v in g.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]: s += t * v; n += 1
	return s / maxf(1.0, n)

## Même champ de vision que les bras, jamais dans les murs, sans ombre.
func _objet(r: Node3D) -> void:
	var l: Array = r.find_children("*", "MeshInstance3D", true, false)
	if r is MeshInstance3D: l.append(r)
	for g in l:
		g.layers = 2; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.visibility_range_end = 0.0
		for s in g.mesh.get_surface_count():
			var src = g.get_active_material(s)
			if not src is BaseMaterial3D: continue
			var mt: BaseMaterial3D = src.duplicate()
			mt.use_fov_override = true; mt.fov_override = FOV
			mt.use_z_clip_scale = true; mt.z_clip_scale = 0.15
			if g.material_override: g.material_override = mt
			else: g.set_surface_override_material(s, mt)

func tick(dt: float) -> void:
	if _sk == null: return
	if G.mode in ["cine", "fin", "title"] or G.za("vue3"): visible = false; k = 0.0; return      # rien devant la caméra des scènes
	var P = G.player
	var on := force != ""
	var voulu := force
	if on: pass
	elif G.mode == "play" and P.hold_k > 0.0:
		on = true; voulu = "planche" if String(P.hold_id).begins_with("barri") else "fouille"
	elif G.mode == "play" and G.bowling and G.bowling.pistes.tenue >= 0:
		on = true; voulu = "boule"
	elif G.mode == "play" and P.heal_left > 0.0 and not G.inp.fire and not G.inp.ads:
		on = true; voulu = "soin"
	var vite := 1.0
	if G.melee and G.melee.montree():
		if not on: on = true; voulu = "melee"; vite = 3.2 if not G.melee.en_main else 1.6
	if on and voulu != geste and k > 0.0: on = false; vite = 2.0          # on range d'abord ce qu'on tient
	elif on: geste = voulu
	k = move_toward(k, 1.0 if on else 0.0, dt * (4.2 if on else 5.0) * vite)
	visible = k > 0.0
	if not visible: _t = 0.0; return
	_t += dt
	var e := G.smooth(k)
	for i in _sk.get_bone_count(): _sk.set_bone_pose(i, _repos[i])
	if _arme: _arme.visible = geste == "melee"
	if geste == "melee": _tient_arme(e)
	else: for c in ["L", "R"]:
		var s := 1.0 if c == "R" else -1.0
		var p := _t * 1.0 + (0.0 if c == "R" else 2.1)
		var but: Vector3; var av := Vector3(-0.25 * s, -0.35, -1.0); var paume := Vector3(-0.35 * s, -1.0, 0.1); var pli := 0.35
		match geste:
			"planche":
				if c == "R":                 # il frappe : on lève, on abat
					var f := fposmod(_t * 1.55, 1.0)
					var a := G.smooth(f / 0.62) if f < 0.62 else 1.0 - pow((f - 0.62) / 0.38, 2.0)
					but = Vector3(0.17, -0.20 + a * 0.20, -0.50 + a * 0.13); av = Vector3(-0.2, 0.25 + a * 0.9, -1.0); paume = Vector3(-1, -0.1, 0); pli = 1.15
				else:                        # l'autre main tient la planche
					but = Vector3(-0.18, -0.20, -0.52); av = Vector3(0.35, 0.35, -1.0); paume = Vector3(0.1, -0.35, -1.0); pli = 0.45
			"soin":
				var tour := _t * 5.0
				but = Vector3(0.10 + 0.05 * cos(tour), -0.13 + 0.05 * sin(tour), -0.42) if c == "R" else Vector3(-0.07, -0.17, -0.44)
				av = Vector3(-0.9 * s, 0.05, -0.6); paume = Vector3(0, -0.6, 1.0) if c == "L" else Vector3(-0.3, -1.0, 0.3); pli = 0.75
			"boule":                         # la boule portée à deux mains ; l'élan la ramène en arrière, à une main
				var w := G.smooth(G.bowling.pistes.elan)
				if c == "R":
					but = Vector3(0.13, -0.33, -0.44).lerp(Vector3(0.34, -0.42, -0.20), w) + Vector3(0, 0.006 * sin(_t * 2.0), 0)
					av = Vector3(-0.2, 0.05, -1.0).lerp(Vector3(0.0, -0.75, -0.6), w); paume = Vector3(-0.15, 1.0, 0.1).lerp(Vector3(0.0, 0.5, -1.0), w); pli = 0.55
				else:
					but = Vector3(-0.09, -0.27, -0.46).lerp(Vector3(-0.22, -0.30, -0.52), w); av = Vector3(0.45, 0.1, -1.0); paume = Vector3(1.0, 0.15, 0.1); pli = 0.5
			_:                               # il écarte, soulève, cherche au fond : chaque main à son rythme
				var av1 := sin(p * 2.3) * 0.5 + sin(p * 3.7 + 1.0) * 0.28
				but = Vector3((0.15 + 0.05 * sin(p * 1.7)) * s, -0.20 + 0.045 * maxf(0.0, sin(p * 2.9)), -0.50 - 0.06 * av1)
				av = Vector3((-0.22 + 0.25 * sin(p * 1.9)) * s, 0.12 + 0.16 * sin(p * 2.9), -1.0)
				pli = 0.42 + 0.3 * sin(p * 4.1)
		var bas := Vector3(0.24 * s, -0.62, -0.18)
		_bras(c, s, bas.lerp(but, e), av.normalized(), paume.normalized(), pli)

	if _marteau: _marteau.visible = geste == "planche"
	_porter_boule(e)
	_bande.visible = geste == "soin"

var _boule: Node3D
var _boule_id := -1
func _porter_boule(e: float) -> void:
	var on := geste == "boule"
	if _boule: _boule.visible = on
	if not on: return
	var i: int = maxi(0, G.bowling.pistes.tenue)
	if i != _boule_id:
		_boule_id = i
		if _boule: _boule.queue_free()
		_boule = Node3D.new(); add_child(_boule)
		var n: Node3D = load("res://assets/bowling/boule%d.glb" % (i + 1)).instantiate()
		n.position.y = -0.108; _boule.add_child(n)
		_objet(_boule)
	var w := G.smooth(G.bowling.pistes.elan)
	var p := Vector3(0.06, -0.205, -0.56).lerp(Vector3(0.33, -0.36, -0.36), w)
	_boule.position = Vector3(0.1, -0.8, -0.3).lerp(p, e); _boule.rotation = Vector3(0.9 - w * 1.4, 0.4, 0.2)

## L'arme de corps à corps, à sa place dans la vue, et les mains dessus.
## Le sang sur l'arme de corps à corps.
func sang() -> StandardMaterial3D:
	if _sang == null:
		_sang = StandardMaterial3D.new()
		_sang.albedo_color = Color(0.22, 0.008, 0.006, 0.0); _sang.roughness = 0.2; _sang.metallic_specular = 0.8
		_sang.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_sang.albedo_texture = _taches(); _sang.uv1_triplanar = true; _sang.uv1_scale = Vector3.ONE * 3.4
		_sang.use_fov_override = true; _sang.fov_override = FOV; _sang.use_z_clip_scale = true; _sang.z_clip_scale = 0.15
	return _sang

func _tient_arme(e: float) -> void:
	var M = G.melee
	var a: String = M.coup.arme if M.coup != null else M.arme
	if a != _arme_id:
		if _arme: _arme.queue_free()
		_arme_id = a
		_arme = Node3D.new(); _sk.add_child(_arme)
		var m: Node3D = M.modele(a)
		if m: _arme.add_child(m)
		_objet(_arme)
		for g in _arme.find_children("*", "MeshInstance3D", true, false): g.material_overlay = sang()
	_sang.albedo_color.a = M.sang * 0.95
	var r: Array = M.pose()
	var B: Basis = r[1]
	var p: Vector3 = Vector3(0.3, -0.75, -0.25).lerp(r[0], e)
	var v := (global_transform.affine_inverse() * _sk.global_transform).affine_inverse()
	var ku := 1.0 / maxf(_sk.global_transform.basis.get_scale().x, 1e-4)
	_arme.transform = Transform3D((v.basis.orthonormalized() * B).scaled(Vector3.ONE * ku), v * p)
	var u := B.y; var av := -B.z; var A: Dictionary = M.ARMES[a]
	if a == "aspire":
		Aspire.plein(_arme, M.sac / M.SAC)
		_pose_main("R", 1.0, p, (u + B.z * 0.1).normalized(), -B.x, 1.25)
		_pose_main("L", -1.0, p + B * Vector3(-0.030, 0.335, 0.075), (B * Vector3(0.12, 0.42, 0.90)).normalized(), B.x, 1.45)
		return
	if a == "tronco":
		_pose_main("R", 1.0, p + B * Vector3(0, 0, 0.0), (u - av * 0.25).normalized(), -B.x if B.x.x > 0 else B.x, 1.15)
		_pose_main("L", -1.0, p + B * Vector3(-0.015, 0.335, 0.165), (B * Vector3(0.45, 0.9, 0.0)).normalized(), av, 1.45)
		return
	_pose_main("R", 1.0, p, av, u.cross(av), 1.5)
	if A.has("g2"):                                # la main gauche glisse vers l'autre quand on arme le coup
		var g2: float = A.g2
		if u.z > -0.3: g2 = lerpf(g2, 0.10 * signf(g2), clampf((u.z + 0.3) / 0.4, 0.0, 1.0))
		if g2 > 0.0 and p.z + u.z * g2 < -0.60: g2 = maxf(0.09, (-0.60 - p.z) / u.z)          # à portée de bras
		_pose_main("L", -1.0, p + u * g2, av, -u.cross(av), 1.5)
	else: _bras("L", -1.0, Vector3(-0.30, -0.62, -0.22), Vector3(-0.1, -0.2, -1).normalized(), Vector3(0.3, -1, 0).normalized(), 0.6)

## La main fermée autour d'un manche qui passe en « p ».
func _pose_main(c: String, s: float, p: Vector3, av: Vector3, paume: Vector3, pli: float) -> void:
	_bras(c, s, p - av * 0.078 - paume * 0.032, av, paume, pli)

static func _taches() -> ImageTexture:
	var n := FastNoiseLite.new(); n.seed = 7; n.frequency = 0.05; n.fractal_octaves = 5; n.fractal_gain = 0.62
	var im := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var a := clampf((n.get_noise_2d(x, y) - 0.02) * 4.0, 0.0, 1.0)
			im.set_pixel(x, y, Color(1, 1, 1, a))
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

## Le creux de la main : entre le poignet et le milieu des doigts, côté paume.
func _tenir(o: Node3D, c: String, axe: Vector3, av: Vector3, paume: Vector3) -> void:
	var ku := 1.0 / maxf(_sk.global_transform.basis.get_scale().x, 1e-4)       # le squelette est en centimètres
	var p := _pos(c + "Hand").lerp((_pos(c + "Finger2") + _pos(c + "Finger3")) * 0.5, 0.92) + paume * 0.034 * ku
	var y := axe if c == "R" else -axe               # vers le pouce
	var x := y.cross(av).normalized()
	o.transform = Transform3D(Basis(x, y, x.cross(y)).scaled(Vector3.ONE * ku), p)

func _pos(n: String) -> Vector3: return _sk.get_bone_global_pose(_os[n]).origin

## Tourne l'os (repère du squelette) sans bouger son articulation.
func _tourne(n: String, q: Quaternion) -> void:
	var g := _sk.get_bone_global_pose(_os[n])
	_sk.set_bone_global_pose(_os[n], Transform3D(Basis(q) * g.basis, g.origin))

func _bras(c: String, s: float, but_cam: Vector3, av_cam: Vector3, paume_cam: Vector3, pli: float) -> void:
	var v := (global_transform.affine_inverse() * _sk.global_transform).affine_inverse()      # caméra → squelette
	var but := v * but_cam
	var av := (v.basis * av_cam).normalized(); var paume := (v.basis * paume_cam).normalized()
	var a := _pos(c + "UpperArm"); var b := _pos(c + "Forearm"); var h := _pos(c + "Hand")
	var l1 := a.distance_to(b); var l2 := b.distance_to(h)
	var manque := a.distance_to(but) - (l1 + l2) * 0.97
	if manque > 0.0:                               # trop loin : l'épaule avance (hors de l'image), la main arrive au but
		var g := _sk.get_bone_global_pose(_os[c + "UpperArm"])
		_sk.set_bone_global_pose(_os[c + "UpperArm"], Transform3D(g.basis, g.origin + (but - a).normalized() * minf(manque, (l1 + l2) * 0.35)))
		a = _pos(c + "UpperArm"); b = _pos(c + "Forearm"); h = _pos(c + "Hand")
	var d := clampf(a.distance_to(but), 0.12, (l1 + l2) * 0.985)
	var dir := (but - a).normalized()
	var x := (d * d + l1 * l1 - l2 * l2) / (2.0 * d)
	var pole := (v.basis * Vector3(0.75 * s, -1.0, 0.1)).normalized()
	pole = (pole - dir * pole.dot(dir)).normalized()
	var coude := a + dir * x + pole * sqrt(maxf(0.0, l1 * l1 - x * x))
	_tourne(c + "UpperArm", Quaternion((b - a).normalized(), (coude - a).normalized()))
	b = _pos(c + "Forearm"); h = _pos(c + "Hand")
	_tourne(c + "Forearm", Quaternion((h - b).normalized(), (a + dir * d - b).normalized()))
	# la main : doigts vers « av », paume vers « paume »
	h = _pos(c + "Hand")
	var f0 := (_pos(c + "Finger2") - h).normalized()
	var t0 := (_pos(c + "Finger1") - _pos(c + "Finger4"))              # du petit doigt vers l'index
	var n0 := (f0.cross(t0) * (-1.0 if c == "R" else 1.0)).normalized()     # la paume
	t0 = n0.cross(f0)
	paume = (paume - av * paume.dot(av)).normalized()
	var av2 := Basis(av, paume, av.cross(paume)); var de := Basis(f0, n0, f0.cross(n0))
	var r := (av2 * de.transposed()).get_rotation_quaternion()
	# l'avant-bras tourne avec la main (sinon la manche se tord au poignet), la main fait le reste
	var ax := (h - _pos(c + "Forearm")).normalized()
	var w := Vector3(r.x, r.y, r.z).dot(ax)
	var tw := Quaternion(ax.x * w, ax.y * w, ax.z * w, r.w)
	if tw.length_squared() > 0.0001:
		_tourne(c + "Forearm", tw.normalized())
		r = r * tw.normalized().inverse()
	_tourne(c + "Hand", r)
	var axe := av.cross(paume).normalized()
	for f in ["1", "2", "3", "4"]:
		var j := pli * (0.85 + 0.12 * int(f))
		_tourne(c + "Finger" + f, Quaternion(axe, j * 0.6))
		_tourne(c + "Finger" + f + "1", Quaternion(axe, j * 0.8))
		_tourne(c + "Finger" + f + "2", Quaternion(axe, j * 0.5))
	if c == "R" and geste == "planche" and _marteau: _tenir(_marteau, c, axe, av, paume)
	elif c == "R" and geste == "soin": _tenir(_bande, c, axe, av, paume)
	_tourne(c + "Finger01", Quaternion(axe, pli * 0.3))
