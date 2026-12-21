extends Node3D
## Étape 14 bis e : sous la ville. Les égouts (regard d'arrivée, collecteur voûté en brique avec sa cunette, galeries,
## chambre des vannes où monte la brume verte de la Brèche) et la station de métro Bellevigne (ligne 4, inventée) :
## deux quais carrelés sous une voûte, une rame arrêtée qu'on traverse par ses portes arrachées, des sorties murées
## et l'escalier qui remonte dans la rue, derrière le barrage de l'armée.
## On descend par la plaque d'égout de la rue des Tilleuls (x -6, z 84) ; on ressort par la bouche de métro
## (x 37, z 126) ou on remonte l'échelle. Les deux lieux sont dans la roche libre de la grille (x -76 à -12, z -70 à 10),
## au niveau 0 comme le reste du jeu : on y passe par un fondu au noir.
## La grille et le dessin viennent de la même description (ROOMS, SUBS) ; le dessin n'est montré que dessous.

const WALL := 99.0
const LOW := 0.35                 # cunette, bassin, voies : on ne peut pas y marcher, les balles passent au-dessus
const RAIL := -1.19               # haut des rails (le plancher de la rame est au niveau des quais)
const BALLAST := -1.45
const SOUS := ["egouts", "metro"]

## kind : flat (plafond plat à h), vault (voûte : naissance spring, clé top, dans le sens de la largeur)
## fy : hauteur du sol ; wall, floor, ceil : matières (level.gd SHELL) ; open : côtés du rectangle sans mur (n s w e)
const ROOMS := [
	{"id": "s0", "zone": "egouts", "r": [-20, 0, -14, 6], "kind": "flat", "h": 3.4, "fy": 0.0, "wall": "s_conc", "floor": "s_floor", "ceil": "s_conc"},
	{"id": "c1", "zone": "egouts", "r": [-58, 1, -20, 5], "kind": "vault", "spring": 1.75, "top": 3.1, "fy": 0.0, "wall": "s_brick", "floor": "s_pave"},
	{"id": "g1", "zone": "egouts", "r": [-44, -30, -42, 1], "kind": "vault", "spring": 1.5, "top": 2.4, "fy": 0.0, "wall": "s_brick", "floor": "s_floor"},
	{"id": "g1b", "zone": "egouts", "r": [-52, -16, -44, -14], "kind": "vault", "spring": 1.45, "top": 2.3, "fy": 0.0, "wall": "s_brick", "floor": "s_floor"},
	{"id": "k", "zone": "egouts", "r": [-50, -42, -34, -30], "kind": "flat", "h": 5.5, "fy": 0.0, "wall": "s_conc", "floor": "s_floor", "ceil": "s_conc"},
	{"id": "g2", "zone": "egouts", "r": [-66, -40, -50, -38], "kind": "vault", "spring": 1.5, "top": 2.4, "fy": 0.0, "wall": "s_brick", "floor": "s_floor"},
	{"id": "g3", "zone": "egouts", "r": [-66, -46, -64, -40], "kind": "vault", "spring": 1.5, "top": 2.4, "fy": 0.0, "wall": "s_brick", "floor": "s_floor"},
	{"id": "quai", "zone": "metro", "r": [-70, -58, -24, -46], "kind": "vault", "spring": 3.2, "top": 6.1, "fy": 0.0, "wall": "s_tile", "floor": "s_quai"},
	{"id": "tw", "zone": "metro", "r": [-76, -54, -70, -50], "kind": "vault", "spring": 0.9, "top": 3.6, "fy": BALLAST, "wall": "s_dirty", "floor": "s_gravel", "solid": LOW},
	{"id": "te", "zone": "metro", "r": [-24, -54, -14, -50], "kind": "vault", "spring": 0.9, "top": 3.6, "fy": BALLAST, "wall": "s_dirty", "floor": "s_gravel", "solid": LOW},
	{"id": "x1", "zone": "metro", "r": [-60, -46, -57, -44], "kind": "flat", "h": 2.6, "fy": 0.0, "wall": "s_tile_b", "floor": "s_quai", "ceil": "s_dirty"},
	{"id": "x2", "zone": "metro", "r": [-38, -46, -35, -44], "kind": "flat", "h": 2.6, "fy": 0.0, "wall": "s_tile_b", "floor": "s_quai", "ceil": "s_dirty"},
	{"id": "sortie", "zone": "metro", "r": [-48, -61, -45, -58], "kind": "flat", "h": 3.2, "fy": 0.0, "wall": "s_tile", "floor": "s_quai", "ceil": "s_dirty", "open": ["s"]},
]
## Creux dans le sol : [rect, hauteur du fond, solide, matière du fond, matière des bords]
const SUBS := [
	[[-57, 2, -21, 4], -0.6, LOW, "s_silt", "s_conc"],          # la cunette du collecteur
	[[-47, -39, -37, -33], -1.6, LOW, "s_silt", "s_conc"],      # le bassin de la chambre des vannes
	[[-70, -54, -24, -50], BALLAST, LOW, "s_gravel", "s_dirty"],  # les voies
]
const BRIDGES := [[-31, 2, -29, 4], [-43, -39, -41, -33]]       # passerelle sur la cunette, caillebotis sur le bassin
const CARS := [-55.05, -39.15]     # centres (x) des deux voitures, sur l'axe des voies z = -52
const CAR_Z := -52.0
const CAR_LEN := 15.7
const DOOR_N := 0.0                # porte arrachée côté quai 1 (nord), au milieu de la voiture
const DOOR_S := 4.67               # porte arrachée côté quai 2 (sud)
const EDICULE := [37, 124, 40, 129]   # la bouche de métro dans la rue, derrière le barrage
## Passages : [où, rayon, texte, vers (x, z, yaw), ville ?]
const LINKS := [
	[Vector2(-5.5, 84.5), 1.3, "Descendre dans les égouts", Vector3(-16.5, 4.9, 0.0)],
	[Vector2(-16.5, 5.45), 1.1, "Remonter dans la rue", Vector3(-5.5, 86.0, PI)],
	[Vector2(-46.5, -60.2), 1.3, "Monter vers la rue", Vector3(35.0, 126.5, PI / 2)],
	[Vector2(36.5, 126.5), 1.3, "Descendre dans le métro", Vector3(-46.5, -58.6, PI)],
]
const DENY := [
	[Vector2(-35.6, -41.3), 1.2, "Plaque soudée par l'armée : impossible de sortir par là"],
	[Vector2(-58.5, -44.6), 1.4, "Rideau de fer baissé : sortie Place du Marché fermée"],
]

var L: Node3D
var M := {}
var root: Node3D                  # tout le dessous (caché quand on est dans la ville)
var edicule: Node3D               # la bouche de métro (dans la ville)
var lights: Array = []            # [lumière, énergie, sorte (on, flick, dead), matériau émissif ou null]
var water: Array = []             # matériaux d'eau (le courant fait glisser la texture)
var mist: Array = []              # nappes de brume verte
var amb_e: AudioStreamPlayer
var amb_m: AudioStreamPlayer
var fade: ColorRect
var show_all := false             # captures : le dessous reste dessiné
var under := false
var _t := 0.0
var _drip_t := 3.0
var _cut := {}                    # maillage d'origine de la rame → maillage aux portes arrachées
var _aged := {}


# ------------------------------------------------------------------ 1. données (avant Grid.build)
static func extend_data(D: Dictionary) -> void:
	D.ZONES["egouts"] = {"name": "SOUS LA VILLE · LES ÉGOUTS", "open": false}
	D.ZONES["metro"] = {"name": "STATION BELLEVIGNE · LIGNE 4", "open": false}
	for s in [[-57, 1], [-57, 4], [-51, -15], [-49, -41], [-65, -39]]:
		D.SPAWNS.append({"zone": "egouts", "x": s[0], "z": s[1]})
	for s in [[-59, -45], [-37, -45], [-69, -48], [-25, -56]]:
		D.SPAWNS.append({"zone": "metro", "x": s[0], "z": s[1], "nogrille": true})


# ------------------------------------------------------------------ 2. la grille (après Batiments.stamp)
static func room_at(x: float, z: float) -> Variant:
	for rm in ROOMS:
		var r: Array = rm.r
		if x >= r[0] and x < r[2] and z >= r[1] and z < r[3]: return rm
	return null

static func sub_at(x: float, z: float) -> Variant:
	for s in SUBS:
		var r: Array = s[0]
		if x >= r[0] and x < r[2] and z >= r[1] and z < r[3]: return s
	return null

static func fy_at(x: float, z: float) -> float:
	var s = sub_at(x, z)
	if s != null: return s[1]
	var rm = room_at(x, z)
	return rm.fy if rm != null else 0.0

## Hauteur du plafond au point (x, z) d'une pièce : plat, ou voûte en anse de panier dans le sens de la largeur.
static func ceil_y(rm: Dictionary, x: float, z: float) -> float:
	if rm.kind == "flat": return rm.h
	var r: Array = rm.r
	var w: float = r[2] - r[0]
	var d: float = r[3] - r[1]
	var t: float
	if w < d: t = clampf(minf(x - r[0], r[2] - x) / (w / 2.0), 0.0, 1.0)
	else: t = clampf(minf(z - r[1], r[3] - z) / (d / 2.0), 0.0, 1.0)
	return rm.spring + (rm.top - rm.spring) * sqrt(maxf(0.0, 1.0 - (1.0 - t) * (1.0 - t)))

static func car_span(cx: float) -> Array:
	return [ceili(cx - CAR_LEN / 2.0 + 0.3), floori(cx + CAR_LEN / 2.0 - 0.3)]

static func stamp() -> void:
	for rm in ROOMS:
		var r: Array = rm.r
		for z in range(r[1], r[3]):
			for x in range(r[0], r[2]):
				var c := Grid.cell_at(x + 0.5, z + 0.5)
				if c < 0: continue
				Grid.zone_of[c] = rm.zone
				Grid.solid[c] = rm.get("solid", 0.0)
				Grid.ceil[c] = ceil_y(rm, x + 0.5, z + 0.5)
	for s in SUBS:
		for e in Grid.cells(s[0]):
			Grid.solid[e[0]] = s[2]
	for b in BRIDGES:
		for e in Grid.cells(b):
			Grid.solid[e[0]] = 0.0
	# la sortie : palier praticable, l'escalier ne l'est pas (on monte par un fondu)
	for e in Grid.cells([-48, -61, -45, -60]):
		Grid.solid[e[0]] = WALL
	# la rame : on marche dedans, ses parois arrêtent, ses portes arrachées laissent passer
	for cx in CARS:
		var sp := car_span(cx)
		for x in range(sp[0], sp[1]):
			for z in [-53, -52]:
				var c := Grid.cell_at(x + 0.5, z + 0.5)
				Grid.solid[c] = 0.0
				Grid.ceil[c] = 2.2
			for z in [-54, -51]:
				Grid.solid[Grid.cell_at(x + 0.5, z + 0.5)] = WALL
		for d in [[cx + DOOR_N, -51], [cx + DOOR_S, -54]]:
			for x in range(floori(d[0] - 0.5), floori(d[0] + 0.5) + 1):
				Grid.solid[Grid.cell_at(x + 0.5, d[1] + 0.5)] = 0.0
	# bancs contre les murs des quais
	for b in BENCHES:
		Grid.solid[Grid.cell_at(b.x, b.y)] = maxf(Grid.solid[Grid.cell_at(b.x, b.y)], 0.45)
	# le tourniquet au pied de l'escalier (côté ouest)
	for z in [-60.5, -59.5]:
		Grid.solid[Grid.cell_at(-47.5, z)] = maxf(Grid.solid[Grid.cell_at(-47.5, z)], 1.1)
	# la bouche de métro dans la rue
	for e in Grid.cells(EDICULE):
		Grid.solid[e[0]] = WALL

