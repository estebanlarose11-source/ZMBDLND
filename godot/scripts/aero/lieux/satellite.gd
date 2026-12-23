extends RefCounted
## Le Satellite : un anneau d'embarquement de 256 m, seul au milieu du tarmac, entouré d'avions, autour d'un jardin sous verre.
## C'est d'ici que Julien et Élise voient la lumière, au loin, au-dessus du Terminal 2.

var M: AeroMonde
const C := AeroMonde.SAT
const R := 128.0
const RI := 92.0
const N := 48
const Y := AeroMonde.NIV
const H := 6.0

func pt(a: float, r: float) -> Vector2: return C + Vector2(cos(a), sin(a)) * r
func p3(a: float, r: float, y: float) -> Vector3: var p := pt(a, r); return Vector3(p.x, y, p.y)

func batir(m: AeroMonde) -> void:
	M = m; var n := M.dehors; M.n = n
	n.anneau(C.x, C.y, RI, R, Y)
	n.zone_rect(C.x - R, C.y - R, C.x + R, C.y + R, "satellite", 0.0)
	_anneau(); _jardin(); _acces(); _postes(); _meubles()

func _q(mat: String, a0: float, a1: float, r0: float, r1: float, y: float, dessous := false, B: AeroBati = null) -> void:
	if B == null: B = M.b
	var a := p3(a0, r0, y); var b := p3(a0, r1, y); var c := p3(a1, r1, y); var d := p3(a1, r0, y)
	if dessous: B.quad(mat, a, d, c, b)
	else: B.quad(mat, a, b, c, d)

func _anneau() -> void:
	for i in N:
		var a0 := TAU * i / N; var a1 := TAU * (i + 1) / N; var am := (a0 + a1) / 2
		var rampe_e := i == 0 or i == N - 1; var esc := i in [0, N - 1, N / 2, N / 2 - 1]
		_q("terrazzo", a0, a1, RI, 101, Y); _q("terrazzo", a0, a1, 101, 109, Y); _q("moquette", a0, a1, 109, R, Y + 0.0)
		_q("granit", a0, a1, 104.3, 105.7, Y + 0.006, false, M.d)
		for r in [[RI, 104.0], [104.0, 116.0], [116.0, R]]: _q("panneau", a0, a1, r[0], r[1], Y + H, true)
		_q("tole", a0, a1, RI - 2, 110, Y + H + 0.7); _q("tole", a0, a1, 110, R + 3, Y + H + 0.7)
		for r in [RI - 2, R + 3]:
			var p := p3(a0, r, Y + H + 0.7); var q := p3(a1, r, Y + H + 0.7); var u := Vector3(0, -0.9, 0)
			M.b.quad("alu", q, p, p + u, q + u); M.b.quad("alu", p, q, q + u, p + u)
		# le socle : béton dehors et côté jardin
		var g := p3(a0, R, Y); var h := p3(a1, R, Y); var z := Vector3(0, Y, 0)
		if not rampe_e or true: M.b.quad("beton", h, g, g - z, h - z)
		var gi := p3(a0, RI, Y); var hi := p3(a1, RI, Y); M.b.quad("beton_brut", gi, hi, hi - z, gi - z)
		# façade vitrée : porte à l'est (rampe) et à l'ouest (escalier de secours)
		var A := pt(a0, R); var B := pt(a1, R)
		if i in [0, N / 2]:
			pass                                                  # l'entrée : deux travées ouvertes, faites dans _acces
		elif i in [N - 1, N / 2 - 1]: pass
		else: M.vitrage(A.x, A.y, B.x, B.y, Y, Y + H, 4.2, [], 0.06, 0.0, "verre", 6.0)
		# côté jardin : garde-corps, sauf devant les escaliers
		var E := pt(a0, RI + 0.2); var F := pt(a1, RI + 0.2)
		if not esc:
			M.d.quad("garde", Vector3(E.x, Y + 1.05, E.y), Vector3(F.x, Y + 1.05, F.y), Vector3(F.x, Y + 0.08, F.y), Vector3(E.x, Y + 0.08, E.y)); M.d.poutre("alu", Vector3(E.x, Y + 1.1, E.y), Vector3(F.x, Y + 1.1, F.y), 0.08, 0.06)
			M.dehors.mur_biais(E, F, 0.25, 1.1)
		M.b.fut("panneau", p3(a0, 95.5, Y), 0.4, 0.4, H, 12, false); var c := pt(a0, 95.5); M.dehors.mur(c.x - 0.35, c.y - 0.35, c.x + 0.35, c.y + 0.35, 40)
		M.b.fut("alu", p3(a0, R - 1.6, Y), 0.22, 0.22, H, 10, false)
		var L := p3(am, 105, Y + H - 0.02); M.neon(L.x, L.y, L.z, 2.4, 0.5, i % 3 != 1, 2.6, 17, "lampe", 1.0 if i % 11 == 4 else 0.0)
		var L2 := p3(am, 119, Y + H - 0.02); M.neon(L2.x, L2.y, L2.z, 1.6, 0.4, i % 3 == 0, 2.0, 15, "lampe_chaude")
	# le dôme de verre au-dessus du jardin
	for i in 32:
		var a0 := TAU * i / 32; var a1 := TAU * (i + 1) / 32
		for k in 6:
			var u0 := k / 6.0; var u1 := (k + 1) / 6.0
			var r0 := RI * cos(u0 * PI / 2 * 0.94); var r1 := RI * cos(u1 * PI / 2 * 0.94); var y0 := Y + H + 26 * sin(u0 * PI / 2); var y1 := Y + H + 26 * sin(u1 * PI / 2)
			var p := p3(a0, r0, y0); var q := p3(a1, r0, y0); var s := p3(a1, r1, y1); var t := p3(a0, r1, y1)
			M.b.poutre("alu", p, t, 0.18, 0.26); M.b.poutre("alu", p, q, 0.12, 0.18)
			if M.alea.randf() < 0.88: M.b.quad("verre", t, s, q, p)

