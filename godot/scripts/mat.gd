class_name Mat
extends RefCounted
## La bibliothèque des matières : une matière par surface (assets/materiaux/<nom>.tres), décrite dans data/materiaux.json
## et fabriquée par tools/materiaux.gd. Les scripts demandent une matière par son nom (Mat.of("batiments_pharma_ext")),
## ils n'en créent pas. Chaque copie du jeu partage la même matière (changer une matière la change partout).

const DIR := "res://assets/materiaux/"
static var _d := {}
static var _m := {}
static var retenir: Array = []          # matières remplacées pendant le chargement : les libérer ferait attendre la carte graphique
static var missing: Array[String] = []

static func data() -> Dictionary:
	if _d.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/materiaux.json"))
		_d = j if j is Dictionary else {}
	return _d

static func info(n: String) -> Dictionary:
	return data().get(n, {})

static func names(prefix := "") -> Array:
	return data().keys().filter(func(k): return k.begins_with(prefix))

static func file(n: String) -> String:
	return DIR + n + ".tres"

## La matière de cette surface ; une matière grise (et un message) si elle manque, pour que le jeu tourne quand même.
static var load_us := 0
static var used: Array[String] = []          # E4 : matières chargées, dans l'ordre (data/precharge.json)
static func of(n: String) -> Material:
	if not _m.has(n):
		var p := file(n)
		if ResourceLoader.exists(p):
			var t0 := Time.get_ticks_usec()
			_m[n] = load(p)
			load_us += Time.get_ticks_usec() - t0
			used.append(n)
		else:
			if not missing.has(n): missing.append(n)
			push_error("matière absente « %s » : lancer tools/materiaux.gd" % n)
			_m[n] = load(DIR + "manquante.tres")
	return _m[n]

## R5 b : petite pièce d'une couleur donnée (pièces de craft, armes bricolées, objets de quête) avec une vraie surface :
## relief, rugosité et creux d'une matière de la bibliothèque (métal brossé, plastique, caoutchouc), sans changer sa
## couleur. Plaquage triplanaire dans le repère de l'objet (k répétitions par mètre). Une matière neuve à chaque appel
## (les scripts la modifient parfois ensuite) ; les textures, elles, sont partagées.
static func detail(col: Color, metal: float, rough: float, k := 8.0) -> StandardMaterial3D:
	var tex := "Metal009" if metal >= 0.5 else ("Rubber004" if rough >= 0.8 and col.get_luminance() < 0.2 else "Plastic010")
	var m := StandardMaterial3D.new()
	m.albedo_color = col; m.metallic = metal; m.roughness = minf(1.0, rough * 1.3)
	var nor: Texture2D = load("res://assets/ph/tex/%s_nor.jpg" % tex)
	var arm: Texture2D = load("res://assets/ph/tex/%s_arm.jpg" % tex)
	if nor:
		m.normal_enabled = true; m.normal_texture = nor; m.normal_scale = 0.6
	if arm:
		m.roughness_texture = arm; m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.ao_enabled = true; m.ao_texture = arm; m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED; m.ao_light_affect = 0.5
	m.uv1_triplanar = true; m.uv1_scale = Vector3.ONE * k
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m
