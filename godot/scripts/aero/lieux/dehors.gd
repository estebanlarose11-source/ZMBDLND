extends RefCounted
## Tout ce qui entoure les terminaux : le crash, la tour de contrôle, les hangars, le fret, le carburant, les pompiers, les bureaux.

var M: AeroMonde
var n: AeroNiveau

func batir(m: AeroMonde) -> void:
	M = m; n = M.dehors; M.n = n
	_crash(); _tour(); _hangars(); _fret(); _carburant(); _pompiers(); _navette(); _bureaux()

func _s() -> Object: return M.get_meta("sol_l")
func _p() -> Object: return M.get_meta("peintre")

## Un grand bâtiment d'acier : murs doubles, portiques, toit, grande ouverture ; toit = hauteur aux bords et au faîte.
func halle(x0: float, z0: float, x1: float, z1: float, h: float, f: float, ouv: Array, cote: String, mat := "tole", zone := "hangar", petites: Array = []) -> void:
	var g := []; for o in ouv: g.append(o)
	M.cloison(x0, z0, x1, z0, 0, h, g if cote == "n" else petites, mat, 0.3); M.cloison(x0, z1, x1, z1, 0, h, g if cote == "s" else petites, mat, 0.3)
	M.mur(x0, z0, x0, z1, 0, h, mat, 0.3); M.mur(x1, z0, x1, z1, 0, h, mat, 0.3)
	n.zone_rect(x0, z0, x1, z1, zone, h)
	M.d.plan("beton_sale", x0, z0, x1, z1, 0.025)
	var mx := (x0 + x1) / 2; var k := maxi(3, roundi((z1 - z0) / 9.0))
	for i in k:
		var a := lerpf(z0, z1, i / float(k)); var c := lerpf(z0, z1, (i + 1) / float(k))
		for q in [[x0 - 0.6, h, mx, f], [mx, f, x1 + 0.6, h]]:
			for j in 3:
				var xa := lerpf(q[0], q[2], j / 3.0); var xb := lerpf(q[0], q[2], (j + 1) / 3.0); var ya := lerpf(q[1], q[3], j / 3.0); var yb := lerpf(q[1], q[3], (j + 1) / 3.0)
				if i % 3 == 1 and j == 1: M.b.quad("verre_sale", Vector3(xa, ya, a), Vector3(xb, yb, a), Vector3(xb, yb, c), Vector3(xa, ya, c)); continue
				M.b.quad("tole", Vector3(xa, ya + 0.25, a), Vector3(xb, yb + 0.25, a), Vector3(xb, yb + 0.25, c), Vector3(xa, ya + 0.25, c)); M.b.quad("tole", Vector3(xa, ya, c), Vector3(xb, yb, c), Vector3(xb, yb, a), Vector3(xa, ya, a))
	for zz in [z0, z1]:                                           # pignons
		for e in [1.0, -1.0]: var p := [Vector3(mx, f, zz), Vector3(x1, h, zz), Vector3(x0, h, zz)]; M.b.quad(mat, p[2 if e > 0 else 1], p[0], p[1 if e > 0 else 2], (p[1] + p[2]) / 2) 
	for i in k + 1:
		var zz := lerpf(z0 + 0.4, z1 - 0.4, i / float(k))
		for q in [[x0 + 0.4, 0.0, x0 + 0.4, h], [x1 - 0.4, 0.0, x1 - 0.4, h]]: M.b.poutre("jaune" if i % 9 == 8 else "acier", Vector3(q[0], q[1], zz), Vector3(q[2], q[3], zz), 0.4, 0.5)
		M.b.poutre("acier", Vector3(x0, h - 0.4, zz), Vector3(mx, f - 0.4, zz), 0.3, 0.5); M.b.poutre("acier", Vector3(mx, f - 0.4, zz), Vector3(x1, h - 0.4, zz), 0.3, 0.5); M.b.poutre("acier", Vector3(x0, h - 1.6, zz), Vector3(x1, h - 1.6, zz), 0.18, 0.25)
		for j in 10: M.b.poutre("acier", Vector3(lerpf(x0, x1, j / 10.0), h - 1.6, zz), Vector3(lerpf(x0, x1, (j + 0.5) / 10.0), lerpf(h, f, 1.0 - absf((j + 0.5) / 5.0 - 1.0)) - 0.5, zz), 0.1, 0.1)

