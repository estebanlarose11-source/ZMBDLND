class_name Vitres
extends Node3D
## Les vitres se cassent (G.vitres) : une balle, un coup, une brique ou une explosion, et il ne reste que des éclats dans
## le cadre ; on tire ensuite au travers. Le corps, lui, ne passe toujours pas (les montants et les éclats) : la
## progression ne change pas. À deux, la liste des vitres cassées fait partie de l'histoire partagée (reseau.gd).
## data/vitres.json : la place de chaque vitre [x0, y0, z0, x1, y1, z1], relevée par `-- --vitres` (tools/releve_vitres.gd).

const MAX := 128                       # vitres cassées dessinées en même temps (les plus proches)
var L: Array = []
var cassees := {}                      # numéro → true
var _cases := {}                       # Vector2i (4 m) → numéros
var _img: Image
var _tex: ImageTexture
var _trie_t := 0.0
var _eclats: Array = []
var _suiv := 0

static func verre(col: Color, rug: float, metal := 0.0, sale: Texture2D = null, ech := 0.6, spec := 0.5) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/verre.gdshader")
	m.set_shader_parameter("couleur", col); m.set_shader_parameter("rug", rug); m.set_shader_parameter("metal", metal)
	m.set_shader_parameter("ech", ech); m.set_shader_parameter("spec", spec)
	if sale: m.set_shader_parameter("sale", sale); m.set_shader_parameter("a_sale", true)
	return m

static func est_verre(m: Material) -> bool:
	return m is ShaderMaterial and m.shader and m.shader.resource_path in ["res://shaders/verre.gdshader", "res://shaders/vitre.gdshader", "res://shaders/vitre_photo.gdshader"]

func _ready() -> void:
	if FileAccess.file_exists("res://data/vitres.json"): L = JSON.parse_string(FileAccess.get_file_as_string("res://data/vitres.json"))
	for i in L.size():
		var b: Array = L[i]
		for cx in range(floori(b[0] / 4.0), floori(b[3] / 4.0) + 1):
			for cz in range(floori(b[2] / 4.0), floori(b[5] / 4.0) + 1):
				var k := Vector2i(cx, cz)
				if not _cases.has(k): _cases[k] = PackedInt32Array()
				_cases[k].append(i)
	_img = Image.create(MAX, 2, false, Image.FORMAT_RGBAF)
	_tex = ImageTexture.create_from_image(_img)
	RenderingServer.global_shader_parameter_set("vitres_tex", _tex)
	RenderingServer.global_shader_parameter_set("vitres_n", 0)
	var tri := ArrayMesh.new()
	var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-0.045, -0.03, 0), Vector3(0.05, -0.012, 0), Vector3(-0.005, 0.06, 0)])
	a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK])
	tri.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var mv := StandardMaterial3D.new()
	mv.albedo_color = Color(0.8, 0.92, 0.95, 0.55); mv.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mv.cull_mode = BaseMaterial3D.CULL_DISABLED; mv.roughness = 0.05; mv.metallic_specular = 0.9
	tri.surface_set_material(0, mv)
	for i in 5:
		var p := CPUParticles3D.new()
		p.emitting = false; p.one_shot = true; p.explosiveness = 0.96; p.amount = 70; p.lifetime = 1.0; p.local_coords = false
		p.mesh = tri; p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.gravity = Vector3(0, -9.8, 0); p.spread = 38.0
		p.angular_velocity_min = -500.0; p.angular_velocity_max = 500.0
		p.particle_flag_rotate_y = true
		p.angle_min = 0.0; p.angle_max = 360.0
		p.scale_amount_min = 0.4; p.scale_amount_max = 1.7
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p); _eclats.append(p)

func reset() -> void:
	cassees.clear(); _envoyer()

func state() -> Array: return cassees.keys()
func restore(l) -> void:
	cassees.clear()
	if l is Array:
		for i in l: if int(i) < L.size(): cassees[int(i)] = true
	_envoyer()

## Celles que l'autre joueur a cassées.
func partager(l: Array) -> void:
	for i in l:
		if not cassees.has(int(i)): casser(int(i), Vector3.ZERO)

## La première vitre entière entre a et b : [numéro, distance] ou null.
func touche(a: Vector3, b: Vector3, entieres := true) -> Variant:
	var d := b - a
	var l := d.length()
	if l < 0.01 or L.is_empty(): return null
	d /= l
	var best = null
	var bt := l
	var vu := {}
	var n := ceili(l / 2.0)
	for k in n + 1:
		var p := a + d * minf(l, k * 2.0)
		if best != null and k * 2.0 > bt + 4.0: break
		var c := Vector2i(floori(p.x / 4.0), floori(p.z / 4.0))
		if vu.has(c): continue
		vu[c] = true
		for i in _cases.get(c, PackedInt32Array()):
			if cassees.has(i) == entieres: continue
			var t := _rayon(L[i], a, d, 0.02)
			if t >= 0.0 and t < bt: bt = t; best = i
	return [best, bt] if best != null else null

func _rayon(b: Array, o: Vector3, d: Vector3, e: float) -> float:
	var t0 := 0.0; var t1 := 1e9
	for k in 3:
		var dk: float = d[k] if absf(d[k]) > 1e-6 else 1e-6
		var u: float = (b[k] - e - o[k]) / dk
		var v: float = (b[k + 3] + e - o[k]) / dk
		t0 = maxf(t0, minf(u, v)); t1 = minf(t1, maxf(u, v))
	return t0 if t0 <= t1 else -1.0