func _jardin() -> void:
	var n := M.dehors
	_disque("herbe_j", 90.0, 0.03)
	# allées en croix et ronde
	for i in 48:
		var a0 := TAU * i / 48; var a1 := TAU * (i + 1) / 48
		_q("gravier", a0, a1, 40, 45, 0.05, false, M.d); _q("gravier", a0, a1, 10, 17, 0.05, false, M.d)
	for k in 4:
		var a := k * PI / 2; var u := Vector2(cos(a), sin(a)); var w := Vector2(-u.y, u.x) * 2.4
		for j in 4:
			var p := C + u * lerpf(16, 79, j / 4.0); var q := C + u * lerpf(16, 79, (j + 1) / 4.0)
			M.d.quad("gravier", Vector3(p.x + w.x, 0.05, p.y + w.y), Vector3(p.x - w.x, 0.05, p.y - w.y), Vector3(q.x - w.x, 0.05, q.y - w.y), Vector3(q.x + w.x, 0.05, q.y + w.y))
	M.o("rue/fontaine", C.x, C.y, 0.0, 2.4)
	# un vrai jardin d'hiver : bosquets d'arbres, palmiers le long des allées, haies, massifs
	var plante := func(id: String, p: Vector2, h: float, mur: float) -> void:
		if Cat.has(id): M.o(id, p.x, p.y, M.al(0, TAU), h / maxf(0.1, M.taille(id).size.y), mur)
	for i in 16:                                                 # bosquets
		var c := pt(TAU * (i + 0.5) / 16 + M.al(-0.08, 0.08), [30.0, 58.0, 72.0][i % 3])
		if absf(c.x - C.x) < 9 or absf(c.y - C.y) < 9: continue
		for k in 4: plante.call(M.choix(["nature/pin", "nature/sapin2", "nature/sapin", "nature/pin"]), c + Vector2(M.al(-6, 6), M.al(-6, 6)), M.al(5.0, 11.0), 1.8)
		for k in 9: plante.call(M.choix(["ph/shrub_01", "ph/shrub_02", "ph/shrub_03", "ph/shrub_04", "nature/fougere", "nature/fougere2", "nature/buisson"]), c + Vector2(M.al(-8, 8), M.al(-8, 8)), M.al(0.7, 1.7), 0.0)
		if i % 4 == 1: M.o("nature/rocher2", c.x, c.y, M.al(0, TAU), 1.0, 1.0)
	for k in 4:                                                  # palmiers et haies de part et d'autre des quatre allées
		var a := k * PI / 2; var u := Vector2(cos(a), sin(a)); var w := Vector2(-u.y, u.x)
		for e in [-1.0, 1.0]:
			for j in 5: plante.call("aero/palmier", C + u * (22.0 + j * 13.5) + w * e * 5.2, M.al(3.4, 5.6), 1.8)
			for j in 14:
				if (j + k) % 5 != 0 and not (24 + j * 4 > 37 and 24 + j * 4 < 48): plante.call(["ph/shrub_03", "ph/shrub_04", "nature/buisson"][j % 3], C + u * (24.0 + j * 4.0) + w * e * 4.0, M.al(0.6, 1.0), 0.0)
	for i in 6:                                                  # ceux qui ont dormi là en attendant un vol
		var c := pt(TAU * (i + 0.2) / 6, M.al(26, 34)); M.bagages(c.x, c.y, 6, 2.4)
		for k in 3: M.o(M.choix(["aero/valise_coque", "rue/cartons", "ph/concrete_road_barrier", "aero/chariot_bagages", "rue/cageots"]), c.x + M.al(-3, 3), c.y + M.al(-3, 3), M.al(0, TAU))
	for i in 12: var a := TAU * (i + 0.5) / 12; var p := pt(a, 47.5); M.o("aero/banc3", p.x, p.y, -a - PI / 2); var q := pt(a + 0.1, 38.0); M.lampe(Vector3(q.x, 2.6, q.y), Color(1.0, 0.8, 0.55), 1.6, 11.0); M.d.poutre("alu_noir", Vector3(q.x, 0, q.y), Vector3(q.x, 2.5, q.y), 0.08, 0.08); M.d.fut("lampe_chaude", Vector3(q.x, 2.5, q.y), 0.16, 0.16, 0.3, 10)
	for i in 10: var p := pt(M.al(0, TAU), M.al(20, 84)); M.infecte(p.x, p.y, "jardin")
	for i in 5: var p := pt(M.al(0, TAU), M.al(20, 84)); M.mort(M.choix(["civil", "femme"]), p.x, p.y); M.bagages(p.x + 1, p.y, 4, 2.0)
	M.repere("jardin", C.x + 30, C.y + 3, PI / 2)

