class_name AeroMeubles
extends RefCounted
## Les meubles garnis de l'aéroport : rayonnages pleins de vrais produits, vitrines à boissons, présentoirs, panneaux lumineux,
## et l'habillage automatique des murs et des sols (plinthes, affiches, extincteurs, tuyaux, papiers, taches).

# genre → [première case, nombre, largeur, hauteur, épaisseur mini-maxi, écart]
const G := {
	"pharma": [0, 16, 0.105, 0.105, 0.05, 0.012], "presse": [16, 16, 0.2, 0.27, 0.012, 0.02], "livres": [32, 8, 0.12, 0.185, 0.03, 0.012],
	"parfum": [40, 8, 0.085, 0.125, 0.06, 0.05], "encas": [48, 8, 0.15, 0.19, 0.08, 0.012], "souvenir": [59, 5, 0.15, 0.15, 0.1, 0.03], "stock": [56, 3, 0.36, 0.3, 0.3, 0.05]}

static func _uv(c: int, nx := 8, ny := 8, m := 0.004) -> PackedVector2Array:
	var u := float(c % nx) / nx + m; var v := float(c / nx) / ny + m; var w := 1.0 / nx - m * 2; var h := 1.0 / ny - m * 2
	return PackedVector2Array([Vector2(u, v), Vector2(u + w, v), Vector2(u + w, v + h), Vector2(u, v + h)])

## Une boîte imprimée : l'étiquette devant (et derrière), la couleur du bord sur les côtés. p = milieu du dessous, face vers +z tournée de B.
static func boite(M, c: int, p: Vector3, s: Vector3, B: Basis, arriere := false) -> void:
	var x := B.x * s.x * 0.5; var y := B.y * s.y; var z := B.z * s.z * 0.5
	var uv := _uv(c); var b := PackedVector2Array([uv[0] + Vector2(0.002, 0.004), uv[0] + Vector2(0.005, 0.004), uv[3] + Vector2(0.005, -0.004), uv[3] + Vector2(0.002, -0.004)])
	M.p.quad("produits", p - x + y + z, p + x + y + z, p + x + z, p - x + z, uv)
	if arriere: M.p.quad("produits", p + x + y - z, p - x + y - z, p - x - z, p + x - z, uv)
	M.p.quad("produits", p + x + y + z, p + x + y - z, p + x - z, p + x + z, b)
	M.p.quad("produits", p - x + y - z, p - x + y + z, p - x + z, p - x - z, b)
	M.p.quad("produits", p - x + y - z, p + x + y - z, p + x + y + z, p - x + y + z, b)

static func bouteille(M, p: Vector3, h: float, r: float, k: int) -> void:
	var c: Array = [["#7fb4c8", "#2c4d68"], ["#8a2f22", "#d8c8a0"], ["#c9b83a", "#4a7a30"], ["#3a2a1e", "#d9a24a"], ["#2f4a34", "#e8e0c8"], ["#c86a2a", "#f0e8d8"], ["#d8dcd8", "#a5281f"]][k % 7]
	M.p.teinte = Color(c[0]); M.p.fut("verre_plein", p, r, r, h * 0.66, 7, false); M.p.fut("verre_plein", p + Vector3(0, h * 0.66, 0), r, r * 0.36, h * 0.18, 7, false)
	M.p.teinte = Color(c[1]); M.p.fut("blanc", p + Vector3(0, h * 0.18, 0), r * 1.03, r * 1.03, h * 0.3, 7, false); M.p.fut("blanc", p + Vector3(0, h * 0.84, 0), r * 0.42, r * 0.42, h * 0.16, 6, true)
	M.p.teinte = Color.WHITE

## Une planche de produits rangés en façades (2 à 5 fois le même), quelques trous, quelques boîtes couchées.
static func planche(M, o: Vector3, B: Basis, l: float, prof: float, haut: float, genre: String, plein: float) -> void:
	var g: Array = G.get(genre, G.pharma); var x := -l / 2 + 0.05
	if genre == "boisson":
		while x < l / 2 - 0.05:
			var k: int = M.alea.randi() % 7; var h: float = minf(M.al(0.2, 0.32), haut - 0.03)
			for i in M.alea.randi_range(2, 5):
				if x > l / 2 - 0.05: break
				if M.alea.randf() < plein:
					bouteille(M, o + B * Vector3(x, 0, prof * 0.22), h, 0.036, k)
					if M.alea.randf() < 0.5: bouteille(M, o + B * Vector3(x, 0, -prof * 0.12), h, 0.036, k)
				x += 0.088
		return
	while x < l / 2 - 0.05:
		var c: int = g[0] + M.alea.randi() % int(g[1]); var k: float = M.al(0.85, 1.2)
		var s := Vector3(g[2] * k, minf(g[3] * M.al(0.85, 1.25), haut - 0.03), maxf(g[4], minf(prof * 0.72, 0.3)) if not genre in ["presse", "livres", "parfum"] else float(g[4]))
		var nb: int = M.alea.randi_range(1, 4) if genre != "presse" else 1
		for i in nb:
			if x + s.x > l / 2 - 0.02: x = l; break
			if M.alea.randf() < plein:
				var B2 := B; var zz = prof * 0.5 - 0.035 - s.z * 0.5 - M.al(0.0, 0.03)
				if genre == "presse": B2 = B * Basis(Vector3.RIGHT, -0.24); zz = prof * 0.1
				elif M.alea.randf() < 0.1: B2 = B * Basis(Vector3.UP, M.al(-0.5, 0.5))
				boite(M, c, o + B * Vector3(x + s.x / 2, 0, zz), s, B2)
				if genre in ["pharma", "encas"] and s.y * 2.0 < haut - 0.02 and M.alea.randf() < 0.6: boite(M, c, o + B * Vector3(x + s.x / 2 + M.al(-0.006, 0.006), s.y, zz), s, B2)
				if genre in ["livres", "parfum"]:
					for q in 2: if M.alea.randf() < 0.8: boite(M, c, o + B * Vector3(x + s.x / 2, 0, zz - (s.z + 0.01) * (q + 1)), s, B)
			x += s.x + g[5]
		x += M.al(0.0, 0.03)