# ------------------------------------------------------------------ le crash
func _crash() -> void:
	var c := Vector2(-585, -690)
	# la traînée : terre arrachée, puis l'épave
	for i in 64:                                              # le sillon : la terre rejetée des deux côtés
		var t := i / 63.0; var e := -1.0 if i % 2 else 1.0; var p := c + Vector2(-64 + t * 58, -16 + t * 14) + Vector2(-0.24, 0.97) * e * M.al(1.0, 2.4)
		M.d.teinte = Color("#d8c4ae").lerp(Color("#8a7a6c"), t); M.d.motte("terre", Vector3(p.x, 0, p.y), M.al(0.9, 1.9), M.al(0.5, 0.9), M.al(0.16, 0.46), 0.24 + M.al(-0.4, 0.4), M.al)
	for i in 16:                                              # le fond du sillon, presque plat
		var t := i / 15.0; var p := c + Vector2(-64 + t * 60, -16 + t * 14.5)
		M.d.teinte = Color("#a8947f").lerp(Color("#5c524a"), t); M.d.motte("terre", Vector3(p.x, 0, p.y), M.al(2.8, 3.8), M.al(1.0, 1.5), 0.07, 0.24, M.al)
	for i in 22:                                              # autour de l'épave : terre noircie
		var a := TAU * i / 22.0 + M.al(-0.2, 0.2); var r := M.al(3.4, 8.0)
		M.d.teinte = Color("#6a5c50").lerp(Color("#2c2724"), M.al(0, 1)); M.d.motte("terre", Vector3(c.x + cos(a) * r, 0, c.y + sin(a) * r * 0.8), M.al(0.7, 1.7), M.al(0.5, 1.1), M.al(0.08, 0.34), a, M.al)
	M.d.teinte = Color("#4a413a"); M.d.motte("terre", Vector3(c.x, 0, c.y), 6.4, 4.4, 0.09, 0.3, M.al)
	M.d.teinte = Color.WHITE
	M.o("camp/helico", c.x, c.y, 1.25, 1.0, 2.2, -0.35, 0.1, 0.34)
	M.o("camp/helico_queue", c.x - 13, c.y - 6, 0.5, 1.0, 1.0, 0.0, 0.0, 0.5); M.o("camp/helico_rotor", c.x + 9, c.y + 5, 0.3, 1.0, 0.0, 0.25, 0.15, 0.1); M.o("camp/helico_porte", c.x + 4.6, c.y - 4.4, 1.0, 1.0, 0.0, 0.1, 1.4, 0.0)
	for i in 14: M.o(["camp/caisses", "ph/metal_jerrycan", "ph/old_military_crate", "ph/medical_box", "rue/valise", "ph/metal_jerrycan", "ph/medical_box"][i % 7], c.x + M.al(-18, 14), c.y + M.al(-12, 12), M.al(0, 6), M.al(0.5, 1.0), 0.0)
	for i in 10: var p := c + Vector2(M.al(-16, 12), M.al(-9, 9)); M.d.boite_r("noir" if i % 2 else "acier", Vector3(p.x, 0.05, p.y), Vector3(M.al(0.4, 1.6), 0.04, M.al(0.3, 0.9)), M.al(0, 6), 7, M.al(-0.6, 0.6))
	M.feux.append([Vector3(c.x - 3.0, 0.5, c.y - 1.4), 2.6]); M.feux.append([Vector3(c.x - 13.4, 0.3, c.y - 6.4), 1.5]); M.feux.append([Vector3(c.x + 7, 0.1, c.y + 7), 0.9])
	M.mort("soldat", c.x + 5.4, c.y + 2.6, 0.7); M.mort("costume", c.x - 7.0, c.y + 4.0, 2.2); M.mort("femme", c.x + 1.0, c.y + 6.4, 4.0)
	M.repere("crash", c.x + 9, c.y + 3.0, -PI * 0.42); M.repere("elise", c.x + 7.0, c.y + 5.4, 0.0); M.repere("pilote", c.x + 4.0, c.y + 3.6, 0.0)
	M.fouiller(c.x + 7.4, c.y - 2.0, "medic", 0.4); M.fouiller(c.x - 5, c.y + 6.0, "munitions", 0.3)
	M.o("butin/trousse", c.x + 7.4, c.y - 2.0, 0.4, 1.0, 0.0)
	for i in 5: M.infecte(c.x + M.al(30, 60) * (1 if i % 2 else -1), c.y + M.al(20, 60), "crash")

