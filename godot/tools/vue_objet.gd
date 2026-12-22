extends Node3D
## Voir un modèle sous 3 angles : vue_objet.tscn -- --sortie=<préfixe> --objets=melee/tronco,club/bar
func _ready() -> void:
	var pre := "/tmp/"; var l := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sortie="): pre = a.substr(9)
		if a.begins_with("--objets="): l = a.substr(9).split(",")
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.2, 0.22, 0.24)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.7, 0.75, 0.8); e.ambient_light_energy = 0.8
	we.environment = e; add_child(we)
	var c := Camera3D.new(); c.fov = 30.0; add_child(c); c.current = true
	var li := DirectionalLight3D.new(); li.rotation = Vector3(-0.8, 0.6, 0); li.light_energy = 1.6; c.add_child(li)
	G.melee = load("res://scripts/melee.gd").new()
	for a in l:
		var o: Node3D = G.melee.modele(a.get_slice("/", 1)) if a.begins_with("melee/") else load("res://assets/%s.glb" % a).instantiate()
		add_child(o)
		var bb := AABB(); var un := false
		for g in o.find_children("*", "MeshInstance3D", true, false):
			var b: AABB = g.global_transform * g.get_aabb(); bb = bb.merge(b) if un else b; un = true
		print(a, " ", bb)
		var n := 0
		for d in [Vector3(1, 0.25, 0.3), Vector3(0.1, 0.3, 1), Vector3(-0.7, 0.5, -0.7)]:
			c.position = bb.get_center() + d.normalized() * bb.size.length() * 1.75
			c.look_at(bb.get_center())
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s%s%d.png" % [pre, a.get_file(), n]); n += 1
		o.free()
	print("VUE FIN"); get_tree().quit()