## Un rayonnage d'une face. genres : un par étage (le dernier se répète). style : blanc, bois, noir, acier.
static func etagere(M, x: float, zz: float, a: float, l: float, h: float, nb: int, prof: float, genres: Array, style := "blanc", plein := 0.8, obstacle := true, y: Variant = null, lumiere := false) -> void:
	var y0: float = M.n.sol(x, zz) if y == null else y
	var B := Basis(Vector3.UP, a); var o := Vector3(x, y0, zz)
	var m: String = {"blanc": "blanc", "bois": "bois", "noir": "noir", "acier": "acier"}[style]
	M.d.boite_r(m if style != "acier" else "alu_noir", o + B * Vector3(0, 0, -prof / 2 + 0.015), Vector3(l, h, 0.03), a, 7)
	for e in [-1.0, 1.0]: M.d.boite_r(m, o + B * Vector3(e * (l / 2 - 0.02), 0, 0), Vector3(0.04, h + 0.02, prof), a, 7)
	M.d.boite_r("alu_noir" if style != "bois" else "bois", o, Vector3(l, 0.12, prof - 0.03), a)
	var pas := (h - 0.12) / nb
	for i in nb:
		var yy := 0.12 + i * pas
		M.d.boite_r(m, o + B * Vector3(0, yy, 0), Vector3(l - 0.06, 0.025, prof), a, 7)
		if style in ["blanc", "noir"]:                       # le rail des prix, et ses étiquettes
			M.p.boite_r("jaune" if style == "blanc" and i % 2 == 0 else ("blanc" if style != "noir" else "alu"), o + B * Vector3(0, yy - 0.012, prof / 2 + 0.006), Vector3(l - 0.06, 0.042, 0.008), a, 4)
			var n := int(l / 0.34)
			for j in n: if M.alea.randf() < 0.8: M.p.boite_r("papier_blanc", o + B * Vector3(-l / 2 + 0.2 + j * 0.34, yy - 0.006, prof / 2 + 0.012), Vector3(0.065, 0.032, 0.004), a, 4)
		if lumiere: M.d.boite_r("lampe", o + B * Vector3(0, yy + pas - 0.03, prof / 2 - 0.05), Vector3(l - 0.1, 0.012, 0.02), a, 7)
		planche(M, o + B * Vector3(0, yy + 0.026, 0), B, l - 0.1, prof, pas - 0.03, genres[mini(i, genres.size() - 1)], plein)
	M.d.boite_r(m, o + Vector3(0, h, 0), Vector3(l, 0.03, prof), a, 7)
	if obstacle: M.n.boite(Vector2(x, zz), Vector2(l, prof), a, h)

## Une gondole double, avec sa tête de gondole et son enseigne.
static func gondole(M, x: float, zz: float, a: float, l: float, h: float, genres: Array, titre := "", style := "blanc", plein := 0.75, lum := false) -> void:
	var B := Basis(Vector3.UP, a); var nb := maxi(2, roundi(h / 0.38))
	for e in [1.0, -1.0]:
		var p := Vector3(x, 0, zz) + B * Vector3(0, 0, e * 0.21); etagere(M, p.x, p.z, a if e > 0 else a + PI, l, h, nb, 0.42, genres, style, plein, false, null, lum)
	for e in [1.0, -1.0]:                                         # les têtes de gondole : une petite étagère à chaque bout
		var p := Vector3(x, 0, zz) + B * Vector3(e * (l / 2 + 0.14), 0, 0); etagere(M, p.x, p.z, a + e * PI / 2, 0.84, h, nb, 0.28, genres, style, plein, false, null, false)
	M.n.boite(Vector2(x, zz), Vector2(l + 0.56, 0.86), a, h)
	var y: float = M.n.sol(x, zz)
	if titre != "":
		for e in [-1.0, 1.0]: M.d.poutre("alu", Vector3(x, y + h, zz) + B * Vector3(e * 0.5, 0, 0), Vector3(x, y + h + 0.5, zz) + B * Vector3(e * 0.5, 0, 0), 0.02, 0.02)
		M.d.boite_r("bleu" if style != "noir" else "noir", Vector3(x, y + h + 0.45, zz), Vector3(1.5, 0.3, 0.04), a, 7)
		for e in [0.0, PI]: var q := Vector3(x, y + h + 0.6, zz) + Basis(Vector3.UP, a + e) * Vector3(0, 0, 0.025); M.texte(titre, q, a + e, 0.13, Color("#f2f0e8") if style != "noir" else Color("#e8cf94"), null, true)

## Une armoire réfrigérée : caisson noir, tubes, porte vitrée entrouverte ou cassée.
static func frigo(M, x: float, zz: float, a: float, l := 1.25, allume := true) -> void:
	var B := Basis(Vector3.UP, a); var o := Vector3(x, M.n.sol(x, zz), zz)
	etagere(M, x, zz, a, l, 1.95, 5, 0.6, ["boisson", "boisson", "boisson", "encas", "encas"], "noir", 0.6, true, null, false)
	M.d.boite_r("noir", o + Vector3(0, 1.95, 0), Vector3(l, 0.28, 0.6), a, 7); M.d.boite_r("lampe_bleue" if allume else "gris", o + B * Vector3(0, 2.0, 0.305), Vector3(l - 0.1, 0.18, 0.01), a, 7)
	M.texte("FRAIS", o + B * Vector3(0, 2.09, 0.314), a, 0.11, Color("#12324a"), null, false)
	if allume:
		for e in [-1.0, 1.0]: M.d.boite_r("lampe", o + B * Vector3(e * (l / 2 - 0.05), 0.2, 0.24), Vector3(0.02, 1.7, 0.02), a, 7)
		var q := o + B * Vector3(0, 1.2, 0.8); M.lampe(q, Color(0.85, 0.94, 1.0), 0.9, 4.5)
	M.d.quad("verre", o + B * Vector3(-l / 2, 1.93, 0.31), o + B * Vector3(l / 2, 1.93, 0.31), o + B * Vector3(l / 2, 0.12, 0.31), o + B * Vector3(-l / 2, 0.12, 0.31))
	M.d.boite_r("alu", o + B * Vector3(l / 2 - 0.1, 0.8, 0.34), Vector3(0.03, 0.6, 0.03), a, 7)

## Des produits tombés par terre, écrasés, éparpillés.
static func eboulis(M, x: float, zz: float, r: float, nb: int, genre: String) -> void:
	var g: Array = G.get(genre, G.pharma)
	for i in nb:
		var t: float = M.al(0, TAU); var q: float = sqrt(M.alea.randf()) * r; var px := x + cos(t) * q; var pz := zz + sin(t) * q; var y: float = M.n.sol(px, pz)
		var s = Vector3(g[2], g[3], maxf(g[4], 0.03)) * M.al(0.85, 1.15)
		boite(M, g[0] + M.alea.randi() % int(g[1]), Vector3(px, y + s.z / 2 + 0.004, pz), s, Basis(Vector3.UP, M.al(0, TAU)) * Basis(Vector3.RIGHT, -PI / 2))

## Un caisson publicitaire lumineux à deux faces, planté dans le passage.
static func totem(M, x: float, zz: float, a: float, k: int, allume := true) -> void:
	var y: float = M.n.sol(x, zz); var B := Basis(Vector3.UP, a); var o := Vector3(x, y, zz)
	M.d.boite_r("alu_noir", o, Vector3(1.36, 2.25, 0.2), a, 7); M.n.boite(Vector2(x, zz), Vector2(1.36, 0.24), a, 2.2)
	for e in 2:
		var B2 := B * Basis(Vector3.UP, PI * e); affiche(M, o + B2 * Vector3(0, 1.2, 0.105), B2, 1.24, 1.86, [0, 1, 2, 3, 7][(k + e * 2) % 5], allume, false)
	if allume: var q := o + B * Vector3(0, 1.3, 0.9); M.lampe(q, Color(1.0, 0.92, 0.82), 1.1, 5.5)