# ------------------------------------------------------------------ la tour de contrôle
func _tour() -> void:
	var c := Vector2(-110, 0)
	M.percer("aero/tour", func(q: Vector3) -> bool: return (q.y > 70.9 and q.y < 75.6 and Vector2(q.x, q.z).length() < 9.4) or (q.y < 6.0))
	M.o("aero/tour", c.x, c.y, 0.0, 1.0, 0.0)
	# le socle : un hall de 62 × 44 m autour du fût
	var x0 := c.x - 31.0; var x1 := c.x + 31.0; var z0 := -22.0; var z1 := 22.0; var h := 5.0
	M.vitrage(x0, z1, x1, z1, 0, h, 3.4, [[31.0, 4.5]], 0.12, 0.0, "verre", 5.0); M.vitrage(x0, z0, x1, z0, 0, h, 3.4, [], 0.05, 0.0, "verre", 5.0)
	M.mur(x0, z0, x0, z1, 0, h, "panneau", 0.3); M.cloison(x1, z0, x1, z1, 0, h, [[0.0, 3.0, 2.8]], "panneau", 0.3)
	M.d.plan("terrazzo", x0, z0, x1, z1, 0.02); M.b.plan("panneau", x0, z0, x1, z1, h, true); M.b.boite("panneau", x0 - 1.5, h + 0.02, z0 - 1.5, x1 + 1.5, h + 1.6, z1 + 1.5, 7); M.b.boite("panneau", x0 + 10, h + 1.6, z0 + 6, x1 - 10, h + 8.6, z1 - 6, 5)
	n.zone_rect(x0, z0, x1, z1, "tour", h)
	M.texte("TOUR DE CONTRÔLE", Vector3(c.x, h + 0.8, z1 + 1.56), 0, 1.1, Color("#20282d"))
	var N := 20
	for i in N:                                                  # le fût, ouvert au sud sur l'ascenseur
		var a := TAU * i / N; var b := TAU * (i + 1) / N
		var am := (a + b) / 2
		if absf(wrapf(am - PI / 2, -PI, PI)) < 0.32: continue
		var p := c + Vector2(cos(a), sin(a)) * 5.6; var q := c + Vector2(cos(b), sin(b)) * 5.6
		M.b.quad("beton", Vector3(q.x, h, q.y), Vector3(p.x, h, p.y), Vector3(p.x, 0, p.y), Vector3(q.x, 0, q.y)); M.b.quad("beton", Vector3(p.x, h, p.y), Vector3(q.x, h, q.y), Vector3(q.x, 0, q.y), Vector3(p.x, 0, p.y)); n.mur_biais(p, q, 0.35, 40)
	var vg := M.niveau("vigie", int(c.x) - 14, -14, int(c.x) + 14, 14, 70.5)
	M.ascenseur("tour", c.x, 3.2 - 6.0, n, 0.0, vg, 70.5, 0.0, "VIGIE")
	M.o("aero/accueil", c.x + 12, 10, PI, 1.0, 1.0); M.o("aero/canape", c.x - 16, 14, PI); M.o("aero/canape", c.x - 20, 14, PI); M.o("aero/fauteuil", c.x - 24, 11, PI / 2); M.o("aero/palmier", c.x - 28, 18, 0); M.o("aero/palmier", c.x + 28, 18, 0); M.fouiller(c.x + 14, 8, "bureau", 1.0)
	for i in 6: M.neon(c.x - 25 + i * 10, h - 0.03, 14 if i % 2 else -14, 3.0, 0.4, i != 3, 2.0, 14, "lampe", 1.0 if i == 1 else 0.0)
	for i in 5: M.o("bureau/vestiaire" if i < 3 else "bureau/classeur", x0 + 2 + i * 2.4, z0 + 1.2, 0); M.infecte(c.x + M.al(-28, 28), M.al(10, 20) * (1 if i % 2 else -1), "tour")
	M.repere("tour_bas", c.x, 18, PI); M.repere("tour_entree", c.x + 4, 40, PI)
	# la vigie : parquet technique, pupitres face aux vitres, radar, la radio
	M.n = vg; var y := 70.5
	vg.zone_rect(c.x - 14, -14, c.x + 14, 14, "vigie", y + 4.6)
	var R := 7.5
	for i in 24:
		var a := TAU * i / 24; var b := TAU * (i + 1) / 24; var am := (a + b) / 2
		var p := c + Vector2(cos(a), sin(a)) * R; var q := c + Vector2(cos(b), sin(b)) * R; var P := Vector3(p.x, y, p.y); var Q := Vector3(q.x, y, q.y); var O := Vector3(c.x, y, c.y)
		M.d.quad("moquette", O, P, Q, O + (P - O) * 0.001 + (Q - O) * 0.001); M.d.teinte = Color("#6d7278"); M.d.quad("plafond", O + Vector3(0, 4.4, 0), Q + Vector3(0, 4.4, 0), P + Vector3(0, 4.4, 0), O + Vector3(0, 4.4, 0) + (P - O) * 0.001 + (Q - O) * 0.001); M.d.teinte = Color.WHITE
		M.d.quad("panneau", Q + Vector3(0, 0.9, 0), P + Vector3(0, 0.9, 0), P, Q); M.d.quad("alu_noir", Q + Vector3(0, 4.4, 0), P + Vector3(0, 4.4, 0), P + Vector3(0, 3.6, 0), Q + Vector3(0, 3.6, 0)); M.d.poutre("alu_noir", P + Vector3(0, 0.9, 0), P + Vector3(0, 3.6, 0), 0.1, 0.1)
		if M.alea.randf() < 0.85: M.d.quad("verre", Q + Vector3(0, 3.6, 0), P + Vector3(0, 3.6, 0), P + Vector3(0, 0.9, 0), Q + Vector3(0, 0.9, 0))
		vg.mur_biais(p, q, 0.3, 40.0)
		if i % 2 == 0 and absf(wrapf(am + PI / 2, -PI, PI)) > 0.5:
			var t := c + Vector2(cos(am), sin(am)) * 6.1; var ry := -am + PI / 2 + PI      # le pupitre, écrans vers le centre
			M.o("aero/console" if i % 4 == 0 else "ph/metal_office_desk", t.x, t.y, ry, 1.0, 1.0); 
			if i % 4: M.o("labo/ordinateur", t.x, t.y, ry, 0.9, 0.0, y + 0.78)
			var s := c + Vector2(cos(am), sin(am)) * 4.7; M.o("labo/chaise_bureau", s.x, s.y, ry + M.al(-0.6, 0.6), 1.0, 0.0)
			M.d.boite_r("lampe_verte" if i % 8 == 0 else "lampe_bleue", Vector3(t.x, y + 1.25, t.y) - Vector3(cos(am), 0, sin(am)) * 0.1, Vector3(0.6, 0.36, 0.02), ry, 7); M.lampe(Vector3(s.x, y + 1.5, s.y), Color(0.45, 0.9, 0.7) if i % 8 == 0 else Color(0.5, 0.75, 1.0), 0.32, 3.2)
	M.lampe(Vector3(c.x, y + 2.9, 1.5), Color(1.0, 0.7, 0.45), 0.6, 8.0); M.d.boite("lampe_chaude", c.x - 0.6, y + 4.3, 1.4, c.x + 0.6, y + 4.36, 1.6, 7)
	M.o("ph/vintage_radio_transceiver", c.x + 2.6, 5.2, PI, 1.4, 0.0, y + 0.8); M.mort("costume", c.x + 3.0, 1.6); M.repere("vigie", c.x, 2.0, -PI / 2); M.repere("radio_tour", c.x + 2.6, 4.2, 0.0); M.fouiller(c.x - 4.2, 3.4, "bureau", 0.9)
	M.n = n
	_s().mat_lumiere(-60, 36, 10, true); _s().mat_lumiere(-160, 36, 10, false)

