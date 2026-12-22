extends Node
## Essai « --fluide » (sans écran) : on marche, sprinte, tire et frappe dans la ville avec des infectés autour ; dit le temps de
## calcul de chaque image (moyenne, 99 %, pire). Avec ZB_CHRONO=1 et tools/chrono.py : les pires morceaux.
var M
var T: Array = []
var C = load("res://scripts/chrono.gd") if ResourceLoader.exists("res://scripts/chrono.gd") else {"d": {}}
func _phase(nom: String, n: int, f: Callable) -> void:
	T.clear(); var pire := {}
	C.d.clear()
	for i in n:
		f.call(i)
		var t0 := Time.get_ticks_usec()
		M._process(1.0 / 60.0)
		var t := Time.get_ticks_usec() - t0; T.append(t)
		await get_tree().process_frame
	var s := T.duplicate(); s.sort(); var m := 0
	for v in s: m += v
	print("FLUIDE %-14s moyenne %5.1f ms · 99%% %5.1f · pire %5.1f (image %d) · %d infectés" % [nom, m / 1000.0 / n, s[int(n * 0.99) - 1] / 1000.0, s[-1] / 1000.0, T.find(s[-1]), G.zombies.size()])
	var l := []
	for k in C.d: l.append([C.d[k][0], C.d[k][1], k])
	l.sort_custom(func(a, b): return a[1] > b[1])
	for r in l.slice(0, 9): print("    pire %6.1f  moy %6.2f  %s" % [r[1] / 1000.0, r[0] / 1000.0 / n, r[2]])
## Les deux boutons du côté de la souris, pris comme touches dans les options.
func _clic(b: int, on: bool) -> void:
	var e := InputEventMouseButton.new(); e.button_index = b as MouseButton; e.pressed = on
	e.button_mask = (1 << (b - 1)) as MouseButtonMask if on else 0 as MouseButtonMask
	Input.parse_input_event(e); Input.flush_buffered_events()
func _souris() -> void:
	var av: Dictionary = G.settings.keys.duplicate()
	for r in [["couteau", 8], ["courir", 9]]:
		M.hud._key_ask(r[0]); _clic(1, true); _clic(1, false); _clic(r[1], true); _clic(r[1], false)
		print("FLUIDE souris %s → %s : %s" % [r[0], G.key_name(r[0]), "ok" if G.key_of(r[0]) == G.SOURIS + r[1] else "RATÉ"])
	G.inp.poll(); G.inp.poll()
	_clic(8, true); _clic(8, false); G.inp.poll()
	print("FLUIDE souris clic court = couteau : ", "ok" if G.inp.knife_p else "RATÉ"); G.inp.poll()
	print("FLUIDE souris un seul coup : ", "ok" if not G.inp.knife_p else "RATÉ")
	_clic(9, true); G.inp.poll(); G.inp.poll()
	print("FLUIDE souris tenu = courir : ", "ok" if G.inp.sprint_k else "RATÉ")
	_clic(9, false); G.inp.poll(); print("FLUIDE souris lâché : ", "ok" if not G.inp.sprint_k else "RATÉ")
	G.settings.keys = av; G.save_settings()
	await get_tree().process_frame

## Jeu exporté : ce que coûte à chaque image l'arrivée des grandes textures, en se déplaçant.
func _flux() -> void:
	if G.flux == null: G.flux = Flux.new(); M.add_child(G.flux)
	G.flux.set_process(false)
	var P = G.player
	for ici in [[9.5, 12.0], [20.0, 60.0], [68.0, 75.0]]:
		P.x = ici[0]; P.z = ici[1]; var t: Array = []; var fin := Time.get_ticks_msec() + 9000; var e0: int = G.flux.envois
		while Time.get_ticks_msec() < fin:
			var a := Time.get_ticks_usec(); G.flux._process(1.0 / 60.0); t.append(Time.get_ticks_usec() - a)
			await get_tree().process_frame
		t.sort()
		print("FLUIDE textures : %d images · médiane %.2f ms · 99%% %.1f · pire %.1f · %d envois · %s" % [t.size(), t[t.size() / 2] / 1000.0, t[int(t.size() * 0.99) - 1] / 1000.0, t[-1] / 1000.0, G.flux.envois - e0, G.flux.bilan()])
	print("FLUIDE FIN")