const BENCHES := [Vector2(-62.0, -46.5), Vector2(-47.0, -46.5), Vector2(-31.0, -46.5), Vector2(-58.0, -57.5), Vector2(-40.0, -57.5), Vector2(-28.0, -57.5)]


# ------------------------------------------------------------------ outils de dessin
class Mb:
	var st := SurfaceTool.new()
	var n := 0
	func _init() -> void:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	## a, b, c, d dans le sens inverse des aiguilles vu de devant ; uv en unités de 2 m (comme level.gd)
	func quad(p: Array, nr: Array, uv: Array, ao := [1.0, 1.0, 1.0, 1.0]) -> void:
		var fn: Vector3 = (p[1] - p[0]).cross(p[2] - p[0])
		if fn.length_squared() < 1e-12: fn = (p[2] - p[0]).cross(p[3] - p[0])
		if fn.dot(nr[0] + nr[2]) < 0.0:
			p = [p[0], p[3], p[2], p[1]]; nr = [nr[0], nr[3], nr[2], nr[1]]; uv = [uv[0], uv[3], uv[2], uv[1]]; ao = [ao[0], ao[3], ao[2], ao[1]]
		for k in 4:
			st.set_normal(nr[k]); st.set_uv(uv[k]); st.set_color(Color(ao[k], ao[k], ao[k])); st.add_vertex(p[k])
		st.add_index(n); st.add_index(n + 2); st.add_index(n + 1)
		st.add_index(n); st.add_index(n + 3); st.add_index(n + 2)
		n += 4
	## Mur vertical de a à b (vus de devant, a à gauche), du bas y0 aux hauts ya (en a) et yb (en b)
	func wall(a: Vector2, b: Vector2, y0a: float, y0b: float, ya: float, yb: float, nrm: Vector3, ao0 := 0.7) -> void:
		var u0 := (a.x + a.y) * 0.5
		var u1 := u0 + a.distance_to(b) * 0.5
		quad([Vector3(a.x, y0a, a.y), Vector3(b.x, y0b, b.y), Vector3(b.x, yb, b.y), Vector3(a.x, ya, a.y)], [nrm, nrm, nrm, nrm],
			[Vector2(u0, -y0a * 0.5), Vector2(u1, -y0b * 0.5), Vector2(u1, -yb * 0.5), Vector2(u0, -ya * 0.5)], [ao0, ao0, 1.0, 1.0])
	func flat(x0: float, z0: float, x1: float, z1: float, y: float, up: bool, ao := 1.0) -> void:
		var nr := Vector3.UP if up else Vector3.DOWN
		var p := [Vector3(x0, y, z1), Vector3(x1, y, z1), Vector3(x1, y, z0), Vector3(x0, y, z0)]
		if not up: p = [Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1)]
		var uv := []
		for q in p: uv.append(Vector2(q.x, q.z) * 0.5)
		quad(p, [nr, nr, nr, nr], uv, [ao, ao, ao, ao])
	func box(c: Vector3, s: Vector3) -> void:
		var h := s * 0.5
		var x0 := c.x - h.x; var x1 := c.x + h.x; var y0 := c.y - h.y; var y1 := c.y + h.y; var z0 := c.z - h.z; var z1 := c.z + h.z
		flat(x0, z0, x1, z1, y1, true)
		flat(x0, z0, x1, z1, y0, false)
		wall(Vector2(x0, z1), Vector2(x1, z1), y0, y0, y1, y1, Vector3.BACK, 1.0)
		wall(Vector2(x1, z0), Vector2(x0, z0), y0, y0, y1, y1, Vector3.FORWARD, 1.0)
		wall(Vector2(x1, z1), Vector2(x1, z0), y0, y0, y1, y1, Vector3.RIGHT, 1.0)
		wall(Vector2(x0, z0), Vector2(x0, z1), y0, y0, y1, y1, Vector3.LEFT, 1.0)
	func mesh(parent: Node3D, mat: Material, shadows := true) -> MeshInstance3D:
		if n == 0: return null
		st.generate_tangents()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
		return mi

var B := {}
## Clé d'un maillage : pièce, tronçon de 12 m sur sa longueur, matière. Des maillages courts : en « PC léger », un objet
## ne reçoit que 8 lumières, un seul maillage pour tout le souterrain en perdait la plupart.
func _key(rm: Dictionary, x: float, z: float, mat: String) -> String:
	var r: Array = rm.r
	var along_x: bool = (r[2] - r[0]) >= (r[3] - r[1])
	var ch := floori(((x - r[0]) if along_x else (z - r[1])) / 12.0)
	return "%s|%d|%s" % [rm.id, ch, mat]

func _b(k: String) -> Mb:
	if not B.has(k): B[k] = Mb.new()
	return B[k]

func _world(m: StandardMaterial3D, k: float) -> StandardMaterial3D:
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * k
	return m

func _plain(col: Color, rough := 0.8, metal := 0.0, e := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col; m.roughness = rough; m.metallic = metal
	if metal == 0.0: m.metallic_specular = 0.2
	if e > 0.0:
		m.emission_enabled = true; m.emission = col; m.emission_energy_multiplier = e
	return m

func _img(path: String, rough := 0.7, e := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(path)
	m.roughness = rough
	m.metallic_specular = 0.3
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if e > 0.0:
		m.emission_enabled = true; m.emission_texture = m.albedo_texture; m.emission = Color.WHITE
		m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY; m.emission_energy_multiplier = e
	return m

func _mi(mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var m := MeshInstance3D.new(); m.mesh = mesh; m.material_override = mat; m.position = pos; m.rotation = rot
	(parent if parent else root).add_child(m)
	return m

func _boxm(s: Vector3) -> Mesh:
	return Bloc.box(s)          # R5 b : pièce taillée (scripts/bloc.gd)

func _cyl(r: float, h: float, seg := 12) -> Mesh:
	return Bloc.cyl(r, h, seg)

## Un tuyau de a à b
func _pipe(a: Vector3, b: Vector3, r: float, mat: Material, parent: Node3D = null) -> MeshInstance3D:
	var m := _mi(_cyl(r, a.distance_to(b), 14 if r > 0.05 else 8), mat, (a + b) / 2.0, Vector3.ZERO, parent)
	if r < 0.05: m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var d := (b - a).normalized()
	var ax := Vector3.UP.cross(d)
	if ax.length() > 1e-4: m.basis = Basis(ax.normalized(), Vector3.UP.angle_to(d))
	return m

## Un modèle du décor à la taille voulue (le plus long côté le long de x si along)
func _prop(name: String, size: Vector3, at: Vector3, ry := 0.0, parent: Node3D = null) -> Node3D:
	var n: Node3D = L.fit(name, size.x, size.y, size.z)
	n.position = at; n.rotation.y = ry
	(parent if parent else root).add_child(n)
	return n

func _text(t: String, size: int, col: Color, pos: Vector3, ry: float, w := 0.0, parent: Node3D = null) -> Label3D:
	var lb: Label3D = L.label(t, size, col, w)
	lb.shaded = true
	lb.position = pos; lb.rotation.y = ry
	(parent if parent else root).add_child(lb)
	return lb

## Une image plaquée au mur (affiche, plaque, nom de station) : quad + cadre
func _panel(mat: Material, w: float, h: float, at: Vector3, ry: float, frame: Material = null, parent: Node3D = null) -> void:
	var q := QuadMesh.new(); q.size = Vector2(w, h)
	var p: Node3D = parent if parent else root
	var g := Node3D.new(); g.position = at; g.rotation.y = ry; p.add_child(g)
	var mi := MeshInstance3D.new(); mi.mesh = q; mi.material_override = mat; mi.position.z = 0.012; g.add_child(mi)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if frame:
		for e in [[Vector3(0, h / 2 + 0.02, 0.01), Vector3(w + 0.08, 0.04, 0.025)], [Vector3(0, -h / 2 - 0.02, 0.01), Vector3(w + 0.08, 0.04, 0.025)],
				[Vector3(-w / 2 - 0.02, 0, 0.01), Vector3(0.04, h, 0.025)], [Vector3(w / 2 + 0.02, 0, 0.01), Vector3(0.04, h, 0.025)]]:
			_mi(_boxm(e[1]), frame, e[0], Vector3.ZERO, g)

## Une lumière : sorte "on" (fixe), "flick" (grésille), "dim" (faible, vacille lentement)
func _light(pos: Vector3, col: Color, energy: float, rng_: float, kind := "on", emat: StandardMaterial3D = null, spot_dir := Vector3.ZERO, angle := 35.0) -> Light3D:
	var l: Light3D
	if spot_dir != Vector3.ZERO:
		var s := SpotLight3D.new()
		s.spot_range = rng_; s.spot_angle = angle; s.spot_attenuation = 1.2
		l = s
		root.add_child(l)
		l.position = pos
		l.look_at(pos + spot_dir, Vector3.FORWARD if absf(spot_dir.normalized().y) > 0.9 else Vector3.UP)
	else:
		var o := OmniLight3D.new()
		o.omni_range = rng_; o.omni_attenuation = 1.4
		l = o
		root.add_child(l)
		l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.light_volumetric_fog_energy = 1.6
	l.shadow_enabled = kind != "flick"
	l.distance_fade_enabled = true
	l.distance_fade_begin = 30.0
	l.distance_fade_length = 8.0
	lights.append([l, energy, kind, emat, emat.emission_energy_multiplier if emat else 0.0, randf() * 10.0])
	return l


# ------------------------------------------------------------------ 3. construction
func build() -> void:
	L = G.level
	root = Node3D.new(); root.name = "Dessous"; add_child(root)
	edicule = Node3D.new(); edicule.name = "BoucheMetro"; add_child(edicule)
	M.rust = Mat.of("souterrain_rust")
	M.rust_dark = Mat.of("souterrain_rust_dark")
	M.steel = Mat.of("souterrain_steel")
	M.grate = Mat.of("souterrain_grate")
	M.conc = Mat.of("souterrain_conc")
	M.edge = Mat.of("souterrain_edge")
	M.wood = Mat.of("souterrain_wood")
	M.shutter = Mat.of("souterrain_shutter")
	M.tile = Mat.of("souterrain_tile")
	M.sleeper = Mat.of("souterrain_sleeper")
	M.cable = Mat.of("kit_caoutchouc")
	M.hole = L.MAT.hole
	M.rubble = Mat.of("souterrain_rubble")
	M.debris = Mat.of("souterrain_debris")
	M.brick = Mat.of("souterrain_brick")
	M.day = _plain(Color(0.78, 0.84, 0.92), 0.9, 0.0, 2.2)
	M.tube = _plain(Color(0.9, 0.95, 1.0), 0.3, 0.0, 3.0)
	M.tube_off = Mat.of("batiments_tube_eteint")
	M.exit = _img("res://assets/souterrain/sortie.jpg", 0.4, 2.2)
	M.red = _plain(Color(1.0, 0.1, 0.05), 0.4, 0.0, 6.0)
	M.green_mist = _mist_mat()
	M.frame = Mat.of("souterrain_steel")
	M.dots = _dots_mat()
	_shell()
	_water()
	_sewer_details()
	_metro_details()
	_train()
	_stairs()
	_edicule()
	for k in B:
		var mk: String = k.get_slice("|", k.get_slice_count("|") - 1)
		B[k].mesh(root, L.MAT[mk] if L.MAT.has(mk) else M[mk], mk != "s_silt")
	B = {}
	# fondu au noir (descendre, remonter)
	var cl := CanvasLayer.new(); cl.layer = 60; add_child(cl)
	fade = ColorRect.new(); fade.color = Color(0, 0, 0, 0); fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(fade)
	amb_e = _amb("amb_egouts")
	amb_m = _amb("amb_metro")
	root.visible = false

func _amb(n: String) -> AudioStreamPlayer:
	var a := AudioStreamPlayer.new()
	a.bus = "Amb"
	var s = Sfx.pick(n)
	if s is AudioStreamOggVorbis: s.loop = true
	a.stream = s
	a.volume_db = -80.0
	add_child(a)
	return a

func _mist_mat() -> StandardMaterial3D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d := Vector2(x - 31.5, y - 31.5).length() / 31.5
			img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - d, 0.0, 1.0) ** 2.2))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.albedo_color = Color(0.45, 0.9, 0.35, 0.3)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	return m

