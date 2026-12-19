class_name Pbr
extends RefCounted
## V1 (19 décembre 2026) : remise à niveau des matériaux des modèles Sketchfab, une fois, au chargement
## (Cat.scene). Les exports Sketchfab mélangent les styles : peintures en miroir (rugosité 0), plastiques
## brillants, couleurs unies vives sans texture, herbes « sans lumière ». Règles :
##  - plus rien de « sans lumière » (sauf ce qui brille) ; les plantes reçoivent la lumière par transparence ;
##  - rugosité plancher : 0,55 pour plastique et peinture, 0,42 pour la carrosserie, 0,38 pour le métal
##    (les vitres restent lisses) ; une carte de rugosité avec un multiplicateur à 0 repasse à 1 ;
##  - couleurs unies : 40 % moins saturées, pas plus claires que 0,58 (fini le plastique blanc et les jouets),
##    avec une crasse et une rugosité irrégulières projetées (pas besoin de coordonnées de texture) ;
##  - véhicules : une pellicule de poussière ocre.
## Zombies et armes sont exclus (leurs matériaux sont déjà justes). Les matériaux partagés ne sont traités qu'une fois.

const SKIP := ["zombies3d/", "horde/", "armes/"]
const CARS := ["ville/berline", "ville/citadine", "ville/compacte", "ville/coupe", "ville/familiale", "ville/monospace",
	"ville/pickup", "ville/suv", "ville/tout_terrain", "ville/ambulance", "ville/bus", "ville/police", "ville/pompiers",
	"ville/taxi", "ville/police_brulee", "ville/police_retournee"]
const DUST := Color(0.6, 0.56, 0.48)

static var _grime: Texture2D
static var _rough: Texture2D
static var stats := {"modeles": 0, "materiaux": 0, "sans_lumiere": 0, "rugosite": 0, "unis": 0}

static func _textures() -> void:
	if _grime: return
	var nz := FastNoiseLite.new()
	nz.seed = 23; nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH; nz.frequency = 0.012; nz.fractal_octaves = 6
	var nz2 := FastNoiseLite.new()
	nz2.seed = 71; nz2.noise_type = FastNoiseLite.TYPE_CELLULAR; nz2.frequency = 0.04
	var a := nz.get_seamless_image(256, 256)
	var b := nz2.get_seamless_image(256, 256)
	var g := Image.create(256, 256, false, Image.FORMAT_RGB8)
	var r := Image.create(256, 256, false, Image.FORMAT_L8)
	for y in 256:
		for x in 256:
			var n := a.get_pixel(x, y).r * 0.9 + b.get_pixel(x, y).r * 0.1
			var k := clampf((n - 0.35) / 0.5, 0.0, 1.0)
			# crasse : de 1 (propre) à 0,85 (sale, un peu brune)
			g.set_pixel(x, y, Color(1.0 - 0.15 * k, 1.0 - 0.17 * k, 1.0 - 0.2 * k))
			r.set_pixel(x, y, Color(0.62 + 0.38 * k, 0, 0))
	g.generate_mipmaps(); r.generate_mipmaps()
	_grime = ImageTexture.create_from_image(g)
	_rough = ImageTexture.create_from_image(r)

static func prepare(id: String, ps: PackedScene) -> void:
	if ps == null: return
	for s in SKIP:
		if id.begins_with(s): return
	var src: String = Cat.info(id).get("source", "")
	if src != "Sketchfab" and not src.begins_with("ancien"): return
	_textures()
	var kind := "vehicule" if id in CARS else ("vegetal" if id.begins_with("jardin/") or id.begins_with("vivant/") or id.begins_with("nature/") else "objet")
	var root := ps.instantiate()
	var st: Array = [root]
	while not st.is_empty():
		var n: Node = st.pop_back()
		st.append_array(n.get_children())
		if n is MeshInstance3D and n.mesh:
			var mi := n as MeshInstance3D
			for i in mi.mesh.get_surface_count():
				for m in [mi.mesh.surface_get_material(i), mi.get_surface_override_material(i)]:
					if m is BaseMaterial3D and not m.has_meta("pbr"):
						fix(m, kind)
	root.free()
	stats.modeles += 1

