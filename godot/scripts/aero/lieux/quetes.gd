extends RefCounted
## Ce que les missions du chapitre 2 ajoutent au décor : l'abri de piste près de l'épave, les armoires du balisage, les haut-parleurs du
## hall, la ligne de départ du grand prix, le coin golf du toit. (Bâti en dernier : le tirage au sort des autres lieux ne change pas.)
var M: AeroMonde

func batir(m: AeroMonde) -> void:
	M = m; M.n = M.dehors
	_abri(); _balises(); _hall(); _prix(); _toit(); _reperes(); _fret(); _chenil()

## L'abri des agents de piste, à quarante mètres de l'épave : une lampe, un établi, une voiturette devant.
func _abri() -> void:
	var n := M.dehors; var x0 := -552.0; var x1 := -542.0; var z0 := -692.0; var z1 := -685.0; var h := 3.0
	M.d.plan("beton_sale", x0 - 1.5, z0 - 0.5, x1 + 0.5, z1 + 6.0, 0.03); n.zone_rect(x0, z0, x1, z1, "abri", h)
	M.cloison(x0, z1, x1, z1, 0, h, [[-548.5, 3.4, 2.5]], "tole_bleue", 0.16, "panneau"); M.mur(x0, z0, x1, z0, 0, h, "tole_bleue", 0.16, "panneau")
	for x in [x0, x1]: M.mur(x, z0, x, z1, 0, h, "tole_bleue", 0.16, "panneau")
	M.b.boite("tole", x0 - 0.5, h, z0 - 0.4, x1 + 0.5, h + 0.18, z1 + 1.6, 7); M.b.poutre("jaune", Vector3(x0 - 0.5, h - 0.08, z1 + 1.6), Vector3(x1 + 0.5, h - 0.08, z1 + 1.6), 0.14, 0.26)
	for x in [x0 - 0.2, x1 + 0.2]: M.d.poutre("jaune", Vector3(x, 0, z1 + 1.5), Vector3(x, h, z1 + 1.5), 0.1, 0.1); n.mur(x - 0.1, z1 + 1.4, x + 0.1, z1 + 1.6, 3.0)
	M.panneau("ABRI DE PISTE  ·  AGENTS DU TARMAC", Vector3(-547, h + 0.55, z1 + 1.55), 0, 7.0, 0.66, "jaune", Color("#17191a"), 0.0, true, true)
	M.o("ph/metal_office_desk", -545, z0 + 0.9, 0); M.o("ph/vintage_radio_transceiver", -545.4, z0 + 0.9, 0, 1.0, 0.0, 0.78); M.o("ph/metal_tool_chest", -550.8, z0 + 0.8, 0); M.o("bureau/vestiaire", -548.8, z0 + 0.5, 0); M.o("bureau/vestiaire", -547.8, z0 + 0.5, 0)
	M.o("ph/painted_wooden_bench", -542.7, -688, PI / 2); M.o("aero/futs_bleus", -551.0, z1 + 3.4, 0.2); M.o("aero/pile_palettes", -540.6, -684.2, 0.1); M.o("ph/korean_fire_extinguisher_01", -551.5, z1 - 0.7, 0); M.o("labo/chaise_bureau", -544.6, z0 + 2.1, 2.8, 1.0, 0.0)
	M.o("aero/borne", -553.6, z1 + 2.2, 0.0); M.mort("ouvrier", -543.6, -687.0, 2.0)
	M.neon(-547, h - 0.12, -688.6, 2.4, 0.3, true, 2.4, 14.0, "lampe", 1.0); M.lampe(Vector3(-548.5, h - 0.4, z1 + 1.2), Color(1.0, 0.8, 0.5), 4.0, 22.0); M.d.boite("lampe_chaude", -549.1, h - 0.14, z1 + 1.0, -547.9, h - 0.05, z1 + 1.3, 7)
	_s().mat_lumiere(-556.0, -679.0, 9.0, true)
	M.fouiller(-548.3, z0 + 1.5, "casier", 1.2); M.fouiller(-550.8, z0 + 1.7, "outils", 0.8); M.fouiller(-545, z0 + 1.8, "munitions", 0.9)
	M.repere("abri", -548.5, -683.4, 0.0)

func _s() -> Object: return M.get_meta("sol_l")

## Trois armoires électriques au bord sud de la piste nord : elles commandent les feux de piste.
func _balises() -> void:
	for i in 3:
		var x: float = [-420.0, 100.0, 620.0][i]; var z := -731.0
		M.d.boite("beton", x - 1.6, 0, z - 0.8, x + 1.6, 0.16, z + 0.8, 5); M.o("aero/armoire_elec", x, z, 0.0, 1.0, -1.0, 0.16); M.dehors.boite(Vector2(x, z), Vector2(1.9, 0.7), 0.0, 1.6)
		M.panneau("BALISAGE NORD  ·  SECTEUR %d" % (i + 1), Vector3(x, 2.4, z - 0.1), 0, 3.5, 0.42, "jaune", Color("#17191a"))
		for e in [-1.5, 1.5]: M.d.poutre("alu", Vector3(x + e, 0, z - 0.2), Vector3(x + e, 2.75, z - 0.2), 0.07, 0.07)
		M.d.fut("lampe_rouge", Vector3(x - 1.5, 2.75, z - 0.14), 0.09, 0.09, 0.16, 10); M.lampe(Vector3(x - 1.5, 3.0, z + 0.3), Color(1.0, 0.25, 0.12), 2.2, 13.0, false, 1.0)
		M.repere("balise%d" % i, x, z + 1.7, 0.0)
		for q in [[4.0, 1.0, 0.3], [5.4, 1.6, 1.4]]: M.o("aero/futs_bleus" if q[2] > 1.0 else "aero/pile_palettes", x + q[0], z + q[1], q[2])

