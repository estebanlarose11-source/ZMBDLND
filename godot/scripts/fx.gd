extends Node3D
## Effets : étincelles, fumée, sang, poussière, débris (particules calculées ici, dessinées en une fois par type),
## traçantes et arcs, douilles qui rebondissent, impacts de balles et taches de sang (décalcomanies du moteur).

class Pool:
	var mm: MultiMesh
	var mi: MultiMeshInstance3D
	var n := 0
	var cap := 0
	var pos := PackedVector3Array()
	var vel := PackedVector3Array()
	var life := PackedFloat32Array()
	var dur := PackedFloat32Array()
	var s0 := PackedFloat32Array()
	var s1 := PackedFloat32Array()
	var c0 := PackedColorArray()
	var c1 := PackedColorArray()
	var grav := PackedFloat32Array()
	var drag := PackedFloat32Array()
	var rot := PackedFloat32Array()
	var rotv := PackedFloat32Array()
	var stretch := PackedFloat32Array()
	var buf := PackedFloat32Array()
	var floor_stop := false

	func _init(parent: Node3D, mat: ShaderMaterial, c: int) -> void:
		cap = c
		mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		var q := QuadMesh.new(); q.size = Vector2(1, 1)
		mm.mesh = q
		mm.instance_count = c
		mm.visible_instance_count = 0
		mi = MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mi.custom_aabb = AABB(Vector3(-500, -50, -500), Vector3(1000, 100, 1000))
		parent.add_child(mi)
		pos.resize(c); vel.resize(c); life.resize(c); dur.resize(c); s0.resize(c); s1.resize(c)
		grav.resize(c); drag.resize(c); rot.resize(c); rotv.resize(c); stretch.resize(c)
		c0.resize(c); c1.resize(c)
		buf.resize(c * 20)

	func emit(p: Vector3, v: Vector3, d: float, a: float, b: float, ca: Color, cb: Color, g: float, dr: float, st := 0.0) -> void:
		var i := n
		if n >= cap:
			i = randi() % cap
		else:
			n += 1
		pos[i] = p; vel[i] = v; life[i] = 0.0; dur[i] = d; s0[i] = a; s1[i] = b; c0[i] = ca; c1[i] = cb
		grav[i] = g; drag[i] = dr; rot[i] = randf() * TAU; rotv[i] = randf_range(-1.5, 1.5); stretch[i] = st

	func tick(dt: float) -> void:
		var i := 0
		while i < n:
			life[i] += dt
			if life[i] >= dur[i]:
				n -= 1
				pos[i] = pos[n]; vel[i] = vel[n]; life[i] = life[n]; dur[i] = dur[n]; s0[i] = s0[n]; s1[i] = s1[n]
				c0[i] = c0[n]; c1[i] = c1[n]; grav[i] = grav[n]; drag[i] = drag[n]; rot[i] = rot[n]; rotv[i] = rotv[n]; stretch[i] = stretch[n]
				continue
			var v := vel[i]
			v.y -= grav[i] * dt
			v *= exp(-drag[i] * dt)
			var p := pos[i] + v * dt
			var fy := Relief.sol(p.x, p.z) if p.y < 9.0 else 0.0
			if p.y < fy + 0.01 and floor_stop:
				p.y = fy + 0.01; v = Vector3.ZERO
			elif p.y < fy:
				p.y = fy; v.y = -v.y * 0.3; v.x *= 0.5; v.z *= 0.5
			pos[i] = p; vel[i] = v
			rot[i] += rotv[i] * dt
			var k := life[i] / dur[i]
			var s := lerpf(s0[i], s1[i], k)
			var c := c0[i].lerp(c1[i], k)
			c.a *= (1.0 - k) * minf(1.0, k * 12.0 + 0.3)
			var o := i * 20
			buf[o] = s; buf[o + 1] = 0.0; buf[o + 2] = 0.0; buf[o + 3] = p.x
			buf[o + 4] = 0.0; buf[o + 5] = s; buf[o + 6] = 0.0; buf[o + 7] = p.y
			buf[o + 8] = 0.0; buf[o + 9] = 0.0; buf[o + 10] = s; buf[o + 11] = p.z
			buf[o + 12] = c.r; buf[o + 13] = c.g; buf[o + 14] = c.b; buf[o + 15] = c.a
			buf[o + 16] = rot[i]; buf[o + 17] = stretch[i] * minf(1.0, v.length() * 0.08); buf[o + 18] = 0.0; buf[o + 19] = 0.0
			i += 1
		mm.visible_instance_count = n
		if n > 0:
			mm.buffer = buf

	func clear() -> void:
		n = 0
		mm.visible_instance_count = 0

