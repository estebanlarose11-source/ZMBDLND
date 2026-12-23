extends RefCounted
## L'hôtel « Le Zénith », posé sur le toit du Terminal 2 : le refuge des survivants. Un salon-accueil, un étage de chambres,
## une terrasse avec potager. Ses fenêtres allumées sont la lumière que l'on voit depuis le Satellite.

var M: AeroMonde
const X0 := 120.0
const X1 := 300.0
const Z0 := 152.0
const Z1 := 188.0
const Y0 := AeroMonde.HOTEL
const Y1 := 28.4
const Y2 := 32.8
var a0: AeroNiveau
var a1: AeroNiveau
var a2: AeroNiveau

func batir(m: AeroMonde) -> void:
	M = m
	a0 = M.niveau("hotel", int(X0) - 6, int(Z0) - 6, int(X1) + 6, int(Z1) + 6, Y0)
	a1 = M.niveau("chambres", int(X0) - 6, int(Z0) - 6, int(X1) + 6, int(Z1) + 6, Y1)
	a2 = M.niveau("terrasse", int(X0) - 6, int(Z0) - 6, int(X1) + 6, int(Z1) + 6, Y2)
	a0.zone_rect(X0, Z0, X1, Z1, "hotel", Y1 - 0.5); a1.zone_rect(X0, Z0, X1, Z1, "chambres", Y2 - 0.5)
	_enveloppe(); _volees(); _salon(); _chambres(); _terrasse(); _porteurs()
	M.n = M.dehors

const V1 := [290.0, 153.0, 294.0, 162.0]      # escalier 24 → 28,4 (on monte vers le nord, z décroissant)
const V2 := [282.0, 153.0, 286.0, 162.0]      # escalier 28,4 → 32,8

func _enveloppe() -> void:
	M.b.boite("beton", X0 - 1, Y0 - 0.9, Z0 - 1, X1 + 1, Y0 - 0.02, Z1 + 1, 6)
	M.b.plan("marbre", X0, Z0, 214, Z1, Y0); M.b.plan("bois", 214, Z0, 262, Z1, Y0); M.b.plan("lino", 262, Z0, X1, Z1, Y0)
	M.plan_troue("platre", X0, Z0, X1, Z1, Y1 - 0.5, [V1], true); M.plan_troue("moquette_or", X0, Z0, X1, Z1, Y1, [V1])
	M.plan_troue("platre", X0, Z0, X1, Z1, Y2 - 0.5, [V2], true); M.plan_troue("gravier", X0, Z0, X1, Z1, Y2, [V2])
	# façades : grandes baies, bandeaux clairs, balcons
	for k in 2:
		var y := [Y0, Y1][k] as float; var n := [a0, a1][k] as AeroNiveau; M.n = n
		for z in [Z0, Z1]:
			var s := 1.0 if z == Z1 else -1.0
			M.vitrage(X0, z, X1, z, y, y + 3.9, 2.5, [], 0.0, 0.5, "verre", 3.4)
			M.b.boite("panneau", X0 - 0.6, y + 3.9, z - 0.5, X1 + 0.6, y + 4.42, z + 0.5, 7)
			# les fenêtres habitées : rideaux tirés, lumière chaude derrière
			for i in 24:
				var x := X0 + 3.75 + i * 7.5
				var f := M.alea.randf()
				if k == 1 or i < 12:
					var zz: float = z - s * 0.35
					M.d.teinte = Color("#e8d6b4").lerp(Color("#b9634a"), 1.0 if i % 5 == 2 else 0.0)
					for e in [-1.0, 1.0]:
						var w := 0.9 if f < 0.75 else 2.4; var cx = x + e * (3.4 - w / 2)
						M.d.boite("drap", cx - w / 2, y + 0.3, zz - 0.04, cx + w / 2, y + 3.5, zz + 0.04, 4)
					M.d.teinte = Color.WHITE
				if f < 0.62:                                      # vue du dehors : la pièce est éclairée
					var zg = z - s * 0.42; var a := x - 3.4; var c := x + 3.4
					if s > 0: M.b.quad("fenetre", Vector3(a, y + 3.6, zg), Vector3(c, y + 3.6, zg), Vector3(c, y + 0.4, zg), Vector3(a, y + 0.4, zg))
					else: M.b.quad("fenetre", Vector3(c, y + 3.6, zg), Vector3(a, y + 3.6, zg), Vector3(a, y + 0.4, zg), Vector3(c, y + 0.4, zg))
		for x in [X0, X1]: M.mur(x, Z0, x, Z1, y, y + 4.42, "panneau", 0.4, "papier" if x == X1 else "panneau")
	# l'enseigne, au-dessus du toit, à moitié allumée
	for s in [-1.0, 1.0]:
		var z := Z0 - 0.4 if s < 0 else Z1 + 0.4
		var ry := PI if s < 0 else 0.0
		M.texte("HÔTEL LE ZÉNITH", Vector3(210, Y2 + 3.6, z), ry, 3.4, Color(1.6, 1.15, 0.6), null, false).visibility_range_end = 1400.0
		for i in 8: M.b.poutre("alu_noir", Vector3(190 + i * 5.8, Y2, z), Vector3(190 + i * 5.8, Y2 + 5.4, z), 0.12, 0.12)
	# côté ouest, face au Satellite : les fenêtres du pignon, que l'on voit de l'autre bout du tarmac
	for k in 2:
		for i in 8:
			var z := Z0 + 4.3 + i * 3.9; var y := [Y0, Y1][k] as float + 0.9
			M.b.quad("fenetre" if i * 3 + k != 7 else "verre_sale", Vector3(X0 - 0.75, y + 2.0, z - 1.3), Vector3(X0 - 0.75, y + 2.0, z + 1.3), Vector3(X0 - 0.75, y, z + 1.3), Vector3(X0 - 0.75, y, z - 1.3))
			for e in [-1.3, 0.0, 1.3]: M.d.boite("alu_noir", X0 - 0.8, y, z + e - 0.05, X0 - 0.2, y + 2.05, z + e + 0.05, 7)
	M.set_meta("lueur", Vector3(X0 - 2, 30, 170))

