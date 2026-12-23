extends RefCounted
## Les deux terminaux (le 1, presque intact ; le 2, éventré, où l'hôtel repose sur le toit) et leurs jetées.
## Chaque terminal est décrit une fois : « t » = la distance depuis la façade de la ville (0) jusqu'aux pistes (120 m).

var M: AeroMonde
var zc := -110.0                 # façade côté ville
var sg := 1.0                    # 1 : le Terminal 1 (les pistes vers z négatif) ; -1 : le Terminal 2
var ruine := false
var no := 1
var niv: AeroNiveau
const NIV := AeroMonde.NIV
const H := 15.0                  # hauteur sous le toit du hall
const X0 := 20.0
const X1 := 480.0
const JETEES := {1: [75.0, 250.0, 425.0], 2: [110.0, 390.0]}

func z(t: float) -> float: return zc - sg * t
func ry(a: float) -> float: return a if sg > 0.0 else PI - a
func rect(x0: float, t0: float, x1: float, t1: float) -> Array: return [x0, minf(z(t0), z(t1)), x1, maxf(z(t0), z(t1))]

func batir(m: AeroMonde) -> void:
	M = m
	for k in [1, 2]:
		no = k; zc = -110.0 if k == 1 else 110.0; sg = 1.0 if k == 1 else -1.0; ruine = k == 2
		niv = M.dehors; M.n = niv
		_hall()
		_enregistrement()
		_surete()
		_boutiques()
		for i in JETEES[k].size(): _jetee(JETEES[k][i], i)
		_viaduc()
		_dessous()
		M.n = M.dehors
	_ville()

func _puits() -> Array: return [rect(26, 22, 34, 38), rect(462, 88, 470, 104)]

# ------------------------------------------------------------------ le grand hall
func _hall() -> void:
	var r := rect(X0, 0, X1, 120)
	niv.dalle(r[0], r[1], r[2], r[3], NIV)
	niv.zone_rect(r[0], r[1], r[2], r[3], "terminal%d" % no, NIV + H)
	M.plan_troue("terrazzo", r[0], r[1], r[2], r[3], NIV, _puits())
	# bandes de granit sombre au sol, dans le sens de la marche
	for x in range(44, 480, 52): _bande("granit", x - 1.5, 2, x + 1.5, 54)
	_bande("granit", X0 + 2, 77.5, X1 - 2, 81.5)
	# le socle (côté tarmac et côté ville) : béton, portes de service, rideaux de quai
	for e in [[X0, 0.0, X1, 0.0], [X0, 120.0, X1, 120.0], [X0, 0.0, X0, 120.0], [X1, 0.0, X1, 120.0]]:
		M.mur(e[0], z(e[1]), e[2], z(e[3]), 0.0, NIV - 0.02, "beton", 0.5, "", false)
	for x in range(30, 476, 14):
		if absf(x - 300) < 14: continue
		var za := z(120.27)
		if x % 28 == 2: M.quais.append(Vector2(x, za)); M.d.boite("rideau_fer", x - 2.2, 0, za - 0.06, x + 2.2, 3.6, za + 0.06); M.d.boite("jaune", x - 2.5, 0, za - 0.1, x - 2.2, 3.8, za + 0.1); M.d.boite("jaune", x + 2.2, 0, za - 0.1, x + 2.5, 3.8, za + 0.1)
	# façades
	var portes := []
	for i in 9: portes.append([24.0 + 52.0 * i, 5.0])
	M.vitrage(X0, z(0), X1, z(0), NIV, NIV + H, 4.0, portes, 0.34 if ruine else 0.05, 0.0, "verre", 3.75)
	var tj := []
	for x in JETEES[no]: tj.append([x - X0, 24.0])
	M.vitrage(X0, z(120), X1, z(120), NIV, NIV + H, 4.0, tj, 0.3 if ruine else 0.03, 0.0, "verre", 3.75)
	for x in [X0, X1]: M.vitrage(x, minf(z(0), z(120)), x, maxf(z(0), z(120)), NIV, NIV + H, 4.0, [], 0.3 if ruine else 0.03, 0.0, "verre", 3.75)
	for i in 9:                                                  # portes coulissantes à demi ouvertes
		var x := 44.0 + 52.0 * i
		for e in [-1.0, 1.0]: M.d.quad("verre_sale", Vector3(x + e * 1.4 - 0.9, NIV + 2.7, z(0.15)), Vector3(x + e * 1.4 + 0.9, NIV + 2.7, z(0.15)), Vector3(x + e * 1.4 + 0.9, NIV, z(0.15)), Vector3(x + e * 1.4 - 0.9, NIV, z(0.15))); niv.mur(x + e * 1.4 - 0.9, z(0.15) - 0.06, x + e * 1.4 + 0.9, z(0.15) + 0.06, 3.0)
		M.panneau("PORTE %d" % (i + 1), Vector3(x, NIV + 3.3, z(-0.4)), ry(0), 3.6, 0.7, "jaune")
	_toit()
	# poteaux
	for x in range(46, 480, 46):
		for t in [12.0, 55.0, 109.0]:
			if ruine and absf(x - 400) < 25 and t < 100: continue
			M.b.fut("panneau", Vector3(x, NIV, z(t)), 0.62, 0.5, H, 18, false)
			M.d.fut("alu", Vector3(x, NIV, z(t)), 0.68, 0.68, 0.25, 18)
			niv.mur(x - 0.5, z(t) - 0.5, x + 0.5, z(t) + 0.5, 40.0)
			if t == 55.0 and not (ruine and M.alea.randf() < 0.4): M.lampe(Vector3(x, NIV + 5.0, z(t) + sg * 1.5), Color(1.0, 0.92, 0.8), 1.8, 17.0, false, 0.0 if M.alea.randf() < 0.8 else 1.0)
	# le grand tableau des départs
	_tableau(250, 52.0)
	_escaliers()
	if ruine: _effondrement()

func _bande(m: String, x0: float, t0: float, x1: float, t1: float) -> void:
	var r := rect(x0, t0, x1, t1); M.d.plan(m, r[0], r[1], r[2], r[3], NIV + 0.006)

func _toit() -> void:
	var y := func(x: float) -> float: return NIV + H + 1.6 * sin((x - X0) / 460.0 * TAU * 2.0) + 1.0
	var nb := 40
	for i in nb:
		var a: float = lerpf(X0 - 4, X1 + 4, float(i) / nb); var c: float = lerpf(X0 - 4, X1 + 4, float(i + 1) / nb); var ya: float = y.call(a); var yc: float = y.call(c)
		for j in 5:
			var r := rect(a, -5 + j * 26.0, c, -5 + (j + 1) * 26.0)
			if ruine and (a + c) / 2 > 372 and (a + c) / 2 < 428 and j in [1, 2]: continue
			var lum: bool = i % 5 == 2 and j != 4                # bandes de verre dans le toit
			for s in [[0.0, false], [0.45, true]]:
				var p := Vector3(a, ya + s[0], r[1]); var q := Vector3(c, yc + s[0], r[1]); var u := Vector3(c, yc + s[0], r[3]); var v := Vector3(a, ya + s[0], r[3])
				if lum:
					if s[1]: M.b.quad("verre", p, q, u, v)
				elif s[1]: M.b.quad("tole", p, q, u, v)
				else: M.b.quad("panneau", v, u, q, p)
	for x in range(46, 480, 46):                                 # fermes d'acier
		if ruine and x > 372 and x < 428: continue
		var yy: float = y.call(float(x)) - 0.1
		var p := Vector3(x, yy, z(0)); var q := Vector3(x, yy, z(120))
		M.b.poutre("alu", p, q, 0.22, 0.3); M.b.poutre("alu", p - Vector3(0, 2.0, 0), q - Vector3(0, 2.0, 0), 0.18, 0.18)
		for k in 20: M.b.poutre("alu", p.lerp(q, k / 20.0) - Vector3(0, 2.0 * (k % 2), 0), p.lerp(q, (k + 1) / 20.0) - Vector3(0, 2.0 * ((k + 1) % 2), 0), 0.1, 0.1)
	for t in [-5.0, 125.0]: M.b.boite("alu", X0 - 4, NIV + H - 0.4, z(t) - 0.3, X1 + 4, NIV + H + 0.7, z(t) + 0.3, 7)
	M.texte("TERMINAL %d" % no, Vector3(250, NIV + H + 2.6, z(-5.4)), ry(0), 3.2, Color("#e9e6dc"), null, true)
	M.texte("AÉROPORT DU PONT AÉRIEN", Vector3(120, NIV + H + 0.15, z(-5.4)), ry(0), 0.75, Color("#1c2226"), null, true)

const VOLS := [["07:40", "LISBONNE", "NS 214", "A06"], ["07:55", "OSLO", "BO 871", "B12"], ["08:10", "MONTRÉAL", "AL 402", "C31"], ["08:25", "NICE", "MI 117", "A09"], ["08:40", "DAKAR", "OR 655", "B18"], ["09:05", "ATHÈNES", "NS 330", "C22"],
	["09:20", "RÉUNION", "AL 980", "C35"], ["09:35", "BREST", "MI 142", "A02"], ["09:50", "VIENNE", "BO 219", "B14"], ["10:15", "TOKYO", "AL 276", "C37"], ["10:30", "SÉVILLE", "NS 188", "A11"], ["10:45", "BÂLE", "LU 540", "B15"]]
func _tableau(x: float, t: float) -> void:
	var c := Vector3(x, NIV + 7.4, z(t)); var a := ry(0)
	M.d.boite_r("noir", c - Vector3(0, 2.6, 0), Vector3(26, 5.2, 0.5), 0, 7)
	M.d.boite_r("alu", c + Vector3(0, 2.6, 0), Vector3(26.4, 0.18, 0.7), 0, 7); M.d.boite_r("alu", c - Vector3(0, 2.75, 0), Vector3(26.4, 0.18, 0.7), 0, 7)
	for e in [-9.0, 9.0]: M.d.poutre("alu", c + Vector3(e, 2.6, 0), c + Vector3(e, 9.0, 0), 0.08, 0.08)
	for face in [0.0, PI]:
		var B := Basis(Vector3.UP, a + face); var o := c + B * Vector3(0, 0, 0.27)
		var J := Color("#e8b53a"); var W := Color("#dcd9cc"); var R := Color("#e0503a")
		M.texte("DÉPARTS", o + B * Vector3(-10.2, 2.1, 0), a + face, 0.62, J, null, false)
		for i in VOLS.size():
			var col := i / 6; var yy := 1.25 - (i % 6) * 0.68; var xx := -12.4 + col * 12.7
			for k in [[VOLS[i][0], 0.0, W], [VOLS[i][1], 1.9, W], [VOLS[i][2], 5.1, W], [VOLS[i][3], 7.4, J], ["ANNULÉ" if i % 5 != 3 else "RETARDÉ", 9.0, R]]:
				var l := M.texte(k[0], o + B * Vector3(xx + k[1], yy, 0), a + face, 0.36, k[2], null, false)
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT; l.offset.x = 0; l.visibility_range_end = 75.0
	M.lampe(c + Vector3(0, -3.4, sg * 2), Color(1.0, 0.8, 0.5), 1.2, 12)

