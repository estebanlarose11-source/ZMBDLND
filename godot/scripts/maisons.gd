class_name Maisons
extends Node3D
## R2 c : les maisons de la ville, bâties d'après le plan de tools/rues.py (data/rues.json, « plan ») : les emprises de
## l'ancien modèle « Low Poly City v2 » (donc les collisions et les chemins des zombies ne changent pas), refaites aux
## vraies mesures :
##  - murs en brique, enduit (blanc, jaune, fissuré), bardage ou planches, soubassement, saleté au pied des murs ;
##  - vraies ouvertures (embrasures de 20 cm) : fenêtres à cadre et appui, volets battants (ouverts, fermés, de travers)
##    ou volets roulants à moitié baissés, vitres cassées, fenêtres condamnées ; porte d'entrée sur perron ; garage ;
##  - toits à deux pans ou à quatre pans (tuiles ou ardoises), débord, rives, gouttières et descentes (Poly Haven),
##    cheminée.
## Tout est fusionné par matière en quelques maillages (peu d'appels de dessin).

const G0 := Rues.H                  # le sol des parcelles (12 cm au-dessus de la chaussée)
const FL := G0 + 0.36               # le plancher du rez-de-chaussée
const ETAGE := 2.75
const DEPTH := 0.2                  # épaisseur des embrasures
## styles : matière des murs, teintes possibles, volets (battant / roulant), soubassement
const STYLES := [
	{"mur": "maison_enduit", "teintes": ["#ebe5d9", "#e2d6c3", "#d6d9d3", "#eadbc8"], "volet": "battant", "base": true},
	{"mur": "maison_brique", "teintes": ["#ffffff", "#e8ddd6", "#d9cfc8"], "volet": "roulant", "base": false},
	{"mur": "maison_enduit_jaune", "teintes": ["#ffffff", "#f2e7d2", "#e9dcc2"], "volet": "battant", "base": true},
	{"mur": "maison_enduit_use", "teintes": ["#e6dccb", "#d8cdb9", "#cfc6b8"], "volet": "battant", "base": true},
	{"mur": "maison_bardage", "teintes": ["#d9dad6", "#c8ccca", "#e0dbd0"], "volet": "roulant", "base": true},
	{"mur": "maison_planches", "teintes": ["#ffffff", "#f2eee6", "#e6e2da"], "volet": "battant", "base": true},
]
const VOLETS := ["#5f7480", "#4f5f4c", "#7d3b33", "#e8e6df", "#6e6a5e", "#3f5566"]
const PORTES := ["#6b2b24", "#2f4a5a", "#3c4a35", "#e9e5dc", "#4a3b2e", "#565b60"]

var L: Node3D
var rng := RandomNumberGenerator.new()
var _st := {}                       # matière → SurfaceTool (géométrie faite ici, avec couleurs de sommets)
var kb: Kit.Batch
var _gutter := []                   # transformations des gouttières (morceau Poly Haven de 1,51 m)
var _pipe := []                     # descentes (morceau de 1 m)
var _door_mats := {}
var glass_mat: ShaderMaterial
var count := 0
var _noeud: Node3D
var _others := []                   # les autres parties de la maison (pas de fenêtre qui donne dedans)
var reveal_d := DEPTH               # profondeur des embrasures (maison Valcourt : toute l'épaisseur du mur ; 0 : aucune)

## Les emprises (toit de l'ancien modèle compris) : act2._split y retire les maisons de l'ancien modèle.
static var _plan: Array = []
static func plan() -> Array:
	if _plan.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/rues.json"))
		if d != null and d.has("plan"):
			# celles qui seraient sur la rue du Secteur militaire (z = 205) sont retirées
			_plan = d.plan.filter(func(h): return h.b.all(func(b): return b[3] < 199.0))
			for h in _plan:                  # le bowling (bowling.gd) prend un mètre au pignon de sa voisine
				for b in h.b:
					if b[2] > Bowling.X0 - 0.6 and b[0] < Bowling.X0 and b[3] > Bowling.Z0 and b[1] < Bowling.Z1: b[2] = Bowling.X0 - 0.6
	return _plan

static func covers(x: float, z: float, m: float) -> bool:
	for h in plan():
		for b in h.b:
			if x > b[0] - m and x < b[2] + m and z > b[1] - m and z < b[3] + m:
				return true
	return false

func _mat(n: String) -> Material:
	return Bourg.facade(Mat.of(n)) if n in ["maison_brique", "maison_enduit", "maison_enduit_jaune", "maison_enduit_use", "maison_bardage", "maison_planches", "maison_soubassement", "maison_tuiles", "maison_ardoise"] else Mat.of(n)

func _surf(m: Material) -> SurfaceTool:
	if not _st.has(m):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_st[m] = st
	return _st[m]