## Le grand écran de la salle radio : un radar de tour vu de face (il regarde vers -z), ses pistes, trois échos et les consignes.
func _radar(c: Vector3) -> void:
	M.d.boite("alu_noir", c.x - 1.5, c.y - 0.72, c.z - 0.005, c.x + 1.5, c.y + 0.72, c.z + 0.02, 7)
	for r in [0.2, 0.4, 0.6]:
		for i in 40:
			var a := TAU * i / 40.0; var b := TAU * (i + 1) / 40.0
			M.d.poutre("lampe_verte", c + Vector3(cos(a) * r - 0.7, sin(a) * r, -0.01), c + Vector3(cos(b) * r - 0.7, sin(b) * r, -0.01), 0.006, 0.006)
	for q in [[-0.6, 0.0, 0.6, 0.0], [0.0, -0.6, 0.0, 0.6], [0.0, 0.0, 0.42, 0.42], [-0.3, 0.16, 0.34, 0.1], [-0.3, -0.2, 0.34, -0.26]]:
		M.d.poutre("lampe_verte", c + Vector3(q[0] - 0.7, q[1], -0.012), c + Vector3(q[2] - 0.7, q[3], -0.012), 0.008, 0.008)
	for q in [[0.22, 0.33], [-0.31, 0.12], [0.12, -0.4]]: M.d.boite("lampe_jaune", c.x - 0.72 + q[0], c.y + q[1] - 0.02, c.z - 0.02, c.x - 0.68 + q[0], c.y + q[1] + 0.02, c.z - 0.01, 7)
	var l := ["RADAR DE TOUR", "PISTE NORD : LIBRE", "PISTE SUD : BLOQUÉE", "TRAFIC : AUCUN", "FRÉQUENCE 121,5"]
	for i in l.size(): M.texte(l[i], c + Vector3(0.75, 0.48 - i * 0.24, -0.02), PI, 0.13 if i == 0 else 0.1, Color(0.3, 1.1, 0.55), null, false)

func _volees() -> void:
	for q in [[V1, Y0, Y1, a0, a1], [V2, Y1, Y2, a1, a2]]:
		var v: Array = q[0]; var bas: AeroNiveau = q[3]; var haut: AeroNiveau = q[4]; var yb: float = q[1]; var yh: float = q[2]
		M.n = bas
		M.escalier(v[0], v[1], v[2], v[3], 1, yh, yb, "bois", [bas, haut])
		M.passage(v, "y", (yb + yh) / 2, bas, haut)
		# en bas : joues pleines ; en haut : garde-corps sur trois côtés
		for x in [v[0], v[2]]: bas.mur(x - 0.1, v[1], x + 0.1, v[3], 40); M.d.poutre("bois", Vector3(x, yb + 1.0, v[3]), Vector3(x, yh + 1.0, v[1]), 0.07, 0.07); M.b.quad("platre", Vector3(x, yh, v[3]), Vector3(x, yh, v[1]), Vector3(x, yh - 0.5, v[1]), Vector3(x, yh - 0.5, v[3])); M.b.quad("platre", Vector3(x, yh, v[1]), Vector3(x, yh, v[3]), Vector3(x, yh - 0.5, v[3]), Vector3(x, yh - 0.5, v[1]))
		bas.mur(v[0], v[1] - 0.2, v[2], v[1], 40)
		M.n = haut; M.garde_corps(v[0] - 0.1, v[1], v[0] - 0.1, v[3], yh); M.garde_corps(v[2] + 0.1, v[1], v[2] + 0.1, v[3], yh); M.garde_corps(v[0], v[3] + 0.1, v[2], v[3] + 0.1, yh)