func _disque(_m: String, r: float, y: float) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 64:
		var a := TAU * i / 64; var b := TAU * (i + 1) / 64
		for p in [Vector2.ZERO, Vector2(cos(a), sin(a)) * r, Vector2(cos(b), sin(b)) * r]: st.set_normal(Vector3.UP); st.set_uv(p * 0.3); st.set_tangent(Plane(1, 0, 0, 1)); st.add_vertex(Vector3(C.x + p.x, y, C.y + p.y))
	var mi := MeshInstance3D.new(); mi.mesh = st.commit()
	var m := StandardMaterial3D.new(); m.albedo_texture = load(AeroBati.PH + "grass_ground_diff.jpg"); m.normal_enabled = true; m.normal_texture = load(AeroBati.PH + "grass_ground_nor.jpg"); m.roughness = 1.0; m.albedo_color = Color("#a9b98c")
	mi.material_override = m; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; M.add_child(mi)

func _acces() -> void:
	var n := M.dehors
	# la grande rampe de l'est : les piétons y montent, des bornes arrêtent les voiturettes au pied
	for s in [1.0, -1.0]:
		var bas := R + 52.0 if s > 0 else R + 18.0; var l := 11.0 if s > 0 else 4.0
		var a := C + Vector2(s * bas, 0); var b := C + Vector2(s * (R - 0.6), 0)
		n.bande(a, b, l, 0.0, Y)
		var k := 10
		for i in k:
			var p := a.lerp(b, float(i) / k); var q := a.lerp(b, float(i + 1) / k); var ya := Y * i / k; var yb := Y * (i + 1) / k; var h := l / 2
			var P := [Vector3(p.x, ya, p.y - h), Vector3(p.x, ya, p.y + h), Vector3(q.x, yb, q.y + h), Vector3(q.x, yb, q.y - h)]
			if s > 0: M.b.quad("beton_sale", P[3], P[0], P[1], P[2])
			else: M.b.quad("beton_sale", P[1], P[2], P[3], P[0])
			for e in [-1.0, 1.0]:
				var u := Vector3(p.x, ya, p.y + h * e); var v := Vector3(q.x, yb, q.y + h * e); var u0 := Vector3(u.x, 0, u.z); var v0 := Vector3(v.x, 0, v.z)
				M.b.quad("beton", u, v, v0, u0); M.b.quad("beton", v, u, u0, v0)
				M.d.poutre("alu", u + Vector3(0, 1.05, 0), v + Vector3(0, 1.05, 0), 0.07, 0.07); M.d.poutre("alu", u, u + Vector3(0, 1.05, 0), 0.05, 0.05); M.d.quad("garde", u + Vector3(0, 1, 0), v + Vector3(0, 1, 0), v + Vector3(0, 0.05, 0), u + Vector3(0, 0.05, 0))
		for e in [-1.0, 1.0]: n.mur(minf(a.x, b.x), C.y + e * l / 2 - 0.12, maxf(a.x, b.x), C.y + e * l / 2 + 0.12, 1.1)
		# le porche et ses parois de verre
		var x = C.x + s * R
		for e in [-1.0, 1.0]:
			var F := pt((0.0 if s > 0 else PI) + e * TAU / N, R); var g := Vector2(C.x + s * (R - 0.3), C.y + e * l / 2)
			M.vitrage(g.x, g.y, F.x, F.y, Y, Y + H, 3.4, [], 0.0, 0.0, "verre", 6.0)
		M.b.boite("alu", x - 0.4, Y + 3.4, C.y - l / 2, x + 0.4, Y + H, C.y + l / 2, 7)
		if s > 0:
			M.panneau("SATELLITE  ·  PORTES S01 – S14", Vector3(x + 0.6, Y + 4.4, C.y), PI / 2, 9.0, 1.2, "jaune", Color("#17191a"), 0.0, false, true)
			for i in 7: var z := C.y - 4.8 + i * 1.6; M.d.fut("jaune", Vector3(a.x + 1.5, 0, z), 0.11, 0.11, 0.95, 12); n.mur(a.x + 1.4, z - 0.1, a.x + 1.6, z + 0.1, 1.0)
			M.lampe(Vector3(x + 2, Y + 3.2, C.y), Color(1.0, 0.8, 0.5), 2.4, 14.0)
	# les deux escaliers du jardin
	for s in [1.0, -1.0]:
		var a := C + Vector2(s * RI, 0); var b := C + Vector2(s * 79.0, 0); n.bande(a, b, 8.0, Y, 0.0)
		for i in 31:
			var t0 := i / 31.0; var t1 := (i + 1) / 31.0; var xa := lerpf(a.x, b.x, t0); var xb := lerpf(a.x, b.x, t1); var y := Y * (1.0 - t0)
			M.d.boite("granit", minf(xa, xb), 0, C.y - 4, maxf(xa, xb), y, C.y + 4, 5)
		for e in [-1.0, 1.0]:
			M.d.poutre("alu", Vector3(a.x, Y + 1.0, C.y + 4 * e), Vector3(b.x, 1.0, C.y + 4 * e), 0.07, 0.07); n.mur(minf(a.x, b.x), C.y + 4 * e - 0.12, maxf(a.x, b.x), C.y + 4 * e + 0.12, 1.1)
			for i in 6: var t := i / 5.0; M.d.poutre("alu", Vector3(lerpf(a.x, b.x, t), Y * (1 - t), C.y + 4 * e), Vector3(lerpf(a.x, b.x, t), Y * (1 - t) + 1.0, C.y + 4 * e), 0.05, 0.05)
			# le garde-corps qui rejoint l'escalier
			var F := pt((0.0 if s > 0 else PI) + e * TAU / N, RI + 0.2); var g := Vector2(C.x + s * (RI + 0.2), C.y + e * 4.0); M.dehors.mur_biais(g, F, 0.25, 1.1); M.d.poutre("alu", Vector3(g.x, Y + 1.1, g.y), Vector3(F.x, Y + 1.1, F.y), 0.08, 0.06); M.d.quad("garde", Vector3(g.x, Y + 1.05, g.y), Vector3(F.x, Y + 1.05, F.y), Vector3(F.x, Y + 0.08, F.y), Vector3(g.x, Y + 0.08, g.y))

