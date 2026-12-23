extends RefCounted
## Le dépôt des navettes électriques (à la place de l'ancien camp) : auvents de recharge, atelier, bureau, et la route des
## voiturettes jusqu'au Satellite et au Terminal 2.

var M: AeroMonde
const X := -875.0

func batir(m: AeroMonde) -> void:
	M = m; M.n = M.dehors
	_auvents(); _atelier(); _bureau(); _cour()

func _auvents() -> void:
	var n := M.dehors
	for r in 3:
		var z := 372.0 + r * 36.0
		for s in [-1.0, 1.0]:
			var x0 = X + s * 12.0; var x1 = X + s * 76.0; var a := minf(x0, x1); var b := maxf(x0, x1)
			for q in [[-7.0, 4.2, 0.0, 3.7], [0.0, 3.7, 7.0, 4.2]]:        # toit en V, tôle dessus, bac dessous
				M.b.quad("tole_bleue", Vector3(a, q[1] + 0.12, z + q[0]), Vector3(b, q[1] + 0.12, z + q[0]), Vector3(b, q[3] + 0.12, z + q[2]), Vector3(a, q[3] + 0.12, z + q[2]))
				M.b.quad("panneau", Vector3(a, q[3], z + q[2]), Vector3(b, q[3], z + q[2]), Vector3(b, q[1], z + q[0]), Vector3(a, q[1], z + q[0]))
			for e in [-7.0, 7.0]: M.b.poutre("jaune", Vector3(a, 4.2, z + e), Vector3(b, 4.2, z + e), 0.12, 0.3)
			for i in 9:
				var x := lerpf(a + 1, b - 1, i / 8.0)
				M.b.boite("alu", x - 0.13, 0, z - 0.13, x + 0.13, 3.7, z + 0.13); n.mur(x - 0.15, z - 0.15, x + 0.15, z + 0.15, 40)
				for e in [-1.0, 1.0]: M.b.poutre("alu", Vector3(x, 3.3, z), Vector3(x, 4.1, z + e * 6.6), 0.1, 0.18)
				if i < 8: M.neon(x + 3.8, 3.66, z + 2.4, 2.4, 0.2, (i + r) % 3 != 2, 1.8, 12, "lampe", 1.0 if (i * r) % 7 == 3 else 0.0)
			# places peintes, bornes de recharge, voiturettes
			for i in 16:
				var x := a + 2.0 + i * 4.0
				if x > b - 1: break
				for e in [-1.0, 1.0]:
					M.get_meta("peintre").ligne(Vector2(x - 2, z + e * 1.0), Vector2(x - 2, z + e * 6.4), 0.1, Color("#d9d8cf"), 0, 0, 0.0)
					M.d.boite_r("blanc", Vector3(x, 0, z + e * 0.62), Vector3(0.34, 1.35, 0.24), 0); M.d.boite_r("bleu", Vector3(x, 1.0, z + e * 0.745), Vector3(0.26, 0.26, 0.01), 0, 7); M.d.boite_r("lampe_verte" if M.alea.randf() < 0.55 else "lampe_rouge", Vector3(x, 1.27, z + e * 0.745), Vector3(0.12, 0.03, 0.01), 0, 7); n.mur(x - 0.17, z + e * 0.62 - 0.12, x + 0.17, z + e * 0.62 + 0.12, 1.35)
					var v := M.alea.randf()
					var ry := PI / 2 if e > 0 else -PI / 2                 # l'avant (−x) vers l'allée
					if v < 0.42: M.o("aero/voiturette", x, z + e * 3.6, ry + M.al(-0.05, 0.05), 1.0, 1.0); M.d.poutre("noir", Vector3(x, 0.9, z + e * 0.8), Vector3(x + 0.3, 0.1, z + e * 1.4), 0.03, 0.03); M.d.poutre("noir", Vector3(x + 0.3, 0.1, z + e * 1.4), Vector3(x, 0.6, z + e * 2.3), 0.03, 0.03)
			if r == 0: M.texte("CHARGE %s" % ("OUEST" if s < 0 else "EST"), Vector3((a + b) / 2, 4.35, z - 7.12), PI, 0.5, Color("#dfe3e2"), null, false)
	# celles qui roulent encore, garées en épi près de la sortie
	for q in [[-11.0, 346.0, -2.0, 0], [-6.6, 344.6, -1.8, 0], [7.0, 345.0, -1.2, 0], [11.5, 347.0, -1.35, 1], [-16.0, 349.0, -2.2, 1]]: M.chariots.append({"x": X + q[0], "z": q[1], "ry": q[2], "etat": q[3]})
	M.repere("voiturettes", X - 3, 352, PI)