# ------------------------------------------------------------------ les hangars
func _hangars() -> void:
	for i in 3:
		var x := [735.0, 870.0, 1005.0][i] as float; var x0 := x - 55; var x1 := x + 55; var z0 := -501.0; var z1 := -409.0; var h := 22.0
		halle(x0, z0, x1, z1, h, 30.0, [[x, 64.0, 16.0]], "s", "tole" if i != 1 else "tole_bleue", "hangar%d" % (i + 1), [[x0 + 8, 1.4, 2.3]])
		M.texte("HANGAR %d" % (i + 1), Vector3(x, 19.0, z1 + 0.3), 0, 3.4, Color("#26343d"))
		for e in [-1.0, 1.0]:                                     # vantaux coulissés
			for k in 3: M.b.boite_r("tole_bleue" if i != 1 else "tole", Vector3(x + e * (37 + k * 6), 0, z1 + 0.7 + k * 0.4), Vector3(10.5, 16, 0.25), 0, 5)
		for k in 8: var on: bool = (k + i) % 3 != 1; M.d.fut("gris", Vector3(x0 + 14 + (k % 4) * 27, h - 3.2, z0 + 22 + (k / 4) * 46), 0.5, 0.2, 0.6, 12); M.d.fut("lampe" if on else "lampe_eteinte", Vector3(x0 + 14 + (k % 4) * 27, h - 3.25, z0 + 22 + (k / 4) * 46), 0.46, 0.46, 0.05, 12); if on: M.lampe(Vector3(x0 + 14 + (k % 4) * 27, h - 3.8, z0 + 22 + (k / 4) * 46), Color(1.0, 0.86, 0.66), 5.0, 30.0, true, 1.0 if k == 5 else 0.0)
		# le mur du fond : ateliers, étagères, armoires, outils
		for k in 12:
			var xx := x0 + 14 + k * 7.4; M.o(["magasin/gondole", "ph/steel_frame_shelves_01", "ph/metal_tool_chest", "ph/worn_metal_rack", "bureau/armoire_tiroirs", "ph/tool_cart"][k % 6], xx, z0 + 1.6, 0.0)
			if k % 3 == 0: M.fouiller(xx, z0 + 3.0, "outils", 1.0)
		for k in 22:
			var xx := M.al(x0 + 3, x0 + 14) if k % 2 else M.al(x1 - 14, x1 - 3); M.o(M.choix(["ph/Barrel_01", "ph/barrel_03", "camp/caisses", "rue/palette", "ph/wooden_crate_01", "ph/industrial_pastic_container", "ph/portable_generator", "ph/old_tyre", "ph/hand_truck", "ph/ladder_sectioned_01", "ph/flood_lights", "ph/small_lpg_tank"]), xx, M.al(z0 + 6, z1 - 8), M.al(0, 6))
		M.o("aero/tracteur", x1 - 18, z1 - 12, 0.6); M.o("aero/escalier_avion", x0 + 20, z1 - 20, 0.4)
		_p().ligne(Vector2(x, z0 + 14), Vector2(x, z1 + 30), 0.3, Color("#d6a419"), 0, 0, 0.04)
		for k in 6: M.infecte(M.al(x0 + 8, x1 - 8), M.al(z0 + 8, z1 - 8), "hangar%d" % (i + 1))
		M.mort("ouvrier", x + 20, z0 + 30); M.repere("hangar%d" % (i + 1), x, z1 - 6, PI)
		# un échafaudage autour de l'avion en réparation
	M.avion("jet", 735, -455, PI / 2, 1.0, -1, 0.3); M.avion("avion", 870, -452, 0.0, 1.0, -1, 0.25); M.avion("petit", 1005, -446, 0.0, 1.0, -1, 0.1)
	for e in [-1.0, 1.0]:
		for k in 4:
			var x = 870 + e * 5.4; var z := -462 + k * 5.0
			for yy in [2.4, 4.8]: M.d.boite("bois", x - 1.0, yy, z - 2.5, x + 1.0, yy + 0.08, z + 2.5, 7)
			for q in [-1.0, 1.0]: for w in [-2.4, 2.4]: M.d.poutre("alu", Vector3(x + q, 0, z + w), Vector3(x + q, 6.2, z + w), 0.06, 0.06)
			M.d.poutre("alu", Vector3(x - 1, 0, z - 2.4), Vector3(x + 1, 2.4, z - 2.4), 0.05, 0.05)
	M.repere("petit_avion", 1005, -438, PI); M.o("aero/citerne", 1028, -430, PI); M.o("ph/tool_cart", 1009.5, -442, 0.5); M.o("ph/metal_tool_chest", 1000, -443, 1.2); M.o("ph/flood_lights", 1012, -436, PI + 0.6); M.lampe(Vector3(1007, 7, -434), Color(1.0, 0.85, 0.6), 2.0, 18.0)

