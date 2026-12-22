extends Node
## Craft : 25 pièces de bric-à-brac ramassées dans le complexe et dans la ville (7 armes × 3 pièces + 4 pour le Bâton
## Électrique), un seul établi dans la salle forte, à côté de la caisse mystère : un menu propose les armes dont on a
## toutes les pièces, et les pièces sont consommées. Places tirées au hasard à chaque partie, comme les pièces du plan
## (quest.gd) : modèle fait ici, rayon vert, petite lumière.

const ARMS := [
	{"id": "riveteuse", "name": "Riveteuse", "what": "clous en rafale, traversent 3 zombies",
		"parts": ["ferraille", "ressort", "chassis"]},
	{"id": "lancescie", "name": "Lance-scie", "what": "lame lancée qui rebondit et traverse",
		"parts": ["disque", "moteur", "bobine_e"]},
	{"id": "impulsion", "name": "Canon à impulsion", "what": "onde qui blesse et projette",
		"parts": ["condo", "tube", "batterie_l"]},
	{"id": "acide", "name": "Pistolet à acide", "what": "boule en cloche, flaque qui ronge",
		"parts": ["fiole", "pompe", "buse"]},
	{"id": "chalumeau", "name": "Chalumeau", "what": "flamme courte qui brûle",
		"parts": ["gaz", "piezo", "tuyau"]},
	{"id": "arbalete", "name": "Arbalète", "what": "carreau qui se plante puis explose",
		"parts": ["arc", "charge", "detente"]},
	{"id": "masse", "name": "Masse électrique", "what": "corps à corps, l'arc saute aux voisins",
		"parts": ["masse_t", "cuivre", "cellule"]},
	{"id": "baton", "name": "Bâton Électrique", "what": "éclair en chaîne, terrasse le Colosse",
		"parts": ["cristal", "hampe", "anneau", "accu"]},
]
const PARTS := {
	"ferraille": "Ferraille et tiges", "ressort": "Ressort haute pression", "chassis": "Poignée et châssis",
	"disque": "Disque de scie", "moteur": "Moteur rotatif", "bobine_e": "Bobine d'entraînement",
	"condo": "Condensateur haute tension", "tube": "Tube pressurisé", "batterie_l": "Batterie de labo",
	"fiole": "Réservoir chimique", "pompe": "Pompe étanche", "buse": "Buse",
	"gaz": "Bouteille de gaz", "piezo": "Allumeur piézo", "tuyau": "Tuyau renforcé",
	"arc": "Bras de lancement", "charge": "Charge explosive instable", "detente": "Détente",
	"masse_t": "Clé lourde", "cuivre": "Bobine de cuivre", "cellule": "Cellule électrique",
	"cristal": "Cristal conducteur", "hampe": "Hampe en alliage", "anneau": "Anneau arc-électrique", "accu": "Accumulateur",
}
const BENCH := Vector3(42.0, 0.0, -67.58)     # l'établi (salle forte, contre le mur sud, à droite de la caisse)
const BENCH_USE := Vector2(42.0, -66.3)
const INSIDE := 12                            # pièces dans le complexe ; les autres dehors (ville, épaves)
const OUT_SPOTS := [[26.8, 39.2], [29.2, 60.35], [23.6, 88.6], [-29.4, 53.0], [85.6, 63.0], [53.2, 88.2]]   # épaves

var it := {}          # id → {st: cachee | portee | utilisee, at: Vector3, m, light, beam, sp}
var made: Array = []  # armes fabriquées
var cand_in: Array = []
var cand_out: Array = []
var M := {}
var P

func _ready() -> void:
	P = G.player

func arm_of(pid: String) -> Dictionary:
	for a in ARMS:
		if pid in a.parts: return a
	return {}

# ------------------------------------------------------------------ matériaux, petits outils
func _mat(col: Color, metal: float, rough: float, emis := Color.BLACK, e := 0.0) -> StandardMaterial3D:
	if e <= 0.0: return Mat.detail(col, metal, rough, 14.0)      # R5 b : vraie surface (relief, rugosité)
	var m := StandardMaterial3D.new()
	m.albedo_color = col; m.metallic = metal; m.roughness = rough
	if e > 0.0:
		m.emission_enabled = true; m.emission = emis; m.emission_energy_multiplier = e
	return m