func _boite_bat(x0: float, z0: float, x1: float, z1: float, h: float, trous_s: Array, mat := "tole", dedans := "platre_use", trous_n := []) -> void:
	M.cloison(x0, z0, x1, z0, 0, h, trous_n, mat, 0.25, dedans if false else mat); M.cloison(x0, z1, x1, z1, 0, h, trous_s, mat, 0.25)
	for x in [x0, x1]: M.mur(x, z0, x, z1, 0, h, mat, 0.25)
	M.b.boite("tole", x0 - 0.5, h + 0.25, z0 - 0.5, x1 + 0.5, h + 0.55, z1 + 0.5, 5); M.b.plan("panneau", x0, z0, x1, z1, h, true)
	M.dehors.zone_rect(x0, z0, x1, z1, "depot", h)

func _atelier() -> void:
	# un vrai atelier : ponts, établis, voiturettes démontées, batteries, pneus
	var x0 := -1010.0; var z0 := 366.0; var x1 := -966.0; var z1 := 396.0; var h := 6.4
	_boite_bat(x0, z0, x1, z1, h, [[-1000, 6.0, 4.6], [-988, 6.0, 4.6], [-976, 6.0, 4.6]], "tole", "platre_use", [[-970, 1.4, 2.2]])
	M.d.plan("beton_sale", x0, z0, x1, z1, 0.02)
	for i in 3:
		var x := -1000.0 + i * 12.0
		M.d.boite("rideau_fer", x - 3, 4.0 - i * 0.6, z1 - 0.2, x + 3, 4.7, z1 - 0.1, 7)
		for e in [-1.4, 1.4]: M.d.boite("rouge", x + e - 0.15, 0, 379, x + e + 0.15, 2.6, 379.4); M.d.boite("rouge", x + e - 0.1, 1.0, 377, x + e + 0.1, 1.15, 382, 7)
		if i != 1: M.o("aero/voiturette", x, 380, PI / 2, 1.0, 1.6, 1.15)
		else: M.o("aero/voiturette", x, 386, 1.3)
		M.neon(x, h - 0.4, 376, 0.3, 3.0, i != 0, 2.2, 14, "lampe", 1.0 if i == 2 else 0.0); M.neon(x, h - 0.4, 388, 0.3, 3.0, i == 1, 2.0, 13)
	for i in 6: M.o(["ph/metal_tool_chest", "bureau/armoire_tiroirs", "ph/metal_office_desk", "bureau/classeur", "magasin/gondole", "ph/metal_tool_chest"][i], x0 + 3 + i * 5.4, z0 + 1.0, 0.0)
	for i in 14: M.o(M.choix(["ph/Barrel_01", "rue/palette_usee", "rue/cartons", "camp/caisses", "ph/plastic_container", "rue/palette", "ph/portable_generator", "ph/plastic_crate_02", "ph/hand_truck"]) if true else "", M.al(x0 + 2, x1 - 2), M.al(z0 + 2.5, z0 + 7), M.al(0, 6))
	for i in 3: M.d.boite_r("noir", Vector3(x1 - 1.0, 0.0, z0 + 6 + i * 4), Vector3(0.9, 1.5, 3.0), 0); M.d.boite_r("lampe_jaune", Vector3(x1 - 1.46, 1.1, z0 + 6 + i * 4), Vector3(0.02, 0.1, 1.2), 0, 7); M.dehors.mur(x1 - 1.5, z0 + 4.5 + i * 4, x1 - 0.5, z0 + 7.5 + i * 4, 1.5)
	M.fouiller(x0 + 4, z0 + 2.6, "outils", 1.0); M.fouiller(x0 + 20, z0 + 2.6, "outils", 1.0); M.fouiller(x1 - 6, 390, "outils", 0.5)
	for i in 4: M.infecte(M.al(x0 + 4, x1 - 4), M.al(z0 + 6, z1 - 4), "depot")
	M.texte("ATELIER NAVETTES", Vector3(-988, 5.6, z1 + 0.16), 0, 0.8, Color("#24313a")); M.repere("atelier", -988, 392, 0)