## Une affiche (centre c, face vers +z de B). cadre = baguettes d'alu.
static func affiche(M, c: Vector3, B: Basis, l: float, h: float, k: int, lum := false, cadre := true) -> void:
	var x := B.x * l / 2; var y := B.y * h / 2
	if cadre: M.d.boite_r("alu_noir", c - y * 1.03 - B.z * 0.012, Vector3(l + 0.07, h * 1.03 + 0.05, 0.02), B.get_euler().y, 7)
	(M.d if lum else M.p).quad("affiches_lum" if lum else "affiches", c - x + y, c + x + y, c + x - y, c - x - y, _uv(k, 4, 2, 0.002))

static func papier(M, p: Vector3, B: Basis, s: float, k: int) -> void:   # une feuille : B.z = la face
	var x := B.x * s * 0.5; var y := B.y * s * (0.5 if k in [2] else 0.68)
	M.p.quad("papiers", p - x + y, p + x + y, p + x - y, p - x - y, _uv(k, 4, 2, 0.003))

static func tache(M, m: String, x: float, zz: float, r: float, a := 0.0, dy := 0.014) -> void:
	var y: float = M.n.sol(x, zz) + dy; var c := Vector3(x, y, zz); var u := Vector3(cos(a), 0, sin(a)) * r; var v := Vector3(-sin(a), 0, cos(a)) * r
	M.p.quad(m, c - u - v, c + u - v, c + u + v, c - u + v, PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]))

static func tache_mur(M, m: String, c: Vector3, B: Basis, l: float, h: float) -> void:
	var x := B.x * l / 2; var y := B.y * h / 2
	M.p.quad(m, c - x + y, c + x + y, c + x - y, c - x - y, PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]))

# ------------------------------------------------------------------ habillage automatique
const INTERIEUR := ["platre", "platre_use", "platre_bleu", "platre_vert", "papier", "carreau_mur"]

## À appeler une fois tout construit : murs, sols, traces.
static func habiller(M) -> void:
	var t0 := Time.get_ticks_msec(); var garde = M.n; var alea: int = M.alea.state
	for f in M.faces:
		var hx := absf(f[3] - f[1]) > absf(f[4] - f[2]); var e: float = f[9] / 2.0
		for k in 2:
			var m: String = f[7] if k == 0 else f[8]
			var brut: bool = m in ["brique", "tole", "tole_bleue", "beton", "panneau"]
			if not brut and not m in INTERIEUR: continue
			var B := Basis(Vector3.UP, (0.0 if k == 0 else PI) if hx else (PI / 2 if k == 0 else -PI / 2))
			var c := Vector3((f[1] + f[3]) / 2, f[5], (f[2] + f[4]) / 2) + B.z * e
			if brut:                                                  # un mur brut ne s'habille que du côté abrité
				var zo: Array = f[0].zone_de(c.x + B.z.x * 0.8, c.z + B.z.z * 0.8)
				if zo.is_empty() and f[5] < 0.5 and f[0] == M.dehors and f[6] > 3.0:
					M.n = f[0]; _facade(M, c, B, maxf(absf(f[3] - f[1]), absf(f[4] - f[2])), f[6] - f[5], m); continue
				if f[5] > 0.5 or zo.is_empty() or float(zo[5]) == 0.0 or not (String(zo[4]).left(4) in ["hang", "fret", "depo", "tour", "pomp", "gare"]): continue
			M.n = f[0]; _mur(M, c, B, maxf(absf(f[3] - f[1]), absf(f[4] - f[2])), f[6] - f[5], m)
	var t1 := Time.get_ticks_msec()
	for v in M.niveaux:
		M.n = v
		for z in v.zones:
			var nom: String = z[4]
			if not (nom.begins_with("terminal") or nom.begins_with("jetee") or nom.begins_with("sous") or nom in ["hotel", "chambres", "satellite", "gare", "depot"]): continue
			if nom.begins_with("terminal") and z[2] - z[0] < 100: continue        # les boutiques, déjà comptées dans le hall
			_sol(M, z, nom)
	var t2 := Time.get_ticks_msec(); _ilots(M); print("AEROPORT décor temps : murs %d, sols %d, îlots %d ms" % [t1 - t0, t2 - t1, Time.get_ticks_msec() - t2])
	for q in M.corps:
		if M.alea.randf() < 0.85: M.n = q.n; tache(M, ["d_sang0", "d_sang1"][M.alea.randi() % 2], q.x + M.al(-0.3, 0.3), q.z + M.al(-0.3, 0.3), M.al(0.7, 1.3), M.al(0, TAU), 0.016)
		if M.alea.randf() < 0.25: tache(M, "d_traine", q.x + M.al(-1, 1), q.z + M.al(-1, 1), 1.4, M.al(0, TAU), 0.015)
	M.n = garde; M.alea.state = alea
	print("AEROPORT décor : %d murs, %d ms" % [M.faces.size(), Time.get_ticks_msec() - t0]); M.faces.clear()

## Le pied d'une façade, côté tarmac : soubassement, descentes d'eau, portes de service, grilles, coffrets, lampes, coulures.
static func _facade(M, c: Vector3, B: Basis, l: float, h: float, m: String) -> void:
	if l < 7.0: return
	var a := B.get_euler().y; var ici := func(x: float, y: float, z: float) -> Vector3: return c + B * Vector3(x, y, z)
	M.d.boite_r("beton_sale", ici.call(0, 0, 0.03), Vector3(l, 0.45, 0.06), a); M.d.boite_r("gris", ici.call(0, 3.35, 0.03), Vector3(l, 0.1, 0.06), a, 7)
	var x = -l / 2 + M.al(1.5, 3.0); var i = M.alea.randi() % 7
	while x < l / 2 - 1.5:
		var ou: Vector3 = ici.call(x, 0, 0)
		if M.quais.any(func(q): return q.distance_to(Vector2(ou.x, ou.z)) < 4.2): x += 1.5; continue
		match i % 7:
			0, 4:                                                 # porte de service, marche, applique
				M.d.boite_r("alu_noir", ici.call(x, 0.0, 0.05), Vector3(1.24, 2.26, 0.1), a, 7); M.d.boite_r("gris" if m != "panneau" else "bleu", ici.call(x, 0.06, 0.09), Vector3(1.06, 2.1, 0.06), a, 7); M.d.boite_r("alu", ici.call(x + 0.4, 1.0, 0.14), Vector3(0.05, 0.16, 0.06), a, 7)
				M.d.boite_r("beton", ici.call(x, 0.0, 0.5), Vector3(1.5, 0.06, 0.9), a); M.d.boite_r("jaune", ici.call(x, 1.35, 0.125), Vector3(0.44, 0.3, 0.012), a, 7); M.texte("ACCÈS\nRÉSERVÉ", ici.call(x, 1.5, 0.136), a, 0.09, Color("#1b1c1d"))
				var on: bool = M.alea.randf() < 0.4
				M.d.boite_r("alu_noir", ici.call(x, 2.5, 0.1), Vector3(0.44, 0.2, 0.18), a, 7); M.d.boite_r("lampe_chaude" if on else "lampe_eteinte", ici.call(x, 2.47, 0.12), Vector3(0.36, 0.03, 0.12), a)
				if on: M.lampe(ici.call(x, 2.3, 0.7), Color(1.0, 0.8, 0.55), 1.5, 8.0)
			1, 5:                                                 # descente d'eau, regard, coulure
				M.d.poutre("alu", ici.call(x, 0.2, 0.12), ici.call(x, h - 0.1, 0.12), 0.14, 0.14); for k in int(h / 1.6): M.p.boite_r("alu_noir", ici.call(x, 0.8 + k * 1.6, 0.1), Vector3(0.22, 0.06, 0.2), a, 7)
				tache_mur(M, "d_fuite0", ici.call(x + 0.7, minf(h - 1.2, 2.6), 0.035), B, 1.8, 2.4)
			2:                                                    # grille de ventilation
				M.d.boite_r("alu_noir", ici.call(x, 1.9, 0.03), Vector3(1.8, 1.0, 0.06), a, 7); for k in 9: M.p.boite_r("alu", ici.call(x, 1.96 + k * 0.1, 0.075), Vector3(1.7, 0.05, 0.03), a, 7)
				tache_mur(M, "d_sale0", ici.call(x, 1.4, 0.036), B, 2.6, 1.8)
			3:                                                    # coffrets, câbles, extincteur
				M.o("ph/power_box_01", ici.call(x, 0, 0.12).x, ici.call(x, 0, 0.12).z, a, 1.0, 0.0, c.y + 1.0); M.d.poutre("noir", ici.call(x, 1.6, 0.07), ici.call(x, 3.3, 0.07), 0.04, 0.04); _extincteur(M, ici.call(x + 0.9, 0, 0.12), a, B)
				M.d.boite_r("blanc", ici.call(x - 1.1, 1.3, 0.02), Vector3(0.5, 0.7, 0.02), a, 7); papier(M, ici.call(x - 1.1, 1.65, 0.036), B, 0.4, 5)
			6:                                                    # numéro de secteur, bande jaune et noire
				M.texte("S%02d" % (M.alea.randi() % 40 + 1), ici.call(x, 2.1, 0.035), a, 0.9, Color("#c9ccca"), null, false)
				for k in 8: M.d.boite_r("jaune" if k % 2 else "noir", ici.call(x - 1.4 + k * 0.4, 0.5, 0.066), Vector3(0.4, 0.14, 0.012), a, 7)
		i += 1; x += M.al(3.2, 6.5)