## Bande d'éveil du bord des quais (plots en relief) : petits disques clairs sur béton
func _dots_mat() -> StandardMaterial3D:
	var img := Image.create(128, 128, true, Image.FORMAT_RGBA8)
	img.fill(Color(0.58, 0.56, 0.5))
	for gy in 4:
		for gx in 4:
			var c := Vector2(gx * 32 + 16, gy * 32 + 16)
			for y in range(int(c.y) - 10, int(c.y) + 11):
				for x in range(int(c.x) - 10, int(c.x) + 11):
					var d := Vector2(x, y).distance_to(c)
					if d < 9.5: img.set_pixel(x, y, Color(0.86, 0.84, 0.76).darkened(d / 40.0))
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.roughness = 0.75
	m.uv1_triplanar = true; m.uv1_world_triplanar = true; m.uv1_scale = Vector3.ONE * 3.3
	return m


# ------------------------------------------------------------------ murs, sols, voûtes
func _is_under(c: int) -> bool:
	return c >= 0 and SOUS.has(Grid.zone_of[c])

func _shell() -> void:
	var skip_ceil := [Vector2i(-17, 5)]        # le puits du regard d'arrivée (l'échelle monte vers la rue)
	for rm in ROOMS:
		var r: Array = rm.r
		var cm: String = rm.get("ceil", rm.wall)
		if rm.kind == "flat":
			for z in range(r[1], r[3]):
				for x in range(r[0], r[2]):
					if Vector2i(x, z) in skip_ceil: continue
					_b(_key(rm, x, z, cm)).flat(x, z, x + 1, z + 1, rm.h, false)
		else:
			_vault(rm)
		for z in range(r[1], r[3]):
			for x in range(r[0], r[2]):
				var s = sub_at(x + 0.5, z + 0.5)
				var fy: float = fy_at(x + 0.5, z + 0.5)
				_b(_key(rm, x, z, s[3] if s != null else rm.floor)).flat(x, z, x + 1, z + 1, fy, true, 0.9)
				_cell_walls(rm, x, z, fy)

## La voûte : bandes le long du rectangle, découpées dans la largeur (normale lisse, texture à la longueur d'arc)
func _vault(rm: Dictionary) -> void:
	var r: Array = rm.r
	var w: float = r[2] - r[0]
	var d: float = r[3] - r[1]
	var across_x := w < d
	var a0: float = r[0] if across_x else r[1]
	var span: float = w if across_x else d
	var l0: float = r[1] if across_x else r[0]
	var l1: float = r[3] if across_x else r[2]
	var n := 16 if span > 6.0 else 12
	var pts := []
	var arc := [0.0]
	for i in n + 1:
		var a := a0 + span * i / n
		var p := Vector2(a, ceil_y(rm, a + 0.0001 if across_x else (r[0] + r[2]) / 2.0, (r[1] + r[3]) / 2.0 if across_x else a + 0.0001))
		pts.append(p)
		if i > 0: arc.append(arc[i - 1] + (p - pts[i - 1]).length())
	var cuts := [l0]
	while cuts[-1] + 12.0 < l1 - 0.5: cuts.append(cuts[-1] + 12.0)
	cuts.append(l1)
	for c in cuts.size() - 1:
		_vault_seg(rm, pts, arc, n, across_x, cuts[c], cuts[c + 1])

func _vault_seg(rm: Dictionary, pts: Array, arc: Array, n: int, across_x: bool, l0: float, l1: float) -> void:
	var r: Array = rm.r
	var mid := (l0 + l1) / 2.0
	var mb := _b(_key(rm, mid if not across_x else r[0], mid if across_x else r[1], rm.wall))
	for i in n:
		var p0: Vector2 = pts[i]
		var p1: Vector2 = pts[i + 1]
		var n0 := _vn(pts, i)
		var n1 := _vn(pts, i + 1)
		var P: Array; var N: Array; var U: Array
		if across_x:
			P = [Vector3(p0.x, p0.y, l0), Vector3(p1.x, p1.y, l0), Vector3(p1.x, p1.y, l1), Vector3(p0.x, p0.y, l1)]
			N = [Vector3(n0.x, n0.y, 0), Vector3(n1.x, n1.y, 0), Vector3(n1.x, n1.y, 0), Vector3(n0.x, n0.y, 0)]
		else:
			P = [Vector3(l0, p0.y, p0.x), Vector3(l0, p1.y, p1.x), Vector3(l1, p1.y, p1.x), Vector3(l1, p0.y, p0.x)]
			N = [Vector3(0, n0.y, n0.x), Vector3(0, n1.y, n1.x), Vector3(0, n1.y, n1.x), Vector3(0, n0.y, n0.x)]
		U = [Vector2(arc[i], l0) * 0.5, Vector2(arc[i + 1], l0) * 0.5, Vector2(arc[i + 1], l1) * 0.5, Vector2(arc[i], l1) * 0.5]
		mb.quad(P, N, U)

## Normale (vers l'intérieur) en un point du profil de voûte : (largeur, hauteur)
func _vn(pts: Array, i: int) -> Vector2:
	var a: Vector2 = pts[maxi(i - 1, 0)]
	var b: Vector2 = pts[mini(i + 1, pts.size() - 1)]
	var t := (b - a).normalized()
	var nn := Vector2(t.y, -t.x)
	if nn.y > 0.0 or (absf(nn.y) < 1e-3 and nn.x * (pts[i].x - (pts[0].x + pts[-1].x) / 2.0) > 0.0): nn = -nn
	return nn

## Les quatre côtés d'une case : mur contre la roche, contremarche vers un sol plus haut, linteau sous un plafond plus haut.
func _cell_walls(rm: Dictionary, x: int, z: int, fy: float) -> void:
	var sides := [[-1, 0, Vector3.RIGHT, Vector2(x, z + 1), Vector2(x, z), "w"], [1, 0, Vector3.LEFT, Vector2(x + 1, z), Vector2(x + 1, z + 1), "e"],
		[0, -1, Vector3.BACK, Vector2(x, z), Vector2(x + 1, z), "s"], [0, 1, Vector3.FORWARD, Vector2(x + 1, z + 1), Vector2(x, z + 1), "n"]]
	var r: Array = rm.r
	for sd in sides:
		var nx: float = x + 0.5 + sd[0]
		var nz: float = z + 0.5 + sd[1]
		var nrm: Vector3 = sd[2]
		var a: Vector2 = sd[3]
		var b: Vector2 = sd[4]
		var nrm_ = room_at(nx, nz)
		var on_edge: bool = (sd[5] == "w" and x == r[0]) or (sd[5] == "e" and x == r[2] - 1) or (sd[5] == "s" and z == r[1]) or (sd[5] == "n" and z == r[3] - 1)
		if on_edge and rm.get("open", []).has(sd[5]): continue
		var steps := 4 if rm.kind == "vault" else 1
		if nrm_ == null:
			for k in steps:
				var pa := a.lerp(b, float(k) / steps); var pb := a.lerp(b, float(k + 1) / steps)
				_b(_key(rm, x, z, rm.wall)).wall(pa, pb, fy, fy, _cy_edge(rm, pa, nrm), _cy_edge(rm, pb, nrm), nrm)
			continue
		var nfy: float = fy_at(nx, nz)
		if nfy > fy + 0.01:
			var s = sub_at(x + 0.5, z + 0.5)
			_b(_key(rm, x, z, s[4] if s != null else rm.wall)).wall(a, b, fy, fy, nfy, nfy, nrm, 0.6)
		if nrm_ != rm:
			for k in steps:
				var pa := a.lerp(b, float(k) / steps); var pb := a.lerp(b, float(k + 1) / steps)
				var ma := _cy_edge(rm, pa, nrm); var mb2 := _cy_edge(rm, pb, nrm)
				var oa := ceil_y(nrm_, pa.x - nrm.x * 0.01, pa.y - nrm.z * 0.01)
				var ob := ceil_y(nrm_, pb.x - nrm.x * 0.01, pb.y - nrm.z * 0.01)
				if ma > oa + 0.01 or mb2 > ob + 0.01:
					_b(_key(rm, x, z, rm.wall)).wall(pa, pb, minf(oa, ma), minf(ob, mb2), ma, mb2, nrm, 1.0)

