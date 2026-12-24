extends RefCounted
## Le tarmac : pistes, voies, parkings d'avions, herbe, peintures au sol, routes, clôture, mâts, balises, avions posés.

var M: AeroMonde
var im: Image
const PX := 1.0                  # points par mètre
var mq := {}                     # carré de 128 m → [sommets, couleurs, indices]

const PISTES := [[-1250.0, -770.0, 1250.0, 60.0, "09G", "27D"], [-1250.0, 770.0, 1250.0, 60.0, "09D", "27G"]]
const LIENS := [-1165.0, -820.0, -420.0, 0.0, 420.0, 820.0, 1165.0]

func batir(m: AeroMonde) -> void:
	M = m
	M.set_meta("sol_l", self)
	_plan()
	_terrain()
	_peintures()
	_cloture()
	_mats()
	_avions()
	_vie()

func _r(x0: float, z0: float, x1: float, z1: float, c: Color) -> void:
	im.fill_rect(Rect2i(int((x0 - AeroMonde.X0) * PX), int((z0 - AeroMonde.Z0) * PX), int((x1 - x0) * PX), int((z1 - z0) * PX)), c)

func _plan() -> void:
	im = Image.create(AeroMonde.X1 - AeroMonde.X0, AeroMonde.Z1 - AeroMonde.Z0, false, Image.FORMAT_RGB8)
	var H := Color(0, 1, 0); var B := Color(0, 0, 0.3); var T := Color(1, 0, 0.1)
	im.fill(H)
	_r(-1180, -590, 1180, 590, B)
	for c in [[-1180, -590, 1, 1], [1180, -590, -1, 1], [-1180, 590, 1, -1], [1180, 590, -1, -1]]:   # coins coupés
		for i in 110: _r(minf(c[0], c[0] + c[2] * (110 - i)), c[1] + (i if c[3] > 0 else -i - 1), maxf(c[0], c[0] + c[2] * (110 - i)), c[1] + (i + 1 if c[3] > 0 else -i), H)
	for p in PISTES:
		_r(p[0], p[1] - 34, p[2], p[1] + 34, T)
		for e in [-1.0, 1.0]:                                   # traces de gomme des atterrissages
			for k in 60:
				var x: float = e * M.al(780, 1100); var z: float = p[1] + M.al(-13, 13)
				_r(x, z, x + M.al(30, 110), z + 1.5, Color(1, 0, 1))
	for z in [-655.0, 655.0]: _r(-1180, z - 16, 1180, z + 16, T)
	for x in LIENS:
		_r(x - 15, -770, x + 15, -580, T); _r(x - 15, 580, x + 15, 770, T)
	# îlots d'herbe entre les voies de l'ouest et de l'est
	for r in [[-1160, -330, -1100, 250], [-700, 330, -430, 440], [560, -120, 690, 250]]: _r(r[0], r[1], r[2], r[3], H)
	# côté ville : routes et jardins entre les deux terminaux
	_r(20, -88, 480, 88, H)
	_r(-70, -106, 570, -88, T); _r(-70, 88, 570, 106, T)
	_r(20, -60, 600, -46, T); _r(20, 46, 600, 60, T); _r(500, -60, 514, 60, T); _r(560, -14, 1340, 14, T)
	_r(325, -37, 455, 37, T)
	_r(620, 70, 1150, 320, T)
	_r(1290, -880, 1322, 880, T)
	# route des voiturettes et routes de service
	for r in ROUTE: _r(r[0], r[1], r[2], r[3], T)
	for i in 500:                                                # taches
		var x := M.al(-1150, 1150); var z := M.al(-560, 560)
		im.set_pixel(int(x - AeroMonde.X0), int(z - AeroMonde.Z0), Color(0, 0, 1))

## La route des voiturettes, du dépôt au Satellite puis au viaduc du Terminal 2 (rectangles de bitume, 8 m de large).
const ROUTE := [[-879, 250, -871, 330], [-879, 170, -600, 178], [-879, 170, -871, 256], [-608, 0, -600, 216], [-608, 208, -200, 216], [-208, -4, -200, 216], [-262, -4, -146, 4], [-208, 93, -70, 101]]