func _salon() -> void:
	M.n = a0; var y := Y0; var h := Y1 - 0.5
	M.ascenseur("hotel", 140.0, 161.0, M.dehors, AeroMonde.NIV, a0, Y0, PI / 2, "HÔTEL LE ZÉNITH")
	M.b.boite("bois", 138.4, y, 159.4, 138.6, h, 162.6, 7)
	# réception
	M.o("aero/accueil", 158, 156.4, -PI / 2 + PI, 1.0, 1.0); M.texte("LE ZÉNITH", Vector3(158, y + 2.7, Z0 + 1.6), 0, 0.6, Color("#d9b06a"), null, false)
	M.b.boite("bois", 150, y, Z0 + 1.2, 166, y + 3.4, Z0 + 1.5, 7); a0.mur(150, Z0 + 1.0, 166, Z0 + 1.6, 40)
	for i in 15: M.d.boite("alu", 151 + i * 0.95, y + 1.3, Z0 + 1.5, 151.6 + i * 0.95, y + 1.9, Z0 + 1.6, 7)
	M.o("aero/sonnette", 160, 157.0, 0, 1.0, 0.0, y + 1.1); M.fouiller(157, 154.6, "papier", 1.0)
	# le salon des survivants : canapés, matelas, lampes, cartes au mur
	for q in [[150, 176, 0.0], [164, 177, 0.1], [178, 175, -0.1]]: M.o("aero/salon", q[0], q[1], q[2], 1.0, 0.7); M.o("aero/fauteuil", q[0] + 3.4, q[1] + 0.6, -PI / 2 - 0.3); M.lampe(Vector3(q[0], y + 1.9, q[1] + 2.6), Color(1.0, 0.66, 0.36), 2.2, 9.0); M.d.poutre("alu_noir", Vector3(q[0], y, q[1] + 2.6), Vector3(q[0], y + 1.6, q[1] + 2.6), 0.04, 0.04); M.d.fut("lampe_chaude", Vector3(q[0], y + 1.6, q[1] + 2.6), 0.26, 0.16, 0.34, 14)
	for i in 8: M.o("camp/lit_camp", 126 + (i % 4) * 2.2, 172 + (i / 4) * 6.0, 0.0 if i < 4 else PI); M.o(M.choix(["aero/valise_rouge", "rue/valise", "camp/caisses", "rue/valise_cuir"]), 127.1 + (i % 4) * 2.2, 175 + (i / 4) * 6.0, M.al(0, 6), 0.8, 0.0)
	for i in 5: var x := 126.0 + i * 2.6; M.d.boite("drap", x, y + 1.0, 179.2, x + 2.1, y + 2.6, 179.24, 7); M.d.poutre("noir", Vector3(124, y + 2.6, 179.22), Vector3(137, y + 2.6, 179.22), 0.015, 0.015) if i == 0 else null
	for i in 9: M.o("aero/palmier" if i % 3 == 0 else "aero/plante", 146 + i * 7.6, Z1 - 1.4, M.al(0, 6))
	for i in 6: M.neon(150 + i * 11, h - 0.02, 169, 1.4, 0.5, i % 3 != 1, 1.5, 13, "lampe_chaude")
	for i in 6:                                                   # colonnes, tapis, bibliothèques : un hall habité
		for z in [161.0, 179.0]:
			if i == 1 and z < 170: continue
			var x := 134.0 + i * 11.6; M.b.fut("marbre", Vector3(x, y, z), 0.42, 0.42, h - y, 16, false); a0.mur(x - 0.35, z - 0.35, x + 0.35, z + 0.35, 40); M.d.fut("alu", Vector3(x, y, z), 0.5, 0.5, 0.16, 16)
			for e in [-1.0, 1.0]: M.d.boite_r("lampe_chaude", Vector3(x, y + 2.1, z + e * 0.46), Vector3(0.12, 0.34, 0.08), 0, 7)
			if (i + int(z)) % 2: M.lampe(Vector3(x, y + 2.3, z + (0.9 if z < 170 else -0.9)), Color(1.0, 0.7, 0.42), 1.9, 9.5)
	for q in [[150, 177, 9, 6], [164, 178, 9, 6], [178, 176, 9, 6], [186, 160, 10, 7], [160, 160.5, 10, 4]]: M.d.plan("moquette_rouge", q[0] - q[2] / 2.0, q[1] - q[3] / 2.0, q[0] + q[2] / 2.0, q[1] + q[3] / 2.0, y + 0.012)
	for i in 4: M.o("ph/wooden_bookshelf_worn", 181 + i * 1.5, Z0 + 1.0, 0.0)
	M.o("aero/canape", 184, 162, PI); M.o("aero/canape", 188, 162, PI); M.o("aero/fauteuil", 190.6, 158.6, -PI / 2); M.o("aero/tables", 186, 159, 0.0, 1.0, 0.8); M.lampe(Vector3(187, y + 1.9, 157), Color(1.0, 0.66, 0.36), 2.2, 9.0); M.d.fut("lampe_chaude", Vector3(187, y + 1.6, 157), 0.26, 0.16, 0.34, 14); M.d.poutre("alu_noir", Vector3(187, y, 157), Vector3(187, y + 1.6, 157), 0.04, 0.04)
	for i in 12: M.o(M.choix(["rue/cartons", "camp/caisses", "ph/plastic_crate_02", "ph/cardboard_box_01", "ph/wooden_crate_01", "ph/plastic_bottle_gallon", "ph/metal_jerrycan"]), 192.6 + M.al(-1.6, 1.6), M.al(Z0 + 1.6, 164) if i % 2 else M.al(176, 186), M.al(0, 6))
	for i in 3: M.d.boite("tissu", 134.6, y, 167.4 + i * 0.0, 134.7, y + 2.2, 186, 7) if i == 0 else null    # la tenture du dortoir
	# le mur des disparus et la carte de l'aéroport
	M.mur(196, Z0, 196, 166, y, h, "papier", 0.2); M.mur(196, 174, 196, Z1, y, h, "papier", 0.2)
	for i in 38: M.d.teinte = Color(M.choix(["#e8e2d0", "#d9cfae", "#c9d2d6", "#e2c9c0"])); M.d.boite_r("blanc", Vector3(195.88, y + M.al(0.9, 2.3), M.al(Z0 + 3, 165)), Vector3(M.al(0.16, 0.3), M.al(0.2, 0.34), 0.008), -PI / 2, 7)
	M.d.teinte = Color.WHITE; M.texte("ILS NOUS CHERCHENT", Vector3(195.86, y + 2.75, 159), -PI / 2, 0.24, Color("#7e2318"))
	# le restaurant
	M.mur(262, Z0, 262, 166, y, h, "papier", 0.2); M.mur(262, 174, 262, Z1, y, h, "papier", 0.2)
	var pris := [[208.0, 162.0, 216.0, 162.0], [222.0, 178.0, 230.0, 178.0], [240.0, 155.0, 260.0, 158.0], [240.0, 162.0, 248.0, 162.0], [250.0, 178.0, 258.0, 178.0], [195.0, 175.0, 197.5, 186.0]]
	for i in 10:
		for j in 6:
			var p := Vector2(200.5 + i * 6.2, [156.2, 161.2, 166.2, 173.8, 178.8, 183.6][j])
			if pris.any(func(q): return p.x > q[0] - 1.9 and p.x < q[2] + 1.9 and p.y > q[1] - 1.7 and p.y < q[3] + 1.7) or M.alea.randf() < 0.1: continue
			M.o("aero/tables", p.x, p.y, M.al(-0.1, 0.1) + (PI / 2 if M.alea.randf() < 0.3 else 0.0), 1.0, 0.85)
			if (i + j) % 3 == 0:
				if i % 3 == 1 or j in [0, 5]: M.lampe(Vector3(p.x, y + 1.95, p.y), Color(1.0, 0.7, 0.4), 3.4, 10.0)
				M.d.fut("alu_noir", Vector3(p.x, y + 2.2, p.y), 0.26, 0.05, 0.22, 14); M.d.fut("lampe_chaude", Vector3(p.x, y + 2.17, p.y), 0.2, 0.2, 0.04, 14); M.d.poutre("alu_noir", Vector3(p.x, y + 2.4, p.y), Vector3(p.x, h, p.y), 0.02, 0.02)
			for k in M.alea.randi_range(0, 3):                     # assiettes, verres, carafes, bougies
				var g := p + Vector2(M.al(-0.28, 0.28), M.al(-0.28, 0.28)); M.p.fut("blanc", Vector3(g.x, y + 0.9, g.y), 0.12, 0.12, 0.018, 12); M.p.fut("verre_sale", Vector3(g.x + 0.17, y + 0.9, g.y + 0.06), 0.032, 0.038, 0.12, 8)
			if M.alea.randf() < 0.35: M.p.fut("blanc", Vector3(p.x, y + 0.9, p.y), 0.03, 0.03, 0.12, 8); M.p.fut("lampe_chaude", Vector3(p.x, y + 1.02, p.y), 0.008, 0.002, 0.03, 6)
	M.d.boite("bois", 240, y, 155, 260, y + 1.1, 155.7); M.d.boite("marbre", 239.9, y + 1.1, 154.9, 260.1, y + 1.16, 155.9, 7); a0.mur(240, 155, 260, 155.8, 1.15); M.o("aero/cafe", 244, 155.3, 0, 1.0, 0.0, y + 1.16); M.fouiller(250, 153.9, "cuisine", 1.0); M.o("magasin/frigo", 258, 153, 0)
	# l'infirmerie et la salle radio
	M.cloison(262, 166, X1, 166, y, h, [[270, 1.6, 2.3], [287, 5.0, 2.8], [296.5, 4.0, 2.8]], "platre", 0.2); M.cloison(262, 174, X1, 174, y, h, [[270, 1.6, 2.3], [290, 1.6, 2.3]], "platre", 0.2); M.mur(279, Z0, 279, 166, y, h, "platre", 0.2); M.mur(280, 174, 280, Z1, y, h, "platre", 0.2)
	for i in 3: M.o("hopital/lit", 264.6 + i * 5, 155.4, PI / 2, 0.75, 0.9); M.o("hopital/perfusion", 266.6 + i * 5, 153.4, 0)
	M.o("labo/armoire_labo", 277.6, 160, -PI / 2); M.fouiller(276.4, 160, "medic", 1.0); M.lampe(Vector3(270, y + 2.1, 159), Color(1.0, 0.93, 0.82), 1.2, 11.0); M.d.boite("lampe", 268, h - 0.05, 158.8, 272, h - 0.02, 159.2, 7); M.texte("INFIRMERIE", Vector3(270, y + 2.6, 166.12), 0, 0.26, Color("#8f2a1e")); M.repere("infirmerie", 271, 163, 0.0, null, a0)
	for i in 3: M.o("ph/metal_office_desk", 283 + i * 4.4, 186, PI, 1.0); M.o("labo/ordinateur" if i != 1 else "ph/vintage_radio_transceiver", 283 + i * 4.4, 186, PI, 0.9 if i != 1 else 1.4, 0.0, y + 0.78); M.o("labo/chaise_bureau", 283 + i * 4.4, 184.6, 0.3, 1.0, 0.0)
	M.d.boite("noir", 281, y + 1.4, Z1 - 1.05, 299, y + 2.9, Z1 - 0.95, 7); _radar(Vector3(288, y + 2.15, Z1 - 1.07)); M.lampe(Vector3(288, y + 2.0, 185), Color(0.5, 1.0, 0.7), 1.4, 7.0); M.texte("SALLE RADIO", Vector3(290, y + 2.6, 173.88), PI, 0.26, Color("#2b3a44")); M.repere("radio_hotel", 288, 182, 0.0, null, a0); M.fouiller(297, 180, "bureau", 0.9)
	_vie(y, h)
	M.repere("hotel", 150, 168, -PI / 2, null, a0); M.repere("chef", 172, 170, PI / 2, null, a0); M.repere("restaurant", 230, 170, -PI / 2, null, a0)
	for i in 5: M.repere("survivant%d" % i, [156.0, 166.0, 210.0, 226.0, 270.0][i], [172.0, 180.0, 164.0, 178.0, 162.0][i], M.al(0, 6), null, a0)
	for i in 4: M.neon(268 + i * 8, h - 0.02, 170, 1.6, 0.4, i != 2, 1.5, 9, "lampe_chaude")

