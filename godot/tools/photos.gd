extends Node
## Photos du jeu : `-- --photos=<préfixe> "--vues=nom:x,z,cap°,site°[,morts[,geste]];…"` ; « cine/<scène>:t1,t2 » filme une cinématique ;
## « corps:… » cap 0 = nord (−z), 90 = ouest. geste : vise, tir, fouille, torche. --q=0..3 règle la qualité.
var M
var pre := ""
func lancer() -> void:
	M = G.main
	var vues := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--photos="): pre = a.substr(9)
		if a.begins_with("--vues="): vues = a.substr(7)
	M.start_game("normal", false)
	G.quest.power_now(); M._open_doors(); G.act2.done_now()
	G.cheat.god = true; G.cheat.noz = true
	for v in vues.split(";", false):
		var nom := v.get_slice(":", 0)
		var p := v.get_slice(":", 1).split(",")
		M.clear_zombies()
		if nom == "env":                         # change un réglage de l'environnement pour comparer : env:glow_enabled,0
			M.env.set(p[0], float(p[1])); print("env ", p[0], " = ", M.env.get(p[0]))
			continue
		if nom == "led":                         # force des réglettes du complexe : led:2.0
			G.level.led_k = float(p[0]); G.level._apply_lamps(true)
			continue
		if nom.begins_with("ecran/"):           # écran d'interface : ecran/title, ecran/options, ecran/credits, ecran/pause…
			var e := nom.substr(6)
			if e in ["title", "options", "credits"]: M.to_title()
			G.hud.show_screen("pause" if e == "options" else e)
			for i in 20: M._process(1.0 / 30.0)
			await _photo("ecran_" + e)
			G.hud.show_screen("")
			continue
		if nom.begins_with("cine/"):
			await _cine(nom.substr(5), p)
			continue
		G.mode = "play"
		G.cine.reset()
		var P = G.player
		P.x = float(p[0]); P.z = float(p[1]); P.yaw = deg_to_rad(float(p[2])); P.pitch = deg_to_rad(float(p[3]))
		P.vx = 0.0; P.vz = 0.0
		Grid.flow_now(P.x, P.z)
		G.act2.outside = 1.0 if Grid.zone_at(P.x, P.z) == "ville" else 0.0
		var n := int(p[4]) if p.size() > 4 else 0
		for k in n: M.spawn_front(2.6 + k * 1.7, (k % 3 - 1) * 1.1, "walk", 0.5)
		var g: String = p[5] if p.size() > 5 else ""
		for i in 26:
			M._process(1.0 / 30.0)
			P.yaw = deg_to_rad(float(p[2])); P.pitch = deg_to_rad(float(p[3]))
			if g == "vise" or g == "tir": G.inp.ads = true
			if g == "tir" and i > 20: G.inp.fire = true; G.inp.fire_p = i % 3 == 0
			G.mains.force = g if g in ["fouille", "planche", "soin"] else ""
			if g == "torche": P.torch_on = true
		await _photo(nom)
		G.inp.ads = false; G.inp.fire = false; G.mains.force = ""
	print("PHOTOS FIN")
	get_tree().quit()

func _photo(nom: String) -> void:
	for i in 8: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.save_png(pre + nom + ".png")
	print("photo ", nom, " · vidéo %d Mo · %d appels · %d ktri" % [Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0])

func _cine(nom: String, ts: PackedStringArray) -> void:
	G.mode = "play"
	G.cine.jouer(nom, func(): pass)
	var t := 0.0
	for s in ts:
		while t < float(s): M._process(1.0 / 30.0); t += 1.0 / 30.0
		await _photo("cine_%s_%s" % [nom, s])
	G.cine.reset()