# ------------------------------------------------------------------ le fret
func _fret() -> void:
	for i in 2:
		var x := [-1050.0, -880.0][i] as float; var x0 := x - 75; var x1 := x + 75; var z0 := -467.0; var z1 := -393.0; var pt := []
		for k in 6: pt.append([x0 + 15 + k * 24, 6.0, 5.0])
		halle(x0, z0, x1, z1, 13.0, 17.0, pt, "s", "tole", "fret%d" % (i + 1), [[x, 8.0, 6.0]])
		M.texte("FRET %s" % ["A", "B"][i], Vector3(x, 10.5, z1 + 0.3), 0, 2.4, Color("#26343d"))
		for k in 6: M.d.boite("rideau_fer", x0 + 12 + k * 24, 5.0 - [0.0, 3.6, 0.3, 4.9, 0.0, 1.5][k], z1 - 0.3, x0 + 18 + k * 24, 5.2, z1 - 0.2, 7)
		# grands rayonnages chargés
		for r in 4:
			var z := z0 + 12 + r * 14.0
			for s in 2:
				var a := x0 + 8 + s * 72.0; var L := 58.0; n.mur(a, z - 0.7, a + L, z + 0.7, 40)
				for q in 80: if M.alea.randf() >= 0.3: M.choix([0, 1, 2, 3, 4]); for w in 3: M.al(0, 1)      # (le même tirage qu'avant : rien d'autre ne bouge)
				_rayonnage(a, z, L)
		for k in 10: M.neon(x0 + 12 + (k % 5) * 31, 11.0, z0 + 20 + (k / 5) * 28, 3.0, 0.4, k % 3 != 1, 3.4, 22, "lampe", 1.0 if k == 6 else 0.0)
		for k in 16: M.o(M.choix(["rue/palette", "camp/caisses", "ph/wooden_crate_02", "rue/cartons", "ph/hand_truck", "aero/chariot_bagages"]), M.al(x0 + 4, x1 - 4), M.al(z1 - 9, z1 - 4), M.al(0, 6)); 
		for k in 8: M.infecte(M.al(x0 + 5, x1 - 5), M.al(z1 - 9, z1 - 3) if k % 2 else M.al(-450, -410), "fret%d" % (i + 1))
		M.fouiller(x0 + 20, z1 - 8, "munitions" if i else "outils", 0.8); M.fouiller(x1 - 20, z1 - 8, "outils", 0.8); M.mort("ouvrier", x + 10, z1 - 6); M.repere("fret%d" % (i + 1), x + 12, z1 - 4, PI)
	# la cour : conteneurs empilés
	for i in 34:
		var x := -1130.0 + (i % 17) * 20.0; var z := -372.0 + (i / 17) * 9.0
		if M.alea.randf() < 0.35: continue
		for k in M.alea.randi_range(1, 3): conteneur(x + M.al(-0.4, 0.4), z, k * 2.6, M.al(-0.03, 0.03), M.choix(["#8c3a2c", "#2f5570", "#4f6b52", "#a8a39a", "#b0803a", "#3b3f45"]))
	M.avion("cargo", -1040, -545, 0.0, 1.0, -1, 0.7); M.avion("cargo", -900, -545, 0.12, 1.0, -1, 0.4)