func _cy_edge(rm: Dictionary, p: Vector2, nrm: Vector3) -> float:
	return ceil_y(rm, p.x + nrm.x * 0.01, p.y + nrm.z * 0.01)


# ------------------------------------------------------------------ l'eau
func _water() -> void:
	var nt := NoiseTexture2D.new()
	nt.seamless = true; nt.as_normal_map = true; nt.bump_strength = 6.0; nt.width = 512; nt.height = 512
	var fn := FastNoiseLite.new(); fn.frequency = 0.03; fn.fractal_octaves = 3
	nt.noise = fn
	for w in [[[-57, 2, -21, 4], -0.24, Color(0.16, 0.15, 0.1, 0.9), Vector3(0.18, 0, 0)], [[-47, -39, -37, -33], -0.95, Color(0.09, 0.14, 0.08, 0.92), Vector3(0.01, 0, 0.012)]]:
		var m := StandardMaterial3D.new()
		m.albedo_color = w[2]
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.04
		m.metallic_specular = 0.9
		m.normal_enabled = true; m.normal_texture = nt; m.normal_scale = 0.45
		m.uv1_triplanar = true; m.uv1_world_triplanar = true; m.uv1_scale = Vector3.ONE * 0.35
		var r: Array = w[0]
		var pm := PlaneMesh.new(); pm.size = Vector2(r[2] - r[0], r[3] - r[1])
		var mi := _mi(pm, m, Vector3((r[0] + r[2]) / 2.0, w[1], (r[1] + r[3]) / 2.0))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		water.append([m, w[3]])


# ------------------------------------------------------------------ les égouts
func _sewer_details() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 1402
	# regard d'arrivée : puits carré, échelle, lumière du jour qui tombe par la plaque poussée
	for e in [[Vector2(-17, 6), Vector2(-16, 6), Vector3.FORWARD], [Vector2(-16, 5), Vector2(-17, 5), Vector3.BACK],
			[Vector2(-17, 5), Vector2(-17, 6), Vector3.RIGHT], [Vector2(-16, 6), Vector2(-16, 5), Vector3.LEFT]]:
		_b("s_conc").wall(e[0], e[1], 3.4, 3.4, 4.8, 4.8, e[2], 1.0)
	_mi(_boxm(Vector3(0.9, 0.04, 0.9)), M.day, Vector3(-16.5, 4.8, 5.5))
	_prop("ladder_sectioned_01", Vector3(0.55, 4.7, 0.25), Vector3(-16.5, 0.0, 5.82))
	_light(Vector3(-16.5, 4.6, 5.5), Color(0.72, 0.8, 0.95), 5.0, 8.0, "on", null, Vector3(0.05, -1, -0.12), 34.0)
	_text("RG 14-07", 64, Color(0.85, 0.85, 0.8), Vector3(-14.03, 2.2, 2.5), -PI / 2)
	_panel(_img("res://assets/souterrain/plaque_2.jpg", 0.5), 0.8, 0.2, Vector3(-20.6, 1.45, 4.97), PI, M.frame)
	_prop("metal_toolbox", Vector3(0.5, 0.3, 0.3), Vector3(-19.1, 0, 0.6), 0.3)
	_prop("cardboard_box_01", Vector3(0.5, 0.4, 0.4), Vector3(-14.7, 0, 0.7), 1.2)
	_light(Vector3(-14.6, 2.4, 3.0), Color(1.0, 0.72, 0.42), 2.0, 8.0, "dim")
	_prop("industrial_caged_sconce", Vector3(0.25, 0.35, 0.25), Vector3(-14.18, 2.45, 3.0), -PI / 2)
	# collecteur : bordures de la cunette, tuyaux d'eau potable, câbles, plaques des rues, grilles de la rue au-dessus
	# R2 e : bords de la cunette = profil de quai du kit (béton et cornière d'acier sur l'arête), ramené à 60 cm
	var kb := Kit.Batch.new()
	var edge := {"beton": M.conc, "metal": M.rust_dark}
	for zb: float in [2.0, 4.0]:
		var out := Vector3(0, 0, 1) if zb == 2.0 else Vector3(0, 0, -1)
		kb.run("quai", Vector3(-57.0, -0.6, zb + out.z * 0.01), Vector3(-21.0, -0.6, zb + out.z * 0.01), out, edge, Vector3(1, 0.6 / 1.205, 1))
	kb.commit(root, "Kit_egouts")
	for p in [[0.4, 0.16, M.rust], [0.78, 0.1, M.rust_dark]]:
		_pipe(Vector3(-57.9, p[0], 4.72), Vector3(-20.1, p[0], 4.72), p[1], p[2])
	for x in range(-57, -20, 3):
		_mi(_boxm(Vector3(0.06, 0.6, 0.12)), M.rust_dark, Vector3(x + 0.5, 0.58, 4.92))
	for k in 4:
		_pipe(Vector3(-57.9, 0.62 + k * 0.045, 1.08 + (k % 2) * 0.03), Vector3(-20.1, 0.62 + k * 0.045, 1.08 + (k % 2) * 0.03), 0.022, M.cable)
	for x in range(-56, -20, 4):
		_mi(_boxm(Vector3(0.05, 0.25, 0.1)), M.steel, Vector3(x, 0.68, 1.05)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_panel(_img("res://assets/souterrain/plaque_1.jpg", 0.5), 0.8, 0.2, Vector3(-42.9, 1.4, 1.03), 0.0, M.frame)
	_panel(_img("res://assets/souterrain/plaque_4.jpg", 0.5), 0.8, 0.2, Vector3(-56.0, 1.4, 4.97), PI, M.frame)
	for gx in [-27.0, -49.5]:
		_mi(_boxm(Vector3(0.7, 0.05, 0.35)), M.day, Vector3(gx, 3.12, 3.0))
		for k in 6: _mi(_boxm(Vector3(0.03, 0.06, 0.36)), M.rust_dark, Vector3(gx - 0.32 + k * 0.128, 3.08, 3.0))
		_light(Vector3(gx, 3.0, 3.0), Color(0.7, 0.78, 0.92), 2.6, 6.0, "on", null, Vector3(0.08, -1, -0.05), 30.0)
	# appliques grillagées : une marche, une grésille, deux mortes
	for s in [[-24.0, "dim"], [-35.0, "on"], [-46.0, "flick"], [-55.0, "dead"]]:
		_prop("industrial_caged_sconce", Vector3(0.25, 0.35, 0.25), Vector3(s[0], 1.35, 4.85), PI)
		if s[1] != "dead":
			_light(Vector3(s[0], 1.45, 4.45), Color(1.0, 0.7, 0.4), 2.2, 9.0, s[1])
	# passerelle sur la cunette (caillebotis rouillé, garde-corps)
	_mi(_boxm(Vector3(2.0, 0.06, 2.0)), M.grate, Vector3(-30.0, -0.03, 3.0))
	for xs in [-31.0, -29.0]:
		for zz in [2.05, 3.0, 3.95]:
			_mi(_cyl(0.025, 1.0), M.rust, Vector3(xs + (0.04 if xs < -30 else -0.04), 0.5, zz))
		_pipe(Vector3(xs + (0.04 if xs < -30 else -0.04), 1.0, 2.0), Vector3(xs + (0.04 if xs < -30 else -0.04), 1.0, 4.0), 0.025, M.rust)
	# bout ouest : déversoir derrière une grille tordue
	_mi(QuadMesh.new(), M.hole, Vector3(-57.97, 0.2, 3.0), Vector3(0, PI / 2, 0)).scale = Vector3(2.0, 1.6, 1)
	for k in 9:
		var bar := _pipe(Vector3(-57.85, -0.6, 2.1 + k * 0.22), Vector3(-57.85 + (0.25 if k in [3, 4] else 0.0), 1.0, 2.1 + k * 0.22 + (0.15 if k == 4 else 0.0)), 0.02, M.rust_dark)
		bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# ce qu'a charrié l'eau
	_prop("old_tyre", Vector3(0.7, 0.25, 0.7), Vector3(-41.0, -0.45, 3.0), 0.4).rotation.x = 0.25
	_prop("plastic_crate_03", Vector3(0.5, 0.3, 0.35), Vector3(-34.5, -0.33, 2.6), 0.9).rotation.z = 0.2
	for p in [[-25.5, 1.4], [-38.0, 4.5], [-52.0, 1.4], [-47.0, 4.6]]:
		_prop("trashbag", Vector3(0.6, 0.55, 0.6), Vector3(p[0], 0, p[1]), rng.randf() * TAU)
	_prop("wooden_crate_02", Vector3(0.6, 0.5, 0.5), Vector3(-21.6, 0, 4.4), 0.2)
	# galerie G1 : échelons de service, un tuyau, la lampe de secours morte
	_pipe(Vector3(-43.75, 1.25, 0.9), Vector3(-43.75, 1.25, -29.9), 0.08, M.rust)
	_panel(_img("res://assets/souterrain/plaque_3.jpg", 0.5), 0.8, 0.2, Vector3(-42.03, 1.4, -27.0), -PI / 2, M.frame)
	_light(Vector3(-42.4, 1.9, -12.0), Color(1.0, 0.55, 0.3), 0.6, 5.0, "flick")
	_prop("security_light", Vector3(0.35, 0.2, 0.2), Vector3(-42.12, 1.75, -12.0), -PI / 2)
	# alcôve G1b : le chantier abandonné, la lampe torche restée allumée par terre, l'éboulement
	_prop("pipe_wrench", Vector3(0.45, 0.08, 0.12), Vector3(-46.0, 0.0, -15.3), 0.6)
	_prop("sledgehammer_01", Vector3(0.9, 0.12, 0.25), Vector3(-47.2, 0.0, -14.5), 2.0)
	_prop("metal_toolbox", Vector3(0.5, 0.3, 0.3), Vector3(-48.6, 0.0, -15.4), -0.4)
	_prop("old_gas_mask", Vector3(0.25, 0.2, 0.25), Vector3(-45.6, 0.0, -14.4), 1.0)
	var fl := _prop("vintage_flashlight", Vector3(0.25, 0.07, 0.07), Vector3(-47.9, 0.0, -14.6), 0.0)
	fl.rotation.y = PI * 0.9
	_light(Vector3(-48.12, 0.1, -14.62), Color(1.0, 0.84, 0.6), 0.4, 5.0, "dim", null, Vector3(-1, -0.12, -0.05), 20.0).shadow_enabled = false
	L.floor_decal("blood_drag", -46.5, -15.0, 1.6, 1.2, Color(1, 1, 1, 0.9), true)
	_rubble(Vector3(-51.5, 0.0, -15.0), 1.0, 14, rng)
	# chambre des vannes : bassin, caillebotis, vanne murale, échelle vers une plaque soudée, lampe pendue
	for zz in [-33.0, -39.0]:
		_mi(_boxm(Vector3(10.0, 0.1, 0.2)), M.conc, Vector3(-42.0, -0.02, zz + (0.1 if zz < -35 else -0.1)))
	_mi(_boxm(Vector3(2.0, 0.06, 6.0)), M.grate, Vector3(-42.0, -0.03, -36.0))
	for xs in [-43.0, -41.0]:
		for zz in range(-39, -32, 2):
			_mi(_cyl(0.025, 1.05), M.rust, Vector3(xs + (0.04 if xs < -42 else -0.04), 0.52, zz))
		_pipe(Vector3(xs + (0.04 if xs < -42 else -0.04), 1.05, -39.0), Vector3(xs + (0.04 if xs < -42 else -0.04), 1.05, -33.0), 0.028, M.rust)
	# la vanne de sortie du bassin : tablier d'acier dans son cadre, tige filetée et volant sur la margelle
	_mi(_boxm(Vector3(0.12, 2.2, 2.2)), M.rust_dark, Vector3(-36.94, -0.1, -36.0))
	for zz in [-37.15, -34.85]:
		_mi(_boxm(Vector3(0.22, 3.6, 0.16)), M.rust, Vector3(-36.9, 0.6, zz))
	_mi(_boxm(Vector3(0.24, 0.2, 2.5)), M.rust, Vector3(-36.9, 2.4, -36.0))
	_pipe(Vector3(-36.9, 1.0, -36.0), Vector3(-36.9, 3.4, -36.0), 0.04, M.steel)
	var wheel := Node3D.new(); wheel.position = Vector3(-36.9, 3.05, -36.0); root.add_child(wheel)
	var tor := Bloc.torus(0.36, 0.42, 24, 8)
	_mi(tor, M.rust, Vector3.ZERO, Vector3.ZERO, wheel)
	for k in 3:
		_mi(_boxm(Vector3(0.78, 0.04, 0.04)), M.rust, Vector3.ZERO, Vector3(0, k * PI / 3, 0), wheel)
	_prop("ladder_sectioned_01", Vector3(0.55, 5.6, 0.25), Vector3(-35.6, 0.0, -41.82))
	_mi(_cyl(0.42, 0.05, 20), M.rust_dark, Vector3(-35.6, 5.49, -41.4))
	_text("ACCÈS CONDAMNÉ\nARMÉE · 03/04", 44, Color(0.92, 0.85, 0.2), Vector3(-34.03, 2.0, -40.6), -PI / 2)
	_prop("hanging_industrial_lamp", Vector3(0.5, 0.9, 0.5), Vector3(-44.5, 4.55, -36.0))
	_light(Vector3(-44.5, 4.35, -36.0), Color(1.0, 0.78, 0.5), 3.6, 15.0, "dim")
	_light(Vector3(-36.0, 2.6, -31.2), Color(1.0, 0.62, 0.36), 0.9, 8.0, "flick")
	_prop("industrial_caged_sconce", Vector3(0.25, 0.35, 0.25), Vector3(-36.0, 2.5, -30.15), PI)
	_pipe(Vector3(-49.9, 4.2, -30.2), Vector3(-34.1, 4.2, -30.2), 0.2, M.rust_dark)
	_pipe(Vector3(-49.9, 3.6, -30.25), Vector3(-34.1, 3.6, -30.25), 0.12, M.rust)
	_prop("wooden_military_crate", Vector3(1.0, 0.55, 0.6), Vector3(-48.6, 0.0, -31.0), 0.1)
	_prop("old_military_crate", Vector3(0.8, 0.45, 0.5), Vector3(-48.4, 0.55, -31.0), -0.1)
	_prop("flood_lights", Vector3(0.6, 1.6, 0.6), Vector3(-35.3, 0.0, -31.0), 2.4)
	_panel(_img("res://assets/souterrain/affiche_4.jpg", 0.85), 1.0, 0.75, Vector3(-43.0, 1.7, -41.97), 0.0)
	# la Brèche : brume verte qui monte du bassin
	var gl := _light(Vector3(-42.0, -0.4, -36.0), Color(0.45, 1.0, 0.35), 1.2, 7.0, "dim")
	gl.shadow_enabled = false
	for k in 14:
		var q := QuadMesh.new(); q.size = Vector2.ONE * rng.randf_range(1.8, 3.2)
		var mi := _mi(q, M.green_mist, Vector3(rng.randf_range(-46.5, -37.5), rng.randf_range(-0.5, 0.7), rng.randf_range(-38.5, -33.5)))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mist.append([mi, mi.position, rng.randf() * TAU])
	if RenderingServer.get_current_rendering_method() != "gl_compatibility":
		var fv := FogVolume.new()
		fv.size = Vector3(10, 2.0, 6)
		fv.position = Vector3(-42.0, -0.2, -36.0)
		var fm := FogMaterial.new(); fm.density = 0.25; fm.albedo = Color(0.5, 0.9, 0.4); fm.emission = Color(0.03, 0.08, 0.02)
		fm.height_falloff = 1.5
		fv.material = fm
		root.add_child(fv)
	# G2, G3 : tuyau, débris ; le mur cassé qui donne sur le quai du métro
	_pipe(Vector3(-50.1, 1.3, -38.25), Vector3(-65.9, 1.3, -38.25), 0.09, M.rust)
	_prop("trashbag", Vector3(0.6, 0.5, 0.6), Vector3(-58.0, 0, -39.4), 0.7)
	_rubble(Vector3(-65.0, 0.0, -46.3), 1.1, 12, rng)
	for k in 10:
		var t := _mi(_boxm(Vector3(0.15, 0.012, 0.075)), M.tile, Vector3(-65.0 + rng.randf_range(-1.2, 1.2), 0.01, -46.8 + rng.randf_range(-0.6, 0.5)), Vector3(0, rng.randf() * TAU, 0))
		t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Éboulement : des blocs de béton cassé de tailles variées
## Un tas de fins débris : disque bosselé (hauteur en cloche, bruit par sommet), posé au sol
func _heap(at: Vector3, rx: float, rz: float, h: float, rng: RandomNumberGenerator) -> void:
	var rings := 7; var segs := 20
	var bump := []
	for i in rings + 1:
		var row := []
		for j in segs: row.append(rng.randf_range(0.7, 1.3))
		bump.append(row)
	var pt := func(i: int, j: int) -> Vector3:
		var rho := float(i) / rings
		var th := TAU * float(j % segs) / segs
		var k: float = bump[i][j % segs] if i < rings else 1.0
		var e := 1.0 + (k - 1.0) * 0.35
		var y := h * pow(maxf(0.0, 1.0 - rho * rho), 1.3) * k
		return at + Vector3(cos(th) * rx * rho * e, y - 0.02, sin(th) * rz * rho * e)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rings:
		for j in segs:
			var q := [pt.call(i, j), pt.call(i + 1, j), pt.call(i + 1, j + 1), pt.call(i, j + 1)]
			for t in [[0, 1, 2], [0, 2, 3]]:
				for v in t:
					var p: Vector3 = q[v]
					st.set_uv(Vector2(p.x, p.z) * 0.5); st.add_vertex(p)
	st.generate_normals(); st.generate_tangents()
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = M.debris
	root.add_child(mi)

func _rubble(at: Vector3, r: float, n: int, rng: RandomNumberGenerator) -> void:
	# un tas de fins débris (demi-sphère aplatie), puis des morceaux de béton cassé et des briques posés dessus
	_heap(at, r, r * 0.65, r * 0.42, rng)
	for k in n:
		var brick := k % 3 == 2
		var sz := Vector3(0.22, 0.065, 0.105) if brick else Vector3(rng.randf_range(0.3, 0.9), rng.randf_range(0.08, 0.24), rng.randf_range(0.25, 0.6)) * clampf(r, 0.6, 1.6)
		var p := at + Vector3(rng.randf_range(-r, r) * 0.9, 0.0, rng.randf_range(-r, r) * 0.55)
		var d := Vector2((p.x - at.x) / r, (p.z - at.z) / (r * 0.65)).length()
		p.y = maxf(0.0, 1.0 - d * d) * r * 0.38 + sz.y * 0.2
		_mi(_boxm(sz), M.brick if brick else M.rubble, p, Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, rng.randf_range(-0.6, 0.6)))


