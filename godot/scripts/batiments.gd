extends Node3D
## La carte agrandie (étape 14 bis) : les bâtiments où l'on entre, bâtis à la place de pâtés de maisons de la ville.
##  Morceau b · la pharmacie (vitrine brisée, rideau de fer, comptoir, rayons pillés, réserve fermée à clé) et le
##  commissariat (accueil, bureaux, deux cellules, armurerie derrière une porte blindée à code).
##  Morceau c · l'hôpital (urgences condamnées par l'armée, entrée par le quai de livraison à l'arrière, couloir, chambres,
##  bloc opératoire, salle de soins, labo de recherche) et la horde endormie dans l'avenue d'à côté.
##  Morceau d · le supermarché (caisses, rayons hauts, chambre froide, stock, quai), la station-service (auvent, pompes,
##  boutique) et l'école (hall, classes, cantine, cuisine, gymnase barricadé où se cache un survivant), avec des
##  zombies endormis dans l'école et le supermarché (le raccourci dangereux).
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
## bars (barreaux de cellule), cellopen (porte de cellule ouverte), dock (quai de livraison, rideau de fer à moitié levé).
## mats = matières [dehors, dedans, sol] (clés de M).
const BUILDINGS := {
	"pharmacie": {"rect": [0, 58, 18, 73], "h": 3.3, "top": 4.5, "mats": ["pharma_ext", "pharma_in", "pharma_floor"],
		"n": [[1, 7, "shutter"], [8, 10, "door"], [11, 17, "broken"]],
		"s": [[4, 6, "boarded"], [10, 12, "boarded"]], "w": [], "e": [],
		"walls": [["z", 63, 1, 17, [[12, 14, "locked", "RÉSERVE"]]]]},
	"commissariat": {"rect": [-20, 57, -2, 72], "h": 3.3, "top": 7.2, "mats": ["police_ext", "police_in", "police_floor"],
		"n": [[-18, -15, "barwin"], [-13, -10, "door"], [-7, -4, "barwin"]],
		"s": [[-18, -16, "barwin"], [-8, -6, "barwin"]],
		"w": [[60, 62, "barwin"]], "e": [[58, 60, "barwin"], [62, 64, "barwin"]],
		"walls": [
			["z", 65, -19, -3, [[-13, -10, "door"]]],
			["x", -14, 58, 65, [[61, 63, "door"]]],
			["x", -10, 58, 65, [[58, 59, "bars"], [59, 60, "cellopen"], [60, 65, "bars"]]],
			["z", 61, -9, -3, []],
			["x", -9, 66, 71, [[67, 69, "locked", "ARMURERIE"]]]]},
	# l'hôpital : façade des urgences au sud (rue z = 84–96), condamnée ; quai de livraison au nord (ruelle du barrage).
	# Dedans : couloir est-ouest (z 104–105) ; au sud le labo (x 41–50), le hall des urgences (52–66), la salle de soins
	# (68–76) ; au nord le bloc (41–49), deux chambres (51–55, 57–61), la réserve et le quai (63–76).
	"hopital": {"rect": [40, 97, 78, 113], "h": 3.3, "top": 10.5, "mats": ["hosp_ext", "hosp_in", "hosp_floor"],
		"s": [[43, 45, "boarded"], [47, 49, "boarded"], [54, 60, "glass"], [61, 64, "boarded"], [70, 72, "boarded"], [73, 75, "boarded"]],
		"n": [[52, 54, "window"], [58, 60, "window"], [69, 72, "dock"]],
		"w": [[99, 102, "window"], [104, 106, "window"]],
		"e": [[99, 101, "window"], [104, 106, "boarded"], [108, 110, "barwin"]],
		"walls": [
			["z", 103, 41, 77, [[42, 44, "window"], [45, 47, "door"], [48, 50, "window"], [56, 62, "door"], [70, 72, "door"]]],
			["z", 106, 41, 77, [[44, 46, "door"], [52, 54, "door"], [58, 60, "door"], [64, 66, "door"]]],
			["x", 51, 98, 103, []], ["x", 67, 98, 103, []],
			["x", 50, 107, 112, []], ["x", 56, 107, 112, []], ["x", 62, 107, 112, []]]},
	# le supermarché : grande surface sur la même rue que l'hôpital ; caisses devant, rayons hauts, au fond la chambre
	# froide (x -19 à -5) et le stock (x -3 à 16) avec un quai sur la ruelle du barrage
	"supermarche": {"rect": [-20, 97, 18, 113], "h": 4.2, "top": 6.4, "mats": ["super_ext", "super_in", "super_floor"],
		"s": [[-18, -10, "glass"], [-8, -4, "broken"], [-3, 1, "door"], [2, 6, "broken"], [8, 16, "shutter"]],
		"n": [[3, 6, "dock"]], "w": [[100, 104, "boarded"]], "e": [[100, 104, "glass"]],
		"walls": [
			["z", 107, -19, 17, [[-16, -14, "door"], [10, 12, "door"]]],
			["x", -4, 108, 112, [[109, 111, "door"]]]]},
	# la boutique de la station-service (les pompes et l'auvent sont devant, au sud)
	"station": {"rect": [-35, 104, -27, 111], "h": 3.0, "top": 3.7, "mats": ["kiosk_ext", "super_in", "super_floor"],
		"s": [[-34, -31, "glass"], [-31, -29, "door"]], "n": [], "w": [], "e": [[106, 109, "broken"]], "walls": []},
	# l'école : entrée au sud (rue z 30–37), sortie au nord (rue z 54–58) : le hall (x 48–50) est le raccourci.
	# Ouest : classes A et B ; est : cantine et cuisine au sud, couloir, classe C, et le gymnase barricadé
	"ecole": {"rect": [38, 37, 78, 54], "h": 3.3, "top": 7.0, "mats": ["ecole_ext", "ecole_in", "ecole_floor"],
		"s": [[40, 43, "window"], [44, 47, "window"], [48, 51, "door"], [53, 56, "window"], [58, 61, "window"], [63, 66, "window"],
			[69, 72, "boarded"], [73, 76, "boarded"]],
		"n": [[40, 43, "window"], [44, 46, "window"], [48, 51, "door"], [54, 57, "window"], [63, 66, "barwin"], [70, 73, "barwin"]],
		"w": [[40, 43, "window"], [47, 50, "window"]], "e": [[39, 42, "barwin"], [47, 50, "boarded"]],
		"walls": [
			["x", 47, 38, 53, [[40, 43, "door"], [48, 51, "door"]]],
			["z", 45, 39, 47, []],
			["x", 51, 38, 53, [[40, 43, "door"], [45, 47, "door"]]],
			["z", 44, 52, 77, [[57, 60, "door"]]],
			["x", 67, 38, 44, [[40, 42, "door"]]],
			["z", 47, 52, 60, [[55, 57, "door"]]],
			["x", 60, 45, 53, [[45, 47, "locked", "GYMNASE"]]]]},
}
## Portes fermées : [bâtiment, centre (x, z) devant la porte, ce qu'on lit]
const LOCKS := [["pharmacie", Vector2(13.0, 64.4), "Réserve de la pharmacie : fermée à clé"],
	["commissariat", Vector2(-9.9, 68.0), "Armurerie : porte blindée, il faut le code"],
	["ecole", Vector2(59.3, 46.0), "Gymnase : barricadé de l'intérieur… quelqu'un bouge derrière"]]
const LOCK_TXT := {"pharmacie": "RÉSERVE", "commissariat": "ARMURERIE", "ecole": "GYMNASE"}

var L: Node3D
var M := {}
var inn := {}                  # bâtiment -> Node3D du dedans (dessiné seulement de près)
var lights := {}               # bâtiment -> [OmniLight3D, matériau du tube, énergie] qui grésillent
var signs: Array = []          # enseignes lumineuses : [matériau, énergie]
var _prod_t: Array = []        # produits des rayons (un seul MultiMesh par bâtiment)
var _prod_c: Array = []
var _occ: Array = []           # occlusion : pans de murs pleins (AABB), voir scripts/occlusion.gd
var _t := 0.0
var leaves := {}               # portes fermées : texte → pivots des deux battants
var unlocked := {}             # portes ouvertes (texte → vrai)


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
					if k >= h[0] and k < h[1] and (h[2] in ["door", "cellopen", "dock"]): open = true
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

## R5 a : pièce taillée (arêtes chanfreinées, UV en mètres) au lieu d'un BoxMesh nu (scripts/bloc.gd).
func _box(sx: float, sy: float, sz: float, bev := 0.012) -> Mesh:
	return Bloc.box(Vector3(sx, sy, sz), bev)

func _slab(a: Vector3, b: Vector3, mat: Material, parent: Node3D = null, bev := 0.012) -> MeshInstance3D:
	return _mi(_box(absf(b.x - a.x), absf(b.y - a.y), absf(b.z - a.z), bev), mat, (a + b) / 2.0, Vector3.ZERO, parent)

## Un pavé dans le repère d'un mur : rangée [lo, hi], le long du mur [s0, s1], hauteur [y0, y1].
func _piece(axis: String, lo: float, hi: float, s0: float, s1: float, y0: float, y1: float, mat: Material, parent: Node3D) -> MeshInstance3D:
	if s1 - s0 < 0.01 or y1 - y0 < 0.01: return null
	if axis == "z": return _slab(Vector3(s0, y0, lo), Vector3(s1, y1, hi), mat, parent, 0.0)     # murs : bout à bout, sans chanfrein
	return _slab(Vector3(lo, y0, s0), Vector3(hi, y1, s1), mat, parent, 0.0)

func _at(axis: String, line: float, s: float, y: float) -> Vector3:
	return Vector3(s, y, line) if axis == "z" else Vector3(line, y, s)

## Normale d'une face de mur (le long de l'axe du mur : ±Z pour un mur « z », ±X pour un mur « x »).
func _nrm(axis: String, sgn: float) -> Vector3:
	return Vector3(0, 0, sgn) if axis == "z" else Vector3(sgn, 0, 0)

## Le kit (scripts/kit.gd) : pièces fixes d'un même nœud fusionnées en un maillage par matière (_kit_commit).
var _kb := {}
func _kit(n: Node3D) -> Kit.Batch:
	if not _kb.has(n): _kb[n] = Kit.Batch.new()
	return _kb[n]

func _kit_commit() -> void:
	_joint_commit()
	for n in _kb:
		(_kb[n] as Kit.Batch).commit(n)
	_kb = {}
	if not _gl.is_empty() and glass_up == null:
		glass_up = ShaderMaterial.new()
		glass_up.shader = load("res://shaders/vitre.gdshader")
		glass_up.set_shader_parameter("noise_tex", G.level.NOISE if G.level else null)
	for n in _gl:
		var st: SurfaceTool = _gl[n]
		var mi := MeshInstance3D.new()
		mi.name = "Vitres"
		mi.mesh = st.commit()
		mi.material_override = glass_up
		(n as Node3D).add_child(mi)
	_gl = {}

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

## Une matière de la bibliothèque teintée (drapeaux, sac de couchage…) : une copie par couleur.
var _tints := {}
func _tint(name: String, col: Color) -> Material:
	var key := name + col.to_html()
	if not _tints.has(key):
		var m: StandardMaterial3D = Mat.of(name).duplicate()
		m.vertex_color_use_as_albedo = false
		m.albedo_color = col
		_tints[key] = m
	return _tints[key]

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


## R5 a : la case d'emballage d'un produit selon le rayon (rangée de l'atlas), plus une part de conserves ou flacons
## (alpha 0,5) à l'épicerie et à la pharmacie.
func _pc(pal: Array, rng: RandomNumberGenerator) -> Color:
	var row := 2
	if pal == PAL_PHARMA: row = 0
	elif pal == PAL_SUPER: row = 1
	elif pal == PAL_FILES: row = 3
	var col := rng.randi() % 8
	if row == 3: col = rng.randi() % 5
	var c := Emballage.cell(col, row, rng.randf_range(0.72, 1.0))
	if (row == 1 and col in [5, 6, 7] and rng.randf() < 0.8) or (row == 0 and col == 6): c.a = 0.5
	return c

## Les produits accumulés (_prod_t / _prod_c) : un MultiMesh de boîtes et un de conserves, aux vrais emballages.
func _prods(parent: Node3D) -> void:
	var bt: Array = []; var bc: Array = []; var ct: Array = []; var cc: Array = []
	for i in _prod_t.size():
		var c: Color = _prod_c[i]
		if c.a < 0.75:
			ct.append(_prod_t[i]); c.a = 1.0; cc.append(c)
		else:
			bt.append(_prod_t[i]); bc.append(c)
	if bt.size(): _multi(Emballage.box(), Emballage.material(), bt, bc, parent)
	if ct.size(): _multi(Emballage.can(), Emballage.material(), ct, cc, parent)


# ------------------------------------------------------------------ construction
func build() -> void:
	L = G.level
	# dedans, la lumière du ciel entre partout en « PC léger » : matières assombries (comme la maison de Valcourt)
	M.pharma_ext = Bourg.facade(Mat.of("batiments_pharma_ext"), 0.75, 1.55)
	M.pharma_in = Mat.of("batiments_pharma_in")
	M.pharma_floor = Mat.of("batiments_pharma_floor")
	M.police_ext = Bourg.facade(Mat.of("batiments_police_ext"), 0.75, 1.55)
	M.police_in = Mat.of("batiments_police_in")
	M.police_floor = Mat.of("batiments_police_floor")
	M.ceiling = Mat.of("batiments_ceiling")
	M.roof = Bourg.facade(Mat.of("batiments_roof"))
	M.base = Bourg.facade(Mat.of("batiments_base"), 0.7, 2.6)
	M.shutter = Mat.of("batiments_shutter")
	M.door = Mat.of("batiments_door")
	M.plank = Mat.of("batiments_plank")
	M.plank_in = Mat.of("batiments_plank_in")
	M.frame = Mat.of("batiments_cadre")
	M.steel = Mat.of("batiments_acier")
	M.bars = Mat.of("batiments_barres")
	M.dark = Mat.of("batiments_noir")
	M.glass = Vitres.verre(Color(0.62, 0.72, 0.76, 1.0), 0.08, 0.4, load("res://assets/ville/verre_sale.png"))      # verre sale ; il se casse (vitres.gd)
	M.white = Mat.of("batiments_blanc")
	M.green = Mat.of("batiments_vert")
	M.blue = Mat.of("batiments_bleu")
	M.wood = Mat.of("batiments_wood")
	M.concrete = Mat.of("batiments_concrete")
	M.super_ext = Bourg.facade(Mat.of("batiments_super_ext"), 0.75, 1.55)
	M.super_in = Mat.of("batiments_super_in")
	M.super_floor = Mat.of("batiments_super_floor")
	M.kiosk_ext = Bourg.facade(Mat.of("batiments_kiosk_ext"), 0.75, 1.55)
	M.ecole_ext = Bourg.facade(Mat.of("batiments_ecole_ext"), 0.75, 1.55)
	M.ecole_in = Mat.of("batiments_ecole_in")
	M.ecole_floor = Mat.of("batiments_ecole_floor")
	M.gym_floor = Mat.of("batiments_gym_floor")
	M.board = Mat.of("batiments_tableau")
	M.cart = Mat.of("batiments_chariot")
	M.fridge = Mat.of("batiments_frigo")
	M.mat_blue = Mat.of("batiments_tapis")
	M.orange = Mat.of("batiments_orange")
	M.hosp_ext = Bourg.facade(Mat.of("batiments_hosp_ext"), 0.75, 1.55)
	M.hosp_in = Mat.of("batiments_hosp_in")
	M.hosp_floor = Mat.of("batiments_hosp_floor")
	M.bloc_wall = Mat.of("batiments_bloc_wall")
	M.plywood = Mat.of("batiments_plywood")
	M.sheet = Mat.of("batiments_drap")
	M.sheet_g = Mat.of("batiments_drap_vert")
	M.curtain = Mat.of("batiments_rideau")
	M.mattress = Mat.of("batiments_matelas")
	M.seat = Mat.of("batiments_siege")
	M.red = _plain(Color("#8a1712"), 0.7, 0.0, 0.6)
	M.hblue = _plain(Color("#1b3f8f"), 0.7, 0.0, 0.7)
	M.exit = _plain(Color("#1fd25a"), 0.4, 0.0, 3.0)
	M.screen = _plain(Color("#2a6fd0"), 0.3, 0.0, 0.9)
	M.machine = Mat.of("batiments_machine")
	M.led_g = _plain(Color("#30ff60"), 0.4, 0.0, 5.0)
	M.yellow = Mat.of("batiments_jaune")
	M.rubber = Mat.of("batiments_caoutchouc")
	M.oxy = Mat.of("batiments_oxy")
	M.oxy_g = Mat.of("batiments_oxy_vert")
	M.prod = StandardMaterial3D.new()
	M.prod.vertex_color_use_as_albedo = true
	M.prod.roughness = 0.6
	M.tube = _plain(Color(0.85, 0.95, 0.9), 0.3, 0.0, 2.5)
	M.tube_off = Mat.of("batiments_tube_eteint")
	M.cross = _plain(Color("#2bd65a"), 0.4, 0.0, 3.0)
	M.police_sign = _plain(Color("#14308a"), 0.8, 0.0, 0.9)
	M.led_r = _plain(Color("#ff3020"), 0.4, 0.0, 5.0)
	M.blood = Mat.of("batiments_sang")
	M.sand = Mat.of("batiments_sable")
	# OpenGL (« PC léger ») : les grandes façades plates se couvrent de rayures d'ombre du soleil ; elles n'en reçoivent pas
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		for k in ["pharma_ext", "police_ext", "hosp_ext", "base", "shutter", "green", "police_sign", "roof", "plank", "plywood", "red", "hblue", "sand", "super_ext", "kiosk_ext", "ecole_ext"]:
			if M[k] is ShaderMaterial: M[k].shader = load("res://shaders/facade_sans_ombre.gdshader")
			else: M[k].disable_receive_shadows = true
	for id in BUILDINGS:
		var g := Node3D.new(); g.name = id.capitalize(); add_child(g)
		var gi := Node3D.new(); gi.name = "Murs"; g.add_child(gi)
		var d := Node3D.new(); d.name = "Dedans"; g.add_child(d)
		inn[id] = d
		_shell(id, g, gi)
	_pharmacie(inn.pharmacie, get_node("Pharmacie"))
	_commissariat(inn.commissariat, get_node("Commissariat"))
	_hopital(inn.hopital, get_node("Hopital"))
	_supermarche(inn.supermarche, get_node("Supermarche"))
	_station(inn.station, get_node("Station"))
	_ecole(inn.ecole, get_node("Ecole"))
	_kit_commit()
	Occ.boxes(self, "Occulteurs", _occ)
	print("OCCLUSION bâtiments : %d pavés" % _occ.size())
	# dehors : façades éclairées par le soleil ; dedans (murs intérieurs, sol, plafond, meubles) : pas de soleil, seulement
	# le ciel atténué, les tubes et la lampe du joueur (comme les salles du complexe)
	# les objets de l'intérieur (meubles, lits, rayons, conserves…) ne sont pas dessinés de loin : de la rue, on ne voit pas
	# le fond d'un bâtiment sombre à 50 m, et sinon toute la carte dessinait l'intérieur de l'hôpital et du supermarché
	for mi in find_children("*", "GeometryInstance3D", true, false):
		var dedans := false
		var meuble := false
		var n: Node = mi.get_parent()
		while n and n != self:
			if n.name == "Murs" or n.name == "Dedans": dedans = true
			if n.name == "Dedans": meuble = true
			n = n.get_parent()
		mi.layers = 1 if dedans else 1 | LAYER_OUT
		if meuble and mi.visibility_range_end == 0.0:
			var sz: Vector3 = mi.get_aabb().size * mi.global_transform.basis.get_scale().abs()
			var m := maxf(sz.x, maxf(sz.y, sz.z))
			if m < 2.5:
				mi.visibility_range_end = 30.0 if m < 0.8 else 50.0
				mi.visibility_range_end_margin = 4.0

