class_name AeroMonde
extends Node3D
## Le monde du chapitre 2 : l'aéroport. Mesures en mètres (x vers l'est, z vers le sud), d'après le plan de la maquette
## (maquettes/aeroport) : deux pistes au nord et au sud, deux terminaux face à face, le Satellite à l'ouest, la tour, le
## fret, les hangars, le dépôt des voiturettes au sud-ouest, l'hôtel sur le toit du Terminal 2.
## Ce fichier : les outils communs (matière → AeroBati, objets → MultiMesh, lampes, panneaux) et l'ordre de la
## construction ; chaque lieu a son fichier (aero/lieux/*.gd).

const NIV := 5.2                 # hauteur des halls et des jetées
const HOTEL := 24.0              # premier étage de l'hôtel, sur le toit du Terminal 2
const SAT := Vector2(-470, 0)    # centre du Satellite
const X0 := -1340
const X1 := 1340
const Z0 := -880
const Z1 := 880

var dehors: AeroNiveau
var n: AeroNiveau:               # le niveau en cours de construction
	set(v):
		n = v
		if v: b.groupe = v.nom; d.groupe = v.nom; p.groupe = v.nom
var b := AeroBati.new()          # grands volumes, visibles de loin
var d := AeroBati.new()          # détails (disparaissent au loin)
var p := AeroBati.new()          # petites choses : produits, papiers, affiches (on ne les voit que de près)
var groupes := {}                # niveau → {Gros, Details, Petits, Objets} : ce qui se cache d'un coup
var quais: Array = []            # rideaux de quai déjà posés sur une façade (Vector2) : _facade les laisse libres
var faces: Array = []            # murs intérieurs à habiller (AeroMeubles.habiller)
var niveaux: Array[AeroNiveau] = []
var portes: Array = []           # passages d'un niveau à l'autre
var lampes: Array = []           # {p, c, e, r, spot, vit}
var lots := {}                   # objets posés : id|carré → transformations
var avions: Array = []           # {id, x, z, ry, s, genre}
var butin: Array = []            # endroits à fouiller {x, z, y, k, n}
var corps: Array = []            # morts au sol {id, p, ry}
var infectes: Array = []         # points d'apparition des infectés {x, z, zone, n(iveau)}
var reperes := {}                # lieux nommés (scénario, photos) : nom → Vector3
var chariots: Array = []         # voiturettes : {x, z, ry, etat} (0 = en marche, 1 = batterie vide)
var seuls: PackedStringArray = []   # essais : ne construire que ces lieux
var ascenseurs: Array = []       # {nom, x, z, bas, yb, haut, yh, ry, e1, e2}
var feux: Array = []             # [Vector3, taille]
var vitres: Array = []           # les vitres droites : elles cassent (scripts/vitres.gd)
var alea := RandomNumberGenerator.new()
var _tailles := {}
var _parts := {}

func _init() -> void: alea.seed = 2612

func al(a: float, c: float) -> float: return alea.randf_range(a, c)
func choix(l: Array) -> Variant: return l[alea.randi() % l.size()]

func niveau(nom: String, x0: int, z0: int, x1: int, z1: int, y := 0.0) -> AeroNiveau:
	var v := AeroNiveau.new(nom, x0, z0, x1, z1, y)
	niveaux.append(v)
	return v

func construire(pas: Callable) -> void:
	dehors = niveau("ville", X0, Z0, X1, Z1)
	set_meta("ouvertes", ["B2", "D2", "S04"])
	n = dehors
	for l in [["sol", "Le tarmac et les pistes"], ["terminal", "Les terminaux"], ["satellite", "Le Satellite"], ["hotel", "L'hôtel"], ["dehors", "Les hangars et le fret"], ["depot", "Le dépôt des voiturettes"], ["cabines", "Les avions"], ["quetes", "Les quêtes"]]:
		n = dehors
		if not ResourceLoader.exists("res://scripts/aero/lieux/%s.gd" % l[0]) or (seuls.size() > 0 and l[0] != "sol" and not l[0] in seuls): continue
		var c = load("res://scripts/aero/lieux/%s.gd" % l[0]).new()
		c.batir(self)
		await pas.call(l[1])
	if seuls.is_empty() or "decor" in seuls: AeroMeubles.habiller(self)
	n = dehors
	get_meta("peintre").finir()
	var t0 := Time.get_ticks_msec()
	var g := Node3D.new(); g.name = "Gros"; add_child(g); var ng := b.poser(g, 0.0, 1, true, groupes)
	var dd := Node3D.new(); dd.name = "Details"; add_child(dd); var nd := d.poser(dd, 420.0, 1, true, groupes)
	var pp := Node3D.new(); pp.name = "Petits"; add_child(pp); nd += p.poser(pp, 60.0, 1, false, groupes)
	await pas.call("Les murs")
	_poser_objets()
	await pas.call("Les objets")
	_poser_avions()
	await pas.call("Les avions posés")
	for v in niveaux: v.finir()
	dehors.entrer()
	print("AEROPORT %d + %d maillages, %d + %d faces, %d avions, %d lampes, %d niveaux, fin %d ms" % [ng, nd, b.quads, d.quads, avions.size(), lampes.size(), niveaux.size(), Time.get_ticks_msec() - t0])

# ------------------------------------------------------------------ objets
func taille(id: String) -> AABB:
	if not _tailles.has(id):
		var box := AABB(); var pr := true
		for p in parts(id):
			var bb: AABB = _boite(p[0], p[1])
			box = bb if pr else box.merge(bb); pr = false
		if OS.has_environment("ZB_BOITE"):
			var g := AABB()
			for p in parts(id): g = (p[1] * (p[0] as Mesh).get_aabb()) if g.size == Vector3.ZERO else g.merge(p[1] * (p[0] as Mesh).get_aabb())
			if absf(g.position.y - box.position.y) > 0.02: print("FLOTTAIT %s de %.2f m" % [id, box.position.y - g.position.y])
		_tailles[id] = box
	return _tailles[id]

