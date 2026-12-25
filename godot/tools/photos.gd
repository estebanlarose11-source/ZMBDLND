extends Node
## Photos du jeu : `-- --photos=<préfixe> "--vues=nom:x,z,cap°,site°[,morts[,geste]];…"` ; « cine/<scène>:t1,t2 » filme une cinématique ;
## « corps:… » cap 0 = nord (−z), 90 = ouest. geste : vise, tir, fouille, torche. --q=0..3 règle la qualité.
var M
var pre := ""
var vite := false
func lancer() -> void:
	M = G.main
	var vues := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--photos="): pre = a.substr(9)
		if a.begins_with("--vues="): vues = a.substr(7)
	M.start_game("normal", false)
	G.quest.power_now(); M._open_doors(); G.act2.done_now()
	G.cheat.god = true; G.cheat.noz = true; G.act2.city_seen = true
	if G.flux == null and not Flux.index.is_empty():          # jeu exporté : les grandes textures arrivent pendant qu'on joue
		G.flux = Flux.new(); G.main.add_child(G.flux)
	vite = "--vite" in OS.get_cmdline_user_args()            # sans ombres et peu d'images avant la photo : bien plus rapide sans carte graphique
	for v in vues.split(";", false):
		var nom := v.get_slice(":", 0)
		var p := v.get_slice(":", 1).split(",")
		M.clear_zombies()
		if nom == "env":                         # change un réglage de l'environnement pour comparer : env:glow_enabled,0
			M.env.set(p[0], float(p[1])); print("env ", p[0], " = ", M.env.get(p[0]))
			continue
		if nom == "lots":                        # lots:<groupe de Acte2> : triangles de chaque enfant (détail des simplifications)
			var L2 := []
			for n in G.act2.get_node(str(p[0])).find_children("*", "GeometryInstance3D", true, false):
				var me: Mesh = n.mesh if n is MeshInstance3D else (n.multimesh.mesh if n is MultiMeshInstance3D and n.multimesh else null)
				if not me is ArrayMesh: continue
				var c: int = n.multimesh.instance_count if n is MultiMeshInstance3D else 1
				var t := 0; var lo := []
				for su in me.get_surface_count():
					t += me.surface_get_array_index_len(su) / 3
					lo.append(RenderingServer.mesh_get_surface(me.get_rid(), su).get("lods", []).size())
				L2.append([t * c, t, c, lo, n.lod_bias, n.visibility_range_end, n.cast_shadow, str(me.surface_get_material(0).resource_name if me.surface_get_material(0) else ""), me.resource_path.get_file(), str(n.get_path()).right(40)])
			L2.sort_custom(func(a, b): return a[0] > b[0])
			for r in L2.slice(0, 14): print("LOT ", r)
			continue
		if nom == "compte":                      # objets affichés par matière et nom, pour un groupe : compte:Batiments
			var par := {}
			for n in get_tree().root.find_child(str(p[0]), true, false).find_children("*", "GeometryInstance3D", true, false):
				if not n.is_visible_in_tree(): continue
				var m2: Material = n.material_override
				var cle := "%s/%s · %s" % [str(n.get_parent().name).rstrip("0123456789"), str(n.name).trim_prefix("@").get_slice("@", 0).rstrip("0123456789"), (m2.resource_path.get_file() if m2.resource_path else (m2.shader.resource_path.get_file() if m2 is ShaderMaterial else str(m2.get_instance_id()))) if m2 else "-"]
				par[cle] = par.get(cle, 0) + 1
			var ks := par.keys(); ks.sort_custom(func(a, b): return par[a] > par[b])
			for k in ks.slice(0, 25): print("COMPTE ", par[k], " ", k)
			continue
		if nom == "mesure":
			await _mesure()
			continue
		if nom == "poids":                       # d'où viennent les triangles : on cache chaque groupe tour à tour
			await _poids()
			continue
		if nom == "led":                         # force des réglettes du complexe : led:2.0
			G.level.led_k = float(p[0]); G.level._apply_lamps(true)
			continue
		if nom.begins_with("ecran/"):           # écran d'interface : ecran/title, ecran/options, ecran/credits, ecran/pause…
			var e := nom.substr(6)
			if e in ["title", "options", "credits", "duo"]: M.to_title()
			G.hud.show_screen("pause" if e == "options" else e)
			for i in 20: M._process(1.0 / 30.0)
			await _photo("ecran_" + e)
			G.hud.show_screen("")
			continue
		if nom.begins_with("borne"):             # borne3:3 : devant l'interphone n° 3 ; caisse-<id> : devant un point de fouille
			var bo: Dictionary = G.inter.bornes[int(p[0])]
			var fw := Vector2(sin(bo.yaw), cos(bo.yaw)) * 1.1
			p = PackedStringArray([str(bo.p.x + fw.x), str(bo.p.z + fw.y), str(rad_to_deg(bo.yaw)), "-8"])
		if nom == "helipose":                    # l'hélicoptère de l'évacuation, posé
			G.extraction.begin()
			for i in 4000:
				if G.extraction.st >= 3: break
				if G.extraction.st == 1: P0()
				G.extraction.hold = G.extraction.hold_max; G.extraction.tick(1.0 / 20.0)
			print("hélico st ", G.extraction.st, " ", G.extraction.hpos, " cap ", G.extraction.hyaw)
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
			if g.begins_with("arme-"):                 # arme-batte : en main ; arme-golf-0.46 : le coup est parti, on fige après n images
				var ar := g.split("-")
				if i == 0: G.melee.possede = G.melee.ORDRE.duplicate(); G.melee.arme = ar[1]; G.melee.en_main = true; G.melee.moteur = 2
				G.mains.k = 1.0; G.mains.geste = "melee"
				if ar.size() > 2:
					if ar[1] == "tronco": G.inp.fire = i > 6
					elif i == 8: G.melee.frapper(ar.size() > 3)
				if i == 25 and ar.size() > 2:
					for q in int(ar[2]): M._process(1.0 / 30.0); P.yaw = deg_to_rad(float(p[2])); P.pitch = deg_to_rad(float(p[3]))
			if g.begins_with("esprit"):                # esprit, esprit-raymond : devant, et la salle au bleu
				if i == 0:
					G.esprits.etape = 4; G.esprits._reste = 1; G.esprits.seance = true; G.bowling.bougies.map(func(l): l.light_color = Color(0.35, 0.7, 1.0)); G.esprits._bleu = 1.0
					var fw := Vector2(-sin(P.yaw), -cos(P.yaw)); var cote := Vector2(-fw.y, fw.x)
					for k in (1 if g.ends_with("raymond") else 3):
						var q: Vector2 = Vector2(P.x, P.z) + fw * (3.0 + k * 0.9) + cote * [0.0, -1.5, 1.4][k]
						var z = G.esprits.appeler(q, "raymond" if g.ends_with("raymond") else "ame"); z.t = 1.3; z.state = "chase"; z.statue = 99.0; z._fondu(0.0); z._bas = P.y + 0.15
			if g.begins_with("aspire"):                # aspire, aspire-feu, aspire-plein
				if i == 0: G.melee.possede = G.melee.ORDRE.duplicate(); G.melee.arme = "aspire"; G.melee.en_main = true; G.mains.k = 1.0; G.mains.geste = "melee"
				if g.ends_with("plein"): G.melee.sac = 6.5
				G.melee.force_feu = g.ends_with("feu") and i > 8
			if g == "torche": P.torch_on = true
			if g == "noir": P.torch_on = false
			if g.begins_with("ami"): _ami(i, g)
			if g.begins_with("zmbd-"):                 # zmbd-joueur-3 : le menu ouvert sur cette page ; zmbd-a.vue3 : un interrupteur ; zmbd-n.tete.3 : une valeur
				var ar := g.split("-")
				if ar[1] == "a.vue3" and G.zmbd._h: G.zmbd._h.ap.advance(1.0 / 15.0)
				if ar[1].begins_with("a."):
					if i == 0: G.zmbd.on = {ar[1].substr(2): true}; G.zmbd._appliquer()
				elif ar[1].begins_with("n."):
					if i == 0: G.zmbd.val[ar[1].get_slice(".", 1)] = float(ar[1].get_slice(".", 2)); G.zmbd._appliquer()
				else: G.zmbd.ouvert = true; G.zmbd._k = 1.0; G.zmbd.pile = [["accueil", 0], [ar[1], int(ar[2]) if ar.size() > 2 else 0]]; G.zmbd._bar = float(ar[2]) if ar.size() > 2 else 0.0
		await _photo(nom)
		G.inp.ads = false; G.inp.fire = false; G.mains.force = ""; G.melee.en_main = false; G.melee.force_feu = false; G.melee.sac = 0.0
		if g.begins_with("esprit"): M.clear_zombies(); G.esprits.etape = 0; G.esprits.seance = false
		if g.begins_with("zmbd-"): G.zmbd.reset(); G.mode = "play"
		if g.begins_with("ami"): G.reseau.hote = false; G.reseau.id_ami = 0; G.reseau._ranger_corps(); G.reseau.set_process(true)
	print("PHOTOS FIN")
	get_tree().quit()

