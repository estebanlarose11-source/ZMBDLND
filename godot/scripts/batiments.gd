extends Node3D
## La carte agrandie (étape 14 bis) : les bâtiments où l'on entre, bâtis à la place de pâtés de maisons de la ville.
##  Morceau b · la pharmacie (vitrine brisée, rideau de fer, comptoir, rayons pillés, réserve fermée à clé) et le
##  commissariat (accueil, bureaux, deux cellules, armurerie derrière une porte blindée à code).
## Les clés et le code ouvrent les portes au morceau f (les 8 quêtes) ; pour l'instant elles disent seulement qu'elles
## sont fermées. Un seul niveau par bâtiment ; le dedans (meubles, lumières) n'est dessiné que quand le joueur est près.
## La grille et le dessin viennent de la même description des murs, en cases de 1 m.

const W := 9.0
const LAYER_OUT := 1024
const NEAR := 30.0             # le dedans est dessiné quand le joueur est à moins de NEAR m des murs

## rect = cases x0, z0, x1, z1 (x1 et z1 exclus), murs du tour compris ; h = hauteur sous plafond ; top = hauteur des murs
## dehors. n, s, w, e = ouvertures des murs nord (+z, côté rue), sud, ouest (-x) et est (+x).
## walls = cloisons [axe, rangée, de, à, ouvertures] : axe "z" = mur le long de x sur la rangée z ; axe "x" = le long de z.
## Une ouverture = [de, à, sorte, texte] en cases : door (passage), locked (porte fermée), glass (vitrine), broken (vitrine
## brisée), shutter (rideau de fer baissé), window (fenêtre), barwin (fenêtre à barreaux), boarded (condamnée),
## bars (barreaux de cellule), cellopen (porte de cellule ouverte).
const BUILDINGS := {
	"pharmacie": {"rect": [0, 58, 18, 73], "h": 3.3, "top": 4.5,
		"n": [[1, 7, "shutter"], [8, 10, "door"], [11, 17, "broken"]],
		"s": [[4, 6, "boarded"], [10, 12, "boarded"]], "w": [], "e": [],
		"walls": [["z", 63, 1, 17, [[12, 14, "locked", "RÉSERVE"]]]]},
	"commissariat": {"rect": [-20, 57, -2, 72], "h": 3.3, "top": 7.2,
		"n": [[-18, -15, "barwin"], [-13, -10, "door"], [-7, -4, "barwin"]],
		"s": [[-18, -16, "barwin"], [-8, -6, "barwin"]],
		"w": [[60, 62, "barwin"]], "e": [[58, 60, "barwin"], [62, 64, "barwin"]],
		"walls": [
			["z", 65, -19, -3, [[-13, -10, "door"]]],
			["x", -14, 58, 65, [[61, 63, "door"]]],
			["x", -10, 58, 65, [[58, 59, "bars"], [59, 60, "cellopen"], [60, 65, "bars"]]],
			["z", 61, -9, -3, []],
			["x", -9, 66, 71, [[67, 69, "locked", "ARMURERIE"]]]]},
}
## Portes fermées : [bâtiment, centre (x, z) devant la porte, ce qu'on lit]
const LOCKS := [["pharmacie", Vector2(13.0, 64.4), "Réserve de la pharmacie : fermée à clé"],
	["commissariat", Vector2(-9.9, 68.0), "Armurerie : porte blindée, il faut le code"]]

var L: Node3D
var M := {}
var inn := {}                  # bâtiment -> Node3D du dedans (dessiné seulement de près)
var lights := {}               # bâtiment -> [OmniLight3D, matériau du tube, énergie] qui grésillent
var signs: Array = []          # enseignes lumineuses : [matériau, énergie]
var _prod_t: Array = []        # produits des rayons (un seul MultiMesh par bâtiment)
var _prod_c: Array = []
var _t := 0.0


# ------------------------------------------------------------------ la grille (après Act2.stamp_city)
static func walls_of(b: Dictionary) -> Array:
	var r: Array = b.rect
	var out := [["z", r[3] - 1, r[0], r[2], b.n, -1], ["z", r[1], r[0], r[2], b.s, 1],
		["x", r[0], r[1], r[3], b.w, 1], ["x", r[2] - 1, r[1], r[3], b.e, -1]]
	for wl in b.walls:
		out.append([wl[0], wl[1], wl[2], wl[3], wl[4], 0])
	return out

static func stamp() -> void:
	for id in BUILDINGS:
		var b: Dictionary = BUILDINGS[id]
		var r: Array = b.rect
		for z in range(r[1], r[3]):
			for x in range(r[0], r[2]):
				var c := Grid.cell_at(x + 0.5, z + 0.5)
				if c >= 0: Grid.solid[c] = 0.0
		for wl in walls_of(b):
			for k in range(wl[2], wl[3]):
				var open := false
				for h in wl[4]:
					if k >= h[0] and k < h[1] and (h[2] == "door" or h[2] == "cellopen"): open = true
				var c := Grid.cell_at((k if wl[0] == "z" else wl[1]) + 0.5, (wl[1] if wl[0] == "z" else k) + 0.5)
				if c >= 0: Grid.solid[c] = 0.0 if open else W

## Le sol est-il couvert ici ? (nature.gd : pas d'herbe dedans ; act2.gd : maisons de la ville retirées sous les bâtiments)
static func covers(x: float, z: float, m := 0.2) -> bool:
	for id in BUILDINGS:
		var r: Array = BUILDINGS[id].rect
		if x > r[0] - m and x < r[2] + m and z > r[1] - m and z < r[3] + m: return true
	return false