## La vraie boîte d'un morceau. Un morceau tourné de travers dans son modèle donnerait une boîte trop grande, et l'objet flotterait :
## on mesure alors ses vrais points.
func _boite(me: Mesh, xf: Transform3D) -> AABB:
	var B := xf.basis; var droit := true
	for v in [B.x, B.y, B.z]:
		var a: Vector3 = v.abs(); if a[a.max_axis_index()] < 0.999 * v.length(): droit = false
	if droit: return xf * me.get_aabb()
	var am := ArrayMesh.new()
	for i in me.get_surface_count():
		var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = xf * (me.surface_get_arrays(i)[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		am.add_surface_from_arrays(Mesh.PRIMITIVE_POINTS, arr)
	var b := am.get_aabb()
	return b

## Véhicules rangés de travers dans leur scène d'origine : l'angle qui met leur longueur sur +Z (mesuré pour le chapitre 1, act2.gd),
## et ceux dont les inscriptions ont été refaites en français.
const VEH_YAW := {"ville/police": -39.9, "ville/ambulance": -70.1, "ville/pompiers": -144.95, "ville/coupe": -107.9, "ville/suv": -104.75, "ville/taxi": -141.95,
	"ville/familiale": -39.35, "ville/police_brulee": -14.1, "ville/police_retournee": -0.9, "ville/citadine": -36.75, "ville/compacte": -147.5,
	"ville/berline": 1.6, "ville/tout_terrain": -72.1, "ville/monospace": -73.35, "ville/bus": -181.15}
const FR := {"ville/police": "police_4", "ville/pompiers": "pompiers_4", "ville/bus": "bus_4"}
func _franciser(r: Node3D, t: String) -> void:
	for mi in r.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if m and m.albedo_texture and m.albedo_texture.resource_path.get_file() == t + ".webp": m.albedo_texture = load("res://assets/ville_fr/%s_fr.webp" % t)

## Un modèle à part, que l'on peut déplacer ou prendre (épave que l'on pousse, objet trouvé…) : centré, posé sur son point.
func modele(id: String, s := 1.0, loin := 0.0) -> Node3D:
	var g := Node3D.new(); var t := taille(id); var c := t.position + t.size * 0.5; c.y = t.position.y
	for p in parts(id):
		var mi := MeshInstance3D.new(); mi.mesh = p[0]; mi.transform = Transform3D(Basis().scaled(Vector3.ONE * s), -c * s) * (p[1] as Transform3D)
		for i in (p[2] as Array).size(): if p[2][i]: mi.set_surface_override_material(i, p[2][i])
		if loin > 0.0: mi.visibility_range_end = loin
		g.add_child(mi)
	return g

## Les morceaux d'un modèle : [maillage, place dans le modèle, matières changées].
func parts(id: String) -> Array:
	if not _parts.has(id):
		var l := []
		var r := Cat.inst(id)
		var tour := Transform3D(Basis(Vector3.UP, deg_to_rad(float(VEH_YAW.get(id, 0.0)))), Vector3.ZERO)
		if r and FR.has(id): _franciser(r, FR[id])
		if r:
			for mi in r.find_children("*", "MeshInstance3D", true, false):
				if mi.has_meta("ombre_contact"): continue
				var mm: Mesh = mi.mesh
				if mm == null: continue
				var ov := []
				for i in mm.get_surface_count(): ov.append(mi.get_surface_override_material(i))
				l.append([mm, tour * Kit._chain(r, mi), ov])
			r.free()
		_parts[id] = l
	return _parts[id]

## Retire d'un modèle les triangles dont le centre répond oui à « test » (une vitre de la tour, les hublots d'un avion).
func percer(id: String, test: Callable) -> void:
	for p in parts(id):
		var am := ArrayMesh.new(); var mm: Mesh = p[0]; var xf: Transform3D = p[1]
		for s in mm.get_surface_count():
			var a: Array = mm.surface_get_arrays(s); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] else PackedInt32Array(range(v.size()))
			var o2 := PackedInt32Array()
			for i in range(0, ix.size(), 3):
				if not test.call((xf * v[ix[i]] + xf * v[ix[i + 1]] + xf * v[ix[i + 2]]) / 3.0): o2.append(ix[i]); o2.append(ix[i + 1]); o2.append(ix[i + 2])
			a[Mesh.ARRAY_INDEX] = o2
			for k in range(Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM3 + 1): a[k] = null
			if o2.is_empty(): continue
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); am.surface_set_material(am.get_surface_count() - 1, mm.surface_get_material(s))
		p[0] = am

## Pose un modèle du catalogue : centre au sol en (x, z), tourné de ry, échelle s ; y = null → sur le sol du niveau.
## h = hauteur de l'obstacle (−1 : celle du modèle ; 0 : on passe à travers).
func o(id: String, x: float, z: float, ry := 0.0, s := 1.0, h := -1.0, y: Variant = null, rx := 0.0, rz := 0.0) -> void:
	var t := taille(id)
	if t.size == Vector3.ZERO: return
	var yy: float = n.sol(x, z) if y == null else y
	var B := Basis.from_euler(Vector3(rx, ry, rz)).scaled(Vector3.ONE * s)
	var c := t.position + t.size * 0.5; c.y = t.position.y
	var xf := Transform3D(B, Vector3(x, yy, z) - B * c)
	var k := "%s|%d|%d|%s" % [id, floori(x / 64.0), floori(z / 64.0), n.nom]
	if not lots.has(k): lots[k] = []
	lots[k].append(xf)
	if h != 0.0:
		var hh := t.size.y * s if h < 0.0 else h
		if hh > 0.3: n.boite(Vector2(x, z), Vector2(t.size.x, t.size.z) * s * 0.92, ry, hh)