## Un quadrilatère (p0 p1 p2 p3 dans le sens trigo vu de devant), coordonnées de texture en mètres.
func quad(m: Material, p: Array, uv: Array, n: Vector3, col: Array) -> void:
	var st := _surf(m)
	# Godot : face avant = sens horaire vu de devant
	var order := [0, 1, 2, 0, 2, 3]
	if ((p[1] - p[0]) as Vector3).cross(p[2] - p[0]).dot(n) > 0.0:
		order = [0, 2, 1, 0, 3, 2]
	for k in order:
		st.set_normal(n)
		st.set_uv(uv[k])
		st.set_color(col[k])
		st.add_vertex(p[k])

func tri(m: Material, p: Array, uv: Array, n: Vector3, col: Color) -> void:
	var st := _surf(m)
	var order := [0, 1, 2]
	if ((p[1] - p[0]) as Vector3).cross(p[2] - p[0]).dot(n) > 0.0:
		order = [0, 2, 1]
	for k in order:
		st.set_normal(n)
		st.set_uv(uv[k])
		st.set_color(col)
		st.add_vertex(p[k])

## Pavé texturé (cadres, volets, planches, perron) : centre, demi-tailles, repère.
func slab(m: Material, c: Vector3, h: Vector3, b: Basis, col: Color) -> void:
	var ax := [b.x.normalized(), b.y.normalized(), b.z.normalized()]
	var hs := [h.x, h.y, h.z]
	for f in 6:
		var i: int = f / 2
		var s := 1.0 if f % 2 == 0 else -1.0
		var n: Vector3 = ax[i] * s
		var u: Vector3 = ax[(i + 1) % 3]
		var v: Vector3 = ax[(i + 2) % 3]
		var hu: float = hs[(i + 1) % 3]
		var hv: float = hs[(i + 2) % 3]
		var o: Vector3 = c + n * hs[i]
		if s < 0.0:
			var t := u
			u = v
			v = t
			var th := hu
			hu = hv
			hv = th
		var p := [o - u * hu - v * hv, o + u * hu - v * hv, o + u * hu + v * hv, o - u * hu + v * hv]
		var uv := [Vector2(0, 0), Vector2(2 * hu, 0), Vector2(2 * hu, 2 * hv), Vector2(0, 2 * hv)]
		quad(m, p, uv, n, [col, col, col, col])

## Saleté : sombre au pied du mur, un peu sous le toit.
func _grime(y: float, top: float, base: Color) -> Color:
	var k := lerpf(0.68, 1.0, clampf((y - G0) / 0.9, 0.0, 1.0))
	k *= lerpf(1.0, 0.86, clampf((y - (top - 0.5)) / 0.5, 0.0, 1.0))
	return Color(base.r * k, base.g * k, base.b * k)

## Un mur plat de a à b (vu du dehors : normale « out »), de y0 à y1, percé d'ouvertures [u0, u1, v0, v1] (u le long
## du mur depuis a, v = hauteur), avec leurs embrasures.
func wall(m: Material, a: Vector2, b: Vector2, y0: float, y1: float, out: Vector3, holes: Array, base: Color,
		reveal: Material = null) -> void:
	var dir := (b - a)
	var Lw := dir.length()
	dir /= Lw
	var t3 := Vector3(dir.x, 0, dir.y)
	var us := [0.0, Lw]
	var vs := [y0, y1, G0 + 0.9, y1 - 0.5]
	for h in holes:
		us.append(h[0]); us.append(h[1]); vs.append(h[2]); vs.append(h[3])
	us.sort(); vs.sort()
	var P := func(u: float, v: float) -> Vector3: return Vector3(a.x, 0, a.y) + t3 * u + Vector3(0, v, 0)
	for i in us.size() - 1:
		var ua: float = us[i]; var ub: float = us[i + 1]
		if ub - ua < 0.001: continue
		for j in vs.size() - 1:
			var va: float = vs[j]; var vb: float = vs[j + 1]
			if vb - va < 0.001 or va < y0 - 0.001 or vb > y1 + 0.001: continue
			var cu := (ua + ub) * 0.5; var cv := (va + vb) * 0.5
			var inside := false
			for h in holes:
				if cu > h[0] and cu < h[1] and cv > h[2] and cv < h[3]: inside = true
			if inside: continue
			var p := [P.call(ua, va), P.call(ub, va), P.call(ub, vb), P.call(ua, vb)]
			# u le long de tous les murs de la maison (a.x + a.y : continuité approximative d'un mur à l'autre)
			var u0 := ua + a.x + a.y
			quad(m, p, [Vector2(u0, -va), Vector2(u0 + ub - ua, -va), Vector2(u0 + ub - ua, -vb), Vector2(u0, -vb)], out,
				[_grime(va, y1, base), _grime(va, y1, base), _grime(vb, y1, base), _grime(vb, y1, base)])
	# embrasures (tableaux, linteau, appui intérieur)
	var rm: Material = reveal if reveal else m
	var rd := reveal_d
	var inn := -out * rd
	if rd <= 0.0: return
	for h in holes:
		var A: Vector3 = P.call(h[0], h[2]); var B: Vector3 = P.call(h[1], h[2])
		var C: Vector3 = P.call(h[1], h[3]); var D: Vector3 = P.call(h[0], h[3])
		var bc := _grime(h[2], y1, base) * 0.85
		quad(rm, [A + inn, B + inn, B, A], [Vector2(0, 0), Vector2(h[1] - h[0], 0), Vector2(h[1] - h[0], rd), Vector2(0, rd)], Vector3.UP, [bc, bc, bc, bc])
		quad(rm, [D, C, C + inn, D + inn], [Vector2(0, 0), Vector2(h[1] - h[0], 0), Vector2(h[1] - h[0], rd), Vector2(0, rd)], Vector3.DOWN, [bc * 0.8, bc * 0.8, bc * 0.8, bc * 0.8])
		quad(rm, [A + inn, A, D, D + inn], [Vector2(0, h[2]), Vector2(rd, h[2]), Vector2(rd, h[3]), Vector2(0, h[3])], t3, [bc, bc, bc, bc])
		quad(rm, [B, B + inn, C + inn, C], [Vector2(0, h[2]), Vector2(rd, h[2]), Vector2(rd, h[3]), Vector2(0, h[3])], -t3, [bc, bc, bc, bc])

