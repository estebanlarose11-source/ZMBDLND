class_name Bowling
extends Node3D
## « Le Cosmos » (G.bowling) : le grand bowling du Centre-ville, entre la rue de la bijouterie et le bourg.
##  - le hall : 8 pistes jouables (pistes.gd), le comptoir à chaussures, le jukebox, la salle d'arcade ;
##  - la mezzanine (3,60 m) : le salon, le bureau du patron ;
##  - le grenier (7,40 m) sous le grand toit : derrière la bibliothèque du bureau, un escalier caché. La planche aux
##    esprits y attend (esprits.gd). Quête à côté de l'histoire : on la fait ou on ne la fait pas.
## Un seul sol par endroit (sol) : ce qui est sous la mezzanine et sous le grenier est muré. Tout est construit ici.

const X0 := 136.0
const X1 := 164.0
const Z0 := 32.0
const Z1 := 78.0
const H := 0.06                        # le hall
const M := 3.6                         # la mezzanine
const A := 7.4                         # le grenier
const HP := 7.0                        # plafond du hall
const EP := 0.24
const XA := 152.6                      # pistes · arcade
const ZA := 48.0                       # arcade · entrée
const ZM := 64.0                       # bord de la mezzanine
const XM := 152.2                      # mezzanine · escalier
const XE := 154.5                      # escalier · murs pleins
const XG := 155.5                      # le grenier commence
const ZG := 62.0                       # le grand toit commence
const ZF := 70.0                       # son faîte
const TOIT0 := 9.4                     # bas de pente
const TOIT1 := 13.2                    # faîte
const PORTE := 56.0                    # l'entrée, sur la rue (est)
const BUREAU := Vector2(146.5, 74.6)
const PASSAGE := Vector2(149.5, 76.7)  # la bibliothèque
const CENTRE := Vector2(148.0, 60.0)
const PLANCHE := Vector2(160.0, 70.0)  # la table aux esprits
const GRENIER_IN := Vector3(157.0, 76.6, -PI / 2.0 + 0.35)
const PLACARD := Vector2(158.6, 62.55) # le placard de Gégé (l'Aspire Z)
# pistes : 8, larges de 1,05 m, une tous les 2 m
const PX := 136.3
const PAS := 2.0
const LARG := 1.05
const ZQ := 35.0                       # la quille de tête
const ZFAUTE := 53.0                   # la ligne de faute
const HPISTE := 0.10

## Murs : [axe, place, début, fin, [ouvertures : place, largeur, bas, haut (au-dessus du niveau 0)], bas, haut, dehors (-1, 1, 0 : cloison)]
static func murs() -> Array:
	return [
		["x", Z0, X0, X1, [[156.0, 1.6, 4.4, 5.6], [160.5, 1.6, 4.4, 5.6]], 0.0, 8.0, -1],
		["x", Z1, X0, X1, [[138.6, 1.5, M + 1.0, M + 2.5], [141.6, 1.5, M + 1.0, M + 2.5]], 0.0, TOIT0, 1],
		["z", X0, Z0, ZG, [[39.0, 2.0, 4.6, 6.0], [45.0, 2.0, 4.6, 6.0], [51.0, 2.0, 4.6, 6.0], [57.0, 2.0, 4.6, 6.0]], 0.0, 8.0, -1],
		["z", X0, ZG, Z1, [[67.0, 1.8, M + 0.9, M + 2.5], [74.0, 1.8, M + 0.9, M + 2.5]], 0.0, TOIT0, -1],
		["z", X1, Z0, ZG, [[40.6, 3.0, 0.9, 2.8], [51.4, 3.6, 0.5, 3.0], [PORTE, 2.7, 0.0, 2.6], [59.8, 2.2, 0.5, 3.0]], 0.0, 8.0, 1],
		["z", X1, ZG, Z1, [], 0.0, TOIT0, 1],
		["z", XA, Z0, ZA, [], 0.0, HP, 0],
		["x", ZA, XA, X1, [[158.6, 5.4, 0.0, 2.8]], 0.0, HP, 0],
		["z", XE, ZG, 72.1, [], 0.0, HP, 0],
		["x", ZG, XE, X1, [], 0.0, HP, 0],
		["x", 72.2, 143.6, XE, [], M, HP, 0],
		["z", 143.6, 72.2, Z1, [[74.5, 1.25, M, M + 2.2]], M, HP, 0],
		["x", 75.5, 149.5, XG, [], M, A + 2.4, 0],
		["z", 149.5, 75.5, Z1, [[76.7, 1.3, M, M + 2.1]], M, HP, 0],
		["z", XG, ZG, 75.5, [], A, TOIT0, 0],
	]

## Ce qui arrête les corps, en plus des murs : x0, z0, x1, z1, hauteur (depuis le niveau 0).
const MEUBLES := [
	[136.0, 35.28, 152.6, 35.36, 0.0],                                                  # le bout des pistes
	[137.95, 54.2, 138.65, 55.9, 0.75], [141.95, 54.2, 142.65, 55.9, 0.75], [145.95, 54.2, 146.65, 55.9, 0.75], [149.95, 54.2, 150.65, 55.9, 0.75],
	[137.25, 59.3, 139.35, 60.35, 0.75], [141.25, 59.3, 143.35, 60.35, 0.75], [145.25, 59.3, 147.35, 60.35, 0.75], [149.25, 59.3, 151.35, 60.35, 0.75],
	[138.0, 62.4, 149.6, 64.0, 1.15],                                                   # le comptoir
	[136.0, 63.9, XM, 64.1, M + 0.45],                                                  # le garde-corps de la mezzanine
	[XM - 0.06, 62.3, XM + 0.06, 64.0, 1.5], [XM - 0.06, 64.0, XM + 0.06, 70.0, M + 0.45],   # les rampes de l'escalier
	[XM, 72.1, XG, 75.5, 9.8], [XE, 70.0, XG, 72.1, 9.8], [XE, 62.0, XG, 70.0, 9.8],
	# arcade
	[153.0, 33.0, 162.6, 34.1, 1.7], [152.75, 36.0, 153.9, 43.4, 1.7], [162.4, 44.4, 163.6, 46.9, 1.9], [156.7, 38.6, 159.3, 40.0, 0.85],
	# l'entrée : canapé, jukebox, pince, lits de camp
	[155.4, 60.9, 157.6, 61.9, 0.8], [160.9, 61.2, 161.9, 61.9, 1.5], [153.0, 48.3, 154.6, 49.2, 1.7], [162.5, 57.6, 163.3, 59.5, 0.5], [160.6, 49.0, 161.4, 50.9, 0.5],
	# la mezzanine : bar, canapés, tables
	[136.1, 69.0, 137.3, 72.6, M + 1.1], [139.1, 66.9, 141.2, 67.9, M + 0.75], [145.3, 66.9, 147.4, 67.9, M + 0.75], [139.3, 75.9, 141.4, 77.0, M + 0.75],
	# le bureau
	[146.2, 73.9, 148.3, 74.8, M + 0.8], [144.0, 77.2, 145.3, 77.85, M + 1.0], [150.1, 72.4, 151.4, 73.0, M + 1.9], [151.4, 74.2, 152.1, 75.3, M + 0.7],
	# le grenier
	[159.4, 69.5, 160.6, 70.5, A + 0.75], [157.9, 62.1, 159.3, 63.0, A + 2.1], [161.9, 63.0, 163.7, 64.6, A + 0.9], [155.7, 63.4, 156.7, 65.8, A + 1.0],
	[162.6, 75.6, 163.8, 77.7, A + 1.1], [155.7, 71.4, 156.5, 73.4, A + 1.2],
]
## Les volumes pleins sous les sols hauts (balles, regards) : x0, z0, x1, z1, dessus.
static var _dalles: Array = []
static func dalles() -> Array:
	if _dalles.is_empty():
		_dalles = [[X0, ZM, XM, Z1, M], [XM, 70.0, XE, 72.1, M], [XG, ZG, X1, Z1, A]]
		for k in 8:
			_dalles.append([XM, ZG + k, XE, ZG + k + 1.0, lerpf(H, M, (k + 0.5) / 8.0)])
			_dalles.append([149.5 + k * 0.75, 75.5, 149.5 + (k + 1) * 0.75, Z1, lerpf(M, A, (k + 0.5) / 8.0)])
	return _dalles

## Les points de fouille : [id, sorte, x, h, z, orientation, {nom, avant_x, avant_z}]
const SPOTS := [
	["bow_comptoir", "comptoir", 143.0, 1.15, 62.9, PI, {"nom": "le comptoir à chaussures", "avant_x": 143.0, "avant_z": 62.0}],
	["bow_caisse", "caisse", 147.6, 1.15, 62.9, PI, {"nom": "la caisse du bowling", "avant_x": 147.6, "avant_z": 62.0}],
	["bow_medic", "medic", 162.9, 0.6, 58.0, -PI / 2, {"nom": "le sac de l'infirmier", "avant_x": 162.0, "avant_z": 58.2}],
	["bow_mil", "caisse_mil", 161.0, 0.6, 50.9, 0.0, {"nom": "la caisse de l'armée", "avant_x": 160.2, "avant_z": 51.4}],
	["bow_pince", "caisse", 163.0, 1.0, 45.6, -PI / 2, {"nom": "la machine à pince", "avant_x": 161.9, "avant_z": 45.6}],
	["bow_bar", "comptoir", 136.8, M + 1.1, 70.6, PI / 2, {"nom": "le bar de la mezzanine", "avant_x": 137.8, "avant_z": 70.6}],
	["bow_bureau", "bureau", 147.2, M + 0.8, 74.2, PI, {"nom": "le bureau du patron", "avant_x": 147.2, "avant_z": 73.4}],
	["bow_classeur", "commode", 144.6, M + 1.0, 77.5, PI, {"nom": "le classeur du patron", "avant_x": 144.6, "avant_z": 76.7}],
	["bow_malle", "commode", 162.8, A + 0.9, 63.8, PI, {"nom": "la malle du grenier", "avant_x": 162.6, "avant_z": 65.2}],
]

static func dans(x: float, z: float, m := 0.0) -> bool:
	return x > X0 - m and x < X1 + m and z > Z0 - m and z < Z1 + m

