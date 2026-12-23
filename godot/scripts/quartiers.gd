class_name Quartiers
extends Node3D
## Les quartiers autour du bourg : Résidences et Bois des Pins (avec le mini-golf) à l'ouest, Centre-ville (bijouterie,
## horlogerie), Gare et Industrie à l'est, Secteur militaire au sud. On y passe par cinq brèches du cordon.
## Tout vient de tools/quartiers.py (assets/quartiers, data/quartiers.json) : les bâtiments par morceaux de 64 m, les
## meubles et les voitures (catalogue), les obstacles au centimètre (Grid.add_mince), les points de fouille.

const ZONE := Rect2(-197.0, -85.0, 450.0, 400.0)          # tout, le bourg compris
const BOURG := Rect2(-76.0, -85.0, 208.0, 277.0)          # le complexe et le bourg : pas ici
const LAYER_OUT := 1024
const SOL := [0.0, -0.02, -0.02, 0.012, 0.085, 0.0, -0.01] # hauteur de chaque sorte de sol (tools/quartiers.py)
## les passages ouverts dans le grillage de l'armée : x0, x1, z0, z1
const BRECHES := [[-39.0, -36.8, 20.5, 29.5], [-39.0, -36.8, 79.5, 88.6], [92.8, 95.0, 20.5, 29.5], [92.8, 95.0, 79.5, 88.6], [24.9, 34.0, 149.8, 152.0]]
const GOLF := Vector2(-169.0, -53.0)
const VITRINES := [Vector2(231.3, 99.3), Vector2(231.3, 102.9), Vector2(238.7, 99.3), Vector2(238.7, 102.9)]      # les vitrines de la bijouterie
const COFFRE := "q6_26_3"                                 # le coffre du bijoutier
const LOIN := 130.0

static var _d := {}
static var _sol: PackedByteArray
static var _sw := 0
static var _sh := 0

static func data() -> Dictionary:
	if _d.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/quartiers.json"))
		_d = j if j is Dictionary else {}
		if not _d.is_empty():
			_place_club()
			_monter()
		var t: Texture2D = load("res://assets/quartiers_sol.png")
		if t:
			var im := t.get_image()
			if im.is_compressed(): im.decompress()
			im.convert(Image.FORMAT_L8)
			_sol = im.get_data(); _sw = im.get_width(); _sh = im.get_height()
	return _d

## Le clubhouse (club.gd) prend la place d'un pin et de quelques touffes, au nord du mini-golf.
static func _place_club() -> void:
	_d.arbres = _d.arbres.filter(func(a): return not Club.dans(a[0], a[1], 2.2))
	_d.rects = _d.rects.filter(func(r): return not Club.dans((r[0] + r[2]) * 0.5, (r[1] + r[3]) * 0.5, 2.2) or r[2] - r[0] > 3.0)
	for v in VITRINES: _d.rects.append([v.x - 0.75, v.y - 0.33, v.x + 0.75, v.y + 0.33, 1.0])
	_d.rects.append([GOLF.x - 0.2, GOLF.y - 8.0, GOLF.x + 2.2, GOLF.y - 6.0, 3.0])          # le moulin du mini-golf
	for m in _d.multiples: m[1] = m[1].filter(func(t): return not Club.dans(t[9], t[11], 0.4) and not Bowling.dans(t[9], t[11], 0.5) and not (t[9] > 163.0 and t[9] < 167.7 and t[11] > 53.0 and t[11] < 59.0))      # le bowling et son allée

## Ce qui est posé dans le bois monte avec la colline (relief.gd) ; une voiture prend la pente de la route.
static func _monter() -> void:
	for p in _d.poses: _monte(p[1], true)
	for m in _d.multiples:
		for t in m[1]: _monte(t, true)

static func _monte(t: Array, penche: bool) -> void:
	var y := Relief.h(t[9], t[11])
	if y <= 0.0: return
	t[10] += y
	var b := Relief.pente(t[9], t[11])
	if penche and b != Basis():
		for k in [0, 3, 6]:
			var v: Vector3 = b * Vector3(t[k], t[k + 1], t[k + 2])
			t[k] = v.x; t[k + 1] = v.y; t[k + 2] = v.z

static func contient(x: float, z: float) -> bool:
	if Relief.monde: return false
	return ZONE.has_point(Vector2(x, z)) and not BOURG.has_point(Vector2(x, z))

static func breche(x: float, z: float) -> bool:
	for b in BRECHES:
		if x >= b[0] and x <= b[1] and z >= b[2] and z <= b[3]: return true
	return false