## Passer d'un lieu à l'autre, deux fois : l'image la plus lente juste après l'arrivée (calcul, puis image entière).
func _zones() -> void:
	G.cheat.noz = true; G.demo = true; G.act2.city_seen = true
	var P = G.player
	for i in 30: M._process(1.0 / 20.0)
	for tour in 2:
		var l := []; var tot := 0.0
		for v in [["sas", 9.5, 12.0], ["galeries", 20.0, -14.0], ["labo", 48.0, -20.0], ["couloirs", 30.0, -62.0], ["metro", -46.0, -58.0], ["egouts", -42.0, -36.0], ["ville", 20.0, 60.0], ["hopital", 68.0, 75.0], ["bowling", 150.0, 50.0], ["ouest", -120.0, 80.0], ["camp", 12.0, 140.0], ["sas", 9.5, 12.0]]:
			P.x = v[1]; P.z = v[2]; P.y = Rues.floor_y(P.x, P.z); Grid.flow_now(P.x, P.z)
			var pc := 0; var pi := 0; var med := []
			for i in 5:
				var t0 := Time.get_ticks_usec()
				M._process(1.0 / 60.0)
				pc = maxi(pc, Time.get_ticks_usec() - t0)
				await RenderingServer.frame_post_draw
				await get_tree().process_frame
				var t := Time.get_ticks_usec() - t0
				med.append(t); pi = maxi(pi, t)
			if DisplayServer.get_name() != "headless": print("  ", v[0], " ", med.map(func(e): return e / 1000))
			med.sort(); tot += (pi - med[2]) / 1000.0
			l.append("%s %d (calcul %d, normal %d)" % [v[0], pi / 1000, pc / 1000, med[2] / 1000])
		print("FLUIDE zones, passage %d : %s · en trop %d ms" % [tour + 1, " · ".join(l), tot])
	print("FLUIDE FIN")

func lancer() -> void:
	M = G.main; M.set_process(false)
	M.start_game("normal", false)
	G.quest.power_now(); M._open_doors(); G.act2.done_now(); G.cheat.god = true
	if "--zones" in OS.get_cmdline_user_args(): await _zones(); get_tree().quit(); return
	while Zombie.prepare_un(): pass
	while not G.weapons._warm_q.is_empty(): G.weapons._process(0.0)
	var P = G.player; P.x = 20.0; P.z = 60.0; P.yaw = 0.0
	for i in 400:
		if G.mode == "cine" and i % 20 == 5: G.radio.skip()
		M._process(1.0 / 20.0); if i % 20 == 0: await get_tree().process_frame
	P.x = 20.0; P.z = 60.0; print("mode ", G.mode)
	if "--flux" in OS.get_cmdline_user_args(): await _flux(); get_tree().quit(); return
	if "--zones" in OS.get_cmdline_user_args(): await _zones(); get_tree().quit(); return
	await _souris()
	if "--souris" in OS.get_cmdline_user_args(): get_tree().quit(); return
	await _phase("calme", 240, func(_i): pass)
	M.force_sprint = true
	await _phase("sprint", 500, func(i): P.yaw = PI * float(int(i / 125) % 2) + 0.1)
	M.force_sprint = false; M.force_fire = true
	await _phase("tir", 300, func(_i): P.gun().mag = 12)
	M.force_fire = false
	await _phase("coup de feu", 200, func(i): M.force_fire = i % 40 < 2; P.gun().mag = 12)
	M.force_fire = false
	await _phase("couteau", 240, func(i): if i % 60 == 5: G.weapons.knife_start())
	for i in 14: M.spawn_front(5.0 + i * 0.4, i - 7.0)
	M.force_fire = true
	await _phase("combat", 400, func(i): P.gun().mag = 12; P.yaw = i * 0.02)
	print("FLUIDE FIN"); get_tree().quit()