static func grenier(x: float, z: float) -> bool:
	return x > XG and x < X1 and z > ZG and z < Z1

## La hauteur du sol, partout dans la maison.
static func sol(x: float, z: float) -> float:
	if z >= 75.5 and x >= 149.5: return A if x >= XG else M + (A - M) * (x - 149.5) / (XG - 149.5)
	if x >= XM and x < XE and z >= ZG: return minf(M, H + (M - H) * (z - ZG) / 8.0)
	if x >= XE and z >= ZG: return A
	if z >= ZM: return M
	if z < ZFAUTE and x < XA and x > PX and x < PX + PAS * 8.0: return HPISTE
	return H

## Où la balle s'arrête sur les sols hauts, les plafonds et le toit (Grid.ray_t ne connaît que le niveau 0).
static func rayon(o: Vector3, d: Vector3, mx: float) -> float:
	if maxf(o.x, o.x + d.x * mx) < X0 or minf(o.x, o.x + d.x * mx) > X1 or maxf(o.z, o.z + d.z * mx) < Z0 or minf(o.z, o.z + d.z * mx) > Z1: return mx
	var best := mx
	var i := Vector3(1.0 / (d.x if absf(d.x) > 1e-9 else 1e-9), 1.0 / (d.y if absf(d.y) > 1e-9 else 1e-9), 1.0 / (d.z if absf(d.z) > 1e-9 else 1e-9))
	for b in dalles():
		var t := _boite(o, i, b[0], -1.0, b[1], b[2], b[4], b[3])
		if t < best: best = t
	var p := _boite(o, i, X0, HP, Z0, X1, HP + 0.3, ZG)
	if p < best: best = p
	p = _boite(o, i, X0, HP, ZG, XG, HP + 0.3, 75.5)
	if p < best: best = p
	return best

static func _boite(o: Vector3, i: Vector3, x0: float, y0: float, z0: float, x1: float, y1: float, z1: float) -> float:
	var ax := (x0 - o.x) * i.x; var bx := (x1 - o.x) * i.x
	var ay := (y0 - o.y) * i.y; var by := (y1 - o.y) * i.y
	var az := (z0 - o.z) * i.z; var bz := (z1 - o.z) * i.z
	var a := maxf(maxf(minf(ax, bx), minf(ay, by)), minf(az, bz))
	var b := minf(minf(maxf(ax, bx), maxf(ay, by)), maxf(az, bz))
	return a if a < b and a > 0.0 else INF

static func stamp() -> void:
	for z in range(int(Z0), int(Z1)):
		for x in range(int(X0), int(X1)):
			var c := Grid.cell_at(x + 0.5, z + 0.5)
			if c >= 0: Grid.solid[c] = 0.0; Grid.post.erase(c)
	for m in murs():
		var haut: float = 14.0 if m[7] != 0 or m[6] > HP else HP
		var a: float = m[2]
		var bords: Array = m[4].duplicate()
		bords.sort_custom(func(p, q): return p[0] < q[0])
		for t in bords:
			_barre(m, a, t[0] - t[1] * 0.5, haut)
			if t[2] > m[5]: _barre(m, t[0] - t[1] * 0.5, t[0] + t[1] * 0.5, t[2])
			a = t[0] + t[1] * 0.5
		_barre(m, a, m[3], haut)
	for b in MEUBLES: Grid.add_mince(b[0], b[1], b[2], b[3], b[4])

static func _barre(m: Array, a: float, b: float, h: float) -> void:
	if b - a < 0.02: return
	if m[0] == "x": Grid.add_mince(a, m[1] - EP * 0.5, b, m[1] + EP * 0.5, h)
	else: Grid.add_mince(m[1] - EP * 0.5, a, m[1] + EP * 0.5, b, h)

static func dessine(im: Image, k: int) -> void:
	var o := Quartiers.ZONE.position
	var r := func(x0: float, z0: float, x1: float, z1: float, c: Color) -> void:
		im.fill_rect(Rect2i(int((x0 - o.x) * k), int((z0 - o.y) * k), maxi(1, int((x1 - x0) * k)), maxi(1, int((z1 - z0) * k))), c)
	r.call(X0, Z0, X1, Z1, Color(0.23, 0.235, 0.25, 0.96))
	for i in 8: r.call(PX + PAS * i + 0.45, 35.3, PX + PAS * i + 1.55, ZFAUTE, Color(0.46, 0.38, 0.27, 0.96))
	r.call(X0, ZM, XM, Z1, Color(0.30, 0.29, 0.33, 0.96))
	r.call(XM, ZG, XE, 70.0, Color(0.38, 0.37, 0.40, 0.96))
	for m in murs():
		if m[1] == 75.5 or m[1] == 149.5 or m[1] == XG: continue           # l'escalier caché n'est pas sur le plan
		if m[0] == "x": r.call(m[2], m[1] - 0.2, m[3], m[1] + 0.2, Color(0.62, 0.6, 0.55, 1.0))
		else: r.call(m[1] - 0.2, m[2], m[1] + 0.2, m[3], Color(0.62, 0.6, 0.55, 1.0))

# ------------------------------------------------------------------ construction
var pistes: Pistes
var _st := {}                          # matière → SurfaceTool
var _m := {}
var _biblio: Node3D
var _verrou: Array = []
var ouvert := false                    # le passage du grenier
var cle := false                       # la clé de la bibliothèque
var _t := 0.0
var _boule_disco: MeshInstance3D
var _spots: Array[SpotLight3D] = []
var _neons: Array = []                 # [lumière, énergie]
var _musique: AudioStreamPlayer3D
var danse := 0.0                       # les lumières dansent encore ce temps
var disque := 0.0                      # le jukebox : les morts dansent, au début
var _dit := {}

func _mat(n: String) -> Material:
	if _m.has(n): return _m[n]
	var d: Array = {
		"parquet": ["club/tex/herringbone_parquet", Color(0.92, 0.80, 0.62), 0.55, 0.45], "bois": ["club/tex/dark_wood", Color(0.60, 0.42, 0.32), 0.6, 0.7],
		"brique": ["club/tex/red_brick_03", Color(0.80, 0.70, 0.66), 0.6, 1.0], "tapis": ["club/tex/dirty_carpet", Color(0.45, 0.13, 0.16), 0.8, 1.0],
		"plafond": ["ph/tex/white_plaster_rough_01", Color(0.24, 0.22, 0.32), 0.5, 1.0], "platre": ["ph/tex/white_plaster_rough_01", Color(0.52, 0.46, 0.62), 0.5, 1.0],
		"sombre": ["ph/tex/white_plaster_rough_01", Color(0.34, 0.29, 0.50), 0.5, 1.0], "creme": ["ph/tex/worn_cracked_plaster", Color(0.92, 0.86, 0.74), 0.5, 1.0],
		"bardage": ["ph/tex/box_profile_metal_sheet", Color(0.17, 0.17, 0.30), 0.5, 0.75], "beton": ["ph/tex/concrete_wall_006", Color(0.75, 0.74, 0.72), 0.35, 1.0],
		"dalle": ["ph/tex/concrete_pavement", Color(0.72, 0.71, 0.69), 0.4, 1.0], "ardoise": ["ph/tex/grey_roof_tiles", Color(0.62, 0.63, 0.70), 0.3333, 1.0],
		"planches": ["ph/tex/weathered_plank_siding", Color(0.62, 0.50, 0.40), 0.7, 1.0], "poutre": ["club/tex/dark_wood", Color(0.42, 0.30, 0.22), 0.6, 0.9],
		"noir": ["", Color(0.022, 0.022, 0.028), 1.0, 0.6], "gomme": ["", Color(0.045, 0.045, 0.05), 1.0, 0.85], "chrome": ["", Color(0.80, 0.80, 0.82), 1.0, 0.18],
		"laiton": ["", Color(0.74, 0.55, 0.27), 1.0, 0.32], "blanc": ["", Color(0.88, 0.87, 0.84), 1.0, 0.5], "rouge": ["", Color(0.50, 0.03, 0.05), 1.0, 0.35],
		"rose": ["", Color(1.0, 0.07, 0.42), 1.0, 0.6], "cyan": ["", Color(0.02, 0.62, 0.95), 1.0, 0.6], "or": ["", Color(1.0, 0.50, 0.06), 1.0, 0.6], "violet": ["", Color(0.36, 0.10, 1.0), 1.0, 0.6],
		"ampoule": ["", Color(1.0, 0.85, 0.62), 1.0, 0.6], "verre": ["", Color(0.55, 0.65, 0.75, 0.2), 1.0, 0.05], "cire": ["", Color(0.88, 0.84, 0.72), 1.0, 0.5],
		"moquette": ["bowling/tex/moquette.jpg", Color(1, 1, 1), 0.38, 0.95], "drap": ["ph/tex/rough_linen", Color(0.46, 0.44, 0.41), 0.8, 1.0],
	}[n]
	var m := StandardMaterial3D.new()
	m.albedo_color = d[1]; m.roughness = d[3]
	if String(d[0]).ends_with(".jpg"):
		m.albedo_texture = load("res://assets/" + d[0]); m.uv1_scale = Vector3.ONE * float(d[2])
	elif d[0] != "":
		var p := "res://assets/" + String(d[0])
		m.albedo_texture = load(p + "_diff.jpg")
		m.normal_enabled = true; m.normal_texture = load(p + "_nor.jpg")
		var arm: Texture2D = load(p + "_arm.jpg")
		m.roughness_texture = arm; m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.ao_enabled = true; m.ao_texture = arm; m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED; m.ao_light_affect = 0.4
		m.uv1_scale = Vector3.ONE * float(d[2])
	match n:
		"laiton", "chrome": m.metallic = 1.0
		"rose", "cyan", "or", "violet", "ampoule": m.emission_enabled = true; m.emission = d[1]; m.albedo_color = d[1] * 0.4; m.emission_energy_multiplier = 1.15
		"verre":
			_m[n] = Vitres.verre(d[1], d[3], 0.0, null, 1.0, 0.8)
			return _m[n]
		"verre_": m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.metallic_specular = 0.8; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_m[n] = m
	return m