func _poser_objets() -> void:
	var g := Node3D.new(); g.name = "Objets"; add_child(g)
	var nb := 0
	var ou := {}
	for k in lots:
		var id: String = k.get_slice("|", 0); var gn: String = k.get_slice("|", 3)
		if not ou.has(gn):
			ou[gn] = Node3D.new(); ou[gn].name = gn; g.add_child(ou[gn])
			if not groupes.has(gn): groupes[gn] = {}
			groupes[gn]["Objets"] = ou[gn]
		var t := taille(id)
		var gr := t.size.length()
		# la distance se mesure au milieu du lot : on ajoute sa demi-largeur, sinon un petit objet disparaît sous nos yeux
		var bb := AABB((lots[k][0] as Transform3D).origin, Vector3.ZERO)
		for xf in lots[k]: bb = bb.expand((xf as Transform3D).origin)
		var vis := clampf(gr * 36.0, 26.0, 700.0) + bb.size.length() * 0.5
		for p in parts(id):
			var l := []
			for xf in lots[k]: l.append(xf * (p[1] as Transform3D))
			var mmi := Kit.multi(ou[gn], p[0], l, vis, gr > 1.2)
			if mmi == null: continue
			nb += l.size()
			if p[2].any(func(m): return m != null) and p[2].size() == 1: mmi.material_override = p[2][0]
	print("AEROPORT objets : %d lots, %d copies" % [lots.size(), nb])
	lots.clear()

# ------------------------------------------------------------------ avions
## Compagnies inventées : [bande ou queue, filet, fond, genre]
const LIVREES := [
	[Color("#123a5e"), Color("#d8a23a"), Color("#e2e3e0"), 0, "ALBATROS"], [Color("#8c2b23"), Color("#e6dfd0"), Color("#e4e2dc"), 1, "LUMIA"],
	[Color("#1f5b50"), Color("#cfd4cf"), Color("#dfe2df"), 0, "NORDSUD"], [Color("#3b3f8a"), Color("#d9763a"), Color("#e3e4e6"), 2, "ORIZA"],
	[Color("#c2742a"), Color("#3a3230"), Color("#e6e3da"), 1, "MISTRAL"], [Color("#4a6b86"), Color("#e3e6e8"), Color("#cfd6da"), 2, "BORÉALE"]]
static var _livree := {}
static var _bruit: Texture2D

static func bruit() -> Texture2D:
	if _bruit == null:
		var f := FastNoiseLite.new(); f.seed = 9; f.frequency = 0.012; f.fractal_octaves = 5
		var im := f.get_seamless_image(512, 512); im.generate_mipmaps()
		_bruit = ImageTexture.create_from_image(im)
	return _bruit

func livree(id: String, k: int, base: BaseMaterial3D, sale: float, pl := Transform3D()) -> Material:
	var cle := "%s|%d|%s|%.1f" % [id, k, base.get_instance_id() if base else 0, sale]
	if _livree.has(cle): return _livree[cle]
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/avion.gdshader")
	var l: Array = LIVREES[k % LIVREES.size()]
	if base:
		if base.albedo_texture: m.set_shader_parameter("base", base.albedo_texture)
		m.set_shader_parameter("teinte", base.albedo_color)
	m.set_shader_parameter("bruit", bruit())
	m.set_shader_parameter("c1", l[0]); m.set_shader_parameter("c2", l[1]); m.set_shader_parameter("fond", l[2]); m.set_shader_parameter("genre", l[3])
	m.set_shader_parameter("sale", sale); m.set_shader_parameter("place", Projection(pl))
	m.set_shader_parameter("mes", {"avion": Vector4(18.8, 3.25, 2.05, 5.7), "gros": Vector4(34.4, 4.6, 4.2, 9.1)}.get(id, Vector4(18.8, 3.25, 2.05, 5.7)))
	_livree[cle] = m
	return m

## Un avion : id du modèle (avion, gros, jet, turbo, cargo, cargo2, petit), nez vers ry (0 = +z).
func avion(id: String, x: float, z: float, ry: float, s := 1.0, genre := -1, sale := 0.55, y := 0.0, rz := 0.0, rx := 0.0) -> Dictionary:
	if genre < 0: genre = alea.randi() % LIVREES.size()
	if id == "jet": ry += PI * 0.5
	if id == "cargo2": ry += PI
	var a := {"id": id, "x": x, "z": z, "ry": ry, "s": s, "g": genre, "sale": sale, "y": y, "rz": rz, "rx": rx}
	avions.append(a)
	# le fuselage et les roues arrêtent le joueur ; on passe sous les ailes
	var t := taille("aero/" + id)
	var u := Vector2(sin(ry), cos(ry)) if id != "jet" else Vector2(-cos(ry), sin(ry))
	var L: float = (t.size.z if id != "jet" else t.size.x) * s
	var ventre: float = {"avion": 1.0, "gros": 0.4, "cargo": 0.5, "cargo2": 0.8, "turbo": 0.8, "jet": 0.3, "petit": 0.4}[id] * s + y
	if ventre < 1.6 and rz == 0.0:
		var lr: float = {"avion": 1.7, "gros": 6.2, "cargo": 4.2, "cargo2": 2.6, "turbo": 2.4, "jet": 1.9, "petit": 0.9}[id] * s
		var f0 := -0.36; var f1 := 0.46
		if id == "petit": f0 = -0.1; f1 = 0.4
		var m := (f0 + f1) * 0.5
		n.boite(Vector2(x, z) + u * L * m, Vector2(lr, L * (f1 - f0)), atan2(u.x, u.y), 5.0)
	if id == "avion":
		var v := Vector2(u.y, -u.x)
		for e in [Vector2(-2.6, 3.8), Vector2(-2.6, -3.8)]:
			var p: Vector2 = Vector2(x, z) + (u * e.x + v * e.y) * s
			n.mur(p.x - 0.7, p.y - 0.7, p.x + 0.7, p.y + 0.7, 1.5)
		for e in [5.75, -5.75]:
			var p: Vector2 = Vector2(x, z) + (u * 3.6 + v * e) * s
			n.boite(p, Vector2(2.2, 4.2), ry, 2.9)
	return a

