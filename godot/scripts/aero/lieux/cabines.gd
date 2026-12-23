extends RefCounted
## L'intérieur des avions qu'on visite (trois moyen-courriers) : passerelle, porte, office, cabine de 27 rangs, cockpit.

var M: AeroMonde
var c: Vector2
var ry := 0.0
var n: AeroNiveau
const Y := 2.95
const PROFIL := [[1.35, 0.0], [1.74, 0.55], [1.84, 0.95], [1.78, 1.4], [1.52, 1.82], [0.95, 2.1], [0.0, 2.18]]

func batir(m: AeroMonde) -> void:
	M = m
	# les hublots et la porte avant gauche des avions visitables : on troue la carlingue vue de dedans (elle n'a qu'une peau)
	var P: Dictionary = M.get_meta("postes", {})
	for num in M.get_meta("ouvertes"):
		if P.has(num): _cabine(P[num])
	M.n = M.dehors

func w(lx: float, lz: float, y := 0.0) -> Vector3: return Vector3(c.x + cos(ry) * lx + sin(ry) * lz, y, c.y - sin(ry) * lx + cos(ry) * lz)
func q(m: String, a: Vector3, b: Vector3, d: Vector3, e: Vector3) -> void: M.d.quad(m, w(a.x, a.z, a.y), w(b.x, b.z, b.y), w(d.x, d.z, d.y), w(e.x, e.z, e.y))
func mur(x0: float, z0: float, x1: float, z1: float, h := 40.0, niv: AeroNiveau = null) -> void:
	var a := w(x0, z0); var b := w(x1, z1); (niv if niv else n).mur(a.x, a.z, b.x, b.z, h)
func bloc(m: String, x: float, y: float, z: float, s: Vector3, f := 5) -> void: M.d.boite_r(m, w(x, z, y), s, ry, f)

