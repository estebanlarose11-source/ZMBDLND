extends Node3D
## Le coéquipier et son arme de corps à corps : vue_ami.tscn -- --sortie=<préfixe>
func _ready() -> void:
	var pre := "/tmp/ami_"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sortie="): pre = a.substr(9)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.2, 0.22, 0.24)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.7, 0.75, 0.8); e.ambient_light_energy = 0.5
	we.environment = e; add_child(we)
	var c := Camera3D.new(); c.fov = 40.0; add_child(c); c.position = Vector3(1.9, 1.5, 2.6); c.look_at(Vector3(0, 1.1, 0)); c.current = true
	var li := DirectionalLight3D.new(); li.rotation = Vector3(-0.9, 0.6, 0); li.light_energy = 1.2; add_child(li)
	var M = load("res://scripts/melee.gd").new(); G.melee = M
	add_child(M)
	var W = load("res://scripts/weapons.gd").new(); G.weapons = W
	var R = G.reseau if G.reseau else load("res://scripts/reseau.gd").new()
	for a in ["batte", "tronco", "golf", "ak74"]:
		for k in [9.0, 0.08, 0.2, 0.32]:
			var h := Humain.creer("soldat"); add_child(h)
			h.jouer("repos", 0.0)
			if a == "ak74": h.armer(a); h.vise = Vector3(0, 1.4, 8)
			else: h.armer_melee(a)
			R._h = h; R.ami.x = 0.0; R.ami.y = 0.0; R.ami.z = 0.0; R.ami.coup = k < 1.0; R._corps = h
			for i in 14:
				R.ami.coup_t = k
				if a != "ak74": R._frappe_ami(0.0, a, Vector3(0, 0, 1))
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s%s_%d.png" % [pre, a, int(k * 100)])
			R._moteur3 = null
			h.queue_free()
	print("VUE FIN")
	get_tree().quit()