## Tout ce qui fait qu'on habite là : poutres, coins cloisonnés, livres, vivres, plantes, linge, cuisine.
func _vie(y: float, h: float) -> void:
	for i in 32:                                                  # un plafond à poutres
		var x := X0 + 2.0 + i * 5.7
		if x > V1[0] - 1.0 and x < V1[2] + 1.0: M.d.boite("bois", x - 0.12, h - 0.26, 163.0, x + 0.12, h, Z1); continue
		M.d.boite("bois", x - 0.12, h - 0.26, Z0, x + 0.12, h, Z1, 6)
	for z in [161.0, 170.0, 179.0]: M.d.boite("bois", X0, h - 0.34, z - 0.16, 262.0, h, z + 0.16, 6)
	# claustras de bois : ils découpent le hall en salons
	var claustra := func(x0: float, z0: float, x1: float, z1: float) -> void:
		var a := Vector3(x0, y, z0); var b := Vector3(x1, y, z1); var n := int(a.distance_to(b) / 0.22)
		for i in n + 1: var p := a.lerp(b, float(i) / n); M.d.boite("bois", p.x - 0.03, y, p.z - 0.05, p.x + 0.03, y + 2.5, p.z + 0.05) if absf(x1 - x0) > absf(z1 - z0) else M.d.boite("bois", p.x - 0.05, y, p.z - 0.03, p.x + 0.05, y + 2.5, p.z + 0.03)
		for yy in [0.02, 0.9, 2.46]: M.d.poutre("bois", a + Vector3(0, yy, 0), b + Vector3(0, yy, 0), 0.1, 0.08)
		a0.mur(minf(x0, x1) - 0.06, minf(z0, z1) - 0.06, maxf(x0, x1) + 0.06, maxf(z0, z1) + 0.06, 2.4)
	for q in [[138.0, 172.0, 138.0, 181.5], [143.6, 172.4, 143.6, 180.0], [157.0, 173.4, 157.0, 181.0], [171.0, 173.4, 171.0, 181.0], [180.0, 156.0, 180.0, 164.0], [208.0, 162.0, 216.0, 162.0], [222.0, 178.0, 230.0, 178.0], [240.0, 162.0, 248.0, 162.0], [250.0, 178.0, 258.0, 178.0]]: claustra.call(q[0], q[1], q[2], q[3])
	# bibliothèques, vivres et eau, bien rangés par les survivants
	for i in 4: AeroMeubles.etagere(M, 182.0 + i * 2.2, Z0 + 0.6, 0.0, 2.1, 2.4, 6, 0.34, ["livres"], "bois", 0.86)
	for i in 3: AeroMeubles.etagere(M, 147.0 + i * 3.0, Z1 - 1.1, PI, 2.4, 1.1, 3, 0.34, ["livres", "livres", "souvenir"], "bois", 0.7)
	for i in 3: AeroMeubles.etagere(M, 195.6, 177.0 + i * 3.1, -PI / 2, 2.9, 2.2, 5, 0.5, ["stock", "encas", "encas", "boisson", "encas"], "acier", 0.8)
	M.texte("RÉSERVE · UNE PART CHACUN", Vector3(195.5, y + 2.75, 180), -PI / 2, 0.18, Color("#2b3a44"))
	for i in 5: M.o(M.choix(["ph/plastic_crate_02", "ph/plastic_crate_03", "ph/plastic_bottle_gallon", "ph/cardboard_box_01"]), 193.6 + M.al(-0.5, 0.5), 176.0 + i * 2.1, M.al(0, 6))
	# le dortoir : couvertures, sacs, petites affaires au pied des lits
	for i in 8:
		var x := 126.0 + (i % 4) * 2.2; var z := 172.0 + (i / 4) * 6.0
		M.d.teinte = Color(["#6f4a3a", "#4a5f73", "#7a7050", "#5a6b52"][i % 4]); M.d.boite_r("drap", Vector3(x, y + 0.47, z + (0.35 if i < 4 else -0.35)), Vector3(0.82, 0.05, 1.3), M.al(-0.05, 0.05), 7); M.d.teinte = Color.WHITE
		AeroMeubles.papier(M, Vector3(x + 0.9, y + 0.02, z), Basis(Vector3.UP, M.al(0, 6)) * Basis(Vector3.RIGHT, -PI / 2), 0.21, [4, 1, 5, 0][i % 4])
		if i % 3 == 0: M.lampe(Vector3(x + 1.0, y + 0.7, z), Color(1.0, 0.68, 0.38), 1.0, 4.5); M.d.fut("lampe_chaude", Vector3(x + 1.0, y + 0.02, z), 0.07, 0.07, 0.2, 10); M.d.fut("alu_noir", Vector3(x + 1.0, y + 0.22, z), 0.09, 0.05, 0.05, 10)
	# le salon : tapis de jeu, tables basses occupées, plantes, tableau d'organisation
	M.o("ph/standing_chalkboard_01", 176.0, 166.0, PI * 0.85); M.o("ph/vintage_radio_transceiver", 186.0, 159.0, 0.6, 1.0, 0.0, y + 0.76)
	for q in [[150, 176], [164, 177], [178, 175]]:
		for i in 4: AeroMeubles.papier(M, Vector3(q[0] + M.al(-1.8, 1.8), y + 0.022 + i * 0.002, q[1] + M.al(0.9, 2.6)), Basis(Vector3.UP, M.al(0, 6)) * Basis(Vector3.RIGHT, -PI / 2), 0.26, M.alea.randi() % 5)
		M.o("aero/palmier", q[0] - 3.6, q[1] - 2.2, M.al(0, 6)); M.o("ph/plastic_crate_02", q[0] + 4.4, q[1] + 2.0, M.al(0, 6))
	# le restaurant : buffet, bouteilles, vaisselle, nappes, fourneaux de fortune
	for i in 4: AeroMeubles.etagere(M, 241.5 + i * 3.4, Z0 + 0.35, 0.0, 3.3, 2.5, 6, 0.36, ["boisson", "boisson", "boisson", "encas", "boisson", "boisson"], "bois", 0.78, true, null, i % 2 == 0)
	for i in 10: var x := M.al(241, 259); M.d.fut("blanc", Vector3(x, y + 1.16, 155.2 + M.al(-0.2, 0.3)), 0.12, 0.13, 0.015, 12); AeroMeubles.bouteille(M, Vector3(x + 0.3, y + 1.16, 155.4), M.al(0.24, 0.32), 0.037, i)
	for i in 3: AeroMeubles.frigo(M, 256.0 + i * 1.35, 157.6 + 0.0 * i, 0.0) if false else null
	for i in 5: M.lampe(Vector3(242 + i * 4.2, y + 2.2, 155.6), Color(1.0, 0.72, 0.42), 1.3, 6.0) if i % 2 == 0 else null; M.d.fut("alu_noir", Vector3(242 + i * 4.2, y + 2.35, 155.4), 0.2, 0.05, 0.22, 14); M.d.fut("lampe_chaude", Vector3(242 + i * 4.2, y + 2.32, 155.4), 0.15, 0.15, 0.03, 14); M.d.poutre("noir", Vector3(242 + i * 4.2, y + 2.5, 155.4), Vector3(242 + i * 4.2, h, 155.4), 0.02, 0.02)
	for i in 7:
		for j in 4:
			if j == 1 and i > 3: continue
			var p := Vector2(202 + i * 8.0, 156.5 + j * 8.4); AeroMeubles.bouteille(M, Vector3(p.x, y + 0.9, p.y - 0.15), 0.28, 0.036, i + j) if (i + j) % 3 else null
			if (i * j) % 3 == 0: M.d.plan("moquette_rouge", p.x - 1.8, p.y - 1.8, p.x + 1.8, p.y + 1.8, y + 0.012)
	for i in 6: M.o("aero/palmier" if i % 2 else "aero/plante", 199.0 + i * 11.0, Z1 - 1.3, M.al(0, 6)); M.o("aero/plante", 204.0 + i * 9.0, 170.0 + (3.8 if i % 2 else -3.8), M.al(0, 6))
	AeroMeubles.affiche(M, Vector3(196.11, y + 1.8, 158), Basis(Vector3.UP, PI / 2), 1.0, 1.5, 7); AeroMeubles.affiche(M, Vector3(196.11, y + 1.8, 181), Basis(Vector3.UP, PI / 2), 1.0, 1.5, 1)
	# l'infirmerie : paravents, médicaments
	for i in 2: AeroMeubles.etagere(M, 263.0 + i * 0.0 + 0.0, 159.0 + i * 3.0, PI / 2, 2.6, 2.0, 5, 0.36, ["pharma"], "blanc", 0.6)
	for i in 2: var x := 267.2 + i * 5.0; M.d.teinte = Color("#a9c0b8"); M.d.boite("drap", x - 0.02, y + 0.3, Z0 + 1.0, x + 0.02, y + 2.0, Z0 + 5.0, 7); M.d.teinte = Color.WHITE; M.d.poutre("alu", Vector3(x, y + 2.02, Z0 + 0.6), Vector3(x, y + 2.02, Z0 + 5.2), 0.03, 0.03)