func _poser_avions() -> void:
	var g := Node3D.new(); g.name = "Avions"; add_child(g)
	for a in avions:
		var r := Node3D.new(); r.name = "Avion"
		var B := Basis(Vector3.UP, a.ry) * Basis(Vector3.RIGHT, a.rx) * Basis(Vector3.BACK, a.rz)
		r.transform = Transform3D(B.scaled(Vector3.ONE * a.s), Vector3(a.x, a.y + (0.03 if a.id == "petit" else 0.0), a.z))
		g.add_child(r); a.noeud = r
		for p in parts("aero/" + a.id):
			var mi := MeshInstance3D.new(); mi.mesh = p[0]; mi.transform = p[1]
			if a.id == "petit":                                   # les rubans de sécurité : rouges, sans leur texte en anglais
				for i in p[0].get_surface_count():
					var ma: Material = p[0].surface_get_material(i)
					if ma and ma.resource_name.contains("remove_before"): mi.set_surface_override_material(i, AeroBati.mat("rouge"))
			if a.id in ["avion", "gros"]:
				for i in p[0].get_surface_count(): mi.set_surface_override_material(i, livree(a.id, a.g, p[0].surface_get_material(i) as BaseMaterial3D, a.sale, p[1]))
			elif a.id in ["cargo", "cargo2"]:
				mi.visibility_range_end = 900.0; mi.lod_bias = 0.5
			r.add_child(mi)
		if a.id in ["avion", "gros"]:
			for c in [1.0, -1.0]:                                 # le nom de la compagnie, sur les deux flancs
				var l := texte(LIVREES[a.g][4], Vector3.ZERO, 0.0, 1.15 if a.id == "avion" else 2.0, LIVREES[a.g][0], r, true)
				l.position = Vector3((2.0 if a.id == "avion" else 4.05) * c, 4.35 if a.id == "avion" else 6.6, 6.4 if a.id == "avion" else 16.0)
				l.rotation = Vector3(-0.42 * 1.0, PI * 0.5 * c, 0)
				l.visibility_range_end = 260.0

# ------------------------------------------------------------------ panneaux et textes
static var _pol: Font
static func police() -> Font:
	if _pol == null: _pol = load("res://assets/fonts/Inter-SemiBold.otf")
	return _pol

## Un texte peint ou imprimé : p = centre, ry = la direction qu'il regarde (0 = +z), h = hauteur des lettres (m).
func texte(s: String, p: Vector3, ry: float, h: float, c := Color("#1d2326"), parent: Node3D = null, peint := true) -> Label3D:
	var l := Label3D.new()
	l.text = s; l.font = police(); l.font_size = 64; l.outline_size = 0
	l.pixel_size = h / 46.0; l.modulate = c
	l.shaded = peint; l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_DISCARD if h > 0.5 else Label3D.ALPHA_CUT_DISABLED
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	l.position = p; l.rotation.y = ry
	l.visibility_range_end = clampf(h * 320.0, 30.0, 900.0)
	(parent if parent else self).add_child(l)
	return l

## Un panneau d'aéroport : caisson sombre, texte clair, face vers ry. l × h ; suspendu si fil > 0.
func panneau(s: String, p: Vector3, ry: float, l := 3.0, h := 0.7, fond := "jaune", c := Color("#17191a"), fil := 0.0, deux := true, allume := false) -> void:
	d.boite_r(fond, p - Vector3(0, h / 2, 0), Vector3(l, h, 0.16), ry, AeroBati.TOUT)
	d.boite_r("alu_noir", p - Vector3(0, h / 2 + 0.05, 0), Vector3(l + 0.1, 0.05, 0.2), ry, AeroBati.TOUT)
	d.boite_r("alu_noir", p + Vector3(0, h / 2, 0), Vector3(l + 0.1, 0.05, 0.2), ry, AeroBati.TOUT)
	var B := Basis(Vector3.UP, ry)
	var lignes := s.count("\n") + 1
	var th := minf(h * 0.56 / lignes, l * 1.55 / maxf(4.0, _large(s)))
	texte(s, p + B * Vector3(0, 0, 0.09), ry, th, c, null, not allume)
	if deux: texte(s, p + B * Vector3(0, 0, -0.09), ry + PI, th, c, null, not allume)
	if fil > 0.0:
		for e in [-1.0, 1.0]: d.poutre("alu_noir", p + B * Vector3(e * l * 0.4, h / 2, 0), p + B * Vector3(e * l * 0.4, h / 2 + fil, 0), 0.03, 0.03)