## Un rayonnage de fret : vrais racks de 4 m sur deux étages, chargés de caisses, de cartons et de palettes.
func _rayonnage(a: float, z: float, L: float) -> void:
	var R := RandomNumberGenerator.new(); R.seed = hash([roundi(a), roundi(z)]); var k := 1.4; var nb := int(L / 4.06)
	for q in nb:
		var x := a + L * (q + 0.5) / nb
		for et in 2:
			if et == 1 and R.randf() < 0.15: continue
			var y := et * 2.076 * k; M.o("aero/rack", x, z, 0.0 if R.randf() < 0.5 else PI, k, 0.0, y)
			for e in 3:
				var h: float = y + [0.16, 0.95, 1.74][e] * k
				if e == 2 and et == 0: continue
				if R.randf() < 0.22: continue
				match R.randi() % 5:
					0: M.o("ph/wooden_crate_02", x - 0.9, z, R.randf_range(-0.1, 0.1), 0.9, 0.0, h); M.o("aero/carton_grand", x + 0.6, z, R.randf_range(-0.2, 0.2), 1.6, 0.0, h)
					1: for j in 3: M.o("aero/carton_grand", x - 1.25 + j * 1.2, z + R.randf_range(-0.1, 0.1), R.randf_range(-0.15, 0.15), R.randf_range(1.4, 1.8), 0.0, h)
					2: M.o("rue/cartons", x - 0.7, z, R.randf_range(-0.2, 0.2), 0.85, 0.0, h); M.o("aero/carton_haut", x + 1.1, z, R.randf_range(-0.6, 0.6), 1.5, 0.0, h)
					3: for j in 4: M.o("ph/plastic_crate_02", x - 1.4 + j * 0.9, z, R.randf_range(-0.1, 0.1), 1.0, 0.0, h)
					4: M.o("ph/old_military_crate", x - 0.6, z, PI / 2.0 * (R.randi() % 2), 0.9, 0.0, h); M.o("aero/carton_grand", x + 1.0, z, R.randf_range(-0.3, 0.3), 1.4, 0.0, h)

func conteneur(x: float, z: float, y: float, ry: float, c: String) -> void:
	M.b.teinte = Color(c).lerp(Color.WHITE, 0.15); M.b.boite_r("tole", Vector3(x, y, z), Vector3(12.2, 2.6, 2.44), ry, 5); M.b.teinte = Color.WHITE
	if y == 0.0: n.boite(Vector2(x, z), Vector2(12.2, 2.44), ry, 40.0)
	var B := Basis(Vector3.UP, ry)
	for e in [-1.0, 1.0]: for q in [-1.0, 1.0]: M.d.poutre("alu_noir", Vector3(x, y, z) + B * Vector3(e * 6.05, 0, q * 1.2), Vector3(x, y + 2.6, z) + B * Vector3(e * 6.05, 0, q * 1.2), 0.14, 0.14)