func _terrain() -> void:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/sol_aero.gdshader")
	M.set_meta("plan", im.duplicate())
	im.generate_mipmaps()
	m.set_shader_parameter("plan", ImageTexture.create_from_image(im))
	m.set_shader_parameter("cadre", Vector4(AeroMonde.X0, AeroMonde.Z0, AeroMonde.X1 - AeroMonde.X0, AeroMonde.Z1 - AeroMonde.Z0))
	for t in [["beton", "Concrete046"], ["bitume", "asphalt_02"], ["herbe", "withered_grass"]]:
		m.set_shader_parameter(t[0] + "_c", load(AeroBati.PH + t[1] + "_diff.jpg"))
		m.set_shader_parameter(t[0] + "_n", load(AeroBati.PH + t[1] + "_nor.jpg"))
	m.set_shader_parameter("bruit", AeroMonde.bruit())
	M.set_meta("sol", m)
	var g := Node3D.new(); g.name = "Sol"; M.add_child(g)
	var pm := PlaneMesh.new(); pm.size = Vector2(134, 110); pm.material = m; pm.subdivide_depth = 3; pm.subdivide_width = 3
	for j in 16:
		for i in 20:
			var p := MeshInstance3D.new(); p.mesh = pm; p.position = Vector3(AeroMonde.X0 + 134 * (i + 0.5), 0, AeroMonde.Z0 + 110 * (j + 0.5))
			p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.add_child(p)
	# autour : la campagne jusqu'à l'horizon, des collines et des lisières d'arbres
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var br := FastNoiseLite.new(); br.seed = 12; br.frequency = 0.0011; br.fractal_octaves = 4
	var N := 60
	var ray := [1.0, 1.06, 1.2, 1.45, 1.8, 2.3, 3.0]
	var pt := func(i: int, k: int) -> Vector3:
		var a := TAU * i / N; var u := Vector2(cos(a), sin(a)); var q := 1.0 / maxf(absf(u.x) / 1345.0, absf(u.y) / 885.0)
		var p: Vector2 = u * (q if k == 0 else lerpf(q, 1400.0, minf(1.0, k * 0.25)) * ray[k])
		return Vector3(p.x, -0.4 if k == 0 else maxf(0.0, (br.get_noise_2dv(p) + 0.28) * 190.0 * (ray[k] - 1.0)), p.y)
	for k in ray.size() - 1:
		for i in N:
			var a: Vector3 = pt.call(i, k); var c: Vector3 = pt.call(i + 1, k); var e: Vector3 = pt.call(i + 1, k + 1); var f: Vector3 = pt.call(i, k + 1)
			for v in [a, c, e, a, e, f]: st.set_uv(Vector2(v.x, v.z) / 24.0); st.add_vertex(v)
	st.generate_normals(); st.generate_tangents()
	var cm := StandardMaterial3D.new(); cm.albedo_texture = load(AeroBati.PH + "aerial_grass_rock_diff.jpg"); cm.albedo_color = Color("#a3a184"); cm.roughness = 1.0; cm.uv1_scale = Vector3.ONE * 0.5; cm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = cm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.add_child(mi)
	for id in ["nature/sapin", "nature/pin", "nature/sapin2"]:
		if not Cat.has(id): continue
		var l := []; var t := M.taille(id)
		for i in 420:
			var a := M.al(0, TAU); var u := Vector2(cos(a), sin(a)); var q := 1.0 / maxf(absf(u.x) / 1345.0, absf(u.y) / 885.0) + M.al(18, 260)
			var p := u * q; var h := M.al(9, 19) / t.size.y
			if br.get_noise_2dv(p * 3.0) < -0.05: continue
			l.append(Transform3D(Basis(Vector3.UP, M.al(0, TAU)).scaled(Vector3.ONE * h), Vector3(p.x, -1.0, p.y)))
		for pp in M.parts(id): Kit.multi(g, pp[0], l.map(func(x): return x * (pp[1] as Transform3D)), 0.0, false)

