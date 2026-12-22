class_name Bourg
extends RefCounted
## Les maisons du bourg (version 18) : de vraies maisons photographiées en France et en Belgique (Lost Gecko, Sketchfab, CC BY 4.0)
## à la place des murs plats du code. Même plan (data/rues.json) et mêmes emprises : la grille, les murs et les chemins des
## zombies ne changent pas. data/bourg.json (tools/bourg.py) : taille de chaque maison et place de chacune de ses vitres,
## qui se cassent comme les autres (vitres.gd).

static var D := {}
static var _mat := {}
static var _vit := {}
static var toits := []                 # [boîte au sol, maillage, transformation] : où est le toit (corbeaux)
static var _pris := {}                 # modèle → combien de fois déjà posé
static var _ici := []                  # [modèle, place] : pas deux pareilles côte à côte

static func pret() -> bool:
	if D.is_empty() and FileAccess.file_exists("res://data/bourg.json"): D = JSON.parse_string(FileAccess.get_file_as_string("res://data/bourg.json"))
	return not D.is_empty() and Cat.has("bourg/" + String(D.keys()[0])) and not "--ancien-bourg" in OS.get_cmdline_user_args()

static func patine(m: ShaderMaterial) -> void:
	m.set_shader_parameter("t_bruit", G.level.NOISE)
	m.set_shader_parameter("t_grain", load("res://assets/ph/tex/white_plaster_rough_01_nor.jpg"))
	if int(G.settings.get("quality", 2)) == 0: m.set_shader_parameter("grain", 0.0); m.set_shader_parameter("leger", true)

## Une matière de la bibliothèque, vieillie et sans répétition visible (shaders/facade.gdshader) : les murs et les toits dehors.
static var _fac := {}
static func facade(src: Material, vieux := 1.0, clair := 1.0) -> Material:
	if not src is StandardMaterial3D or "--ancien-bourg" in OS.get_cmdline_user_args(): return src
	var s := src as StandardMaterial3D
	if s.albedo_texture == null or s.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or (s.uv1_triplanar and not s.uv1_world_triplanar): return src
	if _fac.has(s): return _fac[s]
	var m := ShaderMaterial.new(); m.resource_name = s.resource_name
	var co := s.albedo_color
	if clair > 1.0: co = co.lerp(Color.WHITE * co.get_luminance(), 0.55) * clair          # moins jaune, plus clair (murs à l'ombre)
	m.shader = load("res://shaders/facade.gdshader")
	m.set_shader_parameter("t_col", s.albedo_texture)
	if s.normal_enabled: m.set_shader_parameter("t_nor", s.normal_texture)
	if s.roughness_texture: m.set_shader_parameter("t_arm", s.roughness_texture)
	m.set_shader_parameter("teinte", Color(co.r, co.g, co.b)); m.set_shader_parameter("uv_ech", s.uv1_scale); m.set_shader_parameter("uv_dec", s.uv1_offset)
	m.set_shader_parameter("rug", s.roughness); m.set_shader_parameter("metal", s.metallic); m.set_shader_parameter("relief", s.normal_scale * 1.3)
	m.set_shader_parameter("sommets", s.vertex_color_use_as_albedo); m.set_shader_parameter("monde", s.uv1_triplanar)
	m.set_shader_parameter("vieux", vieux)
	if clair > 1.0 and "plaster" in s.albedo_texture.resource_path: m.set_shader_parameter("gris", 0.62)
	patine(m)
	_fac[s] = m
	return m

static func matiere(id: String, src: BaseMaterial3D, v: int) -> ShaderMaterial:
	var k := "%s %d" % [id, v]
	if not _mat.has(k):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/photo_decoupe.gdshader" if src.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED else "res://shaders/photo.gdshader")
		m.set_shader_parameter("t_col", src.albedo_texture); m.set_shader_parameter("t_nor", src.normal_texture)
		m.set_shader_parameter("t_mr", src.roughness_texture)
		m.set_shader_parameter("teinte", [Color(1, 1, 1), Color(1.0, 0.94, 0.86), Color(0.9, 0.94, 1.0)][v])
		m.set_shader_parameter("clair", clampf(0.135 / float(D[id].get("lum", 0.2)), 1.0, 1.6))      # les plus sombres : on doit encore lire la façade à l'ombre
		patine(m)
		_mat[k] = m
	return _mat[k]

## Une façade de longueur L et de profondeur P : une à trois maisons côte à côte, les moins déformées possible.
static func _choix(L: float, P: float, ou: Vector2, rng: RandomNumberGenerator) -> Array:
	var ids: Array = D.keys()
	var cout := func(id: String, sx: float) -> float:
		var c: float = absf(log(P / D[id].taille[2])) * 0.8 + float(_pris.get(id, 0)) * 0.13
		for v in _ici:
			if v[0] == id: c += 1.4 * maxf(0.0, 1.0 - ou.distance_to(v[1]) / 75.0)
		return c + absf(log(sx)) * 3.0
	var mieux := []; var mc := 1e9
	for a in ids:
		var la: float = D[a].taille[0]
		var c: float = cout.call(a, L / la) + rng.randf() * 0.2
		if L / la > 0.75 and L / la < 1.3 and c < mc: mc = c; mieux = [a]
		for b in ids:
			var lb: float = la + D[b].taille[0]
			if L / lb > 0.8 and L / lb < 1.2:
				c = (cout.call(a, L / lb) + cout.call(b, L / lb)) * 0.5 + (0.7 if a == b else 0.0) + 0.06 + rng.randf() * 0.2
				if c < mc: mc = c; mieux = [a, b]
	if L > 17.0:                                 # une longue barre : une rangée de maisons
		var l := []; var s := 0.0
		while s < L - 3.5:
			var bi := ""; var bc := 1e9
			for a in ids:
				if a in l: continue
				var c: float = cout.call(a, 1.0) + rng.randf() * 0.3 + (2.0 if s + D[a].taille[0] > L * 1.18 else 0.0)
				if c < bc: bc = c; bi = a
			l.append(bi); s += D[bi].taille[0]
		mieux = l
	return mieux