# ------------------------------------------------------------------ la station
func _metro_details() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 404
	# bords des quais : margelle claire et bande d'éveil
	# R2 e : nez de quai du kit (béton, cornière d'acier) devant la margelle claire, bande d'éveil
	var kb := Kit.Batch.new()
	for e in [[-50.0, 1.0], [-54.0, -1.0]]:
		var out := Vector3(0, 0, -e[1])
		kb.run("quai", Vector3(-70.0, -1.2, e[0] - e[1] * 0.01), Vector3(-24.0, -1.2, e[0] - e[1] * 0.01), out, {"beton": M.edge, "metal": M.steel})
		_mi(_boxm(Vector3(46.0, 0.012, 0.4)), M.dots, Vector3(-47.0, 0.006, e[0] + e[1] * 0.55))
	# les voies : traverses, rails, rail de traction sous son capot
	var sl := []
	for x in range(-75, -14):
		for k in 2: sl.append(Transform3D(Basis(), Vector3(x + 0.25 + k * 0.5, BALLAST + 0.06, CAR_Z)))
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = _boxm(Vector3(0.24, 0.16, 2.5)); mm.instance_count = sl.size()
	for i in sl.size(): mm.set_instance_transform(i, sl[i])
	var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm; mmi.material_override = M.sleeper; root.add_child(mmi)
	for zz in [CAR_Z - 0.7175, CAR_Z + 0.7175]:
		_mi(_boxm(Vector3(62.0, 0.16, 0.07)), M.rust, Vector3(-45.0, RAIL - 0.08, zz))
		_mi(_boxm(Vector3(62.0, 0.02, 0.075)), M.steel, Vector3(-45.0, RAIL - 0.005, zz))
	_mi(_boxm(Vector3(62.0, 0.1, 0.09)), M.rust_dark, Vector3(-45.0, RAIL - 0.1, CAR_Z - 1.55))
	_mi(_boxm(Vector3(62.0, 0.03, 0.3)), M.wood, Vector3(-45.0, RAIL + 0.03, CAR_Z - 1.55))
	# tunnel ouest éboulé, tunnel est noir avec un feu rouge au loin
	_rubble(Vector3(-73.5, BALLAST, -52.0), 2.2, 30, rng)
	_mi(_boxm(Vector3(0.18, 0.4, 0.18)), M.frame, Vector3(-17.0, 0.4, -53.8))
	_mi(_boxm(Vector3(0.1, 0.1, 0.02)), M.red, Vector3(-17.0, 0.5, -53.7))
	var red := _light(Vector3(-17.0, 0.5, -53.4), Color(1.0, 0.08, 0.04), 0.8, 5.0, "on")
	red.shadow_enabled = false
	# rampes de néons sous la voûte : quatre marchent (une grésille), les autres sont mortes
	var lit := {Vector2i(-62, 1): "on", Vector2i(-44, 1): "flick", Vector2i(-30, 1): "dim", Vector2i(-56, 0): "on", Vector2i(-40, 0): "dim"}
	for side in [-46.45, -57.55]:
		for x in range(-68, -24, 4):
			var on: String = lit.get(Vector2i(x, 1 if side > -50.0 else 0), "dead")
			var mat: StandardMaterial3D = M.tube if on != "dead" else M.tube_off
			if on == "flick": mat = M.tube.duplicate() as StandardMaterial3D
			_mi(_boxm(Vector3(1.3, 0.09, 0.16)), M.frame, Vector3(x + 0.5, 3.05, side))
			_mi(_cyl(0.025, 1.22, 8), mat, Vector3(x + 0.5, 2.99, side), Vector3(0, 0, PI / 2))
			if on != "dead":
				_light(Vector3(x + 0.5, 2.85, side + (-0.8 if side > -50.0 else 0.8)), Color(0.86, 0.93, 1.0), 2.2, 11.0, on, mat)
	# noms de la station, affiches, plans, horloge arrêtée, bancs, poubelles, caméras
	var name_m := _img("res://assets/souterrain/station.jpg", 0.35)
	for p in [[-51.0, -46.02, PI], [-30.0, -46.02, PI], [-62.0, -57.98, 0.0], [-38.0, -57.98, 0.0]]:
		_panel(name_m, 2.6, 0.49, Vector3(p[0], 2.3, p[1]), p[2], M.frame)
	for p in [[1, -55.0, -46.02, PI], [2, -43.0, -46.02, PI], [5, -26.5, -46.02, PI], [3, -66.0, -57.98, 0.0], [1, -54.5, -57.98, 0.0], [2, -42.0, -57.98, 0.0], [4, -32.0, -57.98, 0.0]]:
		var land: bool = p[0] == 4
		_panel(_img("res://assets/souterrain/affiche_%d.jpg" % p[0], 0.85), 1.6 if land else 1.2, 1.2 if land else 1.6, Vector3(p[1], 1.55, p[2]), p[3], M.frame)
	_panel(_img("res://assets/souterrain/plan_ligne.jpg", 0.6), 1.6, 0.8, Vector3(-68.0, 1.6, -46.02), PI, M.frame)
	_panel(_img("res://assets/souterrain/plan_ligne.jpg", 0.6), 1.6, 0.8, Vector3(-26.0, 1.6, -57.98), 0.0, M.frame)
	_prop("wall_clock", Vector3(0.45, 0.45, 0.08), Vector3(-47.0, 2.9, -46.06), PI)
	for b in BENCHES: _bench(b)
	for p in [[-65.0, -46.4], [-40.5, -46.4], [-27.0, -46.4], [-51.5, -57.6], [-34.0, -57.6]]:
		_prop("metal_trash_can", Vector3(0.45, 0.7, 0.45), Vector3(p[0], 0, p[1]), rng.randf() * TAU)
	for p in [[-69.6, -46.4, PI * 0.75], [-24.4, -57.6, -PI * 0.25]]:
		_prop("security_camera_01", Vector3(0.3, 0.25, 0.4), Vector3(p[0], 3.0, p[1]), p[2])
	# l'armée est passée : caisses, projecteurs renversés, rubalise ; les gens sont partis vite
	_prop("wooden_military_crate", Vector3(1.0, 0.55, 0.6), Vector3(-67.5, 0, -47.0), 0.05)
	_prop("wooden_military_crate", Vector3(1.0, 0.55, 0.6), Vector3(-67.4, 0.55, -47.05), -0.08)
	_prop("old_military_crate", Vector3(0.8, 0.45, 0.5), Vector3(-66.2, 0, -47.1), 0.3)
	_prop("flood_lights", Vector3(0.6, 1.6, 0.6), Vector3(-66.5, 0.3, -56.0), 0.0).rotation = Vector3(0, 0.6, PI / 2)
	_prop("medical_box", Vector3(0.45, 0.3, 0.3), Vector3(-36.0, 0, -48.0), 0.8)
	for p in [[-58.0, -48.5], [-33.0, -49.0], [-45.0, -56.2], [-29.0, -55.5], [-61.0, -56.8], [-49.5, -47.3]]:
		var k := rng.randi() % 3
		_prop(["cardboard_box_01", "trashbag", "plastic_crate_03"][k], Vector3(0.55, 0.45, 0.45), Vector3(p[0], 0, p[1]), rng.randf() * TAU)
	L.floor_decal("blood_drag", -52.5, -48.0, 1.8, 0.4, Color(1, 1, 1, 0.85), true)
	L.floor_decal("blood_drag", -33.0, -55.6, 1.5, 2.1, Color(1, 1, 1, 0.8), true)
	# sorties : rideau de fer baissé (place du Marché), éboulement (rue des Tanneurs), panneaux « SORTIE » qui brillent
	for j in 3:                                     # rideau de fer baissé : lames ondulées du kit
		kb.run("rideau_fer", Vector3(-60.0, 2.6 * j / 3.0, -44.1), Vector3(-57.0, 2.6 * j / 3.0, -44.1), Vector3(0, 0, -1),
			{"metal": M.shutter}, Vector3(1, 2.6 / 3.0, 1))
	kb.commit(root, "Kit_metro")
	_text("STATION FERMÉE\nPAR ORDRE DE LA PRÉFECTURE", 40, Color(0.95, 0.95, 0.92), Vector3(-58.5, 1.9, -44.16), PI)
	_text("Sortie Place du Marché", 34, Color(0.95, 0.95, 0.92), Vector3(-58.5, 2.35, -45.95), PI)
	_rubble(Vector3(-36.5, 0.0, -44.6), 1.4, 20, rng)
	_text("Sortie Rue des Tanneurs", 34, Color(0.95, 0.95, 0.92), Vector3(-36.5, 2.35, -45.95), PI)
	for p in [[-46.5, -55.2, 0.0], [-46.5, -48.8, PI]]:
		_hang_sign(Vector3(p[0], 2.75, p[1]), p[2])
	_light(Vector3(-46.5, 2.5, -57.6), Color(0.3, 1.0, 0.5), 0.12, 2.5, "on").shadow_enabled = false

