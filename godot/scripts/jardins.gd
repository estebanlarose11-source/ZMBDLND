class_name Jardins
extends Maisons
## R2 d : les jardins de devant des maisons (plan : data/rues.json, comme maisons.gd).
## Sur la limite de chaque parcelle (2,8 m après la bordure du trottoir) : une clôture de l'un des cinq genres que l'on
## voit dans les lotissements (muret de brique et grille, palissade de planches, haie, grillage, muret enduit), avec ses
## poteaux ou piliers, un portillon devant la porte d'entrée, l'entrée du garage ouverte, des retours le long des côtés,
## des morceaux cassés ou arrachés. Dedans : herbes folles au pied des murs et des clôtures, bacs, chaises, nain de
## jardin, arrosoir, tuyau, climatiseurs sur les murs ; balançoires, toboggans, vélos abandonnés, touffes d'herbe (Sketchfab). Les clôtures sont dans la grille (on ne passe pas au travers).

const Batiments := preload("res://scripts/batiments.gd")
const LOT := 8.8                   # de l'axe de la rue à la limite de la parcelle (6 m de chaussée + 2,8 m de trottoir)
const KINDS := ["muret_grille", "palissade", "haie", "grillage", "muret_enduit"]

## ------------------------------------------------------------------ le plan (sans rien construire)
static var _yards: Array = []

## Les jardins : {horiz (clôture le long de x), line, sgn (vers la maison), lo, hi, depth, door, drive, kind, graine,
## breaks [[a, b]…], ret_lo, ret_hi}.
static func yards() -> Array:
	if not _yards.is_empty():
		return _yards
	for h in plan():
		var y := _yard_of(h)
		var hc := Vector2((h.b[0][0] + h.b[0][2]) * 0.5, (h.b[0][1] + h.b[0][3]) * 0.5)
		if not y.is_empty() and Quartiers.BOURG.grow(-9.0).has_point(hc):
			_yards.append(y)
	# deux jardins voisins sur la même limite : on coupe au milieu, un seul retour entre les deux
	_yards.sort_custom(func(a, b): return [a.horiz, snappedf(a.line, 0.1), a.lo] < [b.horiz, snappedf(b.line, 0.1), b.lo])
	for i in range(1, _yards.size()):
		var p: Dictionary = _yards[i - 1]
		var c: Dictionary = _yards[i]
		if p.horiz != c.horiz or absf(p.line - c.line) > 0.2: continue
		if p.hi > c.lo - 0.4:
			var mid: float = (p.hi + c.lo) * 0.5
			p.hi = mid - 0.05
			c.lo = mid + 0.05
			c.ret_lo = false
	return _yards

static func _nearest(vals: Vector3, v: float, below: bool) -> float:
	var best := INF
	for k in 3:
		var a: float = vals[k]
		if below and a < v and v - a < absf(v - best): best = a
		if not below and a > v and a - v < absf(v - best): best = a
	return best

static func _yard_of(h: Dictionary) -> Dictionary:
	var b0: Array = h.b[0]
	var rue: int = h.rue
	var horiz := rue == 0 or rue == 2
	var line := 0.0
	var dist := 0.0
	var sgn := 1.0
	match rue:
		0:
			var a := _nearest(Rues.AZ, b0[1], true)
			line = a + LOT; dist = b0[1] - line; sgn = 1.0
		2:
			var a := _nearest(Rues.AZ, b0[3], false)
			line = a - LOT; dist = line - b0[3]; sgn = -1.0
		1:
			var a := _nearest(Rues.AX, b0[2], false)
			line = a - LOT; dist = line - b0[2]; sgn = -1.0
		3:
			var a := _nearest(Rues.AX, b0[0], true)
			line = a + LOT; dist = b0[0] - line; sgn = 1.0
	if not is_finite(line) or dist < 1.6 or dist > 12.0:
		return {}
	var lo := INF
	var hi := -INF
	for b in h.b:
		lo = minf(lo, b[0] if horiz else b[1])
		hi = maxf(hi, b[2] if horiz else b[3])
	var mid := (lo + hi) * 0.5
	lo -= 2.5
	hi += 2.5
	for c in [Rues.AX.x, Rues.AX.y, Rues.AX.z] if horiz else [Rues.AZ.x, Rues.AZ.y, Rues.AZ.z]:
		if lo < c + LOT and hi > c - LOT:
			if mid < c: hi = minf(hi, c - LOT)
			else: lo = maxf(lo, c + LOT)
	# la zone d'atterrissage de l'hélicoptère reste dégagée
	var lz: Vector2 = preload("res://scripts/extraction.gd").LZ
	var lz_line := lz.y if horiz else lz.x
	var lz_along := lz.x if horiz else lz.y
	if absf(line - lz_line) < 10.0 or absf(line + sgn * (dist + 4.0) - lz_line) < 10.0 or (lz_line - line) * sgn > 0.0 and (lz_line - line) * sgn < dist + 4.0:
		if lo < lz_along + 10.0 and hi > lz_along - 10.0:
			if mid < lz_along: hi = minf(hi, lz_along - 10.0)
			else: lo = maxf(lo, lz_along + 10.0)
	lo = maxf(lo, Rues.BOX.position.x if horiz else Rues.BOX.position.y)
	hi = minf(hi, Rues.BOX.end.x if horiz else Rues.BOX.end.y)
	if hi - lo < 4.0:
		return {}
	# la porte d'entrée (même calcul que maisons.gd : _openings)
	var Lf: float = (b0[2] - b0[0]) if horiz else (b0[3] - b0[1])
	var n := int(floor((Lf - 1.0) / 2.7))
	var door := (lo + hi) * 0.5
	if n > 0:
		var u := Lf / n * ((n - 1) / 2 + 0.5)
		match rue:
			0: door = b0[2] - u
			1: door = b0[3] - u
			2: door = b0[0] + u
			3: door = b0[1] + u
	# l'entrée du garage
	var drive := -INF
	for i in range(1, h.b.size()):
		var b: Array = h.b[i]
		if (b[2] - b[0]) * (b[3] - b[1]) < 48.0:
			drive = ((b[0] + b[2]) * 0.5) if horiz else ((b[1] + b[3]) * 0.5)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(h.graine) + 7
	var kind := int(h.graine) % KINDS.size()
	var breaks := []
	if kind != 2 and rng.randf() < 0.4:
		var a := rng.randf_range(lo + 0.5, hi - 3.0)
		breaks.append([a, a + rng.randf_range(1.2, 2.8)])
	return {"horiz": horiz, "line": line, "sgn": sgn, "lo": lo, "hi": hi, "depth": dist + rng.randf_range(1.0, 4.0),
		"door": door, "drive": drive, "kind": kind, "graine": int(h.graine), "breaks": breaks, "ret_lo": true, "ret_hi": true,
		"face": dist}