## ------------------------------------------------------------------ la ville
func build(level: Node3D, quality: int) -> void:
	L = level
	if plan().is_empty():
		return
	glass_mat = ShaderMaterial.new()
	glass_mat.shader = load("res://shaders/vitre.gdshader")
	glass_mat.set_shader_parameter("noise_tex", L.NOISE)
	for c in PORTES:
		var m: StandardMaterial3D = (Mat.of("kit_peinture") as StandardMaterial3D).duplicate()
		m.albedo_color = Color(c)
		_door_mats[c] = m
	# quatre quartiers : chacun son maillage par matière (ce qu'on ne voit pas n'est pas dessiné)
	var groups := {}
	for h in plan():
		var b0: Array = h.b[0]
		var key := Vector2i(int(floor(((b0[0] + b0[2]) * 0.5 + 110.0) / 70.0)), int(floor(((b0[1] + b0[3]) * 0.5 - 17.0) / 70.0)))
		if not groups.has(key): groups[key] = []
		groups[key].append(h)
	for key in groups:
		_st = {}
		kb = Kit.Batch.new()
		_gutter = []
		_pipe = []
		var node := Node3D.new()
		node.name = "Quartier_%d_%d" % [key.x, key.y]
		add_child(node)
		var occ := []
		_noeud = node
		for h in groups[key]:
			_house(h)
			count += 1
			# occlusion : chaque corps de maison est fermé (fenêtres vitrées, volets, planches) : un pavé 25 cm en retrait
			# des murs, du plancher au haut des murs, cache ce qui est derrière la maison
			for i in h.b.size():
				var b: Array = h.b[i]
				var et: int = int(h.et) if i == 0 else 1
				var top := FL + et * ETAGE + 0.15
				if b[2] - b[0] > 1.0 and b[3] - b[1] > 1.0:
					occ.append(AABB(Vector3(b[0] + 0.25, G0, b[1] + 0.25), Vector3(b[2] - b[0] - 0.5, top - G0 - 0.1, b[3] - b[1] - 0.5)))
		Occ.boxes(node, "Occulteurs", occ)
		var am := ArrayMesh.new()
		for m in _st:
			var st: SurfaceTool = _st[m]
			st.generate_tangents()
			st.commit(am)
			am.surface_set_material(am.get_surface_count() - 1, m)
		var mi := MeshInstance3D.new()
		mi.name = "Murs"
		mi.mesh = am
		node.add_child(mi)
		kb.commit(node, "Kit")
		if not _bois.is_empty(): Modeles.multi(node, "bat/porte_bois", _bois, {"vis": 90.0})
		_bois = []
		_pieces(node)
	print("MAISONS %d bâties" % count)

## Gouttières et descentes : morceaux du modèle Poly Haven « modular_metal_gutter », en MultiMesh.
func _pieces(node: Node3D) -> void:
	Kit.multi(node, Kit.part("ph/modular_metal_gutter", "modular_metal_gutter", Vector3(0, 1, 0), true), _gutter)
	Kit.multi(node, Kit.part("ph/modular_metal_gutter", "modular_metal_gutter_section", Vector3(0.5, 0, 0.5), true), _pipe)