# ------------------------------------------------------------------ peintures
func _q(a: Vector2, c: Vector2, e: Vector2, f: Vector2, col: Color, y := 0.02) -> void:
	var k := Vector2i(floori(a.x / 128.0), floori(a.y / 128.0))
	if not mq.has(k): mq[k] = [PackedVector3Array(), PackedColorArray(), PackedInt32Array()]
	var l: Array = mq[k]; var i: int = l[0].size()
	for p in [a, c, e, f]: l[0].append(Vector3(p.x, y, p.y)); l[1].append(col)
	if (c - a).cross(e - a) < 0.0: l[2].append_array([i, i + 2, i + 1, i, i + 3, i + 2])
	else: l[2].append_array([i, i + 1, i + 2, i, i + 2, i + 3])

func ligne(a: Vector2, b: Vector2, l: float, c: Color, tiret := 0.0, vide := 0.0, y := 0.02) -> void:
	var L := a.distance_to(b)
	if L < 0.01: return
	var u := (b - a) / L; var v := Vector2(-u.y, u.x) * l / 2; var s := 0.0
	var pas := tiret + vide if tiret > 0.0 else 60.0
	while s < L:
		var e := minf(L, s + (tiret if tiret > 0.0 else pas))
		_q(a + u * s - v, a + u * e - v, a + u * e + v, a + u * s + v, c, y)
		s += pas

func arc(c: Vector2, r: float, a0: float, a1: float, l: float, col: Color, nb := 10) -> void:
	for i in nb: ligne(c + Vector2(cos(lerpf(a0, a1, float(i) / nb)), sin(lerpf(a0, a1, float(i) / nb))) * r, c + Vector2(cos(lerpf(a0, a1, (i + 1.0) / nb)), sin(lerpf(a0, a1, (i + 1.0) / nb))) * r, l, col)

func ecrit(s: String, x: float, z: float, ry: float, h: float, c: Color, y := 0.03) -> void:
	var l := M.texte(s, Vector3(x, y, z), 0.0, h, c, null, true)
	l.rotation = Vector3(-PI / 2, ry, 0); l.render_priority = 2; l.visibility_range_end = 400.0