static func fix(m: BaseMaterial3D, kind: String) -> void:
	m.set_meta("pbr", true)
	stats.materiaux += 1
	var emis := m.emission_enabled and m.emission.get_luminance() * m.emission_energy_multiplier > 0.05
	var glass := m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and m.albedo_texture == null
	if m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED and not emis:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		stats.sans_lumiere += 1
	if kind == "vegetal":
		m.backlight_enabled = true
		m.backlight = Color(0.16, 0.18, 0.1)
		m.metallic = 0.0
		m.roughness = maxf(m.roughness, 0.85)
		m.metallic_specular = 0.3
		return
	if emis: return
	if glass:
		m.roughness = clampf(m.roughness, 0.04, 0.2)
		return
	var r0 := m.roughness
	if m.roughness_texture != null:
		if m.roughness < 0.5: m.roughness = 1.0
	elif m.metallic >= 0.5:
		m.roughness = maxf(m.roughness, 0.38)
	else:
		m.roughness = maxf(m.roughness, 0.42 if kind == "vehicule" else 0.55)
	if m.roughness != r0: stats.rugosite += 1
	var bare := m.albedo_texture == null and m.normal_texture == null and m.roughness_texture == null \
		and m.metallic_texture == null and m.ao_texture == null
	if m.albedo_texture == null:
		var c := m.albedo_color
		var a := c.a
		var L := c.get_luminance()
		c = c.lerp(Color(L, L, L), 0.4)
		var L2 := c.get_luminance()
		if L2 > 0.58: c = c * (0.58 / L2)
		elif L2 < 0.035 and L2 > 0.0: c = c * (0.035 / L2)
		c.a = a
		m.albedo_color = c
		stats.unis += 1
		if bare:
			# crasse et rugosité irrégulières, projetées sur les 3 axes (aucune coordonnée de texture utilisée)
			m.uv1_triplanar = true
			m.uv1_world_triplanar = true                # même grain partout, quelle que soit l'échelle du modèle
			m.uv1_scale = Vector3(1.4, 1.4, 1.4)
			m.detail_enabled = true
			m.detail_albedo = _grime
			m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
			m.detail_uv_layer = BaseMaterial3D.DETAIL_UV_1
			m.roughness_texture = _rough
			m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
			m.roughness = clampf(m.roughness / 0.81, 0.0, 1.0)
	if kind == "vehicule":
		var a2 := m.albedo_color.a
		var cc := (m.albedo_color * 0.94).lerp(DUST, 0.1)
		cc.a = a2
		m.albedo_color = cc


# ------------------------------------------------------------------ ancrage au sol (ombres de contact)
## V1 : une ombre douce et sombre sous chaque objet posé (véhicules, meubles, poubelles, caisses…) : plus d'objets
## qui ont l'air « collés » sur le sol, même sans occlusion ambiante (BASSE, PC léger). Une tache par objet, toutes
## dessinées en quelques appels (une grille de 48 m : seules les cases dans le champ de vision sont dessinées).
const NO_SHADOW := ["armes/", "horde/", "zombies3d/", "nature/", "jardin/herbe", "jardin/touffe", "jardin/mauvaise",
	"vivant/", "hdri/", "recit/papier", "butin/", "craft/"]
const NO_WORDS := ["lamp", "lustre", "neon", "néon", "suspen", "applique", "panneau", "enseigne", "cadre", "tableau",
	"horloge", "extincteur", "store", "rideau", "fenetre", "porte", "affiche", "camera", "feu_", "cable", "gouttiere"]