static func _mur(M, c: Vector3, B: Basis, l: float, h: float, m: String) -> void:
	var a := B.get_euler().y; var bas: bool = String(M.n.nom).begins_with("sous"); var hotel: bool = M.n.nom in ["hotel", "chambres"]
	var ici := func(x: float, y: float, z: float) -> Vector3: return c + B * Vector3(x, y, z)
	if hotel:                                                    # boiserie à mi-hauteur, corniche
		M.d.boite_r("bois", ici.call(0, 0, 0.015), Vector3(l, 0.95, 0.03), a); M.d.boite_r("bois", ici.call(0, 0.95, 0.025), Vector3(l, 0.05, 0.06), a, 7); M.d.boite_r("bois", ici.call(0, h - 0.12, 0.03), Vector3(l, 0.12, 0.06), a, 7)
		for i in int(l / 1.2): M.p.boite_r("bois", ici.call(-l / 2 + 0.6 + i * 1.2, 0.14, 0.034), Vector3(0.9, 0.68, 0.012), a, 7)
	elif m in ["brique", "tole", "tole_bleue", "beton", "panneau"]:   # hangars, ateliers : bas de mur peint, chemin de câbles, établis et armoires
		M.d.boite_r("gris", ici.call(0, 0, 0.012), Vector3(l, 1.1, 0.02), a); M.d.boite_r("jaune", ici.call(0, 1.1, 0.014), Vector3(l, 0.08, 0.024), a, 7)
		if h > 3.0: M.d.poutre("alu", ici.call(-l / 2, 2.9, 0.12), ici.call(l / 2, 2.9, 0.12), 0.1, 0.1)
		var xx = -l / 2 + M.al(2.0, 4.0)
		var pres := []; var g0: Vector3 = ici.call(-l / 2, 0, 0.55); var g1: Vector3 = ici.call(l / 2, 0, 0.55)
		if h > 4.0:
			for w in M.n.murs:
				if w[2] > minf(g0.x, g1.x) - 1.5 and w[0] < maxf(g0.x, g1.x) + 1.5 and w[3] > minf(g0.z, g1.z) - 1.5 and w[1] < maxf(g0.z, g1.z) + 1.5: pres.append(w)
		while xx < l / 2 - 2.0 and h > 4.0:
			var q: Vector3 = ici.call(xx, 0, 0.55)
			if pres.all(func(w): return Vector2(maxf(maxf(w[0] - q.x, q.x - w[2]), 0.0), maxf(maxf(w[1] - q.z, q.z - w[3]), 0.0)).length() > 1.3 or w[4] > 12.0 or w[4] < 0.0 or (absf(w[2] - w[0]) > 5.0 or absf(w[3] - w[1]) > 5.0)):
				M.o(["ph/worn_metal_rack", "ph/metal_tool_chest", "bureau/vestiaire", "ph/painted_wooden_cabinet", "ph/tool_cart", "ph/metal_office_desk", "bureau/armoire_ouverte"][M.alea.randi() % 7], q.x, q.z, a)
			xx += M.al(4.0, 9.0)
	elif m != "carreau_mur":
		M.d.boite_r("alu_noir", ici.call(0, 0, 0.012), Vector3(l, 0.12, 0.024), a)
		if bas: M.d.boite_r("bleu" if m == "platre" else "gris", ici.call(0, 0.12, 0.006), Vector3(l, 1.0, 0.008), a); M.d.boite_r("alu", ici.call(0, 0.92, 0.03), Vector3(l, 0.14, 0.04), a, 7)
	if bas and l > 4.0 and h > 3.5:                               # tuyaux et chemin de câbles en haut du mur
		M.d.poutre("alu", ici.call(-l / 2, h - 0.35, 0.16), ici.call(l / 2, h - 0.35, 0.16), 0.11, 0.11); M.d.poutre("rouge", ici.call(-l / 2, h - 0.55, 0.12), ici.call(l / 2, h - 0.55, 0.12), 0.06, 0.06); M.d.boite_r("alu", ici.call(0, h - 0.2, 0.2), Vector3(l, 0.04, 0.32), a, 7)
		for i in int(l / 3.0): M.p.boite_r("alu_noir", ici.call(-l / 2 + 1.5 + i * 3.0, h - 0.62, 0.1), Vector3(0.05, 0.6, 0.2), a, 7)
	var x = -l / 2 + M.al(0.9, 2.2)
	while x < l / 2 - 0.8:
		var f: float = M.alea.randf()
		if hotel:
			if f < 0.5: affiche(M, ici.call(x, 1.75, 0.035), B, 0.62, 0.93, [0, 1, 2, 7][M.alea.randi() % 4])
			elif f < 0.75: M.d.boite_r("lampe_chaude", ici.call(x, 1.7, 0.07), Vector3(0.12, 0.26, 0.1), a, 7); M.d.boite_r("alu_noir", ici.call(x, 1.64, 0.05), Vector3(0.16, 0.05, 0.1), a, 7); M.lampe(ici.call(x, 1.9, 0.5), Color(1.0, 0.7, 0.42), 1.0, 5.0)
			elif f < 0.85: _extincteur(M, ici.call(x, 0, 0.12), a, B)
			x += M.al(2.4, 5.0); continue
		if f < 0.34: affiche(M, ici.call(x, 1.72, 0.025), B, 0.8, 1.2, [4, 5, 6, 5, 0, 1, 2][M.alea.randi() % 7])
		elif f < 0.46: _extincteur(M, ici.call(x, 0, 0.12), a, B)
		elif f < 0.58:                                            # tableau de liège, notes punaisées
			M.d.boite_r("bois", ici.call(x, 1.15, 0.015), Vector3(1.7, 1.1, 0.03), a, 7); M.d.boite_r("bois_clair", ici.call(x, 1.2, 0.028), Vector3(1.6, 1.0, 0.02), a, 7)
			for i in 9: papier(M, ici.call(x + M.al(-0.65, 0.65), M.al(1.35, 2.05), 0.042 + i * 0.001), B * Basis(Vector3.BACK, M.al(-0.14, 0.14)), M.al(0.16, 0.24), M.alea.randi() % 8)
		elif f < 0.66: M.o("ph/utility_box_01" if M.alea.randf() < 0.5 else "ph/power_box_01", ici.call(x, 0, 0.12).x, ici.call(x, 0, 0.12).z, a, 1.0, 0.0, c.y + 1.1)
		elif f < 0.72: M.o("ph/wall_clock", ici.call(x, 0, 0.05).x, ici.call(x, 0, 0.05).z, a, 1.0, 0.0, c.y + 2.35)
		elif f < 0.82:
			for i in M.alea.randi_range(3, 7): papier(M, ici.call(x + M.al(-0.7, 0.7), M.al(1.2, 2.1), 0.012 + i * 0.001), B * Basis(Vector3.BACK, M.al(-0.2, 0.2)), M.al(0.2, 0.28), [5, 5, 4, 0, 7][M.alea.randi() % 5])
		elif f < 0.9: M.d.boite_r("alu", ici.call(x, 0.25, 0.02), Vector3(0.9, 0.5, 0.03), a, 7); for i in 6: M.p.boite_r("noir", ici.call(x, 0.31 + i * 0.07, 0.037), Vector3(0.8, 0.03, 0.004), a, 7)
		if M.alea.randf() < 0.3: tache_mur(M, ["d_fuite0", "d_fuite1", "d_fissure", "d_sale0"][M.alea.randi() % 4], ici.call(x + M.al(1.0, 2.0), minf(h - 0.9, 2.6), 0.02), B, M.al(1.0, 2.0), 1.6)
		if M.alea.randf() < 0.07: tache_mur(M, ["d_mur0", "d_mur1"][M.alea.randi() % 2], ici.call(x + M.al(-1.0, 1.0), M.al(1.0, 1.6), 0.045), B, 1.3, 1.3)
		x += M.al(2.0, 4.8) if bas else M.al(2.6, 6.0)