## ------------------------------------------------------------------ une maison
func _house(h: Dictionary) -> void:
	rng.seed = int(h.graine)
	var st: Dictionary = STYLES[int(h.style)]
	var wm := _mat(st.mur)
	var tint := Color(st.teintes[rng.randi() % st.teintes.size()])
	var vcol := Color(VOLETS[rng.randi() % VOLETS.size()])
	var pcol: String = PORTES[rng.randi() % PORTES.size()]
	var roof := _mat("maison_ardoise" if h.toit == "ardoise" else "maison_tuiles")
	var rcol := Color(1, 1, 1) * rng.randf_range(0.8, 1.0)
	var boxes: Array = h.b
	var rue: int = h.rue
	for i in boxes.size():
		var b: Array = boxes[i]
		var et: int = int(h.et) if i == 0 else 1
		var top := FL + et * ETAGE + 0.15
		var garage: bool = i > 0 and (b[2] - b[0]) * (b[3] - b[1]) < 48.0
		# une vraie maison photographiée (bourg.gd) ; les annexes étroites et les garages restent bâtis ici
		if minf(b[2] - b[0], b[3] - b[1]) > 5.0 and Bourg.pret() and Bourg.maison(_noeud, b, rue, int(h.graine) + i * 31, G0): continue
		# les 4 faces : [a, b, normale, côté (0 n, 1 e, 2 s, 3 o)]
		var faces := [[Vector2(b[2], b[1]), Vector2(b[0], b[1]), Vector3(0, 0, -1), 0],
			[Vector2(b[2], b[3]), Vector2(b[2], b[1]), Vector3(1, 0, 0), 1],
			[Vector2(b[0], b[3]), Vector2(b[2], b[3]), Vector3(0, 0, 1), 2],
			[Vector2(b[0], b[1]), Vector2(b[0], b[3]), Vector3(-1, 0, 0), 3]]
		for f in faces:
			var a2: Vector2 = f[0]; var b2: Vector2 = f[1]; var out: Vector3 = f[2]
			var Lf := a2.distance_to(b2)
			# face collée à une autre partie : mur plein, sans ouverture
			var stuck := false
			for j in boxes.size():
				if j == i: continue
				var o: Array = boxes[j]
				var mid := (a2 + b2) * 0.5 + Vector2(out.x, out.z) * 0.6
				if mid.x > o[0] and mid.x < o[2] and mid.y > o[1] and mid.y < o[3]: stuck = true
			var holes := []
			_others = []
			for j in boxes.size():
				if j != i: _others.append(boxes[j])
			if not stuck:
				holes = _openings(f, Lf, et, i == 0 and f[3] == rue, garage and f[3] == rue, st, vcol, pcol, top)
			wall(wm, a2, b2, 0.0, top, out, holes, tint)
			if st.base:
				# soubassement : bande d'enduit gris (le bas du mur, 3 cm en saillie)
				var base_m := _mat("maison_soubassement")
				var o3 := out * 0.03
				var A := Vector3(a2.x, 0, a2.y) + o3; var B := Vector3(b2.x, 0, b2.y) + o3
				var yb := FL + 0.12
				var cut := []
				for hl in holes:
					if hl[2] < yb: cut.append(hl)
				_band(base_m, A, B, out, yb, cut)
		_roof(b, top, roof, rcol, tint, wm, i == 0 and rng.randf() < 0.8)

## Bande du soubassement, interrompue aux portes.
func _band(m: Material, A: Vector3, B: Vector3, out: Vector3, yb: float, cut: Array) -> void:
	var t := (B - A).normalized()
	var Lw := A.distance_to(B)
	var segs := [[0.0, Lw]]
	for c in cut:
		var nxt := []
		for s in segs:
			if c[1] <= s[0] or c[0] >= s[1]: nxt.append(s); continue
			if c[0] > s[0]: nxt.append([s[0], c[0]])
			if c[1] < s[1]: nxt.append([c[1], s[1]])
		segs = nxt
	var col := Color(0.92, 0.92, 0.92)
	for s in segs:
		var p0: Vector3 = A + t * s[0]
		var p1: Vector3 = A + t * s[1]
		quad(m, [p0, p1, p1 + Vector3(0, yb, 0), p0 + Vector3(0, yb, 0)],
			[Vector2(s[0], 0), Vector2(s[1], 0), Vector2(s[1], -yb), Vector2(s[0], -yb)], out, [col * 0.8, col * 0.8, col, col])
		# dessus de la bande (3 cm)
		quad(m, [p0 + Vector3(0, yb, 0), p1 + Vector3(0, yb, 0), p1 + Vector3(0, yb, 0) - out * 0.03, p0 + Vector3(0, yb, 0) - out * 0.03],
			[Vector2(s[0], 0), Vector2(s[1], 0), Vector2(s[1], 0.03), Vector2(s[0], 0.03)], Vector3.UP, [col, col, col, col])