## Murs, sol, plafond, toit d'un bâtiment.
func _shell(id: String, g: Node3D, gi: Node3D) -> void:
	var b: Dictionary = BUILDINGS[id]
	var r: Array = b.rect
	var ext: Material = M[b.mats[0]]
	var inm: Material = M[b.mats[1]]
	var flo: Material = M[b.mats[2]]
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
	# corniche moulurée sous la couvertine, sur les quatre façades (kit : 30 cm, 15 cm de saillie)
	var kb := _kit(g)
	var cm := {"pierre": M.base}
	var fx0 := x0 + 0.2; var fx1 := x1 - 0.2; var fz0 := z0 + 0.2; var fz1 := z1 - 0.2
	kb.run("corniche", Vector3(fx0 - 0.15, top - 0.3, fz0), Vector3(fx1 + 0.15, top - 0.3, fz0), Vector3(0, 0, -1), cm)
	kb.run("corniche", Vector3(fx0 - 0.15, top - 0.3, fz1), Vector3(fx1 + 0.15, top - 0.3, fz1), Vector3(0, 0, 1), cm)
	kb.run("corniche", Vector3(fx0, top - 0.3, fz0), Vector3(fx0, top - 0.3, fz1), Vector3(-1, 0, 0), cm)
	kb.run("corniche", Vector3(fx1, top - 0.3, fz0), Vector3(fx1, top - 0.3, fz1), Vector3(1, 0, 0), cm)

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
		# occlusion : le pan de mur plein entre deux ouvertures (5 cm en retrait de chaque face)
		if rn[1] - rn[0] > 0.6:
			if axis == "z": _occ.append(AABB(Vector3(rn[0] + 0.05, 0.0, lo + 0.05), Vector3(rn[1] - rn[0] - 0.1, top - 0.05, hi - lo - 0.1)))
			else: _occ.append(AABB(Vector3(lo + 0.05, 0.0, rn[0] + 0.05), Vector3(hi - lo - 0.1, top - 0.05, rn[1] - rn[0] - 0.1)))
		if ext:
			# plâtre côté dedans, soubassement côté rue
			var a0 := maxf(rn[0], float(wl[2]) + 0.8); var a1 := minf(rn[1], float(wl[3]) - 0.8)
			_inner(gi, axis, lo, hi, inner, a0, a1, 0.0, H, inm)
			_piece(axis, minf(outer, outer + osign * 0.05), maxf(outer, outer + osign * 0.05), rn[0], rn[1], 0.0, 0.45, M.base, g)
	# plinthes (10 cm) au pied et gorge (7 cm) sous le plafond, sur chaque face du dedans ; les plinthes s'arrêtent aux
	# portes (contre le chambranle), les gorges passent au-dessus
	var faces := [[lo - 0.02, -1.0]] if inner < 0 else ([[hi + 0.02, 1.0]] if inner > 0 else [[lo, -1.0], [hi, 1.0]])
	var f0 := float(wl[2]) + (0.8 if ext else -0.18)
	var f1 := float(wl[3]) - (0.8 if ext else -0.18)
	var kb := _kit(gi)
	for fc in faces:
		var n := _nrm(axis, fc[1])
		var p := f0
		for h in holes:
			if not (str(h[2]) in ["door", "locked", "dock", "bars", "cellopen"]): continue
			var e0 := float(h[0]) - 0.06
			if e0 > p + 0.05: kb.run("plinthe", _at(axis, fc[0], p, 0.0), _at(axis, fc[0], e0, 0.0), n)
			p = float(h[1]) + 0.06
		if f1 > p + 0.05: kb.run("plinthe", _at(axis, fc[0], p, 0.0), _at(axis, fc[0], f1, 0.0), n)
		p = f0
		for h in holes:
			if not (str(h[2]) in ["bars", "cellopen"]): continue        # grilles de cellule : pas de mur en haut
			if float(h[0]) > p + 0.05: kb.run("moulure", _at(axis, fc[0], p, H - 0.07), _at(axis, fc[0], float(h[0]), H - 0.07), n)
			p = float(h[1])
		if f1 > p + 0.05: kb.run("moulure", _at(axis, fc[0], p, H - 0.07), _at(axis, fc[0], f1, H - 0.07), n)
	for h in holes:
		if ext:
			# plâtre dedans autour de l'ouverture (allège et linteau)
			var k := str(h[2])
			var y0 := 0.0 if k in ["door", "locked", "dock"] else (0.45 if k in ["glass", "broken", "shutter"] else 1.0)
			var y1 := 2.3 if k in ["door", "locked"] else (2.7 if k in ["glass", "broken", "shutter"] else (2.9 if k == "dock" else 2.2))
			_inner(gi, axis, lo, hi, inner, float(h[0]), float(h[1]), 0.0, y0, inm)
			_inner(gi, axis, lo, hi, inner, float(h[0]), float(h[1]), y1, H, inm)
		_opening(g, gi, axis, lo, hi, mid, outer, osign, float(h[0]), float(h[1]), str(h[2]), str(h[3]) if h.size() > 3 else "", mat, H, top, ext)
	if ext: _relief_mur(g, axis, outer, osign, s_lo, s_hi, holes, H, top, upper)
	# fenêtres de l'étage (le bâtiment n'a qu'un niveau où l'on entre) : vraies fenêtres posées en façade (R2 c) —
	# encadrement de béton en saillie, appui, dormant et meneau, vitre sombre (rideaux, éclats, lumière du courant),
	# parfois un volet roulant à moitié baissé ou des planches clouées
	if upper and ext:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(str(axis) + str(line) + str(wl[2]))
		var n_out := _nrm(axis, osign)
		var t := Vector3(1, 0, 0) if axis == "z" else Vector3(0, 0, 1)
		var kb2 := _kit(g)
		var y := H + 1.75
		while y + 0.75 < top - 0.4:
			var k := s_lo + 1.7
			while k < s_hi - 1.3:
				_upper_window(g, kb2, _at(axis, outer, k, y), t, n_out, 1.25, 1.5, rng)
				k += 3.0
			y += 3.4

## Le relief d'une façade (version 18) : chaînes d'angle, piliers entre les travées, bandeau à l'étage, descentes d'eau de
## pluie, climatiseurs et leurs tuyaux. Rien ne dépasse assez pour gêner la marche (12 cm, et rien devant les ouvertures).
func _relief_mur(g: Node3D, axis: String, outer: float, osign: float, s_lo: float, s_hi: float, holes: Array, H: float, top: float, upper: bool) -> void:
	var n := _nrm(axis, osign)
	var rng := RandomNumberGenerator.new(); rng.seed = hash(str(axis) + str(outer) + str(s_lo) + "relief")
	var bloc := func(s: float, w: float, y0: float, y1: float, e: float, m: Material) -> void:
		var a := minf(outer, outer + osign * e); var b := maxf(outer, outer + osign * e)
		_joint(g, _piece(axis, a, b, s - w * 0.5, s + w * 0.5, y0, y1, m, g))
	var libre := func(s: float, w: float) -> bool:
		for h in holes:
			if s + w * 0.5 > float(h[0]) - 0.22 and s - w * 0.5 < float(h[1]) + 0.22: return false
		return true
	# chaînes d'angle : des pierres alternées, larges et étroites
	for c in [[s_lo, 1.0], [s_hi, -1.0]]:
		var y := 0.45; var k := 0
		while y < top - 0.35:
			var w: float = 0.62 if k % 2 == 0 else 0.4
			var h := minf(0.42, top - 0.32 - y)
			if libre.call(c[0] + c[1] * w * 0.5, w): bloc.call(c[0] + c[1] * w * 0.5, w, y + 0.012, y + h - 0.012, 0.045, M.base)
			y += 0.42; k += 1
	# piliers entre les fenêtres, une travée sur deux
	var s := s_lo + 3.2; var i := 0
	var tuyaux := []
	while s < s_hi - 1.4:
		var bas: bool = libre.call(s, 0.42)
		if i % 2 == 0: bloc.call(s, 0.42, 0.45 if bas else H + 0.02, top - 0.3, 0.09, M.base)
		elif bas and top > 3.6: tuyaux.append(s)
		s += 3.0; i += 1
	# bandeau à la hauteur du plancher de l'étage
	if upper: _joint(g, _piece(axis, minf(outer, outer + osign * 0.12), maxf(outer, outer + osign * 0.12), s_lo, s_hi, H + 0.08, H + 0.3, M.base, g))
	# une descente d'eau par façade, avec ses colliers
	if tuyaux.size() > 0:
		var q: float = tuyaux[rng.randi() % tuyaux.size()]
		var cyl := CylinderMesh.new(); cyl.top_radius = 0.045; cyl.bottom_radius = 0.045; cyl.height = top - 0.3; cyl.radial_segments = 10; cyl.rings = 1
		var haut := (top - 0.3) * 0.5
		_joint(g, _mi(cyl, M.steel, _at(axis, outer + osign * 0.16, q, haut), Vector3.ZERO, g))
		for y in [0.5, 1.9, 3.3, 5.0, 7.0, 9.0]:
			if y < top - 0.6: bloc.call(q, 0.13, y, y + 0.035, 0.21, M.steel)
	# climatiseurs sur la façade, au-dessus de la portée de la main
	var essais := 0; var poses := 0
	while essais < 8 and poses < (2 if s_hi - s_lo > 16.0 else 1):
		essais += 1
		var u := rng.randf_range(s_lo + 1.0, s_hi - 1.0)
		var y := 2.75 if top < 6.0 else H + 0.36
		if y < H and not libre.call(u, 1.2): continue
		if absf(fposmod(u - s_lo - 0.2, 3.0) - 0.0) < 0.75: continue           # pas sur un pilier
		_clim(g, _at(axis, outer, u, y), n)
		poses += 1

## Le relief d'une façade : toutes ses pièces d'une même matière en un seul maillage par nœud (sinon plus de mille objets
## à dessiner en ville) ; commis par _kit_commit.
var _rel := {}
func _joint(g: Node3D, mi: MeshInstance3D) -> void:
	if mi == null: return
	if not _rel.has(g): _rel[g] = {}
	var m: Material = mi.material_override
	if not _rel[g].has(m): _rel[g][m] = SurfaceTool.new()
	_rel[g][m].append_from(mi.mesh, 0, mi.transform)
	mi.free()

func _joint_commit() -> void:
	for g: Node3D in _rel:
		for c in g.get_children():                # les pans de mur aussi : même matière, même bâtiment
			if c is MeshInstance3D and c.get_child_count() == 0 and c.visible and c.visibility_range_end == 0.0 and c.mesh is ArrayMesh and c.mesh.get_surface_count() == 1 and str(c.name).begins_with("@") \
				and c.material_override is ShaderMaterial and str(c.material_override.shader.resource_path).begins_with("res://shaders/facade"): _joint(g, c)
		for m in _rel[g]: _mi(_rel[g][m].commit(), m, Vector3.ZERO, Vector3.ZERO, g).name = "Relief"
	_rel = {}

## Un climatiseur vissé au mur (Poly Haven), sur ses deux équerres.
func _clim(g: Node3D, p: Vector3, n: Vector3) -> void:
	var root := Cat.inst("ph/exterior_aircon_unit")
	if root == null: return
	var ch := root.find_child("exterior_aircon_unit_rusted*", true, false) as MeshInstance3D
	if ch == null: ch = root.find_children("*", "MeshInstance3D", true, false)[0]
	var bb := ch.get_aabb()
	var ba := Basis(Vector3.UP, atan2(n.x, n.z))
	var mi := MeshInstance3D.new(); mi.name = "Climatiseur"; mi.mesh = ch.mesh; mi.visibility_range_end = 70.0
	mi.transform = Transform3D(ba, p + n * (bb.size.z * 0.5 + 0.06) - ba * Vector3(bb.get_center().x, bb.position.y, bb.get_center().z))
	g.add_child(mi)
	root.free()
	var t := Vector3(n.z, 0, -n.x)
	for k: float in [-1.0, 1.0]:
		var c := p + t * k * bb.size.x * 0.32 + n * (bb.size.z * 0.5 + 0.03)
		_joint(g, _mi(_box(0.03 if absf(n.z) > 0.5 else bb.size.z + 0.06, 0.03, bb.size.z + 0.06 if absf(n.z) > 0.5 else 0.03), M.steel, c + Vector3(0, -0.015, 0), Vector3.ZERO, g))

## Une fenêtre d'étage posée sur une façade pleine : c = centre sur la face du mur, t = le long du mur, n = dehors.
func _upper_window(g: Node3D, kb: Kit.Batch, c: Vector3, t: Vector3, n: Vector3, w: float, h: float, rng: RandomNumberGenerator) -> void:
	var bl := c - t * (w * 0.5) - Vector3(0, h * 0.5, 0)        # coin bas gauche
	var br := bl + t * w
	var tl := bl + Vector3(0, h, 0)
	var tr := br + Vector3(0, h, 0)
	var surround := {"pierre": M.base}
	# encadrement : 12 cm de large, 6 cm de saillie
	var e := 0.12
	_box_at(g, (tl + tr) * 0.5 + Vector3(0, e * 0.5, 0) + n * 0.03, t * (w * 0.5 + e), Vector3(0, e * 0.5, 0), n * 0.03, M.base)
	_box_at(g, bl + Vector3(0, h * 0.5, 0) - t * (e * 0.5) + n * 0.03, t * (e * 0.5), Vector3(0, h * 0.5, 0), n * 0.03, M.base)
	_box_at(g, br + Vector3(0, h * 0.5, 0) + t * (e * 0.5) + n * 0.03, t * (e * 0.5), Vector3(0, h * 0.5, 0), n * 0.03, M.base)
	kb.run("appui", bl - t * 0.17, br + t * 0.17, n, surround)
	# vitre (couleur des sommets : numéro, cassée, rideau) et dormant
	var st := _glass_st(g)
	var gc := Color(rng.randf(), 1.0 if rng.randf() < 0.18 else 0.0, 1.0 if rng.randf() < 0.5 else 0.0)
	var o := n * 0.012
	var order := [0, 1, 2, 0, 2, 3]
	if (br - bl).cross(tr - bl).dot(n) > 0.0:        # Godot : face avant = sens horaire vue de devant
		order = [0, 2, 1, 0, 3, 2]
	for kk in order:
		var P: Vector3 = [bl, br, tr, tl][kk] + o
		st.set_normal(n)
		st.set_uv([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)][kk])
		st.set_color(gc)
		st.add_vertex(P)
	var fm := {"metal": M.frame}
	var d := n * 0.07
	kb.place("profil_fenetre", bl + d, br + d, Vector3.UP, -n, fm)
	kb.place("profil_fenetre", tl + d, tr + d, Vector3.DOWN, -n, fm)
	kb.place("profil_fenetre", bl + d, tl + d, t, -n, fm)
	kb.place("profil_fenetre", br + d, tr + d, -t, -n, fm)
	kb.place("profil_fenetre", (bl + br) * 0.5 - t * 0.03 + d, (tl + tr) * 0.5 - t * 0.03 + d, t, -n, fm, Vector3(1, 1, 0.8))
	var r := rng.randf()
	if r < 0.12:
		# condamnée : planches de contreplaqué clouées en travers
		var ply: Material = M.plywood
		for i in 3:
			var py := bl.y + h * (i + 0.5) / 3.0
			var cc := (bl + br) * 0.5 + Vector3(0, py - bl.y, 0) + n * 0.1
			var tilt := rng.randf_range(-0.15, 0.15)
			var ax := (t * cos(tilt) + Vector3.UP * sin(tilt)) * (w * 0.5 + 0.15)
			_box_at(g, cc, ax, n.cross(ax).normalized() * 0.1, n * 0.012, ply)
	elif r < 0.55:
		# volet roulant : coffre en haut, lames baissées en partie
		var down := rng.randf_range(0.15, 1.0)
		var y1 := tl.y
		var y0 := y1 - h * down
		var cc := (bl + br) * 0.5 + Vector3(0, (y0 + y1) * 0.5 - bl.y, 0) + n * 0.09
		_box_at(g, cc, t * (w * 0.5), Vector3(0, (y1 - y0) * 0.5, 0), n * 0.01, Mat.of("maison_rouleau"))
		_box_at(g, (tl + tr) * 0.5 + Vector3(0, 0.1, 0) + n * 0.1, t * (w * 0.5 + 0.02), Vector3(0, 0.1, 0), n * 0.08, M.base)

## Un pavé orienté (centre, demi-axes) dans le maillage du nœud (même mesh que _mi, mais tourné).
func _box_at(g: Node3D, c: Vector3, ax: Vector3, ay: Vector3, az: Vector3, mat: Material) -> void:
	var m := _mi(_box(2.0 * ax.length(), 2.0 * ay.length(), 2.0 * az.length()), mat, Vector3.ZERO, Vector3.ZERO, g)
	var bx := Basis(ax.normalized(), ay.normalized(), az.normalized())
	if bx.determinant() < 0.0: bx.x = -bx.x
	m.transform = Transform3D(bx, c)

## Les vitres des étages d'un nœud : un seul maillage (vitre.gdshader), fait dans _kit_commit.
var _gl := {}
var glass_up: ShaderMaterial
func _glass_st(g: Node3D) -> SurfaceTool:
	if not _gl.has(g):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_gl[g] = st
	return _gl[g]

## Doublage de plâtre sur la face du dedans d'un mur extérieur.
func _inner(gi: Node3D, axis: String, lo: float, hi: float, inner: int, s0: float, s1: float, y0: float, y1: float, inm: Material) -> void:
	if inner < 0: _piece(axis, lo - 0.02, lo, s0, s1, y0, y1, inm, gi)
	else: _piece(axis, hi, hi + 0.02, s0, s1, y0, y1, inm, gi)