var SPARK: Pool
var FLAME: Pool                 # jet du chalumeau : boules de feu qui grossissent, montent et virent au rouge
var flame_light: OmniLight3D
var flame_t := 0.0
var jet: MeshInstance3D         # ruban de feu continu du chalumeau
var SMOKE: Pool
var GORE: Pool
var DEBRIS: Pool
# traçantes
var tr_mm: MultiMesh
var tr_a := []
# douilles
var cs_mm: MultiMesh
var casings := []
# décalcomanies
var holes := []
var hole_i := 0
var bloods := []
var blood_i := 0
var rings := []

var smoke_m: ShaderMaterial
## poussière qui flotte dans l'air autour de la caméra (dedans et dehors), éclairée par les lampes et le ciel
var motes: GPUParticles3D
var motes_m: StandardMaterial3D

## Dehors (o de 0 à 1) : le soleil n'éclaire pas les particules (calque 1, réservé au complexe), la fumée y paraissait
## noire ou disparaissait. Elle prend alors un peu de lumière propre, comme le jour autour d'elle.
func outdoor(o: float) -> void:
	if smoke_m: smoke_m.set_shader_parameter("self_light", lerpf(0.06, 0.55, o))
	# dehors : plus de grains, plus grands (pollen, cendres) ; dedans : la poussière qu'on voit dans le faisceau
	if motes_m: motes_m.albedo_color = Color(0.9, 0.88, 0.84, lerpf(0.5, 0.3, o))
	if motes: motes.amount_ratio = lerpf(0.55, 1.0, o)

func _motes() -> void:
	motes = GPUParticles3D.new()
	motes.name = "Poussiere"
	motes.amount = 420
	motes.lifetime = 9.0
	motes.preprocess = 9.0
	motes.local_coords = false
	motes.visibility_aabb = AABB(Vector3(-10, -5, -10), Vector3(20, 10, 20))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(7.0, 3.0, 7.0)
	pm.gravity = Vector3(0.0, -0.006, 0.0)
	pm.direction = Vector3(1, 0.1, 0.3)
	pm.spread = 180.0
	pm.initial_velocity_min = 0.01
	pm.initial_velocity_max = 0.06
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.35
	pm.turbulence_noise_scale = 3.0
	pm.turbulence_noise_speed_random = 0.4
	pm.turbulence_influence_min = 0.02
	pm.turbulence_influence_max = 0.06
	pm.scale_min = 0.5
	pm.scale_max = 1.4
	# apparaît et disparaît en douceur (pas de grain qui surgit)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0)); g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.2, Color(1, 1, 1, 1)); g.add_point(0.8, Color(1, 1, 1, 1))
	var gt := GradientTexture1D.new(); gt.gradient = g
	pm.color_ramp = gt
	motes.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.011, 0.011)
	motes_m = StandardMaterial3D.new()
	motes_m.albedo_texture = _blob_tex(16, 2.0)
	motes_m.albedo_color = Color(0.9, 0.88, 0.84, 0.5)
	motes_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	motes_m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	motes_m.vertex_color_use_as_albedo = true
	motes_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	motes_m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	motes_m.distance_fade_min_distance = 0.15
	motes_m.distance_fade_max_distance = 0.6
	q.material = motes_m
	motes.draw_pass_1 = q
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(motes)