## Sorte de sol : 0 bâtiment, 1 herbe, 2 sous-bois, 3 route, 4 trottoir, 5 cour, 6 terre.
static func sorte(x: float, z: float) -> int:
	data()
	var i := int((x - ZONE.position.x) * 2.0)
	var j := int((z - ZONE.position.y) * 2.0)
	if i < 0 or j < 0 or i >= _sw or j >= _sh: return 1
	return _sol[j * _sw + i]

static func floor_y(x: float, z: float) -> float:
	var r := Relief.h(x, z)
	if z < Club.ZT and Club.dans(x, z): return Club.H + r
	if Bowling.dans(x, z): return Bowling.sol(x, z)
	var a := SOL[sorte(x - 0.12, z - 0.12)] as float
	var b := SOL[sorte(x + 0.12, z - 0.12)] as float
	var c := SOL[sorte(x - 0.12, z + 0.12)] as float
	var d := SOL[sorte(x + 0.12, z + 0.12)] as float
	return (a + b + c + d) * 0.25 + r

## Le nom du quartier (ou du lieu tout proche) ; "" dans le bourg.
static func nom(x: float, z: float) -> String:
	if not contient(x, z): return ""
	if Club.dans(x, z, 1.5): return "Clubhouse"
	if Bowling.dans(x, z, 3.0): return "Le Cosmos"
	for l in data().get("lieux", []):
		if Vector2(x - l[1], z - l[2]).length() < 16.0: return l[0]
	for q in data().get("zones", []):
		if x >= q[1] and z >= q[2] and x < q[3] and z < q[4]: return q[0]
	return ""

# ------------------------------------------------------------------ la grille (après tous les autres stamp)
static func stamp() -> void:
	for z in range(int(ZONE.position.y), int(ZONE.end.y)):
		for x in range(int(ZONE.position.x), int(ZONE.end.x)):
			if x >= -76 and x < 132 and z < 192: continue
			var c := Grid.cell_at(x + 0.5, z + 0.5)
			if c < 0: continue
			Grid.zone_of[c] = "ville"
			Grid.solid[c] = 0.0
			Grid.ceil[c] = 0.0
			Grid.post.erase(c)
	for r in data().get("rects", []):
		Grid.add_mince(r[0], r[1], r[2], r[3], r[4], int(r[5]) if r.size() > 5 else 0)
	# les maisons du bourg qui dépassent dans les quartiers
	for h in Maisons.plan():
		for b in h.b:
			if b[0] < BOURG.position.x or b[2] > BOURG.end.x or b[3] > BOURG.end.y:
				Grid.add_mince(b[0], b[1], b[2], b[3], 5.0)
	# le barrage de l'avenue tient aussi hors du cordon : clôture de l'armée du grillage jusqu'au mur des quartiers
	for s in CLOTURES: Grid.add_mince(s[0], s[1] - 0.1, s[2], s[1] + 0.1, 2.2, 1)
	Club.stamp()
	Bowling.stamp()
	Boites.stamp()
	Hauteurs.stamp()
	Feux.stamp()
	# les murs qu'on voyait mais qu'on traversait (tools/passe_murs.gd, --traverse --ecrire)
	if FileAccess.file_exists("res://data/bouche.json") and not "--ecrire" in OS.get_cmdline_user_args():
		for r in JSON.parse_string(FileAccess.get_file_as_string("res://data/bouche.json")).rects: Grid._mince(r[0], r[1], r[2], r[3], 2.4, -1)
	Grid.finir_minces()

## x0, z, x1 : la clôture qui prolonge le barrage fermé (z = 116,5) à l'ouest et à l'est
const CLOTURES := [[-76.0, 119.0, -38.0], [94.0, 119.0, 132.0]]

# ------------------------------------------------------------------ construction
var L: Node3D
var _mats := {}
var _golf: Dictionary = {}
var _balle: MeshInstance3D
var dits := {}
var dedans := ""                       # quartier où est le joueur
var _nom_t := 0.0
var foyers: Array = []                 # groupes de morts : {p, n, on, tues, list}
var ferme := true                      # la vitrine du coffre du bijoutier

const SOLS := ["quartier_herbe", "quartier_sousbois", "quartier_terre", "quartier_asphalte"]
## Un seul matériau pour les quatre sols : il les fond l'un dans l'autre (shaders/sol_quartier.gdshader).
func _mat_sols() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/sol_quartier.gdshader")
	m.set_shader_parameter("carte", load("res://assets/quartiers_fondu.png"))
	m.set_shader_parameter("zone", Vector4(ZONE.position.x, ZONE.position.y, ZONE.size.x, ZONE.size.y))
	m.set_shader_parameter("bruit", L.NOISE)
	m.set_shader_parameter("ech", Vector4(1.0 / 2.0, 1.0 / 3.0, 1.0 / 2.5, 1.0 / 3.0))
	for i in 4:
		var d: Dictionary = data().matieres[SOLS[i]]
		m.set_shader_parameter("c%d" % i, load(d.bc))
		m.set_shader_parameter("n%d" % i, load(d.n))
		m.set_shader_parameter("t%d" % i, Vector3(d.teinte[0], d.teinte[1], d.teinte[2]))
	return m