## Le coéquipier (reseau.gd) sans réseau : « ami » de dos qui vise, « amiface », « amimarche », « amiterre » à terre.
func _ami(i: int, g: String) -> void:
	var R = G.reseau; var P = G.player
	R.set_process(false)
	R.hote = true; R.id_ami = 1; R.ami.pret = true; R.ami.nom = "Équipier"; R.ami.vie = 0.7; R.ami.arme = "ak74"
	var q := Vector2(P.x, P.z) + Vector2(-sin(P.yaw), -cos(P.yaw)) * 3.4 + Vector2(cos(P.yaw), -sin(P.yaw)) * -0.7
	R.ami.cible = Vector3(q.x, Rues.floor_y(q.x, q.y), q.y)
	if i == 0: R.ami.x = q.x; R.ami.y = R.ami.cible.y; R.ami.z = q.y
	R.ami.yaw = P.yaw + (PI + 0.35 if g in ["amiface", "amiterre"] else 0.25)
	R.ami.v = 1.4 if g == "amimarche" else 0.0
	R.ami.terre = g == "amiterre"
	if g.begins_with("amiarme"):               # amiarme-batte, amiarme-batte-c (le coup part), amiarme-tronco
		var ar := g.split("-")
		R.ami.arme = "+" + ar[1]; R.ami.yaw = P.yaw + PI + 0.7
		R.ami.coup = ar.size() > 2 and i > 19
		if ar.size() > 2 and i == 20: R.ami.coup_t = 0.0
	R._tick_corps(1.0 / 30.0)
	if R._h: R._h.ap.advance(1.0 / 15.0)      # les images dessinées sont trop peu nombreuses pour l'animation

