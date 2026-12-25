extends Node
## Essai « --gels » (avec image) : ce que la carte graphique doit préparer en pleine partie (chaque préparation = un gel chez le joueur) :
## changement d'arme, première porte, laboratoire, autres lieux, infectés, tir. Doit rester proche de zéro.
##   xvfb-run godot --path . --rendering-driver vulkan --audio-driver Dummy --resolution 320x180 -- --gels --quality=1
const P_ := [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]
var M
var tot := 0
func _n() -> Array: return P_.map(func(k): return int(Performance.get_monitor(k)))
## OpenGL (« PC léger ») : un fichier par programme, réécrit à chaque nouvelle version (nouveau mélange de lampes).
func _cache() -> Dictionary:
	var n := {}; var l := ["user://shader_cache"]
	while not l.is_empty():
		var d: String = l.pop_back()
		for f in DirAccess.get_files_at(d):
			var h := FileAccess.open(d + "/" + f, FileAccess.READ)
			if h: n[d + "/" + f] = h.get_length()
		for s in DirAccess.get_directories_at(d): l.append(d + "/" + s)
	return n
func _neufs(a: Dictionary, b: Dictionary) -> Array:
	var r := [0, 0]
	for k in b: if not a.has(k): r[0] += 1
	for k in b: if a.has(k) and a[k] != b[k]: r[1] += 1
	return r