func _mat(n: String) -> Material:
	if _mats.has(n): return _mats[n]
	if n in SOLS:
		var sm := _mat_sols()
		for k in SOLS: _mats[k] = sm
		return sm
	var m := StandardMaterial3D.new()
	var d: Dictionary = data().matieres.get(n, {})
	if d.is_empty():
		_mats[n] = m
		return m
	var t: Array = d.teinte
	if n == "quartier_vitre":
		_mats[n] = Vitres.verre(Color(t[0], t[1], t[2]).linear_to_srgb(), d.get("rug", 0.08), d.get("metal", 0.0), load(d.bc))
		return _mats[n]
	m.albedo_color = Color(t[0], t[1], t[2]).linear_to_srgb()
	m.roughness = d.get("rug", 0.8)
	m.metallic = d.get("metal", 0.0)
	if d.has("bc"): m.albedo_texture = load(d.bc)
	if d.has("n"):
		m.normal_enabled = true
		m.normal_texture = load(d.n)
	if d.has("orm"):
		var o: Texture2D = load(d.orm)
		m.roughness_texture = o; m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.ao_enabled = true; m.ao_texture = o; m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED; m.ao_light_affect = 0.4
		if m.metallic > 0.0:
			m.metallic_texture = o; m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	m.uv1_scale = Vector3.ONE * float(d.get("ech", 1.0))
	if d.get("double", 0): m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if d.get("sommets", 0): m.vertex_color_use_as_albedo = true
	if d.get("masque", 0):
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.4
	if d.has("emission"):
		var e = d.emission
		m.emission_enabled = true
		m.emission = Color(e[0], e[1], e[2]) if e is Array else m.albedo_color
		m.emission_energy_multiplier = 1.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if n in ["maison_brique", "maison_enduit", "maison_enduit_jaune", "maison_enduit_use", "maison_bardage", "maison_planches", "maison_soubassement", "maison_tuiles", "maison_ardoise", "ville_beton"] or n.begins_with("quartier_tole"):
		_mats[n] = Bourg.facade(m, 0.8 if n.begins_with("quartier_tole") else 1.0, 2.2 if n == "maison_soubassement" else 1.0)
		return _mats[n]
	_mats[n] = m
	return m

static func _tr(a: Array, k := 0) -> Transform3D:
	return Transform3D(Basis(Vector3(a[k], a[k + 1], a[k + 2]), Vector3(a[k + 3], a[k + 4], a[k + 5]), Vector3(a[k + 6], a[k + 7], a[k + 8])), Vector3(a[k + 9], a[k + 10], a[k + 11]))

func _habille(n: Node) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var me: Mesh = mi.mesh
		for s in me.get_surface_count():
			var m := me.surface_get_material(s)
			if m and m.resource_name.begins_with("ZM_"):
				Mat.retenir.append(m)
				me.surface_set_material(s, _mat(m.resource_name.substr(3)))

func build(level: Node3D, quality: int) -> void:
	L = level
	var D := data()
	if D.is_empty(): return
	for id in D.morceaux:
		var ps: PackedScene = load("res://assets/quartiers/%s.glb" % id)
		if ps == null: continue
		var g := ps.instantiate() as Node3D
		_habille(g)
		add_child(g)
		for mi in g.find_children("*", "MeshInstance3D", true, false):
			mi.visibility_range_end = [150.0, 200.0, 260.0, 340.0][clampi(quality, 0, 3)]
	_objets(D)
	_herbes(D, quality)
	_pins(D)
	_raccords()
	G.club = Club.new()
	G.club.name = "Club"
	G.club.position.y = Relief.HAUT
	add_child(G.club)
	G.club.build()
	G.bowling = Bowling.new()
	G.bowling.name = "Bowling"
	add_child(G.bowling)
	G.bowling.build()
	for l in D.lumieres:
		var o := OmniLight3D.new()
		o.position = Vector3(l[0][0], l[0][1], l[0][2])
		o.light_color = Color(l[1][0], l[1][1], l[1][2])
		o.light_energy = float(l[2]) * 1.6; o.omni_range = l[3]
		o.distance_fade_enabled = true; o.distance_fade_begin = 30.0; o.distance_fade_length = 10.0
		add_child(o)
	for gi in find_children("*", "GeometryInstance3D", true, false): gi.layers = 1 | LAYER_OUT
	_balle = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.0215; sm.height = 0.043; sm.radial_segments = 24; sm.rings = 12
	_balle.mesh = sm
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.93, 0.93, 0.9); bm.roughness = 0.3
	_balle.material_override = bm
	add_child(_balle)
	if Cat.has("golf/balle"):
		var lb := []
		for m in Modeles.mailles("golf/balle"): lb.append([m[0], Transform3D(Basis(), Vector3(0, -0.0215, 0)) * m[1]])
		_balle.mesh = Modeles.fondre(lb); _balle.material_override = null       # la vraie balle à alvéoles (Sketchfab)
	_mini_golf()
	_bijoux()
	_plan_foyers(quality)
	_plan_rondes(quality)
	reset()

