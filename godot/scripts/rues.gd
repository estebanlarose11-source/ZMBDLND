class_name Rues
extends Node3D
## R2 : le sol de la ville réaliste. Le plan vient de tools/rues.py (tiré une fois du modèle « Low Poly City v2 », dont on
## ne garde plus que les maisons en attendant R2 c) :
##  - assets/rues/sol.glb : les trottoirs et les parcelles (dalles 12 cm au-dessus de la chaussée, avec leurs trous pour
##    les bâtiments de 14 bis, la maison et le camp de campagne.gd, la bouche de métro) et les bordures en granit ;
##  - assets/rues/sol.png : la carte du sol (pelouse, allée, distance au bord de la chaussée des deux côtés) ;
##  - la chaussée : un plan à y = 0 (shaders/route.gdshader), en 16 morceaux.
## floor_y(x, z) : la hauteur du sol (le joueur et les zombies montent sur les trottoirs).

const H := 0.12
const BOX := Rect2(-110.0, 17.0, 280.0, 205.0)
const RES := 4.0                                  # pixels de la carte par mètre
## milieu des rues (le plan) : nord-sud en x, est-ouest en z
const AX := Vector3(-31.0, 29.0, 89.0)
const AZ := Vector3(25.0, 85.0, 145.0)

static var _img: Image
static var _w := 0
static var _h := 0

static func _map() -> Image:
	if _img == null:
		var t: Texture2D = load("res://assets/rues/sol.png")
		if t == null:
			return null
		_img = t.get_image()
		if _img.is_compressed():
			_img.decompress()
		_w = _img.get_width(); _h = _img.get_height()
	return _img

## Hauteur du sol de la ville en (x, z) : H sur les trottoirs et les parcelles, 0 sur la chaussée, dans les bâtiments et
## hors de la ville. Fondu sur un demi-pixel de la carte (12 cm) : on monte sur la bordure sans à-coup.
static func floor_y(x: float, z: float) -> float:
	if Relief.monde: return Relief.monde.sol(x, z)
	if Quartiers.contient(x, z): return Quartiers.floor_y(x, z)
	if x <= BOX.position.x or z <= BOX.position.y or x >= BOX.end.x or z >= BOX.end.y:
		return 0.0
	var im := _map()
	if im == null:
		return 0.0
	var fx := (x - BOX.position.x) * RES - 0.5
	var fz := (z - BOX.position.y) * RES - 0.5
	var i := clampi(int(floor(fx)), 0, _w - 2)
	var j := clampi(int(floor(fz)), 0, _h - 2)
	var tx := clampf(fx - i, 0.0, 1.0)
	var tz := clampf(fz - j, 0.0, 1.0)
	var a := 1.0 if im.get_pixel(i, j).b > 0.0 else 0.0
	var b := 1.0 if im.get_pixel(i + 1, j).b > 0.0 else 0.0
	var c := 1.0 if im.get_pixel(i, j + 1).b > 0.0 else 0.0
	var d := 1.0 if im.get_pixel(i + 1, j + 1).b > 0.0 else 0.0
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), tz) * H

var L: Node3D
var road_mat: ShaderMaterial
var walk_mat: ShaderMaterial

func _t(n: String) -> Texture2D:
	return L.tex(n)

func build(level: Node3D, quality: int) -> void:
	L = level
	var map: Texture2D = load("res://assets/rues/sol.png")
	var detail := 1.0 if quality >= 1 else 0.0
	var box := Vector4(BOX.position.x, BOX.position.y, BOX.end.x, BOX.end.y)
	# la chaussée
	road_mat = ShaderMaterial.new()
	road_mat.shader = load("res://shaders/route.gdshader")
	for k in [["asph", "asphalt_02"], ["dmg", "road_damaged"], ["conc", "concrete_pavement"], ["leaf", "dry_decay_leaves"]]:
		road_mat.set_shader_parameter(k[0] + "_c", _t(k[1] + "_diff"))
		road_mat.set_shader_parameter(k[0] + "_n", _t(k[1] + "_nor"))
	road_mat.set_shader_parameter("asph_r", _t("asphalt_02_arm"))
	road_mat.set_shader_parameter("map", map)
	road_mat.set_shader_parameter("box", box)
	road_mat.set_shader_parameter("ax", AX)
	road_mat.set_shader_parameter("az", AZ)
	road_mat.set_shader_parameter("noise_tex", L.NOISE)
	road_mat.set_shader_parameter("detail", detail)
	var n := 4
	# seulement le bourg : au-delà, le sol des quartiers
	var bg := BOX.intersection(Quartiers.BOURG)
	var cw := bg.size.x / n
	var ch := bg.size.y / n
	for i in n:
		for j in n:
			var pm := PlaneMesh.new()
			pm.size = Vector2(cw, ch)
			pm.subdivide_width = 0
			pm.subdivide_depth = 0
			var mi := MeshInstance3D.new()
			mi.name = "Chaussee_%d_%d" % [i, j]
			mi.mesh = pm
			mi.material_override = road_mat
			mi.position = Vector3(bg.position.x + (i + 0.5) * cw, 0.0, bg.position.y + (j + 0.5) * ch)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
	# trottoirs, parcelles, bordures
	walk_mat = ShaderMaterial.new()
	walk_mat.shader = load("res://shaders/sol_ville.gdshader")
	for k in [["walk", "concrete_pavement"], ["lawn", "withered_grass"], ["drive", "grooved_concrete_driveway"], ["leaf", "dry_decay_leaves"]]:
		walk_mat.set_shader_parameter(k[0] + "_c", _t(k[1] + "_diff"))
		walk_mat.set_shader_parameter(k[0] + "_n", _t(k[1] + "_nor"))
	walk_mat.set_shader_parameter("walk_r", _t("concrete_pavement_arm"))
	walk_mat.set_shader_parameter("map", map)
	walk_mat.set_shader_parameter("box", box)
	walk_mat.set_shader_parameter("noise_tex", L.NOISE)
	walk_mat.set_shader_parameter("detail", detail)
	var ps: PackedScene = Cat.scene("rues/sol")
	if ps:
		var sol := ps.instantiate()
		add_child(sol)
		for mi in sol.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			m.material_override = walk_mat if String(m.name).begins_with("trottoirs") else Mat.of("rue_bordure")
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if String(m.name).begins_with("trottoirs") else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_manholes()
	_papers(quality)