static func _extincteur(M, p: Vector3, a: float, B: Basis) -> void:
	M.o("labo/extincteur", p.x, p.z, a, 0.0058, 0.0, p.y + 0.55)   # ce modèle est en centimètres
	M.p.boite_r("rouge", p + Vector3(0, 1.7, 0) - B.z * 0.1, Vector3(0.24, 0.24, 0.01), a, 7); M.p.boite_r("blanc", p + Vector3(0, 1.76, 0) - B.z * 0.094, Vector3(0.07, 0.14, 0.004), a, 7)

static func _sol(M, z: Array, nom: String) -> void:
	var s: float = (z[2] - z[0]) * (z[3] - z[1]); var pas := 34.0 if nom in ["chambres"] else (20.0 if nom == "hotel" else 9.0)
	var y0: float = AeroMonde.NIV if (nom.begins_with("terminal") or nom.begins_with("jetee") or nom == "satellite") else M.n.base
	if nom == "gare": y0 = 0.03
	for i in int(s / pas):
		var x: float = M.al(z[0] + 0.5, z[2] - 0.5); var q: float = M.al(z[1] + 0.5, z[3] - 0.5)
		if nom == "satellite":
			var r := Vector2(x, q).distance_to(AeroMonde.SAT)
			if r < 93.0 or r > 127.0: continue
		if nom != "gare" and absf(M.n.sol(x, q) - y0) > 0.03: continue
		var f: float = M.alea.randf(); var g := 1.0 if M.alea.randf() < 0.75 else 0.0
		if f < 0.86:
			var am: int = 1 if f > 0.75 else M.alea.randi_range(1, 3)
			for k in am: papier(M, Vector3(x + M.al(-0.9, 0.9), y0 + 0.02 + k * 0.002, q + M.al(-0.9, 0.9)), Basis(Vector3.UP, M.al(0, TAU)) * Basis(Vector3.RIGHT, -PI / 2 + M.al(-0.05, 0.05)), [0.21, 0.42, 0.13, 0.4, 0.21, 0.21, 0.1, 0.24][(k + i) % 8], (k + i) % 8)
		elif g > 0.0: tache(M, ["d_sale0", "d_sale1"][M.alea.randi() % 2], x, q, M.al(0.8, 2.2), M.al(0, TAU), 0.013)
		else: tache(M, ["d_sang0", "d_sang1", "d_traine"][M.alea.randi() % 3], x, q, M.al(0.5, 1.2), M.al(0, TAU), 0.015)