func _bench(at: Vector2) -> void:
	var face := 1.0 if at.y < -52.0 else -1.0      # dos au mur, tourné vers les voies
	var g := Node3D.new(); g.position = Vector3(at.x, 0, at.y); g.rotation.y = 0.0 if face > 0.0 else PI; root.add_child(g)
	if Cat.has("souterrain/banc"):               # la vraie rangée de sièges de quai (Sketchfab), assise tournée vers +z
		var m := Cat.inst("souterrain/banc"); m.rotation.y = PI; m.position.z = -0.05; g.add_child(m)
		return
	for x in [-0.75, 0.75]:
		_mi(_boxm(Vector3(0.06, 0.42, 0.4)), M.frame, Vector3(x, 0.21, 0.0), Vector3.ZERO, g)
		_mi(_boxm(Vector3(0.06, 0.5, 0.06)), M.frame, Vector3(x, 0.67, -0.2), Vector3(-0.15, 0, 0), g)
	for k in 4:
		_mi(_boxm(Vector3(1.8, 0.035, 0.085)), M.wood, Vector3(0, 0.44, -0.15 + k * 0.1), Vector3.ZERO, g)
	for k in 2:
		_mi(_boxm(Vector3(1.8, 0.085, 0.03)), M.wood, Vector3(0, 0.66 + k * 0.13, -0.22 - k * 0.02), Vector3(-0.15, 0, 0), g)

func _hang_sign(at: Vector3, ry: float) -> void:
	var g := Node3D.new(); g.position = at; g.rotation.y = ry; root.add_child(g)
	_mi(_boxm(Vector3(1.0, 0.32, 0.08)), M.frame, Vector3.ZERO, Vector3.ZERO, g)
	var q := QuadMesh.new(); q.size = Vector2(0.94, 0.3)
	_mi(q, M.exit, Vector3(0, 0, 0.045), Vector3.ZERO, g)
	_mi(q, M.exit, Vector3(0, 0, -0.045), Vector3(0, PI, 0), g)
	for x in [-0.4, 0.4]:
		_mi(_cyl(0.008, 1.2, 6), M.steel, Vector3(x, 0.76, 0), Vector3.ZERO, g)


# ------------------------------------------------------------------ la rame
func _train() -> void:
	if not Cat.has("souterrain/rame"): return
	var ps: PackedScene = Cat.scene("souterrain/rame")
	var cars := []
	for cx in CARS:
		var model: Node3D = ps.instantiate()
		var bb: AABB = L.aabb_of(model)
		var k: float = CAR_LEN / bb.size.x
		var holder := Node3D.new(); holder.name = "Voiture"
		root.add_child(holder)
		holder.add_child(model)
		model.scale = Vector3.ONE * k
		var c := bb.get_center() * k
		var floor_k := 343.0 / 1036.0                   # plancher : au tiers de la hauteur (rail → toit)
		model.position = Vector3(-c.x, -bb.position.y * k, -c.z)
		holder.position = Vector3(cx, -bb.size.y * k * floor_k, CAR_Z)
		cars.append([holder, model, bb.size.z * k / 2.0, bb.size.y * k * floor_k])
	for e in cars:
		_cut_doors(e[0], e[1], e[2], e[3])
		_age(e[1])
	# une porte arrachée gît sur le quai ; une seule lumière vacille encore dans la deuxième voiture
	_mi(_boxm(Vector3(0.62, 0.04, 1.9)), M.steel, Vector3(CARS[0] + 1.6, 0.02, -48.6), Vector3(0, 0.5, 0))
	_mi(_boxm(Vector3(0.62, 0.04, 1.9)), M.steel, Vector3(CARS[0] + 0.7, 0.07, -48.9), Vector3(0.06, -0.2, 0))
	_light(Vector3(CARS[1] - 3.0, 2.0, CAR_Z), Color(0.85, 0.92, 1.0), 1.1, 7.0, "flick").shadow_enabled = false
	_light(Vector3(CARS[0] + 2.0, 1.9, CAR_Z), Color(0.85, 0.9, 1.0), 0.35, 5.0, "dim").shadow_enabled = false

