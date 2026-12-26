extends Node
## Images du mouvement (--mvt dans le chapitre 1, --essai=vues dans le chapitre 2) : /tmp/dl/ph/mvt_*.png
func im(n: int) -> void:
	for i in n: await get_tree().process_frame
func clic(nom: String, n := 3) -> void:
	RenderingServer.render_loop_enabled = true
	await im(n); await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/dl/ph/mvt_%s.png" % nom)
	RenderingServer.render_loop_enabled = false; print("photo ", nom, " flou ", G.hud.mvt.dernier, " expo ", G.camera.get_world_3d().environment.tonemap_exposure, " torche ", G.player.torch.light_energy, " amb ", G.camera.get_world_3d().environment.ambient_light_energy)
func a_pied(pre: String) -> void:
	var I = load("res://tools/aero/essai_aero.gd").faux(); var W = G.weapons
	if OS.has_environment("ZB_UNE"):            # rendu logiciel (tools : pv.sh) : laisser le temps de fabriquer les programmes, puis deux images
		W.take_gun("m4a1"); await im(40); RenderingServer.render_loop_enabled = true
		var t1 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t1 < int(OS.get_environment("ZB_POSE")): await get_tree().process_frame
		await clic(pre + "une_repos"); RenderingServer.render_loop_enabled = true
		I.f = {"mouse_x": 90.0}; await im(6); await clic(pre + "une_tourne", 2)
		I.f = {"mouse_x": 45.0, "ads": true}; await im(30); await clic(pre + "une_vise", 2); I.f = {}; return
	for id in ["m4a1", "deagle"]:
		if G.WEAPONS.has(id): W.take_gun(id)
		await im(40); await clic(pre + id + "_repos")
		I.f = {"mouse_x": 170.0}; await im(8); await clic(pre + id + "_tourne", 2)
		I.f = {"ads": true}; await im(40); await clic(pre + id + "_vise")
		I.f = {"ads": true, "mouse_x": 45.0}; await im(8); await clic(pre + id + "_vise_tourne", 2)
		I.f = {}; await im(20)
	I.f = {"sprint_k": true, "mz": 1.0}; await im(25); await clic(pre + "court", 2); I.f = {}
func lancer() -> void:
	G.main.fixed_dt = 1.0 / 30.0; RenderingServer.render_loop_enabled = false
	G.main.start_game("normal", false); G.cheat.noz = true; G.cheat.god = true; G.main.clear_zombies(); G.cine.rapide = true
	await im(10); G.mode = "play"
	await a_pied("1_"); print("ESSAI vues : fini"); get_tree().quit()