## Le mini-golf garni de vrais modèles (Sketchfab) : moulin, flamants, putters.
func _mini_golf() -> void:
	var lots := {"golf/moulin": [], "golf/flamant": [], "golf/putter": []}
	for dz in [-14.0, 0.0, 14.0]:
		var c := Vector3(GOLF.x, 0, GOLF.y + dz)
		for f in [[4.0, 3.9, 0.6], [4.7, 4.3, 2.2], [-5.5, -3.9, -0.8]]: lots["golf/flamant"].append(Transform3D(Modeles.tourne(f[2] + dz, 0.9), c + Vector3(f[0], 0, f[1])))
	lots["golf/moulin"].append(Transform3D(Modeles.tourne(-0.5, 1.25), Vector3(GOLF.x + 1.0, 0, GOLF.y - 7.0)))
	lots["golf/putter"].append(Transform3D(Basis(Vector3.UP, 0.4) * Basis(Vector3.RIGHT, PI / 2.0), Vector3(GOLF.x - 9.0, 0.03, GOLF.y + 3.6)))
	for id in lots:                                          # posés sur la colline
		for i in lots[id].size(): lots[id][i].origin.y += Relief.h(lots[id][i].origin.x, lots[id][i].origin.z)
		if Cat.has(id): Modeles.multi(self, id, lots[id], {"vis": 110.0 if id == "golf/moulin" else 60.0})

## Les vitrines de la bijouterie (Sketchfab), avec ce que les pillards ont laissé dessus.
func _bijoux() -> void:
	var lots := {"bijou/vitrine": [], "bijou/collier": [], "bijou/bagues": []}
	for i in VITRINES.size():
		var v: Vector2 = VITRINES[i]; var c := Vector3(v.x, 0.0, v.y)
		lots["bijou/vitrine"].append(Transform3D(Modeles.tourne(PI if v.y < 101.0 else 0.0), c))
		for k in 2: lots["bijou/collier"].append(Transform3D(Basis(Vector3.UP, i * 1.7 + k) * Basis(Vector3.RIGHT, -PI / 2.0), c + Vector3(-0.35 + 0.62 * k, 1.008, 0.1 - 0.12 * k)))
		for k in 5: lots["bijou/bagues"].append(Transform3D(Modeles.tourne(i + k * 1.3), c + Vector3(-0.1 + 0.075 * k, 1.0, -0.17 + 0.05 * (k % 2))))
	for id in lots:
		if Cat.has(id): Modeles.multi(self, id, lots[id], {"vis": 60.0 if id == "bijou/vitrine" else 14.0, "ombre": id == "bijou/vitrine"})

func _lot(mesh: Mesh, tr: Array, fin: float, ombre := true, detail := 1.0) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = tr.size()
	for i in tr.size(): mm.set_instance_transform(i, tr[i])
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.lod_bias = detail
	n.visibility_range_end = fin
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if ombre else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)

## Meubles, voitures, lampadaires : un lot par modèle et par carré de 64 m.
func _objets(D: Dictionary) -> void:
	var par := {}
	for p in D.poses:
		var t := _tr(p[1])
		var k := "%s|%d|%d" % [p[0], floori(t.origin.x / 64.0), floori(t.origin.z / 64.0)]
		if not par.has(k): par[k] = []
		par[k].append(t)
	var pieces := {}
	for k in par:
		var id: String = k.split("|")[0]
		if not pieces.has(id):
			pieces[id] = []
			var ps: PackedScene = Cat.scene(id)
			if ps:
				var r := ps.instantiate() as Node3D
				var bb: AABB = L.aabb_of(r)
				for mi in r.find_children("*", "MeshInstance3D", true, false):
					var me: Mesh = mi.mesh
					if mi.get_surface_override_material_count() > 0:
						for s in me.get_surface_count():
							var ov: Material = mi.get_surface_override_material(s)
							if ov: me.surface_set_material(s, ov)
					pieces[id].append([me, L._rel(r, mi), bb.size.length()])
				r.free()
		for pc in pieces[id]:
			var tr := []
			for t in par[k]: tr.append(t * pc[1])
			_lot(pc[0], tr, clampf(float(pc[2]) * 38.0, 38.0, 170.0), pc[2] > 0.5)

