class_name Club
extends Node3D
## Le clubhouse du mini-golf (G.club) : au bord des greens, trois pièces et une terrasse.
##  - le bar (entrée au sud), son râtelier de clubs : c'est là qu'on prend le club de golf ;
##  - le vestiaire à l'ouest (sa porte donne aussi dehors) : casiers, munitions, le trésorier ;
##  - le salon des trophées à l'est, fermé de l'intérieur : Hubert de Montclar s'y est barricadé. On frappe, il ouvre,
##    il suit Julien. Au-dessus de la cheminée, le fusil du président.
## Tout est construit ici : les murs (les trous sont les portes et les fenêtres), les obstacles exacts (Grid.add_mince).

const X0 := -193.0
const X1 := -173.0
const Z0 := -84.2
const Z1 := -75.4
const XA := -186.5                     # cloison vestiaire · bar
const XB := -178.0                     # cloison bar · salon
const ZT := -72.7                      # bout de la terrasse
const H := 0.06                        # le plancher
const HP := 3.05                       # plafond
const EP := 0.2
const PORTE := Vector2(XB, -78.5)      # la porte du salon
const HUBERT := Vector2(-176.6, -78.6)
const CENTRE := Vector2(-182.5, -79.5)

## Ouvertures : [place, largeur, bas, haut] (bas 0 : une porte).
const SUD := [[-190.2, 1.5, 0.95, 2.35], [-187.3, 0.95, 0.0, 2.2], [-184.9, 1.7, 0.6, 2.35], [-182.2, 1.9, 0.0, 2.35], [-179.6, 1.7, 0.6, 2.35], [-175.5, 2.6, 0.6, 2.35]]
const NORD := [[-189.8, 1.2, 1.3, 2.3], [-177.0, 0.9, 1.2, 2.3]]
const OUEST := [[-79.6, 1.4, 1.2, 2.3]]
const EST := [[-81.6, 1.5, 0.8, 2.3], [-78.0, 1.5, 0.8, 2.3]]
const CLOISON_A := [[-78.2, 1.15, 0.0, 2.15]]
const CLOISON_B := [[-78.5, 1.15, 0.0, 2.15]]

## Les points de fouille : [id, sorte, x, h, z, orientation, {nom, avant_x, avant_z}]
const SPOTS := [
	["club_casier1", "casier", -192.55, 1.1, -82.9, PI / 2], ["club_casier2", "casier", -192.55, 1.1, -81.9, PI / 2],
	["club_trousse", "trousse", -188.6, 1.45, -84.02, 0.0],
	["club_munitions", "munitions", -192.45, 0.42, -77.2, PI / 2, {"nom": "la caisse du tir aux pigeons", "avant_x": -191.5, "avant_z": -77.2}],
	["club_bar", "comptoir", -183.9, 1.0, -83.75, 0.0, {"nom": "l'arrière du bar", "avant_x": -183.9, "avant_z": -83.2}],
	["club_accueil", "comptoir", -178.75, 1.1, -76.75, -PI / 2, {"nom": "le comptoir de l'accueil", "avant_x": -179.75, "avant_z": -76.75}],
	["club_commode", "commode", -173.45, 0.95, -79.8, -PI / 2],
]

static func dans(x: float, z: float, m := 0.0) -> bool:
	return x > X0 - m and x < X1 + m and z > Z0 - m and z < ZT + m

static func dedans(x: float, z: float) -> bool:
	return x > X0 and x < X1 and z > Z0 and z < Z1

## Les murs : [axe, place, début, fin, ouvertures]
static func murs() -> Array:
	return [["x", Z0, X0, X1, NORD], ["x", Z1, X0, X1, SUD], ["z", X0, Z0, Z1, OUEST], ["z", X1, Z0, Z1, EST], ["z", XA, Z0, Z1, CLOISON_A], ["z", XB, Z0, Z1, CLOISON_B]]

## Les meubles qui arrêtent les corps : x0, z0, x1, z1, hauteur.
const MEUBLES := [
	[-184.35, -82.55, -180.75, -81.75, 1.0], [-184.0, -81.75, -181.1, -81.2, 0.75],   # le bar, ses tabourets
	[-184.9, -84.1, -180.2, -83.8, 2.1],                                             # les bouteilles
	[-186.4, -77.6, -185.2, -76.3, 0.8], [-183.95, -76.45, -183.05, -75.55, 0.0],     # le fauteuil
	[-179.0, -77.5, -178.1, -76.0, 1.1],                                             # l'accueil
	[-186.4, -82.3, -186.05, -80.2, 1.4],                                            # le râtelier
	[-176.25, -82.25, -174.75, -79.55, 0.85],                                        # le billard
	[-176.6, -84.1, -174.4, -83.6, 1.3],                                             # la cheminée
	[-173.55, -78.2, -173.1, -76.4, 1.0],                                            # les coupes
	[-177.85, -77.5, -176.9, -76.1, 0.8],                                            # le fauteuil du salon
	[-190.3, -80.9, -189.9, -78.9, 0.5],                                             # le banc
	[-194.9, -75.2, -193.4, -71.9, 1.7],                                             # la voiturette
	[-188.95, -72.95, -188.75, -72.75, 3.0], [-184.95, -72.95, -184.75, -72.75, 3.0], [-179.65, -72.95, -179.45, -72.75, 3.0], [-175.65, -72.95, -175.45, -72.75, 3.0],
]