## Les morceaux de clôture d'un jardin : [[a, b (Vector2)], …] sans le portillon, l'entrée du garage ni les brèches.
static func segs(y: Dictionary) -> Array:
	var cuts := [[y.door - 0.6, y.door + 0.6]]
	if is_finite(y.drive): cuts.append([y.drive - 1.6, y.drive + 1.6])
	cuts.append_array(y.breaks)
	var runs := [[y.lo, y.hi]]
	for c in cuts:
		var nxt := []
		for r in runs:
			if c[1] <= r[0] or c[0] >= r[1]: nxt.append(r); continue
			if c[0] - r[0] > 0.3: nxt.append([r[0], c[0]])
			if r[1] - c[1] > 0.3: nxt.append([c[1], r[1]])
		runs = nxt
	var out := []
	for r in runs:
		out.append([_pt(y, r[0], 0.0), _pt(y, r[1], 0.0)])
	for side in [["ret_lo", y.lo], ["ret_hi", y.hi]]:
		if y[side[0]]:
			out.append([_pt(y, side[1], 0.0), _pt(y, side[1], y.depth)])
	return out

## Un point du jardin : « along » le long de la limite, « d » vers la maison.
static func _pt(y: Dictionary, along: float, d: float) -> Vector2:
	var l: float = y.line + y.sgn * d
	return Vector2(along, l) if y.horiz else Vector2(l, along)

## Les poteaux électriques en bois le long des rues de la partie jouable (du côté sans lampadaire), par lignes :
## [[Vector3 pied, Vector3 sens de la ligne], …] ; les câbles vont d'un poteau au suivant de la même ligne.
static var _poles: Array = []
static func poles() -> Array:
	if not _poles.is_empty(): return _poles
	var play: Array = preload("res://scripts/act2.gd").PLAY
	for ax in [Rues.AX.x, Rues.AX.y, Rues.AX.z]:
		var line := []
		var z := 47.0
		while z < play[3] - 2.0:
			var near := false
			for c in [Rues.AZ.x, Rues.AZ.y, Rues.AZ.z]:
				if absf(z - c) < 9.5: near = true
			if not near and absf(z - 116.5) > 2.0:
				line.append([Vector3(ax + 6.6, 0, z), Vector3(0, 0, 1)])
			z += 30.0
		_poles.append(line)
	for az in [Rues.AZ.x, Rues.AZ.y, Rues.AZ.z]:
		var line := []
		var x := -18.0
		while x < play[2] - 2.0:
			var near := false
			for c in [Rues.AX.x, Rues.AX.y, Rues.AX.z]:
				if absf(x - c) < 9.5: near = true
			if not near:
				line.append([Vector3(x, 0, az - 6.6), Vector3(1, 0, 0)])
			x += 32.0
		_poles.append(line)
	return _poles