## Les portes arrachées : on retire du maillage les triangles qui ferment les deux baies (côté nord au milieu, côté sud
## à la deuxième porte). Les deux voitures partagent le maillage : le découpage est fait une fois.
func _cut_doors(holder: Node3D, model: Node3D, hw: float, fl: float) -> void:
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var src: Mesh = mi.mesh
		if src == null: continue
		if _cut.has(src):
			mi.mesh = _cut[src]
			continue
		var xf: Transform3D = holder.global_transform.affine_inverse() * mi.global_transform
		var out := ArrayMesh.new()
		for si in src.get_surface_count():
			var arr := src.surface_get_arrays(si)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array
			if arr[Mesh.ARRAY_INDEX] == null:
				idx = PackedInt32Array(range(vs.size()))
			else:
				idx = arr[Mesh.ARRAY_INDEX]
			var keep := PackedInt32Array()
			for t in range(0, idx.size(), 3):
				var c: Vector3 = xf * ((vs[idx[t]] + vs[idx[t + 1]] + vs[idx[t + 2]]) / 3.0)
				var door := c.y > fl + 0.05 and c.y < fl + 2.0 and ((absf(c.x - DOOR_N) < 0.66 and c.z > hw - 0.42) or (absf(c.x - DOOR_S) < 0.66 and c.z < -hw + 0.42))
				if not door:
					keep.append(idx[t]); keep.append(idx[t + 1]); keep.append(idx[t + 2])
			arr[Mesh.ARRAY_INDEX] = keep
			var smat := src.surface_get_material(si)
			if smat and smat.resource_name in ["LongPosters", "material"]:
				_panel_uv(arr, idx, xf, smat.resource_name == "LongPosters")
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			out.surface_set_material(si, src.surface_get_material(si))
		_cut[src] = out
		mi.mesh = out

## Panneaux de la rame : deux triangles à la suite = un panneau ; l'image le couvre entièrement, lue de l'intérieur.
## Les bandeaux (3 sortes empilées dans l'image) changent d'un panneau à l'autre.
func _panel_uv(arr: Array, idx: PackedInt32Array, xf: Transform3D, strip: bool) -> void:
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var q := 0
	for t in range(0, idx.size() - 5, 6):
		var ps := []
		var lo := Vector3(1e9, 1e9, 1e9); var hi := -lo
		for k in 6:
			var p: Vector3 = xf * vs[idx[t + k]]
			ps.append(p); lo = lo.min(p); hi = hi.max(p)
		var w := maxf(hi.x - lo.x, 0.001); var h := maxf(hi.y - lo.y, 0.001)
		var side := 1.0 if (lo.z + hi.z) > 0.0 else -1.0
		var row := float(q % 3)
		for k in 6:
			var p: Vector3 = ps[k]
			var u := (hi.x - p.x) / w if side > 0.0 else (p.x - lo.x) / w
			var v := (hi.y - p.y) / h
			if strip: v = (row + v) / 3.0
			uv[idx[t + k]] = Vector2(u, v)
		q += 1
	arr[Mesh.ARRAY_TEX_UV] = uv

## Vieillir la rame : inox terni, vitres sales, éclairage mort, affiches et plan remplacés par les nôtres (en français).
func _age(model: Node3D) -> void:
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = mi.mesh
		for si in mesh.get_surface_count():
			var m := mesh.surface_get_material(si) as StandardMaterial3D
			if m == null or _aged.has(m): continue
			_aged[m] = true
			var n := m.resource_name
			if n == "LongPosters":
				m.albedo_texture = load("res://assets/souterrain/bandeau_rame.jpg"); m.albedo_color = Color(0.8, 0.8, 0.78)
				m.uv1_scale = Vector3.ONE; m.uv1_offset = Vector3.ZERO
			elif n == "material":
				m.albedo_texture = load("res://assets/souterrain/plan_rame.jpg"); m.albedo_color = Color(0.85, 0.85, 0.82)
				m.uv1_scale = Vector3.ONE; m.uv1_offset = Vector3.ZERO
			elif n in ["Light", "WhiteLgt"]:
				m.emission_energy_multiplier *= 0.06; m.albedo_color = m.albedo_color.darkened(0.4)
			elif n == "RedLgt":
				m.emission_enabled = false; m.emission = Color.BLACK; m.albedo_color = Color(0.18, 0.03, 0.02)
			elif n in ["Glass", "FrostedGlass"]:
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				m.albedo_color = Color(0.32, 0.34, 0.32, 0.62); m.roughness = 0.42
			else:
				m.emission_enabled = false
				m.albedo_color = m.albedo_color.darkened(0.38 if n.begins_with("SubwayBody") or n.begins_with("Metal") else 0.3)
				m.roughness = clampf(m.roughness + 0.22, 0.0, 1.0)


# ------------------------------------------------------------------ l'escalier qui remonte vers la rue
func _stairs() -> void:
	var x0 := -48.0; var x1 := -45.0
	var mb := _b("s_quai")
	for k in 20:
		var z := -61.0 - k * 0.3
		var y := k * 0.17
		mb.flat(x0, z - 0.3, x1, z, y + 0.17, true)
		mb.wall(Vector2(x0, z), Vector2(x1, z), y, y, y + 0.17, y + 0.17, Vector3.BACK, 0.8)
	var top := 20 * 0.17
	mb.flat(x0, -70.0, x1, -67.0, top, true)
	for e in [[x0, Vector3.RIGHT, Vector2(x0, -61.0), Vector2(x0, -70.0)], [x1, Vector3.LEFT, Vector2(x1, -70.0), Vector2(x1, -61.0)]]:
		# murs carrelés qui suivent la pente
		for k in 9:
			var za := -61.0 - k; var zb := -62.0 - k
			var fa := clampf((-61.0 - za) / 6.0, 0.0, 1.0) * top
			var fb := clampf((-61.0 - zb) / 6.0, 0.0, 1.0) * top
			if e[0] == x0: _b("s_tile").wall(Vector2(x0, za), Vector2(x0, zb), fa, fb, fa + 3.2, fb + 3.2, Vector3.RIGHT)
			else: _b("s_tile").wall(Vector2(x1, zb), Vector2(x1, za), fb, fa, fb + 3.2, fa + 3.2, Vector3.LEFT)
	# plafond en pente et fond
	for k in 9:
		var za := -61.0 - k; var zb := -62.0 - k
		var fa := clampf((-61.0 - za) / 6.0, 0.0, 1.0) * top + 3.2
		var fb := clampf((-61.0 - zb) / 6.0, 0.0, 1.0) * top + 3.2
		_b("s_dirty").quad([Vector3(x0, fa, za), Vector3(x1, fa, za), Vector3(x1, fb, zb), Vector3(x0, fb, zb)],
			[Vector3.DOWN, Vector3.DOWN, Vector3.DOWN, Vector3.DOWN], [Vector2(x0, za) * 0.5, Vector2(x1, za) * 0.5, Vector2(x1, zb) * 0.5, Vector2(x0, zb) * 0.5])
	_b("s_tile").wall(Vector2(x1, -70.0), Vector2(x0, -70.0), top, top, top + 3.2, top + 3.2, Vector3.BACK)
	# rampes, la grille à moitié levée en haut, la lumière du jour qui descend
	for xs in [x0 + 0.06, x1 - 0.06]:
		_pipe(Vector3(xs, 0.9, -61.0), Vector3(xs, 0.9 + top, -67.0), 0.025, M.steel)
	_mi(_boxm(Vector3(3.0, 1.6, 0.06)), M.shutter, Vector3(-46.5, top + 2.4, -68.6))
	_mi(_boxm(Vector3(2.9, 1.6, 0.02)), M.day, Vector3(-46.5, top + 0.8, -69.9))
	_light(Vector3(-46.5, top + 2.5, -69.0), Color(0.75, 0.82, 0.95), 4.0, 14.0, "on", null, Vector3(0, -0.55, 1), 40.0)
	_text("Sortie\nAvenue de la Gare", 40, Color(0.95, 0.95, 0.92), Vector3(-46.5, 2.75, -58.04), 0.0)
	# au pied de l'escalier, côté ouest : un tourniquet de contrôle (vrai modèle, Sketchfab) ; on passe à côté
	if Cat.has("souterrain/portillon"):
		var tp := Cat.inst("souterrain/portillon"); tp.position = Vector3(-47.56, 0, -59.6); root.add_child(tp)


# ------------------------------------------------------------------ la bouche de métro dans la rue
## Le grand sol plat sous la ville (un PlaneMesh) refait en quatre bandes autour du trou ; l'herbe du trou est enlevée.
func _pierce_ground(top: Node, hole: Rect2) -> void:
	for n in top.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if not (mi.mesh is PlaneMesh) or (mi.mesh as PlaneMesh).size.x < 200.0: continue
		var sz: Vector2 = (mi.mesh as PlaneMesh).size
		var o := mi.global_position
		var hx0 := hole.position.x - o.x; var hx1 := hole.end.x - o.x; var hz0 := hole.position.y - o.z; var hz1 := hole.end.y - o.z
		var ax := -sz.x / 2; var bx := sz.x / 2; var az := -sz.y / 2; var bz := sz.y / 2
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for r in [[ax, az, hx0, bz], [hx1, az, bx, bz], [hx0, az, hx1, hz0], [hx0, hz1, hx1, bz]]:
			var c := [Vector3(r[0], 0, r[1]), Vector3(r[2], 0, r[1]), Vector3(r[2], 0, r[3]), Vector3(r[0], 0, r[3])]
			for k in [0, 1, 2, 0, 2, 3]:
				var v: Vector3 = c[k]
				st.set_normal(Vector3.UP); st.set_uv(Vector2((v.x - ax) / sz.x, (v.z - az) / sz.y)); st.add_vertex(v)
		st.generate_tangents()
		var mat = mi.material_override if mi.material_override else mi.mesh.surface_get_material(0)
		mi.mesh = st.commit()
		if mat and not mi.material_override: mi.material_override = mat
	var grow := hole.grow(0.35)
	for n in top.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := n as MultiMeshInstance3D
		if mmi.multimesh == null or not String(mmi.get_path()).contains("Nature"): continue
		var mm := mmi.multimesh
		for k in mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count:
			var t := mm.get_instance_transform(k)
			var w := mmi.global_transform * t.origin
			if grow.has_point(Vector2(w.x, w.z)) and w.y < 1.0:
				mm.set_instance_transform(k, Transform3D(Basis().scaled(Vector3.ONE * 0.0001), t.origin))