## Les touffes d'herbe : le même brin et le même shader que dans le bourg (vent, touffes sèches).
func _touffes(D: Dictionary, quality: int) -> void:
	if quality <= 0: return
	var far := 60.0
	var gm: ArrayMesh = G.act2.nature._grass_mesh()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/herbe.gdshader")
	mat.set_shader_parameter("atlas", load("res://assets/nature/herbe_col.webp"))
	mat.set_shader_parameter("fade_far", far)
	gm.surface_set_material(0, mat)
	var rng := RandomNumberGenerator.new(); rng.seed = 41
	var par := {}
	for m in D.multiples:
		if not String(m[0]).begins_with("herbe"): continue
		for a in m[1]:
			var t := _tr(a)
			t.basis = t.basis * rng.randf_range(0.55, 0.9)
			var k := Vector2i(floori(t.origin.x / 24.0), floori(t.origin.z / 24.0))
			if not par.has(k): par[k] = []
			par[k].append(t)
	for k in par:
		var c := Vector3((k.x + 0.5) * 24.0, 0.0, (k.y + 0.5) * 24.0)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = gm
		mm.instance_count = par[k].size()
		for i in par[k].size():
			var t: Transform3D = par[k][i]
			t.origin -= c
			mm.set_instance_transform(i, t)
			mm.set_instance_custom_data(i, Color((rng.randi() % 4) / 4.0, rng.randf_range(0.1, 0.7), 0.0, 0.0))
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm; n.position = c
		n.visibility_range_end = far + 18.0
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)

func _herbes(D: Dictionary, quality: int) -> void:
	_touffes(D, quality)
	for m in D.multiples:
		var herbe: bool = String(m[0]).begins_with("herbe")
		if herbe: continue
		var ps: PackedScene = load("res://assets/quartiers/%s.glb" % m[0])
		if ps == null: continue
		var r := ps.instantiate() as Node3D
		_habille(r)
		var par := {}
		for a in m[1]:
			var t := _tr(a)
			var k := Vector2i(floori(t.origin.x / 48.0), floori(t.origin.z / 48.0))
			if not par.has(k): par[k] = []
			par[k].append(t)
		for mi in r.find_children("*", "MeshInstance3D", true, false):
			var rel: Transform3D = L._rel(r, mi)
			for k in par:
				var tr := []
				for t in par[k]: tr.append(t * rel)
				_lot(mi.mesh, tr, 60.0 if herbe else 45.0, false)
		r.free()

func _pins(D: Dictionary) -> void:
	var nat = G.act2.nature
	var rng := RandomNumberGenerator.new(); rng.seed = 77
	var par := {}
	for a in D.arbres:
		var id: String = ["sapin", "sapin", "sapin2", "pin"][rng.randi() % 4]
		var h: float = a[2] * 1.25
		var t := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(h, h, h) * Vector3(rng.randf_range(0.9, 1.1), 1.0, rng.randf_range(0.9, 1.1))), Vector3(a[0], -0.1 + Relief.h(a[0], a[1]), a[1]))
		var k := "%s|%d|%d" % [id, floori(a[0] / 96.0), floori(a[1] / 96.0)]
		if not par.has(k): par[k] = []
		par[k].append(t)
	for k in par:
		var mr: Array = nat._tree_mesh(k.split("|")[0])
		var tr := []
		for t in par[k]: tr.append(t * mr[1])
		_lot(mr[0], tr, 320.0, true, 60.0 if k.begins_with("pin|") else 6.0)      # la simplification automatique leur enlevait les branches : cimes flottantes

