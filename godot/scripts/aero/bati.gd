class_name AeroBati
extends RefCounted
## Le maçon de l'aéroport : murs, sols, vitres, poutres, posés à la vraie taille avec de vraies matières photographiées
## (Poly Haven, ambientCG), en mètres. Tout ce qui a la même matière dans un même carré ne fait qu'un maillage.

const PH := "res://assets/ph/tex/"
## matière : [texture, taille d'une répétition (m), teinte, rugosité ×, métal, relief]
const MATS := {
	"terrazzo": ["=terrazzo", 2.4, "#ffffff", 1.0, 0.0, 0.0], "granit": ["=granit", 2.4, "#ffffff", 1.0, 0.0, 0.0], "marbre": ["=marbre", 2.4, "#ffffff", 0.9, 0.0, 0.0],
	"carreau_blanc": ["Tiles040", 2.4, "#eceeed", 0.5, 0.0, 0.6], "carreau_mur": ["Tiles133A", 1.2, "#ffffff", 0.5, 0.0, 0.8],
	"moquette": ["rough_linen", 0.6, "#8b919a", 1.0, 0.0, 0.8, 0.9], "moquette_rouge": ["rough_linen", 0.6, "#b8665a", 1.0, 0.0, 0.8, 0.85],
	"moquette_or": ["rough_linen", 0.6, "#c4ab88", 1.0, 0.0, 0.8, 0.95], "lino": ["PaintedPlaster017", 2.0, "#b4b6ae", 0.45, 0.0, 0.3],
	"platre": ["PaintedPlaster017", 2.4, "#e4e1d8", 1.0, 0.0, 0.5], "platre_bleu": ["PaintedPlaster017", 2.4, "#8fa3ae", 1.0, 0.0, 0.5],
	"platre_vert": ["PaintedPlaster017", 2.4, "#a9b8a4", 1.0, 0.0, 0.5], "platre_use": ["worn_cracked_plaster", 3.0, "#d8d2c4", 1.0, 0.0, 1.0],
	"papier": ["rough_linen", 0.8, "#e6d4b8", 1.0, 0.0, 0.5, 1.1], "bois": ["plywood", 2.0, "#d4e0f2", 0.8, 0.0, 0.4],
	"bois_clair": ["plywood", 2.0, "#e2cfae", 0.8, 0.0, 0.4], "beton": ["Concrete034", 3.0, "#c2c1bb", 1.0, 0.0, 0.8],
	"beton_brut": ["concrete_wall_006", 3.0, "#bdbbb3", 1.0, 0.0, 1.0], "beton_sale": ["concrete_floor_worn_001", 4.0, "#a9a79e", 1.0, 0.0, 1.0],
	"beton_casse": ["damaged_concrete_floor", 4.0, "#b3b0a6", 1.0, 0.0, 1.0], "parpaing": ["concrete_block_wall", 2.6, "#c9c6bc", 1.0, 0.0, 1.0],
	"tole": ["painted_metal_shutter", 4.0, "#d6d6d2", 0.8, 0.3, 1.0, 1.0], "tole_bleue": ["painted_metal_shutter", 4.0, "#7f9cb0", 0.8, 0.3, 1.0],
	"alu": ["Metal009", 1.6, "#c4c8c9", 0.75, 0.75, 0.4], "alu_noir": ["Metal009", 1.6, "#3a3e41", 0.8, 0.6, 0.4], "acier": ["Metal009", 2.0, "#8d9598", 0.9, 0.35, 0.8],
	"rouille": ["rusty_metal_02", 2.0, "#c0a894", 1.0, 0.3, 1.0], "strie": ["exterior_wall_cladding", 1.1, "#a9adb0", 0.7, 0.55, 1.0], "grille_metal": ["metal_grate_rusty", 1.2, "#a6a39c", 1.0, 0.5, 1.0],
	"plafond": ["OfficeCeiling003", 2.4, "#eceae4", 1.0, 0.0, 0.6], "panneau": ["concrete_wall_004", 3.6, "#e8e8f0", 0.7, 0.0, 0.5, 1.5],
	"caoutchouc": ["rubber_tiles", 1.5, "#4b4d4e", 1.0, 0.0, 0.8], "noir": ["Plastic010", 1.0, "#1f2224", 0.8, 0.0, 0.5], "gris": ["Plastic010", 1.0, "#8d9293", 0.8, 0.0, 0.5],
	"blanc": ["Plastic010", 1.0, "#e9eae6", 0.7, 0.0, 0.4], "jaune": ["Plastic010", 1.0, "#e0ad1e", 0.8, 0.0, 0.4], "rouge": ["Plastic010", 1.0, "#a5281f", 0.8, 0.0, 0.4],
	"bleu": ["Plastic010", 1.0, "#2c4d68", 0.8, 0.0, 0.4], "cuir": ["fabric_leather_02", 1.0, "#5a3d2e", 0.9, 0.0, 0.8], "tissu": ["rough_linen", 0.7, "#5d6b78", 1.0, 0.0, 0.8],
	"rideau": ["rough_linen", 1.0, "#c0422f", 1.0, 0.0, 0.7, 0.9], "drap": ["rough_linen", 1.0, "#ffeccc", 1.0, 0.0, 0.6, 1.4], "brique": ["red_brick", 2.0, "#ffffff", 1.0, 0.0, 1.0],
	"facade_hotel": ["Facade022A", 12.0, "#ffffff", 1.0, 0.0, 0.6], "facade_a": ["Facade021A", 12.0, "#ffffff", 1.0, 0.0, 0.6], "facade_b": ["Facade023A", 12.0, "#ffffff", 1.0, 0.0, 0.6],
	"facade_c": ["Facade024A", 12.0, "#ffffff", 1.0, 0.0, 0.6], "facade_d": ["Facade025A", 12.0, "#ffffff", 1.0, 0.0, 0.6], "terre": ["rocky_terrain_02", 2.4, "#a08468", 1.0, 0.0, 1.2], "gravier": ["gravel_floor", 3.0, "#c5c1b8", 1.0, 0.0, 1.0],
	"papier_blanc": ["Plastic010", 1.0, "#f6f5ef", 0.9, 0.0, 0.2], "verre_plein": ["Plastic010", 1.0, "#ffffff", 0.12, 0.0, 0.2],
	"rideau_fer": ["painted_metal_shutter", 2.4, "#c9cbc8", 0.9, 0.4, 1.0], "toile": ["hessian_230", 1.4, "#b9b7a6", 1.0, 0.0, 0.6],
}
const DECALS := {"d_sang0": "blood_floor_0", "d_sang1": "blood_floor_1", "d_traine": "blood_drag", "d_mur0": "blood_wall_0", "d_mur1": "blood_wall_1", "d_sale0": "dirt_0", "d_sale1": "dirt_1", "d_fuite0": "leak_0", "d_fuite1": "leak_1", "d_fissure": "crack_1"}
static var _m := {}