func _escaliers() -> void:
	for p in [[26.0, 22.0], [462.0, 88.0]]:
		var x: float = p[0]; var t: float = p[1]
		var bas := _bas()
		var r := rect(x + 2.4, t, x + 5.6, t + 12); var r2 := rect(x, t, x + 8, t + 12)
		for v in [niv, bas]:
			v.rampe(r2[0], r2[1], r2[2], r2[3], 1, 0.0 if sg > 0 else NIV, NIV if sg > 0 else 0.0)
			var f := rect(x, t + 12, x + 8, t + 16); v.dalle(f[0], f[1], f[2], f[3], 0.0)
		# marches au milieu, deux escaliers mécaniques arrêtés de chaque côté
		var nb := 31
		for i in nb:
			var tt := t + 12.0 * i / nb; var h := NIV * (1.0 - float(i) / nb); var q := rect(x + 2.0, tt, x + 6.0, tt + 12.0 / nb)
			M.d.boite("granit", q[0], maxf(0.0, h - 0.4), q[1], q[2], h, q[3], 5)
		for e in [1.0, 7.0]:
			var id := "aero/escalator"; var ts := M.taille(id)
			var B := Basis(Vector3.UP, 0.0 if sg > 0 else PI).scaled(Vector3(1.0, 5.2 / 3.96, 1.0))
			M.o(id, x + e, z(t + 6), 0.0 if sg > 0 else PI, 1.0, 0.0, 0.0)
			var k := "%s|%d|%d|%s" % [id, floori((x + e) / 64.0), floori(z(t + 6) / 64.0), M.n.nom]
			var c := ts.position + ts.size * 0.5; c.y = 0
			M.lots[k][-1] = Transform3D(B, Vector3(x + e, 0.02, z(t + 6)) - B * c)
		# la trémie : murs du dessous, garde-corps du dessus
		var w := rect(x, t, x + 8, t + 16)
		M.n = niv
		for xx in [x, x + 8]:
			M.b.quad("platre", Vector3(xx, NIV, w[3] if xx == x else w[1]), Vector3(xx, NIV, w[1] if xx == x else w[3]), Vector3(xx, 0, w[1] if xx == x else w[3]), Vector3(xx, 0, w[3] if xx == x else w[1]))
			M.garde_corps(xx + (-0.1 if xx == x else 0.1), w[1], xx + (-0.1 if xx == x else 0.1), w[3], NIV)
			bas.mur(xx - 0.1, w[1], xx + 0.1, w[3], 40.0)
		M.garde_corps(x, z(t + 16.1), x + 8, z(t + 16.1), NIV)
		var y0 := rect(x, t + 15.99, x + 8, t + 16.0); M.b.boite("platre", x, 4.4, y0[1] - 0.2, x + 8, NIV, y0[3] + 0.2, AeroBati.COTES)
		var haut := rect(x, t - 0.2, x + 8, t); bas.mur(x, haut[1], x + 8, haut[3], 40.0)
		M.b.quad("platre", Vector3(x if sg > 0 else x + 8, NIV, z(t + 0.0)), Vector3(x + 8 if sg > 0 else x, NIV, z(t)), Vector3(x + 8 if sg > 0 else x, 0, z(t)), Vector3(x if sg > 0 else x + 8, 0, z(t)))
		M.passage(w, "y", NIV * 0.5, bas, niv)
		M.panneau("↓  ARRIVÉES · BAGAGES" if x < 100 else "↓  PERSONNEL", Vector3(x + 4, NIV + 3.4, z(t - 0.5)), ry(0), 5.0, 0.7, "bleu", Color("#f0efe8"), 2.4)
		M.lampe(Vector3(x + 4, 4.0, z(t + 13)), Color(1.0, 0.9, 0.75), 1.6, 11.0, false, 0.0 if x < 100 else 1.0)

var _bas_n := {}
func _bas() -> AeroNiveau:
	if not _bas_n.has(no):
		var r := rect(X0 - 12, -4, X1 + 4, 132)
		_bas_n[no] = M.niveau("sous%d" % no, int(r[0]), int(r[1]), int(r[2]), int(r[3]))
	return _bas_n[no]

## Le Terminal 2 : le toit est tombé au bout est ; gravats, poutres, incendie qui couve.
func _effondrement() -> void:
	for i in 26:
		var x := M.al(376, 424); var t := M.al(24, 72)
		var s := Vector3(M.al(2, 7), M.al(0.2, 0.5), M.al(2, 6))
		M.b.boite_r(M.choix(["tole", "beton_casse", "beton_casse", "panneau"]), Vector3(x, NIV + M.al(0.0, 1.2), z(t)), s, M.al(0, TAU), 7, M.al(-0.45, 0.45))
	for i in 14:
		var p := Vector3(M.al(375, 425), NIV + 0.1, z(M.al(22, 74))); var a := M.al(0, TAU)
		M.b.poutre("rouille", p, p + Vector3(cos(a) * M.al(5, 12), M.al(1, 8), sin(a) * M.al(5, 12)), 0.22, 0.3)
	for i in 18: M.o(M.choix(["rue/gravats", "ville/gravats", "rue/briques"]), M.al(374, 426), z(M.al(20, 76)), M.al(0, TAU), M.al(0.9, 1.8), 0.6)
	for p in [[384, 30, 9, 8], [402, 44, 14, 14], [416, 62, 8, 9]]: 
		var r := rect(p[0], p[1], p[0] + p[2], p[1] + p[3]); niv.mur(r[0], r[1], r[2], r[3], 1.6)
	M.feux.append([Vector3(404, NIV + 0.4, z(38)), 2.4]); M.feux.append([Vector3(388, NIV + 0.3, z(66)), 1.4])

# ------------------------------------------------------------------ comptoirs d'enregistrement
func _enregistrement() -> void:
	for i in 8:
		var x := 70.0 + 52.0 * i
		if ruine and i == 6: continue
		var lettre := String.chr(65 + i)
		var noir := ruine and M.alea.randf() < 0.5
		# le tapis au milieu, les pupitres des deux côtés, le bandeau lumineux au-dessus
		var r := rect(x - 1.2, 16, x + 1.2, 44); M.d.boite("alu", r[0], NIV, r[1], r[2], NIV + 0.35, r[3]); var r3 := rect(x - 0.75, 16, x + 0.75, 44); M.d.boite("caoutchouc", r3[0], NIV + 0.35, r3[1], r3[2], NIV + 0.4, r3[3]); niv.mur(r[0], r[1], r[2], r[3], 0.95)
		for e in [-1.0, 1.0]:
			for k in 7:
				var t: float = 18.0 + k * 3.8; var px: float = x + e * 3.6
				M.d.boite_r("blanc", Vector3(px, NIV, z(t)), Vector3(0.7, 1.08, 1.7), 0); M.d.boite_r("bois_clair", Vector3(px, NIV + 1.08, z(t)), Vector3(0.95, 0.05, 1.85), 0, 7)
				M.d.boite_r("alu", Vector3(px, NIV, z(t + 1.45)), Vector3(1.6, 0.32, 0.85), 0); M.d.boite_r("caoutchouc", Vector3(px, NIV + 0.32, z(t + 1.45)), Vector3(1.6, 0.02, 0.7), 0)
				M.o("labo/ordinateur", px - e * 0.1, z(t), PI / 2 * -e, 0.7, 0.0, NIV + 1.13)
				if M.alea.randf() < 0.7: M.o("labo/chaise_bureau", px - e * 1.1 + M.al(-0.2, 0.2), z(t) + M.al(-0.3, 0.3), M.al(0, TAU), 1.0, 0.0)
				niv.mur(px - 0.45, z(t) - 0.95, px + 0.45, z(t) + 0.95, 1.12)
				M.d.boite_r("noir", Vector3(px - e * 0.6, NIV + 2.45, z(t)), Vector3(0.12, 0.55, 1.5), 0, 7)
				if not noir and k % 2 == i % 2: M.d.boite_r("lampe_bleue", Vector3(px - e * 0.53, NIV + 2.5, z(t)), Vector3(0.02, 0.42, 1.36), 0, 7); M.texte("%s%d" % [lettre, k + (1 if e < 0 else 8)], Vector3(px - e * 0.5, NIV + 2.72, z(t)), PI / 2 * e, 0.26, Color("#0e2a3a"), null, false)
			var rr := rect(x + e * 3.0 - 0.1, 16, x + e * 3.0 + 0.1, 45); M.d.boite("alu", rr[0], NIV + 3.0, rr[1], rr[2], NIV + 3.4, rr[3], 7)
			for k in 3: M.d.poutre("alu", Vector3(x + e * 3.0, NIV, z(17 + k * 13.4)), Vector3(x + e * 3.0, NIV + 3.0, z(17 + k * 13.4)), 0.12, 0.12)
			# files d'attente
			for a in 3:
				for k in 5:
					M.o("aero/potelet", x + e * (6.6 + a * 2.0) + M.al(-0.1, 0.1), z(18 + k * 5.4), 0, 1.0, 0.0 if a == 1 else -1.0)
					if k < 4 and M.alea.randf() < 0.75: M.d.poutre("bleu", Vector3(x + e * (6.6 + a * 2.0), NIV + 0.9, z(18 + k * 5.4)), Vector3(x + e * (6.6 + a * 2.0), NIV + 0.9, z(23.4 + k * 5.4)), 0.012, 0.06)
		M.panneau(lettre, Vector3(x, NIV + 4.6, z(15.5)), ry(0), 2.0, 1.7, "jaune")
		M.neon(x, NIV + 3.0, z(24), 0.4, 6.0, not noir, 1.5, 12.0, "lampe", 0.0 if i % 3 else 1.0); M.neon(x, NIV + 3.0, z(37), 0.4, 6.0, not noir and i % 2 == 0)
		M.bagages(x + 10 + M.al(-3, 3), z(M.al(10, 44)), M.alea.randi_range(4, 9), 3.2); M.bagages(x - 10, z(M.al(4, 44)), 5, 2.4, false)
		if i % 2 == 0: M.mort(M.choix(["civil", "femme", "costume"]), x + 12, z(M.al(8, 44)))
		M.infecte(x + 14, z(M.al(6, 50)), "terminal%d" % no); M.infecte(x - 13, z(M.al(6, 50)), "terminal%d" % no)
	# bornes, bancs, chariots, plantes, distributeurs le long de la façade
	for i in 8:
		var x := 70.0 + 52.0 * i
		for k in 3: borne(x - 6 + k * 6, z(8.5), ry(0))
		for e in [-14.0, 14.0]: M.o("aero/chaises", x + e, z(3.2), ry(PI)); M.o("aero/chaises", x + e, z(4.6), ry(0)); M.o("aero/plante", x + e + 2.2, z(3.9), M.al(0, 6))
		if i % 2 == 0: M.o("souterrain/distributeur", x + 20, z(1.2), ry(PI)); M.fouiller(x + 20, z(2.2), "distributeur", 1.0)
	for i in 10: M.o("camp/barriere", M.al(40, 460), z(M.al(48, 54)), M.al(0, TAU))
	# le comptoir d'information, sous le tableau
	M.o("aero/accueil", 246, z(47.5), ry(PI / 2), 1.0, 1.0); M.panneau("INFORMATION", Vector3(250, NIV + 3.6, z(48.4)), ry(0), 4.4, 0.8, "bleu", Color("#f2f0e8"), 0.0)
	M.fouiller(248, z(46), "bureau", 0.9)
	for i in 14: AeroMeubles.totem(M, 57.0 + i * 30.0 + (3.0 if i % 2 else 0.0), z(50.0 if i % 2 else 80.5), PI / 2 if i % 3 == 0 else 0.0, i, not ruine or i % 3 == 1)

func borne(x: float, zz: float, a: float) -> void:
	M.d.boite_r("blanc", Vector3(x, M.n.sol(x, zz), zz), Vector3(0.55, 1.15, 0.4), a); M.d.boite_r("noir", Vector3(x, M.n.sol(x, zz) + 1.05, zz), Vector3(0.5, 0.5, 0.12), a, 7, -0.35)
	var B := Basis(Vector3.UP, a)
	M.d.boite_r("lampe_bleue" if M.alea.randf() < 0.35 and not ruine else "gris", Vector3(x, M.n.sol(x, zz) + 1.1, zz) + B * Vector3(0, 0, 0.065), Vector3(0.42, 0.36, 0.01), a, 7, -0.35)
	M.n.mur(x - 0.28, zz - 0.28, x + 0.28, zz + 0.28, 1.4)

