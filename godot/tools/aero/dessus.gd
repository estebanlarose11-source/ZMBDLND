extends SceneTree
## Planche des modèles : godot --path godot -s tools/aero/voir.gd -- id,id… sortie.png [yaw]
func _init() -> void: _go.call_deferred()
func _go() -> void:
	var a := OS.get_cmdline_user_args()
	var vp := root
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.45, 0.5, 0.55)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color.WHITE; e.ambient_light_energy = 0.55; we.environment = e; vp.add_child(we)
	var s := DirectionalLight3D.new(); s.rotation = Vector3(-0.8, 0.7, 0); vp.add_child(s)
	var c := Camera3D.new(); c.fov = 40; c.far = 1000; vp.add_child(c); c.current = true
	var ims := []
	for id in a[0].split(","):
		var n: Node3D = Cat.inst(id)
		if n == null: print("ABSENT ", id); continue
		vp.add_child(n)
		var b := AABB(); var pr := true; var mats := []
		for m in n.find_children("*", "MeshInstance3D", true, false):
			var bb: AABB = m.global_transform * m.mesh.get_aabb()
			b = bb if pr else b.merge(bb); pr = false
			for i in m.mesh.get_surface_count():
				var mt: Material = m.mesh.surface_get_material(i)
				mats.append("%s/%s" % [m.name, (mt.resource_name if mt else "?")])
		print(id, " ", b.position.snappedf(0.01), " ", b.size.snappedf(0.01), " ", ", ".join(mats).left(500))
		var y := float(a[2]) if a.size() > 2 else 0.7
		var r := b.size.length() * 0.5
		var d := Vector3(0, 1, 0.001).normalized() if y > 9.0 else Vector3(sin(y), 0.1, cos(y)).normalized()
		var o := b.get_center() + d * r / tan(deg_to_rad(20)) * 1.0
		c.look_at_from_position(o, b.get_center())
		for i in 4: await process_frame
		await RenderingServer.frame_post_draw
		var im := vp.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); ims.append(im)
		n.free()
	var w: int = ims[0].get_width(); var h: int = ims[0].get_height(); var col := 5
	var out := Image.create(w * mini(col, ims.size()), h * ceili(ims.size() / float(col)), false, Image.FORMAT_RGB8)
	for i in ims.size(): out.blit_rect(ims[i], Rect2i(0, 0, w, h), Vector2i(i % col * w, i / col * h))
	out.save_png(a[1]); quit()