func _ready() -> void:
	var sh: Shader = load("res://shaders/particle.gdshader")
	var blob := _blob_tex(64, 2.2)
	var smoke_t := _smoke_tex(128)
	var drop := _blob_tex(32, 3.5)
	_motes()
	SPARK = Pool.new(self, _pmat(sh, blob, 0.0, 6.0, 0.0, BaseMaterial3D.BLEND_MODE_ADD), 700)
	smoke_m = _pmat(sh, smoke_t, 0.06, 0.0, 1.0, BaseMaterial3D.BLEND_MODE_MIX)
	SMOKE = Pool.new(self, smoke_m, 500)
	FLAME = Pool.new(self, _pmat(sh, _smoke_tex(128), 0.0, 0.9, 0.0, BaseMaterial3D.BLEND_MODE_ADD), 260)
	flame_light = OmniLight3D.new()
	flame_light.light_color = Color(1.0, 0.55, 0.2)
	flame_light.omni_range = 7.0
	flame_light.light_energy = 0.0
	flame_light.shadow_enabled = false
	flame_light.visible = false
	add_child(flame_light)
	# le jet continu (ruban de feu le long de la visée)
	jet = MeshInstance3D.new()
	var jq := QuadMesh.new(); jq.size = Vector2(1, 1); jq.subdivide_width = 12
	jet.mesh = jq
	var jm := ShaderMaterial.new(); jm.shader = load("res://shaders/flame_jet.gdshader")
	var nz := FastNoiseLite.new(); nz.seed = 11; nz.frequency = 0.03; nz.fractal_octaves = 3
	var ni := nz.get_seamless_image(128, 128); ni.generate_mipmaps()
	jm.set_shader_parameter("noise_tex", ImageTexture.create_from_image(ni))
	jet.material_override = jm
	jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	jet.custom_aabb = AABB(Vector3(-6, -6, -6), Vector3(12, 12, 12))
	jet.visible = false
	add_child(jet)
	var gore_m := _pmat(sh, drop, 0.0, 0.0, 1.0, BaseMaterial3D.BLEND_MODE_MIX)
	gore_m.set_shader_parameter("light_max", 0.9)       # R3 : gouttes sombres, même sous la lampe (sang mat, pas de lueur)
	GORE = Pool.new(self, gore_m, 900)
	DEBRIS = Pool.new(self, _pmat(sh, _chip_tex(32), 0.0, 0.0, 1.0, BaseMaterial3D.BLEND_MODE_MIX), 300)
	GORE.floor_stop = true
	# traçantes
	tr_mm = MultiMesh.new()
	tr_mm.transform_format = MultiMesh.TRANSFORM_3D
	tr_mm.use_colors = true
	var q := QuadMesh.new(); q.size = Vector2(1, 1); q.center_offset = Vector3(0.5, 0, 0)
	tr_mm.mesh = q
	tr_mm.instance_count = 120
	tr_mm.visible_instance_count = 0
	var tmi := MultiMeshInstance3D.new()
	tmi.multimesh = tr_mm
	var tm := ShaderMaterial.new(); tm.shader = load("res://shaders/tracer.gdshader")
	tmi.material_override = tm
	tmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tmi.custom_aabb = AABB(Vector3(-500, -50, -500), Vector3(1000, 100, 1000))
	add_child(tmi)
	# douilles : petits cylindres en laiton
	cs_mm = MultiMesh.new()
	cs_mm.transform_format = MultiMesh.TRANSFORM_3D
	var cy := CylinderMesh.new(); cy.top_radius = 0.0048; cy.bottom_radius = 0.0052; cy.height = 0.024; cy.radial_segments = 8; cy.rings = 1
	var brass := StandardMaterial3D.new(); brass.albedo_color = Color(0.78, 0.6, 0.28); brass.metallic = 1.0; brass.roughness = 0.28
	cy.material = brass
	cs_mm.mesh = cy
	cs_mm.instance_count = 60
	cs_mm.visible_instance_count = 0
	var cmi := MultiMeshInstance3D.new(); cmi.multimesh = cs_mm
	cmi.custom_aabb = AABB(Vector3(-500, -50, -500), Vector3(1000, 100, 1000))
	add_child(cmi)
	# impacts de balles (trou, éclats autour) et taches de sang
	var ht := _hole_tex(128)
	for i in 90:
		var d := Decal.new()
		d.texture_albedo = ht[0]
		d.texture_normal = ht[1]
		d.size = Vector3(0.12, 0.08, 0.12)
		d.visible = false
		d.upper_fade = 0.2; d.lower_fade = 0.2
		d.cull_mask = 1
		add_child(d)
		holes.append(d)
	var bt := [_blood_tex(256, 1), _blood_tex(256, 2), _blood_tex(256, 3)]
	for i in 48:
		var d := Decal.new()
		d.texture_albedo = bt[i % 3]
		d.modulate = Color(0.55, 0.05, 0.03)
		d.visible = false
		d.upper_fade = 0.15; d.lower_fade = 0.3
		d.cull_mask = 1
		add_child(d)
		bloods.append(d)
	# anneaux du Souffleur
	var rt := _ring_tex(128)
	for i in 3:
		var m := MeshInstance3D.new()
		var rq := QuadMesh.new(); rq.size = Vector2(2, 2)
		m.mesh = rq
		var rm := StandardMaterial3D.new()
		rm.albedo_texture = rt; rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; rm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		rm.cull_mode = BaseMaterial3D.CULL_DISABLED; rm.albedo_color = Color(0.8, 0.93, 1.0, 0.0)
		m.material_override = rm
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visible = false
		add_child(m)
		rings.append({"m": m, "t": 1.0, "dur": 0.45, "v": Vector3.ZERO})

