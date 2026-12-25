extends Node
## Essai « --gels » (avec image) : ce que la carte graphique doit préparer en pleine partie (chaque préparation = un gel chez le joueur) :
## changement d'arme, première porte, laboratoire, autres lieux, infectés, tir. Doit rester proche de zéro.
##   xvfb-run godot --path . --rendering-driver vulkan --audio-driver Dummy --resolution 320x180 -- --gels --quality=1
const P_ := [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW]
var M
var tot := 0
func _n() -> Array: return P_.map(func(k): return int(Performance.get_monitor(k)))
func _cache() -> int:
	var n := 0; var l := ["user://shader_cache"]
	while not l.is_empty():
		var d: String = l.pop_back(); n += DirAccess.get_files_at(d).size()
		for s in DirAccess.get_directories_at(d): l.append(d + "/" + s)
	return n
func pas(nom: String, n: int, f := Callable()) -> void:
	var a := _n(); var c := _cache(); var calcul := 0; var pire := 0; var qui := 0
	for i in n:
		if f.is_valid(): f.call(i)
		var t0 := Time.get_ticks_usec(); M._process(1.0 / 30.0); var t1 := Time.get_ticks_usec() - t0
		if t1 > calcul: calcul = t1; qui = i
		await RenderingServer.frame_post_draw
		await get_tree().process_frame
		pire = maxi(pire, Time.get_ticks_usec() - t0)
	var b := _n(); var d := []; var s := 0
	for i in 4: d.append(b[i] - a[i]); s += b[i] - a[i]
	tot += s
	print("GELS %-22s préparations %3d (écran %d, maillage %d, surface %d, dessin %d) · fichiers +%d · calcul pire %d ms (image %d) · image pire %d ms" % [nom, s, d[0], d[1], d[2], d[3], _cache() - c, calcul / 1000, qui, pire / 1000])
func aller(x: float, z: float, yaw := 0.0) -> void:
	var P = G.player; P.x = x; P.z = z; P.yaw = yaw; P.y = Rues.floor_y(x, z); Grid.flow_now(x, z)
func lancer() -> void:
	M = G.main; M.set_process(false)
	for i in 5: await get_tree().process_frame
	print("GELS au menu : ", _n(), " fichiers ", _cache(), " à ", Time.get_ticks_msec(), " ms")
	M.start_game("normal", false); G.cheat.god = true; G.cheat.noz = true; G.demo = true
	await pas("début de partie", 12)
	var g := 0
	while G.mode == "cine" and g < 400: g += 1; G.radio.skip(); M._process(1.0 / 10.0); if g % 40 == 0: await get_tree().process_frame
	var ch2: bool = "aero" in M.get_script().resource_path
	if not ch2: G.quest.power_now(); M._open_doors(); G.act2.done_now()
	await pas("on regarde autour", 8, func(i): G.player.yaw = i * PI / 4)
	for id in G.WEAPONS:
		if not G.weapons.models.has(id): print("GELS arme pas prête : ", id)
	var av: Array = G.player.guns
	await pas("changer d'arme (toutes)", G.WEAPONS.size() * 2, func(i): G.player.guns = [G.weapons.new_gun(G.WEAPONS.keys()[i / 2])]; G.player.cur = 0)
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
		await pas(v[0], 8, func(i):
			if i == 0:
				if ch2: var r: Dictionary = M.M.reperes[v[0]]; r.n.entrer(); aller(r.x, r.z)
				else: aller(v[1], v[2])
			G.player.yaw = i * PI / 4)
	G.cheat.noz = false
	if not ch2: aller(20.0, 60.0)
	await pas("infectés", 14, func(i): M.spawn_front(4.0 + i * 0.4, i - 7.0))
	await pas("combat", 14, func(i): M.force_fire = true; G.player.gun().mag = 12; G.player.yaw = i * 0.1)
	print("GELS FIN · %d préparations pendant la partie" % tot); get_tree().quit()
