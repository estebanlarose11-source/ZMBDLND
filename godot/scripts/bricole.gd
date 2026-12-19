extends Node3D
## Les 8 armes bricolées à l'établi (craft.gd) : modèles faits ici, comme le Souffleur (mystery.gd), avec les ancres
## muzzle / sight / front / rh / lh, et leur comportement (« craft » dans data/armes.json) :
##   rivet     Riveteuse : clous en rafale qui traversent 3 zombies (le tir normal de weapons.gd, pen 3) ;
##   scie      Lance-scie : lame lancée qui rebondit sur les murs et traverse les zombies ;
##   impulsion Canon à impulsion : onde en cône qui blesse et projette (comme le Souffleur, sans tuer d'un coup) ;
##   acide     Pistolet à acide : boule lancée en cloche, éclaboussure, flaque qui ronge 6 s ;
##   flamme    Chalumeau : flamme courte en continu, les zombies touchés brûlent 3 s ;
##   carreau   Arbalète : carreau qui se plante (zombie, mur, sol) puis explose ;
##   masse     Masse électrique : corps à corps, l'arc saute à 3 voisins ; sans munitions ;
##   eclair    Bâton Électrique : éclair en chaîne sur 5 zombies, charges qui reviennent seules ; ×4,5 sur le Colosse,
##             qu'il étourdit.
## Les dégâts qui durent (acide, brûlure) ne passent pas par G.hit (chaque coup y donne des Ƶ) : _dot().

var P
var M := {}
var shots: Array = []        # projectiles : {kind, p, v, t, m, w, ...}
var pools: Array = []        # flaques d'acide : {p, t, m, tick}
var burns := {}              # zombie → secondes de brûlure restantes
var burn_tick := 0.0
var swing_t := 0.0           # masse : geste en cours (s)
var swing_hit := false
var regen := {}              # bâton : temps avant la prochaine charge, par arme portée
var boom_lights: Array = []

func _ready() -> void:
	P = G.player
	M.steel = _mat(Color("#9aa0a6"), 0.9, 0.35)
	M.iron = _mat(Color("#34373b"), 0.8, 0.5)
	M.dark = _mat(Color("#18191b"), 0.3, 0.6)
	M.yellow = _mat(Color("#e2a700"), 0.1, 0.45)
	M.red = _mat(Color("#a8231c"), 0.2, 0.45)
	M.blue = _mat(Color("#2b4f8e"), 0.3, 0.4)
	M.wood = _mat(Color("#6b4a2b"), 0.0, 0.65)
	M.brass = _mat(Color("#b8913f"), 1.0, 0.3)
	M.copper = _mat(Color("#c8693c"), 1.0, 0.3)
	M.rubber = _mat(Color("#141414"), 0.0, 0.85)
	M.tape = _mat(Color("#8c8c84"), 0.0, 0.8)
	M.alloy = _mat(Color("#c9ced6"), 1.0, 0.22)
	M.orange = _mat(Color("#e0641a"), 0.0, 0.5)
	M.acid = _mat(Color("#6dff2e"), 0.0, 0.15, Color("#58e01a"), 2.5)
	M.acid.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; M.acid.albedo_color.a = 0.85
	M.glow_b = _mat(Color("#7fe8ff"), 0.0, 0.2, Color("#5fd8ff"), 5.0)
	M.glow_r = _mat(Color("#ff3a2a"), 0.0, 0.4, Color("#ff3a2a"), 6.0)
	M.pool = _mat(Color(0.35, 1.0, 0.15, 0.55), 0.0, 0.1, Color("#46d014"), 1.6)
	M.pool.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	M.pool.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

func reset() -> void:
	P = G.player
	for s in shots:
		if is_instance_valid(s.m): s.m.queue_free()
	for p in pools:
		if is_instance_valid(p.m): p.m.queue_free()
	shots.clear(); pools.clear(); burns.clear(); regen.clear()
	swing_t = 0.0

# ------------------------------------------------------------------ petits outils
func _mat(col: Color, metal: float, rough: float, emis := Color.BLACK, e := 0.0) -> StandardMaterial3D:
	if e <= 0.0: return Mat.detail(col, metal, rough, 20.0)      # R5 b : vraie surface (relief, rugosité)
	var m := StandardMaterial3D.new()
	m.albedo_color = col; m.metallic = metal; m.roughness = rough
	if e > 0.0:
		m.emission_enabled = true; m.emission = emis; m.emission_energy_multiplier = e
	return m