## Un sol (ou un plafond) avec des trous rectangulaires [x0, z0, x1, z1].
func plan_troue(m: String, x0: float, z0: float, x1: float, z1: float, y: float, trous: Array, plafond := false, B: AeroBati = null) -> void:
	if B == null: B = b
	var X := [x0, x1]; var Z := [z0, z1]
	for t in trous:
		for v in [t[0], t[2]]: if v > x0 and v < x1 and not X.has(v): X.append(v)
		for v in [t[1], t[3]]: if v > z0 and v < z1 and not Z.has(v): Z.append(v)
	X.sort(); Z.sort()
	for j in Z.size() - 1:
		for i in X.size() - 1:
			var c := Vector2((X[i] + X[i + 1]) / 2, (Z[j] + Z[j + 1]) / 2)
			if trous.any(func(t): return c.x > t[0] and c.x < t[2] and c.y > t[1] and c.y < t[3]): continue
			B.plan(m, X[i], Z[j], X[i + 1], Z[j + 1], y, plafond)

## Un poste d'avion : w = point du mur en face du nez, d2 = direction vers le tarmac. La passerelle part de la porte
## d'embarquement (11 m sur le côté) et descend jusqu'à la porte avant gauche de l'avion.
func poste(w: Vector2, d2: Vector2, num: String, plein := true, sale := 0.45) -> Dictionary:
	var t2 := Vector2(-d2.y, d2.x)
	var S := w + t2 * 11.0; var E := w + d2 * 25.2 + t2 * 4.6; var c := w + d2 * 39.0
	var ouvre: bool = num in get_meta("ouvertes", [])
	var q := {"num": num, "w": w, "d": d2, "t": t2, "S": S, "E": E, "c": c, "ry": atan2(-d2.x, -d2.y), "ouvre": ouvre, "plein": plein}
	if not has_meta("postes"): set_meta("postes", {})
	get_meta("postes")[num] = q
	get_meta("peintre").place(w + d2 * 20.2, -d2, 37.6, num)
	var id := "aero/passerelle"; var ta := taille(id); var v := E - S
	var B := Basis(Vector3.UP, atan2(v.x, v.y)) * Basis(Vector3.RIGHT, asin(2.3 / 25.5))
	var m := (S + E) * 0.5
	var cc := ta.position + ta.size * 0.5; cc.y = 0.0; cc.x = 0.0
	var k := "%s|%d|%d" % [id, floori(m.x / 64.0), floori(m.y / 64.0)]
	if not lots.has(k): lots[k] = []
	lots[k].append(Transform3D(B, Vector3(m.x, -1.15, m.y) - B * cc))
	n.mur_biais(S, S + v * 0.12, 3.0, 40.0); var p := S + v * 0.62; n.mur(p.x - 1.5, p.y - 1.5, p.x + 1.5, p.y + 1.5, 2.6)
	if plein: avion("avion", c.x, c.y, q.ry, 1.0, -1, sale)
	return q

func _large(s: String) -> float:
	var m := 0
	for q in s.split("\n"): m = maxi(m, q.length())
	return m

# ------------------------------------------------------------------ lampes
## Une lampe : s'allume pour de vrai quand on est près (réserve de lumières), son verre brille toujours.
func lampe(p: Vector3, c := Color(1.0, 0.93, 0.82), e := 2.0, r := 12.0, spot := false, vit := 0.0) -> void:
	lampes.append({"p": p, "c": c, "e": e, "r": r, "spot": spot, "vit": vit, "k": al(0, 9), "n": n.nom if n else ""})

## Dalle lumineuse au plafond + sa lampe ; allumee = false : éteinte.
func neon(x: float, y: float, z: float, l := 2.4, w := 0.3, allumee := true, e := 1.6, r := 11.0, c := "lampe", vit := 0.0) -> void:
	d.boite("alu", x - l / 2 - 0.04, y - 0.02, z - w / 2 - 0.04, x + l / 2 + 0.04, y + 0.06, z + w / 2 + 0.04, AeroBati.COTES)
	d.quad(c if allumee else "lampe_eteinte", Vector3(x - l / 2, y - 0.02, z + w / 2), Vector3(x + l / 2, y - 0.02, z + w / 2), Vector3(x + l / 2, y - 0.02, z - w / 2), Vector3(x - l / 2, y - 0.02, z - w / 2))
	if allumee: lampe(Vector3(x, y - 0.35, z), {"lampe": Color(1.0, 0.94, 0.85), "lampe_rouge": Color(1.0, 0.2, 0.1), "lampe_chaude": Color(1.0, 0.7, 0.4), "lampe_verte": Color(0.4, 1.0, 0.6), "lampe_bleue": Color(0.5, 0.8, 1.0), "lampe_jaune": Color(1.0, 0.8, 0.3)}[c], e, r, false, vit)