func _image(n: String, lum := 0.0) -> StandardMaterial3D:
	if _m.has(n): return _m[n]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/bowling/tex/%s.jpg" % n); m.roughness = 0.7
	if lum > 0.0: m.emission_enabled = true; m.emission_texture = m.albedo_texture; m.emission_energy_multiplier = lum
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_m[n] = m
	return m

func _aj(mat: String, me: Mesh, t: Transform3D) -> void:
	if not _st.has(mat):
		_st[mat] = SurfaceTool.new(); (_st[mat] as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
	(_st[mat] as SurfaceTool).append_from(me, 0, t)

func _pave(mat: String, a: Vector3, b: Vector3, bev := 0.0) -> void:
	if (b - a).x < 0.004 or (b - a).y < 0.004 or (b - a).z < 0.004: return
	_aj(mat, Bloc.box(b - a, bev), Transform3D(Basis(), (a + b) * 0.5))

func _cyl(mat: String, r: float, h: float, p: Vector3, r2 := -1.0, B := Basis()) -> void:
	_aj(mat, Bloc.cyl(r, h, 14, 0.004, r2), Transform3D(B, p))

## Une épaisseur de mur entre deux hauteurs, avec ses trous.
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
		f.call(g, d, y0, minf(y1, o[2] + (0.0 if o[2] > m[5] else H)))
		f.call(g, d, maxf(y0, o[3]), y1)
		a = d
	f.call(a, m[3], y0, y1)

func _cadre(m: Array, o: Array, mat: String, vitre := true) -> void:
	var x: bool = m[0] == "x"
	var bx := func(mt: String, u0: float, u1: float, y0: float, y1: float, d0: float, d1: float) -> void:
		if x: _pave(mt, Vector3(u0, y0, m[1] + d0), Vector3(u1, y1, m[1] + d1), 0.006)
		else: _pave(mt, Vector3(m[1] + d0, y0, u0), Vector3(m[1] + d1, y1, u1), 0.006)
	var g: float = o[0] - o[1] * 0.5
	var d: float = o[0] + o[1] * 0.5
	var e := EP * 0.5 + 0.03
	bx.call(mat, g - 0.07, g + 0.03, o[2], o[3] + 0.07, -e, e)
	bx.call(mat, d - 0.03, d + 0.07, o[2], o[3] + 0.07, -e, e)
	bx.call(mat, g + 0.03, d - 0.03, o[3] - 0.03, o[3] + 0.07, -e, e)
	if o[2] <= m[5] or not vitre: return
	bx.call(mat, g, d, o[2] - 0.05, o[2] + 0.03, -e - 0.03, e + 0.03)
	var n := maxi(1, roundi(o[1] / 1.0))
	for k in range(1, n): bx.call(mat, g + (d - g) * k / n - 0.025, g + (d - g) * k / n + 0.025, o[2], o[3], -0.03, 0.03)
	bx.call("verre", g, d, o[2], o[3], -0.004, 0.004)

func _objet(p: String, at: Vector3, yaw: float, ech := 1.0) -> Node3D:
	if not ResourceLoader.exists(p): return null
	var n: Node3D = (load(p) as PackedScene).instantiate()
	n.position = at; n.rotation.y = yaw; n.scale = Vector3.ONE * ech
	add_child(n)
	return n

func _bo(id: String, at: Vector3, yaw := 0.0, ech := 1.0) -> Node3D: return _objet("res://assets/bowling/%s.glb" % id, at, yaw, ech)

func _cat(id: String, at: Vector3, yaw: float) -> Node3D:
	if not Cat.has(id): return null
	var n := Cat.inst(id)
	n.position = at; n.rotation.y = yaw
	add_child(n)
	return n

func _panneau(img: String, p: Vector3, l: float, h: float, yaw: float, lum := 0.0) -> MeshInstance3D:
	var q := QuadMesh.new(); q.size = Vector2(l, h)
	var mi := MeshInstance3D.new()
	mi.mesh = q; mi.material_override = _image(img, lum); mi.position = p; mi.rotation.y = yaw
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

func _lettres(t: String, p: Vector3, h: float, mat: String, yaw := 0.0, fin := 70.0, police := "inter_k") -> void:
	var tm := TextMesh.new()
	tm.font = Paint.font(police); tm.text = t; tm.font_size = 64; tm.pixel_size = h / 46.0; tm.depth = clampf(h * 0.12, 0.012, 0.12)
	var mi := MeshInstance3D.new()
	mi.mesh = tm; mi.material_override = _mat(mat); mi.position = p; mi.rotation.y = yaw
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = fin
	add_child(mi)

func _lampe(p: Vector3, c: Color, e: float, r: float, neon := false) -> OmniLight3D:
	var o := OmniLight3D.new()
	e *= 1.7
	o.position = p; o.light_color = c; o.light_energy = e; o.omni_range = r; o.omni_attenuation = 0.9
	o.distance_fade_enabled = true; o.distance_fade_begin = 34.0; o.distance_fade_length = 10.0
	add_child(o)
	if neon: _neons.append([o, e])
	return o

func build() -> void:
	_sols()
	_murs()
	_toits()
	_facade()
	_hall()
	_arcade()
	_entree()
	_escaliers()
	_mezzanine()
	_bureau()
	_grenier()
	Modeles.lots(self, _lots, 45.0)
	for k in _st:
		var mi := MeshInstance3D.new()
		mi.name = "Bowling_" + k
		(_st[k] as SurfaceTool).generate_tangents()
		mi.mesh = (_st[k] as SurfaceTool).commit()
		mi.material_override = _mat(k)
		if k in ["verre", "ampoule", "rose", "cyan", "or", "violet"]: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	_st.clear()
	_lumieres()
	pistes = Pistes.new(); pistes.name = "Pistes"; pistes.B = self
	add_child(pistes)
	pistes.build()
	_musique = AudioStreamPlayer3D.new()
	_musique.bus = "SFX"; _musique.unit_size = 9.0; _musique.max_distance = 70.0; _musique.position = Vector3(161.4, 1.2, 61.4)
	add_child(_musique)
	for gi in find_children("*", "GeometryInstance3D", true, false):
		gi.layers = 1 | Quartiers.LAYER_OUT
		if gi.visibility_range_end == 0.0: gi.visibility_range_end = 230.0
	print("BOWLING %d points, 8 pistes" % SPOTS.size())

func _sols() -> void:
	_pave("moquette", Vector3(X0, -0.3, 58.0), Vector3(XE, H, ZM))
	_pave("moquette", Vector3(XE, -0.3, ZA), Vector3(X1, H, ZG)); _pave("moquette", Vector3(XA, -0.3, ZA), Vector3(XE, H, 58.0))
	_pave("moquette", Vector3(XA, -0.3, Z0), Vector3(X1, H, ZA))
	_pave("parquet", Vector3(X0, -0.3, ZFAUTE), Vector3(XA, H, 58.0))
	_pave("laiton", Vector3(X0, H, 57.97), Vector3(XA, H + 0.012, 58.03))
	_pave("gomme", Vector3(X0, -0.3, Z0), Vector3(XA, 0.02, ZFAUTE))
	# l'allée jusqu'au trottoir
	_pave("dalle", Vector3(X1, -0.3, 53.4), Vector3(167.6, 0.05, 58.6))
	# la mezzanine et son dessous, le grenier
	_pave("moquette", Vector3(X0, M - 0.3, ZM - 1.0), Vector3(XM, M, Z1))
	_pave("noir", Vector3(X0, M - 0.34, ZM - 1.04), Vector3(XM, M - 0.3, Z1)); _pave("rose", Vector3(X0 + 0.12, M - 0.2, ZM - 1.05), Vector3(XM, M - 0.14, ZM - 1.0))
	_pave("planches", Vector3(XG, A - 0.25, ZG), Vector3(X1, A, Z1))

func _murs() -> void:
	for m in murs():
		var s: float = m[7]
		if s != 0.0:
			var bas := 1.1
			_mur(m, s * EP * 0.25, EP * 0.5, bas, m[6], "bardage"); _mur(m, s * (EP * 0.25 + 0.02), EP * 0.5 + 0.04, -0.3, bas, "beton")
			_mur(m, -s * EP * 0.25, EP * 0.5, -0.1, m[6], "sombre")
			if m[6] == TOIT0 and m[1] == X1: pass
			for o in m[4]: _cadre(m, o, "noir")
		else:
			var mt := "sombre"
			if m[1] in [72.2, 143.6, 149.5, 75.5]: mt = "creme"
			if m[1] == XG: mt = "planches"
			if m[1] == XE or m[1] == ZG: mt = "platre"
			_mur(m, 0.0, EP, m[5] if m[5] > 0.0 else -0.1, m[6], mt)
			for o in m[4]: _cadre(m, o, "bois" if m[5] > 0.0 else "chrome", false)
	# dans le bureau : lambris bas
	_pave("bois", Vector3(143.72, M, 72.32), Vector3(152.08, M + 1.0, 72.35), 0.0); _pave("bois", Vector3(143.72, M, 77.86), Vector3(149.38, M + 1.0, 77.89), 0.0)
	_pave("sombre", Vector3(XM - 0.12, M, 72.2), Vector3(XM + 0.12, HP, 75.5)); _pave("bois", Vector3(XM - 0.15, M, 72.3), Vector3(XM - 0.12, M + 1.0, 75.4), 0.0)
	# le noyau plein derrière l'escalier, et le bout de l'escalier
	_pave("platre", Vector3(XM, M - 0.1, 72.1), Vector3(XE + 0.12, HP, 72.3))
	# le mur du fond de l'escalier caché
	_pave("planches", Vector3(149.6, M, 75.62), Vector3(XG + 0.1, A + 2.6, 75.66)); _pave("planches", Vector3(149.6, M, 77.84), Vector3(X1 - 0.12, A + 2.6, 77.88))
	_pave("planches", Vector3(XG + 0.1, A, 75.6), Vector3(XG + 0.14, A, 75.62))

func _toits() -> void:
	_pave("plafond", Vector3(X0, HP, Z0), Vector3(X1, HP + 0.25, ZG)); _pave("plafond", Vector3(X0, HP, ZG), Vector3(XG, HP + 0.25, 75.5)); _pave("plafond", Vector3(X0, HP, 75.5), Vector3(149.5, HP + 0.25, Z1))
	_pave("beton", Vector3(X0 - 0.2, 8.0, Z0 - 0.2), Vector3(X1 + 0.2, 8.12, Z0 + 0.2)); _pave("beton", Vector3(X0 - 0.2, 8.0, Z0), Vector3(X0 + 0.2, 8.12, ZG)); _pave("beton", Vector3(X1 - 0.2, 8.0, Z0), Vector3(X1 + 0.2, 8.12, ZG))
	# les fermes du hall et les gaines
	var z := 36.5
	while z < ZG:
		_pave("noir", Vector3(X0 + 0.1, HP - 0.5, z - 0.07), Vector3(X1 - 0.1, HP - 0.42, z + 0.07)); _pave("noir", Vector3(X0 + 0.1, HP - 0.08, z - 0.07), Vector3(X1 - 0.1, HP, z + 0.07))
		var x := X0 + 1.0
		var s := 1.0
		while x < X1 - 1.0:
			_aj("noir", Bloc.box(Vector3(1.08, 0.05, 0.05), 0.0), Transform3D(Basis(Vector3(0, 0, 1), s * 0.38), Vector3(x, HP - 0.25, z)))
			x += 1.0; s = -s
		z += 4.6
	for x in [138.6, 150.4]: _aj("chrome", Bloc.cyl(0.26, 25.0, 20), Transform3D(Basis(Vector3(1, 0, 0), PI / 2.0), Vector3(x, HP - 0.78, 48.5)))
	# le grand toit : mur au-dessus du hall, pentes, pignons
	_pave("bardage", Vector3(X0, HP + 0.2, ZG - 0.12), Vector3(X1, TOIT0, ZG + 0.12)); _pave("planches", Vector3(XG, A, ZG + 0.12), Vector3(X1, TOIT0, ZG + 0.15))
	var demi := (Z1 - ZG) * 0.5
	var dv := 0.6
	var pente := (TOIT1 - TOIT0) / demi
	var l := Vector2(demi + dv, (demi + dv) * pente).length()
	var ang := atan(pente)
	for s in [-1.0, 1.0]:
		var c := Vector3((X0 + X1) * 0.5, TOIT1 - (demi + dv) * 0.5 * pente, ZF + s * (demi + dv) * 0.5)
		var n := Vector3(0, cos(ang), s * sin(ang))
		_aj("ardoise", Bloc.box(Vector3(X1 - X0 + 1.2, 0.1, l), 0.0), Transform3D(Basis(Vector3.RIGHT, s * ang), c + n * 0.12))
		_aj("planches", Bloc.box(Vector3(X1 - X0 - 0.1, 0.05, l - 0.6), 0.0), Transform3D(Basis(Vector3.RIGHT, s * ang), c + n * 0.03 - Vector3(0, 0, s * 0.2)))
		_pave("noir", Vector3(X0 - 0.6, TOIT0 - dv * pente - 0.1, ZF + s * (demi + dv) - 0.06), Vector3(X1 + 0.6, TOIT0 - dv * pente + 0.14, ZF + s * (demi + dv) + 0.06))
		var x := XG + 1.0
		while x < X1:                                  # les chevrons du grenier
			_aj("poutre", Bloc.box(Vector3(0.14, 0.18, l - 1.0), 0.01), Transform3D(Basis(Vector3.RIGHT, s * ang), c - n * 0.09 + Vector3(x - (X0 + X1) * 0.5, 0, -s * 0.25)))
			x += 1.7
	_pave("ardoise", Vector3(X0 - 0.6, TOIT1 + 0.1, ZF - 0.14), Vector3(X1 + 0.6, TOIT1 + 0.25, ZF + 0.14), 0.03)
	for y in [10.6]: _pave("poutre", Vector3(XG, y, ZF - 0.1), Vector3(X1, y + 0.2, ZF + 0.1), 0.01)
	var xp := XG + 1.0
	while xp < X1:
		_pave("poutre", Vector3(xp - 0.07, 10.62, ZF - 4.9), Vector3(xp + 0.07, 10.8, ZF + 4.9), 0.01); xp += 3.4
	for px in [[X0, -1.0, "bardage"], [X1, 1.0, "bardage"], [XG + 0.1, 1.0, "planches"], [X1 - 0.13, -1.0, "planches"]]:
		var n := Vector3(px[1], 0, 0)
		var X: float = px[0] + (px[1] * 0.12 if px[2] == "bardage" else 0.0)
		var trou := 0.85 if absf(px[0] - X1) < 0.5 else 0.0
		_pignon(px[2], X, n, demi, trou)
	# l'œil du grenier : une fenêtre ronde sur la rue
	for k in 24:
		var t := TAU * k / 24.0
		_aj("bois", Bloc.box(Vector3(0.4, 0.13, 0.25), 0.01), Transform3D(Basis(Vector3.RIGHT, -t), Vector3(X1, 10.35 + cos(t) * 0.88, ZF + sin(t) * 0.88)))
	_pave("bois", Vector3(X1 - 0.04, 9.5, ZF - 0.03), Vector3(X1 + 0.04, 11.2, ZF + 0.03)); _pave("bois", Vector3(X1 - 0.04, 10.32, ZF - 0.85), Vector3(X1 + 0.04, 10.38, ZF + 0.85))

## Un pignon triangulaire, percé d'un œil-de-bœuf.
func _pignon(mat: String, x: float, n: Vector3, demi: float, trou: float) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bord: Array = [Vector2(-demi, TOIT0), Vector2(demi, TOIT0), Vector2(0, TOIT1)]
	if trou == 0.0:
		Bloc._tri(st, Vector3(x, bord[0].y, ZF + bord[0].x), Vector3(x, bord[1].y, ZF + bord[1].x), Vector3(x, bord[2].y, ZF), n)
	else:
		var c := Vector2(0, 10.35)
		var N := 48
		for k in N:
			var q := []
			for j in 2:
				var t := TAU * (k + j) / N
				var d := Vector2(sin(t), cos(t))
				var r := INF                             # jusqu'au bord du triangle
				for e in 3:
					var a: Vector2 = bord[e]; var b: Vector2 = bord[(e + 1) % 3]
					var h = Geometry2D.line_intersects_line(c, d, a, b - a)
					if h != null and (h - c).dot(d) > 0.0: r = minf(r, (h - c).dot(d))
				q.append(c + d * trou); q.append(c + d * r)
			var P := q.map(func(v): return Vector3(x, v.y, ZF + v.x))
			Bloc._tri(st, P[0], P[1], P[3], n); Bloc._tri(st, P[0], P[3], P[2], n)
	_aj(mat, st.commit(), Transform3D())

func _facade() -> void:
	# l'auvent et l'enseigne, sur la rue
	_pave("noir", Vector3(X1, 2.95, 53.2), Vector3(X1 + 2.4, 3.2, 58.8), 0.02); _pave("cyan", Vector3(X1 + 2.4, 3.02, 53.2), Vector3(X1 + 2.45, 3.1, 58.8)); _pave("cyan", Vector3(X1 + 0.1, 3.02, 53.15), Vector3(X1 + 2.45, 3.1, 53.2)); _pave("cyan", Vector3(X1 + 0.1, 3.02, 58.8), Vector3(X1 + 2.45, 3.1, 58.85))
	for z in [53.45, 58.55]: _cyl("chrome", 0.06, 2.95, Vector3(X1 + 2.2, 1.47, z))
	_pave("noir", Vector3(X1 + 0.12, 4.3, 37.6), Vector3(X1 + 0.3, 7.3, 57.4), 0.02)
	_pave("violet", Vector3(X1 + 0.3, 4.36, 37.7), Vector3(X1 + 0.34, 4.42, 57.3)); _pave("violet", Vector3(X1 + 0.3, 7.18, 37.7), Vector3(X1 + 0.34, 7.24, 57.3))
	_lettres("LE COSMOS", Vector3(X1 + 0.38, 6.05, 48.6), 1.35, "rose", PI / 2.0, 200.0)
	_lettres("BOWLING  ·  ARCADE  ·  FRITES", Vector3(X1 + 0.38, 4.86, 48.6), 0.42, "cyan", PI / 2.0, 150.0)
	# la quille géante, au bord du toit
	var geante := _bo("quille", Vector3(X1 + 0.35, 3.25, 59.3), 0.0, 13.0)
	if geante:
		for g in geante.find_children("*", "MeshInstance3D", true, false):
			for s in g.mesh.get_surface_count():
				var gm: BaseMaterial3D = g.mesh.surface_get_material(s).duplicate(); gm.albedo_color *= Color(0.62, 0.61, 0.60); gm.roughness = 0.5; g.set_surface_override_material(s, gm)
	_cyl("noir", 0.5, 0.3, Vector3(X1 + 0.35, 3.1, 59.3))
	_pave("noir", Vector3(X1, 3.0, 58.8), Vector3(X1 + 0.9, 3.2, 59.9))
	# les portes battantes, bloquées ouvertes
	for s in [-1.0, 1.0]:
		var B := Basis(Vector3.UP, s * 1.25)
		_aj("noir", Bloc.box(Vector3(0.05, 2.45, 0.08), 0.005), Transform3D(Basis(), Vector3(X1 + 0.18, 1.3, PORTE + s * 1.3)))
		_aj("verre", Bloc.box(Vector3(0.02, 2.2, 1.1), 0.0), Transform3D(B, Vector3(X1 + 0.18, 1.3, PORTE + s * 1.3) + B * Vector3(0, 0, s * 0.58)))
		for y in [0.18, 2.42]: _aj("noir", Bloc.box(Vector3(0.05, 0.1, 1.2), 0.005), Transform3D(B, Vector3(X1 + 0.18, y, PORTE + s * 1.3) + B * Vector3(0, 0, s * 0.6)))
	_panneau("affiche1", Vector3(X1 + 0.16, 1.75, 53.75), 0.62, 0.87, PI / 2.0); _panneau("affiche4", Vector3(X1 + 0.16, 1.75, 58.25), 0.62, 0.87, PI / 2.0)
	_cat("ph/metal_trash_can", Vector3(X1 + 0.7, 0.05, 52.6), PI / 2.0)

func _hall() -> void:
	# le bout des pistes : les machines, cachées par la fresque
	_pave("noir", Vector3(X0 + 0.1, 0.02, 32.4), Vector3(XA - 0.1, 2.4, 33.3)); _pave("sombre", Vector3(X0 + 0.1, 2.3, 33.3), Vector3(XA - 0.1, HP, 35.2))
	_pave("noir", Vector3(X0 + 0.1, 0.80, 35.1), Vector3(XA - 0.1, 0.86, 35.3)); _pave("noir", Vector3(X0 + 0.1, 0.8, 33.3), Vector3(XA - 0.1, 0.84, 35.2))
	for i in 8: _poses("bowling/machine", Transform3D(Modeles.tourne(0.0, 1.33), Vector3(PX + PAS * (i + 0.5), 0.02, 33.62)))   # les machines à quilles (Sketchfab)
	_panneau("fresque", Vector3((X0 + XA) * 0.5, 1.72, 35.31), XA - X0 - 0.2, 1.72, 0.0, 0.75)
	_pave("cyan", Vector3(X0 + 0.1, 2.6, 35.2), Vector3(XA - 0.1, 2.66, 35.34)); _pave("rose", Vector3(X0 + 0.1, 0.84, 35.3), Vector3(XA - 0.1, 0.87, 35.33))
	var pm := StandardMaterial3D.new()
	pm.albedo_texture = load("res://assets/bowling/tex/piste.jpg"); pm.roughness = 0.24; pm.metallic_specular = 0.35; pm.uv1_scale = Vector3(1, 4.4, 1)
	pm.clearcoat_enabled = true; pm.clearcoat = 0.5; pm.clearcoat_roughness = 0.12
	pm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	for i in 9:                                       # les séparations, de part et d'autre des rigoles
		var x := PX + PAS * i
		var l := 0.17 if i in [0, 8] else 0.24
		_pave("bois" if i % 2 else "noir", Vector3(maxf(X0 + 0.1, x - l), 0.0, 33.3), Vector3(minf(XA - 0.1, x + l), 0.13, ZFAUTE), 0.01)
	for i in 8:
		var c := PX + PAS * (i + 0.5)
		var q := PlaneMesh.new(); q.size = Vector2(LARG, ZFAUTE - 33.3)
		var mi := MeshInstance3D.new(); mi.mesh = q; mi.material_override = pm; mi.position = Vector3(c, HPISTE, (ZFAUTE + 33.3) * 0.5)
		add_child(mi)
		_pave("bois", Vector3(c - LARG * 0.5, 0.0, 33.3), Vector3(c + LARG * 0.5, HPISTE - 0.004, ZFAUTE))
		_pave("noir", Vector3(c - LARG * 0.5, HPISTE - 0.004, ZFAUTE - 0.06), Vector3(c + LARG * 0.5, HPISTE + 0.003, ZFAUTE + 0.02))
		for k in 7:                                   # les flèches et les points de visée
			var fx := c + (k - 3) * 0.135
			var fz := ZFAUTE - 4.7 + absf(k - 3) * 0.3
			var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
			Bloc._tri(st, Vector3(fx - 0.022, HPISTE + 0.003, fz), Vector3(fx + 0.022, HPISTE + 0.003, fz), Vector3(fx, HPISTE + 0.003, fz - 0.15), Vector3.UP)
			_aj("rouge", st.commit(), Transform3D())
			if k != 3: _cyl("noir", 0.012, 0.004, Vector3(fx, HPISTE + 0.001, ZFAUTE - 2.1))
		_lettres(str(i + 1), Vector3(c, 2.86, 35.36), 0.32, "or", 0.0, 60.0)
	# les retours de boules
	for i in 4:
		var x := PX + PAS * (1 + 2 * i)
		if Cat.has("bowling/ratelier"):                     # le vrai retour de boules (Sketchfab)
			_pave("noir", Vector3(x - 0.17, 0.0, ZFAUTE), Vector3(x + 0.17, 0.3, 54.3), 0.03)
			_poses("bowling/ratelier", Transform3D(Modeles.tourne(0.0, 1.05), Vector3(x, H, 55.08)))
			for k in 3: _bo("boule%d" % (1 + (i * 2 + k) % 5), Vector3(x, H + 0.21, 55.27 + 0.24 * k), k * 1.3 + i)
			continue
		_pave("noir", Vector3(x - 0.17, 0.0, ZFAUTE), Vector3(x + 0.17, 0.42, 54.3), 0.03); _pave("noir", Vector3(x - 0.33, H, 54.25), Vector3(x + 0.33, 0.52, 55.85), 0.06)
		_pave("chrome", Vector3(x - 0.33, 0.52, 54.25), Vector3(x + 0.33, 0.56, 55.85), 0.015); _pave("gomme", Vector3(x - 0.27, 0.555, 54.32), Vector3(x + 0.27, 0.575, 55.78), 0.01)
		_pave("rose" if i % 2 else "cyan", Vector3(x - 0.335, 0.30, 54.3), Vector3(x + 0.335, 0.33, 55.8))
		for k in 6: _bo("boule%d" % (1 + (i * 2 + k) % 5), Vector3(x - 0.13 + 0.26 * (k % 2), 0.575, 54.55 + 0.45 * (k / 2)), k * 1.3 + i)
	# les banquettes et leurs tables
	for i in 4:
		var x := PX + PAS * (1 + 2 * i)
		_bo("canape", Vector3(x, H, 59.95), PI)
		_cyl("chrome", 0.035, 0.66, Vector3(x, H + 0.33, 58.95)); _cyl("chrome", 0.2, 0.02, Vector3(x, H + 0.01, 58.95)); _cyl("bois", 0.33, 0.03, Vector3(x, H + 0.67, 58.95))
	for p in [[138.5, 58.9, "ph/can_rusted"], [142.2, 59.0, "ph/clipboard"], [146.4, 58.85, "ph/can_rusted"]]: _cat(p[2], Vector3(p[0], H + 0.69, p[1]), 0.7)
	_comptoir()
	# affiches et néons des murs
	_panneau("affiche2", Vector3(X0 + 0.14, 2.2, 55.4), 1.25, 1.75, PI / 2.0, 0.12); _panneau("affiche1", Vector3(X0 + 0.14, 2.2, 60.6), 1.0, 1.4, PI / 2.0, 0.1)
	for s in [[X0 + 0.13, X0 + 0.17], [XA - 0.17, XA - 0.13]]:
		_pave("violet", Vector3(s[0], 3.4, 35.4), Vector3(s[1], 3.46, ZA if s[0] > 150.0 else 62.0)); _pave("cyan", Vector3(s[0], 3.6, 35.4), Vector3(s[1], 3.64, ZA if s[0] > 150.0 else 62.0))
	# la boule à facettes
	_boule_disco = MeshInstance3D.new()
	var sp := SphereMesh.new(); sp.radius = 0.55; sp.height = 1.1; sp.radial_segments = 26; sp.rings = 14
	_boule_disco.mesh = _vraie_boule() if Cat.has("bowling/facettes") else _facettes(sp); _boule_disco.position = Vector3(144.3, 5.4, 56.6)
	add_child(_boule_disco)
	_cyl("chrome", 0.012, 1.1, Vector3(144.3, 6.5, 56.6))

## La vraie boule à facettes (Sketchfab), centrée et agrandie, avec des miroirs qui accrochent les lumières du hall.
func _vraie_boule() -> ArrayMesh:
	var l := []
	for m in Modeles.mailles("bowling/facettes"):
		var bb: AABB = m[1] * (m[0] as Mesh).get_aabb()
		if bb.end.y < 0.7: l.append([m[0], Transform3D(Basis.from_scale(Vector3.ONE * 1.76), Vector3(0, -0.313 * 1.76, 0)) * m[1]])
	if l.is_empty():
		var sp := SphereMesh.new(); sp.radius = 0.55; sp.height = 1.1; return _facettes(sp)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in l:
		for s in (x[0] as Mesh).get_surface_count(): st.append_from(x[0], s, x[1])
	st.deindex()                                            # chaque petit miroir garde sa face bien plate
	var ar := st.commit_to_arrays(); var v: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
	var no := PackedVector3Array(); no.resize(v.size())
	for i in range(0, v.size() - 2, 3):
		var c := (v[i] + v[i + 1] + v[i + 2]) / 3.0
		var la := asin(clampf(c.y / c.length(), -1.0, 1.0)); var pas := PI / 22.0; var li := floorf(la / pas)      # tous les triangles d'un miroir : même normale
		var lat := (li + 0.5) * pas; var nb := maxf(4.0, roundf(44.0 * cos(lat))); var lon := (floorf(atan2(c.x, c.z) / TAU * nb) + 0.5) / nb * TAU
		var n := Vector3(sin(lon) * cos(lat), sin(lat), cos(lon) * cos(lat))
		for k in 3: no[i + k] = n
	var a2 := []; a2.resize(Mesh.ARRAY_MAX); a2[Mesh.ARRAY_VERTEX] = v; a2[Mesh.ARRAY_NORMAL] = no
	var me := ArrayMesh.new(); me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a2)
	for s in me.get_surface_count():
		var m := StandardMaterial3D.new(); m.metallic = 1.0; m.roughness = 0.1; m.albedo_color = Color(0.86, 0.88, 0.95)
		m.emission_enabled = true; m.emission = Color(0.12, 0.10, 0.2); me.surface_set_material(s, m)
	return me