static func stamp() -> void:
	for m in murs():
		var a: float = m[2]
		var bords := []
		for t in m[4]: bords.append(t)
		bords.sort_custom(func(p, q): return p[0] < q[0])
		for t in bords:
			_barre(m, a, t[0] - t[1] * 0.5, 5.0)
			if t[2] > 0.0: _barre(m, t[0] - t[1] * 0.5, t[0] + t[1] * 0.5, t[2])
			a = t[0] + t[1] * 0.5
		_barre(m, a, m[3], 5.0)
	for b in MEUBLES: Grid.add_mince(b[0], b[1], b[2], b[3], b[4])

static func _barre(m: Array, a: float, b: float, h: float) -> void:
	if b - a < 0.02: return
	if m[0] == "x": Grid.add_mince(a, m[1] - EP * 0.5, b, m[1] + EP * 0.5, h)
	else: Grid.add_mince(m[1] - EP * 0.5, a, m[1] + EP * 0.5, b, h)

## Sur la mini-carte : la maison, ses cloisons, la terrasse.
static func dessine(im: Image, k: int) -> void:
	var o := Quartiers.ZONE.position
	var r := func(x0: float, z0: float, x1: float, z1: float, c: Color) -> void:
		im.fill_rect(Rect2i(int((x0 - o.x) * k), int((z0 - o.y) * k), maxi(1, int((x1 - x0) * k)), maxi(1, int((z1 - z0) * k))), c)
	r.call(X0, Z1, X1, ZT, Color(0.42, 0.36, 0.28, 0.96))
	r.call(X0, Z0, X1, Z1, Color(0.23, 0.235, 0.25, 0.96))
	for m in murs():
		if m[0] == "x": r.call(m[2], m[1] - 0.2, m[3], m[1] + 0.2, Color(0.62, 0.6, 0.55, 1.0))
		else: r.call(m[1] - 0.2, m[2], m[1] + 0.2, m[3], Color(0.62, 0.6, 0.55, 1.0))

# ------------------------------------------------------------------ construction
var _st := {}                          # matière → SurfaceTool
var _m := {}
var _porte: Node3D
var _verrou: Array = []
var ouvert := false
var _t := 0.0
var _crie := 0.0
var crie := false
var _attend: Humain
var _voix: AudioStreamPlayer3D

func _mat(n: String) -> Material:
	if _m.has(n): return _m[n]
	var d: Array = {
		"parquet": ["club/tex/herringbone_parquet", Color(0.86, 0.72, 0.6), 0.55, 0.9], "boiserie": ["club/tex/dark_wood", Color(0.62, 0.42, 0.3), 0.6, 0.7],
		"papier": ["club/tex/quatrefoil_jacquard_fabric", Color(0.30, 0.42, 0.32), 1.1, 1.0], "tapis": ["club/tex/dirty_carpet", Color(0.62, 0.2, 0.2), 0.8, 1.0],
		"brique": ["club/tex/red_brick_03", Color(0.9, 0.82, 0.78), 0.6, 1.0], "feutre": ["club/tex/dirty_carpet", Color(0.12, 0.5, 0.25), 3.0, 1.0],
		"plafond": ["ph/tex/white_plaster_rough_01", Color(0.80, 0.79, 0.76), 0.6, 1.0], "bardage": ["ph/tex/exterior_wall_cladding", Color(0.93, 0.92, 0.86), 0.5, 1.0],
		"blanc": ["ph/tex/distressed_painted_planks", Color(1.0, 0.99, 0.95), 0.9, 1.0], "vert": ["ph/tex/distressed_painted_planks", Color(0.16, 0.34, 0.24), 0.9, 1.0],
		"ardoise": ["ph/tex/grey_roof_tiles", Color(0.75, 0.78, 0.82), 0.3333, 1.0], "terrasse": ["ph/tex/weathered_plank_siding", Color(0.86, 0.76, 0.64), 0.6, 1.0],
		"laiton": ["", Color(0.74, 0.55, 0.27), 1.0, 0.32], "noir": ["", Color(0.03, 0.03, 0.03), 1.0, 0.7], "lampe": ["", Color(1.0, 0.86, 0.62), 1.0, 1.0],
		"creme": ["", Color(0.92, 0.88, 0.76), 1.0, 0.6], "verre": ["", Color(0.72, 0.82, 0.84, 0.18), 1.0, 0.06], "cuir": ["", Color(0.1, 0.05, 0.03), 1.0, 0.5],
		"vin": ["", Color(0.08, 0.13, 0.05), 1.0, 0.08], "whisky": ["", Color(0.42, 0.18, 0.04), 1.0, 0.08], "gin": ["", Color(0.55, 0.68, 0.66), 1.0, 0.08], "etiquette": ["", Color(0.85, 0.8, 0.66), 1.0, 0.8],
	}[n]
	var m := StandardMaterial3D.new()
	m.albedo_color = d[1]
	m.roughness = d[3]
	if d[0] != "":
		var p := "res://assets/" + String(d[0])
		m.albedo_texture = load(p + "_diff.jpg")
		m.normal_enabled = true; m.normal_texture = load(p + "_nor.jpg")
		var arm: Texture2D = load(p + "_arm.jpg")
		m.roughness_texture = arm; m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.ao_enabled = true; m.ao_texture = arm; m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED; m.ao_light_affect = 0.4
		m.uv1_scale = Vector3.ONE * float(d[2])
	match n:
		"laiton": m.metallic = 1.0
		"lampe": m.emission_enabled = true; m.emission = d[1]; m.emission_energy_multiplier = 2.2
		"verre":
			_m[n] = Vitres.verre(d[1], d[3], 0.0, null, 1.0, 0.8)
			return _m[n]
		"verre_": m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.metallic_specular = 0.8; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_m[n] = m
	return m