func _mi(g: Node3D, mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new(); m.mesh = mesh; m.material_override = mat; m.position = pos; m.rotation = rot
	g.add_child(m)
	return m

func _box(g: Node3D, sx: float, sy: float, sz: float, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	return _mi(g, Bloc.box(Vector3(sx, sy, sz), 0.004), mat, pos, rot)          # R5 b : pièce taillée (scripts/bloc.gd)

func _cyl(g: Node3D, r0: float, r1: float, h: float, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, seg := 14) -> MeshInstance3D:
	return _mi(g, Bloc.cyl(r1, h, seg, 0.003, r0), mat, pos, rot)

func _tor(g: Node3D, r0: float, r1: float, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	return _mi(g, Bloc.torus(r0, r1, 20, 8), mat, pos, rot)

# ------------------------------------------------------------------ les 25 pièces (modèles faits ici, ~20 cm)
const Z := Vector3(PI / 2, 0, 0)
const XR := Vector3(0, 0, PI / 2)
func part_model(id: String) -> Node3D:
	var g := Node3D.new()
	# vrai modèle (Sketchfab, tools/sketchfab/liste.mjs) : à sa vraie taille, jamais plus petit que 13 cm (×1,5 posé par terre)
	if Cat.has("craft/" + id):
		var m: Node3D = Cat.inst("craft/" + id)
		var t: Array = Cat.info("craft/" + id).get("taille", [0.2, 0.2, 0.2])
		var big: float = maxf(t[0], maxf(t[1], t[2]))
		if big < 0.13: m.scale = Vector3.ONE * (0.13 / big)
		g.add_child(m)
		return g
	match id:
		"ferraille":       # fagot de tiges filetées tenu par du fil de fer
			for k in 5:
				_cyl(g, 0.009, 0.009, 0.34, M.steel, Vector3(-0.03 + (k % 3) * 0.03, 0.02 + (k / 3) * 0.022, 0), XR, 8)
			for x in [-0.1, 0.1]: _tor(g, 0.045, 0.052, M.iron, Vector3(x, 0.03, 0), Vector3(0, PI / 2, 0))
		"ressort":         # gros ressort sur deux coupelles
			for k in 7: _tor(g, 0.038, 0.05, M.spring, Vector3(0, 0.03 + k * 0.022, 0), Vector3(0.12, 0, 0))
			_cyl(g, 0.055, 0.055, 0.012, M.iron, Vector3(0, 0.02, 0)); _cyl(g, 0.055, 0.055, 0.012, M.iron, Vector3(0, 0.19, 0))
		"chassis":         # poignée caoutchoutée sur une plaque percée
			_box(g, 0.24, 0.012, 0.09, M.steel, Vector3(0, 0.006, 0))
			_box(g, 0.04, 0.13, 0.045, M.rubber, Vector3(0.06, 0.07, 0), Vector3(0, 0, -0.25))
			_box(g, 0.012, 0.05, 0.03, M.iron, Vector3(-0.02, 0.03, 0))
		"disque":          # disque de scie et ses dents
			_cyl(g, 0.12, 0.12, 0.006, M.steel, Vector3(0, 0.004, 0), Vector3.ZERO, 28)
			for k in 18:
				var a := k / 18.0 * TAU
				_box(g, 0.025, 0.006, 0.018, M.steel, Vector3(cos(a) * 0.125, 0.004, sin(a) * 0.125), Vector3(0, -a, 0))
			_cyl(g, 0.025, 0.025, 0.01, M.red, Vector3(0, 0.008, 0))
		"moteur":          # moteur électrique : corps, ailettes, axe
			_cyl(g, 0.06, 0.06, 0.14, M.blue, Vector3(0, 0.06, 0), XR)
			for k in 6: _tor(g, 0.058, 0.064, M.iron, Vector3(-0.05 + k * 0.02, 0.06, 0), Vector3(0, 0, PI / 2))
			_cyl(g, 0.008, 0.008, 0.06, M.steel, Vector3(0.1, 0.06, 0), XR, 8)
			_box(g, 0.1, 0.012, 0.11, M.iron, Vector3(0, 0.006, 0))
		"bobine_e":        # bobine de câble d'acier sur un touret
			_cyl(g, 0.06, 0.06, 0.012, M.wood, Vector3(0, 0.006, 0)); _cyl(g, 0.06, 0.06, 0.012, M.wood, Vector3(0, 0.1, 0))
			_cyl(g, 0.045, 0.045, 0.09, M.steel, Vector3(0, 0.053, 0))
		"condo":           # gros condensateur cylindrique, bornes
			_cyl(g, 0.05, 0.05, 0.16, M.black, Vector3(0, 0.08, 0))
			_cyl(g, 0.051, 0.051, 0.05, M.yellow, Vector3(0, 0.1, 0))
			for x in [-0.02, 0.02]: _cyl(g, 0.008, 0.008, 0.03, M.brass, Vector3(x, 0.175, 0), Vector3.ZERO, 8)
		"tube":            # tube pressurisé, manomètre
			_cyl(g, 0.04, 0.04, 0.3, M.steel, Vector3(0, 0.04, 0), XR)
			for x in [-0.15, 0.15]: _cyl(g, 0.046, 0.046, 0.02, M.brass, Vector3(x, 0.04, 0), XR)
			_cyl(g, 0.025, 0.025, 0.012, M.white, Vector3(0.04, 0.09, 0))
		"batterie_l":      # batterie de labo (boîtier gris, voyant vert)
			_box(g, 0.16, 0.1, 0.11, M.grey, Vector3(0, 0.05, 0))
			_box(g, 0.05, 0.012, 0.02, M.black, Vector3(0, 0.106, 0))
			_box(g, 0.02, 0.012, 0.004, M.glow_g, Vector3(0.05, 0.07, 0.056))
		"fiole":           # réservoir chimique : bocal vert, bouchon
			_cyl(g, 0.05, 0.05, 0.13, M.acid, Vector3(0, 0.065, 0))
			_cyl(g, 0.03, 0.03, 0.03, M.black, Vector3(0, 0.145, 0))
			_box(g, 0.06, 0.04, 0.004, M.yellow, Vector3(0, 0.07, 0.051))
		"pompe":           # petite pompe : corps, levier, raccords
			_cyl(g, 0.035, 0.035, 0.12, M.red, Vector3(0, 0.06, 0))
			_box(g, 0.14, 0.012, 0.016, M.steel, Vector3(0.05, 0.13, 0), Vector3(0, 0, 0.2))
			for x in [-0.045, 0.045]: _cyl(g, 0.012, 0.012, 0.04, M.brass, Vector3(x, 0.03, 0), XR, 8)
		"buse":            # buse conique en laiton
			_cyl(g, 0.012, 0.035, 0.12, M.brass, Vector3(0, 0.035, 0), XR)
			_tor(g, 0.03, 0.04, M.brass, Vector3(-0.06, 0.035, 0), Vector3(0, 0, PI / 2))
		"gaz":             # petite bouteille de gaz rouge, robinet
			_cyl(g, 0.045, 0.045, 0.2, M.red, Vector3(0, 0.1, 0))
			_cyl(g, 0.045, 0.02, 0.04, M.red, Vector3(0, 0.22, 0))
			_cyl(g, 0.012, 0.012, 0.04, M.brass, Vector3(0, 0.255, 0), Vector3.ZERO, 8)
		"piezo":           # allumeur piézo (gâchette noire, tête orange)
			_box(g, 0.03, 0.12, 0.03, M.black, Vector3(0, 0.06, 0), Vector3(0, 0, -0.2))
			_box(g, 0.08, 0.03, 0.03, M.orange, Vector3(0.04, 0.12, 0))
			_cyl(g, 0.006, 0.006, 0.05, M.steel, Vector3(0.1, 0.12, 0), XR, 6)
		"tuyau":           # tuyau tressé enroulé
			for k in 3: _tor(g, 0.06, 0.08, M.hose, Vector3(0, 0.012 + k * 0.022, 0))
			_cyl(g, 0.014, 0.014, 0.05, M.brass, Vector3(0.08, 0.06, 0.04), XR, 8)
		"arc":             # bras de lancement : lame d'acier courbée, câble
			for s in [-1, 1]: _box(g, 0.2, 0.014, 0.03, M.steel, Vector3(s * 0.1, 0.02, 0.02), Vector3(0, s * 0.3, 0))
			_box(g, 0.05, 0.03, 0.05, M.iron, Vector3(0, 0.02, -0.01))
			_cyl(g, 0.003, 0.003, 0.36, M.black, Vector3(0, 0.03, 0.075), XR, 4)
		"charge":          # charge instable : bâtons, ruban, minuterie
			for k in 3: _cyl(g, 0.022, 0.022, 0.18, M.dyn, Vector3(0, 0.022, -0.045 + k * 0.045), XR)
			_box(g, 0.05, 0.02, 0.15, M.black, Vector3(0, 0.05, 0))
			_box(g, 0.03, 0.006, 0.02, M.glow_r, Vector3(0, 0.063, 0))
		"detente":         # mécanisme de détente (plaque, gâchette, ressort)
			_box(g, 0.12, 0.05, 0.02, M.iron, Vector3(0, 0.04, 0))
			_box(g, 0.012, 0.05, 0.012, M.steel, Vector3(0.02, 0.0, 0), Vector3(0, 0, 0.3))
			_tor(g, 0.008, 0.012, M.spring, Vector3(-0.03, 0.04, 0.012))
		"masse_t":         # clé lourde (manche, tête ouverte)
			_box(g, 0.3, 0.02, 0.035, M.steel, Vector3(0, 0.01, 0))
			_tor(g, 0.03, 0.055, M.steel, Vector3(0.17, 0.012, 0))
			_box(g, 0.03, 0.022, 0.036, M.steel, Vector3(-0.16, 0.011, 0))
		"cuivre":          # bobine de cuivre nue
			for k in 6: _tor(g, 0.045, 0.058, M.copper, Vector3(0, 0.01 + k * 0.014, 0))
			_cyl(g, 0.045, 0.045, 0.09, M.black, Vector3(0, 0.045, 0))
		"cellule":         # cellule électrique (gros accu cylindrique bleu)
			_cyl(g, 0.035, 0.035, 0.15, M.blue, Vector3(0, 0.035, 0), XR)
			_cyl(g, 0.036, 0.036, 0.02, M.white, Vector3(0.05, 0.035, 0), XR)
			_cyl(g, 0.012, 0.012, 0.012, M.steel, Vector3(0.081, 0.035, 0), XR, 8)
		"cristal":         # cristal conducteur : pointe qui luit dans une bague
			_cyl(g, 0.0, 0.035, 0.09, M.cryst, Vector3(0, 0.12, 0), Vector3.ZERO, 6)
			_cyl(g, 0.035, 0.0, 0.05, M.cryst, Vector3(0, 0.05, 0), Vector3.ZERO, 6)
			_tor(g, 0.034, 0.044, M.brass, Vector3(0, 0.075, 0))
		"hampe":           # hampe en alliage, embouts
			_cyl(g, 0.018, 0.018, 0.5, M.alloy, Vector3(0, 0.02, 0), XR, 10)
			for x in [-0.25, 0.25]: _cyl(g, 0.024, 0.024, 0.04, M.black, Vector3(x, 0.02, 0), XR, 10)
		"anneau":          # anneau arc-électrique : tore de cuivre, isolateurs
			_tor(g, 0.07, 0.085, M.copper, Vector3(0, 0.02, 0))
			for k in 4:
				var a := k / 4.0 * TAU
				_cyl(g, 0.012, 0.012, 0.03, M.white, Vector3(cos(a) * 0.078, 0.035, sin(a) * 0.078), Vector3.ZERO, 8)
			_cyl(g, 0.02, 0.02, 0.006, M.cryst, Vector3(0, 0.02, 0))
		"accu":            # accumulateur : boîtier, jauge bleue
			_box(g, 0.13, 0.08, 0.08, M.black, Vector3(0, 0.04, 0))
			for k in 4: _box(g, 0.018, 0.012, 0.004, M.glow_b if k < 3 else M.grey, Vector3(-0.03 + k * 0.02, 0.05, 0.041))
			_box(g, 0.08, 0.02, 0.03, M.yellow, Vector3(0, 0.09, 0))
	var w := Node3D.new(); w.add_child(g)
	return w

# ------------------------------------------------------------------ construction
func build() -> void:
	M.steel = _mat(Color("#9aa0a6"), 0.9, 0.35)
	M.iron = _mat(Color("#3c3f43"), 0.8, 0.5)
	M.spring = _mat(Color("#2b2d30"), 0.9, 0.3)
	M.rubber = _mat(Color("#161616"), 0.0, 0.85)
	M.red = _mat(Color("#b3261e"), 0.2, 0.45)
	M.blue = _mat(Color("#2c4f8f"), 0.3, 0.4)
	M.wood = _mat(Color("#6b4a2b"), 0.0, 0.7)
	M.black = _mat(Color("#1b1c1e"), 0.1, 0.5)
	M.yellow = _mat(Color("#e2b100"), 0.0, 0.5)
	M.brass = _mat(Color("#b8913f"), 1.0, 0.32)
	M.white = _mat(Color("#dedbd2"), 0.0, 0.5)
	M.grey = _mat(Color("#6d7277"), 0.2, 0.5)
	M.orange = _mat(Color("#e0641a"), 0.0, 0.5)
	M.hose = _mat(Color("#2d3238"), 0.3, 0.6)
	M.copper = _mat(Color("#c8693c"), 1.0, 0.3)
	M.alloy = _mat(Color("#c9ced6"), 1.0, 0.22)
	M.dyn = _mat(Color("#a8321d"), 0.0, 0.7)
	M.acid = _mat(Color("#7dff3a"), 0.0, 0.2, Color("#5fe022"), 1.5)
	M.acid.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; M.acid.albedo_color.a = 0.8
	M.cryst = _mat(Color("#8fe8ff"), 0.0, 0.1, Color("#5fd8ff"), 4.0)
	M.glow_g = _mat(Color("#36ff7a"), 0.0, 0.4, Color("#36ff7a"), 6.0)
	M.glow_b = _mat(Color("#6fd0ff"), 0.0, 0.4, Color("#6fd0ff"), 6.0)
	M.glow_r = _mat(Color("#ff3a2a"), 0.0, 0.4, Color("#ff3a2a"), 6.0)
	var beam_m := StandardMaterial3D.new()
	beam_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; beam_m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	beam_m.albedo_color = Color(0.45, 1.0, 0.3, 0.07); beam_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	for pid in PARTS:
		var st := {"st": "cachee", "at": Vector3.ZERO, "sp": randf()}
		st.m = part_model(pid)
		st.m.scale = Vector3.ONE * 1.5
		G.level.add_child(st.m)
		var bm := CylinderMesh.new(); bm.top_radius = 0.02; bm.bottom_radius = 0.05; bm.height = 3.0; bm.cap_top = false; bm.cap_bottom = false
		var beam := MeshInstance3D.new(); beam.mesh = bm; beam.material_override = beam_m; beam.position = Vector3(0, 1.5, 0)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		st.m.add_child(beam)
		st.beam = beam
		var L := OmniLight3D.new()
		L.light_color = Color(0.55, 1.0, 0.45); L.light_energy = 0.5; L.omni_range = 1.8; L.shadow_enabled = false
		L.position = Vector3(0, 0.2, 0)
		st.m.add_child(L)
		st.light = L
		it[pid] = st
	_candidates()
	_build_bench()

## Places possibles : cases de sol atteignables depuis le sas (portes comprises, pas au-delà des grillages), le long
## d'un mur ou d'un meuble (une pièce ne traîne pas au milieu d'un couloir), loin du départ.
func _candidates() -> void:
	var g0 = Garde.prendre("places")
	if g0 != null: cand_out.append_array(g0[0]); cand_in.append_array(g0[1]); return
	var start := Grid.cell_at(G.D.START.x, G.D.START.z)
	var seen := PackedByteArray(); seen.resize(Grid.NX * Grid.NZ)
	var q := PackedInt32Array([start]); seen[start] = 1
	var h := 0
	while h < q.size():
		var c := q[h]; h += 1
		var i := c % Grid.NX
		var j := c / Grid.NX
		for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
			var n := Grid.idx(i + d[0], j + d[1])
			if n < 0 or seen[n] == 1: continue
			if Grid.fence.size() > n and Grid.fence[n] == 1: continue
			if Grid.solid[n] >= 0.3 and Grid.door_of[n] == null: continue
			seen[n] = 1; q.append(n)
	for c in q:
		if Grid.solid[c] >= 0.3: continue
		var i := c % Grid.NX
		var j := c / Grid.NX
		var x := i + Grid.OX + 0.5
		var z := j + Grid.OZ + 0.5
		if Vector2(x - G.D.START.x, z - G.D.START.z).length() < 9.0: continue
		if Vector2(x - BENCH.x, z - BENCH.z).length() < 4.0: continue
		var wall := -1
		for k in 4:
			var d: Array = [[1, 0], [-1, 0], [0, 1], [0, -1]][k]
			var n := Grid.idx(i + d[0], j + d[1])
			if n >= 0 and Grid.solid[n] >= 0.3 and Grid.door_of[n] == null: wall = k
		if wall < 0: continue
		var zn := Grid.zone_of[c] as String
		var e := [x, z, wall]
		if zn == "ville" or zn == "": cand_out.append(e)
		elif zn != "forte": cand_in.append(e)
	Garde.ranger("places", [cand_out, cand_in])

func _build_bench() -> void:
	var g := Node3D.new(); g.position = BENCH
	G.level.add_child(g)
	var D := 0.78
	var sign_y := 2.38
	if Cat.has("bricole/etabli"):
		# vrai établi (Sketchfab, CC BY, voir CREDITS.md) : 2,05 m de long, plateau à 0,80 m, panneau à outils contre le
		# mur (-z), étau, servante rouge, réglette lumineuse ; reculé pour que son panneau touche le mur comme l'ancien
		var eb: Node3D = Cat.inst("bricole/etabli")
		eb.position = Vector3(0, 0, -0.1)
		g.add_child(eb)
		sign_y = 1.98
	else:
		_build_bench_code(g)
	var sp := SpotLight3D.new()
	sp.light_color = Color(1.0, 0.88, 0.7); sp.light_energy = 3.0; sp.spot_range = 4.5; sp.spot_angle = 55.0
	sp.position = Vector3(0, 2.2, 0.1); sp.rotation = Vector3(-PI / 2, 0, 0); sp.shadow_enabled = false
	g.add_child(sp)
	# pancarte
	var tex := Paint.make(512, 128, _draw_sign)
	var lm := StandardMaterial3D.new(); lm.albedo_texture = tex; lm.emission_enabled = true; lm.emission_texture = tex
	lm.emission_energy_multiplier = 0.4
	var q := QuadMesh.new(); q.size = Vector2(0.8, 0.2)
	_mi(g, q, lm, Vector3(0, sign_y, -D / 2 + 0.045))
	# dans la grille : 2 cases pleines contre le mur
	for x in [BENCH.x - 1.0, BENCH.x]:
		var c := Grid.cell_at(x + 0.5, BENCH.z)
		if c >= 0 and Grid.solid[c] < 0.95: Grid.solid[c] = 0.95

## Ancien établi fait en code (s'il manque assets/bricole/etabli.glb).
func _build_bench_code(g: Node3D) -> void:
	var wood := _mat(Color("#7a5634"), 0.0, 0.75)
	var top := _mat(Color("#5d4128"), 0.0, 0.6)
	var steel: Material = M.iron
	var W := 2.0
	var D := 0.78
	_box(g, W, 0.07, D, top, Vector3(0, 0.92, 0))
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_box(g, 0.07, 0.9, 0.07, steel, Vector3(sx * (W / 2 - 0.08), 0.45, sz * (D / 2 - 0.08)))
	_box(g, W - 0.1, 0.04, D - 0.1, wood, Vector3(0, 0.22, 0))                   # étagère du bas
	_box(g, 0.5, 0.18, 0.3, M.red, Vector3(-0.55, 0.33, 0.05))                    # caisse à outils rouge
	_box(g, 0.52, 0.03, 0.32, M.black, Vector3(-0.55, 0.43, 0.05))
	# panneau perforé au mur, outils accrochés
	var pb := _mat(Color("#8a7a5a"), 0.0, 0.8)
	_box(g, W, 1.0, 0.03, pb, Vector3(0, 1.75, -D / 2 + 0.02))
	for k in 30:
		_box(g, 0.012, 0.012, 0.005, M.black, Vector3(-0.9 + (k % 10) * 0.2, 1.4 + (k / 10) * 0.3, -D / 2 + 0.037))
	_box(g, 0.035, 0.32, 0.02, M.steel, Vector3(-0.7, 1.75, -D / 2 + 0.05), Vector3(0, 0, 0.15))     # clé
	_box(g, 0.3, 0.035, 0.02, M.wood, Vector3(-0.3, 1.95, -D / 2 + 0.05))                             # marteau
	_box(g, 0.08, 0.08, 0.04, M.steel, Vector3(-0.17, 1.95, -D / 2 + 0.05))
	_box(g, 0.035, 0.25, 0.02, M.orange, Vector3(0.15, 1.7, -D / 2 + 0.05))                           # tournevis
	_cyl(g, 0.11, 0.11, 0.03, M.steel, Vector3(0.6, 1.8, -D / 2 + 0.06), Vector3(PI / 2, 0, 0), 24)    # disque
	_tor(g, 0.1, 0.13, M.copper, Vector3(0.25, 2.05, -D / 2 + 0.06), Vector3(PI / 2, 0, 0))            # fil de cuivre
	# étau, pièces en vrac, bidon
	_box(g, 0.2, 0.12, 0.14, M.blue, Vector3(0.75, 1.02, 0.2))
	_box(g, 0.24, 0.05, 0.04, M.steel, Vector3(0.75, 1.1, 0.3))
	_cyl(g, 0.06, 0.06, 0.18, M.red, Vector3(0.35, 1.05, -0.1))
	_box(g, 0.3, 0.02, 0.2, M.steel, Vector3(-0.15, 0.965, 0.1), Vector3(0, 0.4, 0))
	_cyl(g, 0.05, 0.05, 0.01, M.steel, Vector3(0.05, 0.96, 0.22), Vector3.ZERO, 20)
	# lampe d'atelier au-dessus
	_cyl(g, 0.006, 0.006, 0.6, M.black, Vector3(0, 2.6, 0.05))
	_cyl(g, 0.05, 0.2, 0.14, M.yellow, Vector3(0, 2.25, 0.05), Vector3.ZERO, 20)

func _draw_sign(c: CanvasItem) -> void:
	c.draw_rect(Rect2(0, 0, 512, 128), Color("#1b1d1f"))
	c.draw_rect(Rect2(6, 6, 500, 116), Color("#f2b705"), false, 5.0)
	Paint.text(c, "bebas", 76, 256, 96, "ÉTABLI", Color("#f2b705"))

# ------------------------------------------------------------------ remise à zéro : nouvelles places
func reset() -> void:
	made.clear()
	var pids: Array = PARTS.keys()
	pids.shuffle()
	var used: Array = []
	var ins := cand_in.duplicate(); ins.shuffle()
	var outs := cand_out.duplicate(); outs.shuffle()
	var spots := OUT_SPOTS.duplicate(); spots.shuffle()
	for n in pids.size():
		var pid: String = pids[n]
		var st: Dictionary = it[pid]
		var pos := Vector3.ZERO
		if n >= INSIDE and n < INSIDE + 3 and not spots.is_empty():
			var s: Array = spots.pop_back()          # quelques-unes près des épaves de la ville
			pos = Vector3(s[0], 0.0, s[1])
		else:
			var pool: Array = ins if n < INSIDE else outs
			for e in pool:
				var ok := true
				for u in used:
					if Vector2(e[0] - u.x, e[1] - u.z).length() < (9.0 if n < INSIDE else 14.0): ok = false; break
				if ok:
					var d: Array = [[1, 0], [-1, 0], [0, 1], [0, -1]][e[2]]
					pos = Vector3(e[0] + d[0] * 0.22, 0.0, e[1] + d[1] * 0.22)     # contre le mur
					pool.erase(e)
					break
		used.append(pos)
		place(pid, pos, "cachee")

func place(pid: String, pos: Vector3, state: String) -> void:
	var st: Dictionary = it[pid]
	st.st = state
	st.at = pos
	st.m.position = pos + Vector3(0, 0.02, 0)
	st.m.rotation = Vector3(0, randf() * TAU, 0)
	st.m.visible = state == "cachee"

# ------------------------------------------------------------------ état
func held(pid: String) -> bool: return it[pid].st == "portee"
func found() -> int: return PARTS.keys().filter(func(p): return it[p].st != "cachee").size()
func ready_arms() -> Array:
	return ARMS.filter(func(a): return not a.id in made and a.parts.all(func(p): return it[p].st == "portee"))
func count(a: Dictionary) -> int:
	return a.parts.filter(func(p): return it[p].st != "cachee").size()

# ------------------------------------------------------------------ interactions
func interact() -> Variant:
	var k = G.shop.key()
	for pid in PARTS:
		var st: Dictionary = it[pid]
		if st.st != "cachee": continue
		if Vector2(P.x - st.at.x, P.z - st.at.z).length() > 1.4: continue
		var a := arm_of(pid)
		return {"text": func(): return k + "  Ramasser · " + PARTS[pid] + " [color=#9be36a]· " + a.name + " %d/%d[/color]" % [count(a) + 1, a.parts.size()],
			"use": pick.bind(pid)}
	if Vector2(P.x - BENCH_USE.x, P.z - BENCH_USE.y).length() < 1.6:
		var n := ready_arms().size()
		var low: bool = P.guns.any(func(g): return G.WEAPONS[g.id].has("energy") and int(g.mag) < G.weapons.cap(g))
		if low and n == 0:
			return {"text": func(): return k + "  Établi · [color=#7fe8ff]recharger le bâton sur la batterie[/color]", "use": func(): G.main.open_bench()}
		return {"text": func(): return k + "  Établi · " + ("[color=#9be36a]%d arme%s à fabriquer[/color]" % [n, "s" if n > 1 else ""] if n > 0 else "voir les plans"),
			"use": func(): G.main.open_bench()}
	return null

func pick(pid: String) -> void:
	var st: Dictionary = it[pid]
	if st.st != "cachee": return
	st.st = "portee"; st.m.visible = false
	Sfx.play("pickup", -4.0)
	var a := arm_of(pid)
	var c := count(a)
	G.say(String(PARTS[pid]).to_upper() + " · " + String(a.name).to_upper() + " %d/%d" % [c, a.parts.size()], Color("#9be36a"))
	if c == a.parts.size():
		G.say(String(a.name).to_upper() + " : TOUTES LES PIÈCES · À L'ÉTABLI", Color("#ffd84a"))
	if G.radio:
		if found() == 1: G.radio.event("craft_1")
		elif a.id == "baton" and c == a.parts.size(): G.radio.event("craft_baton")

## Fabrique l'arme à l'établi : les pièces sont consommées ; l'arme va en main dès qu'elle existe dans le jeu.
func make(id: String) -> bool:
	for a in ARMS:
		if a.id != id or id in made: continue
		if not a.parts.all(func(p): return it[p].st == "portee"): return false
		for p in a.parts: it[p].st = "utilisee"
		made.append(id)
		Sfx.play("clunk", -2.0)
		Sfx.play("swap", -4.0)
		G.say(String(a.name).to_upper() + " FABRIQUÉE", Color("#ffd84a"))
		if G.weapons.W.has(id): G.weapons.take_gun(id)
		return true
	return false

# ------------------------------------------------------------------ chaque image
func tick(dt: float, time: float) -> void:
	for pid in PARTS:
		var st: Dictionary = it[pid]
		if st.st != "cachee": continue
		var d2 := Vector2(P.x - st.at.x, P.z - st.at.z).length_squared()
		var near := d2 < 45.0 * 45.0
		st.m.visible = near
		if not near: continue
		st.beam.visible = G.t_on("see")          # le trait vert : seulement avec l'aide de la visite libre
		st.m.rotation.y += dt * 0.5
		st.light.light_energy = 0.35 + 0.25 * sin(time * 3.0 + st.sp * 6.0)

# ------------------------------------------------------------------ mode démo
func give_all() -> void:
	for pid in PARTS:
		if it[pid].st == "cachee":
			it[pid].st = "portee"; it[pid].m.visible = false
