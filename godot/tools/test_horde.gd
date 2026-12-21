extends SceneTree
## Essai de la horde hors du jeu : 5 zombies (un de chaque sorte) qui marchent, image dans le dossier donné.
##   xvfb-run godot --path . --rendering-method gl_compatibility --script tools/test_horde.gd -- <dossier>

var out := ""
var frames := 0
var H

func _initialize() -> void:
	out = OS.get_cmdline_user_args()[0]
	var root := Node3D.new()
	get_root().add_child(root)
	H = load("res://scripts/horde.gd").new()
	root.add_child(H)
	H._types()
	var n := 0
	for T in H.types:
		var a = H.Ag.new()
		a.t = n; a.i = 0; a.x = -3.0 + n * 1.5; a.z = 0.0; a.yaw = 0.3 * n; a.clip = n % 4; a.ph = 5.0; a.tone = 0.2 * n
		T.n = 1; T.ags.append(a); T.mm.instance_count = 1; T.buf.resize(16)
		H.ags.append(a)
		n += 1
	H._draw(0.0)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(0, 1.2, 6)
	cam.current = true
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.6, 0)
	sun.light_cull_mask = 0xFFFFF
	root.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.3, 0.35, 0.4)
	env.environment.ambient_light_color = Color(0.5, 0.5, 0.5)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	root.add_child(env)

func _process(_d: float) -> bool:
	frames += 1
	if frames < 8:
		return false
	get_root().get_texture().get_image().save_png(out.path_join("horde_test.png"))
	print("types ", H.types.size(), " ok")
	return true
