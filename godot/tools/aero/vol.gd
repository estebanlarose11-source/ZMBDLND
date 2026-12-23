extends Node3D
## Essai du monde seul (sans le jeu) : ZB_VUES="nom:x,y,z>tx,ty,tz@heure;…" → /tmp/dl/ph/<nom>.png
var M: AeroMonde
func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	G.main = self
	var we := WorldEnvironment.new(); var e := Environment.new(); we.environment = e; add_child(we)
	e.tonemap_mode = Environment.TONE_MAPPER_ACES; e.tonemap_white = 6.0; e.glow_enabled = true; e.glow_intensity = 0.5
	var c := Camera3D.new(); c.far = 3200; c.near = 0.05; c.fov = 72; add_child(c); c.current = true
	M = AeroMonde.new(); add_child(M); M.seuls = OS.get_environment("ZB_LIEUX").split(",", false)
	await M.construire(func(s): print("  ", s, " ", Time.get_ticks_msec() - t0); await get_tree().process_frame)
	var ci := AeroCiel.new(e); add_child(ci)
	var lum := AeroLumieres.new(M); add_child(lum)
	print("prêt ", Time.get_ticks_msec() - t0, " ms, mémoire ", OS.get_static_memory_usage() / 1048576)
	for v in OS.get_environment("ZB_VUES").split(";", false):
		var nm := v.get_slice(":", 0); var r := v.get_slice(":", 1)
		ci.regler(float(r.get_slice("@", 1)) if r.contains("@") else 18.0)
		var p := r.get_slice("@", 0).split(">"); var a := p[0].split_floats(","); var b := p[1].split_floats(",")
		ci.dedans = 1.0 if p.size() > 2 else 0.0; ci.ambiance()
		lum.gain = 1.0 + ci.nuit() * 0.9
		c.look_at_from_position(Vector3(a[0], a[1], a[2]), Vector3(b[0], b[1], b[2]))
		for i in 3: lum.suivre(c.global_position, 9.0); await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/dl/ph/%s.png" % nm)
		print("vue ", nm, " ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " tri ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " appels")
	print("FINI"); get_tree().quit()