## Plaques d'égout (fonte, Poly Haven) dans les voies, tous les 30 à 40 m, hors des carrefours.
func _manholes() -> void:
	var ps: PackedScene = Cat.scene("ph/water_manhole_cover")
	if ps == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 412
	var spots := []
	for x in [AX.x, AX.y, AX.z]:
		var z := BOX.position.y + 12.0
		while z < 205.0:
			if absf(z - AZ.x) > 9.0 and absf(z - AZ.y) > 9.0 and absf(z - AZ.z) > 9.0:
				spots.append(Vector2(x + rng.randf_range(-2.6, 2.6), z))
			z += rng.randf_range(30.0, 40.0)
	for zz in [AZ.x, AZ.y, AZ.z]:
		var x := -100.0
		while x < 160.0:
			if absf(x - AX.x) > 9.0 and absf(x - AX.y) > 9.0 and absf(x - AX.z) > 9.0:
				spots.append(Vector2(x, zz + rng.randf_range(-2.6, 2.6)))
			x += rng.randf_range(30.0, 40.0)
	for s in spots:
		if Quartiers.contient(s.x, s.y): continue
		var g := ps.instantiate() as Node3D
		g.position = Vector3(s.x, -0.05, s.y)
		g.rotation.y = rng.randf() * TAU
		add_child(g)

## Papiers qui traînent (avis d'évacuation, journaux, tracts, cartons…) : surtout contre les bordures et dans les
## caniveaux, là où le vent les a poussés ; moins en qualité BASSE. Un seul MultiMesh (atlas tools/papiers.py).
func _papers(quality: int) -> void:
	var tex: Texture2D = load("res://assets/rues/papiers.png")
	var im := _map()
	if tex == null or im == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 1003
	var want: int = [180, 420, 650, 800][clampi(quality, 0, 3)]
	var xf: Array[Transform3D] = []
	var cu: Array[Color] = []
	var tries := 0
	while xf.size() < want and tries < want * 40:
		tries += 1
		# surtout dans la partie où l'on va (act2.PLAY), un peu au-delà
		var x := rng.randf_range(-45.0, 100.0) if rng.randf() < 0.85 else rng.randf_range(BOX.position.x, BOX.end.x)
		var z := rng.randf_range(BOX.position.y + 1.0, 160.0) if rng.randf() < 0.85 else rng.randf_range(BOX.position.y, BOX.end.y)
		if Quartiers.contient(x, z): continue
		var px := im.get_pixel(clampi(int((x - BOX.position.x) * RES), 0, _w - 1), clampi(int((z - BOX.position.y) * RES), 0, _h - 1))
		var dk := maxf(px.b, px.a) * 25.5          # distance à la bordure (d'un côté ou de l'autre)
		if px.b == 0.0 and px.a == 0.0: continue    # dans un bâtiment
		var keep := 1.0 - smoothstep(0.3, 4.0, dk) * 0.85
		if rng.randf() > keep: continue
		var kind := rng.randi() % 8
		var s: float = [0.21, 0.32, 0.21, 0.08, 0.21, 0.5, 0.15, 0.16][kind] * rng.randf_range(0.85, 1.2)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, 1.0, s))
		var y := floor_y(x, z) + 0.006 + rng.randf() * 0.004
		xf.append(Transform3D(b, Vector3(x, y, z)))
		cu.append(Color(kind, rng.randf_range(0.3, 1.0), rng.randf() * rng.randf(), 0.0))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var pm := PlaneMesh.new()
	pm.size = Vector2(1, 1)
	pm.subdivide_width = 3
	pm.subdivide_depth = 3
	mm.mesh = pm
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
		mm.set_instance_custom_data(i, cu[i])
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/papier.gdshader")
	mat.set_shader_parameter("atlas", tex)
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Papiers"
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = 70.0
	add_child(mmi)
	print("RUES papiers au sol : %d" % xf.size())