## Dans la grille : les clôtures sont des murs (après Act2.stamp_city ; les vieux murets du modèle sont enlevés).
static func stamp() -> void:
	for y in yards():
		for s in segs(y):
			var a: Vector2 = s[0]
			var b: Vector2 = s[1]
			var n := int(ceil(a.distance_to(b) / 0.4)) + 1
			for k in n + 1:
				var p := a.lerp(b, float(k) / n)
				var c := Grid.cell_at(p.x, p.y)
				if c >= 0 and Grid.zone_of[c] == "ville":
					Grid.solid[c] = maxf(Grid.solid[c], 1.3)
					Grid.mat[c] = Grid.M_BOIS
	for line in poles():
		for pl in line:
			var c := Grid.cell_at(pl[0].x, pl[0].z)
			if c >= 0 and Grid.zone_of[c] == "ville" and Grid.solid[c] < 0.3:
				Grid.add_post(pl[0].x, pl[0].z, 0.16)     # E3 : on se heurte au poteau, pas à toute sa case
				Grid.solid[c] = 6.0
				Grid.mat[c] = Grid.M_BOIS        # poteau électrique en bois

## ------------------------------------------------------------------ la construction
var _multi := {}                      # [modèle, pièce, ancre] (en texte) → transformations
var _grass := []                      # touffes d'herbe : [Transform3D, couleur (case de l'atlas, sécheresse)]
var _chain: Material

var _lots := {}                       # les vrais modèles Sketchfab : id → transformations
func _poses(id: String, xf: Transform3D) -> void:
	if not _lots.has(id): _lots[id] = []
	_lots[id].append(xf)

func _add(model: String, part_: String, anchor: Vector3, xf: Transform3D) -> void:
	var k := model + "|" + part_ + "|" + var_to_str(anchor)
	if not _multi.has(k): _multi[k] = []
	_multi[k].append(xf)

func build(level: Node3D, quality: int) -> void:
	L = level
	var cm := StandardMaterial3D.new()
	cm.albedo_texture = G.act2._chain_tex() if G.act2 else null
	cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	cm.alpha_scissor_threshold = 0.4
	cm.cull_mode = BaseMaterial3D.CULL_DISABLED
	cm.metallic = 0.7
	cm.roughness = 0.5
	cm.albedo_color = Color(0.85, 0.85, 0.8)
	_chain = cm
	var gmesh: ArrayMesh = null
	if G.act2 and G.act2.nature:
		gmesh = G.act2.nature._grass_mesh()
		var gmat := ShaderMaterial.new()
		gmat.shader = load("res://shaders/herbe.gdshader")
		gmat.set_shader_parameter("atlas", load("res://assets/nature/herbe_col.webp"))
		gmat.set_shader_parameter("fade_far", 50.0)
		gmesh.surface_set_material(0, gmat)
	var groups := {}
	for y in yards():
		var key := Vector2i(int(floor((y.lo + 110.0) / 70.0)) if y.horiz else int(floor((y.line + 110.0) / 70.0)),
			int(floor((y.line - 17.0) / 70.0)) if y.horiz else int(floor((y.lo - 17.0) / 70.0)))
		if not groups.has(key): groups[key] = []
		groups[key].append(y)
	for key in groups:
		_st = {}
		kb = Kit.Batch.new()
		_multi = {}
		_grass = []
		var node := Node3D.new()
		node.name = "Jardins_%d_%d" % [key.x, key.y]
		add_child(node)
		for y in groups[key]:
			_yard(y, quality, node)
			count += 1
		var am := ArrayMesh.new()
		for m in _st:
			var st: SurfaceTool = _st[m]
			st.generate_tangents()
			st.commit(am)
			am.surface_set_material(am.get_surface_count() - 1, m)
		var mi := MeshInstance3D.new()
		mi.name = "Clotures"
		mi.mesh = am
		node.add_child(mi)
		kb.commit(node, "Kit")
		if gmesh and not _grass.is_empty():
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = gmesh
			mm.instance_count = _grass.size()
			for i in _grass.size():
				mm.set_instance_transform(i, _grass[i][0])
				mm.set_instance_custom_data(i, _grass[i][1])
			var gi := MultiMeshInstance3D.new()
			gi.name = "Herbes"
			gi.multimesh = mm
			gi.visibility_range_end = 68.0
			gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(gi)
		Modeles.lots(node, _lots, 150.0)
		for k in _multi:
			var p: PackedStringArray = k.split("|")
			var small := p[0].begins_with("jardin/") or p[0] == "vivant/feuilles" or p[0].contains("weed") or p[0].contains("grass") or p[0].contains("nettle") or p[0].contains("dandelion") \
				or p[0].contains("celandine") or p[0].contains("periwinkle") or p[0].contains("moss")
			Kit.multi(node, Kit.part(p[0], p[1], str_to_var(p[2])), _multi[k], 45.0 if small else 160.0, not small)
	_street(quality, gmesh)
	print("JARDINS %d clôturés" % count)