# ------------------------------------------------------------------ sûreté
func _surete() -> void:
	# le mur qui sépare la zone publique, percé par la sûreté (160 → 360) et deux portes de service
	M.cloison(X0, z(57), 160, z(57), NIV, NIV + 4.6, [[60, 2.0, 2.4], [130, 2.0, 2.4]], "platre_bleu", 0.3)
	M.cloison(360, z(57), X1, z(57), NIV, NIV + 4.6, [[372 if not ruine else 440, 2.0, 2.4], [452, 2.0, 2.4]], "platre_bleu", 0.3)
	M.panneau("SÛRETÉ  ·  TOUTES LES PORTES", Vector3(260, NIV + 5.2, z(57)), ry(0), 16.0, 1.1, "bleu", Color("#f2f0e8"), 5.0)
	for i in 9:
		var x := 180.0 + 20.0 * i
		if i < 8:                                             # séparation entre deux files : bardage, main courante, vitre, affiches de consignes
			var r := rect(x + 9.95, 58, x + 10.05, 70); niv.mur(r[0], r[1], r[2], r[3], 1.5)
			M.d.boite("strie", r[0], NIV + 0.08, r[1], r[2], NIV + 0.92, r[3], 7); M.d.boite("noir", r[0] - 0.02, NIV, r[1], r[2] + 0.02, NIV + 0.08, r[3], 7); M.d.boite("alu", r[0] - 0.05, NIV + 0.92, r[1], r[2] + 0.05, NIV + 0.98, r[3], 7)
			for k in 7: M.d.poutre("alu", Vector3(x + 10, NIV, z(58 + k * 2.0)), Vector3(x + 10, NIV + 1.5, z(58 + k * 2.0)), 0.06, 0.06)
			for k in 6:
				if not (ruine and (i + k) % 3 == 0): M.d.boite("verre", x + 9.99, NIV + 0.98, minf(z(58.05 + k * 2.0), z(59.95 + k * 2.0)), x + 10.01, NIV + 1.46, maxf(z(58.05 + k * 2.0), z(59.95 + k * 2.0)), 4)
			for e in [-1.0, 1.0]:
				for k in 2: AeroMeubles.affiche(M, Vector3(x + 10 + e * 0.07, NIV + 0.5, z(61.0 + k * 6.0)), Basis(Vector3.UP, PI / 2 * e), 0.5, 0.7, i + k * 3)
		M.o("aero/portique", x, z(66), 0, 1.0, 0.0)
		for e in [-0.52, 0.52]: niv.mur(x + e - 0.1, z(66) - 0.28, x + e + 0.1, z(66) + 0.28, 2.2)
		for k in 4: M.o("aero/convoyeur", x + 3.2, z(60.6 + k * 2.0), 0, 1.0, 0.75)
		# l'appareil à rayons X
		var c := Vector3(x + 3.2, NIV + 0.7, z(64.6)); M.d.boite_r("gris", c, Vector3(1.4, 1.0, 2.2), 0, 7); M.d.boite_r("bleu", c + Vector3(0, 1.0, 0), Vector3(1.42, 0.06, 2.22), 0, 7)
		for e in [-1.11, 1.11]: M.d.boite_r("noir", c + Vector3(0, 0.05, e), Vector3(0.8, 0.5, 0.02), 0, 7)
		niv.mur(x + 2.5, c.z - 1.1, x + 3.9, c.z + 1.1, 1.8)
		M.o("magasin/caisse" if false else "bureau/classeur", x + 6.2, z(65), PI / 2, 1.0)
		M.o("labo/chaise_bureau", x + 5.2, z(64.2), M.al(0, 6), 1.0, 0.0)
		for k in 3: M.o("ph/plastic_container" if k else "ph/plastic_crate_02", x + 3.2 + M.al(-0.2, 0.2), z(60.4 + k * 2.6), M.al(0, 6), 0.8, 0.0, NIV + 0.76)
		if i % 2 == 0: M.bagages(x + 1.5, z(70.5), 5, 2.0); M.infecte(x, z(73), "terminal%d" % no)
		M.neon(x, NIV + 4.4, z(65), 3.0, 0.4, not ruine or i % 3 == 0, 1.5, 11.0, "lampe", 1.0 if i % 4 == 1 else 0.0)
		for e in [-1.4, 1.4]: M.d.poutre("alu_noir", Vector3(x + e, NIV + 4.45, z(65)), Vector3(x + e, NIV + H - 1.0, z(65)), 0.02, 0.02)

# ------------------------------------------------------------------ boutiques, toilettes, salons
func _boutiques() -> void:
	var L := [[100, 86, 134, 106, "PHARMACIE", "pharma"], [146, 86, 212, 108, "HORS TAXES", "parfum"], [288, 86, 316, 106, "PRESSE · LIVRES", "presse"], [322, 86, 362, 108, "BRASSERIE DU TERMINAL", "cafe"], [22, 84, 50, 116, "TOILETTES", "wc"], [372, 86, 404, 106, "SALON ALTITUDE", "salon"]]
	if ruine: L = [[136, 86, 168, 106, "PHARMACIE", "pharma"], [178, 86, 236, 108, "HORS TAXES", "parfum"], [262, 86, 296, 108, "BRASSERIE", "cafe"], [22, 84, 50, 116, "TOILETTES", "wc"], [304, 86, 340, 106, "PRESSE", "presse"], [430, 84, 456, 106, "OBJETS TROUVÉS", "stock"]]
	for b in L: boutique(b)
	# la place centrale, avant les jetées : bancs, plantes, bornes, bagages
	for i in 14:
		var x := 60.0 + i * 30.0
		for e in [111.0, 112.6]:
			if JETEES[no].any(func(j): return absf(j - x) < 14.0): continue
			M.o("aero/banc3", x, z(e), ry(0 if e < 112 else PI)); M.o("aero/banc3", x + 3.0, z(e), ry(0 if e < 112 else PI))
		M.o("aero/plante" if i % 2 else "aero/palmier", x + 5.6, z(111.8), M.al(0, 6))
	for i in 12: M.bagages(M.al(60, 450), z(M.al(78, 84)), M.alea.randi_range(2, 6), 2.2)
	for i in 9:
		M.infecte(M.al(50, 450), z(M.al(77, 85)), "terminal%d" % no); M.mort(M.choix(["femme", "civil", "employee", "policier"]), M.al(50, 450), z(M.al(77, 84)))
	for i in JETEES[no].size():
		var l: String = ["A", "B", "C"][i] if no == 1 else ["D", "E"][i]
		M.panneau("PORTES %s1 – %s10" % [l, l], Vector3(JETEES[no][i], NIV + 5.0, z(118)), ry(0), 9.0, 1.2, "jaune", Color("#17191a"), 6.0)
	# chaque boutique donne aussi sur la grande allée : néons suspendus
	for i in 18: M.neon(38.0 + i * 25.0, NIV + 5.2, z(79.5), 5.0, 0.3, (not ruine and i % 3 != 2) or i % 5 == 0, 1.6, 14.0, "lampe", 1.0 if i % 7 == 3 else 0.0)

func boutique(q: Array) -> void:
	var x0: float = q[0]; var t0: float = q[1]; var x1: float = q[2]; var t1: float = q[3]; var k: String = q[5]
	var h := NIV + 4.0; var mi := (x0 + x1) / 2
	var sol: String = {"pharma": "carreau_blanc", "parfum": "granit", "presse": "lino", "cafe": "bois", "wc": "carreau_blanc", "salon": "moquette", "stock": "beton_sale"}[k]
	var mur: String = {"pharma": "platre", "parfum": "blanc", "presse": "platre", "cafe": "bois", "wc": "carreau_mur", "salon": "papier", "stock": "platre_use"}[k]
	_bande(sol, x0, t0, x1, t1)
	var r := rect(x0, t0, x1, t1)
	M.b.plan("plafond", r[0], r[1], r[2], r[3], h, true); M.b.plan("panneau", r[0], r[1], r[2], r[3], h + 0.3)
	niv.zone_rect(r[0], r[1], r[2], r[3], "terminal%d" % no, h)
	if k == "wc": M.cloison(x0, z(t0), x1, z(t0), NIV, h + 0.3, [[x0 + 7, 1.6, 2.3], [x1 - 7, 1.6, 2.3]], "platre", 0.2, "platre") 
	else:
		var L := x1 - x0
		M.vitrage(x0, z(t0), x1, z(t0), NIV, h, 2.5, [[L * 0.3, 3.0], [L * 0.75, 3.0]], 0.5 if ruine else 0.22, 0.0, "verre", 4.0); M.mur(x0, z(t0 - 0.12), x1, z(t0 - 0.12), h - 0.75, h + 0.3, "noir", 0.12, "", false, M.d)
	M.texte(q[4], Vector3(mi, h - 0.2, z(t0 - 0.2)), ry(0), 0.5, Color("#f1e7cf"), null, false); M.lampe(Vector3(mi, h - 0.4, z(t0 - 2.0)), Color(1.0, 0.85, 0.6), 1.0, 8.0)
	M.cloison(x0, z(t1), x1, z(t1), NIV, h + 0.3, [] if k in ["wc"] else [[x1 - 3, 1.4, 2.2]], mur, 0.2, "platre") if sg < 0 else M.cloison(x0, z(t1), x1, z(t1), NIV, h + 0.3, [] if k in ["wc"] else [[x1 - 3, 1.4, 2.2]], mur, 0.2, "platre")
	for x in [x0, x1]: M.mur(x, r[1], x, r[3], NIV, h + 0.3, mur, 0.2)
	var nx := maxi(1, roundi((x1 - x0) / 9.0)); var nt := maxi(1, roundi((t1 - t0) / 9.0))
	for i in nx:
		for j in nt: M.neon(lerpf(x0, x1, (i + 0.5) / nx), h - 0.02, z(lerpf(t0, t1, (j + 0.5) / nt)), 2.4, 0.5, (M.alea.randf() < (0.35 if ruine else 0.6)), 1.4, 9.0, "lampe", 1.0 if M.alea.randf() < 0.2 else 0.0)
	match k:
		"pharma", "presse", "parfum", "stock":
			var nb := int((x1 - x0 - 6) / 4.0) if k != "pharma" else int((x1 - x0 - 6) / 5.0)
			for i in nb:
				for j in (2 if k != "pharma" else 1):
					if absf(lerpf(x0 + 4, x1 - 4, float(i) / maxi(1, nb - 1)) - x1 + 3) < 1.4 and j == 1: continue
					rayon(lerpf(x0 + 4, x1 - 4, float(i) / maxi(1, nb - 1)), z(t0 + 6 + j * (t1 - t0 - 9) * 0.55), k)
			for i in int((x1 - x0) / 3.0):
				if x0 + 1.8 + i * 3.0 > x1 - 5: break
				rayon_mur(x0 + 1.8 + i * 3.0, z(t1 - 0.45), ry(0), k)
			comptoir(x0 + 2.6, z(t0 + 3.4), k)
			if k == "pharma": pharmacie(x0, x1, t0, t1)
			if k == "pharma": M.o("butin/trousse", x0 + 2.6, z(t0 + 3.0), 0.4, 1.0, 0.0, NIV + 1.12); M.repere("pharmacie%d" % no, mi, z(t0 + 3), ry(0))
			if k == "stock": M.bagages(mi, z((t0 + t1) / 2), 26, 7.0)
		"cafe":
			M.d.boite_r("bois", Vector3(mi, NIV, z(t1 - 4.0)), Vector3((x1 - x0) * 0.6, 1.1, 0.7), 0); M.d.boite_r("granit", Vector3(mi, NIV + 1.1, z(t1 - 4.0)), Vector3((x1 - x0) * 0.6 + 0.2, 0.05, 0.9), 0, 7); niv.boite(Vector2(mi, z(t1 - 4.0)), Vector2((x1 - x0) * 0.6, 0.7), 0, 1.15)
			M.o("aero/cafe", mi - 3, z(t1 - 4.0), ry(PI), 1.0, 0.0, NIV + 1.15); _bar(mi, t1, x1 - x0)
			for i in int((x1 - x0 - 4) / 3.4):
				for j in 3:
					var p := Vector2(x0 + 3 + i * 3.4 + M.al(-0.3, 0.3), z(t0 + 3.2 + j * 3.6) + M.al(-0.3, 0.3))
					if M.alea.randf() < 0.82: M.o("aero/tables", p.x, p.y, M.al(-0.3, 0.3) + (PI / 2 if j % 2 else 0.0), 1.0, 0.8)
			for i in 5: M.fouiller(M.al(x0 + 3, x1 - 3), z(t1 - 5.2), "cuisine", 1.0); 
		"wc":
			M.mur(mi, r[1], mi, r[3], NIV, h, "carreau_mur", 0.2)
			for c in [x0, mi]:
				for i in 7:
					var tt := t0 + 8 + i * 1.6 + (0.0 if i < 20 else 0.0)
					if tt > t1 - 1: break
					M.o("aero/wc", c + 1.0, z(tt), PI / 2, 1.0); M.mur(c + 0.1, z(tt + 0.8), c + 1.9, z(tt + 0.8), NIV + 0.12, NIV + 2.1, "bleu", 0.04, "", false, M.d); niv.mur(c + 0.1, z(tt + 0.8) - 0.04, c + 1.9, z(tt + 0.8) + 0.04, 2.1)
				for i in 5: M.o("aero/lavabo", c + 13.4 - (0.0 if c == x0 else 0.0) if c == x0 else x1 - 0.5, z(t0 + 8 + i * 1.7), -PI / 2, 1.0, 0.9, NIV + 0.42)
				var gx: float = (mi if c == x0 else x1) - 0.12; M.d.quad("verre_sale", Vector3(gx, NIV + 2.3, r[1] + 6), Vector3(gx, NIV + 2.3, r[1] + 16), Vector3(gx, NIV + 1.1, r[1] + 16), Vector3(gx, NIV + 1.1, r[1] + 6))
				M.infecte(c + 7, z(t1 - 6), "terminal%d" % no); M.texte("♂" if c == x0 else "♀", Vector3(c + 9.0, NIV + 2.6, z(t0 - 0.13)), ry(0), 0.5, Color("#1d3b52"), null, true)
		"salon":
			for i in 3: M.o("aero/salon", x0 + 6 + i * 10, z(t0 + 9), ry(PI) if i % 2 else ry(0), 1.0, 0.7); M.o("aero/fauteuil", x0 + 5 + i * 10, z(t0 + 15), M.al(0, 6)); M.o("aero/fauteuil", x0 + 7.4 + i * 10, z(t0 + 15), M.al(0, 6)); M.o("aero/palmier", x0 + 1.2 + i * 10, z(t1 - 1.2), 0)
			M.d.boite_r("bois", Vector3(x0 + 5, NIV, z(t0 + 3.2)), Vector3(5, 1.1, 0.6), 0); niv.boite(Vector2(x0 + 5, z(t0 + 3.2)), Vector2(5, 0.6), 0, 1.1); M.fouiller(x0 + 5, z(t0 + 4.4), "bar", 1.0)
	M.infecte(mi, z((t0 + t1) / 2 + 1), "terminal%d" % no)