# ------------------------------------------------------------------ murs
## Un mur plein droit (axe x ou z) avec ses deux faces, et son obstacle. m2 = matière de l'autre face.
func mur(x0: float, z0: float, x1: float, z1: float, y0: float, y1: float, m := "platre", ep := 0.2, m2 := "", solide := true, B: AeroBati = null) -> void:
	if B == null: B = b
	if m2 == "": m2 = m
	if (solide or m == "beton") and y1 - y0 > 2.6 and maxf(absf(x1 - x0), absf(z1 - z0)) > 2.4: faces.append([n, x0, z0, x1, z1, y0, y1, m, m2, ep])
	var e := ep / 2
	if absf(x1 - x0) > absf(z1 - z0):
		var a := minf(x0, x1); var c := maxf(x0, x1)
		for k in maxi(1, ceili((c - a) / 32.0)):
			var nn := maxi(1, ceili((c - a) / 32.0)); var p := lerpf(a, c, float(k) / nn); var q := lerpf(a, c, float(k + 1) / nn)
			B.quad(m, Vector3(p, y1, z0 + e), Vector3(q, y1, z0 + e), Vector3(q, y0, z0 + e), Vector3(p, y0, z0 + e))
			B.quad(m2, Vector3(q, y1, z0 - e), Vector3(p, y1, z0 - e), Vector3(p, y0, z0 - e), Vector3(q, y0, z0 - e))
		B.boite(m, a, y1 - 0.01, z0 - e, c, y1, z0 + e, AeroBati.HAUT)
		B.quad(m, Vector3(c, y1, z0 + e), Vector3(c, y1, z0 - e), Vector3(c, y0, z0 - e), Vector3(c, y0, z0 + e))
		B.quad(m, Vector3(a, y1, z0 - e), Vector3(a, y1, z0 + e), Vector3(a, y0, z0 + e), Vector3(a, y0, z0 - e))
		if solide: n.mur(a, z0 - e, c, z0 + e, y1 - n.sol((a + c) / 2, z0) if y1 - y0 < 2.0 else 40.0)
	else:
		var a := minf(z0, z1); var c := maxf(z0, z1)
		var nn := maxi(1, ceili((c - a) / 32.0))
		for k in nn:
			var p := lerpf(a, c, float(k) / nn); var q := lerpf(a, c, float(k + 1) / nn)
			B.quad(m, Vector3(x0 + e, y1, q), Vector3(x0 + e, y1, p), Vector3(x0 + e, y0, p), Vector3(x0 + e, y0, q))
			B.quad(m2, Vector3(x0 - e, y1, p), Vector3(x0 - e, y1, q), Vector3(x0 - e, y0, q), Vector3(x0 - e, y0, p))
		B.boite(m, x0 - e, y1 - 0.01, a, x0 + e, y1, c, AeroBati.HAUT)
		B.quad(m, Vector3(x0 - e, y1, c), Vector3(x0 + e, y1, c), Vector3(x0 + e, y0, c), Vector3(x0 - e, y0, c))
		B.quad(m, Vector3(x0 + e, y1, a), Vector3(x0 - e, y1, a), Vector3(x0 - e, y0, a), Vector3(x0 + e, y0, a))
		if solide: n.mur(x0 - e, a, x0 + e, c, y1 - n.sol(x0, (a + c) / 2) if y1 - y0 < 2.0 else 40.0)

## Un mur avec des portes : trous = [[centre le long du mur, largeur, hauteur]…].
func cloison(x0: float, z0: float, x1: float, z1: float, y0: float, y1: float, trous: Array, m := "platre", ep := 0.2, m2 := "", B: AeroBati = null) -> void:
	var hx := absf(x1 - x0) > absf(z1 - z0)
	var a := minf(x0, x1) if hx else minf(z0, z1); var c := maxf(x0, x1) if hx else maxf(z0, z1)
	trous = trous.duplicate(); trous.sort_custom(func(p, q): return p[0] < q[0])
	var p := a
	for t in trous:
		var g: float = t[0] - t[1] / 2; var dr: float = t[0] + t[1] / 2
		if g > p + 0.02: mur(p if hx else x0, z0 if hx else p, g if hx else x0, z0 if hx else g, y0, y1, m, ep, m2, true, B)
		var ht: float = y0 + (t[2] if t.size() > 2 else 2.2)
		if ht < y1 - 0.02:
			var BB := b if B == null else B
			if hx: BB.boite(m, g, ht, z0 - ep / 2, dr, y1, z0 + ep / 2, AeroBati.TOUT)
			else: BB.boite(m, x0 - ep / 2, ht, g, x0 + ep / 2, y1, dr, AeroBati.TOUT)
		# le chambranle
		for e in [g, dr]:
			if hx: d.boite("alu_noir", e - 0.05, y0, z0 - ep / 2 - 0.03, e + 0.05, ht, z0 + ep / 2 + 0.03)
			else: d.boite("alu_noir", x0 - ep / 2 - 0.03, y0, e - 0.05, x0 + ep / 2 + 0.03, ht, e + 0.05)
		p = dr
	if c > p + 0.02: mur(p if hx else x0, z0 if hx else p, c if hx else x0, z0 if hx else c, y0, y1, m, ep, m2, true, B)

