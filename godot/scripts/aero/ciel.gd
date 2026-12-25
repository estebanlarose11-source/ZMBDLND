class_name AeroCiel
extends Node3D
## Le temps qui passe dans le chapitre 2 : le crash au coucher du soleil, la nuit au Satellite, l'aube au décollage.
## h = heure (17,5 → 31 = 7 h du matin). Tout est interpolé entre des moments réglés à la main.

#          h     hauteur soleil°, azimut°, couleur lumière, énergie | haut, bas, nuage, ombre | lueur, k | étoiles | ambiance (couleur, énergie) | brume (couleur, densité) | exposition
const T := [
	[17.0, 16.0, 250.0, "#ffd9a6", 2.1, "#5b86b0", "#e9c79a", "#ffe6c4", "#8f93a0", "#ffb066", 0.9, 0.0, "#b9c2cf", 0.62, "#d8b88e", 0.00035, 1.0],
	[18.4, 6.0, 256.0, "#ffab66", 1.9, "#456a99", "#f0a566", "#ffb98a", "#776f86", "#ff8a3c", 1.3, 0.0, "#a9a6b8", 0.5, "#d99a66", 0.00055, 1.05],
	[19.2, 2.0, 260.0, "#ff7d42", 0.95, "#283d66", "#c9663c", "#e0705a", "#4a4560", "#ff6a2c", 1.2, 0.15, "#6f749a", 0.42, "#8a5a56", 0.0007, 1.15],
	[20.4, 34.0, 120.0, "#b9c4d6", 0.34, "#12161f", "#2c323d", "#3b424f", "#0f131b", "#74859f", 0.25, 1.0, "#646c78", 0.36, "#292e38", 0.0008, 1.35],
	[27.0, 46.0, 190.0, "#b9c4d6", 0.36, "#0e1219", "#232932", "#323a47", "#0c1017", "#74859f", 0.25, 1.0, "#5d6570", 0.36, "#21262f", 0.0009, 1.35],
	[29.6, 3.0, 84.0, "#ff9a66", 0.55, "#33548a", "#d98a6a", "#ef9f8a", "#454a66", "#ff8a4c", 1.0, 0.1, "#7a86ac", 0.42, "#a98a86", 0.0012, 1.2],
	[31.0, 12.0, 92.0, "#ffd2a0", 1.9, "#5a8cc0", "#f0cfa4", "#fff0da", "#96a0b2", "#ffc27a", 0.9, 0.0, "#bcc8d8", 0.6, "#dcc6a4", 0.0008, 1.0]]
var h := 18.4
var soleil: DirectionalLight3D
var env: Environment
var ciel: ShaderMaterial
var dedans := 0.0                # 0 = dehors, 1 = au fond d'un bâtiment (l'ambiance baisse)
var sous_terre := false:          # au sous-sol, ni soleil ni lune
	set(v):
		if v != sous_terre: sous_terre = v; _eclairer()
var _en := 0.0
## Le soleil ne disparaît jamais tout à fait : l'enlever ou le remettre fait refaire toutes les matières (un gel en descendant au laboratoire).
func _eclairer() -> void:
	var on := _en > 0.01 and not sous_terre
	soleil.light_energy = _en if on else 0.0; soleil.shadow_enabled = on
	soleil.light_cull_mask = 0xFFFFFFFF if on or GL else 0
var lieu := ""                    # niveau où l'on se trouve
var expo := 1.0                  # réglage du joueur

func _init(e: Environment) -> void:
	env = e
	soleil = DirectionalLight3D.new(); soleil.shadow_enabled = true
	soleil.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	soleil.directional_shadow_max_distance = 260.0; soleil.directional_shadow_split_1 = 0.05; soleil.directional_shadow_split_2 = 0.16; soleil.directional_shadow_split_3 = 0.42
	soleil.shadow_bias = 0.06; soleil.shadow_normal_bias = 1.6; soleil.directional_shadow_fade_start = 0.85
	add_child(soleil)
	ciel = ShaderMaterial.new(); ciel.shader = load("res://shaders/ciel_aero.gdshader")
	ciel.set_shader_parameter("pano", load(Cat.path("hdri/kloppenheim_07_puresky")))
	var s := Sky.new(); s.sky_material = ciel; s.radiance_size = Sky.RADIANCE_SIZE_128; s.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.sky = s; env.background_mode = Environment.BG_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.fog_enabled = true; env.fog_mode = Environment.FOG_MODE_EXPONENTIAL; env.fog_aerial_perspective = 0.35; env.fog_sun_scatter = 0.12; env.fog_sky_affect = 0.0

func regler(heure: float) -> void:
	h = heure
	var a: Array = T[0]; var c: Array = T[-1]
	for i in T.size() - 1:
		if h >= T[i][0] and h <= T[i + 1][0]: a = T[i]; c = T[i + 1]
	var k := clampf((h - a[0]) / maxf(0.01, c[0] - a[0]), 0.0, 1.0)
	var f := func(i: int) -> float: return lerpf(a[i], c[i], k)
	var q := func(i: int) -> Color: return Color(a[i]).lerp(Color(c[i]), k)
	var el: float = f.call(1); var az: float = f.call(2); var en: float = f.call(4)
	# le soleil se couche, puis la lune se lève : jamais une lumière qui glisse d'un bord à l'autre
	if (a[0] == 19.2 or a[0] == 27.0):
		if k < 0.5: el = lerpf(a[1], -3.0 if a[0] == 19.2 else a[1], k * 2); az = a[2]; en = lerpf(a[4], 0.0, k * 2)
		else: el = c[1]; az = c[2]; en = lerpf(0.0, c[4], k * 2 - 1)
	soleil.rotation = Vector3(-deg_to_rad(maxf(el, 0.5)), -deg_to_rad(az) + PI, 0)
	soleil.light_color = q.call(3); _en = en; _eclairer()
	for t in [["haut", 5], ["bas", 6], ["nuage", 7], ["ombre", 8], ["lueur", 9]]: ciel.set_shader_parameter(t[0], q.call(t[1]))
	ciel.set_shader_parameter("lueur_k", f.call(10)); ciel.set_shader_parameter("etoiles", f.call(11))
	ambiance()
	env.fog_light_color = q.call(14); env.fog_density = f.call(15); env.fog_light_energy = 1.0
	set_meta("amb", [q.call(12), f.call(13), f.call(16)]); ambiance()

func nuit() -> float: return smoothstep(18.9, 20.2, h) * (1.0 - smoothstep(28.6, 30.0, h))

func ambiance() -> void:
	if not has_meta("amb"): return
	var m: Array = get_meta("amb")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	# dedans, la pénombre reste lisible : on devine la salle sans la lampe ; l'hôtel habité est plus chaud et plus clair
	var int_c: Color = {"hotel": Color("#94877a"), "chambres": Color("#8a7c6e")}.get(lieu, Color("#6c7888") if not sous_terre else Color("#66706e"))
	var int_e: float = {"hotel": 0.95, "chambres": 0.9}.get(lieu, 0.72 if sous_terre else lerpf(0.95, 1.15, smoothstep(0.36, 0.55, m[1])))
	env.ambient_light_color = (m[0] as Color).lerp(int_c, dedans); env.ambient_light_energy = lerpf(m[1], int_e, dedans) * (1.0 if GL else 0.75)
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_exposure = m[2] * expo * lerpf(1.0, 0.7 if lieu in ["hotel", "chambres"] else 1.12, dedans)
static var GL := RenderingServer.get_current_rendering_method() == "gl_compatibility"