## Le corps « b » [x0, z0, x1, z1] d'une maison dont la façade regarde « rue » (0 n, 1 e, 2 s, 3 o). Faux : rien ne va.
static func maison(node: Node3D, b: Array, rue: int, graine: int, y0: float) -> bool:
	var rng := RandomNumberGenerator.new(); rng.seed = graine
	var ew := rue == 1 or rue == 3
	var L: float = (b[3] - b[1]) if ew else (b[2] - b[0])
	var P: float = (b[2] - b[0]) if ew else (b[3] - b[1])
	var ce := Vector2((b[0] + b[2]) * 0.5, (b[1] + b[3]) * 0.5)
	var l := _choix(L, P, ce, rng)
	if l.is_empty(): return false
	var yaw: float = [PI, PI / 2, 0.0, -PI / 2][rue]
	var ba := Basis(Vector3.UP, yaw)
	var s := 0.0
	for id in l: s += D[id].taille[0]
	var sx := L / s
	var u := -L * 0.5
	for id: String in l:
		var t: Array = D[id].taille; var mn: Array = D[id].min
		var lg: float = t[0] * sx
		var sz: float = P / t[2]
		var sy := clampf(sqrt(sx), 0.93, 1.07) * rng.randf_range(0.97, 1.03)
		var mir := -1.0 if rng.randf() < 0.45 else 1.0
		var o := Vector3(ce.x, y0, ce.y) + ba * Vector3(u + lg * 0.5, 0, 0)
		u += lg
		var ec := Basis.from_scale(Vector3(sx * mir, sy, sz))
		var xf := Transform3D(ba * ec, o - ba * ec * Vector3(mn[0] + t[0] * 0.5, 0, mn[2] + t[2] * 0.5))
		_pris[id] = _pris.get(id, 0) + 1; _ici.append([id, ce])
		var v := rng.randi() % 3
		for m in Modeles.mailles("bourg/" + id):
			var mi := MeshInstance3D.new(); mi.name = "Bourg_" + id; mi.mesh = m[0]; mi.transform = xf * m[1]; mi.lod_bias = 4.0
			for k in m[0].get_surface_count(): mi.set_surface_override_material(k, matiere(id, m[0].surface_get_material(k), v))
			node.add_child(mi)
			toits.append([Rect2(b[0], b[1], b[2] - b[0], b[3] - b[1]), m[0], xf * m[1]])
		_carreaux(node, id, xf)
	return true

## Les carreaux (invisibles tant qu'ils sont entiers) devant les vitres de la photo.
static func _carreaux(node: Node3D, id: String, xf: Transform3D) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 0
	for v in D[id].vitres:
		if v.size() < 8: continue
		var bf := Basis(Vector3.UP, {"av": 0.0, "dr": PI / 2, "ar": PI, "ga": -PI / 2}[v[0]])
		var z: float = v[5] + 0.025
		var c := [Vector3(v[1], v[2], z), Vector3(v[3], v[2], z), Vector3(v[3], v[4], z), Vector3(v[1], v[4], z)]
		var uv := [Vector2(v[6][0], v[7][0]), Vector2(v[6][1], v[7][1]), Vector2.ZERO, Vector2(v[6][2], v[7][2])]
		uv[2] = uv[1] + uv[3] - uv[0]
		for i in [0, 1, 2, 0, 2, 3]:
			st.set_uv(uv[i]); st.set_normal((xf.basis * bf * Vector3.BACK).normalized()); st.add_vertex(xf * (bf * c[i]))
		n += 1
	if n == 0: return
	if not _vit.has(id):
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/vitre_photo.gdshader")
		m.set_shader_parameter("t_mr", (Modeles.mailles("bourg/" + id)[0][0].surface_get_material(0) as BaseMaterial3D).roughness_texture)
		_vit[id] = m
	var mi := MeshInstance3D.new(); mi.name = "Carreaux"; mi.mesh = st.commit(); mi.mesh.surface_set_material(0, _vit[id])
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = 90.0
	node.add_child(mi)

## Hauteur du toit au-dessus de (x, z), ou −1.
static func toit(x: float, z: float) -> float:
	var y := -1.0
	for t in toits:
		if not t[0].has_point(Vector2(x, z)): continue
		var inv: Transform3D = t[2].affine_inverse()
		var r: Dictionary = (t[1] as Mesh).generate_triangle_mesh().intersect_ray(inv * Vector3(x, 60, z), (inv.basis * Vector3.DOWN).normalized())
		if not r.is_empty(): y = maxf(y, (t[2] * r.position).y)
	return y