## Où le bourg touche les quartiers : une bordure de béton au bord des trottoirs, des dalles sous les maisons isolées,
## la clôture qui prolonge le barrage.
func _raccords() -> void:
	var bord := Mat.of("rue_bordure")
	var beton := Mat.of("ville_beton")
	var bx := func(s: Vector3, p: Vector3, m: Material) -> void:
		var mi := MeshInstance3D.new()
		mi.mesh = Bloc.box(s, 0.01)
		mi.material_override = m
		mi.position = p
		mi.visibility_range_end = 120.0
		add_child(mi)
	for x in [BOURG.position.x, BOURG.end.x]:
		var z0 := 17.0
		for a in [25.0, 85.0, 145.0, 198.0]:
			var z1: float = a - 6.0
			var n := maxi(1, ceili((z1 - z0) / 12.0))
			for k in n: bx.call(Vector3(0.16, 0.2, (z1 - z0) / n), Vector3(x, 0.03, z0 + (k + 0.5) * (z1 - z0) / n), bord)
			z0 = a + 6.0
	var x0 := BOURG.position.x
	for a in [-31.0, 29.0, 89.0, 138.0]:
		var x1: float = a - 6.0
		var n := maxi(1, ceili((x1 - x0) / 12.0))
		for k in n: bx.call(Vector3((x1 - x0) / n, 0.2, 0.16), Vector3(x0 + (k + 0.5) * (x1 - x0) / n, 0.03, BOURG.end.y), bord)
		x0 = a + 6.0
	for h in Maisons.plan():
		for b in h.b:
			if b[0] < BOURG.position.x or b[2] > BOURG.end.x or b[3] > BOURG.end.y:
				bx.call(Vector3(b[2] - b[0] + 1.6, 0.3, b[3] - b[1] + 1.6), Vector3((b[0] + b[2]) * 0.5, Rues.H - 0.155, (b[1] + b[3]) * 0.5), beton)
	var ps: PackedScene = Cat.scene("ph/modular_chainlink_fence") if Cat.has("ph/modular_chainlink_fence") else null
	var tole := Mat.of("complexe_metal")
	for c in CLOTURES:
		var x: float = c[0]
		while x < c[2] - 0.1:
			bx.call(Vector3(1.9, 2.1, 0.05), Vector3(x + 1.0, 1.15, c[1]), tole)
			bx.call(Vector3(0.08, 2.4, 0.08), Vector3(x, 1.2, c[1]), tole)
			x += 2.0

# ------------------------------------------------------------------ les morts des quartiers
## Des groupes de quelques errants partout, posés quand on approche et rangés quand on s'éloigne : la carte est
## habitée sans coûter plus. Un mort tué ne revient pas.
## Des groupes plus petits (data/reglages.json, « groupes »), jamais vides.
func _moins(n: int) -> int: return maxi(1, roundi(n * float(G.reg("zombies", "groupes"))))

func _plan_foyers(quality: int) -> void:
	foyers.clear()
	var rng := RandomNumberGenerator.new(); rng.seed = 2026
	var n: int = [1, 2, 3, 4][clampi(quality, 0, 3)]
	for j in range(-85, 315, 40):
		for i in range(-197, 253, 40):
			for essai in 12:
				var p := Vector2(i + rng.randf() * 40.0, j + rng.randf() * 40.0)
				if not contient(p.x, p.y) or not Grid.walkable(Grid.cell_at(p.x, p.y)): continue
				if p.distance_to(GOLF) < 14.0: continue
				foyers.append({"p": p, "n": _moins(rng.randi_range(maxi(1, n - 1), n)), "tues": 0, "list": [], "graine": rng.randi()})
				break

	foyers.append({"p": Club.CENTRE + Vector2(0.6, 1.2), "n": _moins(n + 1), "tues": 0, "list": [], "graine": 77, "r": 2.6})      # le conseil du club
	for e in [[145.0, 56.2, n + 2, 4.0], [158.0, 54.0, n, 3.0], [158.0, 42.5, n, 2.5], [144.0, 69.8, n, 2.5]]:      # le Cosmos : joueurs, file d'attente, arcade, salon
		foyers.append({"p": Vector2(e[0], e[1]), "n": _moins(e[2]), "tues": 0, "list": [], "graine": int(e[0] + e[1]), "r": e[3]})
	foyers.append({"p": Vector2(-189.0, -78.0), "n": 1, "tues": 0, "list": [], "graine": 78, "r": 1.0})

## Deux groupes en marche dans les rues : on peut les laisser passer, ou les suivre.
const RONDES := [
	[Vector2(-185, 85), Vector2(-111, 85), Vector2(-111, 25), Vector2(-185, 25), Vector2(-111, 25), Vector2(-111, 85)],
	[Vector2(142, 25), Vector2(171, 25), Vector2(171, 85), Vector2(243, 85), Vector2(171, 85), Vector2(171, 25)],
]
func _plan_rondes(quality: int) -> void:
	for r in RONDES:
		foyers.append({"p": r[0], "n": _moins([2, 3, 4, 5][clampi(quality, 0, 3)]), "tues": 0, "list": [], "graine": 7 + int(r[0].x), "pts": r})

func vivants() -> int:
	var k := 0
	for f in foyers: k += f.list.size()
	return k