static func mat(n: String) -> Material:
	if _m.has(n): return _m[n]
	var m := StandardMaterial3D.new()
	m.resource_name = n
	if n == "verre" or n == "verre_sale" or n == "garde":
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = {"verre": Color(0.55, 0.66, 0.68, 0.16), "verre_sale": Color(0.42, 0.46, 0.42, 0.34), "garde": Color(0.7, 0.82, 0.84, 0.14)}[n]
		m.roughness = 0.06; m.metallic = 0.0; m.metallic_specular = 0.9
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		if n == "verre_sale":
			m.albedo_texture = _salissure(); m.uv1_scale = Vector3.ONE / 4.0
	elif n in ["produits", "affiches", "papiers", "affiches_lum"]:                      # planches d'images (tools/aero/produits.py, affiches.py)
		m.albedo_texture = load("res://assets/aero_tex/%s.jpg" % n.replace("_lum", "")); m.roughness = 0.55; m.vertex_color_use_as_albedo = true
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if n == "affiches_lum": m.emission_enabled = true; m.emission_texture = m.albedo_texture; m.emission_energy_multiplier = 0.9; m.emission = Color.WHITE; m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	elif n in DECALS:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_texture = load("res://assets/decals/%s.png" % DECALS[n]); m.roughness = 0.9; m.vertex_color_use_as_albedo = true
	elif n == "fenetre":                                          # une fenêtre habitée, vue de dehors : rideau éclairé par derrière
		var d0: Array = MATS.drap
		m.albedo_texture = load(PH + String(d0[0]) + "_diff.jpg"); m.albedo_color = Color("#d9a860"); m.emission_enabled = true; m.emission_texture = m.albedo_texture; m.emission = Color("#ff9a3c"); m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY; m.emission_energy_multiplier = 7.0; m.vertex_color_use_as_albedo = true
	elif n.begins_with("lampe"):
		var c: Color = {"lampe": Color(1.0, 0.95, 0.86), "lampe_eteinte": Color(0.62, 0.64, 0.62), "lampe_rouge": Color(1.0, 0.16, 0.08), "lampe_verte": Color(0.25, 1.0, 0.5),
			"lampe_jaune": Color(1.0, 0.78, 0.15), "lampe_bleue": Color(0.45, 0.8, 1.0), "lampe_chaude": Color(1.0, 0.72, 0.42)}.get(n, Color.WHITE)
		m.albedo_color = c
		if n != "lampe_eteinte":
			m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = 2.2
	else:
		var d: Array = MATS.get(n, MATS.beton)
		var f := PH + String(d[0]) if not String(d[0]).begins_with("=") else "res://assets/aero_tex/" + String(d[0]).substr(1)
		m.albedo_texture = load(f + "_diff.jpg"); m.albedo_color = Color(d[2]) * (float(d[6]) if d.size() > 6 else 1.0); m.albedo_color.a = 1.0
		var nor: Texture2D = load(f + "_nor.jpg") if ResourceLoader.exists(f + "_nor.jpg") else null
		if nor: m.normal_enabled = true; m.normal_texture = nor; m.normal_scale = d[5]
		if ResourceLoader.exists(f + "_arm.jpg"):
			var arm: Texture2D = load(f + "_arm.jpg")
			m.roughness_texture = arm; m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
			m.ao_enabled = true; m.ao_texture = arm; m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED; m.ao_light_affect = 0.3
		m.roughness = d[3]; m.metallic = d[4]
		m.uv1_scale = Vector3.ONE / float(d[1])
		m.vertex_color_use_as_albedo = true
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_m[n] = m
	return m