func _yard(y: Dictionary, quality: int, node: Node3D) -> void:
	rng.seed = int(y.graine) + 11
	var kind: String = KINDS[y.kind]
	var tint := Color(STYLES[int(y.graine) % STYLES.size()].teintes[0])
	for s in segs(y):
		var a := Vector3(s[0].x, G0, s[0].y)
		var b := Vector3(s[1].x, G0, s[1].y)
		if a.distance_to(b) < 0.3: continue
		match kind:
			"muret_grille": _muret(a, b, 0.6, "maison_brique", Color(0.92, 0.88, 0.85), true)
			"muret_enduit": _muret(a, b, rng.randf_range(0.9, 1.2), "maison_enduit", tint, false)
			"palissade": _palissade(a, b)
			"haie": _haie(a, b)
			"grillage": _grillage(a, b)
	# le portillon devant la porte
	var g0 := _pt(y, y.door - 0.6, 0.0)
	var g1 := _pt(y, y.door + 0.6, 0.0)
	_portillon(Vector3(g0.x, G0, g0.y), Vector3(g1.x, G0, g1.y), kind, y)
	# des herbes folles au pied des clôtures, une allée dallée jusqu'à la porte, des objets
	for s in segs(y):
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		var n := int(a.distance_to(b) / (1.4 if quality >= 1 else 2.6))
		for k in n:
			var p := a.lerp(b, rng.randf())
			var off := Vector2(rng.randf_range(-0.35, 0.35), rng.randf_range(-0.35, 0.35))
			_weed(Vector3(p.x + off.x, G0, p.y + off.y))
	# le long de la façade (là où la tondeuse ne passe plus)
	var f0 := _pt(y, y.lo + 2.5, y.face - 0.3)
	var f1 := _pt(y, y.hi - 2.5, y.face - 0.3)
	for k in int(f0.distance_to(f1) / 1.6):
		var p := f0.lerp(f1, rng.randf())
		_weed(Vector3(p.x, G0, p.y))
	_objects(y)

## Une touffe d'herbe sauvage (les mêmes herbes sèches que la vallée, nature.gd), parfois un petit buisson.
func _weed(p: Vector3) -> void:
	# vraies touffes (Sketchfab, tools/sketchfab/liste.mjs) : herbe verte, herbe sèche, mauvaise herbe à larges feuilles
	if Cat.has("jardin/touffe_verte") and rng.randf() < 0.3:
		var id: String = ["jardin/touffe_verte", "jardin/touffe_seche", "jardin/mauvaise_herbe"][rng.randi() % 3]
		var s := rng.randf_range(0.8, 1.5)
		_add(id, "", Vector3(0.5, 0, 0.5), Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), p))
		return
	if rng.randf() < 0.12:
		var s := rng.randf_range(0.3, 0.55)
		_add("ph/shrub_02", ["shrub_02_a", "shrub_02_b", "shrub_02_d"][rng.randi() % 3], Vector3(0.5, 0, 0.5),
			Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), p))
		return
	var s := rng.randf_range(0.7, 1.4)
	var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.3), s))
	_grass.append([Transform3D(b, p), Color((rng.randi() % 4) / 4.0, rng.randf_range(0.5, 1.0), 0.0, 0.0)])

## Muret (brique ou enduit) avec chaperon de béton ; une grille de fer peint par-dessus, piliers aux bouts.
func _muret(a: Vector3, b: Vector3, hh: float, mat: String, tint: Color, grille: bool) -> void:
	var t := (b - a).normalized()
	var Lm := a.distance_to(b)
	var bx := Basis(t, Vector3.UP, t.cross(Vector3.UP))
	var m := _mat(mat)
	var c := (a + b) * 0.5
	slab(m, c + Vector3(0, hh * 0.5, 0), Vector3(Lm * 0.5, hh * 0.5, 0.11), bx, tint)
	slab(_mat("maison_perron"), c + Vector3(0, hh + 0.03, 0), Vector3(Lm * 0.5 + 0.02, 0.03, 0.14), bx, Color(0.95, 0.95, 0.95))
	for e in [a, b]:
		var ph := hh + (0.55 if grille else 0.25)
		slab(m, e + Vector3(0, ph * 0.5, 0), Vector3(0.18, ph * 0.5, 0.18), bx, tint)
		slab(_mat("maison_perron"), e + Vector3(0, ph + 0.04, 0), Vector3(0.22, 0.04, 0.22), bx, Color(0.95, 0.95, 0.95))
	if grille:
		var fer := _mat("jardin_fer")
		var col := Color(0.35, 0.4, 0.36) if rng.randf() < 0.5 else Color(0.22, 0.22, 0.22)
		var y0 := hh + 0.06
		var y1 := hh + 0.82
		slab(fer, c + Vector3(0, y1, 0), Vector3(Lm * 0.5 - 0.18, 0.02, 0.015), bx, col)
		slab(fer, c + Vector3(0, y0 + 0.08, 0), Vector3(Lm * 0.5 - 0.18, 0.02, 0.015), bx, col)
		var k := 0.25
		var bent := rng.randi_range(0, int(Lm / 0.13))
		while k < Lm - 0.25:
			var p := a + t * k
			var bb := bx
			var top := y1 + 0.1
			if absi(int(k / 0.13) - bent) < 2 and rng.randf() < 0.6:
				bb = Basis(t, rng.randf_range(-0.35, 0.35)) * bx      # des barreaux tordus
			slab(fer, p + Vector3(0, (y0 + top) * 0.5, 0), Vector3(0.01, (top - y0) * 0.5, 0.01), bb, col)
			k += 0.13