func _peintures() -> void:
	var W := Color("#d9d8cf"); var J := Color("#d6a419"); var R := Color("#a52a20"); var V := Color("#3f8f5f")
	for p in PISTES:
		var z: float = p[1]
		ligne(Vector2(-1130, z), Vector2(1130, z), 0.9, W, 30, 20)
		for e in [-1.0, 1.0]:
			ligne(Vector2(-1240, z + 29 * e), Vector2(1240, z + 29 * e), 0.9, W)
			for k in 8: ligne(Vector2(1235 * e, z - 24.5 + k * 7), Vector2(1190 * e, z - 24.5 + k * 7), 2.4, W)
			for s in [-1.0, 1.0]:
				ligne(Vector2(930 * e, z + 10 * s), Vector2(880 * e, z + 10 * s), 7.0, W)
				for t in 3: ligne(Vector2(1060 * e, z + (9 + t * 3.2) * s), Vector2(1038 * e, z + (9 + t * 3.2) * s), 1.8, W)
			ecrit(p[4] if e < 0 else p[5], 1165 * e, z, PI / 2 * (-e) + PI, 13.0, W)
	for z in [-655.0, 655.0]: ligne(Vector2(-1170, z), Vector2(1170, z), 0.35, J)
	for x in LIENS:
		for e in [-1.0, 1.0]:
			ligne(Vector2(x, 590 * e), Vector2(x, 770 * e), 0.35, J)
			for t in 2: ligne(Vector2(x - 15, (722 + t * 1.6) * e), Vector2(x + 15, (722 + t * 1.6) * e), 0.5, J)
			for t in 2: ligne(Vector2(x - 15, (726 + t * 1.6) * e), Vector2(x + 15, (726 + t * 1.6) * e), 0.5, J, 1.5, 1.5)
	# voies autour des jetées et du Satellite
	for z in [-572.0, 572.0]: ligne(Vector2(-1100, z), Vector2(1100, z), 0.3, J)
	for x in [-1010.0, -240.0, -30.0, 545.0]: ligne(Vector2(x, -572), Vector2(x, 572) if x > -400 and x < 0 or x < -900 else Vector2(x, -120), 0.3, J)
	arc(AeroMonde.SAT, 205, 0, TAU, 0.3, J, 64)
	# routes de service : deux lignes blanches, tirets au milieu
	for r in [[-60, -248, 560, -248], [-60, 248, 560, 248], [-150, -560, -150, 560], [600, -400, 1120, -400]]:
		var a := Vector2(r[0], r[1]); var c := Vector2(r[2], r[3]); var v := (c - a).normalized().orthogonal() * 4.0
		ligne(a + v, c + v, 0.2, W); ligne(a - v, c - v, 0.2, W); ligne(a, c, 0.15, W, 2.0, 3.0)
	# la route des voiturettes : bande verte bordée de blanc, flèches et mots au sol
	for s in CHEMIN:
		var a: Vector2 = s[0]; var c: Vector2 = s[1]; var u := (c - a).normalized(); var v := u.orthogonal()
		for e in [-1.0, 1.0]: ligne(a + v * 3.4 * e, c + v * 3.4 * e, 0.22, V); ligne(a + v * 3.75 * e, c + v * 3.75 * e, 0.12, W)
		var L := a.distance_to(c); var k := 12.0
		while k < L - 8.0:
			var p := a + u * k
			ligne(p, p + u * 2.4, 0.28, W); _q(p + u * 4.0, p + u * 2.2 + v * 0.8, p + u * 2.2 - v * 0.8, p + u * 4.0, W)
			k += 34.0
	ecrit("VOITURETTES", -875, 232, 0, 1.5, W); ecrit("SATELLITE", -604, 100, 0, 1.6, W); ecrit("TERMINAL 2", -170, 97, -PI / 2, 1.6, W); ecrit("TERMINAL 2", -204, 150, PI, 1.6, W)
	# places de parking de la ville
	for j in 6:
		for i in 60: 
			var x := 640.0 + i * 8.2
			if x > 1130: break
			ligne(Vector2(x, 84 + j * 38), Vector2(x, 95 + j * 38), 0.14, W); ligne(Vector2(x, 95 + j * 38), Vector2(x, 106 + j * 38), 0.14, W)
	for z in [-53.0, 53.0]: ligne(Vector2(24, z), Vector2(596, z), 0.15, W, 3, 4.5)
	ligne(Vector2(604, 0), Vector2(1330, 0), 0.15, W, 3, 6)
	for x in [1298.0, 1306.0, 1314.0]: ligne(Vector2(x, -870), Vector2(x, 870), 0.18, W, 3 if x == 1306.0 else 39, 9 if x == 1306.0 else 13)
	for i in 7: ligne(Vector2(200, -58 + i * 1.8), Vector2(206, -58 + i * 1.8), 0.8, W); ligne(Vector2(200, 47 + i * 1.8), Vector2(206, 47 + i * 1.8), 0.8, W)
	M.set_meta("peintre", self)

const CHEMIN := [[Vector2(-875, 330), Vector2(-875, 174)], [Vector2(-875, 174), Vector2(-604, 174)], [Vector2(-604, 174), Vector2(-604, 212)], [Vector2(-604, 212), Vector2(-204, 212)],
	[Vector2(-204, 212), Vector2(-204, 0)], [Vector2(-204, 0), Vector2(-262, 0)], [Vector2(-204, 97), Vector2(-70, 97)]]

## Rien ne traîne en travers de la route verte (la voiturette doit passer).
func sur_route(x: float, z: float, r := 7.5) -> bool:
	for s in CHEMIN:
		if Geometry2D.get_closest_point_to_segment(Vector2(x, z), s[0], s[1]).distance_to(Vector2(x, z)) < r: return true
	return false

## Une place d'avion : ligne d'axe, T d'arrêt, numéro, zone rouge.
func place(nez: Vector2, dir: Vector2, L: float, num: String) -> void:
	var J := Color("#d6a419"); var R := Color("#a52a20"); var v := dir.orthogonal()
	ligne(nez - dir * (L + 16), nez + dir * 5, 0.25, J); ligne(nez - v * 2.2, nez + v * 2.2, 0.3, J)
	var e := L * 0.52
	for s in [-1.0, 1.0]: ligne(nez + dir * 6 + v * e * s, nez - dir * (L + 3) + v * e * s, 0.18, R)
	ligne(nez + dir * 6 - v * e, nez + dir * 6 + v * e, 0.18, R)
	ecrit(num, nez.x + dir.x * 2.5 + v.x * 5, nez.y + dir.y * 2.5 + v.y * 5, atan2(dir.x, dir.y), 1.8, J)