func _postes() -> void:
	for i in 14:
		var a := (i + 0.5) / 14.0 * TAU
		if absf(sin(a / 2)) < 0.25 or absf(cos(a / 2)) < 0.12: continue
		var d2 := Vector2(cos(a), sin(a)); var num := "S%02d" % (i + 1)
		var q := M.poste(C + d2 * (R - 0.2), d2, num, i != 9, 0.55)
		# la porte d'embarquement, dans la façade, face à la passerelle
		var S: Vector2 = q.S; var B := Basis(Vector3.UP, atan2(-d2.x, -d2.y)); var f: Vector3 = Vector3(S.x, Y, S.y) - Vector3(d2.x, 0, d2.y) * 0.9
		if not q.ouvre: M.d.boite_r("acier", f, Vector3(3.0, 2.6, 0.12), atan2(-d2.x, -d2.y))
		M.d.boite_r("alu_noir", f + Vector3(0, 2.6, 0), Vector3(3.4, 0.4, 0.4), atan2(-d2.x, -d2.y), 7)
		M.panneau(num, f + Vector3(0, 3.5, 0) + B * Vector3(0, 0, 0.6), atan2(-d2.x, -d2.y), 2.2, 1.1, "jaune", Color("#17191a"), 0.6, false, i % 3 != 1)
		var pu: Vector3 = f + B * Vector3(3.4, 0, 3.0); M.d.boite_r("blanc", pu, Vector3(1.8, 1.05, 0.7), atan2(-d2.x, -d2.y)); M.d.boite_r("bois_clair", pu + Vector3(0, 1.05, 0), Vector3(2.0, 0.05, 0.85), atan2(-d2.x, -d2.y), 7); M.dehors.boite(Vector2(pu.x, pu.z), Vector2(1.8, 0.7), atan2(-d2.x, -d2.y), 1.1); M.o("labo/ordinateur", pu.x, pu.z, atan2(-d2.x, -d2.y) + PI, 0.7, 0.0, Y + 1.1)
		if i % 3 == 0: var t: Vector2 = q.t; var w: Vector2 = C + d2 * (R + 36) - t * 7; M.o("aero/tracteur", w.x, w.y, a); M.o("aero/chariot_bagages", w.x + 4 * d2.x, w.y + 4 * d2.y, PI / 2 - a)
		if i % 4 == 2: var w: Vector2 = C + d2 * (R + 56) + q.t * 5.6; M.o("aero/escalier_avion", w.x, w.y, q.ry + PI / 2)