## Palissade de planches verticales sur deux traverses, poteaux tous les 2 m ; planches qui manquent ou penchent.
func _palissade(a: Vector3, b: Vector3) -> void:
	if Cat.has("rue/cloture"):                             # la vraie clôture de bois (Sketchfab), par panneaux de 2 m
		var tv := (b - a).normalized(); var lv := a.distance_to(b); var nv := maxi(1, roundi(lv / 2.0)); var pas := lv / nv
		for i in nv:
			var pen := rng.randf_range(-0.05, 0.05) if rng.randf() < 0.3 else 0.0
			_poses("rue/cloture", Transform3D(Basis(tv * (pas / 2.0), Vector3.UP, tv.cross(Vector3.UP)) * Basis(Vector3.RIGHT, pen), a + tv * (pas * (i + 0.5))))
		return
	var t := (b - a).normalized()
	var Lm := a.distance_to(b)
	var nrm := t.cross(Vector3.UP)
	var bx := Basis(t, Vector3.UP, nrm)
	var wood := _mat("maison_bois")
	var col: Color = [Color(0.72, 0.68, 0.6), Color(0.55, 0.5, 0.44), Color(0.8, 0.8, 0.76), Color(0.45, 0.52, 0.46)][rng.randi() % 4]
	var hh := rng.randf_range(1.1, 1.5)
	var c := (a + b) * 0.5
	for yy in [0.3, hh - 0.25]:
		slab(wood, c + Vector3(0, yy, 0) - nrm * 0.04, Vector3(Lm * 0.5, 0.04, 0.02), bx, col * 0.85)
	var k := 0.0
	while k <= Lm + 0.01:
		slab(wood, a + t * k + Vector3(0, hh * 0.5 + 0.05, 0) - nrm * 0.08, Vector3(0.045, hh * 0.5 + 0.1, 0.045), bx, col * 0.8)
		k += 2.0
	k = 0.06
	while k < Lm - 0.05:
		var r := rng.randf()
		if r > 0.06:
			var bb := bx
			var top := hh + rng.randf_range(-0.03, 0.03)
			if r < 0.12: bb = Basis(t, rng.randf_range(-0.3, 0.3)) * bx
			slab(wood, a + t * k + Vector3(0, top * 0.5 + 0.04, 0), Vector3(0.055, top * 0.5, 0.011), bb, col * rng.randf_range(0.85, 1.05))
		k += 0.13

## Haie de troènes (buissons Poly Haven serrés), inégale, plus ou moins taillée.
func _haie(a: Vector3, b: Vector3) -> void:
	if Cat.has("rue/haie"):                                # la vraie haie taillée (Sketchfab), par morceaux de 2 m
		var tv := (b - a).normalized(); var lv := a.distance_to(b); var nv := maxi(1, roundi(lv / 1.9)); var pas := lv / nv
		for i in nv:
			var s := 1.0 if rng.randf() < 0.5 else -1.0      # retournée une fois sur deux : pas deux morceaux pareils
			_poses("rue/haie", Transform3D(Basis(tv * (s * pas / 1.9), Vector3.UP * rng.randf_range(1.1, 1.3), tv.cross(Vector3.UP) * (s * rng.randf_range(0.95, 1.15))), a + tv * (pas * (i + 0.5))))
		return
	var t := (b - a).normalized()
	var Lm := a.distance_to(b)
	var k := 0.3
	while k < Lm:
		var p := a + t * k + t.cross(Vector3.UP) * rng.randf_range(-0.15, 0.15)
		var s := rng.randf_range(0.75, 1.0)
		var part_: String = ["shrub_02_a", "shrub_02_b", "shrub_02_c"][rng.randi() % 3]
		_add("ph/shrub_02", part_, Vector3(0.5, 0, 0.5), Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.85, 1.1), s)), p))
		k += rng.randf_range(0.7, 1.0)