func _opening(g: Node3D, d: Node3D, axis: String, lo: float, hi: float, mid: float, outer: float, osign: float,
		s0: float, s1: float, kind: String, txt: String, mat: Material, H: float, top: float, ext: bool) -> void:
	var len_ := s1 - s0
	var sc := (s0 + s1) / 2.0
	var wt := top
	var kb := _kit(g)                     # pièces du kit vues de dehors (ou dans une cloison)
	var kd := _kit(d)                     # pièces du kit vues de dedans
	var on := _nrm(axis, osign)           # vers la rue (cloison : vers le côté « lo »)
	var sv := _nrm("x" if axis == "z" else "z", 1.0)          # le long du mur
	var rid := {"metal": Mat.of("kit_rideau")}
	match kind:
		"door", "locked":
			_piece(axis, lo, hi, s0, s1, 2.3, wt, mat, g)
			# huisserie en bois peint (dormant de 8 cm) et chambranles moulurés sur les faces du dedans
			var pm: Material = Mat.of("kit_peinture")
			for e in [s0, s1 - 0.08]:
				_piece(axis, lo - 0.02, hi + 0.02, e, e + 0.08, 0.0, 2.3, pm, g)
			_piece(axis, lo - 0.02, hi + 0.02, s0, s1, 2.22, 2.3, pm, g)
			var fcs := [[lo - 0.02, -1.0], [hi + 0.02, 1.0]]
			if ext: fcs = [[lo - 0.02, -1.0]] if osign > 0 else [[hi + 0.02, 1.0]]
			for fc in fcs:
				var n := _nrm(axis, fc[1])
				var c: float = fc[0]
				kd.place("chambranle", _at(axis, c, s0 - 0.06, 0.0), _at(axis, c, s0 - 0.06, 2.36), sv, n)
				kd.place("chambranle", _at(axis, c, s1 + 0.06, 0.0), _at(axis, c, s1 + 0.06, 2.36), -sv, n)
				kd.place("chambranle", _at(axis, c, s0 - 0.06, 2.36), _at(axis, c, s1 + 0.06, 2.36), Vector3.DOWN, n)
			if kind == "locked":
				# porte à deux battants de 40 mm (kit), béquilles en inox ; chaque battant tourne sur ses gonds quand on
				# ouvre (quêtes, morceau f : open_lock)
				var lw := (len_ - 0.16) / 2.0
				var dm := {"peinture": Mat.of("kit_porte_acier")} if txt == "ARMURERIE" else {}
				var pvs := []
				for sd in [1.0, -1.0]:
					var hinge := _at(axis, mid, (s0 + 0.08) if sd > 0 else (s1 - 0.08), 0.0)
					var pv := Node3D.new(); pv.position = hinge; g.add_child(pv)
					var xv: Vector3 = sv * sd
					var pt := Transform3D(Basis(xv * (lw / 0.9), Vector3.UP * (2.22 / 2.1), xv.cross(Vector3.UP)), Vector3.ZERO)
					if Cat.has("bat/porte_metal"): Modeles.place(pv, "bat/porte_metal", pt * Modeles.porte("bat/porte_metal")); pvs.append(pv); continue
					Kit.put(pv, "porte", pt, dm)
					Kit.put(pv, "poignee", Transform3D(Basis(xv, Vector3.UP, xv.cross(Vector3.UP)), xv * (lw - 0.065) + Vector3(0, 1.05, 0)))
					pvs.append(pv)
				for sdn in [-1.0, 1.0]:
					var lb := _text(txt, 36, Color("#e6e0cf"), Vector3.ZERO, 0.0, pvs[0])
					lb.position = sv * (lw / 2.0) + Vector3(0, 2.06 if Cat.has("bat/porte_metal") else 1.62, 0) + _nrm(axis, sdn) * 0.034
					lb.rotation.y = (0.0 if sdn > 0 else PI) if axis == "z" else (PI / 2 if sdn > 0 else -PI / 2)
				leaves[txt] = pvs
		"glass", "broken", "shutter":
			_piece(axis, lo, hi, s0, s1, 0.0, 0.45, M.base, g)
			_piece(axis, lo, hi, s0, s1, 2.7, wt, mat, g)
			# vitrine : montants et traverses en aluminium 50 x 120 (kit), un montant tous les 2,2 m au plus
			var pl := mid - osign * 0.06
			var n := maxi(1, int(ceil(len_ / 2.2)))
			for i in n + 1:
				var e := s0 + len_ * float(i) / float(n)
				kb.place("profil_vitrine", _at(axis, pl, e - 0.025, 0.45), _at(axis, pl, e - 0.025, 2.7), sv, on)
			kb.run("profil_vitrine", _at(axis, pl, s0, 0.45), _at(axis, pl, s1, 0.45), on)
			kb.place("profil_vitrine", _at(axis, pl, s0, 2.7), _at(axis, pl, s1, 2.7), Vector3.DOWN, on)
			if kind == "glass":
				for i in n: _piece(axis, mid - 0.01, mid + 0.01, s0 + len_ * i / n + 0.015, s0 + len_ * (i + 1) / n - 0.015, 0.5, 2.65, M.glass, g)      # une vitre par travée
			elif kind == "broken":
				_shards(g, axis, mid, s0, s1, 0.5, 2.65)
			else:
				# rideau de fer baissé côté rue (lames ondulées du kit), son caisson en haut
				var o := outer + osign * 0.12
				var vrai := Cat.has("bat/rideau")
				if vrai:                                    # le vrai rideau roulant (Sketchfab), par travées
					var bs := Modeles.boite("bat/rideau").size; var nt := maxi(1, roundi((len_ + 0.1) / bs.x)); var lt := (len_ + 0.1) / nt
					var xr := Vector3.UP.cross(on)
					for j in nt: Modeles.place(g, "bat/rideau", Transform3D(Basis(xr * (lt / bs.x), Vector3.UP * (3.02 / bs.y), on), _at(axis, o, s0 - 0.05 + lt * (j + 0.5), 0.0)), 120.0)
				for j in (0 if vrai else 3):
					kb.run("rideau_fer", _at(axis, o, s0 - 0.05, 2.75 * j / 3.0), _at(axis, o, s1 + 0.05, 2.75 * j / 3.0), on, rid,
						Vector3(1, 2.75 / 3.0, 1))
				if not vrai: _piece(axis, minf(o, o + osign * 0.3), maxf(o, o + osign * 0.3), s0 - 0.1, s1 + 0.1, 2.75, 3.05, rid.metal, g)
				_piece(axis, mid - 0.01, mid + 0.01, s0, s1, 0.52, 2.7, M.dark, g)
		"window", "barwin", "boarded":
			_piece(axis, lo, hi, s0, s1, 0.0, 1.0, mat, g)
			_piece(axis, lo, hi, s0, s1, 2.2, wt, mat, g)
			if ext:
				# appui de fenêtre en béton dehors (kit), tablette dedans
				kb.run("appui", _at(axis, outer, s0 - 0.05, 0.94), _at(axis, outer, s1 + 0.05, 0.94), on, {"pierre": M.base})
				var fi := lo - 0.02 if osign > 0 else hi + 0.02
				_piece(axis, minf(mid, fi - osign * 0.03), maxf(mid, fi - osign * 0.03), s0 - 0.05, s1 + 0.05, 0.96, 1.0, M.base, g)
			else:
				_piece(axis, lo - 0.03, hi + 0.03, s0 - 0.05, s1 + 0.05, 0.94, 1.0, M.base, g)
			_piece(axis, mid - 0.015, mid + 0.015, s0, s1, 1.0, 2.2, M.glass if kind == "window" else (M.plank_in if kind == "boarded" else M.dark), g)
			# dormant de fenêtre (profilés du kit, 60 x 70), meneau au milieu des grandes baies
			var pf := mid - osign * 0.035
			kb.run("profil_fenetre", _at(axis, pf, s0, 1.0), _at(axis, pf, s1, 1.0), on)
			kb.place("profil_fenetre", _at(axis, pf, s0, 2.2), _at(axis, pf, s1, 2.2), Vector3.DOWN, on)
			kb.place("profil_fenetre", _at(axis, pf, s0, 1.0), _at(axis, pf, s0, 2.2), sv, on)
			kb.place("profil_fenetre", _at(axis, pf, s1, 1.0), _at(axis, pf, s1, 2.2), -sv, on)
			if len_ > 1.4:
				kb.place("profil_fenetre", _at(axis, pf, sc - 0.03, 1.0), _at(axis, pf, sc - 0.03, 2.2), sv, on)
			if kind == "barwin":
				# barreaux ronds Ø 16 mm au pas de 12 cm, deux traverses
				var o := outer + osign * 0.06
				var k := s0 + 0.1
				while k < s1 - 0.05:
					kb.add("barreau", Transform3D(Basis(Vector3(0, 1.3, 0), sv, Vector3.UP.cross(sv)), _at(axis, o, k, 0.95)))
					k += 0.12
				for y in [1.25, 1.95]:
					kb.run("barreau", _at(axis, o, s0, y), _at(axis, o, s1, y), on)
			elif kind == "boarded":
				var o := outer + osign * 0.05
				for b in [[1.3, 0.12], [1.62, -0.08], [1.95, 0.05]]:
					var p := _mi(_box(len_ + 0.4, 0.18, 0.04) if axis == "z" else _box(0.04, 0.18, len_ + 0.4), M.plank, _at(axis, o, sc, b[0]), Vector3.ZERO, g)
					if axis == "z": p.rotation.z = b[1]
					else: p.rotation.x = b[1]
		"dock":
			# quai de livraison : grand rideau de fer à moitié levé (kit), montants rayés jaune et noir, butoirs de quai
			_piece(axis, lo, hi, s0, s1, 2.9, wt, mat, g)
			_piece(axis, lo - 0.02, hi + 0.02, s0, s1, 2.82, 2.9, M.frame, g)
			for e in [s0, s1 - 0.12]:
				_piece(axis, lo - 0.03, hi + 0.03, e, e + 0.12, 0.0, 2.9, M.yellow, g)
				var y := 0.15
				while y < 2.8:
					_piece(axis, minf(outer, outer + osign * 0.035), maxf(outer, outer + osign * 0.035), e, e + 0.12, y, y + 0.16, M.rubber, g)
					y += 0.4
			var o := outer + osign * 0.1
			kb.run("rideau_fer", _at(axis, o, s0 + 0.1, 2.05), _at(axis, o, s1 - 0.1, 2.05), on, rid, Vector3(1, 0.8, 1))
			_piece(axis, minf(o, o + osign * 0.35), maxf(o, o + osign * 0.35), s0 - 0.05, s1 + 0.05, 2.85, 3.2, rid.metal, g)
			for e in [s0 - 0.2, s1 + 0.2]:
				kb.add("butoir", Transform3D(Basis(Vector3.UP.cross(on), Vector3.UP, on), _at(axis, outer, e, 0.22)))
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

## Barreaux de cellule (kit : ronds Ø 16 mm au pas de 12 cm) et leurs trois traverses, en un seul MultiMesh par grille.
func _bars(g: Node3D, axis: String, mid: float, s0: float, s1: float, h: float) -> void:
	var sv := _nrm("x" if axis == "z" else "z", 1.0)
	var xf := []
	var k := s0 + 0.08
	while k < s1 - 0.03:
		xf.append(Transform3D(Basis(Vector3(0, h, 0), sv, Vector3.UP.cross(sv)), _at(axis, mid, k, 0.0)))
		k += 0.12
	for y in [0.06, 1.1, h - 0.15]:
		var a := _at(axis, mid, s0, y)
		xf.append(Transform3D(Basis(sv * (s1 - s0) * 1.0, Vector3.UP, sv.cross(Vector3.UP)), a))
	Kit.many(g, "barreau", xf)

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
			_prod_c.append(_pc(pal, rng))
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

func _lamp(id: String, parent: Node3D, at: Vector3, col: Color, energy: float, rng_: float, tube_mat: Material, steady := false) -> void:
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng_
	l.position = at
	l.shadow_enabled = false
	parent.add_child(l)
	if not lights.has(id): lights[id] = []
	lights[id].append([l, tube_mat, energy, steady])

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
		_prod_c.append(_pc(PAL_PHARMA, rng))
	# la réserve, derrière la porte fermée à clé : étagères de métal, cartons de médicaments, frigo
	var rr := RandomNumberGenerator.new(); rr.seed = 77
	for x in [2.7, 5.3, 7.9]:
		_rack(d, Vector3(x, 0, 59.2), 0.0, 2.2, 0.6, 2.0, 0.6, rr, PAL_BOX)
	_prop("cardboard_box_01", Vector3(0.6, 0.5, 0.6), Vector3(10.4, 0, 60.0), 0.4, d, true)
	_prop("cardboard_box_01", Vector3(0.6, 0.5, 0.6), Vector3(10.5, 0.5, 60.1), 1.1, d)
	_prop("cardboard_box_01", Vector3(0.6, 0.5, 0.6), Vector3(11.3, 0, 59.6), 0.1, d, true)
	_prop("cardboard_box_01", Vector3(0.6, 0.5, 0.6), Vector3(13.4, 0, 60.1), 0.05, d, true)   # le stabilisant est posé dessus (quetes.gd)
	_prop("medical_box", Vector3(0.45, 0.3, 0.35), Vector3(14.3, 0, 60.4), -0.3, d)
	_prop("medical_box", Vector3(0.45, 0.3, 0.35), Vector3(12.6, 0, 60.5), 0.5, d)
	if Cat.has("bat/pharmacie"):
		for x in [13.35, 14.4]: _prop("bat/pharmacie", Vector3(0.9, 0.95, 0.4), Vector3(x, 1.35, 59.36), 0.0, d)   # armoires à pharmacie (Sketchfab)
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
	_prods(d)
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
		var f := _mi(_box(0.02, 0.85, 0.4), _tint("batiments_toile", col), Vector3(0, -0.45, 0.55 + 0.4 * i), Vector3.ZERO, fg)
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
	if Cat.has("bureau/classeur"):          # le vrai meuble de bureau (Sketchfab) : classeur à tiroirs et caisson à roulettes
		var cb := Cat.inst("bureau/classeur"); cb.position = Vector3(-14.9, 0, 59.2); cb.rotation.y = PI / 2; d.add_child(cb)
	else:
		for z in [58.4, 59.2]:
			_cabinet(d, Vector3(-14.9, 0, z + 0.4), PI / 2)
	L.block(-15.3, 58.0, -14.6, 59.8, 1.3)
	_prop("wall_clock", Vector3(0.35, 0.35, 0.08), Vector3(-15.6, 2.3, 65.3), 0.0, d)
	_prop("office_notepads", Vector3(0.3, 0.05, 0.3), Vector3(-16.0, 0, 62.2), 0.7, d)
	_prop("Megaphone_01", Vector3(0.37, 0.3, 0.23), Vector3(-17.2, 0.78, 59.3), 0.6, d)
	_prop("security_camera_02", Vector3(0.14, 0.2, 0.36), Vector3(-15.0, 2.9, 65.4), -2.4, d)
	# les cellules : bat-flanc de béton, cuvette, couverture
	for c in [[58.2, 60.8], [62.2, 64.8]]:
		_slab(Vector3(-3.85, 0, c[0] + 0.1), Vector3(-2.83, 0.45, c[1] - 0.1), M.concrete, d)
		L.block(-3.85, c[0] + 0.1, -2.83, c[1] - 0.1, 0.45)
		_mi(_box(0.4, 0.4, 0.5), M.white, Vector3(-8.6, 0.2, c[0] + 0.45), Vector3.ZERO, d)
	_slab(Vector3(-3.8, 0.45, 59.0), Vector3(-2.9, 0.5, 60.2), _tint("batiments_toile", Color("#4c5743")), d)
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
	var arm := Modeles.pose(d, "bat/ratelier", Vector3(-3.09, 0, 70.2), 0.0)       # la vraie armoire aux fusils (Sketchfab)
	if arm: arm.scale = Vector3(1.0, 1.25, 1.35)
	else: _slab(Vector3(-2.88, 0.55, 69.3), Vector3(-2.82, 2.05, 71.1), M.wood, d)
	for i in (0 if arm else 8):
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
	_prods(d)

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
	var t: Array = []; var c: Array = []
	for i in n:
		var b := Basis(Vector3.RIGHT, rng.randf_range(-0.15, 0.15)) * Basis(Vector3.UP, PI / 2) * Basis.from_scale(Vector3(0.21 / Emballage.SX, 0.28 / Emballage.SY, 0.006 / Emballage.SZ))
		var p := at + Vector3(0.005 * i, rng.randf_range(-h / 2.0 + 0.15, h / 2.0 - 0.15), rng.randf_range(-w / 2.0 + 0.12, w / 2.0 - 0.12))
		t.append(Transform3D(b, p))
		c.append(Emballage.cell(7, 3, rng.randf_range(0.7, 1.0)))     # feuille écrite à la main (tools/emballages.py)
	_multi(Emballage.box(), Emballage.material(), t, c, parent)


# ------------------------------------------------------------------ l'hôpital
func _cyl(r: float, h: float) -> Mesh:
	return Bloc.cyl(r, h, 12)