## Une sphère à facettes : chaque petit miroir a sa normale.
func _facettes(sp: SphereMesh) -> ArrayMesh:
	var st := SurfaceTool.new(); st.create_from(sp, 0); st.deindex()
	var a := st.commit_to_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var o := SurfaceTool.new(); o.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, v.size() - 5, 6):
		var n := Vector3.ZERO
		for k in 6: n += v[i + k]
		n = (n.normalized() + Vector3(randf_range(-0.05, 0.05), randf_range(-0.05, 0.05), randf_range(-0.05, 0.05))).normalized()
		for k in 6: o.set_normal(n); o.add_vertex(v[i + k])
	var m := StandardMaterial3D.new(); m.metallic = 1.0; m.roughness = 0.08; m.albedo_color = Color(0.86, 0.88, 0.95)
	m.emission_enabled = true; m.emission = Color(0.12, 0.10, 0.2)
	o.set_material(m)
	return o.commit()

func _comptoir() -> void:
	if Cat.has("bowling/comptoir"):                       # le vrai comptoir de bois (Sketchfab), en six travées
		for i in 6: _poses("bowling/comptoir", Transform3D(Basis.from_scale(Vector3(11.6 / 6.0 / 3.6, 0.537, 0.48)), Vector3(138.0 + 11.6 / 6.0 * (i + 0.5), H, 62.45 + 0.44)))
	else: _pave("bois", Vector3(138.0, H, 62.45), Vector3(149.6, H + 1.0, 63.0), 0.012); _pave("noir", Vector3(137.9, H + 1.0, 62.35), Vector3(149.7, H + 1.06, 63.1), 0.012)
	_pave("cyan", Vector3(138.05, H + 0.88, 62.42), Vector3(149.55, H + 0.92, 62.45)); _pave("rose", Vector3(138.05, H + 0.12, 62.42), Vector3(149.55, H + 0.16, 62.45))
	_pave("sombre", Vector3(X0, 0.0, 63.86), Vector3(XM, M - 0.3, 64.05))
	# le mur de chaussures
	var rng := RandomNumberGenerator.new(); rng.seed = 41
	for k in 5:
		var y := H + 0.62 + k * 0.36
		_pave("bois", Vector3(138.2, y - 0.03, 63.5), Vector3(146.2, y, 63.86), 0.004)
		var x := 138.4
		while x < 146.0:
			if rng.randf() < 0.84:
				var c: String = ["rouge", "blanc", "noir", "tapis"][rng.randi() % 4]
				var c2: String = ["blanc", "rouge", "laiton"][rng.randi() % 3]
				for s in [-0.055, 0.055]: _chaussure(Vector3(x + s, y, 63.68), c, c2, rng.randf_range(-0.12, 0.12))
			x += rng.randf_range(0.26, 0.32)
	for x in [138.2, 140.9, 143.5, 146.17]: _pave("bois", Vector3(x, H + 0.4, 63.5), Vector3(x + 0.04, H + 2.35, 63.86), 0.004)
	_lettres("CHAUSSURES", Vector3(142.2, 2.62, 63.82), 0.2, "or", PI); _panneau("tarifs", Vector3(147.9, 2.1, 63.84), 1.6, 1.1, PI, 0.25)
	_lettres("PISTE 9 : RÉCLAMATIONS", Vector3(147.9, 1.4, 63.84), 0.07, "blanc", PI, 25.0)
	_bo("popcorn", Vector3(150.6, H, 63.3), PI)
	_cat("bureau/trousse_murale", Vector3(137.0, 1.6, 63.8), PI)
	_cat("magasin/terminal", Vector3(147.6, H + 1.07, 62.7), PI)
	for p in [[139.2, "rouge"], [140.4, "blanc"]]:
		for s in [-0.06, 0.06]: _chaussure(Vector3(p[0] + s, H + 1.06, 62.7), p[1], "noir", 0.5)