# ------------------------------------------------------------------ outils de construction
func _mi(mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var m := MeshInstance3D.new(); m.mesh = mesh; m.material_override = mat; m.position = pos; m.rotation = rot
	(parent if parent else self).add_child(m)
	return m

func _box(sx: float, sy: float, sz: float) -> BoxMesh:
	var b := BoxMesh.new(); b.size = Vector3(maxf(sx, 0.001), maxf(sy, 0.001), maxf(sz, 0.001)); return b

func _slab(a: Vector3, b: Vector3, mat: Material, parent: Node3D = null) -> MeshInstance3D:
	return _mi(_box(absf(b.x - a.x), absf(b.y - a.y), absf(b.z - a.z)), mat, (a + b) / 2.0, Vector3.ZERO, parent)

## Un pavé dans le repère d'un mur : rangée [lo, hi], le long du mur [s0, s1], hauteur [y0, y1].
func _piece(axis: String, lo: float, hi: float, s0: float, s1: float, y0: float, y1: float, mat: Material, parent: Node3D) -> MeshInstance3D:
	if s1 - s0 < 0.01 or y1 - y0 < 0.01: return null
	if axis == "z": return _slab(Vector3(s0, y0, lo), Vector3(s1, y1, hi), mat, parent)
	return _slab(Vector3(lo, y0, s0), Vector3(hi, y1, s1), mat, parent)

func _at(axis: String, line: float, s: float, y: float) -> Vector3:
	return Vector3(s, y, line) if axis == "z" else Vector3(line, y, s)

func _world(m: StandardMaterial3D, k: float) -> StandardMaterial3D:
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * k
	return m

func _plain(col: Color, rough := 0.8, metal := 0.0, e := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col; m.roughness = rough; m.metallic = metal
	if metal == 0.0: m.metallic_specular = 0.15     # couleurs unies : sans ça, elles reflètent le ciel et pâlissent
	if e > 0.0:
		m.emission_enabled = true; m.emission = col; m.emission_energy_multiplier = e
	return m

func _text(t: String, size: int, col: Color, pos: Vector3, ry: float, parent: Node3D, outline := 0) -> Label3D:
	var lb: Label3D = L.label(t, size, col)
	if outline > 0:
		lb.outline_size = outline
		lb.outline_modulate = Color(0, 0, 0, 0.75)
	lb.position = pos; lb.rotation.y = ry
	parent.add_child(lb)
	return lb

## Un modèle du décor à la taille voulue ; block : il bloque le passage (hauteur du modèle).
func _prop(name: String, size: Vector3, at: Vector3, ry: float, parent: Node3D, block := false) -> Node3D:
	var n: Node3D = L.fit(name, size.x, size.y, size.z)
	n.position = at; n.rotation.y = ry
	parent.add_child(n)
	if block: _block(at, size, ry)
	return n

## Bloque les cases sous un rectangle posé au sol (centre, taille, rotation d'un quart de tour près).
func _block(at: Vector3, size: Vector3, ry: float) -> void:
	var sx := size.x; var sz := size.z
	if absf(sin(ry)) > 0.7: sx = size.z; sz = size.x
	L.block(at.x - sx / 2.0 + 0.2, at.z - sz / 2.0 + 0.2, at.x + sx / 2.0 - 0.2, at.z + sz / 2.0 - 0.2, maxf(size.y + at.y, 0.9))

func _multi(mesh: Mesh, mat: Material, xf: Array, cols: Array, parent: Node3D) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = cols.size() > 0
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
		if mm.use_colors: mm.set_instance_color(i, cols[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	parent.add_child(mi)
	return mi


# ------------------------------------------------------------------ construction
func build() -> void:
	L = G.level
	# dedans, la lumière du ciel entre partout en « PC léger » : matières assombries (comme la maison de Valcourt)
	M.pharma_ext = _world(L.pbr("PaintedPlaster017", {"color": "#6f685d"}), 0.45)
	M.pharma_in = _world(L.pbr("PaintedPlaster017", {"color": "#5e6058"}), 0.5)
	M.pharma_floor = _world(L.pbr("Tiles040", {"color": "#8b8d88"}), 0.45)
	M.police_ext = _world(L.pbr("concrete_wall_006", {"color": "#a7abb0"}), 0.3)
	M.police_in = _world(L.pbr("PaintedPlaster017", {"color": "#4f555c"}), 0.5)
	M.police_floor = _world(L.pbr("floor_tiles_06", {"color": "#77746f"}), 0.4)
	M.ceiling = _world(L.pbr("OfficeCeiling003", {"color": "#5f5f5b"}), 0.4)
	M.roof = _world(L.pbr("concrete_floor_worn_001", {"color": "#6c6c68"}), 0.3)
	M.base = _world(L.pbr("concrete_wall_006", {"color": "#6d6a66"}), 0.5)
	M.shutter = _world(L.pbr("painted_metal_shutter", {"metal": 1.0, "color": "#6d7375"}), 0.5)
	M.door = _world(L.pbr("painted_metal_shutter", {"metal": 1.0, "color": "#5d6a73"}), 0.5)
	M.plank = _world(L.pbr("weathered_plank_siding", {"color": "#9e9385"}), 0.5)
	M.frame = _plain(Color("#25292c"), 0.5, 0.7)
	M.steel = _plain(Color("#5b6064"), 0.45, 0.8)
	M.bars = _plain(Color("#3b3f42"), 0.55, 0.9)
	M.dark = _plain(Color(0.02, 0.022, 0.025), 0.75)
	M.glass = _plain(Color(0.55, 0.66, 0.7, 0.2), 0.08, 0.4)
	M.glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	M.glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	M.white = _plain(Color("#7e817c"), 0.65)
	M.green = _plain(Color("#0a3a1a"), 0.8)
	M.blue = _plain(Color("#172f63"), 0.6)
	M.wood = _world(L.pbr("weathered_plank_siding", {"color": "#6e5a44"}), 0.7)
	M.concrete = _world(L.pbr("concrete_wall_006", {"color": "#7c7a76"}), 0.5)
	M.prod = StandardMaterial3D.new()
	M.prod.vertex_color_use_as_albedo = true
	M.prod.roughness = 0.6
	M.tube = _plain(Color(0.85, 0.95, 0.9), 0.3, 0.0, 2.5)
	M.tube_off = _plain(Color(0.3, 0.32, 0.32), 0.3)
	M.cross = _plain(Color("#2bd65a"), 0.4, 0.0, 3.0)
	M.police_sign = _plain(Color("#14308a"), 0.8, 0.0, 0.9)
	M.led_r = _plain(Color("#ff3020"), 0.4, 0.0, 5.0)
	# OpenGL (« PC léger ») : les grandes façades plates se couvrent de rayures d'ombre du soleil ; elles n'en reçoivent pas
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		for k in ["pharma_ext", "police_ext", "base", "shutter", "green", "police_sign", "roof", "plank"]:
			M[k].disable_receive_shadows = true
	for id in BUILDINGS:
		var g := Node3D.new(); g.name = id.capitalize(); add_child(g)
		var gi := Node3D.new(); gi.name = "Murs"; g.add_child(gi)
		var d := Node3D.new(); d.name = "Dedans"; g.add_child(d)
		inn[id] = d
		_shell(id, g, gi)
	_pharmacie(inn.pharmacie, get_node("Pharmacie"))
	_commissariat(inn.commissariat, get_node("Commissariat"))
	# dehors : façades éclairées par le soleil ; dedans (murs intérieurs, sol, plafond, meubles) : pas de soleil, seulement
	# le ciel atténué, les tubes et la lampe du joueur (comme les salles du complexe)
	for mi in find_children("*", "GeometryInstance3D", true, false):
		var dedans := false
		var n: Node = mi.get_parent()
		while n and n != self:
			if n.name == "Murs" or n.name == "Dedans": dedans = true
			n = n.get_parent()
		mi.layers = 1 if dedans else 1 | LAYER_OUT

## Murs, sol, plafond, toit d'un bâtiment.
func _shell(id: String, g: Node3D, gi: Node3D) -> void:
	var b: Dictionary = BUILDINGS[id]
	var r: Array = b.rect
	var ext: Material = M.pharma_ext if id == "pharmacie" else M.police_ext
	var inm: Material = M.pharma_in if id == "pharmacie" else M.police_in
	var flo: Material = M.pharma_floor if id == "pharmacie" else M.police_floor
	var H: float = b.h
	var top: float = b.top
	for wl in walls_of(b):
		_wall(g, gi, wl, ext if wl[5] != 0 else inm, inm, H, top if wl[5] != 0 else H, top > H + 2.5)
	var x0: float = r[0]; var x1: float = r[2]; var z0: float = r[1]; var z1: float = r[3]
	_slab(Vector3(x0 + 0.2, -0.06, z0 + 0.2), Vector3(x1 - 0.2, 0.02, z1 - 0.2), flo, gi)
	_slab(Vector3(x0 + 0.8, H, z0 + 0.8), Vector3(x1 - 0.8, H + 0.06, z1 - 0.8), M.ceiling, gi)
	_slab(Vector3(x0 + 0.2, top - 0.15, z0 + 0.2), Vector3(x1 - 0.2, top - 0.05, z1 - 0.2), M.roof, g)
	# couvertine en haut des murs
	for e in [[x0 + 0.1, z0 + 0.1, x1 - 0.1, z0 + 0.9], [x0 + 0.1, z1 - 0.9, x1 - 0.1, z1 - 0.1],
			[x0 + 0.1, z0 + 0.1, x0 + 0.9, z1 - 0.1], [x1 - 0.9, z0 + 0.1, x1 - 0.1, z1 - 0.1]]:
		_slab(Vector3(e[0], top, e[1]), Vector3(e[2], top + 0.12, e[3]), M.base, g)

## Un mur et ses ouvertures. wl = [axe, rangée, de, à, ouvertures, côté du dedans (-1, 1, 0 = cloison)].
func _wall(go: Node3D, gi: Node3D, wl: Array, mat: Material, inm: Material, H: float, top: float, upper: bool) -> void:
	var axis: String = wl[0]
	var line: float = wl[1]
	var inner: int = wl[5]
	var ext := inner != 0
	var g := go if ext else gi            # les cloisons sont dedans
	var lo := line + (0.2 if ext else 0.35)
	var hi := line + (0.8 if ext else 0.65)
	var mid := line + 0.5
	var s_lo: float = float(wl[2]) + (0.2 if ext else -0.35)
	var s_hi: float = float(wl[3]) - (0.2 if ext else -0.35)
	var outer := hi if inner < 0 else lo          # face dehors
	var osign := 1.0 if inner < 0 else -1.0
	var holes: Array = wl[4].duplicate()
	holes.sort_custom(func(a, b): return a[0] < b[0])
	var s := s_lo
	var runs := []
	for h in holes:
		runs.append([s, float(h[0])])
		s = float(h[1])
	runs.append([s, s_hi])
	for rn in runs:
		_piece(axis, lo, hi, rn[0], rn[1], 0.0, top, mat, g)
		if ext:
			# plâtre côté dedans, soubassement côté rue
			var a0 := maxf(rn[0], float(wl[2]) + 0.8); var a1 := minf(rn[1], float(wl[3]) - 0.8)
			_inner(gi, axis, lo, hi, inner, a0, a1, 0.0, H, inm)
			_piece(axis, minf(outer, outer + osign * 0.05), maxf(outer, outer + osign * 0.05), rn[0], rn[1], 0.0, 0.45, M.base, g)
	for h in holes:
		if ext:
			# plâtre dedans autour de l'ouverture (allège et linteau)
			var k := str(h[2])
			var y0 := 0.0 if k in ["door", "locked"] else (0.45 if k in ["glass", "broken", "shutter"] else 1.0)
			var y1 := 2.3 if k in ["door", "locked"] else (2.7 if k in ["glass", "broken", "shutter"] else 2.2)
			_inner(gi, axis, lo, hi, inner, float(h[0]), float(h[1]), 0.0, y0, inm)
			_inner(gi, axis, lo, hi, inner, float(h[0]), float(h[1]), y1, H, inm)
		_opening(g, gi, axis, lo, hi, mid, outer, osign, float(h[0]), float(h[1]), str(h[2]), str(h[3]) if h.size() > 3 else "", mat, H, top, ext)
	# fenêtres de l'étage (dessinées sur la façade : le bâtiment n'a qu'un niveau où l'on entre)
	if upper and ext:
		var k := s_lo + 1.7
		while k < s_hi - 1.3:
			var c := _at(axis, outer + osign * 0.03, k, H + 1.75)
			var w := _mi(_box(1.25, 1.5, 0.05) if axis == "z" else _box(0.05, 1.5, 1.25), M.dark, c, Vector3.ZERO, g)
			w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_mi(_box(1.45, 0.08, 0.16) if axis == "z" else _box(0.16, 0.08, 1.45), M.base, c + Vector3(0, -0.79, 0), Vector3.ZERO, g)
			for t in [-0.65, 0.65]:
				_mi(_box(0.07, 1.5, 0.08) if axis == "z" else _box(0.08, 1.5, 0.07), M.frame, c + _at(axis, 0.0, t, 0.0), Vector3.ZERO, g)
			k += 3.0

## Doublage de plâtre sur la face du dedans d'un mur extérieur.
func _inner(gi: Node3D, axis: String, lo: float, hi: float, inner: int, s0: float, s1: float, y0: float, y1: float, inm: Material) -> void:
	if inner < 0: _piece(axis, lo - 0.02, lo, s0, s1, y0, y1, inm, gi)
	else: _piece(axis, hi, hi + 0.02, s0, s1, y0, y1, inm, gi)

func _opening(g: Node3D, d: Node3D, axis: String, lo: float, hi: float, mid: float, outer: float, osign: float,
		s0: float, s1: float, kind: String, txt: String, mat: Material, H: float, top: float, ext: bool) -> void:
	var len_ := s1 - s0
	var sc := (s0 + s1) / 2.0
	var wt := top
	match kind:
		"door", "locked":
			_piece(axis, lo, hi, s0, s1, 2.3, wt, mat, g)
			for e in [s0, s1 - 0.08]:
				_piece(axis, lo - 0.02, hi + 0.02, e, e + 0.08, 0.0, 2.3, M.frame, g)
			_piece(axis, lo - 0.02, hi + 0.02, s0, s1, 2.22, 2.3, M.frame, g)
			if kind == "locked":
				_piece(axis, mid - 0.03, mid + 0.03, s0 + 0.08, s1 - 0.08, 0.0, 2.22, M.door, g)
				for sd in [-1.0, 1.0]:
					var hp := _at(axis, mid + sd * 0.07, s1 - 0.35, 1.05)
					_mi(_box(0.05, 0.05, 0.05), M.steel, hp, Vector3.ZERO, g)
					var lb := _text(txt, 44, Color("#e6e0cf"), _at(axis, mid + sd * 0.05, sc, 1.75), 0.0, g)
					lb.rotation.y = (0.0 if sd > 0 else PI) if axis == "z" else (PI / 2 if sd > 0 else -PI / 2)
		"glass", "broken", "shutter":
			_piece(axis, lo, hi, s0, s1, 0.0, 0.45, M.base, g)
			_piece(axis, lo, hi, s0, s1, 2.7, wt, mat, g)
			var n := maxi(1, int(ceil(len_ / 2.2)))
			for i in n + 1:
				var e := s0 + len_ * float(i) / float(n)
				_piece(axis, mid - 0.06, mid + 0.06, e - 0.05, e + 0.05, 0.45, 2.7, M.frame, g)
			_piece(axis, mid - 0.06, mid + 0.06, s0, s1, 0.45, 0.52, M.frame, g)
			if kind == "glass":
				_piece(axis, mid - 0.01, mid + 0.01, s0, s1, 0.52, 2.7, M.glass, g)
			elif kind == "broken":
				_shards(g, axis, mid, s0, s1, 0.52, 2.7)
			else:
				# rideau de fer baissé côté rue, son caisson en haut
				var o := outer + osign * 0.12
				_piece(axis, minf(o, o + osign * 0.03), maxf(o, o + osign * 0.03), s0 - 0.05, s1 + 0.05, 0.0, 2.75, M.shutter, g)
				_piece(axis, minf(o, o + osign * 0.3), maxf(o, o + osign * 0.3), s0 - 0.1, s1 + 0.1, 2.75, 3.05, M.steel, g)
				_piece(axis, mid - 0.01, mid + 0.01, s0, s1, 0.52, 2.7, M.dark, g)
		"window", "barwin", "boarded":
			_piece(axis, lo, hi, s0, s1, 0.0, 1.0, mat, g)
			_piece(axis, lo, hi, s0, s1, 2.2, wt, mat, g)
			_piece(axis, lo - 0.03, hi + 0.03, s0 - 0.05, s1 + 0.05, 0.94, 1.0, M.base, g)
			_piece(axis, mid - 0.015, mid + 0.015, s0, s1, 1.0, 2.2, M.glass if kind == "window" else M.dark, g)
			for e in [s0, s1 - 0.06]:
				_piece(axis, mid - 0.05, mid + 0.05, e, e + 0.06, 1.0, 2.2, M.frame, g)
			if kind == "barwin":
				var o := outer + osign * 0.06
				var k := s0 + 0.12
				while k < s1 - 0.05:
					_piece(axis, o - 0.02, o + 0.02, k - 0.02, k + 0.02, 1.0, 2.2, M.bars, g)
					k += 0.16
				for y in [1.25, 1.95]:
					_piece(axis, o - 0.02, o + 0.02, s0, s1, y - 0.02, y + 0.02, M.bars, g)
			elif kind == "boarded":
				var o := outer + osign * 0.05
				for b in [[1.3, 0.12], [1.62, -0.08], [1.95, 0.05]]:
					var p := _mi(_box(len_ + 0.4, 0.18, 0.04) if axis == "z" else _box(0.04, 0.18, len_ + 0.4), M.plank, _at(axis, o, sc, b[0]), Vector3.ZERO, g)
					if axis == "z": p.rotation.z = b[1]
					else: p.rotation.x = b[1]
		"bars", "cellopen":
			_piece(axis, mid - 0.06, mid + 0.06, s0, s1, H - 0.12, H, M.bars, g)
			if kind == "bars":
				_bars(g, axis, mid, s0, s1, H)
			else:
				# la porte de la cellule, grande ouverte
				var leaf := Node3D.new()
				leaf.position = _at(axis, mid, s0, 0.0)
				leaf.rotation.y = (-PI / 2 - 1.3) if axis == "x" else 1.3
				g.add_child(leaf)
				_bars(leaf, "z", 0.0, 0.05, len_ - 0.05, 2.25)
				_piece(axis, mid - 0.05, mid + 0.05, s0, s0 + 0.05, 0.0, H, M.bars, g)

## Barreaux de cellule : un seul MultiMesh par grille.
func _bars(g: Node3D, axis: String, mid: float, s0: float, s1: float, h: float) -> void:
	var xf := []
	var k := s0 + 0.08
	while k < s1 - 0.03:
		xf.append(Transform3D(Basis(), _at(axis, mid, k, h / 2.0)))
		k += 0.14
	var rod := _box(0.035, h, 0.035)
	_multi(rod, M.bars, xf, [], g)
	for y in [0.06, 1.1, h - 0.15]:
		var a := _at(axis, mid, s0, y); var b := _at(axis, mid, s1, y)
		_slab(a - Vector3(0.03, 0.03, 0.03), b + Vector3(0.03, 0.03, 0.03), M.bars, g)

## Vitrine brisée : des éclats encore pris dans le cadre, le reste par terre.
func _shards(g: Node3D, axis: String, mid: float, s0: float, s1: float, y0: float, y1: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new(); rng.seed = int(s0 * 13.0 + mid * 7.0)
	var tris := []
	var k := s0
	while k < s1 - 0.3:
		var w := rng.randf_range(0.35, 0.8)
		var e := minf(k + w, s1)
		# en bas : dents de verre ; en haut : pointes qui pendent
		tris.append([Vector2(k, y0), Vector2(e, y0), Vector2(lerpf(k, e, rng.randf_range(0.2, 0.8)), y0 + rng.randf_range(0.15, 0.6))])
		if rng.randf() < 0.75:
			tris.append([Vector2(k, y1), Vector2(e, y1), Vector2(lerpf(k, e, rng.randf_range(0.2, 0.8)), y1 - rng.randf_range(0.2, 0.9))])
		k = e
	tris.append([Vector2(s0, y0), Vector2(s0, y0 + 1.3), Vector2(s0 + 0.5, y0 + 0.4)])
	tris.append([Vector2(s1, y1), Vector2(s1, y1 - 1.1), Vector2(s1 - 0.7, y1)])
	for t in tris:
		for p in t:
			st.set_normal(Vector3(0, 0, 1) if axis == "z" else Vector3(1, 0, 0))
			st.add_vertex(_at(axis, mid, p.x, p.y))
	_mi(st.commit(), M.glass, Vector3.ZERO, Vector3.ZERO, g)
	# éclats au sol, devant et derrière
	var xf := []
	for i in 40:
		var p := _at(axis, mid + rng.randf_range(-1.6, 1.6), rng.randf_range(s0, s1), 0.03)
		var bs := Basis(Vector3.UP, rng.randf() * TAU).rotated(Vector3.RIGHT, rng.randf_range(-0.15, 0.15))
		xf.append(Transform3D(bs.scaled(Vector3.ONE * rng.randf_range(0.5, 1.6)), p))
	_multi(_box(0.12, 0.006, 0.08), M.glass, xf, [], g)


# ------------------------------------------------------------------ meubles communs
## Produits sur une étagère (dans le repère du meuble) : le rayon a été pillé, il en reste par endroits.
func _products(node: Node3D, s0: float, s1: float, y: float, z: float, depth: float, fill: float, rng: RandomNumberGenerator, pal: Array) -> void:
	var k := s0 + 0.08
	while k < s1 - 0.08:
		var w := rng.randf_range(0.08, 0.16)
		if rng.randf() < fill:
			var h := rng.randf_range(0.1, 0.24)
			var dz := rng.randf_range(-depth * 0.3, depth * 0.3)
			var t := Transform3D(Basis(Vector3.UP, rng.randf_range(-0.2, 0.2)).scaled(Vector3(w / 0.12, h / 0.18, rng.randf_range(0.6, 1.0))), Vector3(k, y + h / 2.0, z + dz))
			if rng.randf() < 0.08:         # renversé
				t = Transform3D(Basis(Vector3.FORWARD, PI / 2).rotated(Vector3.UP, rng.randf() * TAU).scaled(Vector3(w / 0.12, h / 0.18, 0.8)), Vector3(k, y + w / 2.0, z + dz))
			_prod_t.append(node.transform * t)
			_prod_c.append(pal[rng.randi() % pal.size()])
		k += w + rng.randf_range(0.01, 0.12)

## Rayon (gondole) : socle, dos, montants, étagères des deux côtés (ou d'un seul contre un mur).
func _gondola(parent: Node3D, at: Vector3, ry: float, length: float, two: bool, fill: float, pal: Array, seed_: int, hgt := 1.65, tilt := 0.0) -> Node3D:
	var n := Node3D.new(); n.position = at; n.rotation = Vector3(tilt, ry, 0.0); parent.add_child(n)
	var rng := RandomNumberGenerator.new(); rng.seed = seed_
	var dep := 0.45
	var zs := [-dep / 2.0 - 0.02, dep / 2.0 + 0.02] if two else [dep / 2.0]
	_mi(_box(length, 0.12, dep * 2.0 if two else dep), M.white, Vector3(0, 0.06, 0 if two else dep / 2.0), Vector3.ZERO, n)
	_mi(_box(length, hgt, 0.05), M.white, Vector3(0, hgt / 2.0, 0), Vector3.ZERO, n)
	for e in [-length / 2.0, length / 2.0]:
		_mi(_box(0.05, hgt, dep * 2.0 if two else dep), M.steel, Vector3(e, hgt / 2.0, 0 if two else dep / 2.0), Vector3.ZERO, n)
	for z in zs:
		var y := 0.12
		while y < hgt - 0.2:
			_mi(_box(length - 0.04, 0.025, dep - 0.04), M.white, Vector3(0, y, z), Vector3.ZERO, n)
			_products(n, -length / 2.0, length / 2.0, y + 0.012, z, dep - 0.1, fill, rng, pal)
			y += 0.36
	return n

## Étagère de métal (réserve) : quatre montants, quatre plateaux, cartons dessus ; at = milieu du bord arrière.
func _rack(parent: Node3D, at: Vector3, ry: float, length: float, dep: float, hgt: float, fill: float, rng: RandomNumberGenerator, pal: Array) -> void:
	var n := Node3D.new(); n.position = at; n.rotation.y = ry; parent.add_child(n)
	for x in [-length / 2.0 + 0.03, length / 2.0 - 0.03]:
		for z in [0.03, dep - 0.03]:
			_mi(_box(0.045, hgt, 0.045), M.bars, Vector3(x, hgt / 2.0, z), Vector3.ZERO, n)
	var y := 0.12
	while y < hgt:
		_mi(_box(length, 0.03, dep), M.wood, Vector3(0, y, dep / 2.0), Vector3.ZERO, n)
		_products(n, -length / 2.0 + 0.05, length / 2.0 - 0.05, y + 0.015, dep / 2.0, dep - 0.15, fill, rng, pal)
		y += 0.58
	_block(at + Basis(Vector3.UP, ry) * Vector3(0, 0, dep / 2.0), Vector3(length, hgt, dep), ry)

## Comptoir : caisson, plateau clair, bandeau devant.
func _counter(parent: Node3D, a: Vector3, b: Vector3, front: Material, h := 1.0) -> void:
	_slab(Vector3(a.x, 0.0, a.z), Vector3(b.x, h - 0.04, b.z), M.wood, parent)
	_slab(Vector3(a.x - 0.04, h - 0.04, a.z - 0.04), Vector3(b.x + 0.04, h, b.z + 0.04), M.white, parent)
	_slab(Vector3(a.x, 0.1, b.z), Vector3(b.x, h - 0.15, b.z + 0.02), front, parent)
	L.block(a.x, a.z, b.x, b.z, h)

## Tube au plafond (allumé, éteint ou qui grésille).
func _tube(parent: Node3D, at: Vector3, ry: float, mat: Material) -> MeshInstance3D:
	_mi(_box(1.25, 0.05, 0.2), M.steel, at + Vector3(0, 0.03, 0), Vector3(0, ry, 0), parent)
	return _mi(_box(1.2, 0.03, 0.12), mat, at, Vector3(0, ry, 0), parent)

func _lamp(id: String, parent: Node3D, at: Vector3, col: Color, energy: float, rng_: float, tube_mat: Material) -> void:
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng_
	l.position = at
	l.shadow_enabled = false
	parent.add_child(l)
	if not lights.has(id): lights[id] = []
	lights[id].append([l, tube_mat, energy])

func _papers(x: float, z: float, ry: float, parent: Node3D = null) -> void:
	if not G.act2: return
	var n: Node3D = G.act2.put("papiers", 1.6, x, z, ry)
	if parent: n.reparent(parent)


# ------------------------------------------------------------------ la pharmacie
const PAL_PHARMA := [Color("#a3a6a0"), Color("#7f93a3"), Color("#668c72"), Color("#a3848a"), Color("#a29170"), Color("#88829e"), Color("#aeaca3")]

const PAL_BOX := [Color("#9c8463"), Color("#8a7458"), Color("#a5a39c"), Color("#7d8f9e"), Color("#a08a66")]

func _pharmacie(d: Node3D, g: Node3D) -> void:
	_prod_t = []; _prod_c = []
	# façade : bandeau vert, lettres, croix lumineuse en drapeau et deux petites sur le bandeau
	_slab(Vector3(0.1, 2.78, 72.8), Vector3(17.9, 3.5, 72.95), M.green, g)
	_text("PHARMACIE", 150, Color("#f1f1ea"), Vector3(9.0, 3.14, 73.0), 0.0, g, 10)
	for x in [3.2, 14.8]:
		_cross(g, Vector3(x, 3.14, 72.97), 0.0, 0.55)
	var br := Node3D.new(); br.position = Vector3(16.6, 3.5, 73.55); g.add_child(br)
	_mi(_box(0.06, 0.06, 0.8), M.steel, Vector3(0, 0.45, -0.35), Vector3.ZERO, br)
	_mi(_box(0.14, 0.86, 0.86), M.dark, Vector3.ZERO, Vector3.ZERO, br)
	_cross(br, Vector3(0.08, 0, 0), PI / 2, 0.8)
	_cross(br, Vector3(-0.08, 0, 0), -PI / 2, 0.8)
	_text("FERMÉ", 120, Color("#c23a2a"), Vector3(4.0, 1.7, 73.0), 0.0, g)       # tagué à la bombe sur le rideau de fer
	# dedans : comptoir, caisse, écran, rayonnage derrière, deux gondoles (une renversée), rayonnages muraux
	_counter(d, Vector3(1.4, 0, 64.75), Vector3(10.4, 0, 65.45), M.green, 1.02)
	_prop("ordinateur", Vector3(0.5, 0.45, 0.25), Vector3(4.0, 1.02, 65.0), PI, d)
	_mi(_box(0.36, 0.14, 0.34), M.dark, Vector3(7.2, 1.09, 65.05), Vector3(0, 0.2, 0), d)
	_mi(_box(0.3, 0.2, 0.03), M.dark, Vector3(7.2, 1.26, 64.92), Vector3(-0.5, 0.2, 0), d)
	_prop("medical_box", Vector3(0.3, 0.2, 0.25), Vector3(9.3, 1.02, 65.1), 0.4, d)
	_prop("office_notepads", Vector3(0.3, 0.05, 0.3), Vector3(2.4, 1.02, 65.1), 0.3, d)
	_gondola(d, Vector3(6.0, 0, 64.05), 0.0, 9.0, false, 0.35, PAL_PHARMA, 3, 2.2)
	_gondola(d, Vector3(5.3, 0, 68.6), 0.0, 5.0, true, 0.45, PAL_PHARMA, 7)
	_block(Vector3(5.3, 0, 68.6), Vector3(5.0, 1.7, 1.0), 0.0)
	_gondola(d, Vector3(13.2, 0.47, 68.4), 0.15, 4.4, true, 0.15, PAL_PHARMA, 11, 1.65, PI / 2 - 0.06)
	_block(Vector3(13.2, 0, 69.2), Vector3(4.6, 0.95, 1.7), 0.0)
	_gondola(d, Vector3(0.88, 0, 68.6), PI / 2, 6.4, false, 0.3, PAL_PHARMA, 5, 2.0)
	_gondola(d, Vector3(17.15, 0, 68.6), -PI / 2, 6.4, false, 0.25, PAL_PHARMA, 9, 2.0)
	L.block(0.8, 65.6, 1.3, 71.8, 2.0)
	L.block(16.7, 65.6, 17.2, 71.8, 2.0)
	# boîtes tombées par terre autour de la gondole renversée et devant la vitrine
	var rng := RandomNumberGenerator.new(); rng.seed = 41
	for i in 60:
		var p := Vector3(rng.randf_range(9.5, 16.5), 0.0, rng.randf_range(66.0, 71.6))
		if i < 18: p = Vector3(rng.randf_range(3.0, 8.0), 0.0, rng.randf_range(65.8, 67.8))
		var s := rng.randf_range(0.7, 1.3)
		var b := Basis(Vector3.UP, rng.randf() * TAU)
		if rng.randf() < 0.6: b = b.rotated(b.x, PI / 2)
		_prod_t.append(Transform3D(b.scaled(Vector3.ONE * s), p + Vector3(0, 0.06 * s, 0)))
		_prod_c.append(PAL_PHARMA[rng.randi() % PAL_PHARMA.size()])
	# la réserve, derrière la porte fermée à clé : étagères de métal, cartons de médicaments, frigo
	var rr := RandomNumberGenerator.new(); rr.seed = 77
	for x in [2.7, 5.3, 7.9]:
		_rack(d, Vector3(x, 0, 59.2), 0.0, 2.2, 0.6, 2.0, 0.6, rr, PAL_BOX)
	_prop("cardboard_box_01", Vector3(0.6, 0.5, 0.6), Vector3(10.4, 0, 60.0), 0.4, d, true)
	_prop("cardboard_box_01", Vector3(0.6, 0.5, 0.6), Vector3(10.5, 0.5, 60.1), 1.1, d)
	_prop("cardboard_box_01", Vector3(0.6, 0.5, 0.6), Vector3(11.3, 0, 59.6), 0.1, d, true)
	_prop("medical_box", Vector3(0.45, 0.3, 0.35), Vector3(13.5, 0, 60.0), 0.2, d)
	_prop("medical_box", Vector3(0.45, 0.3, 0.35), Vector3(14.1, 0, 59.7), -0.3, d)
	_slab(Vector3(15.3, 0, 59.2), Vector3(16.4, 1.9, 59.9), M.white, d)       # frigo à vaccins
	_slab(Vector3(15.36, 0.15, 59.9), Vector3(16.34, 1.8, 59.93), M.glass, d)
	L.block(15.3, 59.2, 16.4, 59.9, 1.9)
	# sang qui va vers la réserve, saleté, papiers
	L.floor_decal("blood_drag", 12.4, 66.6, 1.8, 0.5, Color.WHITE, true)
	L.floor_decal("blood_floor_0", 13.1, 64.3, 1.2, 1.0, Color.WHITE, true)
	L.floor_decal("dirt_0", 9.0, 70.6, 3.0, 0.0, Color.WHITE, true)
	L.floor_decal("dirt_1", 4.0, 66.5, 2.4, 1.2, Color.WHITE, true)
	L.wall_decal("blood_wall_0", 13.0, 64.2, Vector3(0, 0, 1), 1.4, 1.2, 1.2, 0.3, Color.WHITE, true)
	_papers(6.5, 70.5, 0.4, d)
	_papers(11.0, 73.8, 1.3)
	# tubes au plafond : un grésille (la lumière qui va avec), un éteint, un tombé
	var flick: MeshInstance3D = _tube(d, Vector3(5.5, 3.24, 67.0), 0.0, M.tube.duplicate())
	_lamp("pharmacie", d, Vector3(5.5, 2.8, 67.0), Color(0.82, 1.0, 0.9), 1.3, 9.0, flick.material_override)
	_tube(d, Vector3(12.5, 3.24, 67.0), 0.0, M.tube_off)
	_tube(d, Vector3(8.0, 3.24, 61.0), 0.0, M.tube_off)
	var fl := _tube(d, Vector3(3.6, 2.5, 70.6), 0.0, M.tube_off)
	fl.rotation = Vector3(0.0, 0.2, 0.55)
	_multi(_box(0.12, 0.18, 0.1), M.prod, _prod_t, _prod_c, d)
	# dehors : la porte vitrée en miettes, des cartons devant
	_prop("cardboard_box_01", Vector3(0.6, 0.5, 0.6), Vector3(12.6, 0, 74.1), 0.6, g)

## Croix de pharmacie lumineuse (face vers +z du repère donné, tournée de ry).
func _cross(parent: Node3D, at: Vector3, ry: float, size: float) -> void:
	var c := Node3D.new(); c.position = at; c.rotation.y = ry; parent.add_child(c)
	var m: StandardMaterial3D = M.cross
	_mi(_box(size * 0.34, size, 0.04), m, Vector3.ZERO, Vector3.ZERO, c)
	_mi(_box(size, size * 0.34, 0.04), m, Vector3.ZERO, Vector3.ZERO, c)
	if signs.is_empty(): signs.append([m, m.emission_energy_multiplier])


# ------------------------------------------------------------------ le commissariat
const PAL_FILES := [Color("#b9b2a2"), Color("#7c8fa8"), Color("#a6865f"), Color("#c9c4b6"), Color("#8b9a7c")]

func _commissariat(d: Node3D, g: Node3D) -> void:
	_prod_t = []; _prod_c = []
	# façade : bandeau blanc, enseigne bleue « POLICE » au-dessus de la porte, nom en haut, drapeau
	_slab(Vector3(-19.9, 3.4, 71.78), Vector3(-2.1, 3.62, 71.9), M.white, g)
	_slab(Vector3(-13.6, 2.42, 71.8), Vector3(-9.4, 3.22, 72.02), M.police_sign, g)
	_text("POLICE", 190, Color("#ffffff"), Vector3(-11.5, 2.82, 72.08), 0.0, g)
	_text("COMMISSARIAT DE QUARTIER", 120, Color("#2b2f35"), Vector3(-11.0, 6.55, 71.82), 0.0, g)
	var fg := Node3D.new(); fg.position = Vector3(-6.2, 3.9, 71.85); fg.rotation.x = -0.6; g.add_child(fg)
	_mi(_box(0.04, 0.04, 2.2), M.steel, Vector3(0, 0, 1.1), Vector3.ZERO, fg)
	for i in 3:
		var col: Color = [Color("#23408f"), Color("#d8d8d2"), Color("#b52a24")][i]
		var f := _mi(_box(0.02, 0.85, 0.4), _plain(col, 0.9), Vector3(0, -0.45, 0.55 + 0.4 * i), Vector3.ZERO, fg)
		f.rotation.x = 0.6
	# devant : sacs de sable des deux côtés de l'entrée, une voiture de police abandonnée
	if G.act2:
		G.act2.put("sacs", 2.2, -15.0, 73.4, 0.0)
		G.act2.put("sacs", 2.2, -8.0, 73.4, 0.05)
		G.act2.put("police", 4.8, -17.2, 76.6, PI / 2 - 0.15)
	_papers(-11.5, 74.2, 0.7)
	# l'accueil : comptoir à guichet vitré, chaises, panneau d'affichage
	_counter(d, Vector3(-19.2, 0, 67.0), Vector3(-14.6, 0, 67.7), M.blue, 1.05)
	_slab(Vector3(-19.2, 1.05, 67.3), Vector3(-14.6, 1.85, 67.33), M.glass, d)
	_slab(Vector3(-19.2, 1.85, 67.25), Vector3(-14.6, 1.9, 67.38), M.frame, d)
	_prop("ordinateur", Vector3(0.5, 0.45, 0.25), Vector3(-17.3, 1.05, 67.3), PI, d)
	_prop("chaise_bureau", Vector3(0.65, 1.0, 0.65), Vector3(-16.6, 0, 66.3), 0.3, d)
	for i in 3:
		var ch := _prop("chaise_bureau", Vector3(0.6, 0.95, 0.6), Vector3(-18.2 + i * 0.75, 0, 70.4), PI, d)
		if i == 1:
			ch.rotation = Vector3(0, 2.4, PI / 2); ch.position = Vector3(-15.6, 0.3, 69.2)
	_slab(Vector3(-19.18, 1.1, 68.2), Vector3(-19.14, 2.1, 70.2), M.wood, d)        # panneau d'affichage
	_paper_wall(d, Vector3(-19.13, 1.6, 69.2), 1.8, 0.8, 9)
	_slab(Vector3(-18.0, 2.08, 67.22), Vector3(-15.8, 2.56, 67.28), M.blue, d)
	_text("ACCUEIL", 100, Color("#e8ecf2"), Vector3(-16.9, 2.32, 67.34), 0.0, d)
	_text("CELLULES · BUREAUX", 40, Color("#d8dde4"), Vector3(-11.5, 2.6, 65.67), 0.0, d)
	# pavé numérique de l'armurerie, côté accueil
	_mi(_box(0.03, 0.16, 0.11), M.dark, Vector3(-8.67, 1.35, 69.35), Vector3.ZERO, d)
	_mi(_box(0.02, 0.025, 0.025), M.led_r, Vector3(-8.69, 1.45, 69.35), Vector3.ZERO, d)
	# les bureaux : trois postes, classeurs, horloge
	# un poste : l'écran regarde +z du bureau, la chaise est devant (+z)
	for p in [[-17.4, 64.4, PI], [-17.4, 59.0, 0.0], [-16.6, 61.7, PI / 2]]:
		var bs := Basis(Vector3.UP, p[2])
		var at := Vector3(p[0], 0, p[1])
		_prop("metal_office_desk", Vector3(1.6, 0.78, 0.8), at, p[2], d, true)
		_prop("ordinateur", Vector3(0.5, 0.45, 0.25), at + bs * Vector3(-0.3, 0.78, -0.15), p[2], d)
		_prop("binder_notebook", Vector3(0.3, 0.05, 0.25), at + bs * Vector3(0.45, 0.78, 0.0), p[2] + 0.5, d)
		if p[1] > 64.0:
			var ch2 := _prop("chaise_bureau", Vector3(0.65, 1.0, 0.65), at + bs * Vector3(0.4, 0.3, 1.0), p[2] + 1.0, d)
			ch2.rotation.z = PI / 2
		else:
			_prop("chaise_bureau", Vector3(0.65, 1.0, 0.65), at + bs * Vector3(0.0, 0.0, 0.85), p[2] + PI + 0.3, d)
	for z in [58.4, 59.2]:
		_cabinet(d, Vector3(-14.9, 0, z + 0.4), PI / 2)
	L.block(-15.3, 58.0, -14.6, 59.8, 1.3)
	_prop("wall_clock", Vector3(0.35, 0.35, 0.08), Vector3(-15.6, 2.3, 65.3), 0.0, d)
	_prop("office_notepads", Vector3(0.3, 0.05, 0.3), Vector3(-16.0, 0, 62.2), 0.7, d)
	# les cellules : bat-flanc de béton, cuvette, couverture
	for c in [[58.2, 60.8], [62.2, 64.8]]:
		_slab(Vector3(-3.85, 0, c[0] + 0.1), Vector3(-2.83, 0.45, c[1] - 0.1), M.concrete, d)
		L.block(-3.85, c[0] + 0.1, -2.83, c[1] - 0.1, 0.45)
		_mi(_box(0.4, 0.4, 0.5), M.white, Vector3(-8.6, 0.2, c[0] + 0.45), Vector3.ZERO, d)
	_slab(Vector3(-3.8, 0.45, 59.0), Vector3(-2.9, 0.5, 60.2), _plain(Color("#4c5743"), 0.95), d)
	L.floor_decal("blood_floor_1", -6.4, 59.6, 1.3, 0.6, Color.WHITE, true)
	L.wall_decal("blood_wall_2", -6.0, 60.3, Vector3(0, 0, -1), 1.3, 1.0, 1.1, 0.2, Color.WHITE, true)
	_text("1", 60, Color("#c9ccd0"), Vector3(-9.82, 2.6, 59.5), -PI / 2, d)
	_text("2", 60, Color("#c9ccd0"), Vector3(-9.82, 2.6, 63.5), -PI / 2, d)
	# l'armurerie, derrière la porte blindée : râteliers vides, armoires fortes, caisses de munitions
	for z in [66.5, 69.6]:
		_prop("worn_metal_rack", Vector3(2.4, 2.0, 0.55), Vector3(-5.9, 0, z), 0.0 if z < 68 else PI, d, true)
	_slab(Vector3(-3.32, 0, 66.9), Vector3(-2.83, 2.0, 67.85), M.steel, d)
	_slab(Vector3(-3.32, 0, 68.0), Vector3(-2.83, 2.0, 68.95), M.steel, d)
	L.block(-3.32, 66.9, -2.83, 68.95, 2.0)
	_prop("ammo_box", Vector3(0.5, 0.3, 0.3), Vector3(-6.4, 0, 68.1), 0.3, d)
	# râtelier mural : huit places, il reste deux fusils et un fusil à pompe (le reste est parti avec les policiers)
	_slab(Vector3(-2.88, 0.55, 69.3), Vector3(-2.82, 2.05, 71.1), M.wood, d)
	for i in 8:
		_slab(Vector3(-3.0, 0.62, 69.36 + i * 0.22), Vector3(-2.88, 0.7, 69.44 + i * 0.22), M.frame, d)
		_slab(Vector3(-3.02, 1.68, 69.36 + i * 0.22), Vector3(-2.88, 1.76, 69.44 + i * 0.22), M.frame, d)
	# les armes (sans les bras du joueur) sont posées au premier passage, quand les armes du jeu sont chargées (tick)
	_prop("old_military_crate", Vector3(1.0, 0.5, 0.6), Vector3(-7.6, 0, 69.6), 0.1, d, true)
	_prop("wooden_military_crate", Vector3(0.9, 0.5, 0.55), Vector3(-7.7, 0, 66.4), -0.2, d, true)
	# sang et saleté dans l'accueil, papiers du commissariat partout
	L.floor_decal("blood_drag", -11.6, 68.2, 1.8, 1.6, Color.WHITE, true)
	L.floor_decal("blood_floor_0", -12.3, 66.0, 1.2, 0.3, Color.WHITE, true)
	L.floor_decal("dirt_0", -12.0, 70.6, 3.0, 0.0, Color.WHITE, true)
	L.floor_decal("dirt_1", -17.0, 61.5, 2.4, 0.8, Color.WHITE, true)
	_papers(-14.0, 69.0, 0.3, d)
	_papers(-17.0, 61.0, 2.1, d)
	# lumières : l'éclairage de secours rouge de l'accueil, un tube qui grésille dans le couloir
	_tube(d, Vector3(-12.0, 3.24, 68.0), PI / 2, M.tube_off)
	_tube(d, Vector3(-16.8, 3.24, 61.5), 0.0, M.tube_off)
	var flick: MeshInstance3D = _tube(d, Vector3(-11.9, 3.24, 61.5), PI / 2, M.tube.duplicate())
	_lamp("commissariat", d, Vector3(-11.9, 2.8, 61.5), Color(0.85, 0.95, 1.0), 1.2, 8.0, flick.material_override)
	var sec := _mi(_box(0.3, 0.12, 0.08), _plain(Color("#ff2a1a"), 0.4, 0.0, 4.0), Vector3(-14.0, 3.0, 70.6), Vector3.ZERO, d)
	_lamp("commissariat", d, Vector3(-14.0, 2.7, 69.8), Color(1.0, 0.22, 0.15), 0.9, 7.0, sec.material_override)
	_multi(_box(0.12, 0.18, 0.1), M.prod, _prod_t, _prod_c, d)

## Le râtelier de l'armurerie : deux fusils et un fusil à pompe debout, flanc contre le mur (comme aux postes d'achat).
const RACK := [["m4a1", 69.4], ["ak74", 69.84], ["saiga", 70.72]]
var _rack_done := false

func _rack_guns() -> void:
	_rack_done = true
	for gn in RACK:
		var m: Dictionary = G.weapons.gun_instance(gn[0], false)
		var w := Node3D.new()
		w.position = Vector3(-3.0, 1.2, gn[1])
		w.rotation = Vector3(-PI / 2, 0, 0)
		m.g.scale = Vector3.ONE * 1.2
		w.add_child(m.g)
		inn.commissariat.add_child(w)
		for mi in w.find_children("*", "GeometryInstance3D", true, false):
			mi.layers = 1

## Armoire à tiroirs de métal (classeur).
func _cabinet(parent: Node3D, at: Vector3, ry: float) -> void:
	var c := Node3D.new(); c.position = at; c.rotation.y = ry; parent.add_child(c)
	_mi(_box(0.75, 1.3, 0.6), M.steel, Vector3(0, 0.65, 0), Vector3.ZERO, c)
	for i in 4:
		_mi(_box(0.66, 0.02, 0.01), M.frame, Vector3(0, 0.3 + i * 0.3, 0.305), Vector3.ZERO, c)

## Feuilles punaisées sur un panneau (avis, notes de service).
func _paper_wall(parent: Node3D, at: Vector3, w: float, h: float, n: int) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = n
	for i in n:
		var p := _mi(_box(0.01, 0.28, 0.21), _plain(Color(0.78, 0.76, 0.7).darkened(rng.randf() * 0.3), 0.95),
			at + Vector3(0, rng.randf_range(-h / 2.0 + 0.15, h / 2.0 - 0.15), rng.randf_range(-w / 2.0 + 0.12, w / 2.0 - 0.12)), Vector3(rng.randf_range(-0.15, 0.15), 0, 0), parent)
		p.position.x += 0.005 * i


# ------------------------------------------------------------------ jeu
func reset() -> void:
	pass

## Le joueur est-il dans un des bâtiments ?
func inside() -> bool:
	var P = G.player
	for id in BUILDINGS:
		var r: Array = BUILDINGS[id].rect
		if P.x > r[0] + 0.7 and P.x < r[2] - 0.7 and P.z > r[1] + 0.7 and P.z < r[3] - 0.7: return true
	return false

func _dist(r: Array, x: float, z: float) -> float:
	var dx := maxf(0.0, maxf(r[0] - x, x - r[2]))
	var dz := maxf(0.0, maxf(r[1] - z, z - r[3]))
	return sqrt(dx * dx + dz * dz)

func tick(dt: float, _now: float) -> void:
	_t += dt
	var P = G.player
	if P == null: return
	for id in BUILDINGS:
		var near: bool = Grid.zone_at(P.x, P.z) == "ville" and _dist(BUILDINGS[id].rect, P.x, P.z) < NEAR
		if inn[id].visible != near: inn[id].visible = near
		if not near: continue
		if id == "commissariat" and not _rack_done and G.weapons: _rack_guns()
		# les tubes qui grésillent : allumés presque tout le temps, coupures brèves
		var k := 0
		for lt in lights.get(id, []):
			var on := 1.0
			var ph := _t * (7.0 + k * 3.0) + k * 1.7
			if sin(ph * 0.37) > 0.82 and sin(ph * 5.3) > -0.2: on = 0.08
			if k == 1 and id == "commissariat": on = 0.75 + 0.25 * sin(_t * 2.2)      # secours rouge : lent
			lt[0].light_energy = lt[2] * on
			var m: StandardMaterial3D = lt[1]
			if m: m.emission_energy_multiplier = 0.15 + 3.0 * on
			k += 1
	for sg in signs:
		var on := 0.25 if sin(_t * 1.3) > 0.93 and sin(_t * 17.0) > 0.0 else 1.0
		sg[0].emission_energy_multiplier = sg[1] * on

func interact() -> Variant:
	var P = G.player
	var me := Vector2(P.x, P.z)
	for lk in LOCKS:
		if me.distance_to(lk[1]) < 1.6:
			var txt: String = lk[2]
			return {"text": func(): return G.shop.key() + "  " + txt, "use": _locked}
	return null

func _locked() -> void:
	Sfx.play("deny", -4.0)
	G.say("FERMÉ", Color("#e0a050"))