## Une façade vitrée : montants tous les « pas » m, traverses, verre ; trous = portes ouvertes [centre, largeur].
## casse : part des vitres tombées (0 à 1) ; allège = bas plein.
func vitrage(x0: float, z0: float, x1: float, z1: float, y0: float, y1: float, pas := 3.0, trous: Array = [], casse := 0.0, allege := 0.0, verre := "verre", rang := 3.2) -> void:
	var A := Vector3(x0, 0, z0); var C := Vector3(x1, 0, z1)
	var L := A.distance_to(C); var u := (C - A) / L; var nn := maxi(1, roundi(L / pas)); var pp := L / nn
	var droit := absf(u.x) > 0.999 or absf(u.z) > 0.999
	var ouvert := func(s: float) -> bool: return trous.any(func(t): return s > t[0] - t[1] / 2 and s < t[0] + t[1] / 2)
	var rg := maxi(1, roundi((y1 - y0 - allege) / rang)); var rh := (y1 - y0 - allege) / rg
	for i in nn + 1:
		var s := i * pp; var q := A + u * s
		if ouvert.call(s): d.poutre("alu", q + Vector3(0, y0 + 2.8, 0), q + Vector3(0, y1, 0), 0.09, 0.16); continue
		b.poutre("alu", q + Vector3(0, y0, 0), q + Vector3(0, y1, 0), 0.09, 0.18)
	for k in rg + 1:
		var y := y0 + allege + rh * k
		for i in ceili(nn / 8.0):
			var s0 := i * 8 * pp; var s1 := minf(L, (i * 8 + 8) * pp)
			if k == 0 and trous.size() > 0:
				for j in 8:
					var a0 := s0 + j * pp
					if a0 >= L - 0.01 or ouvert.call(a0 + pp / 2): continue
					d.poutre("alu", A + u * a0 + Vector3(0, y + 0.05, 0), A + u * (a0 + pp) + Vector3(0, y + 0.05, 0), 0.14, 0.1)
			else: b.poutre("alu", A + u * s0 + Vector3(0, y, 0), A + u * s1 + Vector3(0, y, 0), 0.14, 0.1)
	for i in nn:
		var a := A + u * i * pp; var c := A + u * (i + 1) * pp
		var tr: bool = ouvert.call((i + 0.5) * pp)
		if allege > 0.0 and not tr:
			var e := Vector3(-u.z, 0, u.x) * 0.06
			for sg in [1.0, -1.0]:
				var p0: Vector3 = (a if sg < 0 else c) + e * sg; var p1: Vector3 = (c if sg < 0 else a) + e * sg
				b.quad("panneau", p1 + Vector3(0, y0 + allege, 0), p0 + Vector3(0, y0 + allege, 0), p0 + Vector3(0, y0, 0), p1 + Vector3(0, y0, 0)) if sg > 0 else b.quad("panneau", p1 + Vector3(0, y0 + allege, 0), p0 + Vector3(0, y0 + allege, 0), p0 + Vector3(0, y0, 0), p1 + Vector3(0, y0, 0))
		for k in rg:
			if tr and k == 0: continue
			var y := y0 + allege + rh * k
			if alea.randf() < casse:
				if k == 0: eclats(((a + c) * 0.5).x, ((a + c) * 0.5).z, y0)
				continue
			b.quad(verre, a + Vector3(0, y + rh, 0), c + Vector3(0, y + rh, 0), c + Vector3(0, y, 0), a + Vector3(0, y, 0))
			if droit: vitres.append([minf(a.x, c.x) - 0.02, y, minf(a.z, c.z) - 0.02, maxf(a.x, c.x) + 0.02, y + rh, maxf(a.z, c.z) + 0.02])
		if not tr:
			if droit: n.mur(minf(a.x, c.x) - 0.08, minf(a.z, c.z) - 0.08, maxf(a.x, c.x) + 0.08, maxf(a.z, c.z) + 0.08, 40.0)
			else: n.mur_biais(Vector2(a.x, a.z), Vector2(c.x, c.z), 0.2, 40.0)

## Des éclats de verre par terre.
func eclats(x: float, z: float, y: float) -> void:
	for i in 9:
		var p := Vector3(x + al(-1.2, 1.2), y + 0.012, z + al(-1.0, 1.0)); var s := al(0.04, 0.16); var a := al(0, TAU)
		d.quad("garde", p + Vector3(cos(a), 0, sin(a)) * s, p + Vector3(cos(a + 1.7), 0, sin(a + 1.7)) * s, p + Vector3(cos(a + 3.0), 0, sin(a + 3.0)) * s * 0.7, p + Vector3(cos(a + 4.6), 0, sin(a + 4.6)) * s)

## Garde-corps en verre et main courante.
func garde_corps(x0: float, z0: float, x1: float, z1: float, y: float, h := 1.1) -> void:
	var a := Vector3(x0, y, z0); var c := Vector3(x1, y, z1); var L := a.distance_to(c); var u := (c - a) / L
	var nn := maxi(1, roundi(L / 1.8))
	for i in nn:
		var p := a + u * L * i / nn; var q := a + u * L * (i + 1) / nn
		d.quad("garde", p + Vector3(0, h - 0.06, 0), q + Vector3(0, h - 0.06, 0), q + Vector3(0, 0.08, 0), p + Vector3(0, 0.08, 0))
		d.poutre("alu", p, p + Vector3(0, h, 0), 0.05, 0.05)
	d.poutre("alu", a + Vector3(0, h, 0), c + Vector3(0, h, 0), 0.07, 0.05)
	n.mur(minf(x0, x1) - 0.06, minf(z0, z1) - 0.06, maxf(x0, x1) + 0.06, maxf(z0, z1) + 0.06, h)

## Un escalier droit le long de z (axe 1) ou x (axe 0) : hauteur ya du côté du petit bord, yb de l'autre ; marches vraies.
func escalier(x0: float, z0: float, x1: float, z1: float, axe: int, ya: float, yb: float, m := "granit", dans: Array = [], plein := true) -> void:
	for v in ([n] if dans.is_empty() else dans): v.rampe(x0, z0, x1, z1, axe, ya, yb)
	var nb := maxi(2, roundi(absf(yb - ya) / 0.17)); var bas := minf(ya, yb)
	for i in nb:
		var t0 := float(i) / nb; var t1 := float(i + 1) / nb
		var y := lerpf(ya, yb, t1 if yb > ya else t0)
		var y0 := bas if plein else y - 0.3
		if axe == 0: d.boite(m, lerpf(x0, x1, t0), y0, z0, lerpf(x0, x1, t1), y, z1)
		else: d.boite(m, x0, y0, lerpf(z0, z1, t0), x1, y, lerpf(z0, z1, t1))

## Un passage entre deux niveaux, dans le rectangle r = [x0, z0, x1, z1] (dessiné dans les deux).
## axe "y" : sous le seuil → bas, au-dessus → haut ; axe "x" ou "z" : avant le seuil → bas, après → haut.
func passage(r: Array, axe: String, seuil: float, bas: AeroNiveau, haut: AeroNiveau) -> void:
	portes.append({"r": r, "axe": axe, "s": seuil, "bas": bas, "haut": haut})