## Grillage simple torsion (le même maillage que le cordon de l'armée), poteaux de fer, panneaux affaissés.
func _grillage(a: Vector3, b: Vector3) -> void:
	var t := (b - a).normalized()
	var Lm := a.distance_to(b)
	var n := maxi(1, int(round(Lm / 2.5)))
	var w := Lm / n
	var z := t.cross(Vector3.UP)
	var bx := Basis(t, Vector3.UP, z)
	var fer := _mat("jardin_fer")
	var hh := 1.5
	for i in n:
		var p0 := a + t * (w * i)
		var p1 := p0 + t * w
		var sag := rng.randf_range(0.0, 0.35) if rng.randf() < 0.25 else 0.0
		var q := [p0 + Vector3(0, 0.03, 0), p1 + Vector3(0, 0.03, 0), p1 + Vector3(0, hh - sag, 0), p0 + Vector3(0, hh, 0)]
		quad(_chain, q, [Vector2(0, hh * 3.0), Vector2(w * 3.0, hh * 3.0), Vector2(w * 3.0, 0), Vector2(0, 0)], z, [Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
		slab(fer, (p0 + p1) * 0.5 + Vector3(0, hh - 0.02, 0), Vector3(w * 0.5, 0.012, 0.012), bx, Color(0.4, 0.42, 0.4))
	for i in n + 1:
		slab(fer, a + t * (w * i) + Vector3(0, (hh + 0.1) * 0.5, 0), Vector3(0.025, (hh + 0.1) * 0.5, 0.025), bx, Color(0.38, 0.42, 0.38))

## Le portillon : deux piliers (sauf la haie), un battant de fer ou de bois, ouvert, fermé ou arraché.
func _portillon(a: Vector3, b: Vector3, kind: String, y: Dictionary) -> void:
	var t := (b - a).normalized()
	var nrm := t.cross(Vector3.UP)
	if nrm.dot(Vector3(0, 0, y.sgn) if y.horiz else Vector3(y.sgn, 0, 0)) < 0.0: nrm = -nrm     # vers la maison
	var bx := Basis(t, Vector3.UP, nrm)
	var pil := _mat("maison_brique" if kind == "muret_grille" else "maison_enduit")
	if kind != "haie" and kind != "grillage":
		for e in [a, b]:
			slab(pil, e + Vector3(0, 0.7, 0), Vector3(0.18, 0.7, 0.18), bx, Color(0.9, 0.88, 0.84))
			slab(_mat("maison_perron"), e + Vector3(0, 1.44, 0), Vector3(0.22, 0.04, 0.22), bx, Color(0.95, 0.95, 0.95))
	var r := rng.randf()
	if r < 0.2: return                                     # arraché
	var ang := 0.0 if r < 0.45 else rng.randf_range(0.5, 1.6)   # fermé ou ouvert (vers la maison)
	var w := a.distance_to(b) - 0.4
	var hinge := a + t * 0.2
	var dirv := (t * cos(ang) + nrm * sin(ang)).normalized()
	var lb := Basis(dirv, Vector3.UP, dirv.cross(Vector3.UP))
	var hh := 1.0
	if kind == "palissade":
		var wood := _mat("maison_bois")
		var k := 0.06
		while k < w:
			slab(wood, hinge + dirv * k + Vector3(0, hh * 0.5 + 0.08, 0), Vector3(0.05, hh * 0.5, 0.012), lb, Color(0.62, 0.58, 0.5))
			k += 0.12
		slab(wood, hinge + dirv * (w * 0.5) + Vector3(0, 0.35, 0), Vector3(w * 0.5, 0.04, 0.02), lb, Color(0.55, 0.5, 0.44))
		return
	var fer := _mat("jardin_fer")
	var col := Color(0.3, 0.33, 0.31)
	for yy in [0.12, hh]:
		slab(fer, hinge + dirv * (w * 0.5) + Vector3(0, yy, 0), Vector3(w * 0.5, 0.02, 0.015), lb, col)
	var k := 0.0
	while k <= w:
		slab(fer, hinge + dirv * k + Vector3(0, (0.12 + hh) * 0.5, 0), Vector3(0.01, (hh - 0.12) * 0.5, 0.01), lb, col)
		k += 0.12

## Ce qui traîne dans le jardin : bacs, chaise de jardin, nain, arrosoir, tuyau, banc, sacs.
func _objects(y: Dictionary) -> void:
	var picks := [["ph/planter_box_01", 0.9], ["ph/planter_box_02", 1.25], ["ph/plastic_monobloc_chair_01", 0.85],
		["ph/garden_gnome", 0.4], ["ph/watering_can_metal_01", 0.45], ["ph/painted_wooden_bench", 1.2], ["ph/trashbag", 0.9],
		["ph/old_tyre", 0.75], ["ph/outdoor_table_chair_set_01", 1.6]]
	var n := rng.randi_range(0, 3)
	for i in n:
		var pk: Array = picks[rng.randi() % picks.size()]
		var along := rng.randf_range(y.lo + 1.2, y.hi - 1.2)
		if absf(along - y.door) < 1.2 or (is_finite(y.drive) and absf(along - y.drive) < 2.0): continue
		var d := rng.randf_range(0.8, maxf(0.9, y.face - 1.0))
		var p := _pt(y, along, d)
		var g := Cat.inst(pk[0])
		if g == null: continue
		var box := _aabb(g)
		var k: float = pk[1] / maxf(maxf(box.size.x, box.size.z), 0.01)
		g.scale = Vector3.ONE * k
		g.rotation.y = rng.randf() * TAU
		if pk[0].contains("chair") and rng.randf() < 0.5:
			g.rotation.z = PI / 2                               # renversée
		g.position = Vector3(p.x, G0 - box.position.y * k, p.y)
		add_child(g)
	# jeux d'enfants (balançoire ou toboggan rouillés) dans les jardins assez profonds ; vélo abandonné dans l'herbe
	if Cat.has("jardin/balancoire") and y.face > 5.5 and rng.randf() < 0.22:
		var along := rng.randf_range(y.lo + 2.5, y.hi - 2.5)
		if absf(along - y.door) > 2.6 and (not is_finite(y.drive) or absf(along - y.drive) > 3.5):
			var swing := rng.randf() < 0.55
			var g := Cat.inst("jardin/balancoire" if swing else "jardin/toboggan")
			var p := _pt(y, along, y.face * 0.55)
			# la balançoire est longue en x, le toboggan en z : les deux parallèles à la clôture
			g.rotation.y = (0.0 if y.horiz == swing else PI / 2) + rng.randf_range(-0.12, 0.12) + (PI if rng.randf() < 0.5 else 0.0)
			g.position = Vector3(p.x, G0, p.y)
			add_child(g)
			var half := Vector2(1.4, 0.8) if swing else Vector2(0.45, 1.6)
			if y.horiz != swing: half = Vector2(half.y, half.x)
			for dx in range(-int(half.x / 0.4), int(half.x / 0.4) + 1):
				for dz in range(-int(half.y / 0.4), int(half.y / 0.4) + 1):
					var c := Grid.cell_at(p.x + dx * 0.4, p.y + dz * 0.4)
					if c >= 0 and Grid.zone_of[c] == "ville": Grid.solid[c] = maxf(Grid.solid[c], 1.2)
	if Cat.has("rue/velo") and rng.randf() < 0.12:
		var along := rng.randf_range(y.lo + 1.5, y.hi - 1.5)
		if absf(along - y.door) > 1.4:
			var v1 := rng.randf() < 0.5 or not Cat.has("rue/velo2")   # velo : long en z ; velo2 : long en x
			var g := Cat.inst("rue/velo" if v1 else "rue/velo2")
			var p := _pt(y, along, rng.randf_range(0.8, maxf(0.9, y.face - 1.2)))
			g.rotation = Vector3(0, rng.randf() * TAU, 0)
			if rng.randf() < 0.7:                       # couché dans l'herbe, sur le flanc
				var roll := PI / 2 * (1.0 if rng.randf() < 0.5 else -1.0) * 0.97
				if v1: g.rotation.z = roll
				else: g.rotation.x = roll
				g.position = Vector3(p.x, G0 + 0.2, p.y)
			else:
				g.position = Vector3(p.x, G0, p.y)
			add_child(g)
	# des feuilles mortes en tapis (vivant/feuilles), le plus souvent au pied de la clôture côté rue
	if Cat.has("vivant/feuilles"):
		for k in rng.randi_range(0, 2):
			var along := rng.randf_range(y.lo + 1.0, y.hi - 1.0)
			var d := rng.randf_range(0.5, 1.4) if rng.randf() < 0.7 else rng.randf_range(1.0, maxf(1.1, y.face - 1.0))
			var p := _pt(y, along, d)
			var sc := rng.randf_range(0.22, 0.38)
			_add("vivant/feuilles", "", Vector3(0.5, 0, 0.5),
				Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * 0.55, sc * rng.randf_range(0.7, 1.0))), Vector3(p.x, G0 - 0.01, p.y)))
	# un climatiseur ou un tuyau d'arrosage sur la façade
	if rng.randf() < 0.45:
		var along := rng.randf_range(y.lo + 3.0, y.hi - 3.0)
		var p := _pt(y, along, y.face - 0.02)
		var face_n := Vector3(0, 0, -y.sgn) if y.horiz else Vector3(-y.sgn, 0, 0)
		var xf := Transform3D(Basis.looking_at(-face_n, Vector3.UP), Vector3(p.x, G0 + 0.6, p.y) + face_n * 0.25)
		if rng.randf() < 0.6:
			_add("ph/exterior_aircon_unit", "exterior_aircon_unit_rusted", Vector3(0.5, 0, 0.5), xf)
		else:
			_add("ph/garden_hose_wall_mounted_01", "", Vector3(0.5, 0, 0.5), Transform3D(xf.basis, Vector3(p.x, G0 + 0.4, p.y) + face_n * 0.12))