# ------------------------------------------------------------------ les grandes salles ne restent pas vides
## [niveau, x0, t0, x1, t1, genre, surface par îlot] : des tas d'objets, posés seulement là où il reste 1,7 m de passage tout autour.
const SALLES := [
	["hangar", 684, -496, 786, -414, "atelier", 70], ["hangar", 819, -496, 921, -414, "atelier", 70], ["hangar", 954, -496, 1056, -414, "atelier", 70], ["ext", -1008, 368, -968, 394, "atelier", 26],
	["ext", -1122, -464, -978, -396, "tri", 46], ["ext", -952, -464, -808, -396, "tri", 46], ["ext", -1125, -391, -805, -350, "cour", 70], ["ext", 90, -35, 134, 35, "hall", 40], ["ext", -139, -20, -81, 20, "hall", 40],
	["ext", 662, 442, 738, 468, "atelier", 40], ["ext", 640, 474, 760, 500, "cour", 60], ["terrasse", 122, 154, 298, 186, "terrasse", 34], ["ext", 327, -35, 453, 35, "parking", 70], ["ext", 640, -404, 1100, -380, "cour", 150],
	["sous1", 22, 2, 208, 70, "arrivees", 30], ["sous2", 22, 2, 208, 70, "arrivees", 30], ["sous1", 24, 74, 334, 118, "tri", 28], ["sous2", 24, 74, 334, 118, "tri", 28],
	["sous1", 338, 64, 478, 118, "archives", 34], ["sous1", 338, 2, 402, 60, "labo", 50], ["sous1", 406, 30, 478, 60, "labo", 40], ["sous2", 338, 2, 478, 118, "nid", 30],
	["sous1", 212, 26, 334, 46, "couloir", 34], ["sous2", 212, 26, 334, 46, "couloir", 34],
	["ville1", 24, 4, 476, 76, "hall", 52], ["ville2", 24, 4, 476, 76, "hall", 52], ["ville1", 24, 82, 476, 118, "embarquement", 52], ["ville2", 24, 82, 476, 118, "embarquement", 52],
]
static func _ilots(M) -> void:
	var nb := 0
	for s in SALLES:
		var no := int(String(s[0]).right(1)); var v = null
		for q in M.niveaux: if q.nom == ("ville" if String(s[0]).left(5) in ["ville", "hanga", "ext"] else s[0]): v = q
		if v == null: continue
		M.n = v
		var abso: bool = no == 0
		var zc := -140.0 if no == 1 else 140.0; var sg := 1.0 if no == 1 else -1.0
		var za := minf(zc - sg * float(s[2]), zc - sg * float(s[4])); var zb := maxf(zc - sg * float(s[2]), zc - sg * float(s[4]))
		if abso: za = s[2]; zb = s[4]
		var y0: float = AeroMonde.NIV if v.nom == "ville" and not abso else (v.base if v.nom == "terrasse" else 0.0)
		# les murs et les points à laisser libres, rangés par carrés de 6 m
		var cases := {}
		for w in v.murs:
			if w[2] < s[1] - 4 or w[0] > s[3] + 4 or w[3] < za - 4 or w[1] > zb + 4: continue
			if v.nom == "ville" and w[4] < 40.0 and w[4] > 5.0: pass
			for j in range(floori((w[1] - 5.4) / 6.0), floori((w[3] + 5.4) / 6.0) + 1):
				for i in range(floori((w[0] - 5.4) / 6.0), floori((w[2] + 5.4) / 6.0) + 1):
					var k := Vector2i(i, j)
					if not cases.has(k): cases[k] = []
					cases[k].append(w)
		var pts: Array = []
		for l in [M.infectes, M.butin, M.corps]:
			for q in l: if q.n == v and q.x > s[1] - 3 and q.x < s[3] + 3 and q.z > za - 3 and q.z < zb + 3: pts.append(Vector3(q.x, q.z, 2.2))
		for q in M.reperes.values(): if q.n == v: pts.append(Vector3(q.x, q.z, 5.0))
		var pc := {}
		var poser := func(p: Vector3) -> void:
			for j in range(floori((p.y - 7.3) / 12.0), floori((p.y + 7.3) / 12.0) + 1):
				for i in range(floori((p.x - 7.3) / 12.0), floori((p.x + 7.3) / 12.0) + 1):
					var k := Vector2i(i, j)
					if not pc.has(k): pc[k] = []
					pc[k].append(p)
		for p in pts: poser.call(p)
		var pas: float = {"arrivees": 17.0, "tri": 19.0, "archives": 11.0, "nid": 15.0}.get(s[5], 0.0)
		if pas > 0.0:                                                # de grandes pièces, à peu près alignées : elles coupent la vue
			var ix := 0; var gx: float = s[1] + pas * 0.5
			while gx < s[3] - 3.0:
				var gz := za + pas * 0.45
				while gz < zb - 3.0:
					for e in 6:                                      # on cherche une place libre près du point
						var x: float = gx + M.al(-pas, pas) * 0.32 * minf(e, 1.0); var q: float = gz + M.al(-pas, pas) * 0.32 * minf(e, 1.0); var ok := true
						for w in cases.get(Vector2i(floori(x / 6.0), floori(q / 6.0)), []):
							if Vector2(maxf(maxf(w[0] - x, x - w[2]), 0.0), maxf(maxf(w[1] - q, q - w[3]), 0.0)).length() < 4.6: ok = false; break
						for p in pc.get(Vector2i(floori(x / 12.0), floori(q / 12.0)), []): if Vector2(p.x - x, p.y - q).length() < p.z + 1.6: ok = false; break
						for d in [Vector2(3.6, 0), Vector2(-3.6, 0), Vector2(0, 3.6), Vector2(0, -3.6)]: if absf(v.sol(x + d.x, q + d.y) - y0) > 0.03: ok = false
						if not ok: continue
						poser.call(Vector3(x, q, 5.6)); _grand(M, x, q, y0, s[5], ix); ix += 1; break
					gz += pas
				gx += pas
		for i in int((float(s[3]) - float(s[1])) * (zb - za) / float(s[6])):
			var x: float = M.al(s[1] + 2.0, s[3] - 2.0); var q: float = M.al(za + 2.0, zb - 2.0); var libre := true
			for w in cases.get(Vector2i(floori(x / 6.0), floori(q / 6.0)), []):
				if Vector2(maxf(maxf(w[0] - x, x - w[2]), 0.0), maxf(maxf(w[1] - q, q - w[3]), 0.0)).length() < 3.1: libre = false; break
			if not libre: continue
			for e in pc.get(Vector2i(floori(x / 12.0), floori(q / 12.0)), []): if Vector2(e.x - x, e.y - q).length() < e.z: libre = false; break
			if s[0] == "hangar" and absf(x - (s[1] + s[3]) / 2.0) < 23.0 and q > za + 8.0: continue      # l'avion et son allée
			if not libre: continue
			for d in [Vector2(1.6, 0), Vector2(-1.6, 0), Vector2(0, 1.6), Vector2(0, -1.6)]: if absf(v.sol(x + d.x, q + d.y) - y0) > 0.03: libre = false
			if not libre: continue
			poser.call(Vector3(x, q, 4.3)); nb += 1; _ilot(M, x, q, y0, s[5])
	print("AEROPORT îlots : ", nb)