func _add(g: Node3D, mesh: Mesh, mat: Material, p: Vector3, r := Vector3.ZERO, nm := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = mat; mi.position = p; mi.rotation = r
	if nm != "": mi.name = nm
	g.add_child(mi)
	return mi

func _b(g: Node3D, sx: float, sy: float, sz: float, mat: Material, p: Vector3, r := Vector3.ZERO, nm := "") -> MeshInstance3D:
	var b := Bloc.box(Vector3(sx, sy, sz))
	return _add(g, b, mat, p, r, nm)

## Cylindre couché le long de z (le canon), ou debout si up.
func _c(g: Node3D, r0: float, r1: float, h: float, mat: Material, p: Vector3, up := false, seg := 16, nm := "") -> MeshInstance3D:
	var c := Bloc.cyl(r1, h, seg, 0.004, r0)
	return _add(g, c, mat, p, Vector3.ZERO if up else Vector3(PI / 2, 0, 0), nm)

func _t(g: Node3D, r0: float, r1: float, mat: Material, p: Vector3, r := Vector3(PI / 2, 0, 0), nm := "") -> MeshInstance3D:
	var t := Bloc.torus(r0, r1, 24, 8)
	return _add(g, t, mat, p, r, nm)

func _anchors(g: Node3D, a: Dictionary) -> void:
	for k in a:
		var o := Node3D.new(); o.name = k; o.position = a[k]; g.add_child(o)

func has_model(id: String) -> bool:
	return G.WEAPONS.has(id) and G.WEAPONS[id].has("craft")

# ------------------------------------------------------------------ vrais modèles (Sketchfab, CC BY, voir CREDITS.md)
# assets/bricole/<id>.glb (fabriqués par tools/sketchfab/bricole.mjs) : en mètres, l'arme vise -z, le haut est +y.
# Ancres en mètres dans le repère du .glb : muzzle = bout du canon (ou la lame, le cristal), rh = main droite (poignée),
# lh = main gauche (devant). eye = centre de l'écran en visée : un petit viseur soudé (mire « ring » : anneau sur une
# patte posée à la hauteur base, déportée sur le côté si eye.x ≠ 0) ou la lunette du modèle (mire « dot ») porte un
# point rouge pile à cet endroit, sur la ligne du tir (sight = eye - 8 mm : update_viewmodel de weapons.gd place la mire
# 8 mm sous le centre). Le modèle est décalé pour que la main droite tombe au même endroit que sur les anciens modèles
# faits en code (RH_AT) : la place de l'arme en main reste la même.
const RH_AT := Vector3(0, -0.03, 0.09)
const SKF := {
	"riveteuse": {"muzzle": Vector3(0, 0.013, -0.205), "eye": Vector3(0, 0.15, 0.11), "mire": "ring", "base": 0.122,
		"rh": Vector3(0, -0.035, 0.1), "lh": Vector3(0, -0.025, -0.08)},
	"lancescie": {"muzzle": Vector3(0, -0.03, -0.25), "eye": Vector3(0, 0.12, 0.15), "mire": "ring", "base": 0.076,
		"rh": Vector3(0, -0.025, 0.235), "lh": Vector3(0, -0.085, -0.03)},
	"impulsion": {"muzzle": Vector3(0, 0.06, -0.3), "eye": Vector3(-0.05, 0.125, 0.12), "mire": "ring", "base": 0.092,
		"rh": Vector3(0, -0.015, 0.075), "lh": Vector3(0, -0.075, -0.075)},
	"acide": {"muzzle": Vector3(0, 0.047, -0.3), "eye": Vector3(0, 0.099, -0.01), "mire": "dot", "dot_z": -0.078,
		"rh": Vector3(0, -0.008, 0.145), "lh": Vector3(0, -0.053, -0.2)},
	"chalumeau": {"muzzle": Vector3(0, 0.066, -0.39), "eye": Vector3(0, 0.115, 0.2), "mire": "ring", "base": 0.074,
		"rh": Vector3(0, 0.015, 0.18), "lh": Vector3(0, 0.03, -0.12)},
	"arbalete": {"muzzle": Vector3(0, 0.04, -0.37), "eye": Vector3(0, 0.137, 0.1), "mire": "ring", "base": 0.109,
		"rh": Vector3(0, -0.035, 0.12), "lh": Vector3(0, -0.06, -0.12)},
	"masse": {"muzzle": Vector3(0, 0.0, -0.33), "sight": Vector3(0, 0.1, 0.2), "front": Vector3(0, 0.1, -0.2),
		"rh": Vector3(0, -0.011, 0.26), "lh": Vector3(0, -0.011, 0.03)},
	"baton": {"muzzle": Vector3(0, 0.0, -0.42), "sight": Vector3(0, 0.12, 0.2), "front": Vector3(0, 0.12, -0.2),
		"rh": Vector3(0.04, -0.015, 0.22), "lh": Vector3(0.025, -0.015, -0.12)},
}

## Viseur bricolé : anneau d'acier sur sa patte (et son équerre s'il est déporté), point rouge au centre.
func _mire(g: Node3D, s: Dictionary, off: Vector3) -> void:
	var e: Vector3 = (s.eye as Vector3) + off
	if s.mire == "ring":
		var t := Bloc.torus(0.0095, 0.0125, 24, 8)
		_addm(g, t, M.iron, e, Vector3(PI / 2, 0, 0))
		var y0: float = (s.base as float) + off.y
		var h: float = e.y - 0.011 - y0
		var pb := Bloc.box(Vector3(0.004, h, 0.007))
		_addm(g, pb, M.iron, Vector3(e.x, y0 + h / 2, e.z))
		if absf(e.x) > 0.015:          # équerre jusqu'à la carcasse
			var w: float = absf(e.x) - 0.01
			var eb := Bloc.box(Vector3(w, 0.004, 0.012))
			_addm(g, eb, M.iron, Vector3(e.x - signf(e.x) * w / 2, y0, e.z))
		_addm(g, _dot_mesh(), M.glow_r, e, Vector3.ZERO, "glow_dot")
	else:
		_addm(g, _dot_mesh(), M.glow_r, Vector3(e.x, e.y, (s.dot_z as float) + off.z), Vector3.ZERO, "glow_dot")

## Comme _add, mais matériau posé sur le maillage (pas en material_override) : en main, weapons.gd lui donne alors le
## champ de vision de l'arme (fov_override), et la mire reste collée au modèle.
func _addm(g: Node3D, mesh: Mesh, mat: Material, p: Vector3, r := Vector3.ZERO, nm := "") -> MeshInstance3D:
	if mesh is PrimitiveMesh:
		mesh.material = mat
	else:                                  # pièce taillée partagée (scripts/bloc.gd) : sa propre copie
		mesh = mesh.duplicate()
		mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.position = p; mi.rotation = r
	if nm != "": mi.name = nm
	g.add_child(mi)
	return mi

func _dot_mesh() -> PrimitiveMesh:
	var d := SphereMesh.new(); d.radius = 0.0011; d.height = 0.0022; d.radial_segments = 8; d.rings = 4
	return d

func _skf_model(id: String) -> Node3D:
	var root := Node3D.new()
	var g := Node3D.new(); g.name = "gun_%s_root" % id
	root.add_child(g)
	var s: Dictionary = SKF[id]
	var off: Vector3 = RH_AT - (s.rh as Vector3)
	var m: Node3D = Cat.inst("bricole/" + id)
	m.position = off
	g.add_child(m)
	# vitres et lueurs (matériaux transparents) : dessinées après une passe de profondeur, sinon elles se mélangent mal
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		for k in mesh.get_surface_count():
			var mat := mesh.surface_get_material(k) as BaseMaterial3D
			if mat and mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	var a := {}
	for k in ["muzzle", "rh", "lh"]: a[k] = (s[k] as Vector3) + off
	if s.has("eye"):
		a.sight = (s.eye as Vector3) + off - Vector3(0, 0.008, 0)
		a.front = (a.sight as Vector3) + Vector3(0, 0, -0.2)
		_mire(g, s, off)
	else:
		a.sight = (s.sight as Vector3) + off; a.front = (s.front as Vector3) + off
	_anchors(g, a)
	return root

# ------------------------------------------------------------------ les 8 modèles faits en code (s'il manque le .glb)
func model(id: String) -> Node3D:
	if SKF.has(id) and Cat.has("bricole/" + id): return _skf_model(id)
	var root := Node3D.new()
	var g := Node3D.new(); g.name = "gun_%s_root" % id; g.scale = Vector3.ONE * 0.72
	root.add_child(g)
	match id:
		"riveteuse":        # cloueuse de chantier : corps jaune, nez d'acier, bande de clous, tuyau d'air
			_b(g, 0.075, 0.13, 0.3, M.yellow, Vector3(0, 0.03, -0.02))
			_b(g, 0.08, 0.05, 0.12, M.dark, Vector3(0, 0.1, 0.06))
			_c(g, 0.03, 0.04, 0.12, M.steel, Vector3(0, -0.01, -0.21))
			_b(g, 0.03, 0.035, 0.26, M.steel, Vector3(0, -0.07, -0.08), Vector3(0.15, 0, 0))   # bande de clous
			for k in 9: _b(g, 0.006, 0.05, 0.004, M.brass, Vector3(0, -0.07, -0.19 + k * 0.026), Vector3(0.15, 0, 0))
			_b(g, 0.04, 0.14, 0.055, M.rubber, Vector3(0, -0.07, 0.12), Vector3(0.3, 0, 0))       # poignée
			_t(g, 0.03, 0.045, M.dark, Vector3(0, -0.13, 0.17), Vector3(0, 0, PI / 2))           # raccord, tuyau
			_c(g, 0.012, 0.012, 0.2, M.dark, Vector3(0, -0.15, 0.27))
			_b(g, 0.012, 0.02, 0.012, M.iron, Vector3(0, 0.135, 0.07)); _b(g, 0.012, 0.02, 0.012, M.iron, Vector3(0, 0.12, -0.15))
			_anchors(g, {"muzzle": Vector3(0, -0.01, -0.28), "sight": Vector3(0, 0.15, 0.07), "front": Vector3(0, 0.135, -0.15),
				"rh": Vector3(0, -0.04, 0.12), "lh": Vector3(0, -0.04, -0.1)})
		"lancescie":        # scie circulaire montée sur un rail : moteur bleu, lame à l'avant sous son carter
			_c(g, 0.06, 0.06, 0.18, M.blue, Vector3(0, 0.04, 0.05))
			for k in 5: _t(g, 0.058, 0.066, M.iron, Vector3(0, 0.04, 0.0 + k * 0.025))
			_b(g, 0.03, 0.03, 0.42, M.steel, Vector3(0, -0.02, -0.12))                          # rail
			var bl := _c(g, 0.12, 0.12, 0.008, M.steel, Vector3(0, 0.03, -0.3), true, 28, "blade")
			bl.rotation = Vector3(0, 0, PI / 2)
			_c(g, 0.13, 0.13, 0.03, M.yellow, Vector3(0.03, 0.06, -0.28), true, 20).rotation = Vector3(0, 0, PI / 2)
			_b(g, 0.04, 0.13, 0.05, M.rubber, Vector3(0, -0.08, 0.13), Vector3(0.3, 0, 0))
			_b(g, 0.03, 0.12, 0.03, M.rubber, Vector3(0, -0.06, -0.08))
			_b(g, 0.012, 0.03, 0.012, M.iron, Vector3(0, 0.13, 0.07)); _b(g, 0.012, 0.03, 0.012, M.iron, Vector3(0, 0.12, -0.16))
			_anchors(g, {"muzzle": Vector3(0, 0.03, -0.32), "sight": Vector3(0, 0.15, 0.07), "front": Vector3(0, 0.135, -0.16),
				"rh": Vector3(0, -0.05, 0.13), "lh": Vector3(0, -0.04, -0.08)})
		"impulsion":        # canon à impulsion : bobines de cuivre sur un tube, condensateurs, cœur bleu, pavillon
			_c(g, 0.045, 0.045, 0.5, M.iron, Vector3(0, 0.03, -0.12))
			for k in 6: _t(g, 0.05, 0.068, M.copper, Vector3(0, 0.03, -0.3 + k * 0.06))
			_c(g, 0.1, 0.055, 0.12, M.iron, Vector3(0, 0.03, -0.42))
			_c(g, 0.092, 0.05, 0.11, M.dark, Vector3(0, 0.03, -0.425))
			_c(g, 0.04, 0.04, 0.004, M.glow_b, Vector3(0, 0.03, -0.37), false, 16, "glow_core")
			for s in [-1, 1]: _c(g, 0.03, 0.03, 0.16, M.dark, Vector3(s * 0.07, 0.0, 0.02))
			for s in [-1, 1]: _c(g, 0.031, 0.031, 0.04, M.yellow, Vector3(s * 0.07, 0.0, 0.02))
			_b(g, 0.04, 0.13, 0.05, M.wood, Vector3(0, -0.07, 0.1), Vector3(0.3, 0, 0))
			_b(g, 0.04, 0.07, 0.16, M.wood, Vector3(0, 0.0, 0.24))
			_b(g, 0.012, 0.13, 0.012, M.iron, Vector3(0, 0.12, 0.05)); _b(g, 0.012, 0.03, 0.012, M.iron, Vector3(0, 0.17, -0.38))
			_anchors(g, {"muzzle": Vector3(0, 0.03, -0.48), "sight": Vector3(0, 0.19, 0.05), "front": Vector3(0, 0.18, -0.38),
				"rh": Vector3(0, -0.05, 0.1), "lh": Vector3(0, -0.04, -0.12)})
		"acide":            # pistolet à acide : réservoir de verre vert sur le dessus, pompe, buse de laiton
			_b(g, 0.04, 0.06, 0.2, M.dark, Vector3(0, 0.02, -0.03))
			_c(g, 0.04, 0.04, 0.13, M.acid, Vector3(0, 0.09, -0.03), false, 16, "glow_tank")
			for z in [-0.1, 0.04]: _c(g, 0.044, 0.044, 0.012, M.brass, Vector3(0, 0.09, z))
			_c(g, 0.012, 0.022, 0.1, M.brass, Vector3(0, 0.02, -0.17))
			_c(g, 0.018, 0.018, 0.06, M.red, Vector3(0, -0.02, -0.08))
			_b(g, 0.035, 0.11, 0.045, M.rubber, Vector3(0, -0.06, 0.04), Vector3(0.25, 0, 0))
			_b(g, 0.012, 0.02, 0.012, M.iron, Vector3(0, 0.14, 0.02)); _b(g, 0.012, 0.02, 0.012, M.iron, Vector3(0, 0.14, -0.08))
			_anchors(g, {"muzzle": Vector3(0, 0.02, -0.23), "sight": Vector3(0, 0.155, 0.02), "front": Vector3(0, 0.155, -0.08),
				"rh": Vector3(0, -0.04, 0.04), "lh": Vector3(0, -0.05, 0.02)})
		"chalumeau":        # lance de chalumeau : bouteille rouge dessous, longue canne, buse, allumeur
			_c(g, 0.045, 0.045, 0.26, M.red, Vector3(0, -0.08, 0.02))
			_c(g, 0.045, 0.02, 0.04, M.red, Vector3(0, -0.08, -0.13))
			_c(g, 0.012, 0.012, 0.42, M.steel, Vector3(0, 0.03, -0.18))
			_c(g, 0.022, 0.016, 0.08, M.brass, Vector3(0, 0.03, -0.42))
			_b(g, 0.05, 0.06, 0.12, M.dark, Vector3(0, 0.03, 0.05))
			_c(g, 0.02, 0.02, 0.03, M.orange, Vector3(0.035, 0.05, 0.02), true)
			_b(g, 0.035, 0.12, 0.045, M.rubber, Vector3(0, -0.04, 0.12), Vector3(0.3, 0, 0))
			_c(g, 0.006, 0.006, 0.3, M.dark, Vector3(0.04, -0.03, -0.08))
			_c(g, 0.01, 0.0, 0.004, M.glow_b, Vector3(0, 0.03, -0.465), false, 10, "glow_pilot")
			_anchors(g, {"muzzle": Vector3(0, 0.03, -0.47), "sight": Vector3(0, 0.1, 0.05), "front": Vector3(0, 0.06, -0.4),
				"rh": Vector3(0, -0.03, 0.12), "lh": Vector3(0, -0.02, -0.12)})
		"arbalete":         # arbalète : crosse de bois, rail, bras d'acier, corde, carreau et sa charge rouge
			_b(g, 0.04, 0.05, 0.5, M.wood, Vector3(0, 0.0, -0.05))
			_b(g, 0.045, 0.09, 0.16, M.wood, Vector3(0, -0.02, 0.24))
			_b(g, 0.035, 0.11, 0.045, M.wood, Vector3(0, -0.07, 0.1), Vector3(0.3, 0, 0))
			for s in [-1, 1]: _b(g, 0.28, 0.018, 0.03, M.steel, Vector3(s * 0.14, 0.02, -0.3 - 0.02), Vector3(0, s * 0.35, 0))
			_b(g, 0.05, 0.05, 0.05, M.iron, Vector3(0, 0.02, -0.3))
			for s in [-1, 1]:
				var st := _c(g, 0.002, 0.002, 0.32, M.dark, Vector3(s * 0.12, 0.035, -0.12))
				st.rotation = Vector3(PI / 2, s * 0.85, 0)
			_c(g, 0.006, 0.006, 0.38, M.alloy, Vector3(0, 0.04, -0.2), false, 8, "bolt")
			_b(g, 0.025, 0.025, 0.05, M.red, Vector3(0, 0.04, -0.38), Vector3.ZERO, "charge")
			_b(g, 0.012, 0.035, 0.012, M.iron, Vector3(0, 0.07, 0.05)); _b(g, 0.012, 0.03, 0.012, M.iron, Vector3(0, 0.065, -0.25))
			_anchors(g, {"muzzle": Vector3(0, 0.04, -0.42), "sight": Vector3(0, 0.09, 0.05), "front": Vector3(0, 0.083, -0.25),
				"rh": Vector3(0, -0.05, 0.1), "lh": Vector3(0, -0.03, -0.18)})
		"masse":            # masse électrique : manche gainé, tête de clé lourde, bobine de cuivre, cellule bleue
			_c(g, 0.018, 0.018, 0.62, M.steel, Vector3(0, 0.0, -0.12))
			for z in [0.08, 0.13, 0.18]: _c(g, 0.022, 0.022, 0.04, M.tape, Vector3(0, 0.0, z))
			_b(g, 0.09, 0.14, 0.12, M.iron, Vector3(0, 0.0, -0.45))
			_t(g, 0.045, 0.07, M.steel, Vector3(0, 0.09, -0.45), Vector3(0, 0, PI / 2))
			for k in 5: _t(g, 0.04, 0.05, M.copper, Vector3(0, 0.0, -0.36 - k * 0.018))
			_c(g, 0.025, 0.025, 0.08, M.blue, Vector3(0.06, -0.03, -0.3))
			_c(g, 0.01, 0.01, 0.004, M.glow_b, Vector3(0.06, -0.03, -0.343), false, 10, "glow_cell")
			_anchors(g, {"muzzle": Vector3(0, 0.0, -0.5), "sight": Vector3(0, 0.1, 0.05), "front": Vector3(0, 0.1, -0.3),
				"rh": Vector3(0, -0.02, 0.13), "lh": Vector3(0, -0.02, -0.08)})
		"baton":            # Bâton Électrique : hampe d'alliage, anneau arc-électrique, cristal qui luit, accumulateur
			_c(g, 0.016, 0.016, 0.9, M.alloy, Vector3(0, 0.0, -0.2), false, 12)
			for z in [0.12, 0.18]: _c(g, 0.021, 0.021, 0.04, M.dark, Vector3(0, 0.0, z))
			_b(g, 0.06, 0.05, 0.1, M.dark, Vector3(0, -0.04, 0.0))
			for k in 3: _b(g, 0.008, 0.012, 0.016, M.glow_b, Vector3(0.031, -0.035, 0.03 - k * 0.025), Vector3.ZERO, "glow_gauge")
			_t(g, 0.075, 0.09, M.copper, Vector3(0, 0.0, -0.58))
			for k in 4:
				var a := k / 4.0 * TAU
				_c(g, 0.01, 0.01, 0.04, M.brass, Vector3(cos(a) * 0.05, sin(a) * 0.05, -0.58), true, 8).rotation = Vector3(0, 0, a + PI / 2)
			_c(g, 0.0, 0.04, 0.12, M.glow_b, Vector3(0, 0.0, -0.71), false, 6, "glow_crystal").rotation = Vector3(-PI / 2, 0, 0)
			_c(g, 0.04, 0.0, 0.05, M.glow_b, Vector3(0, 0.0, -0.625), false, 6, "glow_crystal2").rotation = Vector3(-PI / 2, 0, 0)
			_anchors(g, {"muzzle": Vector3(0, 0.0, -0.78), "sight": Vector3(0, 0.1, 0.05), "front": Vector3(0, 0.1, -0.4),
				"rh": Vector3(0, -0.02, 0.15), "lh": Vector3(0, -0.02, -0.15)})
	return root

# ------------------------------------------------------------------ visée
## Visée : le centre de l'écran (d), le point qu'il touche (tp, zombie z) et le vrai bout du canon (mz).
func _aim() -> Dictionary:
	var o: Vector3 = G.camera.global_position
	var ab: Dictionary = G.weapons.aim_basis()
	var mz: Vector3 = G.weapons.muzzle_world()
	var h: Dictionary = G.weapons.aim_hit(o, ab.d, 80.0)
	return {"o": o, "d": ab.d, "rgt": ab.rgt, "up": ab.up, "mz": mz, "t": h.t, "z": h.z, "tp": o + (ab.d as Vector3) * float(h.t)}

## Vitesse de départ d'un projectile (vitesse s, gravité gr) lancé du bout du canon pour qu'il arrive pile sur le
## point visé (tir tendu ; trop loin : en cloche, au moins à 45°, dans la direction visée).
func _launch(a: Dictionary, s: float, gr: float) -> Vector3:
	var dv: Vector3 = (a.tp as Vector3) - (a.mz as Vector3)
	if dv.length() < 0.3: return (a.d as Vector3) * s
	var x := Vector2(dv.x, dv.z).length()
	if x < 0.05: return dv.normalized() * s
	var hd := Vector2(dv.x, dv.z) / x
	var s2 := s * s
	var disc := s2 * s2 - gr * (gr * x * x + 2.0 * dv.y * s2)
	var ang: float
	if disc >= 0.0:
		ang = atan((s2 - sqrt(disc)) / (gr * x))
	else:
		ang = maxf(PI / 4.0, asin(clampf((a.d as Vector3).y, -1.0, 1.0)))
	return Vector3(hd.x * cos(ang), sin(ang), hd.y * cos(ang)) * s

func _feedback(w: Dictionary, id: String, mz: Vector3, col: Color, light: float, kick := 0.7) -> void:
	P.recoil += w.rec
	G.weapons.kick = minf(1.0, G.weapons.kick + kick); G.weapons.kick_r = randf_range(-1, 1)
	var ml: OmniLight3D = G.weapons.muzzle_light
	ml.global_position = mz; ml.light_color = col; ml.light_energy = light
	Sfx.shot(id)
	P.rumble(0.5, 0.4, 0.1)

## Dégâts qui durent : pas de G.hit (pas de Ƶ par coup), mais le zombie meurt pour de vrai (élimination comptée).
func _dot(zb, dmg: float, how: String) -> void:
	if zb.dead: return
	zb.hp -= dmg
	if zb.hp <= 0.0:
		zb.hp = 0.5
		G.weapons.damage_zombie(zb, 1.0, false, how, Vector3(zb.x, 1.0, zb.z))

# ------------------------------------------------------------------ tir (appelé par weapons.fire)
func fire(w: Dictionary, g: Dictionary) -> void:
	var a := _aim()
	match String(w.craft):
		"scie":
			var m := Node3D.new()
			var bl := _c(m, 0.16, 0.16, 0.012, M.steel, Vector3.ZERO, true, 24)
			for k in 12:
				var an := k / 12.0 * TAU
				_b(m, 0.04, 0.012, 0.03, M.steel, Vector3(cos(an) * 0.165, 0, sin(an) * 0.165), Vector3(0, -an, 0))
			bl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			G.main.add_child(m)
			m.global_position = a.mz
			shots.append({"kind": "scie", "p": a.mz, "v": _launch(a, 24.0, 1.0), "t": 0.0, "m": m, "w": w, "hit": {}, "bounce": 0})
			_feedback(w, g.id, a.mz, Color(1, 0.8, 0.5), 3.0)
		"impulsion":
			_pulse(w, a)
			_feedback(w, g.id, a.mz, Color("#7fe8ff"), 9.0, 1.0)
			P.vx -= a.d.x * 3.0; P.vz -= a.d.z * 3.0; P.shake = maxf(P.shake, 0.2)
		"acide":
			var m2 := MeshInstance3D.new()
			var sp := SphereMesh.new(); sp.radius = 0.09; sp.height = 0.18; sp.radial_segments = 12; sp.rings = 6
			m2.mesh = sp; m2.material_override = M.acid; m2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			G.main.add_child(m2)
			m2.global_position = a.mz
			shots.append({"kind": "acide", "p": a.mz, "v": _launch(a, 18.0, 9.8), "t": 0.0, "m": m2, "w": w})
			_feedback(w, g.id, a.mz, Color("#7dff3a"), 3.0, 0.4)
		"flamme":
			_flame(w, a)
			var ml: OmniLight3D = G.weapons.muzzle_light
			ml.global_position = a.mz + a.d * 1.5; ml.light_color = Color(1.0, 0.55, 0.2); ml.light_energy = 7.0
			P.recoil += w.rec
			if randf() < 0.5: Sfx.shot(g.id)
		"carreau":
			var m3 := Node3D.new()
			_c(m3, 0.012, 0.012, 0.55, M.alloy, Vector3.ZERO, false, 8)
			_b(m3, 0.04, 0.04, 0.08, M.red, Vector3(0, 0, -0.22))
			_b(m3, 0.012, 0.012, 0.012, M.glow_r, Vector3(0, 0.025, -0.22))
			G.main.add_child(m3)
			m3.global_position = a.mz
			shots.append({"kind": "carreau", "p": a.mz, "v": _launch(a, 55.0, 2.0), "t": 0.0, "m": m3, "w": w, "stuck": null, "fuse": -1.0})
			_feedback(w, g.id, a.mz, Color(1, 0.8, 0.5), 0.0, 0.8)
		"masse":
			if swing_t > 0.0: return
			swing_t = 0.55; swing_hit = false
			Sfx.shot(g.id)
			P.rumble(0.4, 0.3, 0.1)
		"eclair":
			_lightning(w, a)
			_feedback(w, g.id, a.mz, Color("#9fe8ff"), 10.0, 0.5)
			P.shake = maxf(P.shake, 0.08)

func _pulse(w: Dictionary, a: Dictionary) -> void:
	var o: Vector3 = a.o
	var fx := -sin(P.yaw)
	var fz := -cos(P.yaw)
	for zb in G.zombies:
		if zb.dead: continue
		var dx: float = zb.x - o.x
		var dz: float = zb.z - o.z
		var d := sqrt(dx * dx + dz * dz)
		if d > w.blast or d < 1e-3: continue
		if (dx * fx + dz * fz) / d < (0.25 if d < 2.2 else w.cone): continue
		if not Grid.line_of_sight(Vector3(o.x, 1.2, o.z), Vector3(zb.x, 1.2, zb.z)): continue
		var k: float = 1.0 - d / w.blast
		G.weapons.damage_zombie(zb, w.dmg * (0.35 + 0.65 * k) * (0.5 if zb.boss else 1.0), false, "pulse", Vector3(zb.x, 1.2, zb.z))
		if zb.dead:
			zb.fling(dx / d * (6 + 10 * k), 2.5 + 4 * k, dz / d * (6 + 10 * k))
		elif not zb.boss:
			var c := Grid.collide(Vector2(zb.x + dx / d * 2.2 * k, zb.z + dz / d * 2.2 * k), 0.3)
			zb.x = c.x; zb.z = c.y
	G.fx.wind_blast(o + (a.d as Vector3) * 0.9, a.d, P.yaw)
	for i in 6:
		var e: Vector3 = o + (a.d as Vector3) * randf_range(3, 8) + Vector3(randf_range(-1.5, 1.5), randf_range(-0.6, 0.8), randf_range(-1.5, 1.5))
		G.fx.zap(a.mz, e)

func _flame(w: Dictionary, a: Dictionary) -> void:
	var o: Vector3 = a.o
	var d: Vector3 = a.d
	# les flammes partent du bout du canon vers le point visé
	var fd: Vector3 = ((a.tp as Vector3) - (a.mz as Vector3)).normalized() if float(a.t) > 1.5 else d
	# le jet : des bouffées de feu qui grossissent (portée ~5 m), quelques étincelles, la lueur orange autour
	for i in 10:
		var sv: Vector3 = (fd + (a.rgt as Vector3) * randf_range(-0.07, 0.07) + (a.up as Vector3) * randf_range(-0.05, 0.08)).normalized() * randf_range(8.0, 12.5)
		# réparties le long des premiers centimètres (le jet reste continu même si l'image prend du retard)
		G.fx.flame(a.mz + fd * randf_range(0.05, 1.2), sv, randf_range(0.4, 0.6), randf_range(0.16, 0.24), randf_range(0.9, 1.3))
	for i in 3:
		var sv: Vector3 = (fd + (a.rgt as Vector3) * randf_range(-0.18, 0.18) + (a.up as Vector3) * randf_range(-0.12, 0.18)).normalized() * randf_range(7.0, 11.0)
		G.fx.spark(a.mz + fd * 0.1, sv, randf_range(0.35, 0.55), randf_range(0.03, 0.06),
			Color(1.0, 0.85, 0.4, 1), Color(0.9, 0.2, 0.05, 0.6), -1.5)
	G.fx.flame_glow(a.mz + fd * 1.6, a.mz, fd)
	if randf() < 0.4:
		G.fx.smoke(a.mz + d * 4.0, d * 2.0 + Vector3(0, 1.2, 0), randf_range(0.8, 1.4), 0.3, 1.2, Color(0.15, 0.13, 0.12, 0.35))
	var fx := d.x
	var fz := d.z
	var fl := sqrt(fx * fx + fz * fz)
	if fl < 1e-3: return
	fx /= fl; fz /= fl
	for zb in G.zombies:
		if zb.dead or not zb.active: continue
		var dx: float = zb.x - o.x
		var dz: float = zb.z - o.z
		var dd := sqrt(dx * dx + dz * dz)
		if dd > w.range + zb.body_r or dd < 1e-3: continue
		if (dx * fx + dz * fz) / dd < (0.3 if dd < 1.6 else 0.82): continue
		if not Grid.line_of_sight(Vector3(o.x, 1.2, o.z), Vector3(zb.x, 1.2, zb.z)): continue
		_dot(zb, w.dmg * (0.5 if zb.boss else 1.0), "fire")
		burns[zb] = 3.0

func _lightning(w: Dictionary, a: Dictionary) -> void:
	var o: Vector3 = a.o
	var d: Vector3 = a.d
	var best = null
	var bs := 0.0
	# le zombie sous le réticule d'abord ; sinon le plus près de la visée (cône d'environ 15°)
	if a.z != null and a.z is Zombie and not a.z.dead and float(a.t) <= w.range: best = a.z; bs = 99.0
	for zb in G.zombies:
		if bs >= 99.0: break
		if zb.dead or not zb.active: continue
		var c := Vector3(zb.x, minf(1.3 * zb.scale_k, zb.H * 0.6), zb.z)
		var v := c - o
		var dist := v.length()
		if dist > w.range or dist < 0.3: continue
		var cosv := v.dot(d) / dist
		if cosv < 0.965: continue                    # environ 15° autour de la visée
		if not Grid.line_of_sight(o, c): continue
		var sc: float = cosv * 2.0 - dist / w.range
		if best == null or sc > bs: best = zb; bs = sc
	if best == null:
		var end := o + d * minf(Grid.ray_t(o, d, 14.0), 14.0)
		G.fx.zap(a.mz, end)
		return
	var chain := [best]
	var cur = best
	while chain.size() < 5:
		var nx = null
		var nd := 7.0
		for zb in G.zombies:
			if zb.dead or not zb.active or zb in chain: continue
			var dd := Vector2(zb.x - cur.x, zb.z - cur.z).length()
			if dd < nd: nd = dd; nx = zb
		if nx == null: break
		chain.append(nx); cur = nx
	var prev: Vector3 = a.mz
	for i in chain.size():
		var zb = chain[i]
		var p := Vector3(zb.x, minf(1.3 * zb.scale_k, zb.H * 0.6), zb.z)
		G.fx.zap(prev, p)
		var dm: float = w.dmg * pow(0.85, i) * (w.boss_k if zb.boss else 1.0)
		if zb.boss and zb.stun_imm <= 0.0:
			# étourdi, puis il y résiste quelques secondes (sinon le Bâton le tiendrait sans fin)
			zb.stun = maxf(zb.stun, 0.9 if zb.rage else 1.4)
			zb.stun_imm = 3.5
		G.weapons.damage_zombie(zb, dm, false, "zap", p)
		prev = p
	Sfx.play3d("zap_charge", prev, -4.0)

# ------------------------------------------------------------------ chaque image
func tick(dt: float) -> void:
	# bâton : les charges reviennent seules (toutes les armes portées, même rangées)
	for gg in P.guns:
		var w0: Dictionary = G.WEAPONS[gg.id]
		if not w0.has("energy"): continue
		if gg.mag >= w0.mag: regen.erase(gg); continue
		regen[gg] = regen.get(gg, w0.energy) - dt
		if regen[gg] <= 0.0:
			gg.mag += 1; regen[gg] = w0.energy
	# masse : le coup porte au milieu du geste
	if swing_t > 0.0:
		swing_t -= dt
		if not swing_hit and swing_t < 0.33:
			swing_hit = true
			_smash(G.WEAPONS[P.gun().id])
	_move_shots(dt)
	# flaques d'acide
	for i in range(pools.size() - 1, -1, -1):
		var pl: Dictionary = pools[i]
		pl.t -= dt
		pl.tick -= dt
		var k: float = clampf(pl.t / 1.0, 0.0, 1.0)
		pl.m.scale = Vector3(1, 1, 1) * (0.6 + 0.4 * k)
		if pl.tick <= 0.0:
			pl.tick = 0.25
			for zb in G.zombies:
				if zb.dead: continue
				if Vector2(zb.x - pl.p.x, zb.z - pl.p.z).length() < 1.8 + zb.body_r * 0.5:
					_dot(zb, 30.0 * (0.5 if zb.boss else 1.0), "acid")
			if randf() < 0.6:
				G.fx.smoke(pl.p + Vector3(randf_range(-1, 1), 0.05, randf_range(-1, 1)), Vector3(0, 0.6, 0), 0.8, 0.15, 0.5, Color(0.5, 0.9, 0.3, 0.25))
		if pl.t <= 0.0:
			pl.m.queue_free(); pools.remove_at(i)
	# brûlures
	burn_tick -= dt
	if burn_tick <= 0.0:
		burn_tick = 0.25
		for zb in burns.keys():
			if not is_instance_valid(zb) or zb.dead:
				burns.erase(zb); continue
			burns[zb] -= 0.25
			_dot(zb, 10.0, "fire")
			for j in 3:
				G.fx.spark(Vector3(zb.x + randf_range(-0.25, 0.25), randf_range(0.4, 1.5) * zb.scale_k, zb.z + randf_range(-0.25, 0.25)),
					Vector3(0, randf_range(1.0, 2.5), 0), randf_range(0.3, 0.5), randf_range(0.08, 0.14), Color(1.0, 0.7, 0.25, 1), Color(0.8, 0.15, 0.05, 0.5), -2.0)
			if burns.get(zb, 0.0) <= 0.0: burns.erase(zb)
	for i in range(boom_lights.size() - 1, -1, -1):
		var L: OmniLight3D = boom_lights[i]
		L.light_energy -= dt * 60.0
		if L.light_energy <= 0.0:
			L.queue_free(); boom_lights.remove_at(i)

func _move_shots(dt: float) -> void:
	for i in range(shots.size() - 1, -1, -1):
		var s: Dictionary = shots[i]
		s.t += dt
		var done := false
		match s.kind:
			"scie": done = _saw(s, dt)
			"acide": done = _glob(s, dt)
			"carreau": done = _bolt(s, dt)
		if done:
			if is_instance_valid(s.m): s.m.queue_free()
			shots.remove_at(i)

func _saw(s: Dictionary, dt: float) -> bool:
	var v: Vector3 = s.v
	var p: Vector3 = s.p
	var np := p + v * dt
	# murs : rebond (on regarde quel côté de la case est plein)
	if _blocked(np.x, np.z):
		var bx := _blocked(np.x, p.z)
		var bz := _blocked(p.x, np.z)
		if bx or not bz: v.x = -v.x
		if bz or not bx: v.z = -v.z
		s.bounce += 1
		Sfx.play3d("saw_hit", p, -6.0)
		for k in 6: G.fx.spark(p, Vector3(randf_range(-3, 3), randf_range(0, 3), randf_range(-3, 3)), 0.3, 0.03, Color(1, 0.9, 0.6), Color(1, 0.5, 0.2), 6.0)
		np = p + v * dt
	if np.y < 0.15: np.y = 0.15; v.y = absf(v.y) * 0.6
	v.y -= 1.0 * dt
	s.v = v; s.p = np
	s.m.global_position = np
	s.m.rotation.y += dt * 40.0
	for zb in G.zombies:
		if zb.dead or not zb.active: continue
		if Vector2(zb.x - np.x, zb.z - np.z).length() > zb.body_r + 0.2 or np.y > zb.H: continue
		if s.hit.get(zb, -9.0) > s.t - 0.35: continue
		s.hit[zb] = s.t
		G.weapons.damage_zombie(zb, s.w.dmg * (0.6 if zb.boss else 1.0), false, "saw", np)
		Sfx.play3d("saw_hit", np, -4.0)
	return s.t > 3.0 or s.bounce > 4

func _blocked(x: float, z: float) -> bool:
	return not Grid.walkable(Grid.cell_at(x, z))

func _glob(s: Dictionary, dt: float) -> bool:
	var v: Vector3 = s.v
	var p: Vector3 = s.p
	v.y -= 9.8 * dt
	var np := p + v * dt
	var dl := (np - p).length()
	var hit := false
	if dl > 1e-4:
		var t := Grid.ray_t(p, (np - p) / dl, dl)
		if t < dl: np = p + (np - p) / dl * maxf(0.0, t - 0.05); hit = true
	if np.y <= 0.05: np.y = 0.05; hit = true
	for zb in G.zombies:
		if zb.dead or not zb.active: continue
		if Vector2(zb.x - np.x, zb.z - np.z).length() < zb.body_r + 0.15 and np.y < zb.H * 1.1: hit = true
	s.v = v; s.p = np
	s.m.global_position = np
	if hit:
		_splash_acid(np, s.w)
		return true
	return s.t > 4.0

func _splash_acid(p: Vector3, w: Dictionary) -> void:
	Sfx.play3d("acid", p, -2.0)
	for zb in G.zombies:
		if zb.dead: continue
		var d := Vector2(zb.x - p.x, zb.z - p.z).length()
		if d < 2.2 + zb.body_r * 0.5:
			G.weapons.damage_zombie(zb, w.dmg * (1.0 - clampf(d / 2.2, 0, 1) * 0.5) * (0.5 if zb.boss else 1.0), false, "acid", Vector3(zb.x, 1.0, zb.z))
	for k in 14:
		G.fx.spark(p, Vector3(randf_range(-3, 3), randf_range(1, 4), randf_range(-3, 3)), randf_range(0.3, 0.6), 0.05, Color(0.6, 1, 0.3, 1), Color(0.2, 0.7, 0.1, 0.6), 9.0)
	# flaque au sol (sous le point d'impact)
	var gp := Vector3(p.x, 0.02, p.z)
	var m := MeshInstance3D.new()
	var c := Bloc.cyl(1.8, 0.01, 24, 0.004, 1.8)
	m.mesh = c; m.material_override = M.pool; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	G.main.add_child(m)
	m.global_position = gp
	pools.append({"p": gp, "t": 6.0, "m": m, "tick": 0.0})
	if pools.size() > 6:
		pools[0].m.queue_free(); pools.remove_at(0)

func _bolt(s: Dictionary, dt: float) -> bool:
	if s.fuse >= 0.0:
		s.fuse -= dt
		if s.stuck != null and is_instance_valid(s.stuck) and not s.stuck.dead:
			s.p = Vector3(s.stuck.x, s.p.y, s.stuck.z) + s.off
			s.m.global_position = s.p
		if s.fuse < 0.0:
			_explode(s.p, s.w)
			return true
		return false
	var v: Vector3 = s.v
	var p: Vector3 = s.p
	v.y -= 2.0 * dt
	var np := p + v * dt
	var dl := (np - p).length()
	var dir := (np - p) / maxf(dl, 1e-6)
	# zombie touché sur le trajet
	var best = null
	var bt := dl
	var head := false
	for zb in G.zombies:
		if zb.dead: continue
		var h = zb.ray_hit(p, dir)
		if h != null and h.t < bt: bt = h.t; best = zb; head = h.head
	var wt := Grid.ray_t(p, dir, dl)
	s.m.look_at_from_position(p, p + dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT)
	if best != null and bt <= wt:
		var hp := p + dir * bt
		G.weapons.damage_zombie(best, s.w.dmg * (s.w.head if head else 1.0), head, "bolt", hp)
		s.stuck = best; s.off = hp - Vector3(best.x, hp.y, best.z); s.p = hp; s.fuse = 1.1
		s.m.global_position = hp
		return false
	if wt < dl or np.y <= 0.02:
		s.p = p + dir * minf(wt, dl); s.p.y = maxf(s.p.y, 0.05); s.fuse = 1.1
		s.m.global_position = s.p
		Sfx.play3d("saw_hit", s.p, -8.0)
		return false
	s.v = v; s.p = np
	s.m.global_position = np
	return s.t > 4.0

func _explode(p: Vector3, w: Dictionary) -> void:
	Sfx.play3d("boom", p, 6.0)
	var R: float = w.splash
	for zb in G.zombies:
		if zb.dead: continue
		var dx: float = zb.x - p.x
		var dz: float = zb.z - p.z
		var d := sqrt(dx * dx + dz * dz)
		if d > R + zb.body_r * 0.5: continue
		var k := clampf(1.0 - d / R, 0.0, 1.0)
		G.weapons.damage_zombie(zb, w.sdmg * (0.4 + 0.6 * k) * (0.6 if zb.boss else 1.0), false, "boom", Vector3(zb.x, 1.0, zb.z))
		if zb.dead and d > 1e-3: zb.fling(dx / d * (5 + 8 * k), 3 + 4 * k, dz / d * (5 + 8 * k))
	for k in 40:
		G.fx.spark(p, Vector3(randf_range(-7, 7), randf_range(1, 9), randf_range(-7, 7)), randf_range(0.3, 0.8), randf_range(0.05, 0.12), Color(1, 0.85, 0.4, 1), Color(1, 0.3, 0.05, 1), 9.0)
	for k in 10:
		G.fx.smoke(p + Vector3(randf_range(-0.6, 0.6), randf_range(0, 0.8), randf_range(-0.6, 0.6)), Vector3(randf_range(-1, 1), randf_range(1, 2.5), randf_range(-1, 1)), randf_range(1.5, 2.8), 0.5, 2.2, Color(0.2, 0.18, 0.16, 0.6))
	G.fx.dust(Vector3(p.x, 0.1, p.z), 10)
	var L := OmniLight3D.new()
	L.light_color = Color(1.0, 0.6, 0.25); L.light_energy = 14.0; L.omni_range = 9.0; L.shadow_enabled = false
	G.main.add_child(L); L.global_position = p + Vector3(0, 0.6, 0)
	boom_lights.append(L)
	var pd := Vector2(P.x - p.x, P.z - p.z).length()
	if pd < 12.0:
		P.shake = maxf(P.shake, 0.5 * (1.0 - pd / 12.0))
		P.rumble(0.8, 0.8, 0.3)

func _smash(w: Dictionary) -> void:
	var fwd := Vector3(-sin(P.yaw), 0, -cos(P.yaw))
	var best = null
	var bd: float = w.range
	for zb in G.zombies:
		if not zb.active: continue
		var dx: float = zb.x - P.x
		var dz: float = zb.z - P.z
		var d: float = sqrt(dx * dx + dz * dz) - zb.body_r * 0.5
		if d < bd and (dx * fwd.x + dz * fwd.z) / maxf(d, 0.1) > 0.5: bd = d; best = zb
	if best == null: return
	var hp := Vector3(best.x, 1.2 * best.scale_k, best.z)
	G.weapons.damage_zombie(best, w.dmg * (2.0 if best.boss else 1.0), false, "smash", hp)
	if best.boss: best.stun = maxf(best.stun, 0.5)
	P.shake = maxf(P.shake, 0.18)
	P.rumble(0.9, 0.5, 0.15)
	Sfx.play3d("zap_charge", hp, -4.0)
	# l'arc saute à 3 voisins
	var n := 0
	for zb in G.zombies:
		if n >= 3: break
		if zb == best or zb.dead or not zb.active: continue
		if Vector2(zb.x - best.x, zb.z - best.z).length() > 5.0: continue
		var p2 := Vector3(zb.x, 1.2 * zb.scale_k, zb.z)
		G.fx.zap(hp, p2)
		G.weapons.damage_zombie(zb, 220.0, false, "zap", p2)
		n += 1
	G.fx.zap(hp + Vector3(0, 0.3, 0), hp + Vector3(randf_range(-0.6, 0.6), -1.0, randf_range(-0.6, 0.6)))