func _cabine(p: Dictionary) -> void:
	c = p.c; ry = p.ry
	var S: Vector2 = p.S; var E: Vector2 = p.E; var d2: Vector2 = p.d; var t2: Vector2 = p.t
	var coins := [w(-3, -17), w(3, 18), w(-3, 18), w(3, -17), Vector3(S.x - 4, 0, S.y - 4), Vector3(S.x + 4, 0, S.y + 4)]
	var x0 := 1e9; var x1 := -1e9; var z0 := 1e9; var z1 := -1e9
	for k in coins: x0 = minf(x0, k.x); x1 = maxf(x1, k.x); z0 = minf(z0, k.z); z1 = maxf(z1, k.z)
	n = M.niveau("cabine" + str(p.num), floori(x0) - 3, floori(z0) - 3, ceili(x1) + 3, ceili(z1) + 3, Y); M.n = n
	n.zone_rect(x0 - 3, z0 - 3, x1 + 3, z1 + 3, "avion", Y + 2.2)
	# --- la passerelle : couloir incliné, du mur de l'aérogare à la porte
	var v := (E - S); var L := v.length(); var u := v / L; var g := Vector2(-u.y, u.x) * 1.25
	var dh: AeroNiveau = M.dehors
	for niv in [dh, n]:
		niv.bande(S - u * 2.5, S + u * 0.8, 3.0, AeroMonde.NIV, AeroMonde.NIV)
		niv.bande(S + u * 0.8, E, 2.9, AeroMonde.NIV, Y)
	for s in [1.0, -1.0]: n.mur_biais(S - u * 2.0 + g * s, E - u * 0.6 + g * s, 0.2, 40)
	n.mur_biais(S - u * 2.4 - g, S - u * 2.4 + g, 0.3, 40)
	var S4 := S + u * 4.0
	M.portes.append({"r": [minf(S.x, S4.x) - 1.5, minf(S.y, S4.y) - 1.5, maxf(S.x, S4.x) + 1.5, maxf(S.y, S4.y) + 1.5], "axe": "u", "s": 1.6, "o": S, "u": u, "bas": dh, "haut": n})
	for s in [1.0, -1.0]: dh.mur_biais(S + g * s, S + u * 4 + g * s, 0.2, 40)
	dh.mur_biais(S + u * 4 - g, S + u * 4 + g, 0.3, 40)
	var A := Vector3(S.x, AeroMonde.NIV, S.y) - Vector3(u.x, 0, u.y) * 0.4; var Z := Vector3(E.x, Y, E.y) + Vector3(u.x, 0, u.y) * 0.3; var G := Vector3(g.x, 0, g.y); var H := Vector3(0, 2.25, 0)
	for k in 9:
		var a := A.lerp(Z, k / 9.0); var b := A.lerp(Z, (k + 1) / 9.0)
		M.d.quad("moquette", a - G, a + G, b + G, b - G) if (b - a).cross(G).y < 0 else M.d.quad("moquette", b - G, b + G, a + G, a - G)
		M.d.quad("moquette", b - G, b + G, a + G, a - G) if (b - a).cross(G).y < 0 else M.d.quad("moquette", a - G, a + G, b + G, b - G)
		for e in [[a - G + H, a + G + H, b + G + H, b - G + H], [a - G, a - G + H, b - G + H, b - G], [a + G, a + G + H, b + G + H, b + G]]: M.d.quad("panneau", e[0], e[1], e[2], e[3]); M.d.quad("panneau", e[3], e[2], e[1], e[0])
		if k % 3 == 1: var o := (a + b) / 2 + H; M.d.boite_r("lampe" if k != 4 else "lampe_eteinte", o - Vector3(0, 0.05, 0), Vector3(0.2, 0.03, 1.6), atan2(u.x, u.y), 7); if k != 4: M.lampe(o - Vector3(0, 0.3, 0), Color(0.95, 0.97, 1.0), 1.5, 7.0, false, 1.0 if k == 7 else 0.0)
	# --- le raccord entre la passerelle et la porte
	var ez: float = (Vector2(E.x, E.y) - c).dot(Vector2(sin(ry), cos(ry)))
	var r0 := w(1.4, ez - 1.0); var r1 := w(5.2, ez + 1.3); n.dalle(minf(r0.x, r1.x), minf(r0.z, r1.z), maxf(r0.x, r1.x), maxf(r0.z, r1.z), Y)
	bloc("strie", 3.0, Y - 0.06, ez + 0.1, Vector3(3.2, 0.05, 2.6)); bloc("panneau", 3.0, Y + 2.25, ez + 0.1, Vector3(3.2, 0.05, 2.6), 7); bloc("panneau", 3.0, Y, ez + 1.4, Vector3(3.2, 2.3, 0.05)); bloc("panneau", 3.0, Y, ez - 1.25, Vector3(3.2, 2.3, 0.05))
	mur(1.75, ez + 1.2, 5.4, ez + 1.45); mur(1.75, ez - 1.35, 3.2, ez - 1.15); mur(5.2, ez - 0.2, 5.4, ez + 1.4)
	# --- la cabine : planche, parois à hublots, coffres à bagages
	M.d.teinte = Color("#a3a5a4")
	var za := -14.4; var zb := 15.4; var N := 34; var pas := (zb - za) / N
	q("moquette", Vector3(-1.36, Y, za), Vector3(-1.36, Y, zb), Vector3(1.36, Y, zb), Vector3(1.36, Y, za)); q("moquette", Vector3(1.36, Y, za), Vector3(1.36, Y, zb), Vector3(-1.36, Y, zb), Vector3(-1.36, Y, za))
	for i in N:
		var z := za + i * pas; var y2 := z + pas; var porte := absf((z + y2) / 2 - ez) < 0.62
		for s in [-1.0, 1.0]:
			if porte and s > 0: continue
			for k in PROFIL.size() - 1:
				var a: Array = PROFIL[k]; var b: Array = PROFIL[k + 1]
				var pa := Vector3(a[0] * s, Y + a[1], z); var pb := Vector3(b[0] * s, Y + b[1], z); var pc := Vector3(b[0] * s, Y + b[1], y2); var pd := Vector3(a[0] * s, Y + a[1], y2)
				if k == 2 and z < 12.0:                              # le hublot : un trou de 28 × 40 cm
					var h0 := z + pas * 0.34; var h1 := z + pas * 0.66
					_pli("blanc", pa, pb, Vector3(pb.x, pb.y, h0), Vector3(pa.x, pa.y, h0)); _pli("blanc", Vector3(pa.x, pa.y, h1), Vector3(pb.x, pb.y, h1), pc, pd)
					q("verre_sale", Vector3(pa.x, pa.y, h0), Vector3(pb.x, pb.y, h0), Vector3(pb.x, pb.y, h1), Vector3(pa.x, pa.y, h1)); continue
				_pli("blanc" if k != 1 else "gris", pa, pb, pc, pd)
			if z < 11.4 and z > za + 1.4: bloc("blanc", s * 1.28, Y + 1.62, z + pas / 2, Vector3(0.62, 0.36, pas - 0.02), 7)
		if i % 3 == 0 and z < 14: q("lampe" if i % 9 else "lampe_eteinte", Vector3(-0.12, Y + 2.14, z + 0.8), Vector3(0.12, Y + 2.14, z + 0.8), Vector3(0.12, Y + 2.14, z), Vector3(-0.12, Y + 2.14, z)); q("lampe" if i % 9 else "lampe_eteinte", Vector3(-0.12, Y + 2.14, z), Vector3(0.12, Y + 2.14, z), Vector3(0.12, Y + 2.14, z + 0.8), Vector3(-0.12, Y + 2.14, z + 0.8))
		if i % 6 == 3 and z < 14: var l := w(0, z, Y + 1.45); M.lampe(l, Color(1.0, 0.86, 0.68), 0.42, 6.0, false, 1.0 if i == 21 else 0.0)
	for i in N:                                                   # stores à demi baissés, plinthe, filets lumineux au sol, panneaux des rangs
		var z := za + i * pas; if z > 11.0 or z < za + 1.4: continue
		for s in [-1.0, 1.0]:
			var store: float = [0.0, 0.12, 0.3, 0.42][M.alea.randi() % 4]
			if store > 0.0: M.d.teinte = Color("#8f9294"); _pli("blanc", Vector3(1.77 * s, Y + 1.4, z + pas * 0.33), Vector3(lerpf(1.77, 1.83, store / 0.45) * s, Y + 1.4 - store, z + pas * 0.33), Vector3(lerpf(1.77, 1.83, store / 0.45) * s, Y + 1.4 - store, z + pas * 0.67), Vector3(1.77 * s, Y + 1.4, z + pas * 0.67)); M.d.teinte = Color("#a3a5a4")
			bloc("lampe_jaune" if i % 5 else "lampe_eteinte", s * 0.27, Y + 0.005, z + pas / 2, Vector3(0.02, 0.012, pas * 0.7)); bloc("alu_noir", s * 1.0, Y + 1.6, z + pas / 2, Vector3(0.3, 0.025, 0.2)); bloc("lampe_chaude" if (i * 7 + int(s)) % 5 == 0 else "lampe_eteinte", s * 0.92, Y + 1.594, z + pas / 2, Vector3(0.05, 0.01, 0.05))
			if M.alea.randf() < 0.14: bloc("noir", s * 1.0, Y + 1.66, z + pas / 2, Vector3(0.1, 0.3, pas - 0.1), 7); M.o(M.choix(["rue/valise", "aero/valise_rouge"]), w(s * 1.1, z + pas / 2).x, w(s * 1.1, z + pas / 2).z, ry + PI / 2, 0.45, 0.0, Y + 1.7)
	M.d.teinte = Color.WHITE
	bloc("bleu", 0, Y + 1.98, 11.3, Vector3(0.5, 0.16, 0.05), 7); M.texte("SORTIE", w(0, 11.27, Y + 2.06), ry + PI, 0.1, Color("#f0efe8"))
	for i in 26:                                                  # ce que les gens ont laissé
		var a := w(M.al(-1.5, 1.5), M.al(za + 2, 11.0)); AeroMeubles.papier(M, Vector3(a.x, Y + 0.016 + i * 0.0004, a.z), Basis(Vector3.UP, M.al(0, 6)) * Basis(Vector3.RIGHT, -PI / 2), M.al(0.18, 0.28), M.alea.randi() % 8)
	mur(-2.0, za - 0.2, -1.5, zb); mur(1.5, za - 0.2, 2.0, ez - 0.72); mur(1.5, ez + 0.72, 2.0, zb); mur(-2, za - 0.3, 2, za)
	bloc("blanc", 0, Y, za, Vector3(3.6, 2.2, 0.06), 7)
	# les rangs de sièges
	for i in 27:
		var z := 10.6 - i * 0.84
		for s in [-1.0, 1.0]:
			for k in 3: var a := w(s * (0.52 + k * 0.5), z); M.o("aero/siege", a.x, a.z, ry + (M.al(-0.25, 0.25) if M.alea.randf() < 0.06 else 0.0), 0.84, 0.0, Y)
			mur(s * 0.42, z - 0.28, s * 1.75, z + 0.28, 1.0)
		if i % 4 == 1: var a := w(M.al(-0.2, 0.2), z + 0.4); M.o(M.choix(["aero/valise_rouge", "rue/valise", "rue/valise_cuir"]), a.x, a.z, M.al(0, 6), 0.75, 0.0, Y + 0.12, PI / 2)
		if i % 5 == 2: var a := w(0.0, z); M.infecte(a.x, a.z, "avion")
		if i % 6 == 3: var a := w(1.0 if i % 2 else -1.0, z + 0.2); M.fouiller(a.x, a.z, "valise", 0.6, Y)
		if M.alea.randf() < 0.4: var b := w(M.al(-1.4, 1.4), z, Y + 1.62); M.d.fut("jaune", b - Vector3(0, 0.42, 0), 0.035, 0.045, 0.07, 10); M.d.poutre("blanc", b, b - Vector3(0, 0.36, 0), 0.006, 0.006)    # masques à oxygène tombés
	# l'office avant et arrière, les toilettes, la porte du cockpit
	bloc("alu", -1.1, Y, 12.6, Vector3(1.0, 1.9, 1.3)); mur(-1.7, 11.95, -0.6, 13.25); bloc("alu", 1.15, Y, 12.0, Vector3(0.9, 1.9, 0.8)); mur(0.7, 11.6, 1.7, 12.4)
	for k in 6: bloc("blanc" if k % 2 else "bleu", -0.59, Y + 0.15 + (k % 3) * 0.55, 12.3 + (k / 3) * 0.6, Vector3(0.02, 0.48, 0.5), 7)
	for s in [-1.0, 1.0]: bloc("blanc", s * 1.05, Y, -13.6, Vector3(1.0, 2.0, 1.3)); mur(s * 0.55, -14.3, s * 1.7, -12.9)
	bloc("blanc", -1.0, Y, 14.75, Vector3(1.5, 2.15, 0.08), 7); bloc("blanc", 1.0, Y, 14.75, Vector3(1.5, 2.15, 0.08), 7); mur(-1.8, 14.65, -0.35, 14.85); mur(0.35, 14.65, 1.8, 14.85); bloc("gris", 0.62, Y, 14.3, Vector3(0.05, 2.0, 0.7))
	# le cockpit : deux sièges, tableau de bord, manettes
	q("noir", Vector3(-1.4, Y, 14.7), Vector3(-1.0, Y, 17.2), Vector3(1.0, Y, 17.2), Vector3(1.4, Y, 14.7)); q("noir", Vector3(1.4, Y, 14.7), Vector3(1.0, Y, 17.2), Vector3(-1.0, Y, 17.2), Vector3(-1.4, Y, 14.7)); mur(-1.6, 14.8, -1.15, 17.4); mur(1.15, 14.8, 1.6, 17.4); mur(-1.4, 16.3, 1.4, 17.0)
	for s in [-1.0, 1.0]: var a := w(s * 0.58, 15.9); M.o("aero/siege", a.x, a.z, ry, 0.9, 0.0, Y); _pli("gris", Vector3(s * 1.5, Y, 14.7), Vector3(s * 1.7, Y + 1.1, 14.7), Vector3(s * 1.15, Y + 1.0, 17.2), Vector3(s * 1.05, Y, 17.2))
	bloc("noir", 0, Y + 0.45, 16.9, Vector3(2.2, 0.55, 0.3), 7); bloc("noir", 0, Y, 16.2, Vector3(0.34, 0.6, 1.1))
	for k in 6: bloc("lampe_bleue" if k in [1, 4] else "lampe_eteinte", -0.86 + k * 0.34, Y + 0.62, 16.74, Vector3(0.26, 0.24, 0.02), 7)
	M.lampe(w(0, 16.4, Y + 1.2), Color(0.5, 0.8, 1.0), 0.8, 3.0); var f := w(0.0, 15.4); M.fouiller(f.x, f.z, "bureau", 0.7, Y)
	var e2 := w(0, 11.0); M.repere("avion_" + str(p.num), e2.x, e2.z, ry, null, n); var e3 := w(0, 15.2); M.repere("cockpit_" + str(p.num), e3.x, e3.z, ry + PI, null, n)
	for k in 3: var a := w(M.al(-0.9, 0.9), M.al(-10, 9)); M.mort(M.choix(["civil", "femme", "employee"]), a.x, a.z)

func _pli(m: String, a: Vector3, b: Vector3, d: Vector3, e: Vector3) -> void: q(m, a, b, d, e); q(m, e, d, b, a)
