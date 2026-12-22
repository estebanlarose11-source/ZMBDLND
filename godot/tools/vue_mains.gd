extends Node3D
## Voir les mains seules : godot --path . res://tools/vue_mains.tscn -- --sortie=<préfixe>
func _ready() -> void:
	var pre := "/tmp/mains_"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sortie="): pre = a.substr(9)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.2, 0.22, 0.24)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.7, 0.75, 0.8); e.ambient_light_energy = 0.5
	we.environment = e; add_child(we)
	var c := Camera3D.new(); c.fov = 62.0; c.near = 0.03; add_child(c); c.current = true
	var l := DirectionalLight3D.new(); l.rotation = Vector3(-0.9, 0.6, 0); l.light_energy = 1.6; add_child(l)
	var m = load("res://scripts/mains.gd").new()
	c.add_child(m)
	for g in ["fouille", "planche", "soin"]:
		m.force = g
		for n in 3:
			for i in 14: m.tick(1.0 / 30.0)
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s%s%d.png" % [pre, g, n])
	pass
	print("MAINS FIN")
	get_tree().quit()