func _chaussure(p: Vector3, c: String, c2: String, yaw: float) -> void:
	var B := Basis(Vector3.UP, yaw)
	# une vraie chaussure de bowling (Sketchfab) : le modèle est debout sur les talons, on le couche sur sa semelle
	var gauche := fmod(absf(p.x * 1000.0), 2.0) < 1.0
	if _poses("bowling/chaussure_g" if gauche else "bowling/chaussure_d", Transform3D(B * Basis(Vector3.RIGHT, PI / 2.0) * Basis.from_scale(Vector3(0.95, 0.95, 0.95)), p + Vector3(0, 0.055, 0) - B * Vector3(0, 0, 0.138))): return
	_aj("blanc", Bloc.box(Vector3(0.088, 0.018, 0.27), 0.004), Transform3D(B, p + Vector3(0, 0.009, 0)))
	_aj(c, Bloc.box(Vector3(0.082, 0.052, 0.255), 0.018), Transform3D(B, p + Vector3(0, 0.044, 0)))
	_aj(c2, Bloc.box(Vector3(0.078, 0.07, 0.115), 0.018), Transform3D(B, p + B * Vector3(0, 0.078, 0.062)))

func _arcade() -> void:
	var teintes := [Color(1, 1, 1), Color(0.45, 0.75, 1.0), Color(1.0, 0.62, 0.5), Color(0.6, 1.0, 0.7), Color(1.0, 0.85, 0.45)]
	var k := 0
	var places := []
	for i in 8: places.append([Vector3(153.7 + i * 1.18, H, 33.55), 0.0])
	for i in 6: places.append([Vector3(153.3, H, 36.6 + i * 1.22), PI / 2.0])
	for p in places:
		_borne(p[0], p[1], k, teintes[(k * 2) % 5]); k += 1
	_bo("pince", Vector3(163.0, H, 46.3), -PI / 2.0); _bo("pince", Vector3(163.0, H, 45.05), -PI / 2.0)
	# le palet glissant
	var a := Vector3(156.75, H, 38.65); var b := Vector3(159.25, H, 39.95)
	_pave("noir", a + Vector3(0.2, 0, 0.2), Vector3(b.x - 0.2, H + 0.6, b.z - 0.2), 0.03); _pave("blanc", a + Vector3(0.05, 0.6, 0.05), Vector3(b.x - 0.05, H + 0.78, b.z - 0.05), 0.02)
	for s in [[a.x, a.z, b.x, a.z + 0.07], [a.x, b.z - 0.07, b.x, b.z], [a.x, a.z, a.x + 0.07, b.z], [b.x - 0.07, a.z, b.x, b.z]]: _pave("violet", Vector3(s[0], H + 0.72, s[1]), Vector3(s[2], H + 0.85, s[3]), 0.01)
	_pave("rouge", Vector3(157.98, H + 0.78, a.z + 0.07), Vector3(158.02, H + 0.784, b.z - 0.07)); _cyl("rouge", 0.04, 0.012, Vector3(157.3, H + 0.79, 39.2)); _cyl("cyan", 0.05, 0.05, Vector3(158.8, H + 0.80, 39.5), 0.03)
	_lettres("ARCADE", Vector3(158.6, 3.25, ZA + 0.16), 0.55, "cyan"); _pave("rose", Vector3(155.8, 2.88, ZA + 0.12), Vector3(161.4, 2.94, ZA + 0.16))
	_panneau("affiche3", Vector3(XA + 0.14, 1.9, 45.6), 1.0, 1.4, PI / 2.0, 0.1)
	_cat("ph/plastic_monobloc_chair_01", Vector3(161.6, H, 37.4), 2.2)

