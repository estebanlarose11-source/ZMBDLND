extends SceneTree
## Planche des gestes : godot --path godot -s tools/aero/voir_vivants.gd -- sortie.png   (Rex dans tous ses gestes, puis Lina à côté d'Élise)
func _init() -> void: _go.call_deferred()
func _go() -> void:
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.45, 0.5, 0.55)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color.WHITE; e.ambient_light_energy = 0.5; we.environment = e; root.add_child(we)
	var s := DirectionalLight3D.new(); s.rotation = Vector3(-0.8, 0.7, 0); root.add_child(s)
	var c := Camera3D.new(); c.fov = 40; root.add_child(c); c.current = true
	var ims := []
	var d: Node3D = load("res://assets/betes/chien.glb").instantiate(); root.add_child(d)
	var ap: AnimationPlayer = d.find_children("*", "AnimationPlayer", true, false)[0]
	print("GESTES ", ap.get_animation_list())
	for q in [["repos", 0.5], ["marche", 0.7], ["trot", 0.3], ["course", 0.25], ["aboie", 0.6], ["flaire", 1.3], ["dort", 2.0], ["content", 0.0]]:
		if not ap.has_animation(q[0]): print("PAS ", q[0]); continue
		ap.play(q[0]); ap.seek(q[1], true); ap.pause()
		c.look_at_from_position(Vector3(2.0, 0.9, 1.5), Vector3(0, 0.4, 0))       # +z vers la droite de l'image
		ims.append(await _im())
	d.free()
	for q in ["repos", "marche", "assis"]:
		var l := []
		for k in 2:
			var h = load("res://scripts/humain.gd").creer(["elise", "lina"][k]); root.add_child(h); h.position.x = k * 0.8 - 0.4; h.jouer(q, 0.0); h.ap.seek(0.4, true); l.append(h)
		c.look_at_from_position(Vector3(0.4, 1.1, 2.9), Vector3(0, 0.85, 0)); ims.append(await _im())
		if q == "repos": c.look_at_from_position(Vector3(0.45, 1.05, 1.2), Vector3(0.4, 0.95, 0)); ims.append(await _im())
		for h in l: h.free()
	var w: int = ims[0].get_width(); var hh: int = ims[0].get_height()
	var out := Image.create(w * 4, hh * ceili(ims.size() / 4.0), false, Image.FORMAT_RGB8)
	for i in ims.size(): out.blit_rect(ims[i], Rect2i(0, 0, w, hh), Vector2i(i % 4 * w, i / 4 * hh))
	out.save_png(OS.get_cmdline_user_args()[0]); quit()
func _im() -> Image:
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); return im