## Un ascenseur : cabine de 2,4 × 2,4 m, ouverte du côté ry (+z tourné). Le joueur y entre, appuie : la cabine l'emmène.
func ascenseur(nom: String, x: float, z: float, bas: AeroNiveau, yb: float, haut: AeroNiveau, yh: float, ry := 0.0, etage := "") -> void:
	var q := {"nom": nom, "x": x, "z": z, "bas": bas, "yb": yb, "haut": haut, "yh": yh, "ry": ry, "etage": etage}
	for v in [[bas, yb, "e1"], [haut, yh, "e2"]]:
		var niv: AeroNiveau = v[0]
		var e := [0, x - 1.25, z - 1.25, x + 1.25, z + 1.25, v[1]]; niv._entree(e[1], e[2], e[3], e[4], e); q[v[2]] = e
		var B := Basis(Vector3.UP, ry)
		for w in [Vector3(-1.4, 0, 0), Vector3(1.4, 0, 0), Vector3(0, 0, -1.4)]:
			var c: Vector3 = Vector3(x, 0, z) + B * w; var lx: bool = absf((B * Vector3(1, 0, 0)).x) > 0.5
			var long: bool = (w.x != 0.0) == lx
			niv.mur(c.x - (0.08 if long else 1.4), c.z - (1.4 if long else 0.08), c.x + (0.08 if long else 1.4), c.z + (1.4 if long else 0.08), 40.0)
		# l'encadrement et le palier
		var f: Vector3 = Vector3(x, v[1], z) + B * Vector3(0, 0, 1.45)
		for e2 in [-1.35, 1.35]: d.boite_r("alu", f + B * Vector3(e2, 0, 0), Vector3(0.3, 2.5, 0.3), ry)
		d.boite_r("alu", f + Vector3(0, 2.5, 0), Vector3(3.0, 0.5, 0.3), ry, 7); d.boite_r("lampe_chaude", f + Vector3(0, 2.7, 0) + B * Vector3(0, 0, 0.16), Vector3(0.7, 0.16, 0.02), ry, 7)
		# la cabine : parois d'inox, miroir, main courante, plafonnier, boutons, portes à demi ouvertes
		var ca := Vector3(x, v[1], z)
		d.boite_r("alu", ca + B * Vector3(0, 0, -1.33), Vector3(2.7, 2.5, 0.06), ry, 7); d.boite_r("alu_noir", ca + B * Vector3(0, 1.0, -1.28), Vector3(2.4, 1.2, 0.02), ry, 7); d.boite_r("acier", ca + B * Vector3(0, 0.9, -1.24), Vector3(2.4, 0.06, 0.06), ry, 7)
		for e2 in [-1.33, 1.33]: d.boite_r("alu", ca + B * Vector3(e2, 0, 0), Vector3(0.06, 2.5, 2.7), ry, 7); d.boite_r("bois", ca + B * Vector3(e2 * 0.97, 0.12, 0), Vector3(0.03, 0.8, 2.4), ry, 7)
		d.boite_r("alu", ca + Vector3(0, 2.5, 0), Vector3(2.7, 0.08, 2.7), ry, 7); d.boite_r("lampe_chaude", ca + Vector3(0, 2.46, 0), Vector3(1.3, 0.03, 0.5), ry, 7); d.boite_r("caoutchouc", ca + Vector3(0, 0.004, 0), Vector3(2.6, 0.02, 2.6), ry)
		for e2 in [-1.02, 1.02]: d.boite_r("acier", ca + B * Vector3(e2, 0, 1.36), Vector3(0.42, 2.42, 0.05), ry, 7)
		d.boite_r("alu_noir", ca + B * Vector3(1.285, 1.05, 0.7), Vector3(0.02, 0.5, 0.2), ry, 7)
		for i in 4: d.boite_r("lampe_jaune" if i == 2 else "blanc", ca + B * Vector3(1.27, 1.13 + i * 0.1, 0.7), Vector3(0.02, 0.045, 0.045), ry, 7)
		texte("ASCENSEUR", f + Vector3(0, 2.94, 0) + B * Vector3(0, 0, 0.17), ry, 0.16, Color("#20262a"))
		lampe(Vector3(x, v[1] + 2.2, z), Color(1.0, 0.88, 0.7), 1.6, 6.0)
	ascenseurs.append(q)

func repere(nom: String, x: float, z: float, yaw := 0.0, y: Variant = null, niv: AeroNiveau = null) -> void:
	if niv == null: niv = n
	reperes[nom] = {"x": x, "z": z, "y": niv.sol(x, z) if y == null else y, "yaw": yaw, "n": niv}

func fouiller(x: float, z: float, k: String, h := 0.4, y: Variant = null) -> void:
	butin.append({"x": x, "z": z, "y": n.sol(x, z) if y == null else y, "k": k, "h": h, "n": n})

func infecte(x: float, z: float, zone := "") -> void: infectes.append({"x": x, "z": z, "zone": zone, "n": n})
func mort(id: String, x: float, z: float, ry := -1.0) -> void: corps.append({"id": id, "x": x, "z": z, "y": n.sol(x, z), "ry": al(0, TAU) if ry < 0.0 else ry, "n": n})

## Un tas d'affaires abandonnées : valises de toutes sortes, éparpillées autour d'un point.
const VALISES := ["aero/valise_rouge", "aero/valises_bleues", "rue/valise", "rue/valise_cuir", "rue/valises", "ecole/cartable"]
func bagages(x: float, z: float, nb: int, r: float, fouille := true) -> void:
	for i in nb:
		var a := al(0, TAU); var q := sqrt(alea.randf()) * r
		var px := x + cos(a) * q; var pz := z + sin(a) * q
		var id: String = choix(VALISES)
		var couche := alea.randf() < 0.45 and id in ["aero/valise_rouge", "rue/valise"]
		if couche: o(id, px, pz, al(0, TAU), 1.0, 0.0, n.sol(px, pz) + 0.18, PI / 2)
		else: o(id, px, pz, al(0, TAU), 1.0, 0.0)
	if fouille and nb > 2: fouiller(x, z, "valise")