func _pmat(sh: Shader, t: Texture2D, self_l: float, em: float, lit: float, blend: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	var s := sh
	if blend == BaseMaterial3D.BLEND_MODE_ADD:
		s = Shader.new()
		s.code = sh.code.replace("blend_mix,", "blend_add, unshaded,")
		# sans lumière (unshaded), le moteur n'ajoute pas EMISSION : la couleur doit être dans ALBEDO, sinon les
		# étincelles et les flammes (lit = 0) étaient noires, donc invisibles en mélange additif
		s.code = s.code.replace("ALBEDO = t.rgb * COLOR.rgb * lit;", "ALBEDO = t.rgb * COLOR.rgb * (lit + self_light + emission);")
	m.shader = s
	m.set_shader_parameter("tex", t)
	m.set_shader_parameter("self_light", self_l)
	m.set_shader_parameter("emission", em)
	m.set_shader_parameter("lit", lit)
	return m

# ------------------------------------------------------------------ textures dessinées ici
func _blob_tex(n: int, k: float) -> ImageTexture:
	var img := Image.create(n, n, true, Image.FORMAT_RGBA8)
	for j in n:
		for i in n:
			var dx := (i + 0.5 - n / 2.0) / (n / 2.0)
			var dy := (j + 0.5 - n / 2.0) / (n / 2.0)
			var a := clampf(exp(-(dx * dx + dy * dy) * k) - 0.02, 0.0, 1.0)
			img.set_pixel(i, j, Color(1, 1, 1, a))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _smoke_tex(n: int) -> ImageTexture:
	var img := Image.create(n, n, true, Image.FORMAT_RGBA8)
	var nz := FastNoiseLite.new()
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.frequency = 0.045
	nz.fractal_octaves = 4
	for j in n:
		for i in n:
			var dx := (i + 0.5 - n / 2.0) / (n / 2.0)
			var dy := (j + 0.5 - n / 2.0) / (n / 2.0)
			var r := sqrt(dx * dx + dy * dy)
			var v := nz.get_noise_2d(i, j) * 0.5 + 0.5
			var a := clampf((1.0 - r) * 1.6, 0.0, 1.0) * clampf(v * 1.5 - 0.15, 0.0, 1.0)
			img.set_pixel(i, j, Color(0.9 + v * 0.1, 0.9 + v * 0.1, 0.9 + v * 0.1, a * a))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _chip_tex(n: int) -> ImageTexture:
	var img := Image.create(n, n, true, Image.FORMAT_RGBA8)
	var pts := []
	for k in 6:
		var a := k / 6.0 * TAU + randf_range(-0.3, 0.3)
		pts.append(Vector2(cos(a), sin(a)) * randf_range(0.5, 0.95))
	for j in n:
		for i in n:
			var p := Vector2((i + 0.5 - n / 2.0) / (n / 2.0), (j + 0.5 - n / 2.0) / (n / 2.0))
			var inside := Geometry2D.is_point_in_polygon(p, PackedVector2Array(pts))
			var sh := 0.7 + 0.3 * (p.x - p.y) * 0.5
			img.set_pixel(i, j, Color(sh, sh, sh, 1.0 if inside else 0.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _hole_tex(n: int) -> Array:
	var img := Image.create(n, n, true, Image.FORMAT_RGBA8)
	var hgt := PackedFloat32Array(); hgt.resize(n * n)
	var cracks := []
	for k in 7:
		cracks.append([randf() * TAU, randf_range(0.45, 0.95)])
	for j in n:
		for i in n:
			var dx := (i + 0.5 - n / 2.0) / (n / 2.0)
			var dy := (j + 0.5 - n / 2.0) / (n / 2.0)
			var r := sqrt(dx * dx + dy * dy)
			var a := atan2(dy, dx)
			var dark := clampf(1.0 - r / 0.22, 0.0, 1.0)
			var ring := exp(-pow((r - 0.3) / 0.12, 2.0))
			var cr := 0.0
			for c in cracks:
				var da := absf(wrapf(a - c[0], -PI, PI))
				if r < c[1] and da < 0.07 * (1.0 - r / c[1]) + 0.01:
					cr = maxf(cr, 1.0 - r / c[1])
			var al := clampf(dark + ring * 0.55 + cr * 0.7 + clampf(1.0 - r / 0.5, 0.0, 1.0) * 0.25, 0.0, 1.0)
			var v := lerpf(0.55, 0.03, clampf(dark * 1.4 + cr * 0.6, 0.0, 1.0))
			img.set_pixel(i, j, Color(v, v * 0.97, v * 0.93, al * clampf((1.0 - r) * 3.0, 0.0, 1.0)))
			hgt[j * n + i] = -dark * 1.0 + ring * 0.35 - cr * 0.3
	img.generate_mipmaps()
	var nimg := Image.create(n, n, true, Image.FORMAT_RGBA8)
	for j in n:
		for i in n:
			var hx := hgt[j * n + mini(i + 1, n - 1)] - hgt[j * n + maxi(i - 1, 0)]
			var hy := hgt[mini(j + 1, n - 1) * n + i] - hgt[maxi(j - 1, 0) * n + i]
			var nv := Vector3(-hx * 3.0, -hy * 3.0, 1.0).normalized()
			nimg.set_pixel(i, j, Color(nv.x * 0.5 + 0.5, nv.y * 0.5 + 0.5, nv.z * 0.5 + 0.5, 1.0))
	nimg.generate_mipmaps()
	return [ImageTexture.create_from_image(img), ImageTexture.create_from_image(nimg)]

func _blood_tex(n: int, seed_v: int) -> ImageTexture:
	var img := Image.create(n, n, true, Image.FORMAT_RGBA8)
	var nz := FastNoiseLite.new()
	nz.seed = seed_v * 77
	nz.frequency = 0.02
	nz.fractal_octaves = 5
	var drops := []
	for k in 14:
		var a := randf() * TAU
		var r := randf_range(0.45, 0.85)
		drops.append([Vector2(cos(a), sin(a)) * r, randf_range(0.02, 0.07)])
	for j in n:
		for i in n:
			var p := Vector2((i + 0.5 - n / 2.0) / (n / 2.0), (j + 0.5 - n / 2.0) / (n / 2.0))
			var r := p.length()
			var v := nz.get_noise_2d(i, j)
			var body := clampf((0.55 + v * 0.55 - r) * 8.0, 0.0, 1.0)
			for dd in drops:
				var q: float = (p - dd[0]).length()
				body = maxf(body, clampf((dd[1] - q) * 60.0, 0.0, 1.0))
			var dk := 0.65 + 0.35 * clampf(v + 0.5, 0.0, 1.0)
			img.set_pixel(i, j, Color(dk, dk, dk, body * 0.92))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _ring_tex(n: int) -> ImageTexture:
	var img := Image.create(n, n, true, Image.FORMAT_RGBA8)
	for j in n:
		for i in n:
			var dx := (i + 0.5 - n / 2.0) / (n / 2.0)
			var dy := (j + 0.5 - n / 2.0) / (n / 2.0)
			var r := sqrt(dx * dx + dy * dy)
			var a := exp(-pow((r - 0.78) / 0.12, 2.0))
			img.set_pixel(i, j, Color(1, 1, 1, a))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

# ------------------------------------------------------------------ effets
func spark(p: Vector3, v: Vector3, d: float, s: float, ca: Color, cb: Color, g := 9.0) -> void:
	SPARK.emit(p, v, d, s, s * 0.3, ca, cb, g, 0.5, 2.5)

## Une bouffée du jet de flammes : part du bout du canon à v, grossit de a à b, monte un peu et rougit en s'éteignant.
func flame(p: Vector3, v: Vector3, d: float, a: float, b: float) -> void:
	var hot := randf()
	var ca := Color(1.0, 0.78 + 0.15 * hot, 0.42 + 0.2 * hot, 0.9)
	FLAME.emit(p, v, d, a, b, ca, Color(0.85, 0.22, 0.04, 0.5), -2.2, 1.4)

## Lumière orange du jet (tenue quelques images après chaque bouffée, avec un léger vacillement).
func flame_glow(p: Vector3, mz := Vector3.ZERO, dir := Vector3.ZERO) -> void:
	flame_light.global_position = p
	flame_t = 0.12
	if dir != Vector3.ZERO:
		var up := Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT
		jet.global_transform = Transform3D(Basis.looking_at(dir, up), mz)

func smoke(p: Vector3, v: Vector3, d: float, a: float, b: float, col: Color, g := -0.15, dr := 1.2) -> void:
	SMOKE.emit(p, v, d, a, b, col, Color(col.r * 0.8, col.g * 0.8, col.b * 0.8, col.a * 0.6), g, dr)

func tracer(a: Vector3, b: Vector3, col := Color(1, 0.8, 0.45), life := 0.06, w := 0.014) -> void:
	if tr_a.size() >= 120: tr_a.pop_front()
	tr_a.append({"a": a, "b": b, "c": col, "t": 0.0, "d": life, "w": w})

## Impact de balle selon la matière (R3) : béton (éclats gris, poussière, quelques étincelles), métal (gerbe
## d'étincelles, ricochet qui siffle, pas de poussière), bois (échardes brunes, sciure, bruit sourd).
func impact(p: Vector3, d: Vector3, n: Vector3, m := 0) -> void:
	var refl := (d - 2.0 * d.dot(n) * n).normalized()
	var ns: int = [5, 14, 0][m]
	for i in ns:
		spark(p + n * 0.01, (refl * randf_range(1.5, 6.0 if m == 1 else 5.0) + Vector3(randf_range(-1.5, 1.5), randf_range(0.5, 3.0), randf_range(-1.5, 1.5))), randf_range(0.12, 0.4 if m == 1 else 0.3), 0.03 if m == 1 else 0.035, Color(1, 0.85, 0.5, 1), Color(1, 0.35, 0.1, 1))
	if m == 2:
		# échardes et sciure
		for i in 6:
			DEBRIS.emit(p + n * 0.02, n * randf_range(1.0, 2.6) + Vector3(randf_range(-1, 1), randf_range(0.4, 2.0), randf_range(-1, 1)), randf_range(0.6, 1.0), randf_range(0.012, 0.035), 0.01, Color(0.46, 0.33, 0.2, 1), Color(0.3, 0.2, 0.12, 1), 9.8, 0.3)
		smoke(p + n * 0.05, n * 0.6 + Vector3(0, 0.2, 0), randf_range(0.6, 1.0), 0.08, 0.4, Color(0.55, 0.45, 0.33, 0.45))
	elif m == 0:
		for i in 4:
			DEBRIS.emit(p + n * 0.02, n * randf_range(1.0, 3.0) + Vector3(randf_range(-1, 1), randf_range(0.5, 2.5), randf_range(-1, 1)), randf_range(0.5, 0.9), randf_range(0.015, 0.03), 0.01, Color(0.45, 0.44, 0.42, 1), Color(0.3, 0.3, 0.29, 1), 9.8, 0.3)
		smoke(p + n * 0.05, n * 0.7 + Vector3(0, 0.3, 0), randf_range(0.8, 1.3), 0.12, 0.6, Color(0.55, 0.53, 0.5, 0.55))
		smoke(p + n * 0.05, n * 1.6, 0.5, 0.06, 0.3, Color(0.65, 0.62, 0.58, 0.5))
	else:
		smoke(p + n * 0.04, n * 0.9, 0.35, 0.04, 0.15, Color(0.6, 0.6, 0.6, 0.3))
	# trou dans le mur ou le sol (plus petit et net dans le métal)
	var dc: Decal = holes[hole_i]; hole_i = (hole_i + 1) % holes.size()
	dc.visible = true
	dc.global_transform = Transform3D(_basis_y(n).rotated(n, randf() * TAU), p)
	var s := randf_range(0.8, 1.25) * (0.6 if m == 1 else 1.0)
	dc.size = Vector3(0.11 * s, 0.1, 0.11 * s)
	match m:
		1:
			if randf() < 0.6: Sfx.play3d("ric", p, -7.0)
			else: Sfx.play3d("hit_wall", p, -6.0, 1.35)
		2:
			Sfx.play3d("thud", p, -9.0, randf_range(1.15, 1.4))
		_:
			if randf() < 0.25: Sfx.play3d("ric", p, -10.0)
			else: Sfx.play3d("hit_wall", p, -8.0)

static func _basis_y(n: Vector3) -> Basis:
	var y := n.normalized()
	var x := Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.FORWARD
	var zz := x.cross(y).normalized()
	x = y.cross(zz).normalized()
	return Basis(x, y, zz)

func muzzle_smoke(p: Vector3, dir: Vector3, big: bool) -> void:
	# La fumée part vite vers l'avant et sur le côté, très légère : on voit toujours ce qu'on vise (demande du
	# propriétaire : jamais de voile devant l'écran quand on tire).
	var cote := dir.cross(Vector3.UP).normalized()
	for i in (2 if big else 1):
		smoke(p + dir * 0.25, dir * randf_range(2.5, 4.5) + cote * randf_range(0.4, 0.9) + Vector3(0, randf_range(0.25, 0.5), 0), randf_range(0.25, 0.45), 0.03, randf_range(0.12, 0.2), Color(0.7, 0.68, 0.65, 0.12))
	for i in (8 if big else 3):
		spark(p, dir * randf_range(4, 12) + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)), randf_range(0.04, 0.1), 0.02, Color(1, 0.85, 0.5, 1), Color(1, 0.4, 0.1, 1), 0.0)

func casing(p: Vector3, v: Vector3) -> void:
	if casings.size() >= 60: casings.pop_front()
	casings.append({"p": p, "v": v, "r": Vector3(randf() * TAU, randf() * TAU, 0), "w": Vector3(randf_range(-25, 25), randf_range(-25, 25), randf_range(-25, 25)), "t": 0.0, "b": 0})

func blood_burst(p: Vector3, n: int, k: float) -> void:
	for i in n:
		GORE.emit(p, Vector3(randf_range(-1.6, 1.6) * k, randf_range(-0.5, 2.5) * k, randf_range(-1.6, 1.6) * k), randf_range(0.35, 0.8),
			randf_range(0.03, 0.07), 0.025, Color(0.3, 0.012, 0.008, 0.95), Color(0.16, 0.008, 0.006, 0.9), 9.8, 0.6)
	for i in maxi(1, n / 6):
		smoke(p, Vector3(randf_range(-0.6, 0.6), randf_range(0.0, 0.6), randf_range(-0.6, 0.6)), randf_range(0.4, 0.7), 0.08, 0.35, Color(0.35, 0.02, 0.02, 0.45), 0.5, 2.0)

## Tache de sang sur le mur derrière un zombie touché (si un mur est assez près dans l'axe du tir).
func wall_splat(p: Vector3, d: Vector3) -> void:
	var t := Grid.ray_t(p, d, 2.6)
	if t >= 2.6 or randf() < 0.4: return
	var q := p + d * t
	var n := -d
	if absf(q.y - Relief.sol(q.x, q.z)) < 0.04: n = Vector3.UP
	elif absf(d.x) > absf(d.z): n = Vector3(-signf(d.x), 0, 0)
	else: n = Vector3(0, 0, -signf(d.z))
	_blood_decal(q, n, randf_range(0.5, 1.1))

func blood_pool(p: Vector3, size: float) -> void:
	_blood_decal(Vector3(p.x, Relief.sol(p.x, p.z), p.z), Vector3.UP, size)

func _blood_decal(p: Vector3, n: Vector3, size: float) -> void:
	var dc: Decal = bloods[blood_i]; blood_i = (blood_i + 1) % bloods.size()
	dc.visible = true
	dc.global_transform = Transform3D(_basis_y(n).rotated(n, randf() * TAU), p)
	dc.size = Vector3(size, 0.3, size)

func rise_dust(p: Vector3) -> void:
	for i in 10:
		smoke(p + Vector3(randf_range(-0.5, 0.5), 0.1, randf_range(-0.5, 0.5)), Vector3(randf_range(-0.5, 0.5), randf_range(0.3, 1.0), randf_range(-0.5, 0.5)), randf_range(1.2, 2.2), 0.3, 1.2, Color(0.4, 0.38, 0.35, 0.5))

func dirt(p: Vector3) -> void:
	DEBRIS.emit(p, Vector3(randf_range(-1, 1), randf_range(1.5, 3.5), randf_range(-1, 1)), randf_range(0.5, 0.9), randf_range(0.02, 0.05), 0.02, Color(0.3, 0.28, 0.25, 1), Color(0.2, 0.19, 0.17, 1), 9.8, 0.2)

func dust(p: Vector3, n: int) -> void:
	for i in n:
		smoke(p, Vector3(randf_range(-1, 1), randf_range(0.2, 0.8), randf_range(-1, 1)), randf_range(0.8, 1.4), 0.25, 0.9, Color(0.35, 0.34, 0.32, 0.5))

func zap(a: Vector3, b: Vector3) -> void:
	var prev := a
	for i in range(1, 10):
		var p := a.lerp(b, i / 9.0)
		if i < 9: p += Vector3(randf_range(-0.25, 0.25), randf_range(-0.25, 0.25), randf_range(-0.25, 0.25))
		tracer(prev, p, Color(0.4, 0.95, 1.0), 0.14, 0.03)
		tracer(prev, p, Color(0.8, 0.5, 1.0), 0.09, 0.06)
		prev = p
	for i in 30:
		spark(b, Vector3(randf_range(-4, 4), randf_range(-1, 4), randf_range(-4, 4)), randf_range(0.25, 0.6), randf_range(0.04, 0.08), Color(0.5, 1, 1, 1), Color(0.6, 0.2, 1, 1), 4.0)

func wind_blast(m: Vector3, dir: Vector3, yaw: float) -> void:
	for i in 3:
		var r: Dictionary = rings[i]
		r.t = -i * 0.07; r.m.global_position = m; r.v = dir * (17.0 + i * 4.0); r.m.visible = true
		r.m.look_at(m - dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT)
		r.m.scale = Vector3.ONE * 0.3
	var rgt := Vector3(cos(yaw), 0, -sin(yaw))
	for i in 70:
		var a := randf() * TAU
		var s := randf() * 0.45
		var sp := randf_range(9, 20)
		var d := (dir + rgt * cos(a) * s + Vector3.UP * sin(a) * s * 0.6).normalized()
		SMOKE.emit(m + Vector3(0, -0.1, 0), d * sp, randf_range(0.35, 0.7), randf_range(0.2, 0.4), randf_range(1.2, 2.4), Color(0.75, 0.82, 0.88, 0.32), Color(0.5, 0.55, 0.6, 0.2), 0.0, 3.2)
	for i in 24:
		spark(m, Vector3(dir.x * randf_range(6, 14) + randf_range(-2, 2), dir.y * 8 + randf_range(-1, 2), dir.z * randf_range(6, 14) + randf_range(-2, 2)), randf_range(0.2, 0.45), 0.05, Color(0.7, 0.95, 1, 1), Color(0.3, 0.6, 1, 1), 3.0)

func clear() -> void:
	for p in [SPARK, FLAME, SMOKE, GORE, DEBRIS]: p.clear()
	flame_t = 0.0
	tr_a.clear(); casings.clear()
	for d in holes: d.visible = false
	for d in bloods: d.visible = false

# ------------------------------------------------------------------ chaque image
func tick(dt: float) -> void:
	SPARK.tick(dt); FLAME.tick(dt); SMOKE.tick(dt); GORE.tick(dt); DEBRIS.tick(dt)
	flame_t = maxf(0.0, flame_t - dt)
	flame_light.visible = flame_t > 0.0
	jet.visible = flame_t > 0.0
	if flame_t > 0.0:
		(jet.material_override as ShaderMaterial).set_shader_parameter("power", minf(1.0, flame_t / 0.05))
	if flame_t > 0.0:
		flame_light.light_energy = (2.6 + randf_range(-0.6, 0.6)) * minf(1.0, flame_t / 0.06)
	# traçantes : ruban tourné vers la caméra
	var cam: Vector3 = G.camera.global_position
	if motes:
		motes.global_position = cam
		motes.emitting = int(G.settings.get("quality", 2)) >= 1 or RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var k := 0
	var i := 0
	while i < tr_a.size():
		var t: Dictionary = tr_a[i]
		t.t += dt
		if t.t >= t.d:
			tr_a.remove_at(i); continue
		var a: Vector3 = t.a
		var b: Vector3 = t.b
		var ax := b - a
		var side = ax.cross(cam - a).normalized() * t.w
		var nn := ax.cross(side).normalized() * 0.001
		tr_mm.set_instance_transform(k, Transform3D(Basis(ax, side, nn), a))
		var c: Color = t.c
		c.a = 1.0 - t.t / t.d
		tr_mm.set_instance_color(k, c)
		k += 1; i += 1
	tr_mm.visible_instance_count = k
	# douilles
	var j := 0
	while j < casings.size():
		var c2: Dictionary = casings[j]
		c2.t += dt
		if c2.t > 6.0:
			casings.remove_at(j); continue
		if c2.b < 4:
			c2.v.y -= 9.8 * dt
			c2.p += c2.v * dt
			c2.r += c2.w * dt
			var fy := Relief.sol(c2.p.x, c2.p.z)
			if c2.p.y < fy + 0.005:
				c2.p.y = fy + 0.005
				if c2.v.y < -0.6:
					if c2.b < 2: Sfx.play3d("casing", c2.p, -16.0)
					c2.v = Vector3(c2.v.x * 0.5, -c2.v.y * 0.35, c2.v.z * 0.5); c2.w *= 0.5; c2.b += 1
				else:
					c2.b = 4; c2.r.x = PI / 2
			var q := Grid.collide(Vector2(c2.p.x, c2.p.z), 0.02)
			if absf(q.x - c2.p.x) + absf(q.y - c2.p.z) > 1e-5:
				c2.v.x *= -0.4; c2.v.z *= -0.4
				c2.p.x = q.x; c2.p.z = q.y
		cs_mm.set_instance_transform(j, Transform3D(Basis.from_euler(c2.r), c2.p - Vector3(0, maxf(0.0, c2.t - 5.0) * 0.02, 0)))
		j += 1
	cs_mm.visible_instance_count = casings.size()
	# anneaux du Souffleur
	for r in rings:
		if r.t >= r.dur: continue
		r.t += dt
		if r.t < 0.0: continue
		var kk: float = r.t / r.dur
		r.m.global_position += r.v * dt
		r.m.scale = Vector3.ONE * (0.4 + kk * 4.5)
		r.m.material_override.albedo_color.a = (1.0 - kk) * 0.35
		if r.t >= r.dur: r.m.visible = false