## Une balle va de a vers b (elle s'arrête sur le mur ; la vitre est souvent un peu en retrait) : ce qu'elle casse.
func balle(a: Vector3, b: Vector3, dir: Vector3) -> bool:
	var h = touche(a, b + dir * 0.7)
	if h == null: return false
	_coups[h[0]] = _coups.get(h[0], 0) + 1
	if _coups[h[0]] < int(G.reg("vitres", "coups")):
		Sfx.play3d("ric", a + dir * h[1], -8.0, 1.5)
		return false
	casser(h[0], dir)
	return true
var _coups := {}

func souffle(p: Vector3, r: float) -> void:
	for cx in range(floori((p.x - r) / 4.0), floori((p.x + r) / 4.0) + 1):
		for cz in range(floori((p.z - r) / 4.0), floori((p.z + r) / 4.0) + 1):
			for i in _cases.get(Vector2i(cx, cz), PackedInt32Array()):
				var b: Array = L[i]
				var c := Vector3(b[0] + b[3], b[1] + b[4], b[2] + b[5]) * 0.5
				if not cassees.has(i) and c.distance_to(p) < r: casser(i, (c - p).normalized())

func casser(i: int, dir: Vector3) -> void:
	if i < 0 or i >= L.size() or cassees.has(i): return
	cassees[i] = true
	_envoyer()
	var b: Array = L[i]
	var c := Vector3(b[0] + b[3], b[1] + b[4], b[2] + b[5]) * 0.5
	var P = G.player
	if G.mode == "title" or Vector2(c.x - P.x, c.z - P.z).length() > 60.0: return
	var t := Vector3(b[3] - b[0], b[4] - b[1], b[5] - b[2])
	var n := Vector3(0, 0, 1) if t.x > t.z else Vector3(1, 0, 0)
	if dir == Vector3.ZERO: dir = n
	Sfx.play3d("verre", c, 4.0, clampf(1.5 / maxf(0.6, sqrt(t.length())), 0.75, 1.25))
	var e: CPUParticles3D = _eclats[_suiv]; _suiv = (_suiv + 1) % _eclats.size()
	e.global_position = c
	e.emission_box_extents = Vector3(maxf(0.01, t.x * 0.5), t.y * 0.5, maxf(0.01, t.z * 0.5))
	e.direction = (n * signf(dir.dot(n)) + Vector3(0, -0.2, 0)).normalized()
	e.initial_velocity_min = 0.3; e.initial_velocity_max = 2.4
	e.restart()
	if dir != n: G.noise(c, float(G.reg("vitres", "bruit")), "leurre")
	if b[1] < 1.6 and G.level:
		var s := signf(dir.dot(n))
		G.level.floor_decal("dirt_1", c.x + n.x * 0.5 * s, c.z + n.z * 0.5 * s, 0.7, randf() * TAU, Color(0.5, 0.6, 0.62))

## Un tir ou un regard peut-il passer là où il touche le mur (p) ? Oui dans le trou d'une vitre cassée.
func perce(p: Vector3, d: Vector3) -> bool:
	if cassees.is_empty(): return false
	for i in _cases.get(Vector2i(floori(p.x / 4.0), floori(p.z / 4.0)), PackedInt32Array()):
		if not cassees.has(i): continue
		var b: Array = L[i]
		var e: float = 0.7
		if p.x < b[0] - e or p.x > b[3] + e or p.z < b[2] - e or p.z > b[5] + e: continue
		# prolongé jusqu'au plan de la vitre : dedans ?
		var lx: bool = b[3] - b[0] > b[5] - b[2]
		var dn: float = d.z if lx else d.x
		if absf(dn) < 0.05: continue
		var u: float = (((b[2] + b[5]) * 0.5 - p.z) if lx else ((b[0] + b[3]) * 0.5 - p.x)) / dn
		var q := p + d * u
		if q.y > b[1] and q.y < b[4] and (q.x > b[0] and q.x < b[3] if lx else q.z > b[2] and q.z < b[5]): return true
	return false

func _process(dt: float) -> void:
	_trie_t -= dt
	if _trie_t > 0.0 or cassees.is_empty(): return
	_trie_t = 0.5
	if Vector2(G.player.x, G.player.z).distance_squared_to(_ou) > 36.0: _envoyer()

## Les vitres cassées autour du joueur (LOIN m, MAX au plus) vont à la carte graphique : au-delà, on ne voit plus le trou.
const LOIN := 85.0
var _ou := Vector2(INF, INF)
func _envoyer() -> void:
	var me := Vector2(G.player.x, G.player.z)
	_ou = me
	var l := cassees.keys().filter(func(a): return Vector2(L[a][0], L[a][2]).distance_squared_to(me) < LOIN * LOIN)
	if l.size() > MAX:
		l.sort_custom(func(a, b): return Vector2(L[a][0], L[a][2]).distance_squared_to(me) < Vector2(L[b][0], L[b][2]).distance_squared_to(me))
		l.resize(MAX)
	for k in l.size():
		var b: Array = L[l[k]]
		_img.set_pixel(k, 0, Color(b[0], b[1], b[2])); _img.set_pixel(k, 1, Color(b[3], b[4], b[5]))
	_tex.update(_img)
	RenderingServer.global_shader_parameter_set("vitres_n", l.size())
