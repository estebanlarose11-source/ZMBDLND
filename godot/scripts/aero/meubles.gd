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
		if style in ["blanc", "noir", "acier"]:                       # le rail des prix, et ses étiquettes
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
	M.n.boite(Vector2(x, zz), Vector2(l, 0.86), a, h)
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
			if not m in INTERIEUR: continue
			var B := Basis(Vector3.UP, (0.0 if k == 0 else PI) if hx else (PI / 2 if k == 0 else -PI / 2))
			var c := Vector3((f[1] + f[3]) / 2, f[5], (f[2] + f[4]) / 2) + B.z * e
			M.n = f[0]; _mur(M, c, B, maxf(absf(f[3] - f[1]), absf(f[4] - f[2])), f[6] - f[5], m)
	for v in M.niveaux:
		M.n = v
		for z in v.zones:
			var nom: String = z[4]
			if not (nom.begins_with("terminal") or nom.begins_with("jetee") or nom.begins_with("sous") or nom in ["hotel", "chambres", "satellite", "gare", "depot"]): continue
			if nom.begins_with("terminal") and z[2] - z[0] < 100: continue        # les boutiques, déjà comptées dans le hall
			_sol(M, z, nom)
	for q in M.corps:
		if M.alea.randf() < 0.85: M.n = q.n; tache(M, ["d_sang0", "d_sang1"][M.alea.randi() % 2], q.x + M.al(-0.3, 0.3), q.z + M.al(-0.3, 0.3), M.al(0.7, 1.3), M.al(0, TAU), 0.016)
		if M.alea.randf() < 0.25: tache(M, "d_traine", q.x + M.al(-1, 1), q.z + M.al(-1, 1), 1.4, M.al(0, TAU), 0.015)
	M.n = garde; M.alea.state = alea
	print("AEROPORT décor : %d murs, %d ms" % [M.faces.size(), Time.get_ticks_msec() - t0]); M.faces.clear()

static func _mur(M, c: Vector3, B: Basis, l: float, h: float, m: String) -> void:
	var a := B.get_euler().y; var bas: bool = String(M.n.nom).begins_with("sous"); var hotel: bool = M.n.nom in ["hotel", "chambres"]
	var ici := func(x: float, y: float, z: float) -> Vector3: return c + B * Vector3(x, y, z)
	if hotel:                                                    # boiserie à mi-hauteur, corniche
		M.d.boite_r("bois", ici.call(0, 0, 0.015), Vector3(l, 0.95, 0.03), a); M.d.boite_r("bois", ici.call(0, 0.95, 0.025), Vector3(l, 0.05, 0.06), a, 7); M.d.boite_r("bois", ici.call(0, h - 0.12, 0.03), Vector3(l, 0.12, 0.06), a, 7)
		for i in int(l / 1.2): M.p.boite_r("bois", ici.call(-l / 2 + 0.6 + i * 1.2, 0.14, 0.034), Vector3(0.9, 0.68, 0.012), a, 7)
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
