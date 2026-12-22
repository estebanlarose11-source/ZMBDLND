extends Node3D
## Voir les armes de corps à corps en main : vue_melee.tscn -- --sortie=<préfixe> [--armes=batte,golf] [--t=0,0.3,0.46]
func _ready() -> void:
	var pre := "/tmp/melee_"; var l := []; var T := [-1.0, 0.3, 0.46, 0.6]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sortie="): pre = a.substr(9)
		if a.begins_with("--armes="): l = a.substr(8).split(",")
		if a.begins_with("--t="): T = Array(a.substr(4).split(",")).map(func(x): return float(x))
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.2, 0.22, 0.24)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.7, 0.75, 0.8); e.ambient_light_energy = 0.5
	we.environment = e; add_child(we)
	var c := Camera3D.new(); c.fov = 62.0; c.near = 0.03; add_child(c); c.current = true
	var li := DirectionalLight3D.new(); li.rotation = Vector3(-0.9, 0.6, 0); li.light_energy = 1.6; add_child(li)
	G.mode = "play"
	var M = load("res://scripts/melee.gd").new(); G.melee = M
	M.P = {"vx": 0.0, "vz": 0.0, "bob": 0.0, "sprinting": false, "winded": false}
	add_child(M)
	var m = load("res://scripts/mains.gd").new(); c.add_child(m); m.force = "melee"; m.k = 1.0; m.geste = "melee"
	if l.is_empty(): l = M.ORDRE
	for a in l:
		M.arme = a; M.moteur = 2; M.sang = 0.6
		for n in T.size():
			M.coup = null
			if T[n] >= 0.0: M.coup = {"arme": a, "style": M.ARMES[a].styles[0], "t": T[n], "dur": 1.0}
			if a == "tronco": M.coup = null; M.regime = 0.0 if n == 0 else 1.0; M._mord = float(n > 1)
			m.tick(1.0 / 30.0)
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s%s%d.png" % [pre, a, n])
	print("VUE FIN")
	get_tree().quit()