func _aj(mat: String, me: Mesh, t: Transform3D) -> void:
	if not _st.has(mat):
		_st[mat] = SurfaceTool.new(); (_st[mat] as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
	(_st[mat] as SurfaceTool).append_from(me, 0, t)

## Un pavé : ses coins (x0, y0, z0) → (x1, y1, z1), la matière en mètres du monde.
func _pave(mat: String, a: Vector3, b: Vector3, bev := 0.0) -> void:
	if (b - a).x < 0.004 or (b - a).y < 0.004 or (b - a).z < 0.004: return
	_aj(mat, Bloc.box(b - a, bev), Transform3D(Basis(), (a + b) * 0.5))

func _cyl(mat: String, r: float, h: float, p: Vector3, r2 := -1.0) -> void:
	_aj(mat, Bloc.cyl(r, h, 14, 0.004, r2), Transform3D(Basis(), p))

## Une épaisseur de mur entre deux hauteurs, avec ses ouvertures.
func _mur(m: Array, decal: float, ep: float, y0: float, y1: float, mat: String) -> void:
	var f := func(a: float, b: float, h0: float, h1: float) -> void:
		if m[0] == "x": _pave(mat, Vector3(a, h0, m[1] + decal - ep * 0.5), Vector3(b, h1, m[1] + decal + ep * 0.5))
		else: _pave(mat, Vector3(m[1] + decal - ep * 0.5, h0, a), Vector3(m[1] + decal + ep * 0.5, h1, b))
	var t: Array = m[4].duplicate()
	t.sort_custom(func(p, q): return p[0] < q[0])
	var a: float = m[2]
	for o in t:
		var g: float = o[0] - o[1] * 0.5
		var d: float = o[0] + o[1] * 0.5
		f.call(a, g, y0, y1)
		f.call(g, d, y0, minf(y1, o[2] + (H if o[2] > 0.0 else 0.0)))
		f.call(g, d, maxf(y0, o[3] + H), y1)
		a = d
	f.call(a, m[3], y0, y1)

## Le cadre d'une porte ou d'une fenêtre (et ses carreaux).
func _cadre(m: Array, o: Array, dehors: float) -> void:
	var x: bool = m[0] == "x"
	var bx := func(mat: String, u0: float, u1: float, y0: float, y1: float, d0: float, d1: float) -> void:
		if x: _pave(mat, Vector3(u0, y0, m[1] + d0), Vector3(u1, y1, m[1] + d1), 0.006)
		else: _pave(mat, Vector3(m[1] + d0, y0, u0), Vector3(m[1] + d1, y1, u1), 0.006)
	var g: float = o[0] - o[1] * 0.5
	var d: float = o[0] + o[1] * 0.5
	var b: float = H + o[2]
	var h: float = H + o[3]
	var mat := "blanc" if dehors != 0.0 else "boiserie"
	var e := EP * 0.5 + 0.03
	bx.call(mat, g - 0.08, g + 0.03, b - (0.0 if o[2] == 0.0 else 0.08), h + 0.08, -e, e)
	bx.call(mat, d - 0.03, d + 0.08, b - (0.0 if o[2] == 0.0 else 0.08), h + 0.08, -e, e)
	bx.call(mat, g + 0.03, d - 0.03, h - 0.03, h + 0.08, -e, e)
	if o[2] == 0.0: return
	bx.call(mat, g - 0.12, d + 0.12, b - 0.08, b + 0.02, -e - 0.04, e + 0.04)
	var n := maxi(1, roundi(o[1] / 0.75))
	for k in range(1, n): bx.call("blanc", g + (d - g) * k / n - 0.02, g + (d - g) * k / n + 0.02, b, h, -0.025, 0.025)
	bx.call("blanc", g, d, b + (h - b) * 0.62 - 0.02, b + (h - b) * 0.62 + 0.02, -0.025, 0.025)
	bx.call("verre", g, d, b, h, -0.004, 0.004)

func build() -> void:
	# les sols et le plafond
	_pave("terrasse", Vector3(X0 + 1.0, -0.3, Z1), Vector3(X1 - 1.0, H, ZT))
	_pave("parquet", Vector3(X0, -0.3, Z0), Vector3(X1, H, Z1))
	_pave("plafond", Vector3(X0, HP, Z0), Vector3(X1, HP + 0.1, Z1))
	var M := murs()
	var ext := {0: -1.0, 1: 1.0, 2: -1.0, 3: 1.0}
	for i in M.size():
		var m: Array = M[i]
		if ext.has(i):
			_mur(m, ext[i] * EP * 0.25, EP * 0.5, -0.1, HP + 0.12, "bardage")
			_mur(m, -ext[i] * EP * 0.25, EP * 0.5, 0.0, HP, "papier")
			_mur(m, -ext[i] * (EP * 0.5 + 0.012), 0.024, H, H + 1.05, "boiserie")
			_mur(m, -ext[i] * (EP * 0.5 + 0.022), 0.044, H + 1.05, H + 1.1, "boiserie")
			_mur(m, -ext[i] * (EP * 0.5 + 0.02), 0.04, H, H + 0.14, "boiserie")
		else:
			_mur(m, 0.0, EP, 0.0, HP, "papier")
			for s in [-1.0, 1.0]:
				_mur(m, s * (EP * 0.5 + 0.012), 0.024, H, H + 1.05, "boiserie")
				_mur(m, s * (EP * 0.5 + 0.022), 0.044, H + 1.05, H + 1.1, "boiserie")
				_mur(m, s * (EP * 0.5 + 0.02), 0.04, H, H + 0.14, "boiserie")
		for o in m[4]: _cadre(m, o, ext.get(i, 0.0))
	# poteaux d'angle, corniche
	for x in [X0, X1]:
		for z in [Z0, Z1]: _pave("blanc", Vector3(x - 0.14, -0.1, z - 0.14), Vector3(x + 0.14, HP + 0.12, z + 0.14), 0.01)
	var x := X0 + 1.6
	while x < X1 - 0.5:
		_pave("boiserie", Vector3(x - 0.07, HP - 0.14, Z0 + 0.1), Vector3(x + 0.07, HP, Z1 - 0.1), 0.01)
		x += 1.9
	_toit()
	_terrasse()
	_bar()
	_vestiaire()
	_salon()
	Modeles.lots(self, _lots, 40.0)
	for k in _st:
		var mi := MeshInstance3D.new()
		mi.name = "Club_" + k
		(_st[k] as SurfaceTool).generate_tangents()
		mi.mesh = (_st[k] as SurfaceTool).commit()
		mi.material_override = _mat(k)
		if k in ["verre", "lampe"]: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	_st.clear()
	_lettres("CLUB DE GOLF DU BOIS DES PINS", Vector3(-182.2, 3.28, ZT - 0.02), 0.27, "creme")
	_lettres("CLUBHOUSE  ·  MEMBRES SEULEMENT", Vector3(-182.2, 2.62, Z1 + 0.16), 0.1, "vert")
	_lettres("VESTIAIRE", Vector3(XA + 0.13, 2.36, -78.2), 0.085, "laiton", PI / 2)
	_lettres("SALON DES TROPHÉES", Vector3(XB - 0.13, 2.36, -78.5), 0.085, "laiton", -PI / 2)
	_lumieres()
	_porte_salon()
	_voix = AudioStreamPlayer3D.new()
	_voix.bus = "Dialogue"; _voix.unit_size = 6.0; _voix.max_distance = 40.0
	_voix.position = Vector3(HUBERT.x, 1.6, HUBERT.y)
	add_child(_voix)
	for gi in find_children("*", "GeometryInstance3D", true, false):
		gi.layers = 1 | Quartiers.LAYER_OUT
		if gi.visibility_range_end == 0.0: gi.visibility_range_end = 230.0
	print("CLUB %d points" % SPOTS.size())

func _toit() -> void:
	var zc := (Z0 + Z1) * 0.5
	var dv := 0.55                                       # débord
	var demi := (Z1 - Z0) * 0.5 + dv
	var h0 := HP + 0.1
	var h1 := h0 + 2.2
	var l := Vector2(demi, h1 - h0).length()
	var a := atan2(h1 - h0, demi)
	for s in [-1.0, 1.0]:
		var c := Vector3((X0 + X1) * 0.5, (h0 + h1) * 0.5 + 0.02, zc + s * demi * 0.5)
		_aj("ardoise", Bloc.box(Vector3(X1 - X0 + 1.0, 0.09, l + 0.05), 0.0), Transform3D(Basis(Vector3.RIGHT, s * a), c))
		_pave("blanc", Vector3(X0 - 0.5, h0 - 0.12, zc + s * demi - 0.03), Vector3(X1 + 0.5, h0 + 0.06, zc + s * demi + 0.03), 0.01)
	_pave("ardoise", Vector3(X0 - 0.5, h1 - 0.02, zc - 0.12), Vector3(X1 + 0.5, h1 + 0.1, zc + 0.12), 0.03)
	# les deux pignons
	for s in [-1.0, 1.0]:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var px: float = (X0 if s < 0.0 else X1) + s * 0.1
		var n := Vector3(s, 0, 0)
		var pts := [Vector3(px, h0 - 0.05, zc - demi + 0.4), Vector3(px, h0 - 0.05, zc + demi - 0.4), Vector3(px, h1 - 0.2, zc)]
		Bloc._tri(st, pts[0], pts[1], pts[2], n)
		_aj("bardage", st.commit(), Transform3D())
		_pave("blanc", Vector3(px - 0.05, h0 + 0.55, zc - 0.35), Vector3(px + 0.05, h0 + 1.25, zc + 0.35), 0.02)

## La terrasse couverte : poteaux blancs, garde-corps, marche.
func _terrasse() -> void:
	var ang := atan2(0.34, ZT - Z1 + 0.35)
	_aj("ardoise", Bloc.box(Vector3(X1 - X0 - 1.4, 0.08, ZT - Z1 + 0.5), 0.0), Transform3D(Basis(Vector3.RIGHT, ang), Vector3((X0 + X1) * 0.5, 2.98, (Z1 + ZT) * 0.5 + 0.15)))
	_pave("blanc", Vector3(X0 + 0.7, 2.62, ZT - 0.14), Vector3(X1 - 0.7, 2.8, ZT + 0.02), 0.01)
	for px in [-188.85, -184.85, -179.55, -175.55]:
		_pave("blanc", Vector3(px - 0.08, H, ZT - 0.2), Vector3(px + 0.08, 2.65, ZT - 0.04), 0.015)
	_pave("vert", Vector3(-187.0, 3.1, ZT - 0.1), Vector3(-177.4, 3.52, ZT - 0.03), 0.01)
	for px in [-186.2, -178.2]: _pave("vert", Vector3(px - 0.04, 2.7, ZT - 0.12), Vector3(px + 0.04, 3.15, ZT - 0.04), 0.0)
	_objet("res://assets/club/voiturette.glb", Vector3(-194.15, 0.0, -73.6), 0.12)
	_objet("res://assets/club/sac_golf.glb", Vector3(-183.6, H, -75.05), -0.4)

func _objet(p: String, at: Vector3, yaw: float, ech := 1.0) -> Node3D:
	var ps: PackedScene = load(p) if ResourceLoader.exists(p) else null
	if ps == null: return null
	var n: Node3D = ps.instantiate()
	n.position = at; n.rotation.y = yaw; n.scale = Vector3.ONE * ech
	add_child(n)
	return n

func _cat(id: String, at: Vector3, yaw: float) -> Node3D:
	if not Cat.has(id): return null
	var n := Cat.inst(id)
	n.position = at; n.rotation.y = yaw
	add_child(n)
	return n

var _lots := {}                       # les vrais modèles posés en lots (modeles.gd)
func _poses(id: String, xf: Transform3D) -> void:
	if not _lots.has(id): _lots[id] = []
	_lots[id].append(xf)

func _bouteille(p: Vector3, m: String, g: float) -> void:
	var id := "bat/bouteilles2" if m == "gin" else "bat/bouteilles"
	if Cat.has(id): _poses(id, Transform3D(Modeles.tourne(p.x * 37.0, (0.95 if m == "gin" else 0.88) * g), p)); return
	_cyl(m, 0.036 * g, 0.2 * g, p + Vector3(0, 0.1 * g, 0))
	_cyl(m, 0.036 * g, 0.05 * g, p + Vector3(0, 0.225 * g, 0), 0.014 * g)
	_cyl(m, 0.014 * g, 0.07 * g, p + Vector3(0, 0.28 * g, 0))
	_cyl("etiquette", 0.0375 * g, 0.08 * g, p + Vector3(0, 0.1 * g, 0))

func _bar() -> void:
	_objet("res://assets/club/bar.glb", Vector3(-182.55, H, -82.0), PI)
	# le meuble des bouteilles, contre le mur
	_pave("boiserie", Vector3(-184.9, H, Z0 + 0.12), Vector3(-180.2, H + 0.9, Z0 + 0.44), 0.01)
	for s in [-184.9, -183.35, -181.75, -180.25]: _pave("boiserie", Vector3(s, H + 0.9, Z0 + 0.12), Vector3(s + 0.05, H + 2.2, Z0 + 0.36), 0.006)
	var rng := RandomNumberGenerator.new(); rng.seed = 19
	for k in 3:
		var y := H + 0.9 + k * 0.42
		_pave("boiserie", Vector3(-184.9, y - 0.03, Z0 + 0.12), Vector3(-180.2, y, Z0 + 0.38), 0.005)
		var bx := -184.78
		while bx < -180.35:
			if rng.randf() < 0.72 and absf(fmod(bx + 184.9, 1.55) - 0.03) > 0.06:
				_bouteille(Vector3(bx, y, Z0 + rng.randf_range(0.2, 0.3)), ["vin", "whisky", "gin", "whisky"][rng.randi() % 4], rng.randf_range(0.9, 1.12))
			bx += rng.randf_range(0.095, 0.16)
	_pave("boiserie", Vector3(-184.95, H + 2.2, Z0 + 0.12), Vector3(-180.15, H + 2.28, Z0 + 0.42), 0.01)
	# le coin lecture
	_pave("tapis", Vector3(-186.2, H, -78.0), Vector3(-183.6, H + 0.012, -75.9))
	_objet("res://assets/club/fauteuil.glb", Vector3(-185.75, H, -76.95), PI * 0.42)
	_cyl("boiserie", 0.3, 0.035, Vector3(-184.4, H + 0.52, -76.3)); _cyl("laiton", 0.025, 0.5, Vector3(-184.4, H + 0.27, -76.3)); _cyl("laiton", 0.18, 0.03, Vector3(-184.4, H + 0.015, -76.3))
	_bouteille(Vector3(-184.45, H + 0.54, -76.35), "whisky", 1.0)
	# l'accueil
	_pave("boiserie", Vector3(-179.0, H, -77.5), Vector3(-178.4, H + 1.02, -76.0), 0.012)
	_pave("vert", Vector3(-179.05, H + 1.02, -77.55), Vector3(-178.35, H + 1.06, -75.95), 0.008)
	_pave("laiton", Vector3(-179.02, H + 0.1, -77.4), Vector3(-179.0, H + 0.16, -76.1))
	_cat("ph/clipboard", Vector3(-178.7, H + 1.07, -76.4), 1.2)
	# le râtelier de clubs, contre la cloison du vestiaire
	_pave("boiserie", Vector3(-186.38, H, -82.35), Vector3(-186.02, H + 0.12, -80.15), 0.01)
	_pave("boiserie", Vector3(-186.38, H + 0.95, -82.35), Vector3(-186.12, H + 1.0, -80.15), 0.006)
	_pave("vert", Vector3(-186.38, H + 0.12, -82.35), Vector3(-186.34, H + 1.5, -80.15), 0.0)
	for s in [-82.35, -80.2]: _pave("boiserie", Vector3(-186.38, H, s), Vector3(-186.05, H + 1.5, s + 0.05), 0.006)
	var golf: PackedScene = load("res://assets/melee/golf.glb") if ResourceLoader.exists("res://assets/melee/golf.glb") else null
	for k in 6:
		if golf == null or k == 3: continue                # celui qui manque, Hubert l'a
		var n: Node3D = golf.instantiate()
		n.position = Vector3(-186.2, H + 1.02, -82.1 + k * 0.33)
		n.rotation = Vector3(PI, PI / 2 + 0.2, 0.0)
		add_child(n)
	# tableaux : le parcours, les présidents
	_tableau(Vector3(-182.6, 0, 0), "x", Z0 + 0.13, 2.62, 1.3, 0.5, 0)
	_tableau(Vector3(0, 0, -76.4), "z", XA + 0.13, 1.85, 0.7, 0.9, 1)
	_tableau(Vector3(0, 0, -80.9), "z", XB - 0.13, 1.85, 1.3, 0.85, 2)
	_tableau(Vector3(0, 0, -82.9), "z", XB - 0.13, 1.85, 0.7, 0.9, 3)

const TOILES := ["sous_affiche_1", "sous_affiche_2", "sous_affiche_3", "sous_affiche_5"]
## Un cadre doré et sa toile : un green peint (ciel, collines, drapeau), dessiné à la main.
func _tableau(p: Vector3, axe: String, mur: float, y: float, l: float, h: float, n: int) -> void:
	var s := signf(CENTRE.y - mur) if axe == "x" else signf(CENTRE.x - mur)
	if mur > XB: s = 1.0 if mur < -175.0 else -1.0
	var c := Vector3(p.x, y, mur + s * 0.02) if axe == "x" else Vector3(mur + s * 0.02, y, p.z)
	var t := Vector3(l, h, 0.03) if axe == "x" else Vector3(0.03, h, l)
	var id: String = {2: "bat/tableau", 4: "bat/tableau2"}.get(n, "")
	if id != "" and Cat.has(id):                              # deux vraies peintures encadrées (Sketchfab)
		var bb := Modeles.boite(id).size
		var yaw := (0.0 if s > 0.0 else PI) if axe == "x" else (PI / 2 if s > 0.0 else -PI / 2)
		Modeles.pose(self, id, c - Vector3(0, bb.y * 0.5 * l / bb.x, 0), yaw, l / bb.x, 30.0); return
	_pave("laiton", c - t * 0.5, c + t * 0.5, 0.008)
	var q := MeshInstance3D.new()
	var me := QuadMesh.new(); me.size = Vector2(l - 0.12, h - 0.12)
	q.mesh = me
	q.position = c + (Vector3(0, 0, s * 0.018) if axe == "x" else Vector3(s * 0.018, 0, 0))
	q.rotation.y = (0.0 if s > 0.0 else PI) if axe == "x" else (PI / 2 if s > 0.0 else -PI / 2)
	var m := StandardMaterial3D.new()
	m.albedo_texture = _toile(n); m.roughness = 0.55
	q.material_override = m
	q.visibility_range_end = 30.0
	add_child(q)

func _toile(n: int) -> ImageTexture:
	var im := Image.create(256, 192, true, Image.FORMAT_RGB8)
	var br := FastNoiseLite.new(); br.seed = 40 + n; br.frequency = 0.02; br.fractal_octaves = 4
	var br2 := FastNoiseLite.new(); br2.seed = 9 + n; br2.frequency = 0.11; br2.fractal_octaves = 3
	var fx := 90.0 + 40.0 * (n % 3)
	for y in 192:
		for x in 256:
			var touche := br2.get_noise_2d(x * 0.6, y * 1.7) * 0.10
			var hor := 82.0 + br.get_noise_1d(x * 0.8) * 34.0
			var mid := 112.0 + br.get_noise_1d(x * 1.3 + 300.0) * 22.0
			var c := Color(0.52, 0.62, 0.68).lerp(Color(0.88, 0.80, 0.64), clampf(y / 95.0, 0, 1))
			c = c.lerp(Color(0.92, 0.9, 0.84), clampf(br.get_noise_2d(x * 0.7, y * 2.0) * 2.0, 0, 0.7))
			if y > hor: c = Color(0.24, 0.32, 0.26).lerp(Color(0.36, 0.42, 0.28), clampf((y - hor) / 40.0, 0, 1))
			if y > mid: c = Color(0.28, 0.42, 0.16).lerp(Color(0.42, 0.54, 0.22), clampf((y - mid) / 60.0, 0, 1))
			var gx := (x - fx) / 62.0; var gy := (y - 150.0) / 17.0
			if gx * gx + gy * gy < 1.0: c = Color(0.52, 0.66, 0.30)
			if absf(x - fx) < 1.2 and y > 92 and y < 151: c = Color(0.92, 0.9, 0.82)
			if x > fx and x < fx + 20 and y > 92 and y < 104 - (x - fx) * 0.3 and y > 92 + (x - fx) * 0.3: c = Color(0.68, 0.12, 0.10)
			im.set_pixel(x, y, Color(c.r + touche, c.g + touche, c.b + touche * 0.8) * 0.82)
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

func _vestiaire() -> void:
	_cat("ph/painted_wooden_bench", Vector3(-190.1, H, -79.9), PI / 2)
	_cat("ph/ammo_box", Vector3(-192.45, H, -77.2), 0.3)
	_objet("res://assets/club/sac_golf.glb", Vector3(-187.05, H, -83.5), 0.6)
	_objet("res://assets/club/sac_golf.glb", Vector3(-187.6, H, -83.65), 2.1)
	# portemanteau : une planche et ses patères
	_pave("boiserie", Vector3(-191.4, H + 1.65, Z1 - 0.16), Vector3(-189.0, H + 1.77, Z1 - 0.12), 0.006)
	# miroir et lavabo : une vasque contre le mur du nord
	_pave("blanc", Vector3(-191.3, H, Z0 + 0.12), Vector3(-190.4, H + 0.82, Z0 + 0.55), 0.01)
	_pave("creme", Vector3(-191.36, H + 0.82, Z0 + 0.1), Vector3(-190.34, H + 0.87, Z0 + 0.6), 0.01)

func _salon() -> void:
	_pave("tapis", Vector3(-177.4, H, -83.0), Vector3(-173.6, H + 0.012, -78.8))
	# le billard
	var a := Vector3(-176.25, H, -82.25); var b := Vector3(-174.75, H, -79.55)
	_pave("boiserie", a + Vector3(0.06, 0.5, 0.06), Vector3(b.x - 0.06, H + 0.76, b.z - 0.06), 0.02)
	_pave("feutre", Vector3(a.x + 0.13, H + 0.75, a.z + 0.13), Vector3(b.x - 0.13, H + 0.785, b.z - 0.13))
	for s in [[a.x, a.x + 0.13, a.z, b.z], [b.x - 0.13, b.x, a.z, b.z], [a.x + 0.13, b.x - 0.13, a.z, a.z + 0.13], [a.x + 0.13, b.x - 0.13, b.z - 0.13, b.z]]:
		_pave("boiserie", Vector3(s[0], H + 0.72, s[2]), Vector3(s[1], H + 0.84, s[3]), 0.02)
	for px in [a.x + 0.16, b.x - 0.16]:
		for pz in [a.z + 0.2, b.z - 0.2]: _cyl("boiserie", 0.075, 0.52, Vector3(px, H + 0.26, pz), 0.05)
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	var bille := SphereMesh.new(); bille.radius = 0.028; bille.height = 0.056; bille.radial_segments = 14; bille.rings = 7
	for k in 8: _aj(["creme", "tapis", "vert", "laiton"][k % 4], bille, Transform3D(Basis(), Vector3(rng.randf_range(a.x + 0.25, b.x - 0.25), H + 0.813, rng.randf_range(a.z + 0.3, b.z - 0.3))))
	_aj("parquet", Bloc.cyl(0.011, 1.45, 10, 0.002, 0.006), Transform3D(Basis(Vector3(0, 1, 0), 0.4) * Basis(Vector3(1, 0, 0), PI / 2), Vector3(-175.5, H + 0.86, -80.7)))
	# la cheminée
	var vraie := Cat.has("bat/cheminee")
	if vraie: Modeles.pose(self, "bat/cheminee", Vector3(-175.5, H, Z0 + 0.1 + 0.36), 0.0, 1.13)
	if not vraie: _pave("brique", Vector3(-176.6, H, Z0 + 0.1), Vector3(-176.2, H + 1.1, Z0 + 0.6)); _pave("brique", Vector3(-174.8, H, Z0 + 0.1), Vector3(-174.4, H + 1.1, Z0 + 0.6))
	if not vraie: _pave("brique", Vector3(-176.2, H + 0.8, Z0 + 0.1), Vector3(-174.8, H + 1.1, Z0 + 0.6))
	_pave("brique", Vector3(-176.15, H + (1.46 if vraie else 1.2), Z0 + 0.1), Vector3(-174.85, HP, Z0 + 0.42))
	if not vraie: _pave("noir", Vector3(-176.2, H, Z0 + 0.1), Vector3(-174.8, H + 0.8, Z0 + 0.13)); _pave("boiserie", Vector3(-176.75, H + 1.1, Z0 + 0.1), Vector3(-174.25, H + 1.2, Z0 + 0.7), 0.015)
	for k in 3: _aj("noir", Bloc.cyl(0.055, 0.7, 10), Transform3D(Basis(Vector3(0, 1, 0), 0.3 * k - 0.3) * Basis(Vector3(0, 0, 1), PI / 2), Vector3(-175.5, H + 0.07 + 0.07 * (k % 2), Z0 + 0.35 + 0.05 * k)))
	# le sac d'Hubert, et le bras du trésorier
	_objet("res://assets/club/sac_golf.glb", Vector3(-177.55, H, -78.0), 0.5)
	_bras("r_costume", Vector3(-177.5, H + 0.98, -77.98))
	# les coupes
	_pave("boiserie", Vector3(-173.55, H, -78.2), Vector3(X1 - 0.12, H + 0.95, -76.4), 0.012)
	_objet("res://assets/club/coupes.glb", Vector3(-173.33, H + 0.95, -77.3), PI / 2)
	_objet("res://assets/club/fauteuil.glb", Vector3(-177.35, H, -76.8), PI * 0.6)
	_tableau(Vector3(0, 0, -77.3), "z", XB + 0.13, 1.85, 1.1, 0.8, 4)

## Un avant-bras (assets/gore) debout, la main en l'air.
func _bras(mk: String, at: Vector3) -> void:
	var p := "res://assets/gore/%s_bras_d.res" % mk
	if not ResourceLoader.exists(p): return
	var me: ArrayMesh = load(p)
	var bb := me.get_aabb()
	var c := bb.get_center()
	var mi := MeshInstance3D.new()
	mi.mesh = me; mi.name = "Bras_du_tresorier"
	var src: Array = me.get_meta("src")
	var mod: Node3D = Zombie._model_info(mk).scene.instantiate()
	for k in me.get_surface_count():
		for m in mod.find_children(String(src[k][0]), "MeshInstance3D", true, false): mi.set_surface_override_material(k, m.get_active_material(int(src[k][1])))
	mod.free()
	var e := 0.44 / maxf(bb.size.x, maxf(bb.size.y, bb.size.z))
	mi.transform = Transform3D(Basis(Quaternion(c.normalized(), Vector3(0.12, 1, 0.05).normalized())).scaled(Vector3.ONE * e), at)
	add_child(mi)

func _lettres(t: String, p: Vector3, h: float, mat: String, yaw := 0.0) -> void:
	var tm := TextMesh.new()
	tm.font = Paint.font("serif_b"); tm.text = t; tm.font_size = 64; tm.pixel_size = h / 46.0; tm.depth = 0.02
	var mi := MeshInstance3D.new()
	mi.mesh = tm; mi.material_override = _mat(mat); mi.position = p; mi.rotation.y = yaw
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 70.0
	add_child(mi)

func _lampe(p: Vector3, e: float, r: float, abat := true) -> void:
	var o := OmniLight3D.new()
	o.position = p - Vector3(0, 0.12, 0); o.light_color = Color(1.0, 0.86, 0.70); o.light_energy = e * 1.5; o.omni_range = r * 1.5; o.omni_attenuation = 0.8
	o.distance_fade_enabled = true; o.distance_fade_begin = 28.0; o.distance_fade_length = 10.0
	add_child(o)
	if not abat: return
	if Cat.has("bat/lampe"):                              # la vraie suspension (Sketchfab) : sa tige va jusqu'au plafond
		_poses("bat/lampe", Transform3D(Basis.from_scale(Vector3(1.3, maxf(0.5, HP - p.y + 0.1), 1.3)), p - Vector3(0, 0.1, 0))); return
	for n in [["laiton", 0.012, HP - p.y, Vector3(p.x, (HP + p.y) * 0.5, p.z), 0.012], ["laiton", 0.24, 0.16, p + Vector3(0, 0.06, 0), 0.07], ["lampe", 0.19, 0.012, p - Vector3(0, 0.02, 0), 0.19]]:
		var mi := MeshInstance3D.new()
		mi.mesh = Bloc.cyl(n[1], n[2], 20, 0.003, n[4]); mi.material_override = _mat(n[0]); mi.position = n[3]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 60.0
		add_child(mi)

func _lumieres() -> void:
	_lampe(Vector3(-183.4, 2.2, -82.0), 1.5, 6.0); _lampe(Vector3(-181.6, 2.2, -82.0), 1.1, 5.0)
	_lampe(Vector3(-182.4, 2.35, -78.0), 1.4, 6.5); _lampe(Vector3(-190.0, 2.45, -79.8), 1.0, 6.5)
	_lampe(Vector3(-175.5, 1.95, -81.5), 1.3, 5.0); _lampe(Vector3(-175.5, 1.95, -80.3), 1.1, 5.0)
	_lampe(Vector3(-182.2, 2.5, -74.0), 0.9, 6.0, false)

func _porte_salon() -> void:
	_porte = Node3D.new()
	_porte.position = Vector3(PORTE.x, H, PORTE.y + 0.54)
	add_child(_porte)
	var v := MeshInstance3D.new()
	v.mesh = Bloc.box(Vector3(0.055, 2.1, 1.06), 0.006); v.material_override = _mat("boiserie"); v.position = Vector3(0, 1.05, -0.54)
	_porte.add_child(v)
	for s in [-1.0, 1.0]:
		for y in [0.55, 1.5]:
			var p := MeshInstance3D.new()
			p.mesh = Bloc.box(Vector3(0.02, 0.72, 0.78), 0.012); p.material_override = _mat("boiserie"); p.position = Vector3(s * 0.03, y, -0.54)
			_porte.add_child(p)
		var b := MeshInstance3D.new()
		b.mesh = Bloc.cyl(0.03, 0.06, 14); b.material_override = _mat("laiton"); b.position = Vector3(s * 0.06, 1.0, -0.97); b.rotation.z = PI / 2
		_porte.add_child(b)
	_fermer()

func _fermer() -> void:
	ouvert = false
	_porte.rotation.y = 0.0
	if _verrou.is_empty():
		_verrou = Grid.barrer(PORTE.x - 0.1, PORTE.y - 0.58, PORTE.x + 0.1, PORTE.y + 0.58, 2.2)
		Grid.invalidate_nav()

func _ouvrir() -> void:
	ouvert = true
	if not _verrou.is_empty():
		Grid.debarrer(_verrou)
		_verrou = []
		Grid.invalidate_nav()
	Sfx.play3d("clunk", Relief.p(PORTE.x, 1.0, PORTE.y), -4.0)

# ------------------------------------------------------------------ pendant la partie
func reset() -> void:
	crie = false; _crie = 0.0
	_fermer()

func tick(dt: float) -> void:
	if G.equipe == null or not G.equipe.gens.has("hubert"): return
	var P = G.player
	var d := Vector2(P.x, P.z).distance_to(PORTE)
	var libre: bool = G.equipe.gens.hubert.etat == 2
	if libre and not ouvert: _ouvrir()
	_porte.rotation.y = lerpf(_porte.rotation.y, 1.75 if ouvert else 0.0, 1.0 - exp(-5.0 * dt))
	if libre or d > 40.0 or G.mode == "cine":
		if _attend: _attend.queue_free(); _attend = null
		return
	if _attend == null and Humain.existe("hubert"):       # on l'aperçoit par la fenêtre du salon, son fer à la main
		_attend = Humain.creer("hubert")
		add_child(_attend)
		_attend.position = Vector3(HUBERT.x, H, HUBERT.y); _attend.rotation.y = -PI / 2
		_attend.jouer("nerveux", 0.0); _attend.humeur = "peur"
	if G.mode != "play": return
	_crie -= dt
	if d < 8.0 and dedans(P.x, P.z) and _crie <= 0.0 and not G.voix.occupe() and not G.voix.radio_parle():
		_crie = 45.0
		if not crie: G.say("QUELQU'UN S'EST ENFERMÉ DANS LE SALON DES TROPHÉES", Color("#ffd84a"))
		crie = true
		var s: AudioStream = G.voix._son("jn_062_1")
		if s: _voix.stream = s; _voix.play()

func interact() -> Variant:
	var P = G.player
	if ouvert or absf(P.y - Relief.h(PORTE.x, PORTE.y)) > 1.0 or Vector2(P.x, P.z).distance_to(PORTE) > 1.9: return null
	var k: String = G.shop.key()
	return {"text": func(): return k + "  Frapper à la porte du salon", "use": frapper}

func frapper() -> void:
	Sfx.play3d("clunk", Relief.p(PORTE.x, 1.3, PORTE.y), -2.0)
	_voix.stop()
	if G.reseau.invite and G.reseau.ami_la() and G.reseau.has_method("sauver"): pass
	G.cendres.sauver_autre("hubert")