## Derrière le comptoir du café : frigos, étagère à bouteilles, carte au mur, vaisselle.
func _bar(mi: float, t1: float, l: float) -> void:
	for i in 3: AeroMeubles.frigo(M, mi - l * 0.28 + i * 1.32, z(t1 - 0.55), ry(0), 1.25, not ruine or i == 1)
	AeroMeubles.etagere(M, mi + 1.6, z(t1 - 0.4), ry(0), 3.6, 2.2, 5, 0.34, ["encas", "encas", "boisson", "boisson", "boisson"], "bois", 0.75, true, null, true)
	M.d.boite_r("noir", Vector3(mi + 6.0, NIV + 1.3, z(t1 - 0.2)), Vector3(3.4, 1.5, 0.06), 0, 7)
	var B := Basis(Vector3.UP, ry(0)); var o := Vector3(mi + 6.0, NIV + 2.6, z(t1 - 0.24)); M.texte("LA CARTE", o, ry(0), 0.2, Color("#e8cf94"), null, false)
	var L := ["Café  2,40", "Thé  2,90", "Tartine beurrée  3,20", "Soupe du jour  6,50", "Croque-monsieur  8,90", "Tarte aux pommes  5,50"]
	for i in 6: M.texte(L[i], o + Vector3(0, -0.26 - i * 0.17, 0), ry(0), 0.1, Color("#f2f0e8"), null, false)
	for i in 14: var x: float = mi + M.al(-l * 0.28, l * 0.28); M.d.fut("blanc", Vector3(x, NIV + 1.15, z(t1 - 4.0) + M.al(-0.3, 0.3)), 0.12, 0.13, 0.015, 12); M.d.fut("blanc", Vector3(x, NIV + 1.165, z(t1 - 4.0)), 0.035, 0.045, 0.08, 10, false) if i % 2 else null
	for i in 8: AeroMeubles.bouteille(M, Vector3(mi + 1.0 + i * 0.22, NIV + 1.15, z(t1 - 4.0) + M.al(-0.2, 0.2)), M.al(0.22, 0.32), 0.037, i)
	AeroMeubles.eboulis(M, mi + 2, z(t1 - 2.4), 2.0, 14, "encas"); M.o("ph/plastic_crate_03", mi - l * 0.1, z(t1 - 2.4), 0.4); M.o("ph/cardboard_box_01", mi + l * 0.2, z(t1 - 1.6), 1.2)
	for i in 4: M.lampe(Vector3(mi - l * 0.24 + i * l * 0.16, NIV + 2.3, z(t1 - 4.0)), Color(1.0, 0.76, 0.48), 1.5, 6.0) if i % 2 == 0 or not ruine else null; M.d.fut("alu_noir", Vector3(mi - l * 0.24 + i * l * 0.16, NIV + 2.5, z(t1 - 4.0)), 0.2, 0.05, 0.2, 12); M.d.fut("lampe_chaude", Vector3(mi - l * 0.24 + i * l * 0.16, NIV + 2.47, z(t1 - 4.0)), 0.15, 0.15, 0.03, 12); M.d.poutre("noir", Vector3(mi - l * 0.24 + i * l * 0.16, NIV + 2.7, z(t1 - 4.0)), Vector3(mi - l * 0.24 + i * l * 0.16, NIV + 4.0, z(t1 - 4.0)), 0.02, 0.02)

## Une gondole de magasin garnie sur ses deux faces, dans l'axe de l'allée.
func rayon(x: float, zz: float, k: String) -> void:
	if M.alea.randf() < 0.06: AeroMeubles.eboulis(M, x, zz, 2.0, 26, k); return
	var T: Array = {"pharma": ["DOULEUR", "SOINS", "BÉBÉ", "VOYAGE", "HYGIÈNE"], "presse": ["ROMANS", "MAGAZINES", "JEUX", "GUIDES"], "parfum": ["POUR ELLE", "POUR LUI", "COFFRETS", "SOLAIRES"], "stock": [""]}[k]
	var g: Array = {"pharma": ["pharma"], "presse": ["livres", "presse", "presse"] if M.alea.randf() < 0.6 else ["encas", "souvenir", "souvenir"], "parfum": ["parfum"] if M.alea.randf() < 0.7 else ["souvenir", "encas"], "stock": ["stock"]}[k]
	AeroMeubles.gondole(M, x, zz, PI / 2, 4.2, {"pharma": 1.55, "presse": 1.45, "parfum": 1.35, "stock": 1.9}[k], g, M.choix(T), {"pharma": "blanc", "presse": "bois", "parfum": "noir", "stock": "acier"}[k], 0.5 if ruine else 0.78, k == "parfum")
	if M.alea.randf() < 0.75: AeroMeubles.eboulis(M, x + M.choix([-1.3, 1.3]), zz + M.al(-1.6, 1.6), 1.1, M.alea.randi_range(8, 22), k)
	if M.alea.randf() < 0.4: M.fouiller(x + 0.7, zz, {"pharma": "medic", "presse": "papier", "parfum": "bar", "stock": "valise"}[k], 0.9)

func rayon_mur(x: float, zz: float, a: float, k: String) -> void:
	var g: Array = {"pharma": ["pharma"], "presse": ["livres", "livres", "presse", "presse"], "parfum": ["parfum"], "stock": ["stock"]}[k]
	AeroMeubles.etagere(M, x, zz, a, 2.96, 2.3, 6 if k != "stock" else 4, 0.45, g, {"pharma": "blanc", "presse": "bois", "parfum": "noir", "stock": "acier"}[k], 0.55 if ruine else 0.84, true, null, k == "parfum")
	if k != "stock": M.d.boite_r("lampe" if not ruine or M.alea.randf() < 0.4 else "lampe_eteinte", Vector3(x, NIV + 2.42, zz), Vector3(2.9, 0.05, 0.3), a, 7)

func comptoir(x: float, zz: float, k: String) -> void:
	M.d.boite_r("bois_clair" if k != "parfum" else "noir", Vector3(x, NIV, zz), Vector3(3.2, 1.05, 0.8), 0); M.d.boite_r("blanc", Vector3(x, NIV + 1.05, zz), Vector3(3.4, 0.05, 1.0), 0, 7); M.n.boite(Vector2(x, zz), Vector2(3.2, 0.8), 0, 1.1)
	M.o("labo/ordinateur", x + 0.8, zz, ry(PI), 0.7, 0.0, NIV + 1.1); M.fouiller(x, zz + sg * -1.0, "caisse", 0.9)
	var a := ry(0); var G: String = "encas" if k in ["presse", "stock"] else k
	AeroMeubles.etagere(M, x - 1.0, zz + sg * 0.1, a, 0.8, 0.5, 2, 0.26, [G], "blanc" if k != "parfum" else "noir", 0.9, false, NIV + 1.1)
	AeroMeubles.affiche(M, Vector3(x, NIV + 0.52, zz + sg * 0.405), Basis(Vector3.UP, a), 0.62, 0.93, {"pharma": 5, "parfum": 3}.get(k, 0), false, false)
	M.o("ph/stationery_supplies", x + 0.1, zz, 0.4, 1.0, 0.0, NIV + 1.1)

## La pharmacie : le grand comptoir au fond, ses armoires vitrées, la croix verte.
func pharmacie(x0: float, x1: float, t0: float, t1: float) -> void:
	var a := ry(0); var tc := t1 - 4.4
	for i in 3:
		var x := lerpf(x0 + 6.0, x1 - 8.0, i / 2.0); M.d.boite_r("blanc", Vector3(x, NIV, z(tc)), Vector3(3.4, 1.05, 0.75), 0); M.d.boite_r("marbre", Vector3(x, NIV + 1.05, z(tc)), Vector3(3.6, 0.05, 0.95), 0, 7); M.n.boite(Vector2(x, z(tc)), Vector2(3.4, 0.75), 0, 1.1)
		M.d.boite_r("lampe_verte", Vector3(x, NIV + 0.9, z(tc - 0.39)), Vector3(3.2, 0.03, 0.02), 0, 7)
		M.o("labo/ordinateur", x + 1.0, z(tc), ry(PI), 0.7, 0.0, NIV + 1.1); AeroMeubles.etagere(M, x - 0.9, z(tc - 0.1), a, 1.0, 0.5, 2, 0.26, ["pharma"], "blanc", 0.9, false, NIV + 1.1); M.o("ph/medical_box", x + 0.1, z(tc), 0.5, 1.0, 0.0, NIV + 1.1)
		M.texte(["ORDONNANCES", "CONSEIL", "URGENCES"][i], Vector3(x, NIV + 0.55, z(tc - 0.385)), a, 0.2, Color("#1d7a4a"))
	for i in 4: M.o("labo/armoire_labo", x0 + 5.0 + i * 1.6, z(t1 - 1.3), a)
	for e in [0.0, PI]:                                           # la croix, au-dessus de l'entrée
		var c := Vector3((x0 + x1) / 2 - 6.0, NIV + 3.55, z(t0 - 0.9)); var B := Basis(Vector3.UP, PI / 2 + e)
		M.d.boite_r("lampe_verte", c + B * Vector3(0, -0.16, 0.05), Vector3(0.95, 0.32, 0.08), PI / 2 + e, 7); M.d.boite_r("lampe_verte", c + B * Vector3(0, -0.475, 0.05), Vector3(0.32, 0.95, 0.08), PI / 2 + e, 7)
	M.d.poutre("alu_noir", Vector3((x0 + x1) / 2 - 6.0, NIV + 3.55, z(t0)), Vector3((x0 + x1) / 2 - 6.0, NIV + 3.55, z(t0 - 0.9)), 0.06, 0.06); M.lampe(Vector3((x0 + x1) / 2 - 6.0, NIV + 3.0, z(t0 - 1.6)), Color(0.3, 1.0, 0.55), 1.8, 8.0)
	M.o("ph/wheelchair_01", x1 - 5.0, z(t0 + 2.6), 0.8); M.o("ph/vintage_crutches_01", x1 - 1.0, z(t0 + 4.6), ry(PI / 2)); M.o("bat/pharmacie", x0 + 0.3, z(t0 + 8.0), PI / 2, 1.0, 0.0, NIV + 1.4)
	for p in [[x0 + 7, t0 + 4.0], [x1 - 9, t0 + 3.4], [x0 + 12, tc - 1.6], [x1 - 6, tc - 1.4]]: AeroMeubles.eboulis(M, p[0], z(p[1]), 1.5, 26, "pharma")
	M.o("hopital/perfusion", x1 - 6.4, z(t0 + 3.0), 0.0); M.o("ph/plastic_monobloc_chair_01", x1 - 7.4, z(t0 + 2.6), 2.4); M.o("ph/medical_tape", x0 + 8, z(tc), 0, 1.0, 0.0, NIV + 1.1)