## Lit d'hôpital : cadre de métal à roulettes, matelas, dossier relevé, barrières. Repère : long selon z, tête en -z.
func _bed(parent: Node3D, at: Vector3, ry: float, sheet: Material, body := false) -> void:
	var n := Node3D.new(); n.position = at; n.rotation.y = ry; parent.add_child(n)
	if Cat.has("hopital/lit"):
		# le vrai lit médicalisé (Sketchfab) : long en x, tête à +x → un quart de tour, tête à -z ;
		# ramené à 1,1 m de large (barrières comprises), dossier relevé, matelas à 0,77 m
		var m := Cat.inst("hopital/lit"); m.rotation.y = PI / 2; m.scale = Vector3(1.0, 1.0, 0.75); n.add_child(m)
		if sheet != M.sheet:
			_mi(_box(0.62, 0.012, 0.5), M.blood, Vector3(-0.08, 0.785, 0.55), Vector3(0, 0.35, 0), n)
		if body:
			var bb := _mi(CapsuleMesh.new(), M.sheet, Vector3(0, 0.9, 0.3), Vector3(PI / 2 + 0.06, 0, 0), n)
			(bb.mesh as CapsuleMesh).radius = 0.2; (bb.mesh as CapsuleMesh).height = 1.5
			bb.scale = Vector3(1.15, 1.0, 0.65)
			_mi(_box(0.36, 0.012, 0.5), M.blood, Vector3(0.05, 1.0, 0.2), Vector3(0.05, 0.3, 0), n)
			_mi(_box(0.3, 0.008, 0.45), M.blood, Vector3(0.18, 0.79, 0.8), Vector3(0, -0.4, 0), n)
		_block(at, Vector3(1.1, 1.0, 2.16), ry)
		return
	for x in [-0.42, 0.42]:
		for z in [-0.92, 0.92]:
			_mi(_box(0.04, 0.46, 0.04), M.steel, Vector3(x, 0.27, z), Vector3.ZERO, n)
			_mi(_box(0.06, 0.08, 0.08), M.rubber, Vector3(x, 0.04, z), Vector3.ZERO, n)
	_mi(_box(0.9, 0.06, 2.0), M.steel, Vector3(0, 0.5, 0), Vector3.ZERO, n)
	_mi(_box(0.86, 0.14, 1.3), M.mattress, Vector3(0, 0.6, 0.33), Vector3.ZERO, n)
	_mi(_box(0.86, 0.14, 0.75), M.mattress, Vector3(0, 0.74, -0.62), Vector3(0.45, 0, 0), n)
	_mi(_box(0.92, 0.75, 0.04), M.steel, Vector3(0, 0.78, -1.0), Vector3.ZERO, n)
	_mi(_box(0.92, 0.42, 0.04), M.steel, Vector3(0, 0.66, 1.0), Vector3.ZERO, n)
	for x in [-0.47, 0.47]:
		_mi(_box(0.03, 0.22, 0.85), M.steel, Vector3(x, 0.82, -0.25), Vector3.ZERO, n)
	_mi(_box(0.94, 0.025, 1.3), sheet, Vector3(0, 0.68, 0.34), Vector3.ZERO, n)
	for x in [-0.475, 0.475]:
		_mi(_box(0.015, 0.28, 1.3), sheet, Vector3(x, 0.56, 0.34), Vector3.ZERO, n)
	_mi(_box(0.55, 0.1, 0.32), M.sheet, Vector3(0, 0.9, -0.78), Vector3(0.45, 0, 0), n)
	if body:
		# quelqu'un sous le drap, taché de sang
		var b := _mi(CapsuleMesh.new(), M.sheet, Vector3(0, 0.86, 0.15), Vector3(PI / 2 + 0.08, 0, 0), n)
		(b.mesh as CapsuleMesh).radius = 0.2; (b.mesh as CapsuleMesh).height = 1.55
		b.scale = Vector3(1.15, 1.0, 0.7)
		_mi(_box(0.36, 0.012, 0.5), M.blood, Vector3(0.05, 0.95, 0.05), Vector3(0.05, 0.3, 0), n)
		_mi(_box(0.3, 0.008, 0.45), M.blood, Vector3(0.18, 0.7, 0.75), Vector3(0, -0.4, 0), n)
	_block(at, Vector3(0.95, 0.9, 2.05), ry)

## Brancard : plus haut, plus étroit, croisillons ; repère : long selon z.
func _stretcher(parent: Node3D, at: Vector3, ry: float, blood := false, tilt := 0.0) -> void:
	var n := Node3D.new(); n.position = at; n.rotation = Vector3(0, ry, tilt); parent.add_child(n)
	if Cat.has("hopital/brancard"):
		# le vrai brancard d'urgences (Sketchfab) : long en x → un quart de tour ; matelas à 0,82 m
		var m := Cat.inst("hopital/brancard"); m.rotation.y = PI / 2; n.add_child(m)
		if blood:
			_mi(_box(0.34, 0.01, 0.6), M.blood, Vector3(-0.05, 0.83, -0.25), Vector3(0, 0.3, 0), n)
		if absf(tilt) < 0.1: _block(at, Vector3(0.88, 0.95, 2.0), ry)
		return
	for z in [-0.75, 0.75]:
		_mi(_box(0.04, 0.85, 0.04), M.steel, Vector3(0, 0.42, z * 0.6), Vector3(0.55 * signf(z), 0, 0), n)
		_mi(_box(0.5, 0.04, 0.04), M.steel, Vector3(0, 0.06, z), Vector3.ZERO, n)
		for x in [-0.25, 0.25]:
			_mi(_box(0.05, 0.08, 0.08), M.rubber, Vector3(x, 0.04, z), Vector3.ZERO, n)
	_mi(_box(0.58, 0.05, 1.95), M.steel, Vector3(0, 0.84, 0), Vector3.ZERO, n)
	_mi(_box(0.55, 0.08, 1.85), M.mattress, Vector3(0, 0.9, 0), Vector3.ZERO, n)
	var sh := _mi(_box(0.6, 0.02, 1.2), M.sheet, Vector3(0.03, 0.955, 0.25), Vector3(0, 0.08, 0), n)
	sh.rotation.z = 0.03
	if blood:
		_mi(_box(0.34, 0.01, 0.6), M.blood, Vector3(-0.05, 0.97, -0.25), Vector3(0, 0.3, 0), n)
	if absf(tilt) < 0.1: _block(at, Vector3(0.6, 0.95, 1.95), ry)

## Rangée de sièges d'attente (poutre, pieds, assises, dossiers) ; repère : le long de x, assis face à +z.
func _seats(parent: Node3D, at: Vector3, ry: float, count: int) -> void:
	var n := Node3D.new(); n.position = at; n.rotation.y = ry; parent.add_child(n)
	var w := count * 0.55
	_mi(_box(w, 0.06, 0.08), M.steel, Vector3(0, 0.36, 0), Vector3.ZERO, n)
	for x in [-w / 2.0 + 0.1, w / 2.0 - 0.1]:
		_mi(_box(0.05, 0.36, 0.45), M.steel, Vector3(x, 0.18, 0), Vector3.ZERO, n)
	for i in count:
		var x := -w / 2.0 + 0.275 + i * 0.55
		if i == 2 and count > 4: continue        # un siège arraché
		_mi(_box(0.48, 0.05, 0.44), M.seat, Vector3(x, 0.44, 0.02), Vector3(-0.06, 0, 0), n)
		_mi(_box(0.48, 0.42, 0.04), M.seat, Vector3(x, 0.72, -0.22), Vector3(-0.15, 0, 0), n)
	_block(at, Vector3(w, 0.8, 0.5), ry)

## Fauteuil roulant (renversé ou non) ; repère : assis face à +z.
func _wheelchair(parent: Node3D, at: Vector3, ry: float, fallen := false) -> void:
	var n := _prop("wheelchair_01", Vector3(0.66, 0.92, 0.9), at, ry + PI, parent)      # R5 a : un vrai fauteuil roulant (Poly Haven)
	if fallen:
		n.rotation.z = PI / 2 - 0.1; n.position.y = 0.33

## Pied à perfusion (poche vide), debout ou tombé.
func _iv(parent: Node3D, at: Vector3, fallen := false) -> void:
	var n := Node3D.new(); n.position = at; parent.add_child(n)
	if fallen:
		n.rotation = Vector3(0, 0.7, PI / 2 - 0.05); n.position.y = 0.08
	if Cat.has("hopital/perfusion"):
		n.add_child(Cat.inst("hopital/perfusion"))       # le vrai pied à perfusion (Sketchfab), 1,9 m
		if fallen: n.position.y = 0.2
		return
	_mi(_cyl(0.012, 1.9), M.steel, Vector3(0, 0.95, 0), Vector3.ZERO, n)
	for a in 4:
		_mi(_box(0.5, 0.02, 0.03), M.steel, Vector3(0, 0.05, 0), Vector3(0, a * PI / 4.0, 0), n)
	_mi(_box(0.3, 0.012, 0.012), M.steel, Vector3(0, 1.88, 0), Vector3.ZERO, n)
	_mi(_box(0.12, 0.2, 0.03), M.glass, Vector3(0.12, 1.72, 0), Vector3.ZERO, n)

## Plaque au-dessus d'une porte (couleur, texte), face vers ry.
func _plate(parent: Node3D, at: Vector3, ry: float, w: float, mat: Material, txt: String, size: int, col := Color("#eef0f2")) -> void:
	var n := Node3D.new(); n.position = at; n.rotation.y = ry; parent.add_child(n)
	_mi(_box(w, size * 0.0046 + 0.12, 0.03), mat, Vector3.ZERO, Vector3.ZERO, n)
	var lb := _text(txt, size, col, Vector3(0, 0, 0.055), 0.0, n)
	lb.position = Vector3(0, 0, 0.055)

## Panneau « SORTIE » vert lumineux.
func _exit(parent: Node3D, at: Vector3, ry: float) -> void:
	_plate(parent, at, ry, 0.62, M.exit, "SORTIE", 40, Color("#f4fff6"))