func _foyers_tick() -> void:
	if G.mode != "play" or G.t_on("noz"): return
	var me := Vector2(G.player.x, G.player.z)
	for f in foyers:
		for i in range(f.list.size() - 1, -1, -1):
			var zb = f.list[i]
			if not is_instance_valid(zb) or zb.gone: f.list.remove_at(i); f.tues += 1
			elif zb.dead: continue
			elif zb.state == "erre" and Vector2(zb.x, zb.z).distance_to(me) > 95.0 and not G.reseau.pres_ami(zb.x, zb.z, 95.0):
				G.zombies.erase(zb); zb.gone = true; zb.queue_free(); f.list.remove_at(i)
		if not f.list.is_empty() or f.tues >= f.n or f.get("autre", false): continue
		if f.has("pts"):                 # une patrouille : elle arrive par le carrefour qu'on ne voit pas encore
			for q in f.pts:
				if me.distance_to(q) > 34.0 and me.distance_to(q) < 75.0: f.p = q
		var d: float = me.distance_to(f.p)
		if not G.reseau.peupler(f.p): continue
		if d > 70.0 or d < 24.0 or vivants() > [6, 9, 13, 18][clampi(int(G.settings.quality), 0, 3)]: continue
		if d < 45.0 and Grid.line_of_sight(G.camera.global_position, Relief.p(f.p.x, 1.4, f.p.y)): continue
		var rng := RandomNumberGenerator.new(); rng.seed = f.graine
		var Dr = G.director
		for k in f.n - f.tues:
			var q: Vector2 = f.p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, f.get("r", 7.0))
			if not Grid.walkable(Grid.cell_at(q.x, q.y)): q = f.p
			var st: Dictionary = Dr.zombie_stats(Dr.curves(maxf(Dr.level, 3.0), G.md()), G.md())
			st.erre = true
			st.yaw = rng.randf() * TAU
			st.pose = ["", "", "", "mur", "corps"][rng.randi() % 5]
			if f.has("pts"): st.pose = ""
			var zb = Dr.spawn(q.x, q.y, st)
			if f.has("pts") and zb:
				if k == 0: f.ronde = {"pts": f.pts, "i": (f.pts.find(f.p) + 1) % f.pts.size(), "t": 0.0}
				zb.ronde = f.ronde
				zb.rang = Vector2([0.0, 1.3, -1.3, 0.8, -0.9][k % 5], [0.0, 1.1, 0.9, -1.4, -1.6][k % 5])
			f.list.append(zb)
		return                            # un groupe à la fois : pas d'à-coup

## Un point caché, à 22–45 m de marche, pour ceux qui poursuivent (director.gd) : ici, pas de bouches d'égout.
func point_cache() -> Variant:
	var P = G.player
	var cam: Vector3 = G.camera.global_position
	for k in 40:
		var a := randf() * TAU
		var r := randf_range(20.0, 40.0)
		var q := Vector2(P.x + sin(a) * r, P.z + cos(a) * r)
		var wd := Grid.walk_dist(q.x, q.y)
		if wd < 20.0 or wd > 50.0: continue
		if Grid.line_of_sight(cam, Relief.p(q.x, 1.4, q.y)) or Grid.line_of_sight(cam, Relief.p(q.x, 0.4, q.y)): continue
		return {"x": floori(q.x), "z": floori(q.y), "zone": "ville", "debout": true}
	return null

# ------------------------------------------------------------------ le mini-golf : trois trous
func _golf_reset() -> void:
	_golf = {"piste": 0, "coups": 0, "fin": false, "x": -8.6, "y": 0.0, "u": 0.0, "v": 0.0, "reste": 0.0, "force": -1.0, "t": 0.0}
	_pose_balle()

func balle() -> Vector3:
	return Vector3(GOLF.x + _golf.x, 0.0875 + Relief.HAUT, -67.0 + 14.0 * _golf.piste + _golf.y)

func _pose_balle() -> void:
	if _balle: _balle.position = balle()

func roule() -> bool:
	return _golf.u * _golf.u + _golf.v * _golf.v > 0.0001

func frapper(dir: Vector2, v: float) -> bool:
	if roule() or _golf.fin or v <= 0.0 or dir.length() < 0.01: return false
	dir = dir.normalized()
	_golf.u = dir.x * v; _golf.v = dir.y * v
	_golf.coups += 1
	return true

func _butoir(avant: float, a: float, bas: float, haut: float) -> void:
	if _golf.y < bas or _golf.y > haut or (avant - a) * (_golf.x - a) > 0.0: return
	_golf.x = a - signf(_golf.u) * 0.09
	_golf.u *= -0.6
	Sfx.play3d("tick", balle(), -14.0)