## Les peintures sont posées à la fin (les autres lieux en ajoutent).
func finir() -> void:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/marque.gdshader"); m.set_shader_parameter("bruit", AeroMonde.bruit()); m.render_priority = 1
	var g := Node3D.new(); g.name = "Peintures"; M.add_child(g)
	for k in mq:
		var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = mq[k][0]; a[Mesh.ARRAY_COLOR] = mq[k][1]; a[Mesh.ARRAY_INDEX] = mq[k][2]
		var nn := PackedVector3Array(); nn.resize(mq[k][0].size()); nn.fill(Vector3.UP); a[Mesh.ARRAY_NORMAL] = nn
		var me := ArrayMesh.new(); me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); me.surface_set_material(0, m)
		var mi := MeshInstance3D.new(); mi.mesh = me; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = 900.0; g.add_child(mi)
	mq.clear()

# ------------------------------------------------------------------ clôture, mâts, balises
func _cloture() -> void:
	var gm := StandardMaterial3D.new()
	var t := Image.create(64, 64, true, Image.FORMAT_RGBA8); t.fill(Color(0.5, 0.52, 0.52, 0))
	for i in 64:
		for k in 5: 
			for q in [(i + k * 16) % 64, (64 - i + k * 16) % 64]: t.set_pixel(i, q, Color(0.55, 0.57, 0.56, 1)); t.set_pixel(i, (q + 1) % 64, Color(0.42, 0.43, 0.42, 1))
	t.generate_mipmaps()
	gm.albedo_texture = ImageTexture.create_from_image(t); gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; gm.alpha_scissor_threshold = 0.35; gm.cull_mode = BaseMaterial3D.CULL_DISABLED; gm.metallic = 0.3; gm.roughness = 0.6; gm.uv1_scale = Vector3.ONE * 2.6
	AeroBati._m["grillage"] = gm; AeroBati._m["lampe_balise"] = AeroBati.mat("lampe_bleue")
	for s in [[-1322, -866, 1282, -866], [-1322, 866, 1282, 866], [-1322, -866, -1322, 866], [1282, -866, 1282, -12], [1282, 12, 1282, 866]]: grillage(s[0], s[1], s[2], s[3], 3.0)
	# séparation piste / ville : du bout des terminaux jusqu'à l'est, avec ses portails
	for s in [[480, -170, 640, -170], [656, -170, 1282, -170], [480, 170, 605, 170], [605, 170, 605, 332], [605, 332, 1282, 332]]: grillage(s[0], s[1], s[2], s[3], 3.0)

func grillage(x0: float, z0: float, x1: float, z1: float, h: float) -> void:
	var a := Vector3(x0, 0, z0); var c := Vector3(x1, 0, z1); var L := a.distance_to(c); var u := (c - a) / L; var nb := maxi(1, roundi(L / 24.0))
	for i in nb:
		var p := a + u * L * i / nb; var q := a + u * L * (i + 1) / nb
		M.d.quad("grillage", p + Vector3(0, h, 0), q + Vector3(0, h, 0), q, p)
		for k in 6: M.d.poutre("acier", p.lerp(q, k / 6.0), p.lerp(q, k / 6.0) + Vector3(0, h + 0.4, 0), 0.07, 0.07)
		M.d.poutre("acier", p + Vector3(0, h, 0), q + Vector3(0, h, 0), 0.05, 0.05)
		for y in [0.15, 0.3, 0.42]: M.d.poutre("rouille", p + Vector3(0, h + y, 0), q + Vector3(0, h + y, 0), 0.015, 0.015)
	M.n.mur(minf(x0, x1) - 0.05, minf(z0, z1) - 0.05, maxf(x0, x1) + 0.05, maxf(z0, z1) + 0.05, h)