## Ouvertures d'une face : fenêtres à chaque étage, porte d'entrée (côté rue du corps principal), garage (annexe).
func _openings(f: Array, Lf: float, et: int, front: bool, garage: bool, st: Dictionary, vcol: Color, pcol: String, top: float) -> Array:
	var holes := []
	var a2: Vector2 = f[0]; var b2: Vector2 = f[1]; var out: Vector3 = f[2]
	var t2 := (b2 - a2) / Lf
	var A := Vector3(a2.x, 0, a2.y)
	var t3 := Vector3(t2.x, 0, t2.y)
	if garage:
		var gw := minf(2.5, Lf - 1.0)
		if gw > 1.8:
			var u0 := (Lf - gw) * 0.5
			holes.append([u0, u0 + gw, G0, G0 + 2.15])
			_garage(A, t3, out, u0, gw)
		return holes
	var n := int(floor((Lf - 1.0) / 2.7)) if front else int(floor((Lf - 1.6) / 4.2))
	if n <= 0:
		return holes
	var sp := Lf / n
	var door_i := (n - 1) / 2 if front else -1
	for e in et:
		var fy := FL + e * ETAGE
		for k in n:
			var cu := sp * (k + 0.5)
			var probe := A + t3 * cu + out * 0.8
			var blocked := false
			for o in _others:
				if probe.x > o[0] - 0.3 and probe.x < o[2] + 0.3 and probe.z > o[1] - 0.3 and probe.z < o[3] + 0.3: blocked = true
			if blocked: continue
			if e == 0 and k == door_i:
				var dw := 0.95
				holes.append([cu - dw * 0.5, cu + dw * 0.5, FL, FL + 2.15])
				_door(A, t3, out, cu, dw, pcol)
				continue
			var ww := 1.2 if st.mur == "maison_brique" else 1.0
			var wh := 1.35 if e == 0 else 1.25
			if not front:
				ww = 0.8
				wh = 1.1
			var sill := fy + 0.95
			if sill + wh > top - 0.25: continue
			holes.append([cu - ww * 0.5, cu + ww * 0.5, sill, sill + wh])
			_window(A, t3, out, cu, ww, sill, wh, st, vcol)
	return holes

func _P(A: Vector3, t3: Vector3, u: float, v: float, d := 0.0, out := Vector3.ZERO) -> Vector3:
	return A + t3 * u + Vector3(0, v, 0) - out * d

## Une fenêtre : appui (kit), cadre et meneau, vitre ; volets battants ou roulant ; parfois cassée ou condamnée.
func _window(A: Vector3, t3: Vector3, out: Vector3, cu: float, ww: float, sill: float, wh: float, st: Dictionary, vcol: Color) -> void:
	var u0 := cu - ww * 0.5; var u1 := cu + ww * 0.5
	var r := rng.randf()
	var state := 0                       # 0 entière, 1 cassée, 2 condamnée
	if r < 0.16: state = 1
	elif r < 0.27: state = 2
	# appui en pierre (kit), dépasse de 5 cm de chaque côté
	kb.run("appui", _P(A, t3, u0 - 0.05, sill), _P(A, t3, u1 + 0.05, sill), out, {"pierre": _mat("maison_perron")})
	# cadre (profilé du kit) au fond de l'embrasure, à 12 cm
	var d := 0.12
	var frame := {"metal": _mat("kit_peinture")}
	kb.place("profil_fenetre", _P(A, t3, u0, sill, d, out), _P(A, t3, u1, sill, d, out), Vector3.UP, out, frame)
	kb.place("profil_fenetre", _P(A, t3, u0, sill + wh, d, out), _P(A, t3, u1, sill + wh, d, out), Vector3.DOWN, out, frame)
	kb.place("profil_fenetre", _P(A, t3, u0, sill, d, out), _P(A, t3, u0, sill + wh, d, out), t3, out, frame)
	kb.place("profil_fenetre", _P(A, t3, u1, sill, d, out), _P(A, t3, u1, sill + wh, d, out), -t3, out, frame)
	if ww >= 0.95:
		kb.place("profil_fenetre", _P(A, t3, cu - 0.03, sill, d, out), _P(A, t3, cu - 0.03, sill + wh, d, out), t3, out, frame, Vector3(1, 1, 0.8))
	# vitre (couleur : r = numéro, g = cassée, b = rideau)
	var gc := Color(rng.randf(), 1.0 if state == 1 else 0.0, 1.0 if rng.randf() < 0.45 else 0.0)
	var p := [_P(A, t3, u0, sill, d + 0.02, out), _P(A, t3, u1, sill, d + 0.02, out), _P(A, t3, u1, sill + wh, d + 0.02, out), _P(A, t3, u0, sill + wh, d + 0.02, out)]
	quad(glass_mat, p, [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], out, [gc, gc, gc, gc])
	if state == 2:
		# planches de contreplaqué clouées en travers
		var ply := _mat("kit_contreplaque")
		var nb := 3 + rng.randi() % 2
		for k in nb:
			var v := sill + wh * (k + 0.5) / nb + rng.randf_range(-0.05, 0.05)
			var c := _P(A, t3, cu, v, -0.02, out)
			var tilt := rng.randf_range(-0.18, 0.18)
			var bx := Basis(out, tilt) * Basis(t3, Vector3.UP, out)
			slab(ply, c, Vector3((ww + 0.3) * 0.5, 0.11, 0.012), bx, Color(1, 1, 1))
		return
	if st.volet == "roulant":
		# coffre au-dessus (dans l'embrasure), lames baissées d'une part de la hauteur, coulisses
		var down := rng.randf_range(0.0, 0.95) if rng.randf() < 0.7 else 1.0
		var rm := _mat("maison_rouleau")
		var vc := Color(0.92, 0.92, 0.9) * rng.randf_range(0.8, 1.0)
		var y1 := sill + wh; var y0 := y1 - wh * down
		var q := [_P(A, t3, u0, y0, 0.05, out), _P(A, t3, u1, y0, 0.05, out), _P(A, t3, u1, y1, 0.05, out), _P(A, t3, u0, y1, 0.05, out)]
		quad(rm, q, [Vector2(u0, y0), Vector2(u1, y0), Vector2(u1, y1), Vector2(u0, y1)], out, [vc, vc, vc, vc])
		var rail := _mat("kit_metal")
		for uu in [u0 + 0.02, u1 - 0.02]:
			slab(rail, _P(A, t3, uu, sill + wh * 0.5, 0.05, out), Vector3(0.02, wh * 0.5, 0.025), Basis(t3, Vector3.UP, out), Color(1, 1, 1))
		return
	# volets battants : ouverts contre le mur, fermés, ou l'un qui pend de travers
	var vm := _mat("maison_volet")
	var vc2 := vcol * rng.randf_range(0.75, 1.0)
	var mode := rng.randf()
	var hw := ww * 0.5 + 0.02
	for s: int in [-1, 1]:
		var hinge_u := u0 if s < 0 else u1
		var ang := 0.0
		if mode < 0.2:
			ang = PI                             # fermé : rabattu devant la fenêtre
		elif mode < 0.32 and s > 0:
			ang = rng.randf_range(0.6, 2.2)      # entrouvert
		var dirv := t3 * s                       # vers l'extérieur de la fenêtre (volet ouvert à plat)
		# rotation autour de la charnière : ang = 0 → à plat contre le mur, PI → devant la vitre
		var along := (dirv * cos(ang) + out * sin(ang)).normalized()
		var c := _P(A, t3, hinge_u, sill + wh * 0.5 + 0.01, -0.03, out) + along * hw * 0.5
		var nrm := along.cross(Vector3.UP).normalized()
		var bx := Basis(along, Vector3.UP, nrm)
		if ang > 0.0 and ang < PI - 0.01 and s > 0 and rng.randf() < 0.5:
			bx = Basis(nrm, rng.randf_range(-0.25, 0.25)) * bx     # une charnière a lâché : il pend de travers
		slab(vm, c, Vector3(hw * 0.5, wh * 0.5 + 0.02, 0.018), bx, vc2)

