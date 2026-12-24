extends Node
## Photos du chapitre 2 en vraie partie (écran de jeu, arme, infectés) : liste JSON de scènes.
##   {"nom", "rep" ou "x"+"z"+"niv", "yaw", "pitch", "etape", "heure", "arme", "hud", "z":[[dist,côté,type]…], "voiture":1, "cine":"id","a":[s,s…], "cam":[ox,oy,oz,vx,vy,vz], "t":s, "attend":images}
const SORTIE := "/tmp/dl/ph/"
var m
func _im(n: int) -> void:
	for i in n: await get_tree().process_frame
## Entre deux photos, rien n'est dessiné (20 fois plus rapide sans carte graphique) ; quelques images avant chacune.
func _clic(nom: String, n := 5) -> void:
	RenderingServer.render_loop_enabled = true
	await _im(n)
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.save_png(SORTIE + nom + ".png")
	if OS.has_environment("ZB_LUM"): var ee = m.world_env.environment if "world_env" in m else G.world_env.environment; print("LUM amb %s %.3f src %d expo %.2f dedans %.2f ssao %s adj %s %.2f %.2f ciel %.2f" % [ee.ambient_light_color, ee.ambient_light_energy, ee.ambient_light_source, ee.tonemap_exposure, m.ci.dedans, ee.ssao_enabled, ee.adjustment_enabled, ee.adjustment_brightness, ee.adjustment_contrast, m.ci.h])
	RenderingServer.render_loop_enabled = false
	print("photo ", nom, " ", G.zone, " niveau ", AeroNiveau.actuel.nom, " objets ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " triangles ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
func lancer(f: String) -> void:
	m = G.main
	RenderingServer.render_loop_enabled = false
	var l: Array = JSON.parse_string(FileAccess.get_file_as_string(f))
	for e in l:
		if G.cine and G.cine.actif: G.cine._fin(); await _im(2)
		m.start_game("normal", false)
		G.cheat = {"god": true, "noz": not (e.get("z") is Array) and not e.get("vivant", false), "see": false}
		await _im(2)
		var P = G.player
		if e.has("etape"):
			for i in range(1, int(e.etape) + 1): m.histoire.va(i)
			if int(e.etape) >= 1: G.equipe.sauver("elise", Vector2(P.x + 1.5, P.z + 1.0))
			if int(e.etape) >= 9: G.equipe.boite = false
			G.radio.queue.clear(); G.radio.playing = ""; G.radio.sub_left = 0.0
		m.histoire.heure = m.histoire.heure_but; m.ciel_force()
		if e.has("heure"): m.histoire.heure = float(e.heure); m.histoire.heure_but = float(e.heure); m.ciel_force()
		var r = null
		if e.has("rep"):
			r = m.M.reperes[e.rep]
			P.x = r.x; P.z = r.z; P.yaw = r.yaw
			if e.has("av"): P.x += -sin(r.yaw) * float(e.av); P.z += -cos(r.yaw) * float(e.av)
			if e.has("cote"): P.x += cos(r.yaw) * float(e.cote); P.z -= sin(r.yaw) * float(e.cote)
			if r.n != AeroNiveau.actuel: m.changer(r.n)
		if e.has("niv"):
			for n in m.M.niveaux: if n.nom == e.niv: m.changer(n)
		if e.has("x"): P.x = e.x; P.z = e.get("pz", e.get("z", 0.0))
		if e.has("yaw"): P.yaw = float(e.yaw)
		P.pitch = float(e.get("pitch", 0.0)); P.vx = 0.0; P.vz = 0.0
		P.y = Rues.floor_y(P.x, P.z)
		Grid.flow_now(P.x, P.z)
		if e.has("arme"): G.weapons.take_gun(e.arme); await _im(24)
		P.torch_on = bool(e.get("lampe", m.histoire.heure > 19.8))
		if int(e.get("etape", 0)) >= 1: G.equipe.suivre_niveau()
		if e.has("voiture"):
			var v = m.voiturette_proche(false, 60.0)
			if v: m.monter(v); if e.has("vx"): v.x = e.vx; v.z = e.vz; v.cap = e.vyaw; v.poser(9.0)
			P.yaw = v.cap; m._asseoir()
		if e.has("vus"): for k in e.vus: m.histoire.vus[k] = true
		if e.has("vus"): m.missions.partager(); m.missions.suivie = e.get("suivie", ""); await _im(60)
		if e.has("camion"): var c = m.final.camion; m.monter(c); c.x = e.camion[0]; c.z = e.camion[1]; c.cap = e.camion[2]; c.poser(9.0); c.sirene = 9.0 if "sirene" in c else 0.0; P.yaw = c.cap + float(e.get("dyaw", 0.0)); P.pitch = float(e.get("pitch", 0.0)); m._asseoir(); m._interact()
		if e.has("golf"): m.missions.golf = true; m.missions.force = 0.6
		if e.has("equipe"): var q = G.equipe.gens.get("elise"); if q: q.x = P.x - sin(P.yaw) * float(e.equipe[0]) + cos(P.yaw) * float(e.equipe[1]); q.z = P.z - cos(P.yaw) * float(e.equipe[0]) - sin(P.yaw) * float(e.equipe[1])
		await _im(int(e.get("attend", 9)))
		for i in 4: m.lum.suivre(m.cam.global_position, 0.4)      # les lampes du lieu, tout de suite à pleine lumière
		if e.has("debug"):
			m.set_process(false); m._vus = "x"
			for nom in m.M.groupes:
				for k in m.M.groupes[nom]: m.M.groupes[nom][k].visible = not String(e.debug).contains(k)
			if e.debug == "Brume": m.ci.env.fog_enabled = false
			if e.debug == "Reflet": m.ci.env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
			if e.debug == "Torche": G.player.torch.visible = false
			if e.debug == "Lampes": m.lum.visible = false
			if e.debug == "SSAO": m.ci.env.ssao_enabled = false; m.ci.env.glow_enabled = false
			if e.debug == "Noir": G.player.torch.visible = false; m.lum.visible = false; m.ci.soleil.visible = false; m.set_process(false)
			if e.debug == "Ambiance": m.ci.env.ambient_light_energy = 6.0
			if e.debug == "Lut": m.ci.env.adjustment_enabled = false
			if e.debug == "Soleil": m.ci.soleil.visible = false
			if e.debug == "Ombres":
				for lu in m.find_children("*", "Light3D", true, false): lu.shadow_enabled = false
			await _im(3)
		if e.get("z") is Array:
			for k in e.z: m.spawn_front(float(k[0]), float(k[1]), "walk", 0.8, String(k[2]) if k.size() > 2 else "")
			await _im(int(e.get("zt", 24)))
		if e.has("tir"): G.inp.fire = true; G.inp.fire_p = true
		if e.has("cine"):
			if not G.cine.actif: G.hud.visible = true; G.cine.jouer(e.cine)      # parfois l'histoire l'a déjà lancée
			var t := 0.0; var k := 0
			while k < e.a.size() and G.mode == "cine":
				await get_tree().process_frame; t += m.fixed_dt
				if t >= float(e.a[k]): await _clic("%s_%d" % [e.nom, k]); k += 1
			if G.mode == "cine": G.cine._fin()
			await _im(3); continue
		if e.has("envol"):                                       # le décollage : [secondes…]
			m.set_process(false); m.envol.commencer()
			for i in e.envol.size():
				m.envol.t = float(e.envol[i]); m.envol._l = 2
				for j in 10: m.envol.outro(0.0); m._ambiance(0.1, m.cam.global_position); await get_tree().process_frame
				m.envol.titre.text = ""
				await _clic("%s_%d" % [e.nom, i])
			m.set_process(true); continue
		if e.has("cam"):
			var c: Array = e.cam
			m.set_process(false)
			G.hud.visible = false; G.weapons.vm_root.visible = false
			var o := Vector3(c[0], c[1], c[2])
			if e.has("voiture") and m.voit:                       # vue de l'extérieur : les coordonnées partent de la voiturette
				var T: Transform3D = m.voit.global_transform; o = T * o; var w := T * Vector3(c[3], c[4], c[5]); c = [0, 0, 0, w.x, w.y, w.z]
				var ju := Humain.creer("julien"); m.add_child(ju); var he: Node3D = G.equipe.gens.elise.h      # Julien au volant (en jeu on ne se voit pas)
				ju.global_transform = m.voit.siege(0) * G.equipe.gens.elise.global_transform.affine_inverse() * he.global_transform; ju.jouer("assis", 0.0)
			m.cam.global_transform = Transform3D(Basis.looking_at(Vector3(c[3], c[4], c[5]) - o, Vector3.UP), o); m.cam.fov = float(e.get("fov", 60.0))
			for i in 14: m._ambiance(0.1, o); await get_tree().process_frame
			await _clic(e.nom); m.set_process(true); G.hud.visible = true; continue
		G.hud.visible = bool(e.get("hud", true))
		G.hud.zone_t = 60.0; G.hud.msg_t = 60.0; G.time = maxf(G.time, 20.0); await _im(2)
		if e.has("journal"): m.open_sac(); G.hud.sac_scr.set_tab("quetes"); await _im(4)
		await _clic(e.nom); G.hud.visible = true
		if e.has("journal"): m.close_sac()
	print("PHOTOS FINIES"); get_tree().quit()