func _chambres() -> void:
	M.n = a1; var y := Y1; var h := Y2 - 0.5
	for i in 24:
		var x0 := X0 + i * 7.5; var x1 := x0 + 7.5; var cage := x0 >= 277.0
		for s in [-1.0, 1.0]:
			if s < 0 and cage: continue
			var zc := 168.4 if s < 0 else 171.6; var zf := Z0 if s < 0 else Z1
			var num := 101 + i * 2 + (1 if s > 0 else 0); var ouverte: bool = M.alea.randf() < 0.8
			M.cloison(x0, zc, x1, zc, y, h, [[x0 + 1.4, 1.1, 2.1]] if ouverte else [], "papier", 0.16)
			if not ouverte: M.d.boite("bois", x0 + 0.85, y, zc - 0.1, x0 + 1.95, y + 2.1, zc + 0.1)
			else: M.d.boite_r("bois", Vector3(x0 + 2.4, y, zc + s * 0.55), Vector3(1.05, 2.08, 0.05), PI / 2 - 0.25 * s)
			M.texte(str(num), Vector3(x0 + 2.25, y + 1.6, zc - s * 0.1), 0.0 if s < 0 else PI, 0.13, Color("#d9b06a"))
			M.mur(x1, minf(zc, zf), x1, maxf(zc, zf), y, h, "papier", 0.16)
			if not ouverte: continue
			if s > 0 and i >= 7 and (i * 5 + int(s > 0)) % 4 and not M.reperes.has("chambre"): M.repere("chambre", x0 + 2.2, zc + 5.6, PI + 0.5, null, a1)
			var P := func(dx: float, dz: float) -> Vector2: return Vector2(x0 + dx, zc + s * dz)
			var av := PI if s > 0 else 0.0
			# la salle de bains
			M.mur(x0 + 2.9, zc, x0 + 2.9, zc + s * 4.6, y, h, "carreau_mur", 0.12); M.cloison(x0 + 2.9, zc + s * 4.6, x1, zc + s * 4.6, y, h, [[x0 + 4.0, 0.95, 2.1]], "papier", 0.12, "")
			M.d.plan("carreau_blanc", x0 + 3.0, minf(zc, zc + s * 4.6), x1 - 0.1, maxf(zc, zc + s * 4.6), y + 0.01)
			var q: Vector2 = P.call(6.9, 1.2); M.o("aero/wc", q.x, q.y, -PI / 2, 1.0); q = P.call(6.9, 2.9); M.o("aero/lavabo", q.x, q.y, -PI / 2, 1.0, 0.9, y + 0.42); q = P.call(4.4, 0.9); M.d.boite_r("blanc", Vector3(q.x, y, q.y), Vector3(1.7, 0.55, 0.8), 0); a1.boite(q, Vector2(1.7, 0.8), 0, 0.6)
			M.neon(x0 + 5, h - 0.02, zc + s * 2.4, 0.9, 0.3, (i * 3 + num) % 4 == 0, 1.3, 5.0)
			# la chambre
			q = P.call(5.9, 9.0); M.o("aero/lit", q.x, q.y, 0.0, 1.0, 0.6)
			for dz in [7.6, 10.4]: q = P.call(7.0, dz); M.d.boite_r("bois", Vector3(q.x, y, q.y), Vector3(0.5, 0.5, 0.5), 0); M.d.fut("lampe_chaude" if (i * 5 + int(s > 0)) % 4 else "gris", Vector3(q.x, y + 0.62, q.y), 0.13, 0.09, 0.2, 12); M.d.poutre("alu_noir", Vector3(q.x, y + 0.5, q.y), Vector3(q.x, y + 0.64, q.y), 0.03, 0.03)
			if (i * 5 + int(s > 0)) % 4: q = P.call(6.6, 7.6); M.lampe(Vector3(q.x, y + 1.0, q.y), Color(1.0, 0.68, 0.38), 1.6, 6.5)
			q = P.call(0.7, 9.0); M.d.boite_r("bois", Vector3(q.x, y, q.y), Vector3(0.6, 0.72, 2.2), 0); a1.boite(q, Vector2(0.6, 2.2), 0, 0.75); M.d.boite_r("noir", Vector3(q.x - 0.2, y + 0.85, q.y), Vector3(0.05, 0.7, 1.2), 0, 7); q = P.call(1.5, 9.2); M.o("labo/chaise_bureau", q.x, q.y, M.al(0, 6), 1.0, 0.0)
			q = P.call(1.4, 13.6); M.o("aero/fauteuil", q.x, q.y, PI / 4 if s < 0 else PI * 0.75); q = P.call(0.5, 6.0); M.o("ph/painted_wooden_cabinet", q.x, q.y, PI / 2)
			q = P.call(4.0, 12.6); if M.alea.randf() < 0.7: M.o(M.choix(["aero/valise_rouge", "rue/valise", "aero/valises_bleues"]), q.x, q.y, M.al(0, 6), 1.0, 0.0); if i % 3 == 0: M.fouiller(q.x, q.y, "valise", 0.4)
			if i % 4 == 1: q = P.call(1.5, 9.0); M.fouiller(q.x, q.y, "chambre", 0.8)
			M.d.teinte = Color("#7d6a58"); M.d.boite_r("drap", Vector3(x0 + 7.38, y + 1.5, zc + s * 9.0), Vector3(0.03, 0.8, 1.2), 0, 7); M.d.teinte = Color.WHITE
	for i in 14: M.neon(X0 + 6 + i * 12.6, h - 0.02, 170, 1.2, 0.3, i % 4 != 2, 2.4, 13, "lampe_chaude", 1.0 if i == 7 else 0.0)
	M.d.plan("moquette_rouge", X0, 168.9, 282, 171.1, y + 0.008)
	M.repere("couloir_hotel", 286, 170, PI / 2, null, a1)