func _borne(p: Vector3, yaw: float, k: int, teinte: Color) -> void:
	var n := _bo("borne", p, yaw)
	if n == null: return
	for g in n.find_children("*", "MeshInstance3D", true, false):
		for s in g.mesh.get_surface_count():
			var cle_m := "borne%s%d" % [g.name, s] + str(teinte)
			if not _m.has(cle_m):
				var m: BaseMaterial3D = g.mesh.surface_get_material(s).duplicate(); m.albedo_color *= teinte; _m[cle_m] = m
			g.set_surface_override_material(s, _m[cle_m])
	var q := _panneau("ecran%d" % (1 + k % 3), p + Basis(Vector3.UP, yaw) * ECRAN[0], ECRAN[1], ECRAN[2], yaw, 1.7)
	q.rotation = (Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, ECRAN[3])).get_euler()
const ECRAN := [Vector3(0.0, 1.075, 0.045), 0.445, 0.36, -0.22]      # place de l'écran sur la borne, largeur, hauteur, pente

func _entree() -> void:
	_bo("canape", Vector3(156.5, H, 61.5), PI); _bo("jukebox", Vector3(161.4, H, 61.55), PI)
	_bo("popcorn", Vector3(153.8, H, 48.75), 0.0)
	for x in [158.6, 163.2]: _pave("bois", Vector3(x - 0.5, H, 61.86), Vector3(x + 0.5, 2.15, 61.9), 0.006)
	_lettres("TOILETTES", Vector3(158.6, 2.3, 61.86), 0.12, "blanc", PI, 30.0); _lettres("PRIVÉ", Vector3(163.2, 2.3, 61.86), 0.12, "blanc", PI, 30.0)
	_panneau("affiche4", Vector3(159.9, 1.75, 61.87), 0.85, 1.19, PI); _panneau("affiche2", Vector3(157.0, 2.1, 61.87), 0.85, 1.19, PI, 0.1)
	# l'armée est passée : lits de camp, housses, une boule posée sur un oreiller
	_cat("camp/lit_camp", Vector3(162.9, H, 58.5), 0.0); _cat("camp/lit_camp", Vector3(161.0, H, 49.95), 0.0)
	_cat("ph/medical_box", Vector3(162.9, H + 0.46, 58.0), 0.4); _cat("ph/old_military_crate", Vector3(161.0, H + 0.42, 50.6), 1.4)
	_bo("boule3", Vector3(162.9, H + 0.46, 59.1), 0.4)
	_cat("ph/portable_generator", Vector3(153.4, H, 51.0), PI / 2.0); _cat("ph/metal_jerrycan", Vector3(153.2, H, 51.8), 0.4)
	_lettres("PISTES", Vector3(XA - 0.02, 3.2, 52.6), 0.4, "rose", PI / 2.0)