static func _ilot(M, x: float, z: float, y: float, genre: String) -> void:
	var a: float = M.al(0, TAU); var B := Basis(Vector3.UP, a)
	var o := func(id: String, dx: float, dz: float, ry := 0.0, s := 1.0, h := -1.0, dy := 0.0) -> void:
		var q: Vector3 = Vector3(x, y, z) + B * Vector3(dx, 0, dz); M.o(id, q.x, q.z, a + ry, s, h, y + dy)
	var va := func(n: int, r: float) -> void:
		for i in n: o.call(M.choix(["aero/valise_rouge", "aero/valises_bleues", "rue/valise", "rue/valise_cuir", "aero/valise_coque"]), M.al(-r, r), M.al(-r, r), M.al(0, TAU), 1.0, 0.0)
	var t: int = M.alea.randi() % 6
	match genre:
		"arrivees", "hall", "embarquement":
			match t:
				0: o.call("aero/chariot_bagages" if genre == "arrivees" else "ph/industrial_storage_cart", 0, 0); va.call(4, 1.5)          # un chariot laissé là
				1: # un campement de voyageurs bloqués : couvertures, valises, bouteilles, journaux
					for i in 3: M.p.boite_r("drap" if i % 2 else "tissu", Vector3(x, y, z) + B * Vector3(-1.1 + i * 1.1, 0.0, M.al(-0.2, 0.2)), Vector3(0.8, 0.05, 1.8), a + M.al(-0.2, 0.2), 7)
					va.call(3, 1.6); eboulis(M, x, z, 1.3, 7, "boisson"); o.call("rue/cartons", 1.5, 1.2, 0.4, 0.8, 0.0)
				2: # une file d'attente : potelets
					for i in 6: o.call("aero/potelet", -1.5 + (i % 3) * 1.5, -0.7 + (i / 3) * 1.4, 0.0, 1.0, 0.0)
					va.call(2, 1.4)
				3: for i in 2: o.call("aero/banc3", 0, -0.7 + i * 1.4, PI * i)
				4: o.call("aero/plante" if genre != "arrivees" else "ph/metal_trash_can", 0, 0); o.call("ph/trashbag", 1.0, 0.3, 1.0, 1.0, 0.0); o.call("ph/trashbag", 0.7, -0.7, 2.0, 1.0, 0.0); eboulis(M, x, z, 1.4, 9, "encas")
				5: # une barricade improvisée
					o.call("ph/metal_office_desk", -0.7, 0, 0.1); o.call("aero/banc3", 0.6, 1.0, 0.15); o.call("ph/plastic_monobloc_chair_01", 1.3, -0.3, 0.8, 1.0, 0.0); va.call(4, 1.4)
		"tri":
			match t:
				0, 1:
					o.call("rue/palette", 0, 0, 0, 1.0, 0.0)
					for i in 4: o.call("ph/cardboard_box_01" if i % 2 else "ph/wooden_crate_01", -0.3 + (i % 2) * 0.6, -0.25 + (i / 2) * 0.5, M.al(-0.2, 0.2), 1.0, 1.0 if i == 0 else 0.0, 0.16)
					o.call("ph/hand_truck", 1.4, 0.4, 1.2)
				2: o.call("aero/chariot_bagages", 0, 0); va.call(5, 1.6)
				3: for i in 3: o.call("ph/Barrel_01" if i else "ph/barrel_03", -0.5 + i * 0.7, 0.2 * (i % 2), M.al(0, 6)); o.call("ph/plastic_crate_02", 0.3, 1.0, 0.3)
				4: o.call("ph/wooden_crate_02", 0, 0); o.call("ph/wooden_crate_01", 1.0, 0.5, 0.5); o.call("ph/tool_cart", -1.1, 0.4, 0.2)
				5: o.call("ph/industrial_storage_cart", 0, 0); va.call(3, 1.4); o.call("rue/cartons", 0.2, 1.4, 0.3, 0.8)
		"archives", "couloir":
			match t:
				0, 1: o.call("rue/cartons", 0, 0); for i in 5: papier(M, Vector3(x + M.al(-1.4, 1.4), y + 0.021 + i * 0.001, z + M.al(-1.4, 1.4)), Basis(Vector3.UP, M.al(0, 6)) * Basis(Vector3.RIGHT, -PI / 2), 0.21, i % 8)
				2: o.call("bureau/classeur", -0.5, 0); o.call("bureau/classeur", 0.4, 0.1, 0.1); o.call("ph/cardboard_box_01", 1.2, 0.3, 0.4)
				3: o.call("ph/metal_office_desk", 0, 0); o.call("labo/chaise_bureau", 0.3, 1.1, 0.5, 1.0, 0.0); o.call("ph/stationery_supplies", 0.3, 0, 0, 1.0, 0.0, 0.79)
				4: o.call("ph/worn_metal_rack", 0, 0); o.call("ph/plastic_crate_03", 0.9, 0.5, 0.3)
				5: o.call("ph/hand_truck", 0, 0); o.call("ph/cardboard_box_01", 0.8, 0.2, 0.3); o.call("ph/trashbag", -0.8, 0.5, 0.3, 1.0, 0.0)
		"labo":
			match t:
				0, 1: o.call("hopital/brancard", 0, 0); o.call("hopital/perfusion", 1.2, 0.5, 0, 1.0, 0.0)
				2: o.call("ph/industrial_pastic_container", 0, 0); o.call("ph/industrial_pastic_container", 0.9, 0.2, 0.4)
				3: o.call("ph/tool_cart", 0, 0); o.call("ph/medical_box", 0.9, 0.3, 0.4, 1.0, 0.0); o.call("ph/trashbag", -0.8, 0.5, 0.3, 1.0, 0.0)
				4: o.call("ph/wheelchair_01", 0, 0); o.call("ph/medical_tape", 0.7, 0.3, 0, 1.0, 0.0)
				5: o.call("labo/armoire_labo", 0, 0); eboulis(M, x, z, 1.4, 10, "pharma")
		"atelier":
			match t:
				0: o.call("ph/metal_tool_chest", 0, 0); o.call("ph/tool_cart", 1.2, 0.3, 0.4); o.call("ph/metal_jerrycan", -0.9, 0.4, 0.4, 1.0, 0.0)
				1: for i in 4: o.call("ph/old_tyre", -0.5 + (i % 2) * 0.9, 0.3 * (i / 2), 0, 1.0, 0.0, 0.0)
				2: o.call("ph/portable_generator", 0, 0); o.call("ph/flood_lights", 1.0, 1.0, 0.6); M.lampe(Vector3(x, y + 1.6, z), Color(1.0, 0.86, 0.66), 1.4, 8.0)
				3: o.call("rue/palette", 0, 0, 0, 1.0, 0.0); o.call("ph/wooden_crate_02", 0, 0, 0.1, 1.0, 1.0, 0.16); o.call("ph/hand_truck", 1.4, 0.4, 1.0)
				4: for i in 3: o.call("ph/Barrel_01" if i else "ph/barrel_03", -0.6 + i * 0.7, 0.25 * (i % 2)); o.call("ph/plastic_bottle_gallon", 0.2, 1.0, 0.0, 1.0, 0.0)
				5: o.call("ph/metal_office_desk", 0, 0); o.call("ph/ladder_sectioned_01", 1.5, 0.5); o.call("ph/propane_tank", -1.4, 0.2, 0, 1.0, 0.0)
		"cour":
			match t:
				0, 1: o.call("rue/palette", 0, 0, 0, 1.0, 0.0); for i in 4: o.call("ph/wooden_crate_01", -0.3 + (i % 2) * 0.6, -0.25 + (i / 2) * 0.5, 0.1 * i, 1.0, 1.0 if i == 0 else 0.0, 0.16)
				2: o.call("aero/chariot_bagages", 0, 0); va.call(3, 1.6)
				3: o.call("ph/concrete_road_barrier", 0, 0); o.call("ph/concrete_road_barrier", 1.7, 0.2, 0.2)
				4: o.call("ph/industrial_pastic_container", 0, 0); o.call("ph/trashbag", 1.0, 0.3, 1.0, 1.0, 0.0); o.call("rue/palette_usee", -1.3, 0.3, 0.6, 1.0, 0.0)
				5: o.call("rue/debris", 0, 0, 0, 1.0, 0.0); o.call("ph/metal_trash_can", 1.2, 0.4)
		"parking": 
			if t < 3: va.call(3, 1.2); eboulis(M, x, z, 1.4, 6, "encas")
			else: o.call("ph/concrete_road_barrier" if t == 3 else "ph/trashbag", 0, 0, 0.0, 1.0, -1.0 if t == 3 else 0.0); o.call("rue/cartons", 0.4, 1.2, 0.4, 0.8, 0.0)
		"terrasse":
			match t:
				0: o.call("aero/plante", 0, 0); o.call("aero/plante", 1.2, 0.4, 1.0); o.call("ph/watering_can_metal_01", 0.6, 1.0, 0, 1.0, 0.0)
				1: # un coin repas : table, chaises, vaisselle
					o.call("aero/tables", 0, 0); eboulis(M, x, z, 1.3, 5, "boisson")
				2: o.call("ph/wooden_crate_02", 0, 0); o.call("ph/plastic_crate_02", 0.9, 0.4, 0.4); o.call("ph/plastic_crate_03", 0.8, -0.4, 0.2)
				3: # un lit de camp sous une bâche
					o.call("camp/tente3", 0, 0, 0, 1.0); va.call(2, 1.6)
				4: o.call("ph/painted_wooden_bench", 0, 0); o.call("ph/barrel_03", 1.3, 0.3); M.d.boite_r("lampe_chaude", Vector3(x, y + 0.9, z) + B * Vector3(1.3, 0, 0.3), Vector3(0.14, 0.2, 0.14), a, 7); M.lampe(Vector3(x, y + 1.5, z), Color(1.0, 0.72, 0.42), 1.5, 7.0)
				5: for i in 4: o.call("rue/sac_sable", -1.2 + i * 0.8, 0, 0.05 * i); o.call("ph/plastic_monobloc_chair_01", 0.2, -1.0, 0.4, 1.0, 0.0)
		"nid":
			match t:
				0: o.call("rue/gravats", 0, 0, 0, 0.9, 0.6); o.call("rue/debris", 0.5, 0.8, 0.8, 0.8, 0.0)
				1: o.call("aero/lit", 0, 0); o.call("ph/trashbag", 1.3, 0.3, 0.3, 1.0, 0.0)
				2, 3: o.call("rue/palette_usee", 0, 0, 0, 1.0, 0.0); o.call("ph/wooden_crate_02", 0.2, 0.1, 0.3, 1.0, 0.9, 0.15); o.call("ph/Barrel_01", 1.2, 0.3)
				4: o.call("rue/briques", 0, 0, 0, 0.8, 0.6); va.call(3, 1.5)
				5: o.call("aero/tables", 0, 0, 0.4); eboulis(M, x, z, 1.5, 12, "encas")