func _hopital(d: Node3D, g: Node3D) -> void:
	_prod_t = []; _prod_c = []
	var rng := RandomNumberGenerator.new(); rng.seed = 97
	# ---- façade des urgences (sud, sur la rue) : bandeau, enseigne rouge, nom, panneau « H », condamnée par l'armée
	_slab(Vector3(40.1, 3.35, 96.98), Vector3(77.9, 3.7, 97.2), M.white, g)
	_slab(Vector3(52.4, 2.76, 96.97), Vector3(61.6, 3.32, 97.2), M.red, g)
	for y in [6.72, 10.12]:
		_slab(Vector3(40.1, y - 0.1, 97.08), Vector3(77.9, y + 0.1, 97.2), M.base, g)
	_text("URGENCES", 170, Color("#ffffff"), Vector3(57.0, 3.04, 96.9), PI, g, 10)
	_text("CENTRE HOSPITALIER", 210, Color("#dcdad2"), Vector3(59.0, 9.75, 97.12), PI, g, 8)
	_slab(Vector3(74.9, 4.1, 96.98), Vector3(76.5, 5.7, 97.2), M.hblue, g)
	_text("H", 330, Color("#ffffff"), Vector3(75.7, 4.9, 96.92), PI, g)
	# les portes vitrées des urgences : panneaux de bois cloués, inscriptions de l'armée
	for i in 3:
		var x0 := 54.1 + i * 1.95
		var p := _slab(Vector3(x0, 0.02, 97.06), Vector3(x0 + 1.9, 2.66, 97.13), M.plywood, g)
		p.rotation.z = [0.01, -0.012, 0.006][i]
	_text("ZONE CONDAMNÉE", 150, Color("#d0261a"), Vector3(57.0, 2.0, 96.99), PI, g, 8)
	_text("ARMÉE · ENTRÉE INTERDITE", 80, Color("#ece6d6"), Vector3(57.0, 1.55, 96.99), PI, g, 8)
	_text("X", 260, Color("#b81d14"), Vector3(62.5, 1.6, 97.06), PI, g)
	# devant : un mur de sacs de sable, des blocs de béton, une ambulance abandonnée
	if G.act2:
		G.act2.put("concrete_road_barrier", 2.2, 50.4, 95.2, 0.35)
		G.act2.put("concrete_road_barrier", 2.2, 64.2, 95.3, -0.3)
		G.act2.put("treteau", 1.8, 67.6, 95.6, 0.1)
		G.act2.put("ambulance", 6.0, 45.0, 93.2, PI / 2 + 0.22)
	_papers(58.0, 94.0, 0.9)
	# le tri de l'armée devant les urgences : cinq housses mortuaires alignées sur le trottoir, un brancard de campagne
	if Cat.has("hopital/housses"):
		var hh := Cat.inst("hopital/housses"); hh.position = Vector3(70.4, 0.02, 93.3); hh.rotation.y = 0.04; g.add_child(hh)
		L.floor_decal("blood_floor_1", 72.3, 94.4, 1.0, 0.6, Color.WHITE, true)
	if Cat.has("hopital/brancard_armee"):
		var ba := Cat.inst("hopital/brancard_armee"); ba.position = Vector3(75.2, 0.0, 93.7); ba.rotation.y = PI / 2 - 0.25; g.add_child(ba)
	_sandbags(g, 53.2, 60.9, 95.75, 7, rng)
	_sandbags(g, 61.6, 64.6, 95.75, 4, rng)
	# ---- l'arrière : le quai de livraison sur la ruelle du barrage
	_text("LIVRAISONS", 120, Color("#2b2d2f"), Vector3(70.5, 3.75, 112.86), 0.0, g)
	_text("QUAI 2", 90, Color("#2b2d2f"), Vector3(67.6, 2.2, 112.86), 0.0, g)
	_prop("industrial_caged_sconce", Vector3(0.25, 0.35, 0.25), Vector3(68.2, 3.0, 112.95), 0.0, g)
	_prop("cardboard_box_01", Vector3(0.6, 0.5, 0.6), Vector3(73.4, 0, 113.4), 0.3, g, true)
	_prop("cardboard_box_01", Vector3(0.6, 0.5, 0.6), Vector3(73.5, 0.5, 113.4), 0.9, g)
	_prop("cardboard_box_01", Vector3(0.5, 0.45, 0.5), Vector3(74.2, 0, 113.3), -0.4, g, true)
	_prop("trashbag", Vector3(0.7, 0.6, 0.6), Vector3(65.3, 0, 113.3), 0.5, g)
	_prop("trashbag", Vector3(0.6, 0.5, 0.6), Vector3(66.0, 0, 113.4), 1.7, g)
	_prop("metal_trash_can", Vector3(0.7, 1.0, 0.7), Vector3(64.4, 0, 113.4), 0.0, g, true)
	_pallet(g, Vector3(75.6, 0, 113.5), 0.1, 2, rng)
	_prop("hand_truck", Vector3(0.6, 1.3, 0.5), Vector3(72.6, 0, 113.3), 2.4, g)
	_papers(70.0, 114.4, 2.0)
	# ---- le labo de recherche (x 41–50, z 98–102) : paillasses, la machine de synthèse, armoire, serveurs
	_counter(d, Vector3(41.0, 0, 97.85), Vector3(48.6, 0, 98.6), M.white, 0.92)
	_counter(d, Vector3(42.6, 0, 100.25), Vector3(47.4, 0, 100.95), M.white, 0.92)
	for pp in [["microscope", 42.0, 98.25, 0.0], ["chemistry_set", 43.6, 98.25, 0.2], ["ordinateur", 45.3, 98.2, 0.0],
			["bunsen_burner", 46.7, 98.3, 0.0], ["medical_box", 47.9, 98.25, -0.3], ["vintage_microscope", 43.3, 100.6, PI / 2],
			["chemistry_set", 45.0, 100.6, 1.4], ["binder_notebook", 46.5, 100.55, 0.6], ["ordinateur", 47.0, 100.7, PI]]:
		var sz := Vector3(0.5, 0.45, 0.3) if pp[0] == "ordinateur" else Vector3(0.4, 0.4, 0.35)
		if pp[0] == "binder_notebook": sz = Vector3(0.3, 0.05, 0.25)
		_prop(pp[0], sz, Vector3(pp[1], 0.92, pp[2]), pp[3], d)
	_prop("armoire_labo", Vector3(1.2, 2.0, 0.5), Vector3(50.98, 0, 98.75), -PI / 2, d, true)
	# frigo à échantillons, vide, porte ouverte
	_slab(Vector3(40.9, 0, 101.9), Vector3(41.7, 1.9, 102.75), M.white, d)
	_slab(Vector3(41.7, 0.1, 101.95), Vector3(41.72, 1.8, 102.7), M.dark, d)
	var fd := _mi(_box(0.03, 1.7, 0.75), M.glass, Vector3(42.05, 0.95, 101.62), Vector3(0, 1.1, 0), d)
	fd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	L.block(40.9, 101.9, 41.7, 102.75, 1.9)
	# la machine de synthèse : c'est ici que le vaccin sera fini (quête 5, morceau f)
	_slab(Vector3(50.4, 0, 100.0), Vector3(51.3, 1.75, 101.8), M.machine, d)
	_slab(Vector3(50.38, 0.12, 100.05), Vector3(50.4, 1.68, 101.75), M.white, d)
	_slab(Vector3(50.36, 1.05, 100.25), Vector3(50.38, 1.5, 100.95), M.screen, d)
	_slab(Vector3(50.37, 0.3, 101.05), Vector3(50.4, 1.0, 101.7), M.glass, d)
	for i in 4:
		_slab(Vector3(50.37, 1.58, 101.1 + i * 0.14), Vector3(50.39, 1.62, 101.14 + i * 0.14), M.led_g if i != 2 else M.led_r, d)
	for r in 3:
		for c in 5:
			_mi(_cyl(0.018, 0.12), M.glass, Vector3(50.6, 0.42 + r * 0.22, 101.13 + c * 0.12), Vector3.ZERO, d)
	_text("SYNTHÈSE", 64, Color("#1d2a36"), Vector3(50.32, 1.6, 100.6), -PI / 2, d)
	_slab(Vector3(50.55, 1.75, 100.3), Vector3(51.15, 2.05, 100.9), M.steel, d)       # centrifugeuse dessus
	L.block(50.4, 100.0, 51.3, 101.8, 1.75)
	if Cat.has("bat/machine"): _prop("bat/machine", Vector3(0.8, 1.6, 1.0), Vector3(50.95, 0, 102.35), 0.0, d, true)       # la hotte du labo (Sketchfab)
	if Cat.has("objet/seringue"):
		for q in [[43.0, 98.35, 0.4], [46.1, 100.45, 1.9]]: Modeles.pose(d, "objet/seringue", Vector3(q[0], 0.925, q[1]), q[2], 1.0, 20.0)
		for q in [[42.5, 98.2], [42.62, 98.3], [44.4, 98.3], [45.8, 100.5], [45.9, 100.62]]: Modeles.pose(d, "objet/fiole", Vector3(q[0], 0.92, q[1]), q[0], 1.0, 20.0)
	# verre brisé, sang, papiers ; le tube du labo grésille
	for i in 26:
		var p := Vector3(rng.randf_range(42.0, 48.5), 0.01, rng.randf_range(99.0, 102.6))
		_prod_t.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(0.4, 0.1, 0.5)), p))
		_prod_c.append(Emballage.cell(5, 3, rng.randf_range(0.8, 1.0)))
	L.floor_decal("blood_floor_1", 44.6, 101.8, 1.4, 0.4, Color.WHITE, true)
	L.floor_decal("dirt_0", 46.0, 99.5, 2.6, 0.0, Color.WHITE, true)
	_papers(44.0, 99.4, 0.7, d)
	var fl: MeshInstance3D = _tube(d, Vector3(46.0, 3.24, 100.4), 0.0, M.tube.duplicate())
	_lamp("hopital", d, Vector3(46.0, 2.8, 100.4), Color(0.86, 0.95, 1.0), 1.2, 8.0, fl.material_override)
	_tube(d, Vector3(46.0, 3.24, 98.9), 0.0, M.tube_off)
	# ---- le hall des urgences (x 52–66) : accueil, sièges d'attente, brancards, sang vers le couloir
	_counter(d, Vector3(52.2, 0, 100.5), Vector3(55.9, 0, 101.15), M.hblue, 1.05)
	_prop("ordinateur", Vector3(0.5, 0.45, 0.25), Vector3(53.4, 1.05, 100.8), PI, d)
	_prop("office_notepads", Vector3(0.3, 0.05, 0.3), Vector3(55.0, 1.05, 100.8), 0.4, d)
	_prop("chaise_bureau", Vector3(0.65, 1.0, 0.65), Vector3(53.8, 0, 99.6), 2.6, d)
	for x in [52.6, 55.5]:
		_slab(Vector3(x, 2.88, 100.84), Vector3(x + 0.02, 3.3, 100.86), M.steel, d)
	_plate(d, Vector3(54.05, 2.68, 100.85), 0.0, 3.4, M.hblue, "ACCUEIL DES URGENCES", 64)
	_seats(d, Vector3(63.0, 0, 98.3), 0.0, 6)
	_seats(d, Vector3(63.0, 0, 101.6), PI, 6)
	_stretcher(d, Vector3(57.6, 0, 99.6), 0.35, true)
	_stretcher(d, Vector3(60.2, 0.35, 102.3), 1.4, false, PI / 2 - 0.1)
	_wheelchair(d, Vector3(66.2, 0, 99.5), -0.8, true)
	_iv(d, Vector3(58.7, 0, 98.7), true)
	# R5 a : béquilles contre le comptoir, chariot à café renversé du personnel, fauteuils d'attente, caméra
	_prop("vintage_crutches_01", Vector3(0.4, 1.3, 0.2), Vector3(56.1, 0, 101.4), 0.2, d).rotation.x = -0.25
	_prop("CoffeeCart_01", Vector3(1.5, 1.2, 0.75), Vector3(65.2, 0, 102.6), PI, d, true)
	_prop("modern_arm_chair_01", Vector3(0.75, 0.9, 0.8), Vector3(65.3, 0, 98.0), -0.6, d)
	_prop("security_camera_02", Vector3(0.14, 0.2, 0.36), Vector3(52.6, 2.95, 98.4), -2.3, d)
	_prop("medical_tape", Vector3(0.06, 0.035, 0.06), Vector3(58.2, 0, 100.4), 0.0, d)
	if Cat.has("butin/badge"):                  # le badge d'un médecin, tombé avec son cordon (Sketchfab)
		var bg := Cat.inst("butin/badge"); bg.position = Vector3(57.1, 0.008, 100.9); bg.rotation = Vector3(-PI / 2, 0.9, 0.0); d.add_child(bg)
	_prop("medical_tape", Vector3(0.06, 0.035, 0.06), Vector3(54.8, 1.05, 100.7), 0.0, d)
	L.floor_decal("blood_drag", 58.4, 101.6, 2.0, 0.3, Color.WHITE, true)
	L.floor_decal("blood_floor_0", 57.4, 98.9, 1.4, 0.0, Color.WHITE, true)
	L.floor_decal("dirt_1", 62.0, 100.0, 3.0, 0.7, Color.WHITE, true)
	_papers(54.3, 102.6, 0.2, d)
	_papers(64.0, 100.0, 1.9, d)
	var sec := _mi(_box(0.3, 0.12, 0.08), _plain(Color("#ff2a1a"), 0.4, 0.0, 4.0), Vector3(57.0, 3.0, 98.0), Vector3.ZERO, d)
	_lamp("hopital", d, Vector3(57.0, 2.6, 98.8), Color(1.0, 0.22, 0.15), 1.0, 9.0, sec.material_override)
	_tube(d, Vector3(59.0, 3.24, 100.5), 0.0, M.tube_off)
	_tube(d, Vector3(63.5, 3.24, 100.0), 0.0, M.tube_off)
	# ---- la salle de soins (x 68–76) : trois box à rideaux
	for k in 3:
		var bx := 69.4 + k * 3.0
		_bed(d, Vector3(bx, 0, 99.0), 0.0, M.sheet if k != 1 else M.sheet_g)
		_slab(Vector3(bx + 0.7, 0, 98.0), Vector3(bx + 1.15, 1.2, 98.45), M.steel, d)
		_slab(Vector3(bx + 0.72, 0.9, 98.45), Vector3(bx + 1.13, 1.15, 98.47), M.screen if k == 0 else M.dark, d)
	for x in [70.95, 73.95]:
		_slab(Vector3(x, 2.42, 97.85), Vector3(x + 0.04, 2.46, 101.0), M.steel, d)
	_slab(Vector3(67.7, 2.42, 100.98), Vector3(77.1, 2.46, 101.02), M.steel, d)
	_slab(Vector3(70.96, 0.3, 97.9), Vector3(70.99, 2.4, 100.9), M.curtain, d)
	_slab(Vector3(73.96, 0.3, 97.9), Vector3(73.99, 2.4, 99.6), M.curtain, d)
	_slab(Vector3(67.8, 0.3, 100.98), Vector3(69.4, 2.4, 101.01), M.curtain, d)
	_slab(Vector3(74.1, 0.3, 100.98), Vector3(77.0, 2.4, 101.01), M.curtain, d)
	L.block(70.9, 97.9, 71.05, 100.9, 2.4)
	L.block(67.8, 100.9, 69.4, 101.05, 2.4)
	L.block(74.1, 100.9, 77.0, 101.05, 2.4)
	L.wall_decal("blood_wall_1", 75.5, 101.0, Vector3(0, 0, 1), 1.2, 1.0, 1.0, 0.0, Color.WHITE, true)
	L.floor_decal("blood_floor_1", 75.4, 101.8, 1.2, 0.2, Color.WHITE, true)
	_iv(d, Vector3(68.3, 0, 98.3))
	_iv(d, Vector3(76.6, 0, 98.3))
	# ---- le couloir (z 104–105) : mains courantes, brancard, fauteuil, panneaux, tubes
	for side in [[103, 103.66, 103.72], [106, 106.28, 106.34]]:
		var holes: Array = []
		for wl in BUILDINGS.hopital.walls:
			if wl[0] == "z" and wl[1] == side[0]: holes = wl[4]
		var s0 := 40.85
		var runs := []
		for h in holes:
			runs.append([s0, float(h[0]) - 0.1]); s0 = float(h[1]) + 0.1
		runs.append([s0, 77.15])
		for rn in runs:
			if rn[1] - rn[0] > 0.3:
				_slab(Vector3(rn[0], 0.86, side[1]), Vector3(rn[1], 0.92, side[2]), M.wood, d)
	_stretcher(d, Vector3(61.3, 0, 105.75), PI / 2, false)
	_wheelchair(d, Vector3(48.6, 0, 104.3), 2.2)
	_iv(d, Vector3(55.0, 0, 105.9), true)
	L.floor_decal("blood_drag", 52.0, 104.9, 2.2, PI / 2, Color.WHITE, true)
	L.floor_decal("dirt_0", 66.0, 104.8, 3.0, 0.0, Color.WHITE, true)
	L.floor_decal("dirt_1", 44.0, 105.0, 2.6, 1.0, Color.WHITE, true)
	_papers(57.5, 104.4, 1.2, d)
	_papers(70.5, 105.4, 0.4, d)
	# panneaux au-dessus des portes : côté couloir des cloisons z 103 (face +z) et z 106 (face -z)
	_plate(d, Vector3(46.0, 2.62, 103.68), 0.0, 2.3, M.yellow, "LABORATOIRE DE RECHERCHE", 44, Color("#141414"))
	_plate(d, Vector3(59.0, 2.68, 103.68), 0.0, 2.2, M.red, "URGENCES", 70)
	_plate(d, Vector3(71.0, 2.62, 103.68), 0.0, 1.6, M.hblue, "SOINS", 56)
	_plate(d, Vector3(45.0, 2.62, 106.32), PI, 2.2, M.hblue, "BLOC OPÉRATOIRE", 50)
	_plate(d, Vector3(53.0, 2.62, 106.32), PI, 1.6, M.white, "CHAMBRE 12", 50, Color("#1e2226"))
	_plate(d, Vector3(59.0, 2.62, 106.32), PI, 1.6, M.white, "CHAMBRE 14", 50, Color("#1e2226"))
	_plate(d, Vector3(65.0, 2.55, 106.32), PI, 1.6, M.white, "RÉSERVE", 50, Color("#1e2226"))
	_exit(d, Vector3(65.0, 3.0, 106.32), PI)
	# panneau suspendu au milieu du couloir : on le lit en venant du quai (vers l'ouest)
	_slab(Vector3(63.0, 2.95, 104.9), Vector3(63.02, 3.3, 104.92), M.steel, d)
	var hs := Node3D.new(); hs.position = Vector3(63.0, 2.72, 104.9); d.add_child(hs)
	_mi(_box(0.04, 0.4, 1.9), M.hblue, Vector3.ZERO, Vector3.ZERO, hs)
	_text("LABO · BLOC · URGENCES", 38, Color("#eef0f2"), Vector3(0.045, 0, 0), PI / 2, hs)
	_text("RÉSERVE · QUAI", 38, Color("#eef0f2"), Vector3(-0.045, 0, 0), -PI / 2, hs)
	for x in [44.0, 50.0, 62.0, 68.0, 74.0]:
		_tube(d, Vector3(x, 3.24, 105.0), 0.0, M.tube_off)
	var fc: MeshInstance3D = _tube(d, Vector3(56.0, 3.24, 105.0), 0.0, M.tube.duplicate())
	_lamp("hopital", d, Vector3(56.0, 2.8, 105.0), Color(0.82, 1.0, 0.9), 1.1, 8.0, fc.material_override)
	# ---- le bloc opératoire (x 41–49, z 107–111) : carrelage, table, scialytique, chariot, appareil d'anesthésie
	for w in [[40.83, 106.66, 44.0, 106.68], [46.0, 106.66, 50.34, 106.68], [40.83, 112.15, 50.34, 112.17]]:
		_slab(Vector3(w[0], 0.02, w[1]), Vector3(w[2], 2.1, w[3]), M.bloc_wall, d)
	_slab(Vector3(40.83, 0.02, 106.68), Vector3(40.85, 2.1, 112.15), M.bloc_wall, d)
	_slab(Vector3(50.32, 0.02, 106.68), Vector3(50.34, 2.1, 112.15), M.bloc_wall, d)
	_mi(_box(0.45, 0.85, 0.55), M.steel, Vector3(45.4, 0.43, 109.3), Vector3.ZERO, d)
	_mi(_box(2.0, 0.08, 0.62), M.steel, Vector3(45.4, 0.89, 109.3), Vector3.ZERO, d)
	_mi(_box(1.95, 0.08, 0.58), M.mattress, Vector3(45.4, 0.97, 109.3), Vector3.ZERO, d)
	var dr := _mi(_box(1.4, 0.02, 0.9), M.sheet_g, Vector3(45.0, 1.02, 109.35), Vector3(0.0, 0.1, 0.04), d)
	dr.rotation.x = 0.05
	_mi(_box(0.5, 0.012, 0.4), M.blood, Vector3(45.3, 1.04, 109.3), Vector3(0, 0.5, 0), d)
	L.block(44.3, 108.95, 46.5, 109.65, 1.0)
	_slab(Vector3(45.38, 2.7, 109.28), Vector3(45.42, 3.3, 109.32), M.steel, d)
	_mi(_box(1.4, 0.05, 0.05), M.steel, Vector3(45.4, 2.72, 109.3), Vector3(0, 0.5, 0), d)
	for lp in [[44.85, 2.5, 108.95, 0.25], [45.95, 2.55, 109.65, -0.3]]:
		var disc := _mi(_cyl(0.36, 0.12), M.white, Vector3(lp[0], lp[1], lp[2]), Vector3(lp[3], 0, 0.2), d)
		_mi(_cyl(0.28, 0.01), M.tube_off, Vector3(0, -0.065, 0), Vector3.ZERO, disc)
	var scia := _mi(_cyl(0.2, 0.01), _plain(Color(0.8, 0.9, 1.0), 0.3, 0.0, 1.5), Vector3(45.4, 2.42, 109.3), Vector3.ZERO, d)
	_lamp("hopital", d, Vector3(45.4, 2.2, 109.3), Color(0.8, 0.9, 1.0), 0.8, 6.0, scia.material_override)
	_slab(Vector3(47.2, 0, 108.0), Vector3(47.9, 0.9, 108.5), M.steel, d)              # chariot d'instruments
	_slab(Vector3(47.15, 0.9, 107.95), Vector3(47.95, 0.93, 108.55), M.steel, d)
	for i in 6:
		_mi(_box(0.16, 0.012, 0.02), M.steel, Vector3(47.35 + (i % 3) * 0.2, 0.94, 108.1 + (i / 3) * 0.22), Vector3(0, rng.randf_range(-0.4, 0.4), 0), d)
	L.block(47.2, 108.0, 47.9, 108.5, 0.93)
	_slab(Vector3(41.0, 0, 110.9), Vector3(41.7, 1.45, 111.8), M.white, d)              # appareil d'anesthésie
	_slab(Vector3(41.7, 1.0, 111.0), Vector3(41.72, 1.35, 111.5), M.dark, d)
	L.block(41.0, 110.9, 41.7, 111.8, 1.45)
	_prop("oil_tin", Vector3(0.25, 0.4, 0.25), Vector3(48.9, 0, 111.6), 0.0, d)
	L.floor_decal("blood_floor_0", 45.6, 110.3, 1.6, 0.4, Color.WHITE, true)
	L.floor_decal("blood_floor_1", 46.6, 108.3, 1.1, 1.4, Color.WHITE, true)
	# ---- les chambres 12 et 14 (x 51–55, 57–61) : un lit sous la fenêtre, table de nuit, perfusion
	for k in 2:
		var x0 := 50.65 + k * 6.0
		_bed(d, Vector3(x0 + 4.15, 0, 111.08), PI, M.sheet, k == 1)
		_slab(Vector3(x0 + 2.75, 0, 111.55), Vector3(x0 + 3.3, 0.75, 112.15), M.wood, d)
		L.block(x0 + 2.75, 111.55, x0 + 3.3, 112.15, 0.75)
		_iv(d, Vector3(x0 + 5.3, 0, 110.4), k == 1)
		_slab(Vector3(x0 + 1.15, 0.3, 112.12), Vector3(x0 + 1.95, 2.35, 112.15), M.curtain, d)
		_prop("chaise_bureau", Vector3(0.55, 0.9, 0.55), Vector3(x0 + 1.0, 0, 108.0 + k * 0.8), 1.0 + k, d)
	L.floor_decal("blood_floor_1", 59.8, 110.2, 1.2, 0.8, Color.WHITE, true)
	L.wall_decal("blood_wall_0", 56.66, 109.0, Vector3(1, 0, 0), 1.3, 1.1, 1.2, 0.0, Color.WHITE, true)
	_tube(d, Vector3(53.5, 3.24, 109.0), PI / 2, M.tube_off)
	_tube(d, Vector3(59.5, 3.24, 109.0), PI / 2, M.tube_off)
	# ---- la réserve et le quai (x 63–76) : étagères, palettes, bouteilles d'oxygène, fauteuils pliés
	var rr := RandomNumberGenerator.new(); rr.seed = 31
	for x in [64.3, 66.7, 74.9]:
		_rack(d, Vector3(x, 0, 112.15), PI, 2.2, 0.6, 2.0, 0.55, rr, PAL_BOX)
	for x in [68.6, 71.0, 73.4]:
		_rack(d, Vector3(x, 0, 106.7), 0.0, 2.2, 0.6, 2.0, 0.45, rr, PAL_BOX)
	_pallet(d, Vector3(68.0, 0, 109.6), 0.2, 3, rr)
	_pallet(d, Vector3(75.4, 0, 108.9), -0.1, 1, rr)
	for i in 5:
		var o := Vector3(76.75 - (i % 2) * 0.28, 0, 110.6 + i * 0.25)
		_mi(_cyl(0.11, 1.3), M.oxy, o + Vector3(0, 0.65, 0), Vector3.ZERO, d)
		_mi(_cyl(0.112, 0.25), M.oxy_g, o + Vector3(0, 1.2, 0), Vector3.ZERO, d)
	L.block(76.3, 110.4, 77.0, 111.8, 1.4)
	_wheelchair(d, Vector3(63.5, 0, 108.4), PI / 2)
	_wheelchair(d, Vector3(63.5, 0, 109.3), PI / 2)
	L.block(63.0, 108.0, 64.0, 109.7, 1.0)
	_prop("hand_truck", Vector3(0.6, 1.3, 0.5), Vector3(70.8, 0, 110.6), 0.6, d)
	_prop("cardboard_box_01", Vector3(0.6, 0.5, 0.6), Vector3(72.6, 0, 109.0), 0.5, d, true)
	_prop("vintage_crutches_01", Vector3(0.4, 1.3, 0.2), Vector3(64.1, 0, 110.1), PI / 2, d).rotation.z = 0.2
	_prop("plastic_broom", Vector3(0.4, 1.2, 0.5), Vector3(76.6, 0, 107.2), -PI / 2, d).rotation.x = 0.18
	_exit(d, Vector3(70.5, 3.08, 112.15), PI)
	L.floor_decal("dirt_0", 70.5, 110.0, 3.4, 0.0, Color.WHITE, true)
	_tube(d, Vector3(69.0, 3.24, 109.3), 0.0, M.tube_off)
	_prods(d)

## Mur de sacs de sable de l'armée (rangs décalés), devant une façade le long de x.
func _sandbags(parent: Node3D, x0: float, x1: float, z: float, rows: int, rng: RandomNumberGenerator) -> void:
	var xf := []
	for r in rows:
		var x := x0 + (0.0 if r % 2 == 0 else 0.27)
		var w := x1 - x0 - r * 0.12
		while x < x0 + w - 0.2:
			var b := Basis(Vector3.UP, rng.randf_range(-0.12, 0.12)).rotated(Vector3.RIGHT, rng.randf_range(-0.06, 0.06))
			xf.append(Transform3D(b.scaled(Vector3(rng.randf_range(0.95, 1.08), 1.0, rng.randf_range(0.9, 1.05))),
				Vector3(x + 0.27 + r * 0.06, 0.08 + r * 0.15, z + rng.randf_range(-0.04, 0.04) + (r % 2) * 0.03)))
			x += 0.55
	if Cat.has("rue/sac_sable"):
		# vrai sac de sable (Sketchfab) : long de 0,62 m en z, tourné le long du rang, un peu tassé
		var bs2 := []
		for t in xf:
			bs2.append(Transform3D(t.basis * Basis(Vector3.UP, PI / 2).scaled(Vector3(0.85, 0.72, 0.9)), t.origin - Vector3(0, 0.08, 0)))
		_multi(Kit.part("rue/sac_sable", ""), null, bs2, [], parent)
	else:
		var m := CapsuleMesh.new(); m.radius = 0.1; m.height = 0.52; m.radial_segments = 8; m.rings = 2
		var bs := []
		for t in xf:
			bs.append(Transform3D(t.basis * Basis(Vector3.FORWARD, PI / 2).scaled(Vector3(1.0, 1.0, 1.65)), t.origin))
		_multi(m, M.sand, bs, [], parent)
	L.block(x0, z - 0.25, x1, z + 0.25, 0.08 + rows * 0.15)