func _escaliers() -> void:
	var n := 20
	for k in n:
		var z := ZG + 8.0 * k / n
		var y := H + (M - H) * (k + 1.0) / n
		_pave("noir", Vector3(XM + 0.02, y - 0.28, z), Vector3(XE - 0.1, y - 0.03, z + 0.42)); _pave("moquette", Vector3(XM + 0.02, y - 0.03, z - 0.02), Vector3(XE - 0.1, y - 0.012, z + 0.42)); _pave("laiton", Vector3(XM + 0.02, y - 0.05, z - 0.03), Vector3(XE - 0.1, y - 0.01, z - 0.015))
	_pave("moquette", Vector3(XM - 0.05, M - 0.3, 70.0), Vector3(XE, M, 72.15))
	_pave("platre", Vector3(XM - 0.05, 0.0, 64.0), Vector3(XM + 0.03, M, 70.0))
	# les rampes
	for k in 22:
		var z := 62.2 + 7.8 * k / 21.0
		var y := sol(XM + 0.5, z)
		_cyl("chrome", 0.014, 0.95, Vector3(XM, y + 0.47, z))
	var a := Vector3(XM, sol(XM + 0.5, 62.15) + 0.95, 62.15); var b := Vector3(XM, M + 0.95, 70.0)
	for d in [0.0, -0.45]: _aj("chrome", Bloc.cyl(0.028 if d == 0.0 else 0.014, a.distance_to(b), 12), Transform3D(Basis(Quaternion(Vector3.UP, (b - a).normalized())), (a + b) * 0.5 + Vector3(0, d, 0)))
	_lettres("SALON  ·  BUREAU", Vector3(XE - 0.14, 2.7, 62.9), 0.14, "or", -PI / 2.0, 30.0); _pave("or", Vector3(XE - 0.15, 0.4, 62.2), Vector3(XE - 0.12, 0.44, 63.0))
	# l'escalier caché : étroit, en planches
	for k in 20:
		var x := 149.62 + 5.9 * k / 20.0
		var y := M + (A - M) * (k + 1.0) / 20.0
		_pave("planches", Vector3(x, y - 0.24, 75.66), Vector3(x + 0.33, y - 0.02, 77.84), 0.0); _pave("poutre", Vector3(x - 0.03, y - 0.05, 75.66), Vector3(x + 0.02, y - 0.005, 77.84), 0.0)
	_cyl("cire", 0.03, 0.14, Vector3(151.6, sol(151.6, 77.6) + 0.12, 77.65)); _cyl("cire", 0.03, 0.11, Vector3(154.0, sol(154.0, 77.6) + 0.1, 77.65))

func _mezzanine() -> void:
	# le garde-corps
	var x := X0 + 0.2
	while x < XM:
		_cyl("chrome", 0.012, 0.98, Vector3(x, M + 0.49, ZM)); x += 0.16
	_pave("bois", Vector3(X0 + 0.1, M + 0.98, ZM - 0.09), Vector3(XM, M + 1.04, ZM + 0.09), 0.015); _pave("chrome", Vector3(X0 + 0.1, M + 0.08, ZM - 0.02), Vector3(XM, M + 0.11, ZM + 0.02))
	# le bar
	_pave("bois", Vector3(136.9, M, 69.0), Vector3(137.3, M + 1.05, 72.6), 0.012); _pave("noir", Vector3(136.75, M + 1.05, 68.9), Vector3(137.4, M + 1.1, 72.7), 0.01); _pave("rose", Vector3(137.3, M + 0.9, 69.1), Vector3(137.33, M + 0.93, 72.5))
	for i in 3: _bo("tabouret", Vector3(137.85, M, 69.5 + i * 1.1), i * 0.8)
	for y in [M + 1.3, M + 1.75]:
		_pave("bois", Vector3(136.12, y, 69.1), Vector3(136.35, y + 0.03, 72.5), 0.004)
		var z := 69.25
		while z < 72.4:
			if _poses("bat/bouteilles2" if randi() % 3 == 0 else "bat/bouteilles", Transform3D(Modeles.tourne(z * 9.0, randf_range(0.85, 1.0)), Vector3(136.24, y + 0.03, z))): z += randf_range(0.14, 0.26); continue
			_cyl(["laiton", "verre", "rouge", "noir"][randi() % 4], 0.036, 0.2, Vector3(136.24, y + 0.13, z)); _cyl("noir", 0.013, 0.09, Vector3(136.24, y + 0.27, z)); z += randf_range(0.12, 0.26)
	# les coins salon
	for p in [[140.15, 67.4, PI], [146.35, 67.4, PI], [140.35, 76.45, PI]]:
		_bo("canape", Vector3(p[0], M, p[1]), p[2]); _cyl("chrome", 0.035, 0.45, Vector3(p[0], M + 0.23, p[1] - 1.05)); _cyl("bois", 0.42, 0.03, Vector3(p[0], M + 0.47, p[1] - 1.05))
	for i in 5: _bo("tabouret", Vector3(142.6 + i * 1.9, M, 64.65), i)
	_panneau("affiche3", Vector3(146.0, M + 1.75, 72.06), 0.95, 1.33, PI, 0.1); _panneau("affiche1", Vector3(149.6, M + 1.75, 72.06), 0.95, 1.33, PI, 0.1)
	_lettres("BUREAU  ·  FRAPPEZ, SURTOUT VOUS GÉGÉ", Vector3(143.46, M + 2.36, 74.5), 0.08, "or", -PI / 2.0, 25.0)

func _bureau() -> void:
	_cat("ph/metal_office_desk", Vector3(147.25, M, 74.35), PI); _cat("labo/chaise_bureau", Vector3(147.2, M, 75.45), 0.3)
	_cat("ph/painted_wooden_cabinet", Vector3(144.65, M, 77.5), PI); _cat("ph/worn_metal_rack", Vector3(150.75, M, 72.7), 0.0)
	_cat("ph/wall_clock", Vector3(146.4, M + 2.4, 77.84), PI); _cat("ph/modern_arm_chair_01", Vector3(151.7, M, 74.75), -PI / 2.0)
	_panneau("affiche2", Vector3(147.4, M + 1.85, 77.85), 1.0, 1.4, PI, 0.15)
	_pave("tapis", Vector3(145.2, M, 73.2), Vector3(149.0, M + 0.012, 76.8))
	for i in 5: _bo("quille" if i % 2 else "boule%d" % (1 + i), Vector3(150.35 + i * 0.2, M + 1.92, 72.7), i)
	# la bibliothèque, devant l'escalier
	_biblio = Node3D.new(); _biblio.position = Vector3(149.22, M, 76.7)
	add_child(_biblio)
	if Cat.has("bowling/biblio"):                        # la vraie bibliothèque vitrée (Sketchfab)
		Modeles.pose(_biblio, "bowling/biblio", Vector3.ZERO, PI / 2.0, 1.0).scale = Vector3(1.12, 1.0, 0.62)
	elif Cat.has("ph/wooden_bookshelf_worn"):
		var b := Cat.inst("ph/wooden_bookshelf_worn"); b.rotation.y = -PI / 2.0; b.scale = Vector3(1.08, 1.0, 0.7); _biblio.add_child(b)

var _lots := {}                       # les vrais modèles posés en lots (modeles.gd)
func _poses(id: String, xf: Transform3D) -> bool:
	if not Cat.has(id): return false
	if not _lots.has(id): _lots[id] = []
	_lots[id].append(xf); return true

func _bougie(p: Vector3, h: float) -> void:
	if _poses("objet/bougie", Transform3D(Modeles.tourne(p.x * 23.0 + p.z * 11.0, h * 11.0 + 0.1), p)): return
	_cyl("cire", 0.032, h, p + Vector3(0, h * 0.5, 0)); _cyl("cire", 0.055, 0.012, p + Vector3(0, 0.006, 0)); _aj("ampoule", Bloc.cyl(0.009, 0.035, 8, 0.0, 0.002), Transform3D(Basis(), p + Vector3(0, h + 0.03, 0)))

func _grenier() -> void:
	# la table ronde, sa nappe, les bougies ; la planche est posée par esprits.gd
	var c := Vector3(PLANCHE.x, A, PLANCHE.y)
	_cyl("poutre", 0.09, 0.7, c + Vector3(0, 0.35, 0)); _cyl("poutre", 0.34, 0.06, c + Vector3(0, 0.03, 0)); _cyl("bois", 0.62, 0.04, c + Vector3(0, 0.72, 0)); _cyl("tapis", 0.55, 0.012, c + Vector3(0, 0.742, 0))
	for k in 5: _bougie(c + Vector3(0.52 * cos(k * TAU / 5.0 + 0.3), 0.745, 0.52 * sin(k * TAU / 5.0 + 0.3)), 0.07 + 0.03 * (k % 3))
	for k in 12: _bougie(c + Vector3(1.9 * cos(k * TAU / 12.0), 0.0, 1.9 * sin(k * TAU / 12.0)), 0.06 + 0.035 * ((k * 5) % 4))
	for k in 4:
		var t := k * TAU / 4.0 + 0.7
		_bo("tabouret", c + Vector3(1.05 * cos(t), 0, 1.05 * sin(t)), t, 0.62)
	# un cercle tracé au sol
	for k in 72:
		var t := TAU * k / 72.0
		_aj("blanc", Bloc.box(Vector3(0.12, 0.004, 0.02), 0.0), Transform3D(Basis(Vector3.UP, -t - PI / 2.0), c + Vector3(1.6 * cos(t), 0.003, 1.6 * sin(t))))
	# le placard de Gégé
	var p := Vector3(PLACARD.x, A, PLACARD.y)
	_pave("poutre", p + Vector3(-0.7, 0, -0.42), p + Vector3(0.7, 2.1, -0.36), 0.0)
	for s in [-0.7, 0.64]: _pave("bois", p + Vector3(s, 0, -0.42), p + Vector3(s + 0.06, 2.1, 0.4), 0.006)
	_pave("bois", p + Vector3(-0.74, 2.1, -0.42), p + Vector3(0.74, 2.18, 0.44), 0.01); _pave("bois", p + Vector3(-0.7, 0, -0.42), p + Vector3(0.7, 0.12, 0.4), 0.006)
	_lettres("GÉGÉ  ·  PAS TOUCHE", p + Vector3(0, 2.3, 0.05), 0.09, "blanc", 0.0, 25.0)
	# le bazar : malles, cartons, vieilles quilles, draps sur les meubles
	_cat("ph/wooden_military_crate", Vector3(162.8, A, 63.8), 0.2); _cat("ph/cardboard_box_01", Vector3(162.4, A + 0.52, 63.7), 0.5); _cat("ph/cardboard_box_01", Vector3(161.5, A, 63.5), 1.1)
	_cat("ph/old_tyre", Vector3(163.2, A + 0.1, 76.0), 0.3); _cat("ph/wooden_crate_02", Vector3(163.2, A, 76.8), 0.0); _cat("ph/ladder_sectioned_01", Vector3(155.75, A, 66.8), PI / 2.0)
	_cat("ph/garden_gnome", Vector3(163.3, A, 74.7), -2.2); _bo("ours", Vector3(163.1, A + 0.55, 76.8), -1.8)
	_cat("ph/painted_wooden_cabinet", Vector3(156.15, A, 63.95), PI / 2.0); _cat("ph/modern_arm_chair_01", Vector3(156.25, A, 65.3), PI / 2.0 + 0.35); _cat("ph/cardboard_box_01", Vector3(156.9, A, 64.6), 0.7)
	_cat("ph/wooden_bookshelf_worn", Vector3(156.0, A, 72.0), PI / 2.0); _cat("ph/wheelchair_01", Vector3(156.35, A, 73.3), PI / 2.0 + 0.5)
	var rng := RandomNumberGenerator.new(); rng.seed = 12
	for k in 16:
		var n := _bo("quille", Vector3(rng.randf_range(161.2, 163.5), A, rng.randf_range(66.2, 68.4)), rng.randf() * TAU)
		if n and k % 3 != 0: n.rotation = Vector3(PI / 2.0, rng.randf() * TAU, 0); n.position.y = A + 0.06
	_lettres("ON  NE  JOUE  PAS  AVEC  LES  MORTS", Vector3(163.78, 8.7, 70.0), 0.16, "rouge", -PI / 2.0, 25.0, "serif_b")