static func _salissure() -> ImageTexture:
	var b := FastNoiseLite.new(); b.seed = 4; b.frequency = 0.02; b.fractal_octaves = 5
	var im := Image.create(256, 256, true, Image.FORMAT_RGBA8)
	for y in 256:
		for x in 256:
			var v := clampf(b.get_noise_2d(x, y * 0.35) * 1.4 + 0.55, 0.0, 1.0)
			im.set_pixel(x, y, Color(1, 1, 1, v))
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

class Lot:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var u := PackedVector2Array()
	var t := PackedFloat32Array()
	var c := PackedColorArray()
	var i := PackedInt32Array()

var maille := 64.0
var lots := {}                   # "matière|i|j" → Lot
var teinte := Color.WHITE        # couleur (usure) des prochaines faces
var ombre := {}                  # matières sans ombre portée
var quads := 0

var groupe := "ville"          # étage en cours : ce qui n'est pas visible d'où l'on est se cache d'un coup
func _lot(m: String, p: Vector3) -> Lot:
	var cote := maille if not groupe in ["hotel", "sous1", "sous2", "chambres"] else 32.0      # plus fin dedans : 8 lampes au plus éclairent un maillage
	var k := "%s|%d|%d|%s" % [m, floori(p.x / cote), floori(p.z / cote), groupe]
	var l: Lot = lots.get(k)
	if l == null: l = Lot.new(); lots[k] = l
	return l

## Quatre points dans le sens des aiguilles d'une montre vus de devant ; la texture suit le mur, en mètres.
func quad(m: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, uv: PackedVector2Array = PackedVector2Array()) -> void:
	var n := (c - a).cross(b - a)
	if n.length_squared() < 1e-12: return
	n = n.normalized()
	var l := _lot(m, (a + c) * 0.5)
	var k := l.v.size()
	var tx: Vector3
	if absf(n.y) > 0.75: tx = Vector3.RIGHT
	elif absf(n.x) > absf(n.z): tx = Vector3(0, 0, -signf(n.x))
	else: tx = Vector3(signf(n.z), 0, 0)
	tx = (tx - n * tx.dot(n)).normalized()
	var ty := n.cross(tx)
	var i := 0
	for p in [a, b, c, d]:
		l.v.append(p); l.n.append(n); l.c.append(teinte)
		if uv.is_empty(): l.u.append(Vector2(tx.dot(p), -ty.dot(p)))
		else: l.u.append(uv[i])
		l.t.append(tx.x); l.t.append(tx.y); l.t.append(tx.z); l.t.append(1.0)
		i += 1
	l.i.append(k); l.i.append(k + 1); l.i.append(k + 2); l.i.append(k); l.i.append(k + 2); l.i.append(k + 3)
	quads += 1