func _meubles() -> void:
	var n := M.dehors
	# les salles d'attente, face aux avions
	for i in 60:
		var a := TAU * (i + 0.5) / 60
		if absf(sin(a / 2)) < 0.07 or absf(cos(a / 2)) < 0.07: continue
		for r in [114.0, 118.5, 123.0]:
			if M.alea.randf() < 0.22: continue
			var p := pt(a, r); M.o("aero/chaises", p.x, p.y, -a + PI / 2 + (PI if r != 118.5 else 0.0) + M.al(-0.05, 0.05))
		if i % 3 == 0: var p := pt(a + 0.05, 110.5); M.o(M.choix(["aero/palmier", "aero/plante"]), p.x, p.y, 0.0)
		if i % 4 == 1: var p := pt(a, 111.0); M.bagages(p.x, p.y, M.alea.randi_range(3, 7), 3.0)
		if i % 5 == 2: var p := pt(a, M.al(104, 122)); M.mort(M.choix(["civil", "femme", "costume", "employee"]), p.x, p.y)
		if i % 2 == 0: var p := pt(a, M.al(102, 122)); M.infecte(p.x, p.y, "satellite")
	# les kiosques, côté jardin
	var K := [[0.55, "CAFÉ DU JARDIN", "cafe"], [1.15, "PRESSE", "presse"], [1.95, "SOUVENIRS", "presse"], [2.55, "BOULANGERIE", "cafe"], [3.75, "PHARMACIE", "presse"], [4.35, "BAR", "cafe"], [5.1, "CHANGE", "bureau"], [5.7, "JOUETS", "presse"]]
	for k in K:
		var a: float = k[0]; var ry := -a + PI / 2
		var c := p3(a, 97.5, Y); var B := Basis(Vector3.UP, ry)      # +z = vers l'extérieur
		var L := 11.0
		M.d.boite_r("bois", c + B * Vector3(0, 0, 2.4), Vector3(L, 1.1, 0.6), ry); M.d.boite_r("marbre", c + B * Vector3(0, 1.1, 2.4), Vector3(L + 0.2, 0.05, 0.8), ry, 7); n.boite(Vector2((c + B * Vector3(0, 0, 2.4)).x, (c + B * Vector3(0, 0, 2.4)).z), Vector2(L, 0.6), ry, 1.15)
		M.b.boite_r("bois", c + B * Vector3(0, 0, -2.8), Vector3(L, 3.4, 0.2), ry); n.boite(Vector2((c + B * Vector3(0, 0, -2.8)).x, (c + B * Vector3(0, 0, -2.8)).z), Vector2(L, 0.3), ry, 3.4)
		M.b.boite_r("noir", c + Vector3(0, 3.4, 0), Vector3(L + 0.4, 0.7, 6.4), ry, 7)
		M.texte(k[1], c + B * Vector3(0, 3.75, 3.23), ry, 0.46, Color("#f1e2bd"), null, false); M.texte(k[1], c + B * Vector3(0, 3.75, -3.23), ry + PI, 0.46, Color("#f1e2bd"), null, false)
		for e in [-1.0, 1.0]: M.d.boite_r("lampe_chaude", c + B * Vector3(e * 3, 3.36, 0), Vector3(2.4, 0.04, 0.12), ry, 7)
		M.lampe(c + Vector3(0, 3.0, 0), Color(1.0, 0.78, 0.5), 2.0, 9.0)
		var gg: Array = {"CAFÉ DU JARDIN": ["encas", "encas", "boisson", "boisson"], "BOULANGERIE": ["encas", "encas", "encas", "boisson"], "BAR": ["boisson"], "PRESSE": ["livres", "livres", "presse", "presse"], "PHARMACIE": ["pharma"], "SOUVENIRS": ["souvenir"], "JOUETS": ["souvenir", "stock"], "CHANGE": ["livres", "stock"]}[k[1]]
		for i in 3: var q := c + B * Vector3(-3.6 + i * 3.6, 0, -2.45); AeroMeubles.etagere(M, q.x, q.z, ry, 3.5, 2.5, 5, 0.42, gg, "bois" if k[1] != "PHARMACIE" else "blanc", 0.72, false, Y, i == 1)
		if k[2] == "presse":
			for e in [-1.0, 1.0]: var q := c + B * Vector3(e * 4.6, 0, 5.4); AeroMeubles.gondole(M, q.x, q.z, ry + PI / 2, 2.4, 1.4, gg, "", "bois", 0.7)
		var eb := c + B * Vector3(1.0, 0, 4.4); AeroMeubles.eboulis(M, eb.x, eb.z, 1.8, 22, gg[0] if gg[0] != "boisson" else "encas")
		if k[2] == "cafe": var q := c + B * Vector3(-3, 1.15, 2.4); M.o("aero/cafe", q.x, q.z, ry + PI, 1.0, 0.0, q.y); var f := c + B * Vector3(4.7, 0, -1.6); AeroMeubles.frigo(M, f.x, f.z, ry)
		var cz := c + B * Vector3(1.6, 1.15, 2.4); M.o("magasin/caisse", cz.x, cz.z, ry + PI, 0.5, 0.0, cz.y)
		var g := c + B * Vector3(0, 0, 0.4); M.fouiller(g.x, g.z, "cuisine" if k[2] == "cafe" else ("caisse" if k[2] == "bureau" else ("medic" if k[1] == "PHARMACIE" else "papier")), 0.9)
		if k[2] == "cafe":
			for i in 4: var t := c + B * Vector3(-6 + i * 4, 0, 6.0 + (i % 2) * 2.4); M.o("aero/tables", t.x, t.z, M.al(0, 6), 1.0, 0.8)
	for i in 6: var a := [0.35, 1.55, 2.25, 3.45, 4.0, 5.4][i] as float; var p := pt(a, 93.6); M.o("souterrain/distributeur", p.x, p.y, -a + PI / 2); var q := pt(a, 95.0); M.fouiller(q.x, q.y, "distributeur", 1.0)
	for i in 12: var ta := TAU * (i + 0.35) / 12; var tp := pt(ta, 103.0); if absf(sin(ta / 2)) > 0.1 and absf(cos(ta / 2)) > 0.1: AeroMeubles.totem(M, tp.x, tp.y, -ta, i, i % 3 != 1)
	M.repere("satellite", C.x + R - 8, C.y, PI / 2); M.repere("rampe_satellite", C.x + R + 66, C.y + 4, PI / 2)
	var b := pt(PI, 88); M.repere("boite", C.x - 60, C.y - 7, 0.0)
	var v := pt(0.62, 122); M.repere("vue_t2", v.x, v.y, -PI / 2 - 0.62)
	var P := C + Vector2(R - 6, 0); M.panneau("← S01 – S07      S08 – S14 →", Vector3(P.x, Y + 4.2, P.y), PI / 2, 7.0, 0.8, "jaune", Color("#17191a"), 1.2, true, true)