# ------------------------------------------------------------------ jetées d'embarquement
func _jetee(cx: float, i: int) -> void:
	var l: String = ["A", "B", "C"][i] if no == 1 else ["D", "E"][i]
	var t1 := 435.0; var h := NIV + 5.4
	var r := rect(cx - 17, 120, cx + 17, t1)
	niv.dalle(r[0], r[1], r[2], r[3], NIV); niv.zone_rect(r[0], r[1], r[2], r[3], "jetee%s" % l, h)
	M.b.plan("terrazzo", r[0], r[1], r[2], r[3], NIV); M.b.plan("panneau", r[0], r[1], r[2], r[3], h, true); M.b.plan("gravier", r[0], r[1], r[2], r[3], h + 0.6)
	_bande("moquette", cx - 16.6, 124, cx - 5, t1 - 1); _bande("moquette", cx + 5, 124, cx + 16.6, t1 - 1)
	for e in [-1.0, 1.0]:                                        # le dessous : poteaux et poutres, on circule sous la jetée ? non : murs de service
		M.mur(cx + e * 17, z(120), cx + e * 17, z(t1), 0, NIV - 0.02, "beton", 0.4, "", false); M.mur(cx + e * 17.1, z(120), cx + e * 17.1, z(t1), h, h + 0.9, "alu", 0.3, "", false)
	M.mur(cx - 17, z(t1), cx + 17, z(t1), 0, NIV - 0.02, "beton", 0.4, "", false); M.mur(cx - 17, z(t1), cx + 17, z(t1), h, h + 0.9, "alu", 0.3, "", false)
	var places := []
	for k in 5: places.append(175.0 + 54.0 * k)
	for e in [-1.0, 1.0]:
		var tr := []
		var a0 := minf(z(120), z(t1))
		for k in 5:
			var jz: float = z(places[k]) + 11.0 * e                     # la porte avant gauche de l'avion
			tr.append([jz - a0, 3.0])
		# façade vitrée ; les portes d'embarquement y sont des sas fermés (ceux des avions qu'on visite s'ouvrent)
		M.vitrage(cx + e * 17, a0, cx + e * 17, maxf(z(120), z(t1)), NIV, h, 3.0, tr, 0.24 if ruine else 0.04, 0.0, "verre", 5.4)
		for k in 5: _porte(cx, e, z(places[k]), "%s%d" % [l, k * 2 + (1 if e < 0 else 2)], k, i)
	M.vitrage(cx - 17, z(t1), cx + 17, z(t1), NIV, h, 3.4, [], 0.2 if ruine else 0.0, 0.0, "verre", 5.4)
	# trottoirs roulants au milieu, kiosques et toilettes entre eux
	for k in 4:
		var t := 128.0 + k * 76.0; var fin := t + 46.0
		if fin > t1: break
		for e in [-1.0, 1.0]:
			_bande("strie", cx + e * 1.5 - 0.7, t, cx + e * 1.5 + 0.7, fin)
		for e in [-2.4, 0.0, 2.4]:
			var q := rect(cx + e - 0.12, t, cx + e + 0.12, fin); M.d.boite("alu", q[0], NIV, q[1], q[2], NIV + 0.2, q[3]); M.d.boite("noir", q[0] - 0.02, NIV + 0.94, q[1], q[2] + 0.02, NIV + 1.0, q[3], 7); M.d.quad("garde", Vector3(cx + e, NIV + 0.95, q[1]), Vector3(cx + e, NIV + 0.95, q[3]), Vector3(cx + e, NIV + 0.2, q[3]), Vector3(cx + e, NIV + 0.2, q[1])); niv.mur(q[0], q[1], q[2], q[3], 1.0)
		var kt := fin + 5.0
		if kt + 14 < t1:
			if k == 1: boutique([cx - 5, kt, cx + 5, kt + 13, "TOILETTES", "wcp"]) if false else _kiosque(cx, kt + 6, "presse")
			else: _kiosque(cx, kt + 6, "cafe")
	for k in 26: 
		var tt := 124.0 + k * 12.0
		if tt > t1 - 2: break
		for e in [-10.0, 10.0]: M.neon(cx + e, h - 0.02, z(tt), 0.35, 4.0, (k + (1 if e > 0 else 0)) % 3 != 1 and not (ruine and M.alea.randf() < 0.55), 1.4, 11.0, "lampe", 1.0 if M.alea.randf() < 0.12 else 0.0)
		if k % 3 == 0: M.infecte(cx + M.al(-13, 13), z(tt + 4), "jetee%s" % l)
	for k in 9: AeroMeubles.totem(M, cx + (4.6 if k % 2 else -4.6), z(136.0 + k * 34.0), 0.0, k + i, not ruine or k % 3 == 0)
	M.repere("jetee%s" % l, cx - 6, z(126), ry(PI))

func _porte(cx: float, e: float, pz: float, num: String, k: int, i: int) -> void:
	var x: float = cx + e * 17.0; var jz: float = pz + 11.0 * e; var face := -PI / 2 * e
	var B := Basis(Vector3.UP, face)
	# le sas : cadre, porte d'acier, numéro
	M.d.boite("alu_noir", x - 0.2, NIV + 2.6, jz - 1.7, x + 0.2, NIV + 3.0, jz + 1.7, 7)
	var ouvre: bool = M.has_meta("ouvertes") and num in M.get_meta("ouvertes")
	if not ouvre:
		M.d.boite("acier", x - 0.06, NIV, jz - 1.5, x + 0.06, NIV + 2.6, jz + 1.5); niv.mur(x - 0.1, jz - 1.5, x + 0.1, jz + 1.5, 40.0); M.d.boite("rouge", x - 0.09, NIV + 1.0, jz - 0.9, x + 0.09, NIV + 1.08, jz + 0.9)
	M.panneau(num, Vector3(x - e * 1.0, NIV + 3.5, jz), face, 1.9, 1.1, "jaune", Color("#17191a"), 0.6, false, true)
	M.texte("%s  %s" % [VOLS[(k * 3 + i) % 12][0], VOLS[(k * 3 + i) % 12][1]], Vector3(x - e * 0.86, NIV + 2.82, jz), face, 0.2, Color("#e8b53a"), null, false)
	# pupitre d'embarquement, écran
	var px: float = x - e * 3.2; M.d.boite_r("blanc", Vector3(px, NIV, jz - 2.6), Vector3(1.8, 1.05, 0.7), face); M.d.boite_r("bois_clair", Vector3(px, NIV + 1.05, jz - 2.6), Vector3(2.0, 0.05, 0.85), face, 7); niv.boite(Vector2(px, jz - 2.6), Vector2(1.8, 0.7), face, 1.1)
	M.o("labo/ordinateur", px, jz - 2.6, face + PI, 0.7, 0.0, NIV + 1.1)
	# rangées de sièges, valises, passagers qui ne sont jamais partis
	for a in 3:
		for c in 3:
			var q := Vector2(x - e * (3.2 + a * 3.0), pz - e * (2.0 + c * 4.6) )
			if absf(q.y - jz) < 4.0: continue
			for s in [0.0, PI]:
				if ruine and M.alea.randf() < 0.3: M.o("aero/chaises", q.x + M.al(-1, 1), q.y + M.al(-1, 1), M.al(0, TAU), 1.0, 0.0, NIV + 0.3, PI / 2); continue
				M.o("aero/chaises", q.x + (0.45 if s == 0.0 else -0.45) * 1.0, q.y, PI / 2 if s == 0.0 else -PI / 2)
	M.bagages(x - e * 8.0, pz - e * 5.0, M.alea.randi_range(3, 8), 5.0)
	if (k + i) % 2 == 0: M.mort(M.choix(["civil", "femme", "costume", "employee"]), x - e * M.al(3, 9), pz + M.al(-8, 4))
	M.infecte(x - e * 7.0, pz + 4.0, "jetee")
	if k % 2 == 0: M.o("souterrain/distributeur", x - e * 0.9, jz + 3.4 * 1.0, face); M.fouiller(x - e * 2.0, jz + 3.4, "distributeur", 1.0)
	# dehors : la passerelle et l'avion
	var vide: bool = ruine and (k * 2 + i) % 5 == 3
	M.poste(Vector2(x, pz), Vector2(e, 0), num, not vide, 0.85 if ruine else 0.45)
	if k % 5 == 1: M.o("aero/traiteur", x + e * 47.0, pz - e * 6.6, PI if e > 0 else 0.0)
	if k % 2 == 1: M.o("aero/repousseur", x + e * 13.0, pz, -PI / 2 * e)
	if k % 3 == 0: M.o("aero/tracteur", x + e * 34.0, pz - e * 7.0, 1.0); M.o("aero/chariot_bagages", x + e * 38.0, pz - e * 7.4, 1.2); M.o("aero/chariot_bagages", x + e * 41.8, pz - e * 8.0, 1.5); M.bagages(x + e * 40.0, pz - e * 5.0, 6, 3.0)
	if k % 4 == 2: M.o("aero/escalier_avion", x + e * 52.0, pz + e * 5.6, PI if e > 0 else 0.0, 1.0)

func _kiosque(x: float, t: float, k: String) -> void:
	var zz := z(t)
	M.d.boite("bois", x - 2.6, NIV, zz - 3.2, x + 2.6, NIV + 1.1, zz + 3.2); M.d.boite("granit", x - 2.75, NIV + 1.1, zz - 3.35, x + 2.75, NIV + 1.16, zz + 3.35, 7)
	M.d.boite("noir", x - 2.8, NIV + 2.9, zz - 3.4, x + 2.8, NIV + 3.4, zz + 3.4, 7)
	for a in [-2.6, 2.6]:
		for c in [-3.2, 3.2]: M.d.poutre("alu_noir", Vector3(x + a, NIV, zz + c), Vector3(x + a, NIV + 2.9, zz + c), 0.12, 0.12)
	niv.mur(x - 2.7, zz - 3.3, x + 2.7, zz + 3.3, 1.2)
	for a in [0.0, PI]: M.texte("CAFÉ · SANDWICHS" if k == "cafe" else "PRESSE · TABAC", Vector3(x, NIV + 3.15, zz + (3.42 if a == 0.0 else -3.42)), a, 0.36, Color("#f1e2bd"), null, false)
	if k == "cafe": M.o("aero/cafe", x, zz, 0, 1.0, 0.0, NIV + 1.16); M.o("ph/CoffeeCart_01", x + 4.6, zz + 1.0, 0.4); AeroMeubles.etagere(M, x + 1.2, zz, PI / 2, 3.0, 1.2, 3, 0.4, ["encas", "boisson", "boisson"], "bois", 0.7, false, NIV + 1.16)
	else:
		for e in [-1.0, 1.0]: AeroMeubles.etagere(M, x, zz + e * 1.0, 0.0 if e > 0 else PI, 4.0, 1.5, 4, 0.5, ["encas", "livres", "presse", "presse"], "bois", 0.8, false, NIV + 1.16)
	for c in [-5.0, 5.0]: M.o("aero/tables", x + M.al(-0.6, 0.6), zz + c, M.al(-0.4, 0.4), 1.0, 0.8)
	M.lampe(Vector3(x, NIV + 2.7, zz), Color(1.0, 0.8, 0.55), 1.8, 8.0); M.d.boite("lampe_chaude", x - 1.5, NIV + 2.86, zz - 0.1, x + 1.5, NIV + 2.9, zz + 0.1, 7)
	M.fouiller(x + 3.2, zz, "cuisine" if k == "cafe" else "papier", 1.0)

# ------------------------------------------------------------------ viaduc des départs, devant la façade
func _viaduc() -> void:
	var r := rect(2, -22, 498, 0)
	niv.dalle(r[0], r[1], r[2], r[3], NIV); M.b.plan("beton_sale", r[0], r[1], r[2], r[3], NIV)
	_bande("granit", 20, -5, 480, 0)
	var c := rect(-72, -22, 2, -5); niv.rampe(c[0], c[1], c[2], c[3], 0, 0.0, NIV); var f := rect(498, -22, 572, -5); niv.rampe(f[0], f[1], f[2], f[3], 0, NIV, 0.0)
	for q in [[-72.0, 0.0, 2.0, NIV], [498.0, NIV, 572.0, 0.0]]:
		for k in 8:
			var a: float = lerpf(q[0], q[2], k / 8.0); var b := lerpf(q[0], q[2], (k + 1) / 8.0); var ya := lerpf(q[1], q[3], k / 8.0); var yb := lerpf(q[1], q[3], (k + 1) / 8.0)
			M.b.quad("beton_sale", Vector3(a, ya, c[1]), Vector3(b, yb, c[1]), Vector3(b, yb, c[3]), Vector3(a, ya, c[3]))
			for s in [c[1], c[3]]:
				M.b.quad("beton", Vector3(a, ya, s), Vector3(b, yb, s), Vector3(b, 0, s), Vector3(a, 0, s)); M.b.quad("beton", Vector3(b, yb, s), Vector3(a, ya, s), Vector3(a, 0, s), Vector3(b, 0, s)); M.b.poutre("beton", Vector3(a, ya + 0.45, s), Vector3(b, yb + 0.45, s), 0.3, 0.9)
		niv.mur(q[0], c[1] - 0.2, q[2], c[1] + 0.2, 1.0); niv.mur(q[0], c[3] - 0.2, q[2], c[3] + 0.2, 1.0)
	# bords, mur de soutènement, garde-corps, marquage, arrêts
	M.mur(2, z(-22), 498, z(-22), 0, NIV - 0.02, "beton", 0.5, "", false); M.b.boite("beton", 2, NIV, z(-22) - 0.2, 498, NIV + 0.9, z(-22) + 0.2); niv.mur(2, z(-22) - 0.2, 498, z(-22) + 0.2, 1.0)
	for x in [2.0, 498.0]: var q := rect(x - 0.2, -5, x + 0.2, 0); M.b.boite("beton", q[0], 0, q[1], q[2], NIV + 0.9, q[3]); niv.mur(q[0], q[1], q[2], q[3], 1.0)
	for x in range(2, 498, 20): M.b.fut("beton", Vector3(x + 10, 0, z(-22.6)), 0.5, 0.5, NIV, 12, false)
	var P: Object = M.get_meta("peintre")
	P.ligne(Vector2(2, z(-13.5)), Vector2(498, z(-13.5)), 0.15, Color("#d9d8cf"), 3, 4.5, NIV + 0.02); P.ligne(Vector2(2, z(-5.6)), Vector2(498, z(-5.6)), 0.2, Color("#d6a419"), 0, 0, NIV + 0.02)
	for k in 5: for j in 5: P.ligne(Vector2(44 + k * 104 - 2 + j * 1.0, z(-21)), Vector2(44 + k * 104 - 2 + j * 1.0, z(-6)), 0.5, Color("#d9d8cf"), 0, 0, NIV + 0.02)
	for i in 22:
		var x := 14.0 + i * 22.0 + M.al(-4, 4)
		if M.alea.randf() < 0.18: continue
		M.o(M.choix(["ville/taxi", "ville/berline", "ville/suv", "ville/monospace", "ville/familiale", "ville/citadine", "ville/compacte"]), x, z(-8.0 if i % 3 else -17.5), M.al(-0.12, 0.12) + (PI / 2 if i % 2 else 0.0))
	M.o("ville/bus", 330, z(-17.2), PI / 2); M.o("ville/ambulance", 120, z(-16.5), 0.1); M.o("ville/police", 210, z(-9.0), 1.7)
	for i in 12: M.bagages(30 + i * 38, z(-2.6), 4, 2.0); M.o("ph/metal_trash_can" if i % 2 else "aero/banc3", 48 + i * 36, z(-1.6), ry(0))
	for i in 8: M.infecte(M.al(20, 480), z(M.al(-14, -3)), "viaduc"); M.mort(M.choix(["civil", "femme", "policier"]), M.al(20, 480), z(M.al(-14, -3)))
	for i in 10: M.lampe(Vector3(40 + i * 46, NIV + 6.0, z(-4)), Color(1.0, 0.78, 0.5), 2.0, 15.0, false, 0.0) if i % 3 != 1 else null