# ------------------------------------------------------------------ carburant, pompiers, radar, bureaux, navette
func _carburant() -> void:
	for j in 2:
		for i in 5:
			var x := 900.0 + i * 48; var z := 405.0 + j * 56
			M.b.fut("panneau", Vector3(x, 0, z), 19, 19, 13.5, 40, false); M.b.fut("alu", Vector3(x, 13.5, z), 19, 0.4, 2.2, 40, false); M.b.fut("alu", Vector3(x, 13.3, z), 19.15, 19.15, 0.3, 40, false)
			for k in 14: var a := TAU * k / 14; n.mur(x + cos(a) * 15 - 4, z + sin(a) * 15 - 4, x + cos(a) * 15 + 4, z + sin(a) * 15 + 4, 13)
			for k in 24: var a := 0.4 + k * 0.09; M.d.boite_r("jaune", Vector3(x + cos(a) * 19.5, 0.5 + k * 0.55, z + sin(a) * 19.5), Vector3(1.0, 0.05, 0.4), -a, 7)
			M.texte("%02d" % (j * 5 + i + 1), Vector3(x, 9, z + 19.2 if j else z - 19.2), 0 if j else PI, 4.0, Color("#3a4347")); M.texte("KÉROSÈNE", Vector3(x, 6, z + 19.2 if j else z - 19.2), 0 if j else PI, 1.2, Color("#8f2a1e"))
	for z in [430.0, 436.0]: M.b.poutre("jaune", Vector3(870, 0.6, z), Vector3(1120, 0.6, z), 0.4, 0.4); n.mur(870, z - 0.3, 1120, z + 0.3, 0.9)
	for i in 6: M.o("aero/citerne", 900 + i * 17, 535, M.al(-0.05, 0.05)) if i != 3 else null
	_s().grillage(868, 372, 1125, 372, 2.6); _s().grillage(868, 372, 868, 520, 2.6); _s().grillage(1125, 372, 1125, 560, 2.6)
	M.repere("carburant", 935, 528, 0.0); M.fouiller(925, 531, "outils", 1.0)
	for i in 6: M.infecte(M.al(880, 1110), M.al(515, 550), "carburant")

func _pompiers() -> void:
	var x0 := 660.0; var x1 := 740.0; var pt := []
	for k in 6: pt.append([x0 + 7 + k * 13.2, 5.6, 5.2])
	halle(x0, 440, x1, 470, 8.0, 10.0, pt, "s", "brique", "pompiers", [[x0 + 5, 1.4, 2.3]])
	M.texte("SAPEURS-POMPIERS DE L'AÉROPORT", Vector3(700, 6.7, 470.3), 0, 1.0, Color("#f0ece0"))
	for k in 6: M.o("ville/pompiers", x0 + 7 + k * 13.2, 457, PI, 1.0) if k != 4 and k != 2 else null
	for k in 12: M.o(["bureau/vestiaire", "ph/korean_fire_extinguisher_01"][k % 2], x0 + 3 + k * 6, 441.4, 0); M.neon(x0 + 6 + k * 6.2, 7.4, 455, 2.0, 0.3, k % 3 == 0, 2.0, 12)
	M.b.boite("brique", 742, 0, 446, 750, 24, 454, 5); n.mur(742, 446, 750, 454, 40)
	M.fouiller(690, 443, "outils", 1.0); M.repere("pompiers", 700, 476, PI)
	for i in 4: M.infecte(M.al(665, 735), M.al(445, 480), "pompiers")
	M.o("aero/radar", 640, 540, 0.0); M.b.boite("beton", 628, 0, 552, 652, 5, 564, 5); n.mur(628, 552, 652, 564, 40)