func _terrasse() -> void:
	M.n = a2; var y := Y2
	for e in [[X0, Z0, X1, Z0], [X0, Z1, X1, Z1], [X0, Z0, X0, Z1], [X1, Z0, X1, Z1]]: M.garde_corps(e[0], e[1], e[2], e[3], y, 1.15)
	# le potager : bacs de bois, terre, légumes, arrosoirs
	for i in 6:
		for j in 2:
			var x := 212 + i * 6.0; var z := 158 + j * 6.0
			M.d.boite("bois", x - 2.2, y, z - 1.0, x + 2.2, y + 0.55, z + 1.0); M.d.teinte = Color("#4a3a2c"); M.d.boite("gravier", x - 2.1, y + 0.5, z - 0.9, x + 2.1, y + 0.57, z + 0.9); M.d.teinte = Color.WHITE; a2.mur(x - 2.2, z - 1.0, x + 2.2, z + 1.0, 0.6)
			for k in 10: M.o(["jardin/touffe_verte", "nature/fougere", "ph/shrub_01", "nature/buisson"][(i + j) % 4], x - 1.9 + (k % 5) * 0.95, z - 0.4 + (k / 5) * 0.8, M.al(0, 6), 1.0 if (i + j) % 4 == 0 else (0.35 if (i + j) % 4 != 1 else 0.5), 0.0, y + 0.54)
	M.o("ph/watering_can_metal_01", 209, 160, 1.0); M.o("ph/plastic_bottle_gallon", 209.4, 161, 0)
	for i in 5: M.d.fut("bleu", Vector3(250 + (i % 3) * 1.6, y, 158 + (i / 3) * 1.6), 0.62, 0.62, 1.5, 18); a2.mur(249.4 + (i % 3) * 1.6, 157.4 + (i / 3) * 1.6, 250.6 + (i % 3) * 1.6, 158.6 + (i / 3) * 1.6, 1.5)
	# le poste de guet, face au Satellite
	for i in 9: M.o("rue/sac_sable", X0 + 2.0, 164 + i * 1.3, PI / 2 + M.al(-0.1, 0.1))
	M.o("ph/flood_lights", X0 + 4, 162, -PI / 2); M.lampe(Vector3(X0 + 3, y + 2.4, 162), Color(1.0, 0.86, 0.62), 5.0, 24.0); M.o("camp/tente3", X0 + 14, 180, 0.3); M.o("ph/plastic_monobloc_chair_01", X0 + 7, 170, -PI / 2); M.o("ph/plastic_monobloc_chair_01", X0 + 7, 172, -PI / 2 + 0.4); M.fouiller(X0 + 5.6, 175, "munitions", 0.4); M.o("ph/ammo_box", X0 + 5.6, 175, 0.4)
	# le brasero, les bancs, les guirlandes
	M.o("ph/barrel_stove", 176, 170, 0); M.feux.append([Vector3(176, y + 0.9, 170), 0.7])
	for i in 6: var a := TAU * i / 6; M.o("aero/banc3" if i % 2 else "ph/plastic_monobloc_chair_01", 176 + cos(a) * 3.2, 170 + sin(a) * 3.2, -a - PI / 2)
	for k in 3:
		var p := Vector3(160 + k * 14, y + 2.9, Z0 + 1); var q := Vector3(164 + k * 14, y + 2.9, Z1 - 1); M.d.poutre("alu_noir", Vector3(p.x, y, p.z), p, 0.07, 0.07); M.d.poutre("alu_noir", Vector3(q.x, y, q.z), q, 0.07, 0.07)
		for i in 24: var t := i / 24.0; var w := p.lerp(q, t) - Vector3(0, sin(t * PI) * 0.5, 0); var w2 := p.lerp(q, t + 1 / 24.0) - Vector3(0, sin((t + 1 / 24.0) * PI) * 0.5, 0); M.d.poutre("noir", w, w2, 0.015, 0.015); M.d.fut("lampe_chaude", w - Vector3(0, 0.12, 0), 0.04, 0.05, 0.1, 6); if i % 8 == 4: M.lampe(w - Vector3(0, 0.3, 0), Color(1.0, 0.72, 0.42), 1.3, 7.5)
	for i in 8:                                                   # panneaux solaires, linge, tentes
		for j in 2: M.d.boite_r("bleu", Vector3(212 + i * 5.2, y + 0.7, 176 + j * 5.0), Vector3(4.4, 0.06, 2.4), 0, 7, 0.45); M.d.poutre("alu", Vector3(212 + i * 5.2, y, 177 + j * 5.0), Vector3(212 + i * 5.2, y + 0.4, 177 + j * 5.0), 0.08, 0.08); a2.mur(210 + i * 5.2, 175 + j * 5.0, 214 + i * 5.2, 177.4 + j * 5.0, 1.0)
	for i in 3: M.o("camp/tente3", X0 + 26 + i * 8, 183, M.al(-0.3, 0.3)); M.o("aero/valise_rouge" if i else "rue/valise", X0 + 26 + i * 8 + 3.6, 182, M.al(0, 6)); M.lampe(Vector3(X0 + 26 + i * 8, y + 1.0, 180.4), Color(1.0, 0.75, 0.45), 1.2, 5.0); M.d.fut("lampe_chaude", Vector3(X0 + 28 + i * 8, y, 180.2), 0.08, 0.08, 0.24, 8)
	for i in 9: M.d.teinte = Color(M.choix(["#c9d2d6", "#b86a52", "#6f8596", "#d8cfae"])); M.d.boite("drap", X0 + 24 + i * 2.2, y + 0.9, 157, X0 + 25.4 + i * 2.2, y + 2.1, 157.03, 7)
	M.d.teinte = Color.WHITE; M.d.poutre("noir", Vector3(X0 + 23, y + 2.1, 157.015), Vector3(X0 + 44, y + 2.1, 157.015), 0.015, 0.015)
	for x in [X0 + 23, X0 + 44]: M.d.poutre("alu_noir", Vector3(x, y, 157), Vector3(x, y + 2.2, 157), 0.06, 0.06)
	# l'édicule de l'escalier, la climatisation, l'antenne
	M.b.boite("panneau", V2[0] - 0.5, y + 2.6, V2[1] - 0.6, V2[2] + 0.5, y + 2.9, V2[3] + 1.4, 7)
	for x in [V2[0] - 0.3, V2[2] + 0.3]: M.b.boite("panneau", x - 0.1, y, V2[1] - 0.4, x + 0.1, y + 2.6, V2[3] + 1.2); a2.mur(x - 0.1, V2[1] - 0.4, x + 0.1, V2[3] + 1.2, 40)
	M.b.boite("panneau", V2[0] - 0.3, y, V2[3] + 1.1, V2[2] + 0.3, y + 2.6, V2[3] + 1.3); M.lampe(Vector3(284, y + 2.2, 153), Color(1.0, 0.8, 0.5), 1.6, 8)
	for i in 5: M.d.boite_r("gris", Vector3(262 + i * 3.0, y, 182), Vector3(2.0, 1.4, 1.4), 0); a2.mur(261 + i * 3.0, 181.3, 263 + i * 3.0, 182.7, 1.4)
	for e in range(8): M.d.poutre("rouge" if e % 2 else "blanc", Vector3(296, y + e * 1.6, 184), Vector3(296, y + e * 1.6 + 1.6, 184), 0.16, 0.16)
	M.d.fut("lampe_rouge", Vector3(296, y + 12.8, 184), 0.14, 0.14, 0.24, 8); M.lampe(Vector3(296, y + 12.9, 184), Color(1, 0.2, 0.1), 3.0, 20)
	M.repere("terrasse", 168, 164, PI / 2, null, a2)