func _lumieres() -> void:
	var rose := Color(1.0, 0.35, 0.72); var cyan := Color(0.38, 0.85, 1.0); var chaud := Color(1.0, 0.82, 0.62); var viol := Color(0.62, 0.42, 1.0)
	for x in [139.0, 144.3, 149.6]: _lampe(Vector3(x, 2.4, 37.2), Color(0.9, 0.9, 1.0), 2.2, 6.0)
	_lampe(Vector3(138.5, 4.2, 44.5), cyan, 2.4, 11.0, true); _lampe(Vector3(150.0, 4.2, 44.5), rose, 2.4, 11.0, true)
	for x in [139.5, 146.0]: _lampe(Vector3(x, 4.8, 55.5), chaud, 3.2, 10.0)
	_lampe(Vector3(142.0, 2.4, 61.6), chaud, 2.2, 7.0); _lampe(Vector3(148.6, 2.4, 61.6), chaud, 1.8, 6.0)
	_lampe(Vector3(158.5, 4.6, 55.0), chaud, 3.2, 10.0); _lampe(Vector3(153.4, 3.2, 60.8), rose, 1.8, 7.0, true)
	_lampe(Vector3(155.6, 3.6, 36.4), viol, 2.8, 8.0, true); _lampe(Vector3(160.4, 3.6, 42.0), cyan, 2.4, 8.0, true)
	_lampe(Vector3(140.0, M + 2.5, 70.0), chaud, 2.2, 8.0); _lampe(Vector3(147.5, M + 2.5, 68.0), rose, 1.6, 7.0, true); _lampe(Vector3(147.0, M + 2.4, 75.0), chaud, 2.0, 6.0); _lampe(Vector3(153.3, M + 2.4, 70.8), chaud, 1.4, 6.0)
	_lampe(Vector3(X1 + 2.6, 5.4, 48.6), rose, 2.6, 11.0, true); _lampe(Vector3(X1 + 1.6, 2.7, 56.0), cyan, 1.8, 7.0, true)
	bougies = [_lampe(Vector3(PLANCHE.x, A + 1.35, PLANCHE.y), Color(1.0, 0.62, 0.28), 2.6, 9.0), _lampe(Vector3(152.6, 6.4, 77.4), Color(1.0, 0.62, 0.28), 0.9, 4.5), _lampe(Vector3(163.0, 10.2, 70.0), Color(1.0, 0.62, 0.28), 0.8, 5.0)]
	# les points de la boule à facettes
	var g := Image.create(256, 256, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new(); rng.seed = 3
	for k in 90:
		var a := rng.randf() * TAU; var r := sqrt(rng.randf()) * 118.0
		var q := Vector2(128 + cos(a) * r, 128 + sin(a) * r)
		var cl: Color = [Color.WHITE, rose, cyan, Color(1, 0.85, 0.4)][k % 4]
		for y in range(int(q.y) - 3, int(q.y) + 4):
			for x in range(int(q.x) - 3, int(q.x) + 4):
				if x >= 0 and y >= 0 and x < 256 and y < 256 and Vector2(x, y).distance_to(q) < 3.2: g.set_pixel(x, y, cl)
	var tx := ImageTexture.create_from_image(g)
	for k in 2:
		var s := SpotLight3D.new()
		s.position = _boule_disco.position; s.light_projector = tx; s.spot_range = 22.0; s.spot_angle = 68.0; s.light_energy = 5.0; s.light_specular = 0.2
		s.distance_fade_enabled = true; s.distance_fade_begin = 30.0; s.distance_fade_length = 8.0
		s.rotation = Vector3(-PI / 2.0 + 0.45, k * PI, 0)
		add_child(s); _spots.append(s)
var bougies: Array = []

# ------------------------------------------------------------------ pendant la partie
func fermer_passage() -> void:
	ouvert = false
	if _biblio: _biblio.position.z = 76.7
	if _verrou.is_empty():
		_verrou = Grid.barrer(149.38, 75.9, 149.62, 77.5, HP)
		_verrou.pop_back()                              # un vrai mur : les morts n'essaient pas de passer
		Grid._prev.clear(); Grid.invalidate_nav()

func ouvrir_passage() -> void:
	if ouvert: return
	ouvert = true; cle = true
	if not _verrou.is_empty():
		Grid.debarrer(_verrou); _verrou = []
		Grid._prev.clear(); Grid.invalidate_nav()
	Sfx.play3d("bow_biblio", Vector3(149.3, M + 1.0, 76.7), 0.0)

func reset() -> void:
	cle = false; danse = 0.0; disque = 0.0; _dit.clear()
	if _musique: _musique.stop()
	fermer_passage()
	if pistes: pistes.reset()

func state() -> Dictionary: return {"cle": cle, "ouvert": ouvert, "pistes": pistes.state()}
func restore(d: Dictionary) -> void:
	cle = d.get("cle", false)
	pistes.restore(d.get("pistes", {}))
	if d.get("ouvert", false): ouvrir_passage()

## À deux : ce que l'autre PC a déjà fait (monotone : on ne revient jamais en arrière).
func partage() -> Array: return [cle, ouvert, G.esprits != null and G.esprits.fini]
func rattraper(a: Array) -> void:
	if a.size() < 2: return
	if a[0] and not cle: pistes.prendre_cle(false)
	if a[1] and not ouvert: ouvrir_passage()
	if a.size() > 2 and a[2] and G.esprits: G.esprits.fini = true

func recu(quoi: String, v) -> void:
	match quoi:
		"boule": pistes.lancer(v[0], v[1], int(v[2]), false)
		"doree": pistes.cle_sortie = true
		"cle": if not cle: pistes.prendre_cle(false)
		"passage": ouvrir_passage()
		"boite": G.boites.recu(v)
		_: if G.esprits: G.esprits.recu(quoi, v)

func _dire(id: String) -> void:
	if _dit.has(id) or G.voix == null: return
	_dit[id] = true
	G.voix.dire(id)

func tick(dt: float) -> void:
	var P = G.player
	var loin: bool = not dans(P.x, P.z, 40.0)
	visible_detail(not loin)
	pistes.tick(dt)
	if loin: return
	_t += dt
	var pulse := 0.5 + 0.5 * sin(_t * 7.0)
	danse = maxf(0.0, danse - dt); disque = maxf(0.0, disque - dt)
	for k in _neons.size():
		var e: float = _neons[k][1] * (0.93 + 0.07 * sin(_t * 9.0 + k * 2.1))
		if k == 1 and fmod(_t, 7.3) > 7.0: e *= 0.25          # un néon fatigué
		if danse > 0.0: e *= 0.5 + 1.2 * (pulse if k % 2 else 1.0 - pulse)
		(_neons[k][0] as OmniLight3D).light_energy = e
	if bougies.size() > 0:
		for k in bougies.size(): bougies[k].light_energy = [4.4, 1.5, 1.3][k] * (0.86 + 0.10 * sin(_t * 11.0 + k) + 0.08 * sin(_t * 23.0 + 2 * k))
	var v := 1.6 if danse > 0.0 else 0.35
	_boule_disco.rotation.y += dt * v
	for k in _spots.size():
		_spots[k].rotation.y += dt * v * (0.6 if k == 0 else -0.5); _spots[k].light_energy = 9.0 if danse > 0.0 else 3.0
	if _biblio: _biblio.position.z = move_toward(_biblio.position.z, 75.15 if ouvert else 76.7, dt * 0.9)
	if G.mode != "play" or not dans(P.x, P.z): return
	if P.z < ZG and P.x < XA: _dire("bow_entre")
	elif grenier(P.x, P.z): _dire("bow_grenier")
	elif P.y > 3.0 and P.x < XM and P.z > ZM: _dire("bow_mezz")

var _det := true
func visible_detail(v: bool) -> void:
	if v == _det: return
	_det = v
	for s in _spots: s.visible = v

func danser() -> void:
	danse = 32.0; disque = 14.0
	var s: AudioStream = Sfx.pick("bow_disco")
	if s: _musique.stream = s; _musique.play()
	G.noise(Vector3(161.4, 1.0, 61.4), 45.0, "tir")
	_dire("bow_disco")

func interact() -> Variant:
	var P = G.player
	if not dans(P.x, P.z): return null
	var k: String = G.shop.key()
	var p := Vector2(P.x, P.z)
	if p.distance_to(Vector2(161.4, 60.9)) < 1.3 and danse <= 0.0:
		return {"text": func(): return k + "  Mettre un disque", "use": danser}
	if not ouvert and P.y > 3.0 and p.distance_to(PASSAGE + Vector2(-0.6, 0)) < 1.5:
		if cle: return {"text": func(): return k + "  Tourner la clé derrière les livres", "use": func(): ouvrir_passage(); G.say("UN ESCALIER CACHÉ", Color("#ffd84a")); _dire("bow_passage"); if G.reseau: G.reseau.bowling("passage", 0)}
		return {"text": func(): return "Il y a une serrure derrière les livres. Fermée.", "use": func(): _dire("bow_serrure")}
	return pistes.interact(p, k)