func _navette() -> void:
	# le métro automatique : viaduc du Terminal 1 au Satellite, une rame arrêtée en plein ciel
	var a := Vector3(18, 10, -190); var b := Vector3(-362, 10, -46); var L := a.distance_to(b); var u := (b - a) / L; var w := Vector3(-u.z, 0, u.x)
	for i in 14:
		var p := a + u * L * i / 14; var q := a + u * L * (i + 1) / 14
		if i == 9: continue                                       # une travée est tombée
		M.b.poutre("beton", p, q, 4.6, 1.2)
		for e in [-1.0, 1.0]: M.b.poutre("beton", p + w * e * 2.4 + Vector3(0, 0.9, 0), q + w * e * 2.4 + Vector3(0, 0.9, 0), 0.25, 0.9); M.b.poutre("alu_noir", p + w * e * 0.9 + Vector3(0, 0.68, 0), q + w * e * 0.9 + Vector3(0, 0.68, 0), 0.2, 0.16)
		M.b.fut("beton", Vector3(p.x, 0, p.z), 1.1, 0.9, 9.4, 14, false); n.mur(p.x - 0.9, p.z - 0.9, p.x + 0.9, p.z + 0.9, 9)
	var p9 := a + u * L * 9 / 14; var q9 := a + u * L * 10 / 14; M.b.poutre("beton_casse", p9, Vector3(q9.x, 0.4, q9.z), 4.6, 1.2)
	for i in 5: var g := p9.lerp(q9, M.al(0.5, 1.1)); M.o("ville/gravats", g.x + M.al(-4, 4), g.z + M.al(-4, 4), M.al(0, 6), 1.3, 0.8)
	for k in 3:                                                  # la rame : trois voitures
		var c := a + u * (L * 0.36 + k * 13.0) + Vector3(0, 0.75, 0); var ry := atan2(u.x, u.z); var B := Basis(Vector3.UP, ry)
		M.b.boite_r("blanc", c, Vector3(2.9, 1.1, 12.2), ry, 7); M.b.boite_r("blanc", c + Vector3(0, 2.6, 0), Vector3(2.9, 0.6, 12.2), ry, 7); M.b.boite_r("rouge", c + Vector3(0, 0.75, 0), Vector3(2.94, 0.2, 12.22), ry)
		for e in [-1.0, 1.0]:
			for j in 6: var m := c + B * Vector3(e * 1.44, 1.1, -5.9 + j * 2.36); M.b.poutre("blanc", m, m + Vector3(0, 1.5, 0), 0.1, 0.24); if j < 5: M.b.quad("verre_sale", m + Vector3(0, 1.5, 0), m + Vector3(0, 1.5, 0) + B * Vector3(0, 0, 2.36), m + B * Vector3(0, 0, 2.36), m)
		if k == 1: M.lampe(c + Vector3(0, 2.3, 0), Color(0.9, 0.95, 1.0), 2.0, 9.0, false, 1.0)

func _bureaux() -> void:
	# la zone d'affaires : immeubles, rez-de-chaussée fermés par des rideaux de fer
	var B := [[720, -200, 60, 40, 34, "facade_a"], [800, -215, 50, 34, 26, "facade_b"], [880, -190, 64, 44, 42, "facade_c"], [975, -210, 56, 40, 30, "facade_d"], [1060, -180, 50, 50, 38, "facade_a"], [760, -145, 40, 24, 18, "facade_d"], [960, -142, 60, 22, 16, "facade_b"], [1140, 60, 40, 60, 30, "facade_c"]]
	for q in B:
		var x0: float = q[0] - q[2] / 2.0; var x1: float = q[0] + q[2] / 2.0; var z0: float = q[1] - q[3] / 2.0; var z1: float = q[1] + q[3] / 2.0
		M.b.boite("beton", x0, 0, z0, x1, 4.2, z1, 4); M.b.boite(q[5], x0, 4.2, z0, x1, q[4], z1, 4); M.b.boite("gravier", x0, q[4] - 0.1, z0, x1, q[4], z1, 1); n.mur(x0, z0, x1, z1, 40)
		for e in [[x0, z0, x1, z0], [x0, z1, x1, z1], [x0, z0, x0, z1], [x1, z0, x1, z1]]: M.b.poutre("beton", Vector3(e[0], q[4] + 0.4, e[1]), Vector3(e[2], q[4] + 0.4, e[3]), 0.4, 0.9)
		for k in int(q[2] / 7.0): var x := x0 + 4 + k * 7.0; M.d.boite("rideau_fer", x - 2.2, 0, z1 - 0.05, x + 2.2, 3.2, z1 + 0.08); M.d.boite("rideau_fer", x - 2.2, 0, z0 - 0.08, x + 2.2, 3.2, z0 + 0.05)
		for k in 5: M.d.boite_r("gris", Vector3(M.al(x0 + 3, x1 - 3), q[4], M.al(z0 + 3, z1 - 3)), Vector3(2.4, 1.6, 1.8), M.al(0, 3))
	for i in 24: M.o(M.choix(["ville/berline", "ville/citadine", "ville/suv", "ville/pickup", "ville/taxi", "ville/compacte"]), M.al(690, 1100), M.al(-172, -160) if i % 2 else M.al(-125, -112), PI / 2 + M.al(-0.4, 0.4))
	for i in 12: M.infecte(M.al(690, 1100), M.al(-172, -112), "bureaux")
	for i in 8: _s().mat_lumiere(700 + i * 54, -165, 9.0, i % 3 == 0)