# ------------------------------------------------------------------ le niveau 0 : bagages, douane, couloirs, labo
func _dessous() -> void:
	var bas := _bas(); M.n = bas
	var h := 4.4; var Z := "sous%d" % no
	var r := rect(X0, 0, X1, 120)
	bas.zone_rect(r[0], r[1], r[2], r[3], Z, h)
	var trous := _puits()
	for q in [[20.0, 0.0, 210.0, 72.0, "terrazzo", "plafond"], [210.0, 0.0, 336.0, 72.0, "lino", "plafond"], [20.0, 72.0, 336.0, 120.0, "beton", "beton"], [336.0, 0.0, 480.0, 120.0, "carreau_blanc", "plafond"]]:
		var a := rect(q[0], q[1], q[2], q[3]); M.d.plan(q[4], a[0], a[1], a[2], a[3], 0.008); M.plan_troue(q[5], a[0], a[1], a[2], a[3], h, trous, true, M.d)
	# murs du tour, avec le sas des arrivées (ouest) et le quai des bagages (pistes)
	M.cloison(X0 + 0.3, r[1], X0 + 0.3, r[3], 0, h, [[z(60), 5.0, 3.0]], "platre", 0.1)
	M.mur(X1 - 0.3, r[1], X1 - 0.3, r[3], 0, h, "platre", 0.1); M.mur(X0, z(0.3), X1, z(0.3), 0, h, "platre", 0.1)
	M.cloison(X0, z(119.7), X1, z(119.7), 0, h, [[300, 7.0, 3.8]], "beton", 0.1)
	_sas(12, 57, 20, 63, "x", 16.0, "ARRIVÉES", 3.2); _sas(296, 120, 304, 128, "z", z(124), "QUAI BAGAGES", 4.0)
	var P := "platre_use" if ruine else "platre"
	# cloisons intérieures
	M.cloison(X0, z(72), 336, z(72), 0, h, [[110, 3.0, 2.6], [230, 2.0, 2.2], [310, 2.0, 2.2]], P, 0.2)
	M.cloison(210, z(0), 210, z(72), 0, h, [[z(58), 6.0, 2.8], [z(20), 3.0, 2.6]], P, 0.2)
	M.cloison(336, z(0), 336, z(120), 0, h, [[z(36), 2.4, 2.4], [z(96), 2.4, 2.4]], P, 0.25)
	# --- livraison des bagages : quatre tapis
	for i in 4: _tapis(48 + i * 42.0, 26.0 if i % 2 == 0 else 44.0, i + 1)
	for x in range(30, 210, 20):
		for t in [12.0, 36.0, 60.0]:
			if absf(x - 30) < 8 and t > 14 and t < 46: continue
			M.b.fut("panneau", Vector3(x, 0, z(t)), 0.4, 0.4, h, 14, false); bas.mur(x - 0.35, z(t) - 0.35, x + 0.35, z(t) + 0.35, 40)
			M.neon(x + 9, h - 0.02, z(t + 6), 3.0, 0.4, M.alea.randf() < (0.3 if ruine else 0.62), 1.5, 11, "lampe", 1.0 if M.alea.randf() < 0.2 else 0.0)
	for i in 8: M.o("aero/banc3", 60 + i * 18, z(68), ry(0)); M.infecte(M.al(40, 200), z(M.al(6, 66)), Z); M.o("aero/chariot_bagages" if i % 4 == 0 else "ph/industrial_storage_cart", M.al(40, 200), z(M.al(52, 66)), M.al(0, 6))
	M.panneau("SORTIE  →", Vector3(150, 3.4, z(58)), -PI / 2 , 4.0, 0.7, "jaune", Color("#17191a"), 0.6); M.panneau("DOUANE", Vector3(209, 3.4, z(58)), -PI / 2, 3.0, 0.6, "rouge", Color("#f2f0e8"), 0.6)
	# --- le tri des bagages : lignes de convoyeurs, conteneurs, chariots
	for k in 3:
		var t := 82.0 + k * 12.0
		for i in 34:
			var x := 40.0 + i * 8.0 
			if x > 326 or (absf(x - 300) < 5 and k == 2): continue
			for j in 4: M.o("aero/convoyeur", x + j * 2.0, z(t), PI / 2, 1.0, 0.75) if x + j * 2 < 326 and i % 6 != 5 else null
			if M.alea.randf() < 0.5: M.o(M.choix(AeroMonde.VALISES), x + M.al(0, 6), z(t), M.al(0, 6), 1.0, 0.0, 0.76)
		for i in 9: M.neon(50 + i * 32, h - 0.02, z(t + 5), 3.0, 0.3, M.alea.randf() < 0.5, 1.4, 11, "lampe" if i % 4 else "lampe_jaune", 1.0 if i % 5 == 2 else 0.0)
		for i in 5: M.infecte(M.al(40, 320), z(t + 6), Z)
	for i in 14: M.o(M.choix(["aero/chariot_bagages", "rue/palette", "rue/cartons", "ph/hand_truck", "camp/caisses", "ph/Barrel_01"]), M.al(40, 325), z(M.al(110, 116)) if i % 2 else z(M.al(74.5, 77)), M.al(0, 6))
	for i in 6: M.bagages(M.al(40, 320), z([76.5, 88.0, 100.0, 112.0][i % 4]), 9, 3.0)
	# --- couloirs du personnel : vestiaire, salle de repos, poste de sûreté, électricité, atelier
	for t in [24.0, 48.0]: M.cloison(210, z(t), 336, z(t), 0, h, [[226, 1.4], [252, 1.4], [280, 1.4], [306, 1.4], [328, 1.4]], P, 0.16)
	for x in [240.0, 266.0, 292.0, 316.0]:
		for e in [[0.0, 24.0], [48.0, 72.0]]: M.mur(x, z(e[0]), x, z(e[1]), 0, h, P, 0.16)
	_salle(210, 0, 240, 24, "vestiaire"); _salle(240, 0, 266, 24, "repos"); _salle(266, 0, 292, 24, "bureau"); _salle(292, 0, 316, 24, "elec"); _salle(316, 0, 336, 24, "stock")
	_salle(210, 48, 240, 72, "bureau"); _salle(240, 48, 266, 72, "surete"); _salle(266, 48, 292, 72, "infirmerie"); _salle(292, 48, 316, 72, "stock"); _salle(316, 48, 336, 72, "atelier")
	for i in 6: M.neon(222 + i * 20, h - 0.02, z(36), 2.4, 0.3, i % 2 == 0, 1.3, 10, "lampe" if i != 4 else "lampe_rouge", 1.0 if i == 2 else 0.0); M.infecte(222 + i * 20, z(36), Z)
	M.texte("PERSONNEL AUTORISÉ", Vector3(222, 2.7, z(71.8)), ry(0), 0.24, Color("#a5281f"))
	if no == 1: _labo(h)
	else: _nid(h)
	M.repere("bas%d" % no, 60, z(50), PI / 2)

func _sas(x0: float, t0: float, x1: float, t1: float, axe: String, s: float, nom: String, ht: float) -> void:
	var r := rect(x0, t0, x1, t1); var bas := _bas(); var P := [niv, bas]
	for v in P:
		M.n = v
		if axe == "x":
			for zz in [r[1], r[3]]: v.mur(x0, zz - 0.15, x1, zz + 0.15, 40.0)
		else:
			for x in [x0, x1]: v.mur(x - 0.15, r[1], x + 0.15, r[3], 40.0)
		if v == niv: v.zone_rect(r[0], r[1], r[2], r[3], "sous%d" % no, ht)
	var dedans := rect(x0, t0, x1, t1)
	if axe == "x":
		bas.mur(x0 - 0.2, r[1], x0, r[3], 40.0)
		niv.murs.append([x1 - 0.1, r[1], x1, r[3], 40.0, 0])
	else:
		var za := z(t1); bas.mur(x0, za - 0.1, x1, za + 0.1, 40.0)
		niv.murs.append([x0, z(t0) - 0.1, x1, z(t0) + 0.1, 40.0, 0])
	niv.dalle(r[0], r[1], r[2], r[3], 0.0)
	M.passage(dedans, axe, s, niv if axe == "x" or sg < 0 else bas, bas if axe == "x" or sg < 0 else niv)
	M.b.boite("panneau", r[0] - 0.3, ht, r[1] - 0.3, r[2] + 0.3, ht + 0.4, r[3] + 0.3, 7)
	if axe == "x":
		for zz in [r[1], r[3]]: M.vitrage(x0, zz, x1, zz, 0, ht, 2.6, [], 0.2, 0.0, "verre_sale", 3.2)
		M.panneau(nom, Vector3(x0 - 0.1, ht + 0.2, z((t0 + t1) / 2)), -PI / 2, 4.0, 0.6, "jaune")
	else:
		for x in [x0, x1]: M.b.boite("beton", x - 0.15, 0, r[1], x + 0.15, ht, r[3])
		M.panneau(nom, Vector3((x0 + x1) / 2, ht + 0.2, z(t1 + 0.2)), ry(PI), 5.0, 0.6, "jaune")
	M.lampe(Vector3((x0 + x1) / 2, ht - 0.4, (r[1] + r[3]) / 2), Color(1.0, 0.8, 0.5), 1.8, 10.0); M.d.boite("lampe_chaude", (x0 + x1) / 2 - 0.8, ht - 0.05, (r[1] + r[3]) / 2 - 0.1, (x0 + x1) / 2 + 0.8, ht, (r[1] + r[3]) / 2 + 0.1, 7)
	M.n = bas

