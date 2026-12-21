extends SceneTree
## Fabrique la bibliothèque des matières : data/materiaux.json → assets/materiaux/<nom>.tres (une par surface).
##   godot --headless --path godot --script tools/materiaux.gd
## puis relancer l'import (godot --headless --path godot --import).
##
## Champs d'une entrée :
##   tex          texture Poly Haven / ambientCG (assets/ph/tex/<tex>_diff|_nor|_arm.jpg)
##   repli        autre texture si la première manque
##   couleur      teinte multipliée à la texture ; metal (0..1), rugosite, relief (force du relief)
##   monde        plaquage dans le repère du monde, en répétitions par mètre (1 / taille réelle de la texture)
##   triplanaire  plaquage sur les 3 axes dans le repère de l'objet
##   uv           répétitions par mètre sur un maillage dont les coordonnées de texture sont en mètres (le kit)
##   double_face  dessinée des deux côtés ; emission [couleur, énergie]
##   teinte_sommets  la couleur des sommets du maillage multiplie la texture (une teinte par maison, par volet…)
##   coque        murs, sols et plafonds du complexe (shaders/surface.gdshader) : taille réelle (m), uv_maillage
##                (mètres par UV du maillage), teinte, metal, crasse, macro, grille

const PH := "res://assets/ph/tex/"
const OUT := "res://assets/materiaux/"

func _tex(name: String) -> Texture2D:
	var p := PH + name + ".jpg"
	return load(p) if ResourceLoader.exists(p) else null

func _pbr(e: Dictionary) -> StandardMaterial3D:
	var name: String = e.tex
	if _tex(name + "_diff") == null and e.has("repli"):
		name = e.repli
	var m := StandardMaterial3D.new()
	m.albedo_texture = _tex(name + "_diff")
	var n := _tex(name + "_nor")
	if n:
		m.normal_enabled = true
		m.normal_texture = n
		m.normal_scale = e.get("relief", 1.0)
	var arm := _tex(name + "_arm")
	var metal: float = e.get("metal", 0.0)
	if arm:
		m.ao_enabled = true
		m.ao_texture = arm
		m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.ao_light_affect = 0.6
		m.roughness_texture = arm
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.roughness = e.get("rugosite", 1.0)
		if metal > 0.0:
			m.metallic_texture = arm
			m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
			m.metallic = 1.0
	else:
		m.roughness = e.get("rugosite", 0.9)
		m.metallic = metal
	if e.has("couleur"):
		m.albedo_color = Color(e.couleur)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if e.has("monde"):
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * float(e.monde)
	elif e.get("triplanaire", false):
		m.uv1_triplanar = true
	elif e.has("uv"):
		m.uv1_scale = Vector3.ONE * float(e.uv)          # maillages en mètres (le kit) : répétitions par mètre
	if e.get("double_face", false):
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if e.get("teinte_sommets", false):
		m.vertex_color_use_as_albedo = true
	if e.has("emission"):
		m.emission_enabled = true
		m.emission = Color(e.emission[0])
		m.emission_energy_multiplier = e.emission[1]
	return m

func _coque(e: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/surface.gdshader")
	m.set_shader_parameter("tint", Color(e.teinte))
	m.set_shader_parameter("uv_mul", float(e.uv_maillage) / float(e.taille))
	m.set_shader_parameter("metal_k", e.get("metal", 0.0))
	m.set_shader_parameter("grime_k", e.get("crasse", 0.0))
	m.set_shader_parameter("macro_k", e.get("macro", 0.3))
	m.set_shader_parameter("anti_tile", 0.0 if e.get("grille", false) else 1.0)
	m.set_shader_parameter("tex_diff", _tex(e.tex + "_diff"))
	m.set_shader_parameter("tex_nor", _tex(e.tex + "_nor"))
	m.set_shader_parameter("tex_arm", _tex(e.tex + "_arm"))
	return m

func _init() -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/materiaux.json"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var n := 0
	for k in d:
		var e: Dictionary = d[k]
		var m: Material = _coque(e) if e.get("coque", false) else _pbr(e)
		m.resource_name = k
		var err := ResourceSaver.save(m, OUT + k + ".tres")
		if err != OK:
			printerr("échec ", k, " ", err)
		else:
			n += 1
	# la matière de secours (si un nom manque) : gris moyen, mat
	var miss := StandardMaterial3D.new()
	miss.resource_name = "manquante"
	miss.albedo_color = Color(0.5, 0.5, 0.5)
	ResourceSaver.save(miss, OUT + "manquante.tres")
	print("MATIERES ", n, " → ", OUT)
	quit()