func mat_lumiere(x: float, z: float, h := 24.0, allume := false) -> void:
	M.b.fut("alu", Vector3(x, 0, z), 0.35, 0.16, h, 8)
	M.b.boite("beton", x - 0.8, 0, z - 0.8, x + 0.8, 0.6, z + 0.8)
	M.b.boite("alu_noir", x - 2.2, h - 0.2, z - 0.25, x + 2.2, h, z + 0.25, 7)
	for i in 5:
		M.b.boite_r("alu_noir", Vector3(x - 1.8 + i * 0.9, h - 0.75, z), Vector3(0.6, 0.5, 0.3), 0, 7)
		M.b.boite("lampe_chaude" if allume else "lampe_eteinte", x - 2.05 + i * 0.9, h - 0.72, z + 0.15, x - 1.55 + i * 0.9, h - 0.3, z + 0.17, 7)
	if allume: M.lampe(Vector3(x, h - 1.0, z), Color(1.0, 0.75, 0.45), 9.0, 46.0, true)
	M.n.mur(x - 0.8, z - 0.8, x + 0.8, z + 0.8, 20.0)

func _mats() -> void:
	for x in range(-1000, 1001, 200):
		for z in [-600.0, 600.0]: mat_lumiere(x, z, 26.0, (x + 1000) / 200 % 4 == 1)
	for p in [[-700, -120, true], [-700, 130, false], [-280, -230, false], [-280, 230, true], [-40, -400, false], [-40, 400, true], [545, -330, false], [545, 330, true], [150, -40, true], [300, 40, false], [560, 40, true], [700, -300, false], [-900, 230, true], [-1100, 300, false], [-980, -250, true]]: mat_lumiere(p[0], p[1], 18.0, p[2])
	# balises : bleues le long des voies, blanches et rouges des pistes (quelques-unes brillent encore)
	for z in [-655.0, 655.0]:
		for x in range(-1160, 1161, 40):
			for e in [-17.5, 17.5]: balise(x, z + e, "lampe_bleue" if M.alea.randf() < 0.7 else "lampe_eteinte")
	for p in PISTES:
		for x in range(-1240, 1241, 50):
			for e in [-32.0, 32.0]: balise(x, p[1] + e, "lampe" if M.alea.randf() < 0.55 and p[1] > 0 else "lampe_eteinte")      # la piste nord attend qu'on rallume (final.gd)
		for k in 14:
			for e in [-1.0, 1.0]: balise(1252 * e, p[1] - 26 + k * 4, "lampe_rouge" if e > 0 else "lampe_verte")

func balise(x: float, z: float, c: String) -> void:
	M.d.fut("jaune", Vector3(x, 0, z), 0.09, 0.07, 0.22, 6, false); M.d.fut(c, Vector3(x, 0.22, z), 0.07, 0.04, 0.12, 6)

# ------------------------------------------------------------------ avions garés dehors
func _avions() -> void:
	# échoués ou abandonnés sur les pistes et les voies
	for a in [[-60, -655, 1.75], [250, 655, -1.3], [-700, 600, 2.6], [-600, -330, 0.4], [-180, -480, -0.5], [-160, 470, 2.4], [820, 700, 0.4], [-250, 330, 0.7], [-330, -380, 2.2]]: M.avion("avion", a[0], a[1], a[2], 1.0, -1, 0.8)
	# le géant qui s'est posé sur le ventre, en travers de la piste sud
	M.avion("gros", 560, 752, 1.95, 1.0, 1, 0.9, -0.5, 0.05)
	# parkings éloignés
	for r in [[-330, -520, 4, 0.0, 0], [-830, -500, 4, 0.0, 1], [-330, 500, 4, PI, 0], [-1000, -190, 4, PI / 2, 2], [-760, 520, 0, 0.0, 0]]:
		for i in r[2]:
			var p := Vector2(r[0] + (0.0 if r[4] == 2 else i * 62.0), r[1] + (i * 62.0 if r[4] == 2 else 0.0))
			var dir := Vector2(sin(r[3]), cos(r[3]))
			place(p + dir * 18.8, dir, 37.6, str(choix_num())) 
			if i == 1 and r[4] == 1: continue
			M.avion("avion" if (i + int(r[4])) % 4 != 3 else "turbo", p.x, p.y, r[3], 1.0)
	for a in [[-1000, 60, 0.5, "jet"], [-960, 95, 0.7, "jet"], [900, -300, -0.6, "jet"], [945, -290, -0.5, "jet"], [990, -300, -0.6, "jet"], [840, -560, 1.2, "turbo"], [590, 560, 2.0, "turbo"], [600, 420, 1.0, "turbo"]]: M.avion(a[3], a[0], a[1], a[2])
	for i in 5: M.avion("petit", 640 + 26 * i, -365, 0.25, 1.0, 0, 0.5)