func _tapis(x: float, t: float, nb: int) -> void:
	# un ovale de lames de caoutchouc, son socle d'inox, des valises qui n'ont jamais été reprises
	var c := Vector3(x, 0, z(t)); var A := 5.4; var R := 2.6
	var pt := func(s: float, r: float) -> Vector3:
		s = fposmod(s, 1.0); var L := 2 * (A * 2) + TAU * R; var q := s * L
		if q < A * 2: return c + Vector3(r, 0, -A + q)
		q -= A * 2
		if q < PI * R: return c + Vector3(cos(q / R) * r, 0, A + sin(q / R) * r)
		q -= PI * R
		if q < A * 2: return c + Vector3(-r, 0, A - q)
		q -= A * 2
		return c + Vector3(-cos(q / R) * r, 0, -A - sin(q / R) * r)
	var N := 56
	for i in N:
		var a := float(i) / N; var b := float(i + 1) / N - 0.0012
		M.d.quad("caoutchouc", pt.call(a, R + 0.55) + Vector3(0, 0.42, 0), pt.call(a, R - 0.55) + Vector3(0, 0.55, 0), pt.call(b, R - 0.55) + Vector3(0, 0.55, 0), pt.call(b, R + 0.55) + Vector3(0, 0.42, 0))
		M.d.quad("alu", pt.call(a, R + 0.62) + Vector3(0, 0.44, 0), pt.call(b + 0.0012, R + 0.62) + Vector3(0, 0.44, 0), pt.call(b + 0.0012, R + 0.62), pt.call(a, R + 0.62)); M.d.quad("alu", pt.call(b + 0.0012, R + 0.62) + Vector3(0, 0.44, 0), pt.call(a, R + 0.62) + Vector3(0, 0.44, 0), pt.call(a, R + 0.62), pt.call(b + 0.0012, R + 0.62))
		if M.alea.randf() < 0.24: var p: Vector3 = pt.call(a, R); M.o(M.choix(["aero/valise_rouge", "aero/valises_bleues", "rue/valise", "rue/valise_cuir"]), p.x, p.z, M.al(0, 6), 1.0, 0.0, 0.62, PI / 2 if M.alea.randf() < 0.5 else 0.0)
	M.d.boite("alu", x - 1.9, 0, c.z - A, x + 1.9, 0.62, c.z + A); M.n.mur(x - R - 0.6, c.z - A - 1.6, x + R + 0.6, c.z + A + 1.6, 0.6)
	M.d.boite("noir", x - 1.3, 2.4, c.z - 0.15, x + 1.3, 3.3, c.z + 0.15, 7); M.d.poutre("alu", Vector3(x, 0.6, c.z), Vector3(x, 4.4, c.z), 0.14, 0.14)
	for a in [0.0, PI]: M.texte("TAPIS %d\n%s  %s" % [nb, VOLS[nb * 2][2], VOLS[nb * 2][1]], Vector3(x, 2.85, c.z + (0.17 if a == 0.0 else -0.17)), a, 0.22, Color("#e8b53a"), null, false)
	M.bagages(x + 5.0, c.z, 6, 2.4); M.lampe(Vector3(x, 3.6, c.z), Color(1.0, 0.9, 0.75), 1.4, 9.0, false, 1.0 if nb == 3 else 0.0)

func _salle(x0: float, t0: float, x1: float, t1: float, k: String) -> void:
	var mx := (x0 + x1) / 2; var mt := (t0 + t1) / 2; var Z := "sous%d" % no
	M.neon(mx, 4.38, z(mt), 2.4, 0.4, M.alea.randf() < 0.65, 1.4, 10, "lampe", 1.0 if M.alea.randf() < 0.25 else 0.0)
	var ft := t0 + 1.2 if t0 < 10 else t1 - 1.2                   # le mur du fond (loin du couloir)
	var av := ry(PI) if t0 < 10 else ry(0)                        # les meubles regardent le couloir
	for i in 3: M.o(M.choix(["ph/cardboard_box_01", "ph/trashbag", "ph/plastic_crate_02", "ph/metal_trash_can", "rue/cartons", "ph/plastic_broom"]), x0 + 1.0 + M.al(0, 0.4), z(minf(mt, ft) + 2.0 + i * 2.6), M.al(0, 6)) if k != "surete" else null
	if sg > 0: av = PI if t0 < 10 else 0.0
	M.infecte(mx, z(mt), Z) if k != "surete" else null
	match k:
		"vestiaire":
			for i in 8: M.o("bureau/vestiaire", x0 + 2.4 + i * 3.2, z(ft), av); 
			for i in 3: M.o("ph/painted_wooden_bench", x0 + 6 + i * 7, z(mt), 0)
			M.fouiller(x0 + 6, z(ft + (1.0 if t0 < 10 else -1.0)), "casier", 1.2); M.fouiller(x0 + 18, z(ft + (1.0 if t0 < 10 else -1.0)), "casier", 1.2)
		"repos":
			M.o("aero/canape", x0 + 4, z(ft), av); M.o("souterrain/distributeur", x1 - 2, z(ft), av); M.o("magasin/frigo", x1 - 4, z(ft), av); M.o("aero/tables", mx, z(mt), 0.3, 1.0, 0.8); M.o("aero/tables", mx - 5, z(mt + 3), 1.2, 1.0, 0.8); M.fouiller(x1 - 4, z(ft + (1.4 if t0 < 10 else -1.4)), "cuisine", 1.0)
		"bureau", "surete":
			for i in 3:
				var p := Vector2(x0 + 4 + i * 8, z(mt)); M.o("ph/metal_office_desk", p.x, p.y, av); M.o("labo/ordinateur", p.x, p.y, av, 0.8, 0.0, 0.78); M.o("labo/chaise_bureau", p.x, p.y - 1.1, 0.4, 1.0, 0.0); M.o("bureau/armoire_tiroirs", p.x + 2.0, z(ft), av)
			AeroMeubles.etagere(M, x1 - 0.45, z(mt), -PI / 2, 4.0, 2.2, 5, 0.4, ["stock", "livres", "livres", "livres"], "acier", 0.7)
			for i in 14: AeroMeubles.papier(M, Vector3(x0 + 4 + (i % 3) * 8 + M.al(-0.7, 0.7), 0.785 + i * 0.0004, z(mt) + M.al(-0.3, 0.3)), Basis(Vector3.UP, M.al(0, 6)) * Basis(Vector3.RIGHT, -PI / 2), 0.21, i % 8)
			M.fouiller(x0 + 4, z(mt) + 1.2, "bureau", 0.8); M.fouiller(x0 + 20, z(mt) + 1.2, "bureau", 0.8)
			if k == "surete":
				for i in 5: M.d.boite_r("noir", Vector3(x0 + 3 + i * 4.4, 1.5, z(ft + (-0.9 if t0 < 10 else 0.9))), Vector3(3.6, 1.6, 0.1), 0, 7); M.d.boite_r("lampe_bleue" if i in [1, 3] else "gris", Vector3(x0 + 3 + i * 4.4, 1.6, z(ft + (-0.83 if t0 < 10 else 0.83))), Vector3(3.3, 1.4, 0.02), 0, 7)
				M.repere("surete%d" % no, mx, z(mt), 0)
				for i in 3:                                       # les armoires fortes, un comptoir de tri, des gilets et des caisses
					M.o("ph/metal_tool_chest" if i == 1 else "bureau/vestiaire", x0 + 5 + i * 7, z(49.4), av + PI); M.o(["ph/old_military_crate", "camp/caisses", "ph/plastic_crate_02"][i], x0 + 6 + i * 6, z(mt + 5.0 + (i % 2)), 0.3 * i)
				M.o("camp/barriere", x0 + 9, z(mt - 4.6), 0.1); M.o("camp/barriere", x0 + 12.4, z(mt - 4.4), -0.1); M.o("aero/chaises", x1 - 6, z(mt - 5), av)
		"elec":
			for i in 6: M.o("ph/power_box_01" if i % 2 else "labo/baie_serveurs", x0 + 2.5 + i * 3.4, z(ft), av, 1.6 if i % 2 else 1.0)
			M.o("ph/portable_generator", mx, z(mt), 0.6)
			# deux rangées d'armoires électriques à voyants, câbles au plafond, bande jaune et noire au sol
			for r in 2:
				var zr := z(mt + (5.2 if r else -5.4))
				for i in 9:
					var ax := x0 + 4.2 + i * 1.9
					M.d.boite_r("gris" if (i + r) % 4 else "bleu", Vector3(ax, 0, zr), Vector3(1.84, 2.2, 0.8), 0); M.d.boite_r("alu_noir", Vector3(ax, 2.2, zr), Vector3(1.86, 0.08, 0.84), 0, 7)
					for e in [-1.0, 1.0]:
						M.d.boite_r("alu_noir", Vector3(ax, 1.35, zr + e * 0.405), Vector3(1.3, 0.55, 0.02), 0, 7); M.d.boite_r("alu", Vector3(ax + 0.78, 0.95, zr + e * 0.42), Vector3(0.05, 0.22, 0.05), 0, 7)
						for v in 5: M.p.boite_r(["lampe_verte", "lampe_rouge", "lampe_eteinte", "lampe_jaune", "lampe_eteinte"][M.alea.randi() % 5], Vector3(ax - 0.48 + v * 0.24, 1.66, zr + e * 0.418), Vector3(0.05, 0.05, 0.02), 0, 7)
						if i % 3 == 1: M.d.boite_r("jaune", Vector3(ax, 0.75, zr + e * 0.41), Vector3(0.3, 0.3, 0.012), 0, 7); M.texte("DANGER\n400 V", Vector3(ax, 0.9, zr + e * 0.42), 0.0 if e > 0 else PI, 0.07, Color("#1b1c1d"))
					M.d.poutre("noir", Vector3(ax, 2.28, zr), Vector3(ax, 4.3, zr), 0.08, 0.08)
				M.n.mur(x0 + 3.2, zr - 0.45, x0 + 20.4, zr + 0.45, 2.3); M.d.poutre("alu", Vector3(x0 + 2, 4.2, zr), Vector3(x1 - 2, 4.2, zr), 0.5, 0.1)
				for i in 22: M.d.boite_r("jaune" if i % 2 else "noir", Vector3(x0 + 3.4 + i * 0.78, 0.004, zr + (0.9 if r == 0 else -0.9)), Vector3(0.78, 0.012, 0.16), 0, 1)
			M.repere("courant%d" % no, mx, z(mt), 0)
		"stock", "atelier":
			for i in 4: AeroMeubles.etagere(M, x0 + 3 + i * 4.6, z(ft), av, 4.2, 2.6, 5, 0.6, ["stock", "stock", "souvenir", "stock", "stock"], "acier", 0.75)
			AeroMeubles.gondole(M, mx, z(mt), 0.0, 6.0, 2.2, ["stock", "encas", "stock", "souvenir"], "", "acier", 0.6)
			for i in 9: M.o(M.choix(["rue/cartons", "camp/caisses", "ph/Barrel_01", "ph/metal_tool_chest", "rue/palette", "ph/cardboard_box_01", "ph/plastic_crate_02"]), M.al(x0 + 2, x1 - 2), z(M.al(minf(mt, ft) + 1, maxf(mt, ft) - 1)), M.al(0, 6))
			M.fouiller(mx, z(ft + (1.3 if t0 < 10 else -1.3)), "outils", 1.0)
		"infirmerie":
			for i in 3: M.o("hopital/lit", x0 + 4 + i * 6.5, z(ft + (1.0 if t0 < 10 else -1.0)), PI / 2, 0.75, 0.9); M.o("hopital/perfusion", x0 + 6.6 + i * 6.5, z(ft), 0)
			M.o("hopital/brancard", mx, z(mt), 0.5); M.fouiller(x1 - 3, z(mt), "medic", 0.9)