## Palette de bois avec des cartons empilés.
func _pallet(parent: Node3D, at: Vector3, ry: float, layers: int, rng: RandomNumberGenerator) -> void:
	var n := Node3D.new(); n.position = at; n.rotation.y = ry; parent.add_child(n)
	for x in [-0.5, 0.0, 0.5]:
		_mi(_box(0.1, 0.1, 1.2), M.wood, Vector3(x, 0.05, 0), Vector3.ZERO, n)
	for z in [-0.5, -0.17, 0.17, 0.5]:
		_mi(_box(1.0, 0.03, 0.14), M.wood, Vector3(0, 0.115, z), Vector3.ZERO, n)
	var ct: Array = []; var cc: Array = []
	for l in layers:
		for i in 4:
			if l == layers - 1 and rng.randf() < 0.3: continue
			var b := Basis(Vector3.UP, rng.randf_range(-0.06, 0.06) + (PI if rng.randf() < 0.5 else 0.0)).scaled(Vector3(0.46 / Emballage.SX, 0.38 / Emballage.SY, 0.56 / Emballage.SZ))
			ct.append(Transform3D(b, Vector3(-0.24 + (i % 2) * 0.48, 0.32 + l * 0.39, -0.29 + (i / 2) * 0.58)))
			cc.append(Emballage.cell(rng.randi() % 8, 2, rng.randf_range(0.6, 0.9)))
	_multi(Emballage.box(), Emballage.material(), ct, cc, n)
	_block(at, Vector3(1.05, 0.15 + layers * 0.4, 1.2), ry)


# ------------------------------------------------------------------ le supermarché
const PAL_SUPER := [Color("#a33a2c"), Color("#d1b23a"), Color("#3d6aa3"), Color("#e0ddd2"), Color("#4f8a4a"), Color("#c46d2a"), Color("#7a4a8a"), Color("#9aa3a8")]

## Chariot de courses (panier en fil de fer : juste les arêtes) ; repère : poignée en -z.
func _cart(parent: Node3D, at: Vector3, ry: float, fallen := false) -> void:
	var n := Node3D.new(); n.position = at; n.rotation.y = ry; parent.add_child(n)
	if fallen:
		n.rotation.z = PI / 2 - 0.12; n.position.y = 0.3
	var t := 0.022
	for y in [0.5, 0.95]:
		for x in [-0.27, 0.27]:
			_mi(_box(t, t, 0.85), M.cart, Vector3(x, y, 0.05), Vector3.ZERO, n)
		for z in [-0.37, 0.47]:
			_mi(_box(0.56, t, t), M.cart, Vector3(0, y, z), Vector3.ZERO, n)
	for x in [-0.27, -0.09, 0.09, 0.27]:
		for z in [-0.37, 0.47]:
			_mi(_box(t, 0.45, t), M.cart, Vector3(x, 0.725, z), Vector3.ZERO, n)
	for z in [-0.15, 0.05, 0.25]:
		for x in [-0.27, 0.27]:
			_mi(_box(t, 0.45, t), M.cart, Vector3(x, 0.725, z), Vector3.ZERO, n)
	_mi(_box(0.6, 0.035, 0.035), M.red, Vector3(0, 1.02, -0.47), Vector3.ZERO, n)
	for x in [-0.22, 0.22]:
		_mi(_box(0.03, 0.5, 0.03), M.cart, Vector3(x, 0.25, -0.3), Vector3(0.2, 0, 0), n)
		_mi(_box(0.03, 0.5, 0.03), M.cart, Vector3(x, 0.25, 0.35), Vector3(-0.15, 0, 0), n)
		for z in [-0.35, 0.4]:
			_mi(_box(0.04, 0.08, 0.08), M.rubber, Vector3(x, 0.04, z), Vector3.ZERO, n)

## Rangée de frigos vitrés (contre un mur le long de x, ouverts vers -z).
## Rayon du supermarché avec les vrais rayonnages (Sketchfab, 3,2 m ramenés à 2,3 m) : modules de 1,57 m mis bout à bout
## le long de x local, étagères des deux côtés garnies de produits ; même repère que _gondola (renversé si tilt).
func _super_rack(parent: Node3D, at: Vector3, ry: float, length: float, fill: float, pal: Array, seed_: int, tilt := 0.0) -> Node3D:
	var n := Node3D.new(); n.position = at; n.rotation = Vector3(tilt, ry, 0.0); parent.add_child(n)
	var rng := RandomNumberGenerator.new(); rng.seed = seed_
	var k := 0.712
	var count := maxi(1, roundi(length / (2.22 * k)))
	var w := length / count
	for i in count:
		var x := -length / 2.0 + w * (i + 0.5)
		var m := Cat.inst("magasin/gondole"); m.scale = Vector3.ONE * k; m.position = Vector3(x, 0, 0); n.add_child(m)
		for y in [0.88, 1.58, 2.3, 3.08]:
			for z in [-0.22, 0.22]:
				_products(n, x - w / 2.0 + 0.04, x + w / 2.0 - 0.04, y * k + 0.01, z, 0.36, fill * (0.5 if y > 3.0 else 1.0), rng, pal)
	return n

## Mur de vitrines réfrigérées ouvertes (Sketchfab) le long de x, dos à zb, tournées vers -z, produits sur trois étagères.
func _chillers(parent: Node3D, x0: float, x1: float, zb: float) -> void:
	var count := int((x1 - x0) / 1.36)
	var w := (x1 - x0) / count
	var rng := RandomNumberGenerator.new(); rng.seed = int(x0 * 7.0)
	var sh := Node3D.new(); sh.position = Vector3((x0 + x1) / 2.0, 0, zb - 0.33); parent.add_child(sh)
	for i in count:
		var cx := x0 + w * (i + 0.5)
		var m := Cat.inst("magasin/vitrine_frais"); m.position = Vector3(cx, 0, zb - 0.38); m.rotation.y = PI / 2; parent.add_child(m)
		for y in [0.56, 0.83, 1.15, 1.48]:
			var lx := cx - sh.position.x
			_products(sh, lx - 0.6, lx + 0.6, y + 0.01, 0.0, 0.3, 0.25, rng, PAL_SUPER)
	L.block(x0, zb - 0.78, x1, zb, 2.1)

## Frigos à boissons ouverts (Sketchfab) le long de x, dos à zb, tournés vers -z.
func _drink_fridges(parent: Node3D, x0: float, x1: float, zb: float) -> void:
	var count := maxi(1, int((x1 - x0) / 1.24))
	var w := (x1 - x0) / count
	var rng := RandomNumberGenerator.new(); rng.seed = int(x0 * 11.0)
	var sh := Node3D.new(); sh.position = Vector3((x0 + x1) / 2.0, 0, zb - 0.55); parent.add_child(sh)
	for i in count:
		var cx := x0 + w * (i + 0.5)
		var m := Cat.inst("magasin/frigo"); m.position = Vector3(cx, 0, zb - 0.53); m.rotation.y = PI; parent.add_child(m)
		for y in [0.04, 0.58, 1.18, 1.78]:
			var lx := cx - sh.position.x
			_products(sh, lx - 0.5, lx + 0.5, y + 0.01, 0.0, 0.5, 0.35, rng, PAL_SUPER)
	L.block(x0, zb - 1.06, x1, zb, 2.38)

func _fridges(parent: Node3D, x0: float, x1: float, zb: float) -> void:
	_slab(Vector3(x0, 0, zb - 0.8), Vector3(x1, 2.2, zb), M.fridge, parent)
	_slab(Vector3(x0 + 0.05, 0.15, zb - 0.82), Vector3(x1 - 0.05, 2.0, zb - 0.8), M.dark, parent)
	var x := x0
	while x < x1 - 0.1:
		_slab(Vector3(x, 0.12, zb - 0.86), Vector3(x + 0.05, 2.05, zb - 0.82), M.steel, parent)
		x += 1.1
	var sh := Node3D.new(); sh.position = Vector3((x0 + x1) / 2.0, 0, zb - 0.45); parent.add_child(sh)
	var rng := RandomNumberGenerator.new(); rng.seed = int(x0 * 13.0)
	for y in [0.25, 0.75, 1.25, 1.7]:
		_mi(_box(x1 - x0 - 0.1, 0.02, 0.6), M.steel, Vector3(0, y, 0), Vector3.ZERO, sh)
		_products(sh, -(x1 - x0) / 2.0 + 0.1, (x1 - x0) / 2.0 - 0.1, y + 0.01, -0.15, 0.3, 0.3, rng, PAL_SUPER)
	var g := _mi(_box(x1 - x0, 1.9, 0.02), M.glass, Vector3((x0 + x1) / 2.0, 1.08, zb - 0.87), Vector3.ZERO, parent)
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	L.block(x0, zb - 0.9, x1, zb, 2.2)

func _supermarche(d: Node3D, g: Node3D) -> void:
	_prod_t = []; _prod_c = []
	var rng := RandomNumberGenerator.new(); rng.seed = 211
	# ---- façade : bandeau rouge, grandes lettres, horaires ; chariots et une voiture devant
	_slab(Vector3(-19.9, 4.5, 96.95), Vector3(17.9, 5.9, 97.2), M.red, g)
	_text("SUPERMARCHÉ", 330, Color("#f4f1e8"), Vector3(-1.0, 5.2, 96.89), PI, g, 12)
	_text("OUVERT 7 JOURS SUR 7 · 8 H – 21 H", 70, Color("#e4e0d4"), Vector3(-1.0, 3.0, 97.0), PI, g, 6)
	_text("FERMÉ", 140, Color("#c23a2a"), Vector3(12.0, 1.6, 96.86), PI, g)          # tagué sur le rideau de fer
	for c in [[-6.0, 94.5, 0.4, false], [-7.2, 93.6, 2.1, true], [3.5, 95.2, -0.3, false], [9.0, 92.0, 1.2, true], [-13.0, 94.0, 2.8, false]]:
		_cart(g, Vector3(c[0], 0, c[1]), c[2], c[3])
	if G.act2:
		G.act2.put("berline", 4.6, 12.5, 91.0, PI / 2 + 0.15)
	_papers(-1.0, 94.0, 0.4)
	_papers(6.0, 92.8, 2.2)
	# ---- dedans : les caisses devant, des rayons hauts qui cachent la vue, les frigos au fond
	var real := Cat.has("magasin/caisse")
	for x in [-15.0, -11.0, -7.0, 5.0, 9.0, 13.0]:
		if real:
			# les vraies caisses (Sketchfab) : tapis, scanner, écran, terminal de paiement posé dessus
			var cm := Cat.inst("magasin/caisse"); cm.position = Vector3(x, 0, 99.4); cm.rotation.y = PI / 2; d.add_child(cm)
			if Cat.has("magasin/terminal") and rng.randf() < 0.8:
				var tm := Cat.inst("magasin/terminal"); tm.position = Vector3(0.45, 0.86, 0.32); tm.rotation.y = rng.randf_range(-0.6, 0.6); cm.add_child(tm)
			L.block(x - 0.74, 98.36, x + 0.74, 100.44, 1.0)
			_slab(Vector3(x - 0.03, 0, 100.48), Vector3(x + 0.03, 2.2, 100.54), M.steel, d)
		else:
			_counter(d, Vector3(x - 0.35, 0, 98.4), Vector3(x + 0.35, 0, 100.4), M.red, 0.85)
			_slab(Vector3(x - 0.3, 0.85, 98.5), Vector3(x + 0.3, 0.88, 99.7), M.dark, d)
			_mi(_box(0.36, 0.18, 0.3), M.dark, Vector3(x, 0.97, 100.0), Vector3(0, rng.randf_range(-0.3, 0.3), 0), d)
			_slab(Vector3(x - 0.03, 0.85, 100.3), Vector3(x + 0.03, 2.2, 100.36), M.steel, d)
		_mi(_box(0.3, 0.3, 0.04), M.hblue, Vector3(x, 2.2, 100.33), Vector3.ZERO, d)
	for i in 6:
		_text(str(i + 1), 60, Color("#f0f0f0"), Vector3([-15.0, -11.0, -7.0, 5.0, 9.0, 13.0][i], 2.2, 100.38), 0.0, d)
	var k := 0
	for x in [-16.0, -12.5, -9.0, -5.5, 5.5, 9.0, 12.5]:
		k += 1
		if k == 3:
			if Cat.has("magasin/gondole"): _super_rack(d, Vector3(x + 0.6, 0.44, 103.0), PI / 2, 5.0, 0.2, PAL_SUPER, 40 + k, PI / 2 - 0.05)
			else: _gondola(d, Vector3(x + 0.6, 0.47, 103.0), PI / 2, 5.0, true, 0.2, PAL_SUPER, 40 + k, 2.3, PI / 2 - 0.05)
			_block(Vector3(x + 1.0, 0, 103.0), Vector3(1.9, 1.0, 5.1), 0.0)
		else:
			if Cat.has("magasin/gondole"): _super_rack(d, Vector3(x, 0, 103.0), PI / 2, 5.0, 0.4, PAL_SUPER, 40 + k)
			else: _gondola(d, Vector3(x, 0, 103.0), PI / 2, 5.0, true, 0.4, PAL_SUPER, 40 + k, 2.3)
			_block(Vector3(x, 0, 103.0), Vector3(1.0, 2.3, 5.1), 0.0)
	if Cat.has("magasin/gondole"):
		_super_rack(d, Vector3(-18.7, 0, 102.0), PI / 2, 5.6, 0.3, PAL_SUPER, 60)
		L.block(-19.2, 99.2, -18.2, 104.8, 2.3)
	else:
		_gondola(d, Vector3(-19.12, 0, 102.0), PI / 2, 5.6, false, 0.3, PAL_SUPER, 60, 2.3)
		L.block(-19.2, 99.2, -18.6, 104.8, 2.3)
	if Cat.has("magasin/vitrine_frais"): _chillers(d, -13.2, 9.2, 107.33)
	else: _fridges(d, -13.2, 9.2, 107.33)
	# au milieu : l'étal des fruits et légumes, une table de promotion, deux congélateurs coffres (vrais modèles)
	if Cat.has("magasin/etal"):
		var et := Cat.inst("magasin/etal"); et.position = Vector3(-2.6, 0, 102.2); et.rotation.y = 0.05; d.add_child(et)
		_products(et, -1.0, 1.0, 0.61, 0.0, 0.7, 0.15, rng, [Color("#6f8a3a"), Color("#a8452c"), Color("#c99a3a"), Color("#86703e")])
		_block(Vector3(-2.6, 0, 102.2), Vector3(2.22, 1.0, 1.11), 0.0)
	if Cat.has("magasin/gondole_basse"):
		var gb := Cat.inst("magasin/gondole_basse"); gb.position = Vector3(2.8, 0, 103.6); gb.rotation.y = PI / 2 + 0.03; d.add_child(gb)
		_products(gb, -1.0, 1.0, 0.89, 0.0, 1.0, 0.2, rng, PAL_SUPER)
		_block(Vector3(2.8, 0, 103.6), Vector3(2.22, 0.9, 1.23), PI / 2)
	if Cat.has("magasin/congelateur"):
		for c in [[-3.6, 105.0, 0.02], [-1.2, 105.0, -0.03]]:
			var cg := Cat.inst("magasin/congelateur"); cg.position = Vector3(c[0], 0, c[1]); cg.rotation.y = c[2]; d.add_child(cg)
		L.block(-4.7, 104.4, -0.1, 105.6, 1.17)
	# des conserves (sans étiquette) roulées partout dans les allées
	if Cat.has("magasin/conserves"):
		for i in 22:
			var cv := Cat.inst("magasin/conserves"); cv.scale = Vector3.ONE * 0.55
			cv.position = Vector3(rng.randf_range(-17.5, 15.5), 0, rng.randf_range(100.8, 106.2)); cv.rotation.y = rng.randf() * TAU
			if rng.randf() < 0.5:
				cv.rotation.x = PI / 2; cv.position.y = 0.053
			d.add_child(cv)
	# panneaux suspendus au-dessus des allées
	for sg in [["ÉPICERIE", -14.2], ["HYGIÈNE", -7.2], ["BOISSONS", 7.2], ["SURGELÉS", 10.8]]:
		var hs := Node3D.new(); hs.position = Vector3(sg[1], 3.2, 103.0); d.add_child(hs)
		_mi(_box(0.03, 0.9, 0.03), M.steel, Vector3(0, 0.55, 0), Vector3.ZERO, hs)
		_mi(_box(1.8, 0.4, 0.04), M.red, Vector3.ZERO, Vector3.ZERO, hs)
		_text(sg[0], 50, Color("#f4f1e8"), Vector3(0, 0, -0.05), PI, hs)
		_text(sg[0], 50, Color("#f4f1e8"), Vector3(0, 0, 0.05), 0.0, hs)
	# le pillage : produits par terre, chariots renversés, sang
	for i in 140:
		var p := Vector3(rng.randf_range(-18.5, 16.5), 0.0, rng.randf_range(100.6, 106.2))
		var s := rng.randf_range(0.7, 1.3)
		var b := Basis(Vector3.UP, rng.randf() * TAU)
		if rng.randf() < 0.6: b = b.rotated(b.x, PI / 2)
		_prod_t.append(Transform3D(b.scaled(Vector3.ONE * s), p + Vector3(0, 0.06 * s, 0)))
		_prod_c.append(_pc(PAL_SUPER, rng))
	_cart(d, Vector3(1.2, 0, 105.3) if Cat.has("magasin/congelateur") else Vector3(-1.0, 0, 104.2), 2.6, true)
	_cart(d, Vector3(2.4, 0, 101.4), 0.5)
	# R5 a : flacons de produits ménagers et bidons d'eau tombés des rayons (vrais modèles)
	var menage := ["bleach_bottle", "multi_cleaner_bottle", "plastic_bottle_gallon"]
	for i in 14:
		var nm: String = menage[i % 3]
		var sz: Vector3 = [Vector3(0.09, 0.29, 0.06), Vector3(0.09, 0.23, 0.09), Vector3(0.17, 0.27, 0.13)][i % 3]
		var o := _prop(nm, sz, Vector3(rng.randf_range(-16.0, 14.0), 0, rng.randf_range(100.8, 106.0)), rng.randf() * TAU, d)
		if rng.randf() < 0.7:
			o.rotation.x = PI / 2; o.position.y = sz.z / 2.0
	L.floor_decal("blood_drag", 0.5, 103.0, 2.2, 0.0, Color.WHITE, true)
	L.floor_decal("blood_floor_0", -3.0, 105.6, 1.4, 0.6, Color.WHITE, true)
	for dd in [[-10.0, 101.0], [8.0, 105.0], [-2.0, 99.0], [14.0, 101.5]]:
		L.floor_decal("dirt_0" if dd[0] < 0 else "dirt_1", dd[0], dd[1], 3.2, dd[1], Color.WHITE, true)
	_papers(-4.0, 101.5, 1.0, d)
	var fl: MeshInstance3D = _tube(d, Vector3(-1.0, 4.14, 100.0), 0.0, M.tube.duplicate())
	_lamp("supermarche", d, Vector3(-1.0, 3.6, 100.0), Color(0.85, 1.0, 0.92), 1.4, 11.0, fl.material_override)
	for t in [[-12.0, 101.0], [-12.0, 105.0], [8.0, 101.0], [8.0, 105.0], [-1.0, 105.0]]:
		_tube(d, Vector3(t[0], 4.14, t[1]), PI / 2, M.tube_off)
	# ---- au fond : la chambre froide (cartons, carcasses de frigos) et le stock (étagères, palettes, quai)
	var rr := RandomNumberGenerator.new(); rr.seed = 17
	for x in [-17.5, -15.0, -12.5, -10.0, -7.5]:
		_rack(d, Vector3(x, 0, 112.15), PI, 2.2, 0.6, 2.0, 0.35, rr, PAL_BOX)
	_slab(Vector3(-18.0, 3.9, 108.0), Vector3(-6.0, 4.2, 108.3), M.steel, d)          # évaporateur
	_pallet(d, Vector3(-11.0, 0, 109.4), 0.1, 2, rr)
	for x in [-1.0, 1.5, 8.5, 11.0, 13.5]:
		_rack(d, Vector3(x, 0, 112.15), PI, 2.2, 0.6, 2.0, 0.5, rr, PAL_BOX)
	_pallet(d, Vector3(6.5, 0, 109.2), 0.3, 3, rr)
	_pallet(d, Vector3(14.6, 0, 108.9), -0.2, 1, rr)
	_prop("hand_truck", Vector3(0.6, 1.3, 0.5), Vector3(4.0, 0, 108.6), 0.4, d)
	_exit(d, Vector3(4.5, 3.1, 112.15), PI)
	_prods(d)