func pas(nom: String, n: int, f := Callable()) -> void:
	var a := _n(); var c := _cache(); var calcul := 0; var pire := 0; var qui := 0
	for i in n:
		if f.is_valid(): f.call(i)
		var t0 := Time.get_ticks_usec(); M._process(1.0 / 30.0); var t1 := Time.get_ticks_usec() - t0
		if t1 > calcul: calcul = t1; qui = i
		if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw
		await get_tree().process_frame
		pire = maxi(pire, Time.get_ticks_usec() - t0)
		if OS.has_environment("ZB_ATTENTE"): _postes()
	var b := _n(); var d := []; var s := 0
	for i in 5: d.append(b[i] - a[i]); s += b[i] - a[i]
	var nf := _neufs(c, _cache()); tot += s + nf[0] + nf[1]
	if OS.has_environment("ZB_ATTENTE"): print("DG soleil ", G.act2.sun.visible, G.act2.sun.shadow_enabled, " o ", G.act2._o_applied, " fog ", G.main.env.fog_mode, " ", G.main.env.background_mode, " far ", G.camera.far, " pos ", G.player.x, " ", G.player.z, " zone ", Grid.zone_at(G.player.x, G.player.z), " obj ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME))
	print("GELS %-22s préparations %3d (écran %d, maillage %d, surface %d, dessin %d, REFAITES %d) · programmes +%d, versions +%d · calcul pire %d ms (image %d) · image pire %d ms" % [nom, s, d[0], d[1], d[2], d[3], d[4], nf[0], nf[1], calcul / 1000, qui, pire / 1000])
	if s + nf[0] + nf[1] == 0: return
	_dire_neuves()
func _dire_neuves() -> void:
	Ch._liste(M)
	for k in Ch.cles_vues: if not connues.has(k):
		connues[k] = true; var g: Node = Ch.cles_vues[k]; print("GELS      nouvelle : ", M.get_path_to(g) if is_instance_valid(g) else "?", " ", k)
const Ch = preload("res://scripts/chauffe.gd")
var connues := {}
func aller(x: float, z: float, yaw := 0.0) -> void:
	var P = G.player; P.x = x; P.z = z; P.yaw = yaw; P.y = Rues.floor_y(x, z); Grid.flow_now(x, z)
func lancer() -> void:
	M = G.main; M.set_process(false)
	for i in 5: await get_tree().process_frame
	print("GELS au menu : ", _n(), " programmes ", _cache().size(), " à ", Time.get_ticks_msec(), " ms")
	Ch._liste(M); connues = Ch.faites.duplicate(); _dire_neuves()
	M.start_game("normal", false); G.cheat.god = true; G.cheat.noz = true; G.demo = true
	await pas("début de partie", 12)
	var g := 0
	while G.mode == "cine" and g < 400: g += 1; G.radio.skip(); M._process(1.0 / 10.0); if g % 40 == 0: await get_tree().process_frame
	var ch2: bool = "aero" in M.get_script().resource_path
	if not ch2:
		for d in G.D.DOORS:
			if d.open or d.get("secret", false): continue
			await pas("porte %s" % [d.get("id", d.get("zones"))], 3, func(i): if i == 1: aller(d.mesh.center.x, d.mesh.center.y + 1.5); G.shop.open_door(d))
		var tm := Time.get_ticks_usec(); G.hud.refresh_map(); print("GELS   carte seule %d ms" % ((Time.get_ticks_usec() - tm) / 1000))
		G.quest.power_now(); M._open_doors(); G.act2.done_now()
	await pas("lampe allumée", 4, func(i): G.player.torch.visible = true)
	await pas("lampe éteinte", 4, func(i): G.player.torch.visible = false)
	G.player.torch.visible = true
	await pas("on regarde autour", 4, func(i): G.player.yaw = i * PI / 2)
	for id in G.WEAPONS:
		if not G.weapons.models.has(id): print("GELS arme pas prête : ", id)
	var av: Array = G.player.guns
	if OS.has_environment("ZB_ATTENTE"): for i in 20: await pas("attente %d" % i, 2)
	for id in G.WEAPONS: await pas("arme " + id, 2, func(_i): G.player.guns = [G.weapons.new_gun(id)]; G.player.cur = 0)
	G.player.guns = av
	await pas("tir", 8, func(i): M.force_fire = i < 6)
	M.force_fire = false
	await pas("couteau", 8, func(i): if i == 1: G.weapons.knife_start())
	var l: Array = [["sas", 9.5, 12.0], ["galeries", 20.0, -14.0], ["labo", 48.0, -20.0], ["labo 2", 48.0, -48.0], ["couloirs", 30.0, -62.0], ["metro", -46.0, -58.0], ["égouts", -42.0, -36.0], ["ville", 20.0, 60.0],
		["hôpital", 68.0, 75.0], ["bourg", 150.0, 50.0], ["ouest", -120.0, 80.0]]
	if ch2:
		l = []
		for r in ["fret1", "voiturettes", "atelier", "satellite", "jardin", "pharmacie2", "chef", "terrasse", "surete1", "labo", "radio_tour", "pompiers", "carburant", "hangar3"]:
			if M.M.reperes.has(r): l.append([r, 0.0, 0.0])
	for v in l:
		await pas(v[0], 4, func(i):
			if i == 0:
				if ch2: var r: Dictionary = M.M.reperes[v[0]]; r.n.entrer(); aller(r.x, r.z)
				else: aller(v[1], v[2])
			G.player.yaw = i * PI / 2)
	G.cheat.noz = false
	if not ch2: aller(20.0, 60.0)
	await pas("infectés", 14, func(i): M.spawn_front(4.0 + i * 0.4, i - 7.0))
	await pas("combat", 14, func(i): M.force_fire = true; G.player.gun().mag = 12; G.player.yaw = i * 0.1)
	print("GELS FIN · %d préparations pendant la partie" % tot); get_tree().quit()

## Ce que la carte graphique a fait de plus long dans la dernière image (ZB_ATTENTE=1).
func _postes() -> void:
	var rd := RenderingServer.get_rendering_device(); if rd == null: return
	var n := rd.get_captured_timestamps_count(); var t := ""
	for i in n: t += "%s g%.1f c%.1f · " % [rd.get_captured_timestamp_name(i), rd.get_captured_timestamp_gpu_time(i) / 1000000.0 - rd.get_captured_timestamp_gpu_time(0) / 1000000.0, (rd.get_captured_timestamp_cpu_time(i) - rd.get_captured_timestamp_cpu_time(0)) / 1000.0]
	print("DG postes ", n, " ", t)