## La porte d'entrée (kit, couleur de la maison), son chambranle et le perron de béton (deux marches).
var _bois := []                       # les vraies portes de bois, posées en lot
func _door(A: Vector3, t3: Vector3, out: Vector3, cu: float, dw: float, pcol: String) -> void:
	var u0 := cu - dw * 0.5
	var k := Vector3(dw / 0.9, 2.15 / 2.1, 1.0)
	var o := _P(A, t3, u0, FL, 0.1, out)
	var open := rng.randf() < 0.25
	var b := Basis(t3, Vector3.UP, out)
	if open:
		b = Basis(Vector3.UP, 1.3) * b
		if (b * Vector3(0.9, 0, 0)).dot(out) > 0.0: b = Basis(Vector3.UP, -2.6) * b
	# le vestibule derrière (sombre) : on ne voit pas à travers la maison
	var dk := Color(0.09, 0.085, 0.08)
	var vm := _mat("maison_enduit")
	var dd := 1.4
	var p00 := _P(A, t3, u0, FL, 0.1, out)
	var p10 := _P(A, t3, u0 + dw, FL, 0.1, out)
	var top3 := Vector3(0, 2.15, 0)
	var back := -out * dd
	quad(vm, [p00 + back, p10 + back, p10 + back + top3, p00 + back + top3], [Vector2(0, 0), Vector2(1, 0), Vector2(1, 2), Vector2(0, 2)], out, [dk, dk, dk, dk])
	quad(vm, [p00, p00 + back, p00 + back + top3, p00 + top3], [Vector2(0, 0), Vector2(1, 0), Vector2(1, 2), Vector2(0, 2)], t3, [dk, dk, dk, dk])
	quad(vm, [p10 + back, p10, p10 + top3, p10 + back + top3], [Vector2(0, 0), Vector2(1, 0), Vector2(1, 2), Vector2(0, 2)], -t3, [dk, dk, dk, dk])
	quad(vm, [p00 + top3, p10 + top3, p10 + back + top3, p00 + back + top3], [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], Vector3.DOWN, [dk, dk, dk, dk])
	quad(_mat("maison_perron"), [p00, p10, p10 + back, p00 + back], [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], Vector3.UP, [dk, dk, dk, dk])
	var bois := Cat.has("bat/porte_bois") and absi(int(o.x * 3.7 + o.z * 5.3)) % 3 != 0       # deux sur trois : la vraie porte de bois (Sketchfab)
	if bois: _bois.append(Transform3D(b.scaled(k), o) * Modeles.porte("bat/porte_bois"))
	else: kb.add("porte", Transform3D(b.scaled(k), o), {"peinture": _door_mats[pcol]})
	if not open and not bois:
		kb.add("poignee", Transform3D(Basis(t3, Vector3.UP, out), _P(A, t3, u0 + dw - 0.08, FL + 1.0, 0.08, out)))
	# chambranle (dehors, sur le mur)
	var ch := {"peinture": _mat("kit_peinture")}
	kb.place("chambranle", _P(A, t3, u0 - 0.06, FL, 0.0, out), _P(A, t3, u0 - 0.06, FL + 2.2, 0.0, out), t3, out, ch, Vector3(1, 0.85, 0.8))
	kb.place("chambranle", _P(A, t3, u0 + dw + 0.06, FL, 0.0, out), _P(A, t3, u0 + dw + 0.06, FL + 2.2, 0.0, out), -t3, out, ch, Vector3(1, 0.85, 0.8))
	# perron : palier puis marche
	var pm := _mat("maison_perron")
	var c := Color(1, 1, 1)
	var pw := dw + 0.7
	slab(pm, _P(A, t3, cu, FL * 0.5, -0.5, out), Vector3(pw * 0.5, FL * 0.5, 0.5), Basis(t3, Vector3.UP, out), c)
	var hstep := (FL - G0) * 0.5 + G0
	slab(pm, _P(A, t3, cu, hstep * 0.5, -1.15, out), Vector3(pw * 0.5, hstep * 0.5, 0.15), Basis(t3, Vector3.UP, out), c)