func _bureau() -> void:
	var x0 := -790.0; var z0 := 336.0; var x1 := -766.0; var z1 := 350.0; var h := 3.2
	_boite_bat(x0, z0, x1, z1, h, [[-785, 1.5, 2.3]], "brique", "platre")
	M.d.plan("lino", x0, z0, x1, z1, 0.02); M.mur(-778, z0, -778, z1 - 4, 0, h, "platre", 0.15)
	M.vitrage(-782.5, z1 + 0.16, -768, z1 + 0.16, 1.0, 2.6, 2.4, [], 0.3, 0.0, "verre_sale", 1.6)
	for i in 2:
		var x := -786.0 + i * 14.0; M.o("ph/metal_office_desk", x, 342, 0); M.o("labo/ordinateur", x, 342, 0, 0.8, 0.0, 0.78); M.o("labo/chaise_bureau", x + 0.3, 340.6, 0.5, 1.0, 0.0); M.o("bureau/classeur", x + 4, 337, 0); M.o("bureau/vestiaire", x + 2, 337, 0); M.neon(x, h - 0.02, 343, 2.0, 0.4, i == 0, 1.6, 9); M.fouiller(x, 340.8, "bureau", 0.8)
	M.d.boite_r("bois", Vector3(-786, 1.2, z0 + 0.2), Vector3(3.0, 1.2, 0.06), 0, 7)              # le tableau des clés
	for i in 9: M.d.boite_r("alu", Vector3(-787.2 + (i % 5) * 0.6, 1.5 + (i / 5) * 0.45, z0 + 0.26), Vector3(0.05, 0.14, 0.02), 0, 7)
	M.o("aero/canape", -771, 348.6, PI); M.o("souterrain/distributeur", -768, 337, 0); M.fouiller(-768, 338.4, "distributeur", 1.0)
	M.texte("NAVETTES ÉLECTRIQUES  ·  ACCUEIL", Vector3(-778, 2.95, z1 + 0.2), 0, 0.4, Color("#e6e2d6")); M.repere("bureau_navettes", -784, 346, PI)
	M.mort("employee", -772, 344)

func _cour() -> void:
	var P: Object = M.get_meta("peintre"); var S: Object = M.get_meta("sol_l")
	# le portique de sortie, la barrière levée, les panneaux de route
	for e in [-7.0, 7.0]: M.b.boite("alu", X + e - 0.2, 0, 330 - 0.2, X + e + 0.2, 5.4, 330 + 0.2); M.dehors.mur(X + e - 0.2, 329.8, X + e + 0.2, 330.2, 40)
	M.b.boite("alu", X - 7.2, 5.2, 329.8, X + 7.2, 5.6, 330.2, 7)
	M.panneau("SATELLITE  ·  TERMINAUX  ↑", Vector3(X, 4.6, 329.6), 0, 9.0, 1.0, "bleu", Color("#f0efe8"), 0.0, false, true); M.panneau("DÉPÔT NAVETTES", Vector3(X, 4.6, 329.4), PI, 9.0, 1.0, "bleu", Color("#f0efe8"), 0.0, false, true)
	for e in [-1.0, 1.0]: M.o("camp/barriere", X + e * 11.0, 330, 0.0); M.o("camp/barriere", X + e * 14.6, 330, 0.0)
	for i in 6: S.mat_lumiere(X + (-90 if i % 2 else 90), 350 + (i / 2) * 44, 10.0, i % 3 != 1)
	for i in 10: M.infecte(X + M.al(-90, 90), M.al(350, 470), "depot")
	for i in 5: M.mort(M.choix(["ouvrier", "employee", "civil"]), X + M.al(-80, 80), M.al(345, 470))
	for i in 6: M.bagages(X + M.al(-80, 80), M.al(345, 350), 5, 2.0)
	M.o("ville/bus", -930, 470, 0.4); M.o("ville/pickup", -842, 356, 1.2); M.o("ville/monospace", -822, 352, 0.3); M.o("ph/portable_generator", -850, 357, 0.2)
	# balisage de la route : cônes, chevrons, lampes basses tous les 25 m
	var R: Array = S.CHEMIN if "CHEMIN" in S else []
	for i in R.size():
		var a: Vector2 = R[i][0]; var b: Vector2 = R[i][1]; var L := a.distance_to(b); var u := (b - a) / L; var w := Vector2(-u.y, u.x) * 4.4
		for k in int(L / 25.0):
			var p := a + u * (12 + k * 25.0) + w * (1 if k % 2 else -1)
			M.d.fut("jaune", Vector3(p.x, 0, p.y), 0.09, 0.09, 0.5, 8); M.d.fut("lampe_bleue", Vector3(p.x, 0.5, p.y), 0.1, 0.08, 0.1, 8)
			if k % 2 == 0: M.lampe(Vector3(p.x, 0.9, p.y), Color(0.45, 0.7, 1.0), 0.9, 6.0)