## Deux haut-parleurs sur pied dans le hall du terminal 2 : on les allume pour attirer les morts ailleurs.
func _hall() -> void:
	for i in 2:
		var p: Vector2 = [Vector2(121.5, 181.5), Vector2(170.5, 139.5)][i]; var y := M.dehors.sol(p.x, p.y)
		for a in 3: var t := TAU * a / 3.0; M.d.poutre("noir", Vector3(p.x, y + 0.7, p.y), Vector3(p.x + cos(t) * 0.5, y, p.y + sin(t) * 0.5), 0.03, 0.03)
		M.d.poutre("noir", Vector3(p.x, y + 0.5, p.y), Vector3(p.x, y + 2.25, p.y), 0.045, 0.045); M.dehors.boite(p, Vector2(0.5, 0.5), 0.0, 2.0)
		for r in 2: M.o("aero/haut_parleur", p.x, p.y, PI * r + 0.6, 1.5, 0.0, y + 2.2)
		M.d.boite_r("gris", Vector3(p.x, y + 1.0, p.y), Vector3(0.3, 0.42, 0.2), 0.6, 7); M.d.boite_r("lampe_verte", Vector3(p.x, y + 1.3, p.y), Vector3(0.05, 0.05, 0.23), 0.6, 7)
		M.repere("leurre%d" % i, p.x + 0.9, p.y + 0.5, 0.9)

## Le grand prix du tarmac : damiers peints au départ (portique du dépôt) et à l'arrivée (devant la tour).
func _prix() -> void:
	var P: Object = M.get_meta("peintre"); var B := Color("#e9e6da"); var N := Color("#17181a")
	for q in [[Vector2(-875, 322), Vector2(1, 0), Vector2(0, 1)], [Vector2(-86, 97), Vector2(0, 1), Vector2(1, 0)]]:
		for i in 10: for j in 3: var c: Vector2 = q[0] + q[1] * (i - 4.5) * 0.8 + q[2] * (j - 1) * 0.8; P.ligne(c - q[2] * 0.4, c + q[2] * 0.4, 0.8, B if (i + j) % 2 else N, 0, 0, 0.0)
	M.panneau("GRAND PRIX DU TARMAC\nRECORD  ·  2 MIN 20", Vector3(-882.5, 2.5, 322), PI / 2, 6.4, 1.2, "blanc", Color("#8f2a1e")); M.d.poutre("alu", Vector3(-882.6, 0, 319.6), Vector3(-882.6, 3.1, 319.6), 0.08, 0.08); M.d.poutre("alu", Vector3(-882.6, 0, 324.4), Vector3(-882.6, 3.1, 324.4), 0.08, 0.08)
	M.repere("depart_prix", -875, 324, 0.0); M.repere("arrivee_prix", -86, 97, -PI / 2)

## Un tapis vert, un seau de balles : le practice du toit.
func _toit() -> void:
	var h: AeroNiveau = M.reperes.terrasse.n; M.n = h; var y := h.base
	M.d.teinte = Color("#4d7d46"); M.d.boite("tissu", 198.0, y, 184.6, 200.4, y + 0.03, 187.0, 5); M.d.teinte = Color.WHITE
	M.d.fut("alu", Vector3(197.4, y, 186.4), 0.17, 0.21, 0.32, 18, false)
	for i in 14: var a := i * 2.4; M.d.fut("papier_blanc", Vector3(197.4 + cos(a) * 0.1 * (i % 3) * 0.6, y + 0.27 + (i % 4) * 0.014, 186.4 + sin(a) * 0.1 * (i % 3) * 0.6), 0.021, 0.021, 0.042, 8)
	M.o("ph/plastic_monobloc_chair_01", 201.6, 185.2, 2.6); M.repere("swing", 199.2, 186.2, PI, null, h); M.n = M.dehors

## Des chariots élévateurs, des palettes et des fûts dans les allées des deux halles de fret.
func _fret() -> void:
	for x in [-1050.0, -880.0]:
		M.o("aero/fenwick", x - 22.0, -434.0, PI / 2.0 + 0.12); M.o("aero/fenwick", x + 47.0, -420.0, -PI / 2.0 - 0.2); M.o("aero/fenwick", x - 52.0, -403.0, 0.7)
		for q in [[-12.0, -436.6, 0.1], [30.0, -450.4, 1.5], [60.0, -431.5, 0.2], [-60.0, -417.4, 0.0]]: M.o("aero/pile_palettes", x + q[0], q[1], q[2])
		for q in [[8.0, -417.0, 0.3], [9.4, -417.3, 1.1], [-40.0, -445.6, 0.6], [66.0, -402.0, 0.2]]: M.o("aero/futs_bleus", x + q[0], q[1], q[2])

## Les cages de la brigade cynophile, au poste de sûreté du terminal 1 (Rex dort à côté).
func _chenil() -> void:
	var r: Dictionary = M.reperes.surete1; M.n = r.n
	for i in 2: M.o("aero/cage_chien", r.x - 5.2, r.z - 3.0 - i * 2.3, PI / 2.0)
	M.n = M.dehors

func _reperes() -> void:
	M.repere("boum", 951, 541, 0.0)