static func _blob_mat() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float strength = 0.5;
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float d = length(p * vec2(1.0, 1.0));
	// carré aux coins arrondis, très flou : plus sombre au centre, rien au bord
	vec2 q = abs(p);
	float box = length(max(q - vec2(0.45), 0.0)) + min(max(q.x, q.y) - 0.45, 0.0);
	float k = 1.0 - smoothstep(-0.45, 0.55, box);
	k *= k;
	ALBEDO = vec3(1.0 - strength * k * COLOR.a);
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.render_priority = -1
	return m

static func contact_shadows(top: Node) -> int:
	var by_file := {}
	for id in Cat.ids():
		var f: String = Cat.info(id).get("fichier", "")
		if f != "": by_file[f] = id
	var cells := {}
	var st: Array = [top]
	var n_ok := 0
	while not st.is_empty():
		var n: Node = st.pop_back()
		var f := n.scene_file_path
		if f != "" and by_file.has(f) and n is Node3D:
			var id: String = by_file[f]
			if _wants(id) and (n as Node3D).is_visible_in_tree():
				var b = _blob(n as Node3D)
				if b != null:
					var c := Vector2i(floori(b.origin.x / 48.0), floori(b.origin.z / 48.0))
					cells[c] = cells.get(c, []) + [b]
					n_ok += 1
			continue                # pas d'ombres pour les morceaux à l'intérieur d'un modèle
		st.append_array(n.get_children())
	var mat := _blob_mat()
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	q.orientation = PlaneMesh.FACE_Y
	var holder := Node3D.new()
	holder.name = "OmbresContact"
	top.add_child(holder)
	for c in cells:
		var arr: Array = cells[c]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = q
		mm.instance_count = arr.size()
		for i in arr.size():
			mm.set_instance_transform(i, arr[i])
			mm.set_instance_color(i, Color(1, 1, 1, 1))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mi.visibility_range_end = 90.0
		mi.visibility_range_end_margin = 10.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		holder.add_child(mi)
	return n_ok

static func _wants(id: String) -> bool:
	for s in NO_SHADOW:
		if id.begins_with(s): return false
	for w in NO_WORDS:
		if w in id: return false
	return true

## La tache d'un objet : son encombrement dans son propre repère (tourné comme lui, à plat), 20 % plus large,
## posée 1 cm au-dessus de son point le plus bas. Rien si l'objet flotte (plus de 30 cm au-dessus du sol connu),
## s'il est minuscule ou immense.
static func _blob(n: Node3D) -> Variant:
	var inv := n.global_transform.affine_inverse()
	var box := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.visible: continue
		var bb: AABB = (inv * (mi as MeshInstance3D).global_transform) * (mi as MeshInstance3D).get_aabb()
		box = bb if first else box.merge(bb)
		first = false
	if first: return null
	var sc := n.global_transform.basis.get_scale()
	var sx := box.size.x * sc.x
	var sz := box.size.z * sc.z
	var sy := box.size.y * sc.y
	if sx * sz < 0.12 or sx * sz > 60.0 or sy < 0.2: return null
	# objet couché ou penché : pas d'ombre de contact (son encombrement « à plat » serait faux)
	var up := n.global_transform.basis.y.normalized()
	if up.y < 0.9: return null
	var c := box.get_center()
	var bottom := n.global_transform * Vector3(c.x, box.position.y, c.z)
	var gy := Rues.floor_y(bottom.x, bottom.z)
	if not (absf(bottom.y - gy) < 0.3 or absf(bottom.y) < 0.3): return null
	var fwd := Vector3(n.global_transform.basis.z.x, 0, n.global_transform.basis.z.z).normalized()
	var rgt := Vector3(n.global_transform.basis.x.x, 0, n.global_transform.basis.x.z).normalized()
	var b := Basis(rgt * sx * 1.2, Vector3.UP, fwd * sz * 1.2)
	return Transform3D(b, Vector3(bottom.x, bottom.y + 0.012, bottom.z))