func _golf_tick(dt: float) -> void:
	if not roule(): return
	_golf.reste += dt
	var h := 1.0 / 120.0
	var piste: int = _golf.piste
	while _golf.reste >= h and roule():
		_golf.reste -= h
		var avant: float = _golf.x
		_golf.x += _golf.u * h; _golf.y += _golf.v * h
		if absf(_golf.x) > 9.86: _golf.x = signf(_golf.x) * 9.86; _golf.u *= -0.71; Sfx.play3d("tick", balle(), -14.0)
		if absf(_golf.y) > 2.86: _golf.y = signf(_golf.y) * 2.86; _golf.v *= -0.71; Sfx.play3d("tick", balle(), -14.0)
		if _golf.piste == 1: _butoir(avant, 0.0, -0.85, 2.95)
		if _golf.piste == 2:
			_butoir(avant, -3.0, -2.95, 0.35)
			_butoir(avant, 3.0, -0.35, 2.95)
		var s := sqrt(_golf.u * _golf.u + _golf.v * _golf.v)
		if Vector2(_golf.x - 8.6, _golf.y).length() < 0.22 and s < 3.6:
			if _golf.piste == 2: _golf.fin = true
			else: _golf.piste += 1
			_golf.x = -8.6; _golf.y = 0.0; _golf.u = 0.0; _golf.v = 0.0
			break
		var k := 0.0 if s <= 1.8 * h else 1.0 - 1.8 * h / s
		_golf.u *= k; _golf.v *= k
	_pose_balle()
	if _golf.fin:
		G.say("PARCOURS TERMINÉ · %d COUPS" % _golf.coups, Color("#e8d8a8"))
		_dire("golf_2")
	elif piste != _golf.piste:
		Sfx.play("pickup", -8.0)
		G.say("DANS LE TROU · DÉPART DU TROU %d À CÔTÉ" % (_golf.piste + 1), Color("#e8d8a8"))
		_dire("golf_2")

func _coup() -> void:
	if _golf.fin:
		_golf_reset()
		return
	if _golf.force < 0.0:
		_golf.force = 0.0; _golf.t = 0.0
		return
	var P = G.player
	if frapper(Vector2(-sin(P.yaw), -cos(P.yaw)), 1.2 + 7.0 * float(_golf.force)): Sfx.play3d("tick", balle(), -4.0)
	_golf.force = -1.0

func _texte_golf() -> String:
	var k: String = "X" if G.inp.dev == "pad" else G.key_name("utiliser")
	if _golf.fin: return "[b]%s[/b]  Rejouer au mini-golf (%d coups)" % [k, _golf.coups]
	if _golf.force < 0.0: return "[b]%s[/b]  Jouer · trou %d sur 3 · %d coups" % [k, _golf.piste + 1, _golf.coups]
	var n := int(round(float(_golf.force) * 10.0))
	return "[b]%s[/b]  Frapper   %s%s" % [k, "█".repeat(n), "░".repeat(10 - n)]

func interact() -> Variant:
	if dedans == "" or _golf.is_empty() or roule(): return null
	var b := balle()
	if Vector2(G.player.x - b.x, G.player.z - b.z).length() > 2.2:
		_golf.force = -1.0
		return null
	return {"text": _texte_golf, "use": _coup, "id": "golf"}

# ------------------------------------------------------------------ chaque image
func _dire(id: String) -> void:
	if dits.has(id) or G.radio == null: return
	dits[id] = true
	G.radio.say(id)

func tick(dt: float) -> void:
	if G.player == null: return
	_nom_t -= dt
	_golf_tick(dt)
	if not _golf.is_empty() and _golf.force >= 0.0:
		_golf.t += dt
		_golf.force = 0.5 - 0.5 * cos(_golf.t * 2.6)
	if _nom_t > 0.0: return
	_nom_t = 0.4
	var P = G.player
	var n := nom(P.x, P.z)
	if n != dedans:
		dedans = n
		if n != "" and G.hud and G.mode == "play": G.hud.lieu(n)
	if G.mode == "play":
		if n == "Mini-golf": _dire("golf_1")
		elif n == "Bijouterie": _dire("bijou_1")
	_foyers_tick()

func reset() -> void:
	dits = {}; dedans = ""
	for f in foyers: f.tues = 0; f.list = []
	_golf_reset()

func state() -> Dictionary:
	var t := []
	for f in foyers: t.append(f.tues)
	return {"dits": dits.keys(), "golf": [_golf.piste, _golf.coups, _golf.fin], "tues": t}

func restore(d) -> void:
	reset()
	if not d is Dictionary: return
	for k in d.get("dits", []): dits[String(k)] = true
	var g: Array = d.get("golf", [0, 0, false])
	_golf.piste = clampi(int(g[0]), 0, 2); _golf.coups = int(g[1]); _golf.fin = bool(g[2])
	_pose_balle()
	var t: Array = d.get("tues", [])
	for i in mini(t.size(), foyers.size()): foyers[i].tues = int(t[i])