## Terminal 1, à l'est : le laboratoire clandestin et les archives (les dossiers d'Élise).
func _labo(h: float) -> void:
	M.cloison(336, z(62), X1, z(62), 0, h, [[350, 2.0, 2.4], [440, 2.0, 2.4]], "carreau_mur", 0.2); M.cloison(404, z(0), 404, z(62), 0, h, [[z(30), 2.2, 2.3]], "carreau_mur", 0.2)
	for i in 5: M.neon(346 + i * 26, h - 0.02, z(75), 3.0, 0.3, i != 2, 1.4, 12, "lampe_verte" if i == 3 else "lampe", 1.0 if i == 1 else 0.0)
	for i in 3:
		for j in 3:
			var p := Vector2(348 + i * 18, z(10 + j * 17)); M.d.boite_r("blanc", Vector3(p.x, 0, p.y), Vector3(4.4, 0.9, 1.3), 0); M.d.boite_r("alu", Vector3(p.x, 0.9, p.y), Vector3(4.6, 0.04, 1.5), 0, 7); M.n.boite(p, Vector2(4.4, 1.3), 0, 0.95)
			M.o("labo/microscope", p.x - 1.2, p.y, M.al(0, 6), 0.3, 0.0, 0.94); M.o("ph/chemistry_set", p.x + 0.8, p.y, M.al(0, 6), 0.8, 0.0, 0.94); M.o("labo/ordinateur", p.x + 1.8, p.y, 0, 0.7, 0.0, 0.94); M.neon(p.x, h - 0.02, p.y, 2.4, 0.4, (i + j) % 3 != 0, 1.7, 9)
	for i in 5: M.o("labo/baie_serveurs", 401 - i * 0.8, z(2), ry(PI)); M.o("labo/armoire_labo", 340 + i * 2.0, z(59), ry(0))
	# cloisons de verre entre les paillasses, hottes, armoires, réfrigérateurs à échantillons, combinaisons
	for x in [357.0, 375.0, 393.0]: M.vitrage(x, minf(z(3), z(40)), x, maxf(z(3), z(40)), 0, h, 2.4, [[18.0, 1.6]], 0.12 if x < 390.0 else 0.4, 0.95, "verre", 4.4)
	for i in 11: M.o("labo/armoire_labo", 338.0 + i * 1.7, z(1.0), ry(PI)) if i != 5 else null
	for i in 6: AeroMeubles.etagere(M, 337.0, z(8.0 + i * 4.4), PI / 2, 4.0, 2.3, 5, 0.5, ["stock", "pharma", "pharma", "boisson", "pharma"], "acier", 0.7)
	for i in 3:
		var x := 364.0 + i * 13.0; M.d.boite_r("alu", Vector3(x, 0, z(60.9)), Vector3(3.0, 0.92, 0.9), 0); M.d.boite_r("blanc", Vector3(x, 0.92, z(60.9)), Vector3(3.0, 0.04, 0.9), 0, 7); M.d.boite_r("gris", Vector3(x, 2.1, z(61.1)), Vector3(3.0, 2.3, 0.6), 0, 7); M.d.boite_r("lampe_bleue", Vector3(x, 2.06, z(60.9)), Vector3(2.7, 0.03, 0.4), 0, 7); M.n.boite(Vector2(x, z(60.9)), Vector2(3.0, 0.9), 0, 2.2)
		M.d.quad("verre", Vector3(x - 1.5, 2.1, z(60.42)), Vector3(x + 1.5, 2.1, z(60.42)), Vector3(x + 1.5, 1.35, z(60.42)), Vector3(x - 1.5, 1.35, z(60.42))); M.lampe(Vector3(x, 1.7, z(60.0)), Color(0.6, 0.85, 1.0), 1.2, 5.0)
		for j in 5: AeroMeubles.bouteille(M, Vector3(x - 1.1 + j * 0.5, 0.96, z(60.9)), 0.24, 0.05, j); 
		M.o("ph/bunsen_burner", x + 0.9, z(60.8), 0, 1.0, 0.0, 0.96); M.o("labo/chaise_bureau", x, z(59.4), M.al(0, 6), 1.0, 0.0)
	M.o("labo/panneaux_virus", 372.0, z(1.2), ry(PI)); M.o("ph/standing_chalkboard_01", 384.0, z(44.0), ry(0.4))
	for i in 3:
		for j in 3:                                                  # au-dessus des paillasses : potences, flacons ; dessous : tabourets, papiers
			var p := Vector2(348 + i * 18, z(10 + j * 17))
			for e in [-1.9, 1.9]: M.d.poutre("alu", Vector3(p.x + e, 0.94, p.y), Vector3(p.x + e, 1.75, p.y), 0.04, 0.04)
			M.d.boite_r("blanc", Vector3(p.x, 1.45, p.y), Vector3(4.0, 0.025, 0.34), 0, 7); AeroMeubles.planche(M, Vector3(p.x, 1.476, p.y), Basis(), 3.9, 0.34, 0.34, "boisson" if (i + j) % 2 else "pharma", 0.6)
			for k in 4: AeroMeubles.papier(M, Vector3(p.x + M.al(-1.8, 1.8), 0.946 + k * 0.001, p.y + M.al(-0.5, 0.5)), Basis(Vector3.UP, M.al(0, 6)) * Basis(Vector3.RIGHT, -PI / 2), 0.21, [0, 3, 0, 7][k])
			for e in [-1.2, 1.2]: M.o("labo/chaise_bureau", p.x + e, p.y + 1.3, M.al(0, 6), 1.0, 0.0)
			if (i * j) % 2: AeroMeubles.eboulis(M, p.x + 2.8, p.y + 1.0, 1.0, 12, "pharma")
	for i in 5: M.o(["ph/Barrel_01", "ph/industrial_pastic_container", "ph/small_lpg_tank", "ph/propane_tank", "ph/trashbag"][i], 398.0 + M.al(-2, 2), z(46.0 + i * 2.6), M.al(0, 6))
	# les cellules vitrées
	for i in 3:
		var x := 410 + i * 23.0
		M.vitrage(x, z(28), x + 20, z(28), 0, h, 2.5, [[14.0, 2.2]], 0.15, 0.0, "verre", 4.4); M.mur(x + 20, z(0), x + 20, z(28), 0, h, "carreau_mur", 0.2)
		M.o("hopital/lit", x + 6, z(8), PI / 2, 0.75, 0.9); M.o("hopital/perfusion", x + 9, z(5), 0); M.o("aero/wc", x + 1.2, z(3), PI / 2); M.neon(x + 10, h - 0.02, z(14), 2.4, 0.4, i != 1, 1.8, 11, "lampe" if i != 2 else "lampe_rouge", 1.0 if i == 2 else 0.0); M.texte("SUJET %d" % (i + 7), Vector3(x + 4, 2.6, z(28.2)), ry(PI), 0.24, Color("#a5281f")); M.mort("medecin" if false else "blouse", x + 11, z(16))
	# les archives
	for i in 7:
		for j in 3: AeroMeubles.gondole(M, 346 + i * 7.0, z(86 + j * 12), PI / 2, 8.0, 2.4, ["stock", "livres", "stock", "livres", "livres"], "", "acier", 0.72); M.o("rue/cartons", 348.4 + i * 7.0, z(88 + j * 12), M.al(0, 6)) if (i + j) % 3 == 0 else null
	for i in 4: M.o("bureau/classeur", 400 + i * 1.6, z(118), ry(0)); M.o("bureau/armoire_ouverte", 410 + i * 1.2, z(118), ry(0))
	for i in 6: M.neon(352 + i * 20, h - 0.02, z(98), 2.4, 0.3, i % 2 == 0, 1.3, 11)
	M.o("ph/metal_office_desk", 440, z(92), 0); M.o("labo/ordinateur", 440, z(92), 0, 0.8, 0.0, 0.78); M.o("recit/pile_papiers", 439.2, z(92), 0.4, 1.0, 0.0, 0.78); M.lampe(Vector3(440, 2.0, z(92)), Color(1.0, 0.75, 0.45), 1.6, 7.0)
	M.repere("archives", 440, z(95), ry(0)); M.repere("labo", 370, z(56), ry(PI))
	for i in 8: M.infecte(M.al(344, 474), z(M.al(66, 116)), "labo"); M.infecte(M.al(344, 400), z(M.al(4, 56)), "labo")
	for p in [[372, 40], [350, 100], [430, 110], [425, 20]]: M.fouiller(p[0], z(p[1]), "medic" if p[1] < 60 else "papier", 0.9)

## Terminal 2, à l'est : la réserve effondrée où dorment les infectés.
func _nid(h: float) -> void:
	for i in 40: M.o(M.choix(["rue/gravats", "ville/gravats", "rue/cartons", "rue/debris", "camp/caisses", "rue/palette_usee", "ph/Barrel_01"]), M.al(342, 476), z(M.al(4, 116)), M.al(0, 6), M.al(0.8, 1.4))
	for i in 16: M.infecte(M.al(342, 476), z(M.al(4, 116)), "sous2"); M.mort(M.choix(["civil", "femme", "costume", "employee", "ouvrier"]), M.al(342, 476), z(M.al(4, 116)))
	for i in 5: M.neon(356 + i * 26, h - 0.02, z(40 + i * 12), 2.4, 0.3, i % 2 == 0, 1.0, 10, "lampe_rouge", 1.0)

# ------------------------------------------------------------------ côté ville, entre les deux terminaux
func _ville() -> void:
	M.n = M.dehors
	var n := M.dehors
	# la gare : une verrière de 120 m sur deux quais
	for i in 13:
		var zz := -60.0 + i * 10.0
		for k in 12:
			var a := PI * k / 12.0; var c := PI * (k + 1) / 12.0
			M.b.poutre("alu", Vector3(112 - cos(a) * 24, sin(a) * 15, zz * 0.62), Vector3(112 - cos(c) * 24, sin(c) * 15, zz * 0.62), 0.3, 0.4)
			if i < 12 and M.alea.randf() < 0.8: M.b.quad("verre_sale", Vector3(112 - cos(c) * 24, sin(c) * 15, zz * 0.62), Vector3(112 - cos(c) * 24, sin(c) * 15, (zz + 10) * 0.62), Vector3(112 - cos(a) * 24, sin(a) * 15, (zz + 10) * 0.62), Vector3(112 - cos(a) * 24, sin(a) * 15, zz * 0.62))
	n.zone_rect(88, -37, 136, 37, "gare", 14.0)
	M.d.plan("granit", 88, -37, 136, 37, 0.03)
	for x in [98.0, 126.0]:
		for k in 7: M.o("aero/banc3", x, -30 + k * 10, PI / 2); M.neon(x, 5.0, -30 + k * 10, 0.3, 3.0, k % 3 != 1, 1.6, 12); M.d.poutre("alu_noir", Vector3(x, 5.05, -30 + k * 10), Vector3(x, 13, -30 + k * 10), 0.03, 0.03)
	for x in [108.0, 116.0]:
		for e in [-0.72, 0.72]: M.b.boite("rouille", x + e - 0.04, 0.03, -86, x + e + 0.04, 0.17, 86)
		for k in 86: M.d.boite("beton_brut", x - 1.3, 0.03, -86 + k * 2.0, x + 1.3, 0.1, -85.72 + k * 2.0)
	M.panneau("GARE DE L'AÉROPORT", Vector3(112, 6.4, 37.2), 0, 12, 1.4, "bleu", Color("#f2f0e8"))
	for i in 8: M.infecte(M.al(90, 134), M.al(-34, 34), "gare"); M.bagages(M.al(90, 104), M.al(-34, 34), 4, 2.0)
	# le parking à étages : dalles, poteaux, voitures (rez-de-chaussée ouvert)
	for k in 6:
		var y := k * 3.2
		if k > 0:
			M.b.boite("beton_brut", 325, y - 0.35, -37, 455, y, 37, 7)
			for e in [[325, -37, 455, -37], [325, 37, 455, 37], [325, -37, 325, 37], [455, -37, 455, 37]]: M.b.poutre("beton", Vector3(e[0], y + 0.5, e[1]), Vector3(e[2], y + 0.5, e[3]), 0.15, 0.9)
		for i in 14:
			for j in [-36.0, -12.0, 12.0, 36.0]:
				M.b.boite("beton_brut", 326 + i * 9.8 - 0.3, y, j - 0.3, 326 + i * 9.8 + 0.3, y + 2.9, j + 0.3, 4)
				if k == 0: n.mur(326 + i * 9.8 - 0.3, j - 0.3, 326 + i * 9.8 + 0.3, j + 0.3, 40)
		for i in 26:
			if M.alea.randf() < 0.45: M.o(M.choix(["ville/berline", "ville/citadine", "ville/monospace", "ville/suv", "ville/compacte"]), 329 + i * 4.9, [-30.0, 30.0, -6.0, 6.0][i % 4], 0.0 if i % 2 else PI, 1.0, 1.4 if k == 0 else 0.0, y)
	n.zone_rect(325, -37, 455, 37, "parking", 2.85)
	for i in 12: M.neon(334 + i * 10, 2.8, 0, 2.4, 0.2, i % 3 != 0, 1.2, 10, "lampe", 1.0 if i == 5 else 0.0); M.infecte(M.al(330, 450), M.al(-34, 34), "parking")
	M.panneau("PARKING P1", Vector3(390, 4.6, -37.3), PI, 8, 1.2, "bleu", Color("#f2f0e8"))
	# jardins, arbres, abribus, voitures
	for i in 60:
		var x := M.al(24, 476); var zz := M.al(-84, 84)
		if (x > 84 and x < 140) or (x > 320 and x < 460 and absf(zz) < 42) or (absf(zz) > 43 and absf(zz) < 63): continue
		M.o(M.choix(["nature/pin", "nature/sapin2", "aero/palmier", "rue/haie", "nature/buisson"]), x, zz, M.al(0, 6), M.al(2, 5) if i % 5 < 2 else 1.4, 0.0 if i % 5 >= 2 else -1.0)
	for x in [180.0, 240.0, 290.0]:
		for e in [-1.0, 1.0]: M.o("rue/abribus", x, 43.5 * e, PI if e > 0 else 0.0)
	for i in 16: M.o(M.choix(["ville/taxi", "ville/berline", "ville/bus", "ville/monospace", "ville/pickup"]), M.al(30, 590), (53.0 + M.al(-3, 3)) * (1 if i % 2 else -1), PI / 2 + M.al(-0.3, 0.3))
	for i in 14: M.infecte(M.al(30, 590), M.al(-80, 80), "ville")
	M.o("rue/fontaine", 230, 0, 0)
	for i in 6: M.get_meta("sol_l").mat_lumiere(180 + i * 25, -40 if i % 2 else 40, 9.0, i % 3 == 0)
	# le grand parking du bout
	for j in 12:
		for i in 58:
			var x := 644.1 + i * 8.2
			if x > 1130 or M.alea.randf() > 0.36: continue
			M.o(M.choix(["ville/berline", "ville/citadine", "ville/monospace", "ville/suv", "ville/compacte", "ville/familiale", "ville/taxi"]), x, 89.5 + (j / 2) * 38 + (11.0 if j % 2 else 0.0), 0.0 if j % 2 else PI)
	for i in 20: M.infecte(M.al(640, 1140), M.al(75, 310), "parking")