# ------------------------------------------------------------------ la station-service
func _station(d: Node3D, g: Node3D) -> void:
	# auvent sur quatre poteaux, deux îlots de pompes, panneau des prix
	for p in [Vector2(-34.6, 96.6), Vector2(-25.4, 96.6), Vector2(-34.6, 102.6), Vector2(-25.4, 102.6)]:
		_slab(Vector3(p.x - 0.18, 0, p.y - 0.18), Vector3(p.x + 0.18, 4.8, p.y + 0.18), M.white, g)
		L.block(p.x - 0.2, p.y - 0.2, p.x + 0.2, p.y + 0.2, 4.8)
	_slab(Vector3(-36.0, 4.8, 95.6), Vector3(-24.0, 5.4, 103.6), M.white, g)
	_slab(Vector3(-36.05, 4.85, 95.55), Vector3(-23.95, 5.15, 103.65), M.red, g)
	_text("CARBURANTS", 120, Color("#f4f1e8"), Vector3(-30.0, 5.0, 95.49), PI, g, 8)
	for x in [-32.0, -28.0]:
		_slab(Vector3(x - 0.45, 0, 98.6), Vector3(x + 0.45, 0.18, 100.8), M.concrete, g)
		for z in [99.1, 100.3]:
			_slab(Vector3(x - 0.3, 0.18, z - 0.25), Vector3(x + 0.3, 1.75, z + 0.25), M.white, g)
			_slab(Vector3(x - 0.31, 1.25, z - 0.2), Vector3(x + 0.31, 1.5, z + 0.2), M.dark, g)
			_slab(Vector3(x - 0.31, 1.6, z - 0.26), Vector3(x + 0.31, 1.75, z + 0.26), M.red, g)
		L.block(x - 0.45, 98.6, x + 0.45, 100.8, 1.75)
		var hose := _mi(_box(0.04, 0.04, 1.2), M.rubber, Vector3(x + 0.6, 0.05, 99.0), Vector3(0, 0.4, 0), g)
		hose.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# le totem des prix, au coin ouest, tourné vers l'avenue
	_slab(Vector3(-38.6, 0, 94.6), Vector3(-36.8, 3.2, 95.0), M.white, g)
	_slab(Vector3(-38.65, 2.4, 94.55), Vector3(-36.75, 3.2, 95.05), M.red, g)
	_text("CARBURANTS", 44, Color("#f4f1e8"), Vector3(-37.7, 2.8, 94.52), PI, g)
	_text("GAZOLE  2,19", 50, Color("#2b2d2f"), Vector3(-37.7, 1.9, 94.55), PI, g)
	_text("SP95  2,31", 50, Color("#2b2d2f"), Vector3(-37.7, 1.5, 94.55), PI, g)
	L.block(-38.6, 94.6, -36.8, 95.0, 3.2)
	# une voiture restée à la pompe, des bidons (le jerrican de la quête du supermarché : morceau f)
	if G.act2:
		G.act2.put("compacte", 4.0, -30.0, 101.3, PI / 2 + 0.05)
	# (le jerrican lui-même est posé par quetes.gd : on le ramasse)
	_prop("oil_tin", Vector3(0.25, 0.35, 0.25), Vector3(-27.3, 0, 98.3), 0.0, g)
	# la boutique : comptoir, rayon, frigo à boissons
	_text("BOUTIQUE", 90, Color("#f4f1e8"), Vector3(-31.0, 2.85, 104.14), PI, g, 6)
	_counter(d, Vector3(-29.6, 0, 107.6), Vector3(-27.9, 0, 108.3), M.red, 1.0)
	_mi(_box(0.36, 0.16, 0.3), M.dark, Vector3(-28.7, 1.08, 108.0), Vector3(0, 0.3, 0), d)
	_gondola(d, Vector3(-33.2, 0, 107.2), PI / 2, 2.4, true, 0.25, PAL_SUPER, 77, 1.5)
	_block(Vector3(-33.2, 0, 107.2), Vector3(1.0, 1.5, 2.5), 0.0)
	if Cat.has("magasin/frigo"): _drink_fridges(d, -34.6, -31.2, 110.18)
	else: _fridges(d, -34.6, -31.2, 110.18)
	_prop("plastic_container", Vector3(0.8, 0.4, 0.56), Vector3(-30.1, 0, 109.6), 0.1, d, true)
	_prop("plastic_bottle_gallon", Vector3(0.17, 0.27, 0.13), Vector3(-30.4, 0.4, 109.6), 0.4, d)
	_prop("security_camera_02", Vector3(0.14, 0.2, 0.36), Vector3(-27.6, 2.6, 109.9), PI * 0.75, d)
	L.floor_decal("dirt_1", -31.0, 107.0, 2.4, 0.2, Color.WHITE, true)
	_papers(-30.5, 106.0, 0.8, d)
	_prods(d)
	_prod_t = []; _prod_c = []


# ------------------------------------------------------------------ l'école
## Une classe : tableau (avec ce qui y est écrit), bureau du maître, pupitres et chaises (un MultiMesh par pièce).
## face = sens où regardent les élèves (vers le tableau) ; c = centre des pupitres.
func _classroom(d: Node3D, c: Vector3, face: float, board_at: Vector3, chalk: String, rng: RandomNumberGenerator) -> void:
	var bn := Node3D.new(); bn.position = board_at; bn.rotation.y = face + PI; d.add_child(bn)
	var lb: Label3D
	if Cat.has("ecole/tableau"):
		# le vrai tableau à volets (Sketchfab), 3,6 m ; la craie sur le panneau du milieu
		var tb := Cat.inst("ecole/tableau"); tb.position = Vector3(0, 1.03, 0.06); bn.add_child(tb)
		_mi(_box(3.5, 0.05, 0.08), M.wood, Vector3(0, 1.0, 0.1), Vector3.ZERO, bn)
		lb = _text(chalk, 60, Color("#e6e8e0"), Vector3(0, 1.58, 0.13), 0.0, bn)
		lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lb.width = 1.8 / lb.pixel_size
	else:
		_mi(_box(3.4, 1.2, 0.03), M.board, Vector3(0, 1.55, 0), Vector3.ZERO, bn)
		_mi(_box(3.5, 0.05, 0.08), M.wood, Vector3(0, 0.93, 0.04), Vector3.ZERO, bn)
		lb = _text(chalk, 72, Color("#e6e8e0"), Vector3(0, 1.58, 0.04), 0.0, bn)
		lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lb.width = 3.0 / lb.pixel_size
	var bs := Basis(Vector3.UP, face)
	_prop("metal_office_desk", Vector3(1.4, 0.76, 0.7), board_at + bs * Vector3(0.9, 0, -1.3), face + PI, d, true)
	_prop("stationery_supplies", Vector3(0.3, 0.16, 0.08), board_at + bs * Vector3(0.6, 0.76, -1.3), face + PI + 0.3, d)
	_prop("wooden_bookshelf_worn", Vector3(1.3, 1.9, 0.5), board_at + bs * Vector3(-2.6, 0, -0.35), face + PI, d, true)
	_prop("painted_wooden_cabinet", Vector3(1.1, 1.05, 0.55), c + bs * Vector3(3.3, 0, 2.6), face, d, true)
	# R5 a : de vrais pupitres et de vraies chaises d'écolier (Poly Haven), deux pupitres par rang
	for r in 3:
		for col in 4:
			if rng.randf() < 0.12: continue
			var p := c + bs * Vector3((col - 1.5) * 1.35, 0, -(r - 1) * 1.45)
			var y := face + rng.randf_range(-0.12, 0.12)
			var t := Transform3D(Basis(Vector3.UP, y), p)
			for k in [-0.3, 0.3]:
				if rng.randf() < 0.1: continue
				var dp := t * Vector3(k, 0, 0)
				_prop("SchoolDesk_01", Vector3(0.58, 0.74, 0.46), dp, y + rng.randf_range(-0.05, 0.05), d)
				var ch := t * Transform3D(Basis(Vector3.UP, rng.randf_range(-0.4, 0.4)), Vector3(k + rng.randf_range(-0.1, 0.1), 0, -0.5 - rng.randf_range(0.0, 0.3)))
				var cn := _prop("SchoolChair_01", Vector3(0.42, 0.8, 0.5), ch.origin, y + PI + rng.randf_range(-0.4, 0.4), d)      # tournée vers le tableau
				if rng.randf() < 0.15:          # renversée
					cn.rotation.x = -PI / 2; cn.position += Basis(Vector3.UP, cn.rotation.y) * Vector3(0, 0.2, -0.2)
			L.block(p.x - 0.55, p.z - 0.55, p.x + 0.55, p.z + 0.55, 0.75)

## Dessins d'enfants punaisés au mur (le long de x ou de z), de toutes les couleurs.
func _drawings(d: Node3D, a: Vector3, b: Vector3, n_: Vector3, count: int, rng: RandomNumberGenerator) -> void:
	var t: Array = []; var c: Array = []
	for i in count:
		var p := a.lerp(b, (i + 0.5) / float(count)) + Vector3(0, rng.randf_range(-0.2, 0.2), 0) + n_ * 0.012
		var bs := Basis(Vector3.UP, 0.0 if absf(n_.z) > 0.5 else PI / 2) * Basis(Vector3.BACK, rng.randf_range(-0.1, 0.1))
		t.append(Transform3D(bs * Basis.from_scale(Vector3(0.42 / Emballage.SX, 0.3 / Emballage.SY, 0.006 / Emballage.SZ)), p))
		c.append(Emballage.cell(rng.randi() % 8, 4, rng.randf_range(0.8, 1.0)))     # dessins d'enfants (tools/emballages.py)
	_multi(Emballage.box(), Emballage.material(), t, c, d)