const HAUT := 1
const BAS := 2
const COTES := 4
const TOUT := 7

## Une boîte droite. faces : HAUT | BAS | COTES. dessus = autre matière pour le dessus.
func boite(m: String, x0: float, y0: float, z0: float, x1: float, y1: float, z1: float, faces := 5, dessus := "") -> void:
	if faces & HAUT: quad(dessus if dessus != "" else m, Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x0, y1, z1))
	if faces & BAS: quad(m, Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y0, z0), Vector3(x0, y0, z0))
	if faces & COTES:
		quad(m, Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y0, z1), Vector3(x0, y0, z1))
		quad(m, Vector3(x1, y1, z0), Vector3(x0, y1, z0), Vector3(x0, y0, z0), Vector3(x1, y0, z0))
		quad(m, Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(x1, y0, z0), Vector3(x1, y0, z1))
		quad(m, Vector3(x0, y1, z0), Vector3(x0, y1, z1), Vector3(x0, y0, z1), Vector3(x0, y0, z0))

## Une boîte tournée : c = centre du dessous, s = taille.
func boite_r(m: String, c: Vector3, s: Vector3, ry: float, faces := 5, rx := 0.0) -> void:
	var B := Basis(Vector3.UP, ry) * Basis(Vector3.RIGHT, rx)
	var x := B.x * s.x * 0.5; var y := B.y * s.y; var z := B.z * s.z * 0.5
	if faces & HAUT: quad(m, c - x + y - z, c + x + y - z, c + x + y + z, c - x + y + z)
	if faces & BAS: quad(m, c - x + z, c + x + z, c + x - z, c - x - z)
	if faces & COTES:
		quad(m, c - x + y + z, c + x + y + z, c + x + z, c - x + z)
		quad(m, c + x + y - z, c - x + y - z, c - x - z, c + x - z)
		quad(m, c + x + y + z, c + x + y - z, c + x - z, c + x + z)
		quad(m, c - x + y - z, c - x + y + z, c - x + z, c - x - z)

## Une poutre entre deux points (section l × h).
func poutre(m: String, a: Vector3, b: Vector3, l: float, h: float) -> void:
	var d := (b - a).normalized()
	var s := (d.cross(Vector3.UP) if absf(d.y) < 0.98 else Vector3.RIGHT).normalized() * l * 0.5
	var u := s.cross(d).normalized() * h * 0.5
	for e in [[s, u], [u, -s], [-s, -u], [-u, s]]:
		var p: Vector3 = e[0]; var q: Vector3 = e[1]
		quad(m, a + p + q, b + p + q, b + p - q, a + p - q)
	quad(m, a - s + u, a + s + u, a + s - u, a - s - u)
	quad(m, b + s + u, b - s + u, b - s - u, b + s - u)

## Un cylindre debout (poteau, cuve).
func fut(m: String, c: Vector3, r0: float, r1: float, h: float, n := 16, dessus := true) -> void:
	for i in n:
		var a := TAU * i / n; var b := TAU * (i + 1) / n
		var p := Vector3(cos(a), 0, sin(a)); var q := Vector3(cos(b), 0, sin(b))
		var pu := PackedVector2Array([Vector2(a * r0, -c.y - h), Vector2(b * r0, -c.y - h), Vector2(b * r0, -c.y), Vector2(a * r0, -c.y)])
		quad(m, c + q * r1 + Vector3.UP * h, c + p * r1 + Vector3.UP * h, c + p * r0, c + q * r0, PackedVector2Array([pu[1], pu[0], pu[3], pu[2]]))
		if dessus and r1 > 0.05: quad(m, c + Vector3.UP * h, c + p * r1 + Vector3.UP * h, c + q * r1 + Vector3.UP * h, c + Vector3.UP * h + (p + q) * 0.001)