const STANDS := [["LOCATION DE VOITURES", "jaune", "#17191a"], ["CHANGE", "bleu", "#f2f0e8"], ["OBJETS TROUVÉS", "blanc", "#1d2326"], ["INFORMATION", "bleu", "#f2f0e8"], ["TAXIS", "jaune", "#17191a"], ["HÔTELS", "rouge", "#f2f0e8"], ["BAGAGES PERDUS", "blanc", "#a5281f"]]
static func _grand(M, x: float, z: float, y: float, genre: String, k: int) -> void:
	var a: float = [0.0, PI / 2, PI, -PI / 2][M.alea.randi() % 4]; var B := Basis(Vector3.UP, a); var o := Vector3(x, y, z)
	match genre:
		"arrivees":
			if k % 5 == 4: totem(M, x, z, a, k, k % 2 == 0); return
			var S: Array = STANDS[k % STANDS.size()]
			M.d.boite_r("platre", o - B.z * 1.3, Vector3(3.8, 2.7, 0.14), a, 7); M.d.boite_r(S[1], o - B.z * 1.22 + Vector3(0, 2.05, 0), Vector3(3.8, 0.55, 0.04), a, 7); M.texte(S[0], o - B.z * 1.19 + Vector3(0, 2.32, 0), a, 0.26, Color(S[2]))
			for e in [-1.9, 1.9]: M.d.boite_r("alu", o + B.x * e - B.z * 0.6, Vector3(0.08, 2.7, 1.5), a, 7)
			M.d.boite_r("bois_clair", o + B.z * 0.7, Vector3(3.4, 1.05, 0.65), a, 7); M.d.boite_r("blanc", o + B.z * 0.7 + Vector3(0, 1.05, 0), Vector3(3.6, 0.05, 0.85), a, 7)
			M.n.boite(Vector2(x - B.z.x * 0.4, z - B.z.z * 0.4), Vector2(3.8, 3.0), a, 2.4)
			affiche(M, o - B.z * 1.21 + B.x * 1.1 + Vector3(0, 1.25, 0), B, 0.8, 1.2, k % 4); affiche(M, o - B.z * 1.21 - B.x * 1.1 + Vector3(0, 1.25, 0), B, 0.8, 1.2, (k + 3) % 8)
			affiche(M, o - B.z * 1.39 + Vector3(0, 1.3, 0), B * Basis(Vector3.UP, PI), 1.24, 1.86, (k + 1) % 4)
			var q := o + B.z * 0.7 + B.x * 0.7; M.o("labo/ordinateur", q.x, q.z, a + PI, 0.7, 0.0, y + 1.1); q = o - B.z * 0.4; M.o("labo/chaise_bureau", q.x, q.z, a + 0.5, 1.0, 0.0)
			for i in 5: papier(M, o + B.z * 0.7 + B.x * M.al(-1.5, 1.5) + Vector3(0, 1.105 + i * 0.001, 0), Basis(Vector3.UP, M.al(0, 6)) * Basis(Vector3.RIGHT, -PI / 2), 0.21, (i + k) % 8)
			if k % 2 == 0: M.lampe(o + Vector3(0, 2.5, 0) + B.z * 0.4, Color(1.0, 0.9, 0.75), 1.3, 6.5, false, 1.0 if k % 6 == 0 else 0.0); M.d.boite_r("lampe", o - B.z * 0.4 + Vector3(0, 2.66, 0), Vector3(2.4, 0.05, 0.16), a, 7)
			M.fouiller(x + B.z.x * 1.4, z + B.z.z * 1.4, "caisse", 0.9) if k % 3 == 0 else null
		"tri": gondole(M, x, z, 0.0 if k % 3 else PI / 2, 7.2, 3.3, ["stock", "stock", "souvenir", "stock"], "", "acier", 0.62)
		"archives": gondole(M, x, z, PI / 2, 6.4, 2.5, ["livres", "stock", "livres", "stock", "livres"], "", "acier", 0.75)
		"nid":
			if k % 2 == 0: gondole(M, x, z, a, 5.6, 2.3, ["stock", "encas", "stock"], "", "acier", 0.3); return
			for i in 5: M.d.boite_r(["plafond", "panneau", "tole"][i % 3], o + Vector3(M.al(-1.6, 1.6), M.al(0.1, 0.9), M.al(-1.6, 1.6)), Vector3(M.al(1.2, 2.6), 0.06, M.al(1.0, 2.0)), M.al(0, 6), 7, M.al(-0.6, 0.6))
			for i in 3: M.d.poutre("rouille", o + Vector3(M.al(-2, 2), 0.05, M.al(-2, 2)), o + Vector3(M.al(-2, 2), M.al(2.0, 4.3), M.al(-2, 2)), 0.1, 0.1)
			M.o("rue/gravats", x, z, a, 1.1, 0.7); M.n.mur(x - 1.6, z - 1.6, x + 1.6, z + 1.6, 1.4)