func _ecole(d: Node3D, g: Node3D) -> void:
	_prod_t = []; _prod_c = []
	var rng := RandomNumberGenerator.new(); rng.seed = 404
	# ---- façade sud (entrée) : nom de l'école, devise, drapeau
	_text("GROUPE SCOLAIRE DES TILLEULS", 190, Color("#efe9da"), Vector3(57.0, 3.8, 37.12), PI, g, 8)
	_text("LIBERTÉ · ÉGALITÉ · FRATERNITÉ", 60, Color("#2b2d2f"), Vector3(49.5, 2.7, 37.14), PI, g)
	var fg := Node3D.new(); fg.position = Vector3(52.2, 3.3, 37.15); fg.rotation = Vector3(0, PI, 0); g.add_child(fg)
	var fp := Node3D.new(); fp.rotation.x = -0.6; fg.add_child(fp)
	_mi(_box(0.04, 0.04, 2.0), M.steel, Vector3(0, 0, 1.0), Vector3.ZERO, fp)
	for i in 3:
		var col: Color = [Color("#23408f"), Color("#d8d8d2"), Color("#b52a24")][i]
		_mi(_box(0.02, 0.75, 0.36), _tint("batiments_toile", col), Vector3(0, -0.4, 0.5 + 0.36 * i), Vector3(0.6, 0, 0), fp)
	_text("ÉCOLE", 110, Color("#efe9da"), Vector3(49.5, 3.8, 53.86), 0.0, g, 8)        # au nord, sur l'autre rue
	_papers(49.0, 34.5, 1.4)
	_papers(50.0, 55.6, 0.3)
	# ---- le hall (x 48–50) : portemanteaux, petits sacs, dessins, panneau d'affichage
	var bags := []; var cols := []
	for side in [[47.68, 1.0], [51.32, -1.0]]:
		_slab(Vector3(side[0] - 0.02, 1.25, 43.2), Vector3(side[0] + 0.02, 1.32, 47.8), M.wood, d)
		for i in 9:
			if rng.randf() < 0.45: continue
			var z := 43.4 + i * 0.5
			bags.append(Transform3D(Basis(Vector3.UP, rng.randf_range(-0.3, 0.3)), Vector3(side[0] + side[1] * 0.13, 1.05, z)))
			cols.append(Color.from_hsv(rng.randf(), 0.6, 0.6))
	if Cat.has("ecole/cartable"):
		# les vrais cartables (Sketchfab) pendus aux portemanteaux, bretelles contre le mur ; d'autres tombés par terre
		for t in bags:
			var side := 1.0 if (t as Transform3D).origin.x < 49.5 else -1.0
			var cb := Cat.inst("ecole/cartable")
			cb.position = Vector3((t as Transform3D).origin.x + side * 0.01, 0.86, (t as Transform3D).origin.z)
			cb.rotation.y = -side * PI / 2 + rng.randf_range(-0.2, 0.2); d.add_child(cb)
		for i in 4:
			var cb := Cat.inst("ecole/cartable")
			cb.position = Vector3(rng.randf_range(48.2, 50.8), 0.12, rng.randf_range(42.5, 48.5))
			cb.rotation = Vector3(-PI / 2, rng.randf() * TAU, 0.0); d.add_child(cb)
	else:
		var bm := _multi(_box(0.22, 0.3, 0.28), Mat.of("batiments_toile"), bags, cols, d)
		bm.name = "Sacs"
	_drawings(d, Vector3(47.67, 1.9, 38.4), Vector3(47.67, 1.9, 42.6), Vector3(1, 0, 0), 6, rng)
	_drawings(d, Vector3(51.33, 1.9, 48.4), Vector3(51.33, 1.9, 52.6), Vector3(-1, 0, 0), 6, rng)
	_slab(Vector3(51.29, 1.1, 38.5), Vector3(51.34, 2.1, 39.9), M.wood, d)
	_paper_wall(d, Vector3(51.27, 1.6, 39.2), 1.2, 0.8, 7)
	_prop("chaise_bureau", Vector3(0.5, 0.85, 0.5), Vector3(49.2, 0.25, 44.0), 1.2, d).rotation.z = PI / 2
	L.floor_decal("blood_drag", 49.4, 47.5, 2.0, PI / 2, Color.WHITE, true)
	L.floor_decal("dirt_0", 49.5, 41.0, 2.6, 0.0, Color.WHITE, true)
	_papers(48.8, 50.0, 0.9, d)
	_prop("plastic_broom", Vector3(0.4, 1.2, 0.5), Vector3(47.9, 0, 51.9), PI / 2, d).rotation.z = -0.2
	_prop("dustpan", Vector3(0.33, 0.1, 0.37), Vector3(48.3, 0, 51.4), 0.5, d)
	_exit(d, Vector3(49.5, 2.7, 53.17), PI)
	_exit(d, Vector3(49.5, 2.7, 37.83), 0.0)
	# ---- les classes
	_classroom(d, Vector3(43.0, 0, 40.6), 0.0, Vector3(43.0, 0, 45.33), "Lundi — dictée : « Le printemps revient sur la ville. »", rng)
	_classroom(d, Vector3(43.0, 0, 49.6), PI, Vector3(43.0, 0, 45.67), "ÉVACUATION : on se retrouve tous au gymnase. Restez calmes.", rng)
	_classroom(d, Vector3(55.6, 0, 50.0), PI / 2, Vector3(60.33, 0, 50.0), "Vos parents viennent vous chercher. Ne sortez pas seuls.", rng)
	_drawings(d, Vector3(39.0, 1.8, 37.81), Vector3(46.0, 1.8, 37.81), Vector3(0, 0, 1), 8, rng)
	_drawings(d, Vector3(51.67, 1.8, 48.3), Vector3(51.67, 1.8, 52.8), Vector3(1, 0, 0), 6, rng)
	# ---- la cantine (x 52–66, z 38–43) : longues tables, bancs, plateaux par terre ; la cuisine à côté
	var tb := []; var bn := []
	for z in [39.6, 41.8]:
		for x0 in [53.0, 59.5]:
			tb.append(Transform3D(Basis(), Vector3(x0 + 2.4, 0.72, z)))
			for dz in [-0.6, 0.6]:
				bn.append(Transform3D(Basis(Vector3.UP, rng.randf_range(-0.05, 0.05)), Vector3(x0 + 2.4, 0.42, z + dz)))
			L.block(x0, z - 0.45, x0 + 4.8, z + 0.45, 0.75)
	_multi(_box(4.8, 0.05, 0.8), M.wood, tb, [], d)
	_multi(_box(4.6, 0.05, 0.3), M.seat, bn, [], d)
	for t in tb:
		for e in [-2.2, 2.2]:
			_mi(_box(0.06, 0.7, 0.6), M.steel, t.origin + Vector3(e, -0.36, 0), Vector3.ZERO, d)
	for i in 30:
		_prod_t.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(3.0, 0.12, 2.0)), Vector3(rng.randf_range(52.5, 66.0), 0.012, rng.randf_range(38.3, 43.2))))
		_prod_c.append(Emballage.cell(7 if i % 3 else 6, 3, rng.randf_range(0.75, 1.0)))
	_slab(Vector3(65.4, 0, 38.2), Vector3(66.2, 0.95, 43.2), M.steel, d)            # le self
	_slab(Vector3(65.35, 0.95, 38.2), Vector3(66.25, 1.0, 43.2), M.steel, d)
	L.block(65.4, 38.2, 66.2, 43.2, 1.0)
	_text("CANTINE", 60, Color("#2b2d2f"), Vector3(58.5, 2.55, 44.69), 0.0, d)
	_slab(Vector3(68.0, 0, 42.6), Vector3(76.6, 0.92, 43.3), M.steel, d)            # la cuisine
	_slab(Vector3(76.0, 0, 38.0), Vector3(76.75, 0.92, 42.5), M.steel, d)
	L.block(68.0, 42.6, 76.6, 43.3, 0.92)
	L.block(76.0, 38.0, 76.75, 42.5, 0.92)
	for p in [[70.0, 42.95], [72.4, 42.95], [76.4, 40.0]]:
		_mi(_cyl(0.28, 0.4), M.steel, Vector3(p[0], 1.12, p[1]), Vector3.ZERO, d)
	_mi(_cyl(0.25, 0.35), M.steel, Vector3(71.2, 0.18, 40.0), Vector3(PI / 2, 0.4, 0), d)
	L.floor_decal("blood_floor_1", 72.0, 40.5, 1.3, 0.3, Color.WHITE, true)
	# ---- le couloir est et la porte du gymnase, barricadée de l'intérieur
	_drawings(d, Vector3(52.5, 1.8, 44.67), Vector3(59.5, 1.8, 44.67), Vector3(0, 0, 1), 7, rng)
	_text("NE PAS OUVRIR", 90, Color("#b81d14"), Vector3(60.29, 1.2, 46.0), -PI / 2, d)
	L.floor_decal("blood_floor_0", 58.0, 45.8, 1.2, 0.0, Color.WHITE, true)
	# ---- le gymnase (x 61–76, z 45–52) : parquet, paniers, espaliers, tapis, et le camp du survivant
	_slab(Vector3(60.66, 0.02, 44.66), Vector3(77.18, 0.035, 53.18), M.gym_floor, d)
	for ln in [[68.9, 45.0, 69.1, 52.9], [61.0, 48.9, 77.0, 49.1]]:
		_slab(Vector3(ln[0], 0.036, ln[1]), Vector3(ln[2], 0.04, ln[3]), M.white, d)
	for e in [[61.0, 1.0], [76.85, -1.0]]:
		_slab(Vector3(e[0] - 0.02 * e[1], 2.0, 48.2), Vector3(e[0] + 0.06 * e[1], 3.0, 49.8), M.white, d)
		_mi(_box(0.45, 0.03, 0.45), M.orange, Vector3(e[0] + 0.32 * e[1], 2.45, 49.0), Vector3.ZERO, d)
	var rungs := []
	for i in 6:
		for j in 9:
			rungs.append(Transform3D(Basis(), Vector3(63.0 + i * 0.9, 0.25 + j * 0.3, 44.75)))
	_multi(_box(0.85, 0.035, 0.035), M.wood, rungs, [], d)
	for i in 7:
		_slab(Vector3(62.55 + i * 0.9, 0, 44.66), Vector3(62.6 + i * 0.9, 2.8, 44.84), M.wood, d)
	for m in [[71.0, 45.8, 0.1, 0.0], [71.05, 45.8, 0.06, 0.14], [73.2, 46.0, 0.0, 0.3]]:
		_mi(_box(2.0, 0.08, 1.0), M.mat_blue, Vector3(m[0], m[2] + 0.04 + m[3], m[1]), Vector3(0, m[2], 0), d)
	L.block(70.0, 45.2, 74.3, 46.5, 0.3)
	# la barricade contre la porte : tables, bancs, chariot de ballons
	for b in [[61.3, 45.6, 0.3, 0.7], [61.8, 46.4, -0.4, 1.2], [62.4, 45.3, 1.2, 0.0]]:
		_mi(_box(1.6, 0.05, 0.8), M.wood, Vector3(b[0], 0.75, b[1]), Vector3(b[3], b[2], 0), d)
	_slab(Vector3(61.0, 0, 46.8), Vector3(63.6, 0.45, 47.1), M.wood, d)
	_mi(_box(0.8, 0.7, 0.6), M.cart, Vector3(62.9, 0.35, 46.0), Vector3(0, 0.3, 0), d)
	L.block(60.7, 45.0, 63.8, 47.2, 1.0)
	# le camp du survivant : sac de couchage, conserves, lampe de camping (on voit sa lueur sous la porte)
	var sb := 0.0
	if Cat.has("camp/lit_camp"):             # un vrai lit de camp (Sketchfab), le sac de couchage dessus
		var lc := Cat.inst("camp/lit_camp"); lc.position = Vector3(74.6, 0, 51.2); lc.rotation.y = 0.2; d.add_child(lc)
		sb = 0.52
		L.block(74.1, 50.2, 75.1, 52.2, 0.56)
	_mi(_box(0.66 if sb > 0.0 else 0.8, 0.12, 1.9 if sb > 0.0 else 2.0), _tint("batiments_toile", Color("#3e4d2c")), Vector3(74.6, sb + 0.06, 51.2), Vector3(0, 0.2, 0), d)
	_mi(_box(0.5, 0.15, 0.35), _tint("batiments_toile", Color("#5d4a3a")), Vector3(74.8, 0.12, 52.4) if sb == 0.0 else Vector3(73.6, 0.08, 52.5), Vector3(0, 0.1, 0), d)
	for i in 7:
		var cp := Vector3(72.6 + (i % 4) * 0.13, 0.0, 52.4 + (i / 4) * 0.13)
		if Cat.has("magasin/conserves"):          # ses conserves, sans étiquette
			var cv := Cat.inst("magasin/conserves"); cv.scale = Vector3.ONE * 0.55; cv.position = cp; cv.rotation.y = i * 1.3; d.add_child(cv)
		else:
			_mi(_cyl(0.045, 0.11), M.steel, cp + Vector3(0, 0.06, 0), Vector3.ZERO, d)
	_prop("vintage_radio_transceiver", Vector3(0.4, 0.25, 0.25), Vector3(73.3, 0, 51.3), 0.6, d)
	_prop("Barrel_01", Vector3(0.55, 0.85, 0.55), Vector3(76.3, 0, 45.4), 0.0, d, true)
	if Cat.has("bureau/casiers"):            # les casiers bleus du vestiaire du gymnase (Sketchfab), un resté ouvert
		var cs := Cat.inst("bureau/casiers"); cs.position = Vector3(76.45, 0, 47.2); cs.rotation.y = PI; d.add_child(cs)
		L.block(76.05, 46.6, 76.85, 47.8, 1.8)
	var lamp := _mi(_cyl(0.08, 0.22), _plain(Color(1.0, 0.8, 0.5), 0.4, 0.0, 3.0), Vector3(73.9, 0.11, 50.4), Vector3.ZERO, d)
	_lamp("ecole", d, Vector3(73.9, 0.6, 50.4), Color(1.0, 0.72, 0.42), 0.9, 7.0, lamp.material_override, true)
	_text("ILS ENTENDENT TOUT", 70, Color("#b81d14"), Vector3(77.16, 1.7, 51.0), -PI / 2, d)
	# lumières de l'école : un tube grésille dans le hall, le reste éteint
	var fl: MeshInstance3D = _tube(d, Vector3(49.5, 3.24, 45.5), PI / 2, M.tube.duplicate())
	_lamp("ecole", d, Vector3(49.5, 2.8, 45.5), Color(0.85, 1.0, 0.92), 1.1, 8.0, fl.material_override)
	var gt: MeshInstance3D = _tube(d, Vector3(68.5, 3.24, 48.5), PI / 2, M.tube.duplicate())      # le gymnase : un seul tube tient encore
	_lamp("ecole", d, Vector3(68.5, 2.9, 48.5), Color(0.85, 0.95, 1.0), 0.7, 11.0, gt.material_override)
	for t in [[43.0, 41.0], [43.0, 49.0], [56.0, 41.0], [62.0, 41.0], [55.6, 50.0], [56.0, 45.8], [64.0, 48.5], [73.0, 48.5]]:
		_tube(d, Vector3(t[0], 3.24, t[1]), 0.0, M.tube_off)
	_prods(d)


# ------------------------------------------------------------------ la horde endormie (avenue entre le supermarché et l'hôpital)
## Les groupes endormis. La horde de l'avenue dort debout, serrée contre le barrage ; d'autres dorment dans l'école
## et dans le supermarché. Un coup de feu à moins de 24 m, un pas trop près, une balle : ils se réveillent,
## et chaque réveillé réveille ses voisins. Un groupe est mis en place quand le joueur arrive en ville, assez loin de lui.
const HORDE := Rect2(20.5, 100.0, 17.0, 13.0)
const GROUPS := {
	"avenue": {"rects": [HORDE], "n": [8, 14, 20, 26], "seed": 113, "dense": true, "far": 40.0},
	"ecole": {"rects": [Rect2(39.2, 38.2, 6.8, 5.6), Rect2(39.2, 46.2, 6.8, 5.6), Rect2(52.4, 38.4, 12.6, 4.4),
		Rect2(52.4, 48.3, 6.8, 3.8)], "n": [4, 6, 8, 10], "seed": 51, "dense": false, "far": 35.0},
	"supermarche": {"rects": [Rect2(-18.8, 98.4, 35.0, 8.2), Rect2(-18.6, 108.2, 13.0, 3.4)], "n": [3, 5, 7, 8], "seed": 97, "dense": false, "far": 35.0},
	# étape 14 bis e (souterrain.gd) : la chambre des vannes et l'alcôve du chantier ; la rame et les quais du métro
	"egouts": {"rects": [Rect2(-49.6, -41.7, 15.0, 2.3), Rect2(-49.6, -32.8, 15.0, 2.5), Rect2(-51.6, -15.8, 6.5, 1.6)], "n": [3, 4, 6, 8], "seed": 61, "dense": false, "far": 30.0},
	"metro": {"rects": [Rect2(-61.6, -52.9, 13.2, 1.8), Rect2(-45.6, -52.9, 13.2, 1.8), Rect2(-69.0, -49.7, 44.0, 3.2), Rect2(-69.0, -57.6, 44.0, 3.2)], "n": [4, 6, 8, 10], "seed": 71, "dense": false, "far": 30.0},
	# étape 20 : dans la rue (dehors seulement) : la grande rue des urgences et du supermarché, la rue de l'école
	"rue_centre": {"rects": [Rect2(-14.0, 85.0, 86.0, 9.0)], "n": [3, 4, 5, 6], "seed": 201, "dense": false, "far": 30.0, "dehors": true},
	"rue_ecole": {"rects": [Rect2(22.5, 32.0, 11.0, 46.0)], "n": [2, 3, 4, 5], "seed": 202, "dense": false, "far": 30.0, "dehors": true},
}
## Étape 20 : hors de la horde de l'avenue (qui dort serrée contre le barrage), ils errent au lieu de dormir. Leur pose
## (sur 10) : il marche, tourné vers un mur, penché sur un corps (au plus 2 corps par groupe, 1 dans la rue).
const POSES_DEDANS := ["", "", "", "mur", "mur", "mur", "mur", "corps", "corps", "corps"]
const POSES_RUE := ["", "", "", "", "", "", "", "mur", "corps", "corps"]
var horde: Array = []                     # tous les endormis (ou réveillés) de tous les groupes
var _grp: Dictionary = {}                 # id → {on, q, n, kills, list}
var _horde_chk := 0.0
var _hrng := RandomNumberGenerator.new()

func _gcenter(id: String) -> Vector2:
	var rs: Array = GROUPS[id].rects
	var c := Vector2.ZERO
	for r in rs: c += (r as Rect2).get_center()
	return c / rs.size()

## La horde de l'avenue, tout de suite (tours de vérification).
func spawn_horde(id := "avenue") -> void:
	var gd: Dictionary = GROUPS[id]
	var rng := RandomNumberGenerator.new(); rng.seed = gd.seed
	var n: int = gd.n[clampi(int(G.settings.quality), 0, 3)]
	var rs: Array = gd.rects
	var pts: Array = []
	var tries := 0
	while pts.size() < n and tries < 3000:
		tries += 1
		var r: Rect2 = rs[rng.randi() % rs.size()]
		var p := Vector2(rng.randf_range(r.position.x, r.end.x), rng.randf_range(r.position.y, r.end.y))
		if gd.dense: p.y = r.end.y - pow(rng.randf(), 1.7) * r.size.y      # serrés contre le barrage
		var c := Grid.cell_at(p.x, p.y)
		if c < 0 or Grid.solid[c] > 0.0: continue
		if gd.get("dehors", false) and (covers(p.x, p.y, 1.0) or Grid.zone_of[c] != "ville"): continue
		var ok := true
		for q in pts:
			if (q as Vector2).distance_to(p) < 1.1:
				ok = false
				break
		if ok: pts.append(p)
	_grp[id] = {"on": true, "q": pts, "n": pts.size(), "kills": 0, "list": [], "corps": 0}

func _horde_tick(dt: float) -> void:
	var P = G.player
	var me := Vector2(P.x, P.z)
	for id in GROUPS:
		if _grp.has(id) and _grp[id].on: continue
		if G.mode == "play" and not G.t_on("noz") and Grid.zone_at(P.x, P.z) == "ville" and me.distance_to(_gcenter(id)) > GROUPS[id].far and G.reseau.peupler(_gcenter(id)):
			spawn_horde(id)
	var pending := false
	for id in _grp:
		var gr: Dictionary = _grp[id]
		# deux par image (pas d'à-coup)
		for i in 2:
			if gr.q.is_empty(): break
			var p: Vector2 = gr.q.pop_back()
			var Dr = G.director
			var m: Dictionary = G.md()
			var st: Dictionary = Dr.zombie_stats(Dr.curves(maxf(Dr.level, 3.0), m), m)
			if GROUPS[id].dense:
				st.asleep = true
				st.yaw = _hrng.randf_range(-0.7, 0.7)          # la horde : tournée vers le barrage
			else:
				st.erre = true
				st.yaw = _hrng.randf() * TAU
				var poses: Array = POSES_RUE if GROUPS[id].get("dehors", false) else POSES_DEDANS
				var pose: String = poses[_hrng.randi() % poses.size()]
				if pose == "corps":
					if gr.corps >= (1 if GROUPS[id].get("dehors", false) else 2): pose = ""
					else: gr.corps += 1
				st.pose = pose
			var zb = Dr.spawn(p.x, p.y, st)
			gr.list.append(zb); horde.append(zb)
		if not gr.q.is_empty(): pending = true
	_horde_chk -= dt
	if _horde_chk > 0.0 or pending: return
	_horde_chk = 1.0
	for i in range(horde.size() - 1, -1, -1):
		if not is_instance_valid(horde[i]) or horde[i].gone or horde[i].dead: horde.remove_at(i)
	for id in _grp:
		var gr: Dictionary = _grp[id]
		if not gr.on: continue
		for i in range(gr.list.size() - 1, -1, -1):
			var zb = gr.list[i]
			if not is_instance_valid(zb) or zb.gone or zb.dead:
				if is_instance_valid(zb) and zb.dead: gr.kills += 1
				gr.list.remove_at(i)
		# effacé sans avoir été tué (le joueur est mort, partie rechargée, mode démo) : il reviendra
		if gr.list.is_empty() and gr.kills < gr.n / 2: gr.on = false

## Un zombie de la horde se réveille : ses voisins suivent, un peu après.
func horde_wake(x: float, z: float) -> void:
	for zb in horde:
		if is_instance_valid(zb) and zb.dormant and Vector2(zb.x - x, zb.z - z).length() < 11.0:
			zb.wake(_hrng.randf_range(0.15, 1.1))

func group_sleeping(id: String) -> int:
	var n := 0
	if _grp.has(id):
		for zb in _grp[id].list:
			if is_instance_valid(zb) and zb.calm: n += 1
	return n

func horde_sleeping() -> int:
	var n := 0
	for zb in horde:
		if is_instance_valid(zb) and zb.calm: n += 1
	return n


# ------------------------------------------------------------------ jeu
func reset() -> void:
	_grp = {}
	horde = []
	for txt in unlocked:
		for pv in leaves.get(txt, []): pv.rotation.y = 0.0
		_lock_cells(txt, W)
	unlocked = {}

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
	_horde_tick(dt)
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
			if lt[3]: on = 0.92 + 0.08 * sin(_t * 1.7)                                 # lampe de camping : stable
			lt[0].light_energy = lt[2] * on
			var m: StandardMaterial3D = lt[1]
			if m: m.emission_energy_multiplier = 0.15 + 3.0 * on
			k += 1
	for sg in signs:
		var on := 0.25 if sin(_t * 1.3) > 0.93 and sin(_t * 17.0) > 0.0 else 1.0
		sg[0].emission_energy_multiplier = sg[1] * on

func _lock_cells(txt: String, v: float) -> void:
	for id in BUILDINGS:
		for wl in walls_of(BUILDINGS[id]):
			for h in wl[4]:
				if h.size() > 3 and h[2] == "locked" and h[3] == txt:
					for k in range(h[0], h[1]):
						var c := Grid.cell_at((k if wl[0] == "z" else wl[1]) + 0.5, (wl[1] if wl[0] == "z" else k) + 0.5)
						if c >= 0: Grid.solid[c] = v

## Ouvrir une porte fermée (« RÉSERVE », « ARMURERIE », « GYMNASE ») : le battant tourne, la grille s'ouvre.
func open_lock(txt: String, now := false) -> void:
	if unlocked.has(txt): return
	unlocked[txt] = true
	_lock_cells(txt, 0.0)
	var pvs: Array = leaves.get(txt, [])
	for i in pvs.size():
		var pv: Node3D = pvs[i]
		var ang := 1.65 if i == 0 else -1.65          # les deux battants s'ouvrent du même côté
		if now: pv.rotation.y = ang
		else:
			var tw := create_tween()
			tw.tween_property(pv, "rotation:y", ang, 1.3 + 0.15 * i).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if pvs.size() > 0 and not now:
		Sfx.play3d("door", pvs[0].global_position + Vector3(0, 1.0, 0), -2.0)
	if G.player: Grid.flow_now(G.player.x, G.player.z)
	if G.hud: G.hud.map_dirty = true

func interact() -> Variant:
	var P = G.player
	var me := Vector2(P.x, P.z)
	for lk in LOCKS:
		if unlocked.has(LOCK_TXT[lk[0]]): continue
		if me.distance_to(lk[1]) < 1.6:
			var txt: String = lk[2]
			return {"text": func(): return G.shop.key() + "  " + txt, "use": _locked}
	return null

func _locked() -> void:
	if G.voix: G.voix.dire("door")
	Sfx.play("deny", -4.0)
	G.say("FERMÉ", Color("#e0a050"))