func _photo(nom: String) -> void:
	if vite:
		for l in get_tree().root.find_children("*", "Light3D", true, false):
			l.shadow_enabled = false
			if not l is DirectionalLight3D: l.visible = false          # moins de variantes de shaders à fabriquer
		M.env.fog_enabled = false; M.env.glow_enabled = false; M.env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		M.env.ambient_light_color = Color(0.8, 0.82, 0.85); M.env.ambient_light_energy = 0.7; G.hud.visible = false
	if G.flux and not Flux.index.is_empty() and OS.get_environment("ZB_FLUX") == "1":
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 9000: await get_tree().process_frame
		print(nom, " ", G.flux.bilan())
	if OS.has_environment("ZB_POSE"):                # rendu logiciel : le temps de fabriquer les programmes de la vue (ms)
		var t1 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t1 < int(OS.get_environment("ZB_POSE")): await get_tree().process_frame
	for i in (2 if vite else 8): await get_tree().process_frame
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.save_png(pre + nom + ".png")
	print("photo ", nom, " · vidéo %d Mo · %d appels · %d ktri" % [Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0])

func _cine(nom: String, ts: PackedStringArray) -> void:
	G.cine.reset()                                          # une scène déjà lancée par le jeu serait passée avant
	G.mode = "play"
	if nom == "final" and G.extraction.cabine == null:      # dans le jeu, c'est l'extraction qui la pose
		G.extraction.cabine = Cabine.new()
		G.extraction.add_child(G.extraction.cabine)
		G.extraction.cabine.position = Vector3(20.0, 62.0, 20.0)
		G.extraction.cabine.rotation.y = -0.5
	G.cine.jouer(nom, func(): pass)
	var t := 0.0
	for s in ts:
		while t < float(s): M._process(1.0 / 30.0); t += 1.0 / 30.0
		await _photo("cine_%s_%s" % [nom, s])
	G.cine.reset()