func _aabb(n: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var bb: AABB = Kit._chain(n, mi) * (mi as MeshInstance3D).get_aabb()
		box = bb if first else box.merge(bb)
		first = false
	return box

## ------------------------------------------------------------------ la rue
## Poteaux électriques (Poly Haven) et leurs trois câbles qui pendent ; herbes dans les joints des trottoirs, le long des
## bordures et au pied des limites des parcelles.
func _street(quality: int, gmesh: ArrayMesh) -> void:
	var node := Node3D.new()
	node.name = "Rue"
	add_child(node)
	rng.seed = 2026
	var pole := Kit.part("ph/modular_electricity_poles", "preset_02", Vector3(0.5, 0, 0.5))
	var xs := []
	var wires := SurfaceTool.new()
	wires.begin(Mesh.PRIMITIVE_TRIANGLES)
	for line in poles():
		var prev = null
		for pl in line:
			var p: Vector3 = pl[0]
			var dirv: Vector3 = pl[1]
			var c := Grid.cell_at(p.x, p.z)
			if c >= 0 and Grid.solid[c] >= 0.3 and Grid.solid[c] < 5.9:
				prev = null
				continue
			p.y = Rues.floor_y(p.x, p.z)
			# la traverse en travers de la rue (axe x du modèle), un poteau sur six penché
			var b := Basis(dirv.cross(Vector3.UP).normalized(), Vector3.UP, -dirv)
			if b.determinant() < 0.0: b = Basis(-b.x, b.y, b.z)
			if rng.randf() < 0.17: b = Basis(dirv, rng.randf_range(-0.08, 0.08)) * b
			xs.append(Transform3D(b, p))
			var tops := []
			for o in [-0.5, 0.0, 0.5]:
				tops.append(p + b.x * o + Vector3(0, 5.95 if o != 0.0 else 6.05, 0))
			if prev != null and (prev[0] as Vector3).distance_to(tops[0]) < 40.0:
				for k in 3:
					_wire(wires, prev[k], tops[k], 0.012, 0.35 + 0.15 * k)
			prev = tops
	Kit.multi(node, pole, xs, 220.0)
	var wm := MeshInstance3D.new()
	wm.name = "Cables"
	wm.mesh = wires.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.06, 0.06, 0.06)
	mat.roughness = 0.6
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	wm.material_override = mat
	wm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(wm)
	# herbes : bordures des trottoirs et limites des parcelles
	if gmesh == null: return
	_grass = []
	var play: Array = preload("res://scripts/act2.gd").PLAY
	var lines := []
	for ax in [Rues.AX.x, Rues.AX.y, Rues.AX.z]:
		for off in [-6.15, 6.15, -LOT + 0.1, LOT - 0.1]:
			lines.append([Vector2(ax + off, play[1]), Vector2(ax + off, play[3])])
	for az in [Rues.AZ.x, Rues.AZ.y, Rues.AZ.z]:
		for off in [-6.15, 6.15, -LOT + 0.1, LOT - 0.1]:
			lines.append([Vector2(play[0], az + off), Vector2(play[2], az + off)])
	var step := 1.1 if quality >= 1 else 2.2
	for ln in lines:
		var a: Vector2 = ln[0]
		var b: Vector2 = ln[1]
		var n := int(a.distance_to(b) / step)
		for k in n:
			if rng.randf() < 0.45: continue
			var p := a.lerp(b, (k + rng.randf()) / n)
			var c := Grid.cell_at(p.x, p.y)
			if c < 0 or Grid.solid[c] >= 0.3 or Batiments.covers(p.x, p.y, 0.2): continue
			var y := Rues.floor_y(p.x, p.y)
			var s := rng.randf_range(0.5, 1.1)
			_grass.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.7, 1.2), s)), Vector3(p.x, y, p.y)),
				Color((rng.randi() % 4) / 4.0, rng.randf_range(0.6, 1.0), 0.0, 0.0)])
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = gmesh
	mm.instance_count = _grass.size()
	for i in _grass.size():
		mm.set_instance_transform(i, _grass[i][0])
		mm.set_instance_custom_data(i, _grass[i][1])
	var gi := MultiMeshInstance3D.new()
	gi.name = "HerbesRue"
	gi.multimesh = mm
	gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(gi)

## Un câble qui pend entre deux points (chaînette approchée par une parabole), en deux rubans croisés.
func _wire(st: SurfaceTool, a: Vector3, b: Vector3, r: float, sag: float) -> void:
	var n := 12
	var pts := []
	for i in n + 1:
		var t := float(i) / n
		pts.append(a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0))
	var side := (b - a).cross(Vector3.UP).normalized() * r
	for i in n:
		var p0: Vector3 = pts[i]
		var p1: Vector3 = pts[i + 1]
		for o in [side, Vector3(0, r, 0)]:
			for v in [p0 - o, p1 - o, p1 + o, p0 - o, p1 + o, p0 + o]:
				st.set_normal(Vector3.UP)
				st.add_vertex(v)