func _porteurs() -> void:
	# huit gros piliers traversent le hall du Terminal 2, et l'ascenseur panoramique
	var n := M.dehors
	for x in [128.0, 184.0, 240.0, 294.0]:
		for z in [155.6, 184.4]: M.b.fut("beton", Vector3(x, AeroMonde.NIV, z), 1.1, 1.1, Y0 - AeroMonde.NIV - 0.5, 20, false); n.mur(x - 0.9, z - 0.9, x + 0.9, z + 0.9, 40)
	for e in [[-1.4, -1.4], [1.4, -1.4], [-1.4, 1.4], [1.4, 1.4]]: M.b.poutre("alu", Vector3(140 + e[0], AeroMonde.NIV, 161 + e[1]), Vector3(140 + e[0], Y0, 161 + e[1]), 0.16, 0.16)
	for k in 6:
		var y := AeroMonde.NIV + 3 + k * 3.1
		for e in [[-1.4, -1.4, 1.4, -1.4], [1.4, -1.4, 1.4, 1.4], [1.4, 1.4, -1.4, 1.4], [-1.4, 1.4, -1.4, -1.4]]: M.b.poutre("alu", Vector3(140 + e[0], y, 161 + e[1]), Vector3(140 + e[2], y, 161 + e[3]), 0.1, 0.1); M.b.quad("verre", Vector3(140 + e[0], minf(y + 3.1, Y0 - 1), 161 + e[1]), Vector3(140 + e[2], minf(y + 3.1, Y0 - 1), 161 + e[3]), Vector3(140 + e[2], y, 161 + e[3]), Vector3(140 + e[0], y, 161 + e[1]))
	M.n = n; M.panneau("HÔTEL LE ZÉNITH  ↑", Vector3(143.2, AeroMonde.NIV + 4.4, 161), PI / 2, 5.0, 0.9, "noir", Color("#e2b765"), 0.0, false, true); M.repere("ascenseur_hotel", 146, 161, PI / 2)
	# leur avertissement, peint sur des draps
	M.d.boite_r("drap", Vector3(150, AeroMonde.NIV + 1.0, 152.6), Vector3(4.4, 1.5, 0.03), 0.1, 7); M.texte("VIVANTS :\nMONTEZ SANS BRUIT", Vector3(150, AeroMonde.NIV + 1.75, 152.64), 0.1, 0.42, Color("#7e2318"))
	for i in 7: M.o("camp/barriere", 146.5 + i * 1.9, 166.6 + (i % 2) * 0.5, M.al(-0.2, 0.2)); M.o("aero/chaises", 150 + i * 3, 168.4, M.al(0, 6))
