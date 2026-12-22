extends Node3D
## Contrôle visuel d'un GLB sans l'importer : godot --path . res://tools/vitrine.tscn -- --out=dossier/ --glb=chemin --vues=repos:0:visage,marche:0.5,attaque:0.6
func _ready() -> void:
	var o := {}
	for a in OS.get_cmdline_user_args():
		if a.contains("="): o[a.get_slice("=", 0).trim_prefix("--")] = a.substr(a.find("=") + 1)
	var env := WorldEnvironment.new(); var e := Environment.new(); env.environment = e; add_child(env)
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.2, 0.21, 0.22)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.6, 0.66, 0.72); e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var l := DirectionalLight3D.new(); l.rotation = Vector3(-0.75, 0.6, 0); l.light_energy = 1.7; l.shadow_enabled = true; add_child(l)
	var l2 := OmniLight3D.new(); l2.position = Vector3(-1.6, 1.9, 1.2); l2.light_color = Color(0.6, 0.75, 1.0); l2.light_energy = 0.8; add_child(l2)
	var sol := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(8, 8); sol.mesh = pm; add_child(sol)
	var cam := Camera3D.new(); add_child(cam); cam.make_current()
	var n := 0
	for f in String(o.glb).split(","):
		var d := GLTFDocument.new(); var st := GLTFState.new()
		if d.append_from_file(f, st) != OK: print("ILLISIBLE ", f); continue
		var r: Node3D = d.generate_scene(st); add_child(r)
		var sk: Skeleton3D = r.find_children("*", "Skeleton3D", true, false)[0]
		var ap: AnimationPlayer = r.find_children("*", "AnimationPlayer", true, false)[0]
		print(f.get_file(), " ", ap.get_animation_list(), " os ", sk.get_bone_count())
		for v in String(o.vues).split(","):
			var p := v.split(":"); ap.play(p[0]); ap.seek(float(p[1]), true); ap.pause()
			for i in 3: await get_tree().process_frame
			var h := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Head")).origin
			var b := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Hips")).origin
			if p.size() > 2: cam.fov = 26; cam.look_at_from_position(h + Vector3(0.35, 0.08, 1.15), h + Vector3(0, 0.05, 0.05))
			else: cam.fov = 38; cam.look_at_from_position(Vector3(b.x + 1.3, 1.35, b.z + 2.9), Vector3(b.x, 0.85, b.z))
			for i in 4: await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/v_%02d.png" % [o.out, n]); n += 1
		r.queue_free()
	get_tree().quit()