func _info(t: String) -> void:
	for i in 5: await get_tree().process_frame
	var v := get_viewport().get_viewport_rid()
	var a := RenderingServer.viewport_get_render_info(v, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
	var b := RenderingServer.viewport_get_render_info(v, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
	print("INFO %-16s vue %d k · ombres %d k · %d appels" % [t, a / 1000, b / 1000, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])

func _mesure() -> void:
	await _info("tel quel")
	var gr: Array = []
	for n in M.get_children() + G.level.get_children() + G.act2.get_children():
		if n is Node3D and n.visible and n != G.camera and str(n.name) in ["Batiments", "Maisons", "Jardins", "Quartiers", "Nature"]: gr.append(n)
	for n in gr:
		n.visible = false
		await _info("sans " + str(n.name))
		n.visible = true


## Triangles visibles depuis la caméra (sans simplification), par modèle : marche sans écran.
func _poids() -> void:
	M._process(0.03)
	var cam: Camera3D = G.camera
	var par := {}
	var tot := 0
	for n in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		if not n.is_visible_in_tree(): continue
		var bb: AABB = n.global_transform * n.get_aabb()
		var d := cam.global_position.distance_to(cam.global_position.clamp(bb.position, bb.end))
		if n.visibility_range_end > 0.0 and cam.global_position.distance_to(bb.get_center()) > n.visibility_range_end: continue
		if n.visibility_range_begin > cam.global_position.distance_to(bb.get_center()): continue
		var dedans := false
		for k in 8: dedans = dedans or cam.is_position_in_frustum(bb.get_endpoint(k))
		if not dedans and d > 1.0: continue
		var mesh: Mesh = null; var c := 1; var nom := ""
		if n is MeshInstance3D: mesh = n.mesh
		elif n is MultiMeshInstance3D and n.multimesh: mesh = n.multimesh.mesh; c = n.multimesh.visible_instance_count if n.multimesh.visible_instance_count >= 0 else n.multimesh.instance_count
		if not mesh is ArrayMesh: continue
		var t := 0
		for s in mesh.get_surface_count():
			var nb: int = mesh.surface_get_array_index_len(s)
			t += (nb if nb > 0 else mesh.surface_get_array_len(s)) / 3
		nom = mesh.resource_path.get_file() if mesh.resource_path != "" else str(n.name).rstrip("0123456789@_") + "<" + str(n.get_parent().name).rstrip("0123456789@_") + "<" + str(n.get_parent().get_parent().name)
		if not par.has(nom): par[nom] = [0, 0, 0]
		par[nom][0] += t * c; par[nom][1] += c; par[nom][2] += 1; tot += t * c
	var l := par.keys(); l.sort_custom(func(a, b): return par[a][0] > par[b][0])
	print("POIDS total ", tot / 1000, " k")
	for k in l.slice(0, 30): print("POIDS ", par[k][0] / 1000, " k · ", par[k][1], " copies · ", par[k][2], " lots · ", k)

func P0() -> void:
	G.player.x = G.extraction.LZ.x; G.player.z = G.extraction.LZ.y