var _num := 60
func choix_num() -> int: _num += 1; return _num

func _vie() -> void:
	# ce que la fuite a laissé sur le tarmac : trains de bagages, tracteurs, camions, escabeaux, valises, morts
	for t in [[-90, -300, 0.3], [-560, 245, 1.2], [-330, 120, 2.0], [-130, 300, 0.2], [530, -420, 0.1], [-800, 60, 1.5], [-700, -230, -0.4], [180, -590, 1.5], [530, 420, 0.4], [330, 590, 1.6], [-420, -560, 0.2]]: train(t[0], t[1], t[2], M.alea.randi_range(2, 4))
	for t in [["aero/repousseur", -560, -300, 0.4], ["aero/repousseur", -120, 440, 2.4], ["aero/repousseur", 200, -565, 1.0], ["aero/traiteur", -345, -345, 2.3], ["aero/traiteur", -640, 262, 0.4], ["aero/traiteur", 520, -480, 0.2], ["aero/traiteur", -100, 150, 1.2], ["aero/citerne", -520, -520, 1.4],
		["aero/citerne", 540, 520, 0.3], ["aero/citerne", -1040, 180, 0.2], ["ville/bus", -300, 60, 0.6], ["ville/bus", -90, -90, 2.9], ["ville/bus", 510, 300, 0.1], ["ville/ambulance", -240, -120, 0.8], ["ville/ambulance", 60, 270, 2.0], ["ville/pompiers", -500, -640, 0.6], ["ville/pompiers", 300, 610, 1.9], ["ville/police", -40, -270, 1.0], ["ville/police", -640, 0, 0.3], ["ville/suv", -960, -300, 1.0], ["ville/pickup", -780, -340, 2.0], ["ville/pickup", 640, -200, 0.2]]: M.o(t[0], t[1], t[2], t[3])
	for t in [[-582, -318, 0.4], [-245, 352, 0.7], [-340, -362, 2.2], [240, 640, 0.0]]: M.o("aero/escalier_avion", t[0], t[1], t[2])
	for i in 46:
		var x := M.al(-1050, 560); var z := M.al(-560, 560)
		if absf(z) < 240 and x > -20 or Vector2(x, z).distance_to(AeroMonde.SAT) < 180 or sur_route(x, z): continue
		M.bagages(x, z, M.alea.randi_range(2, 6), 3.0, i % 3 == 0)
	for i in 60: 
		var x := M.al(-1050, 560); var z := M.al(-560, 560)
		if absf(z) < 240 and x > -20 or Vector2(x, z).distance_to(AeroMonde.SAT) < 180 or sur_route(x, z): continue
		M.o(M.choix(["ph/concrete_road_barrier", "camp/barriere", "rue/palette", "rue/cartons", "ph/old_tyre", "aero/chariot_bagages", "rue/debris", "rue/cageots"]), x, z, M.al(0, TAU))
	for i in 90:
		var x := M.al(-1100, 1100); var z := M.al(-700, 700)
		if (absf(z) < 240 and x > -20 and x < 500) or Vector2(x, z).distance_to(AeroMonde.SAT) < 150: continue
		M.infecte(x, z, "tarmac")
		if i % 3 == 0: M.mort(M.choix(["civil", "femme", "employee", "costume", "policier", "ouvrier"]), x + M.al(-8, 8), z + M.al(-8, 8))
	for f in [[-60, -668, 5.0], [585, 735, 6.0], [-690, 590, 2.5], [905, -80, 3.0]]: M.feux.append([Vector3(f[0], 0.2, f[1]), f[2]])

func train(x: float, z: float, ry: float, nb: int) -> void:
	var u := Vector2(sin(ry), cos(ry))
	M.o("aero/tracteur", x, z, ry + PI)
	for i in nb:
		var p := Vector2(x, z) - u * (3.5 + i * 3.7)
		M.o("aero/chariot_bagages", p.x, p.y, ry + M.al(-0.1, 0.1))
	M.bagages(x - u.x * 5 + 2.4, z - u.y * 5 + 1.0, 5, 2.0)