## Porte de garage (panneaux de bois peints) au fond de l'ouverture, ou levée à moitié.
func _garage(A: Vector3, t3: Vector3, out: Vector3, u0: float, gw: float) -> void:
	var gm := _mat("maison_garage")
	var up := 0.0 if rng.randf() < 0.65 else rng.randf_range(0.3, 0.8)
	var y0 := G0 + 2.15 * up
	var y1 := G0 + 2.15
	var col := Color(0.95, 0.94, 0.9) * rng.randf_range(0.75, 1.0)
	var q := [_P(A, t3, u0, y0, 0.12, out), _P(A, t3, u0 + gw, y0, 0.12, out), _P(A, t3, u0 + gw, y1, 0.12, out), _P(A, t3, u0, y1, 0.12, out)]
	quad(gm, q, [Vector2(0, 2.15 - (y0 - G0)), Vector2(gw, 2.15 - (y0 - G0)), Vector2(gw, 0), Vector2(0, 0)], out, [col, col, col, col])
	if up > 0.0:
		# dedans : le noir du garage
		var dk := Color(0.05, 0.05, 0.05)
		var bq := [_P(A, t3, u0, G0, 0.6, out), _P(A, t3, u0 + gw, G0, 0.6, out), _P(A, t3, u0 + gw, y0, 0.6, out), _P(A, t3, u0, y0, 0.6, out)]
		quad(_mat("maison_soubassement"), bq, [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], out, [dk, dk, dk, dk])