func _edicule() -> void:
	# une trémie ouverte dans le trottoir : escalier qui descend vers l'est, murs carrelés, balustrade de fonte peinte,
	# portique « MÉTRO » au-dessus de l'entrée (côté ouest, où l'on se tient), grille pliante à moitié tirée
	var g := edicule
	var x0 := 37.0; var x1 := 40.0; var z0 := 125.0; var z1 := 128.0
	var zc := (z0 + z1) / 2.0
	if G.act2:   # le sol de la ville et le terrain ne sont pas dessinés au-dessus de la trémie
		for n in G.act2.find_children("*", "MeshInstance3D", true, false):
			var sm = (n as MeshInstance3D).material_override
			if sm is ShaderMaterial and sm.shader and (sm.shader.resource_path.ends_with("city.gdshader") or sm.shader.resource_path.ends_with("terrain.gdshader")):
				sm.set_shader_parameter("hole", Vector4(x0, z0, x1, z1))
		_pierce_ground(G.act2, Rect2(x0, z0, x1 - x0, z1 - z0))
	var mb := Mb.new()
	for k in 10:
		var xa := x0 + k * 0.3
		var y := -0.17 * (k + 1)
		mb.flat(xa, z0, xa + 0.3, z1, y, true)
		mb.wall(Vector2(xa, z1), Vector2(xa, z0), y, y, y + 0.17, y + 0.17, Vector3(-1, 0, 0))
	var nose := _plain(Color(0.16, 0.16, 0.15), 0.45, 0.7)
	for k in 10:
		_mi(_boxm(Vector3(0.05, 0.02, z1 - z0)), nose, Vector3(x0 + k * 0.3 + 0.025, -0.17 * (k + 1) + 0.01, zc), Vector3.ZERO, g)
	var tb := Mb.new()
	for zz in [[z0, Vector3(0, 0, 1)], [z1, Vector3(0, 0, -1)]]:
		tb.wall(Vector2(x0, zz[0]), Vector2(x1, zz[0]), -0.17, -1.9, 0.0, 0.0, zz[1])
	tb.wall(Vector2(x1, z0), Vector2(x1, z1), -1.9, -1.9, 0.0, 0.0, Vector3(-1, 0, 0))
	mb.mesh(g, L.MAT.s_quai)
	tb.mesh(g, L.MAT.s_conc)
	# le passage continue sous la rue : du noir au bas de l'escalier
	_mi(QuadMesh.new(), M.hole, Vector3(x1 - 0.01, -1.15, zc), Vector3(0, -PI / 2, 0), g).scale = Vector3(2.2, 1.5, 1)
	# margelle de pierre et balustrade (nord, sud, est)
	var stone := Mat.of("souterrain_margelle")
	for e in [[Vector3((x0 + x1) / 2, 0.04, z0 - 0.15), Vector3(x1 - x0 + 0.6, 0.08, 0.3)], [Vector3((x0 + x1) / 2, 0.04, z1 + 0.15), Vector3(x1 - x0 + 0.6, 0.08, 0.3)],
			[Vector3(x1 + 0.15, 0.04, zc), Vector3(0.3, 0.08, z1 - z0)]]:
		_mi(_boxm(e[1]), stone, e[0], Vector3.ZERO, g)
	var iron := Mat.of("jardin_fer")          # R5 b : fer peint vert, rouillé
	var rails := [[Vector2(x0 - 0.2, z0 - 0.15), Vector2(x1 + 0.15, z0 - 0.15)], [Vector2(x0 - 0.2, z1 + 0.15), Vector2(x1 + 0.15, z1 + 0.15)],
		[Vector2(x1 + 0.15, z0 - 0.15), Vector2(x1 + 0.15, z1 + 0.15)]]
	for r in rails:
		var a: Vector2 = r[0]; var b: Vector2 = r[1]
		var n := int(ceil(a.distance_to(b) / 0.14))
		for k in n + 1:
			var p := a.lerp(b, float(k) / n)
			var post := k % 6 == 0 or k == n
			_mi(_boxm(Vector3(0.05, 1.0, 0.05) if post else Vector3(0.016, 0.86, 0.016)), iron, Vector3(p.x, 0.58 if post else 0.55, p.y), Vector3.ZERO, g)
		for yy in [1.08, 0.14]:
			_pipe(Vector3(a.x, yy, a.y), Vector3(b.x, yy, b.y), 0.028 if yy > 1.0 else 0.018, iron, g)
	# portique au-dessus de l'entrée
	for zz in [z0 - 0.15, z1 + 0.15]:
		_mi(_cyl(0.06, 2.9, 10), iron, Vector3(x0 - 0.2, 1.45, zz), Vector3.ZERO, g)
	var sign_m := _plain(Color("#14316e"), 0.5)
	_mi(_boxm(Vector3(0.12, 0.55, z1 - z0 + 0.5)), sign_m, Vector3(x0 - 0.2, 2.95, zc), Vector3.ZERO, g)
	_mi(_boxm(Vector3(0.14, 0.04, z1 - z0 + 0.56)), iron, Vector3(x0 - 0.2, 3.24, zc), Vector3.ZERO, g)
	_mi(_boxm(Vector3(0.14, 0.04, z1 - z0 + 0.56)), iron, Vector3(x0 - 0.2, 2.66, zc), Vector3.ZERO, g)
	_text("MÉTRO  ·  LIGNE 4", 70, Color(0.95, 0.95, 0.92), Vector3(x0 - 0.27, 3.0, zc), -PI / 2, 0.0, g)
	_text("Bellevigne", 40, Color(0.95, 0.95, 0.92), Vector3(x0 - 0.27, 2.82, zc), -PI / 2, 0.0, g)
	_text("MÉTRO  ·  LIGNE 4", 70, Color(0.95, 0.95, 0.92), Vector3(x0 - 0.13, 3.0, zc), PI / 2, 0.0, g)
	# grille pliante à moitié tirée en travers de l'entrée
	for k in 9:
		var zz := z0 + 0.05 + k * 0.15
		_mi(_boxm(Vector3(0.02, 1.0, 0.02)), M.rust_dark, Vector3(x0 + 0.03, 0.33, zz), Vector3.ZERO, g)
		if k < 8:
			_mi(_boxm(Vector3(0.012, 0.012, 0.2)), M.rust_dark, Vector3(x0 + 0.03, 0.62, zz + 0.075), Vector3(0.7 if k % 2 else -0.7, 0, 0), g)
			_mi(_boxm(Vector3(0.012, 0.012, 0.2)), M.rust_dark, Vector3(x0 + 0.03, 0.08, zz + 0.075), Vector3(-0.7 if k % 2 else 0.7, 0, 0), g)
	# l'avis d'évacuation collé sur la balustrade sud, côté rue ; potelets
	_panel(_img("res://assets/souterrain/affiche_4.jpg", 0.85), 0.7, 0.52, Vector3(38.6, 0.62, z1 + 0.19), 0.0, null, g)
	for z in [z0 - 0.7, z1 + 0.7]:
		_mi(_cyl(0.05, 1.0, 10), M.steel, Vector3(x0 - 0.9, 0.5, z), Vector3.ZERO, g)
	for mi in g.find_children("*", "GeometryInstance3D", true, false):
		mi.layers = 1 | 1024


# ------------------------------------------------------------------ 4. chaque image
func reset() -> void:
	under = false

func tick(dt: float, _now: float) -> void:
	_t += dt
	var P = G.player
	var z := Grid.zone_at(P.x, P.z)
	var now_under := SOUS.has(z)
	if now_under != under:
		under = now_under
		for n in [G.act2, G.batiments, G.campagne]:
			if n: n.visible = not under
	root.visible = under or show_all
	if under and G.shop and not G.shop.zone_open(z):
		G.shop.zones[z] = true
		G.zone_opened.emit(z)
	# ambiances
	var we := -6.0 if z == "egouts" else -80.0
	var wm := -5.0 if z == "metro" else -80.0
	for e in [[amb_e, we], [amb_m, wm]]:
		var a: AudioStreamPlayer = e[0]
		if a.stream == null: continue
		a.volume_db = lerpf(a.volume_db, e[1], minf(1.0, dt * 2.0))
		if a.volume_db > -70.0 and not a.playing: a.play()
		elif a.volume_db <= -70.0 and a.playing: a.stop()
	if not root.visible: return
	if under:
		_drip_t -= dt
		if _drip_t <= 0.0:
			_drip_t = randf_range(1.5, 5.0)
			var a := randf() * TAU
			Sfx.play3d("goutte", Vector3(P.x + sin(a) * randf_range(2, 8), 2.5, P.z + cos(a) * randf_range(2, 8)), -6.0)
	for w in water:
		var m: StandardMaterial3D = w[0]
		m.uv1_offset += w[1] * dt
	for e in mist:
		var mi: MeshInstance3D = e[0]
		var p0: Vector3 = e[1]
		mi.position = p0 + Vector3(sin(_t * 0.13 + e[2]) * 0.6, sin(_t * 0.21 + e[2] * 2.0) * 0.25, cos(_t * 0.11 + e[2]) * 0.5)
	for l in lights:
		var lt: Light3D = l[0]
		var on := 1.0
		match l[2]:
			"flick":
				var s := sin(_t * 23.0 + l[5]) + sin(_t * 7.3 + l[5] * 2.0) + sin(_t * 1.7 + l[5])
				on = 0.0 if s > 1.6 else (0.35 if s > 1.1 else 1.0)
			"dim":
				on = 0.82 + 0.18 * sin(_t * 1.3 + l[5]) * sin(_t * 0.7 + l[5])
		lt.light_energy = l[1] * on
		if l[3]: (l[3] as StandardMaterial3D).emission_energy_multiplier = l[4] * on

func interact() -> Variant:
	var P = G.player
	var me := Vector2(P.x, P.z)
	for lk in LINKS:
		if me.distance_to(lk[0]) < lk[1]:
			if lk == LINKS[0] and G.quetes and not G.quetes.plan:
				var no := "Plaque scellée par la police : la clé est au commissariat"
				return {"text": func(): return G.shop.key() + "  " + no, "use": _deny.bind(no)}
			var txt: String = lk[2]
			var to: Vector3 = lk[3]
			return {"text": func(): return G.shop.key() + "  " + txt, "use": go.bind(to)}
	for d in DENY:
		if me.distance_to(d[0]) < d[1]:
			var txt2: String = d[2]
			return {"text": func(): return G.shop.key() + "  " + txt2, "use": _deny.bind(txt2)}
	return null

func _deny(txt: String) -> void:
	Sfx.play("deny", -4.0)
	G.say(txt, Color("#e0a050"))

## Passer d'un monde à l'autre : fondu au noir, on se retrouve à l'autre bout.
func go(to: Vector3) -> void:
	Sfx.play("clunk", -6.0)
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.3)
	tw.tween_callback(_jump.bind(to))
	tw.tween_interval(0.25)
	tw.tween_property(fade, "color:a", 0.0, 0.5)

func _jump(to: Vector3) -> void:
	var P = G.player
	P.x = to.x; P.z = to.y; P.yaw = to.z; P.pitch = 0.0; P.vx = 0.0; P.vz = 0.0
	Grid.flow_now(P.x, P.z)
	tick(0.0, 0.0)