## Un sol (ou un plafond) découpé en carreaux de 16 m au plus, pour rester dans son carré.
func plan(m: String, x0: float, z0: float, x1: float, z1: float, y: float, plafond := false) -> void:
	var nx := maxi(1, ceili((x1 - x0) / 32.0)); var nz := maxi(1, ceili((z1 - z0) / 32.0))
	for j in nz:
		for i in nx:
			var a := lerpf(x0, x1, float(i) / nx); var b := lerpf(x0, x1, float(i + 1) / nx)
			var c := lerpf(z0, z1, float(j) / nz); var d := lerpf(z0, z1, float(j + 1) / nz)
			if plafond: quad(m, Vector3(a, y, d), Vector3(b, y, d), Vector3(b, y, c), Vector3(a, y, c))
			else: quad(m, Vector3(a, y, c), Vector3(b, y, c), Vector3(b, y, d), Vector3(a, y, d))

## Une motte de terre retournée : bords irréguliers qui s'enfoncent dans l'herbe, surface arrondie. al = le hasard (de a à b).
func motte(m: String, c: Vector3, rx: float, rz: float, h: float, ry: float, al: Callable) -> void:
	var N := 14; var anneaux := [0.0, 0.45, 0.78, 1.0]
	var P := []
	var bord := []
	for i in N: bord.append(al.call(0.68, 1.12))
	for j in anneaux.size():
		var r: float = anneaux[j]
		for i in N:
			var a := TAU * i / N; var k: float = r * lerpf(1.0, bord[i], r)
			var y := h * (1.0 - r * r) * float(al.call(0.65, 1.25)) if j > 0 and j < 3 else (h if j == 0 else -0.06)
			P.append(c + Vector3(cos(a) * k * rx, y, sin(a) * k * rz).rotated(Vector3.UP, ry))
	var nor := []; nor.resize(P.size()); nor.fill(Vector3.ZERO)
	var tri := []
	for j in anneaux.size() - 1:
		for i in N:
			var a0 := j * N + i; var a1 := j * N + (i + 1) % N; var b0 := a0 + N; var b1 := a1 + N
			for t in [[a0, b0, b1], [a0, b1, a1]]:
				var f: Vector3 = (P[t[2]] - P[t[0]]).cross(P[t[1]] - P[t[0]])
				if f.y < 0.0: t = [t[0], t[2], t[1]]; f = -f
				tri.append_array(t)
				for q in t: nor[q] += f
	var l := _lot(m, c); var b := l.v.size()
	for i in P.size():
		l.v.append(P[i]); l.n.append((nor[i] as Vector3).normalized() if (nor[i] as Vector3).length() > 0.0 else Vector3.UP); l.u.append(Vector2(P[i].x, P[i].z)); l.c.append(teinte)
		l.t.append_array(PackedFloat32Array([1.0, 0.0, 0.0, 1.0]))
	for q in tri: l.i.append(b + q)
	quads += tri.size() / 6

func poser(parent: Node3D, loin := 0.0, calque := 1, ombres := true, groupes := {}) -> int:
	var n := 0
	var ou := {}
	for k in lots:
		var l: Lot = lots[k]
		var a := []; a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = l.v; a[Mesh.ARRAY_NORMAL] = l.n; a[Mesh.ARRAY_TEX_UV] = l.u; a[Mesh.ARRAY_TANGENT] = l.t; a[Mesh.ARRAY_COLOR] = l.c; a[Mesh.ARRAY_INDEX] = l.i
		var me := ArrayMesh.new(); me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		var mn: String = k.get_slice("|", 0)
		me.surface_set_material(0, mat(mn))
		var mi := MeshInstance3D.new(); mi.mesh = me; mi.layers = calque
		if not ombres or mn.begins_with("verre") or mn == "garde" or mn.begins_with("d_") or mn in ["papiers", "affiches"] or mn == "fenetre" or mn.begins_with("lampe") or (loin > 0.0 and mn in ["terrazzo", "moquette", "granit", "lino", "marbre", "moquette_or", "moquette_rouge"]): mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif loin == 0.0 and mn in ["terrazzo", "beton_sale", "marbre", "moquette_or", "moquette_rouge", "gravier"]: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		if loin > 0.0: mi.visibility_range_end = loin + me.get_aabb().size.length() * 0.5; mi.visibility_range_end_margin = loin * 0.08
		mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		var g: String = k.get_slice("|", 3)
		if not ou.has(g):
			ou[g] = Node3D.new(); ou[g].name = g; parent.add_child(ou[g])
			if not groupes.has(g): groupes[g] = {}
			groupes[g][String(parent.name)] = ou[g]
		ou[g].add_child(mi); n += 1
	lots.clear()
	return n
