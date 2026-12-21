extends Node3D
## Contrôle visuel des humains : godot --path . res://tools/portraits.tscn -- --out=dossier/ [--qui=elise,marc] [--plein] [--geste=marche]
func _ready() -> void:
	var out := "user://"; var qui := ["elise", "camille", "marc", "valcourt", "roussel", "pilote", "julien"]; var plein := false; var geste := "repos"; var hum := "neutre"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--qui="): qui = Array(a.substr(6).split(","))
		if a.begins_with("--geste="): geste = a.substr(8)
		if a.begins_with("--humeur="): hum = a.substr(9)
		if a == "--plein": plein = true
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.07, 0.08, 0.09)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.6, 0.68, 0.8); e.ambient_light_energy = 0.35
	e.tonemap_mode = Environment.TONE_MAPPER_AGX; e.ssao_enabled = true
	we.environment = e; add_child(we)
	var k := DirectionalLight3D.new(); k.rotation_degrees = Vector3(-32, 38, 0); k.light_energy = 1.9; k.light_color = Color(1, 0.93, 0.84); k.shadow_enabled = true; add_child(k)
	var r := DirectionalLight3D.new(); r.rotation_degrees = Vector3(-20, -150, 0); r.light_energy = 1.1; r.light_color = Color(0.7, 0.82, 1); add_child(r)
	var cam := Camera3D.new(); add_child(cam); cam.fov = 24 if not plein else 30
	cam.position = Vector3(0, 1.64, 1.6) if not plein else Vector3(0, 1.0, 4.4)
	cam.look_at(Vector3(0, 1.6, 0) if not plein else Vector3(0, 0.92, 0))
	get_viewport().msaa_3d = Viewport.MSAA_4X
	for q in qui:
		var h := Humain.creer(q); add_child(h); h.humeur = hum; h.jouer(geste, 0.0); h.regarde = cam.position; h.rotation.y = 0.35
		for i in 14: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out + "/p_%s.png" % q)
		h.queue_free()
	get_tree().quit()