## Le toit d'une partie : deux pans le long du grand côté (quatre pans si la partie est presque carrée), débord,
## rives, gouttières et descentes ; cheminée sur le corps principal.
func _roof(b: Array, top: float, rm: Material, rcol: Color, wall_col: Color, wm: Material, chimney: bool) -> void:
	var x0: float = b[0]; var z0: float = b[1]; var x1: float = b[2]; var z1: float = b[3]
	var along_x := (x1 - x0) >= (z1 - z0)
	var Lr := (x1 - x0) if along_x else (z1 - z0)
	var w := (z1 - z0) if along_x else (x1 - x0)
	var pitch := deg_to_rad(38.0 if rm == _mat("maison_tuiles") else 42.0)
	var rise := w * 0.5 * tan(pitch)
	var ov := 0.4
	var og := 0.3
	var hip := Lr / w < 1.3
	# repère local : e = le long du faîtage, s = de travers ; centre c
	var e := Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1)
	var s := Vector3(0, 0, 1) if along_x else Vector3(1, 0, 0)
	var c := Vector3((x0 + x1) * 0.5, top, (z0 + z1) * 0.5)
	var hl := Lr * 0.5; var hw := w * 0.5
	var ye := top - ov * tan(pitch)           # bord du débord (plus bas que le haut des murs)
	var yr := top + rise
	var rl := (hl - hw) if hip else hl + og    # demi-longueur du faîtage
	var fasc := _mat("maison_bois")
	var fcol := Color(0.9, 0.88, 0.84) * 0.8
	for sg: float in [-1.0, 1.0]:
		var n := (s * sg * cos(pitch) + Vector3.UP * sin(pitch)).normalized()
		var e0 := c - e * (hl + og) + s * sg * (hw + ov); e0.y = ye
		var e1 := c + e * (hl + og) + s * sg * (hw + ov); e1.y = ye
		var r0 := c - e * rl; r0.y = yr
		var r1 := c + e * rl; r1.y = yr
		var slope := (hw + ov) / cos(pitch)
		var p := [e0, e1, r1, r0] if sg > 0 else [e1, e0, r0, r1]
		var L2 := 2.0 * (hl + og)
		var uv := [Vector2(0, slope), Vector2(L2, slope), Vector2(L2 - (hl + og - rl), 0), Vector2(hl + og - rl, 0)]
		if sg < 0: uv = [Vector2(0, slope), Vector2(L2, slope), Vector2(L2 - (hl + og - rl), 0), Vector2(hl + og - rl, 0)]
		quad(rm, p, uv, n, [rcol, rcol, rcol, rcol])
		# dessous du débord (sous-face) et planche de rive
		var e0w := c - e * (hl + og) + s * sg * hw; e0w.y = top
		var e1w := c + e * (hl + og) + s * sg * hw; e1w.y = top
		var sub := [e1, e0, e0w, e1w] if sg > 0 else [e0, e1, e1w, e0w]
		quad(fasc, sub, [Vector2(0, 0), Vector2(L2, 0), Vector2(L2, ov), Vector2(0, ov)], Vector3.DOWN, [fcol, fcol, fcol, fcol])
		slab(fasc, (e0 + e1) * 0.5 + Vector3(0, -0.08, 0) + s * sg * 0.015, Vector3(hl + og, 0.1, 0.015), Basis(e, Vector3.UP, s * sg), fcol)
		# gouttière le long du bord, descentes aux deux bouts
		var gy := ye - 0.1
		var gl := 2.0 * (hl + og)
		var nseg := int(ceil(gl / 1.51))
		var seg := gl / nseg
		var gz: Vector3 = s * sg
		var gx := e if e.cross(Vector3.UP).dot(gz) > 0.0 else -e
		for k in nseg:
			var a := c - e * (hl + og) + e * (seg * k) + gz * (hw + ov - 0.2)
			if gx != e: a += e * seg
			a.y = ye + 0.02
			_gutter.append(Transform3D(Basis(gx * (seg / 1.511), Vector3.UP, gz * 0.6), a))
		for end: float in [-1.0, 1.0]:
			if rng.randf() < 0.3 and end > 0: continue        # une descente arrachée
			var pp := c + e * end * (hl - 0.25) + s * sg * (hw + 0.1)
			pp.y = G0
			_pipe.append(Transform3D(Basis(Vector3.RIGHT, Vector3.UP * (ye - G0 - 0.05), Vector3.BACK), pp))
	if hip:
		for sg: float in [-1.0, 1.0]:
			var n := (e * sg * cos(pitch) + Vector3.UP * sin(pitch)).normalized()
			var a := c + e * sg * (hl + ov) - s * (hw + ov); a.y = ye
			var bb := c + e * sg * (hl + ov) + s * (hw + ov); bb.y = ye
			var r := c + e * sg * rl; r.y = yr
			var p := [bb, a, r] if sg > 0 else [a, bb, r]
			var wd := 2.0 * (hw + ov)
			tri(rm, p, [Vector2(0, 0), Vector2(wd, 0), Vector2(wd * 0.5, (hl + ov - rl) / cos(pitch))], n, rcol)
	else:
		# pignons : triangles de mur sous les deux pans
		for sg: float in [-1.0, 1.0]:
			var a := c + e * sg * hl - s * hw; a.y = top
			var bb := c + e * sg * hl + s * hw; bb.y = top
			var r := c + e * sg * hl; r.y = yr
			var p := [a, bb, r] if sg > 0 else [bb, a, r]
			var wc := _grime(top + 0.5, top + 10.0, wall_col)
			tri(wm, p, [Vector2(0, 0), Vector2(w, 0), Vector2(w * 0.5, -rise)], e * sg, wc)
			# rives de pignon (planches le long des deux rampants)
			for side: float in [-1.0, 1.0]:
				var lo := c + e * sg * (hl + og) + s * side * (hw + ov); lo.y = ye
				var hi := c + e * sg * (hl + og); hi.y = yr
				var mid := (lo + hi) * 0.5 + Vector3(0, -0.06, 0)
				var dirr := (hi - lo).normalized()
				var nn := e * sg
				slab(fasc, mid, Vector3(lo.distance_to(hi) * 0.5, 0.09, 0.015), Basis(dirr, nn.cross(dirr).normalized() * -sg, nn), fcol)
	if chimney:
		var cc := c + e * rl * rng.randf_range(-0.6, 0.6)
		var ch := _mat("maison_brique")
		var hgt := 1.0 + rise * 0.15
		slab(ch, Vector3(cc.x, yr + hgt * 0.5 - 0.4, cc.z), Vector3(0.3, hgt * 0.5 + 0.4, 0.3), Basis(), Color(0.85, 0.8, 0.78))
		slab(_mat("maison_perron"), Vector3(cc.x, yr + hgt + 0.04, cc.z), Vector3(0.36, 0.04, 0.36), Basis(), Color(0.7, 0.7, 0.7))
