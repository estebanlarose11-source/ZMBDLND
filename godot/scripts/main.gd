extends Node3D

const Chauffe = preload("res://scripts/chauffe.gd")
## THE LAST BREATH · chapitre 1, LA BRÈCHE — version PC (Godot). Relie les modules : construction, écran titre, boucle de jeu, pause,
## fin de partie, réglages (qualité graphique), mode démo. Même déroulé que src/main.js.
##
## Captures d'essai : godot --path . -- --tour=chemin/prefixe [--only=titre,sas,...]   (images, puis quitte)

const BASE_EXPOSURE := 1.15
const GOTO := {"etabli": [42.0, -65.6, 0.0], "labo": [47.5, -30.0, 0.0], "plan": [54.0, -59.0, 0.0], "forte": [39.5, -61.0, 0.0],
	"machines": [28.0, 13.5, 0.0], "ville": [28.0, 22.0, PI], "maison": [68.0, 75.0, 0.0], "camp": [18.0, 133.5, PI],
	"pharmacie": [9.0, 76.5, 0.0], "hopital": [70.5, 114.6, 0.0], "commissariat": [-11.5, 73.6, 0.0], "egouts": [-5.5, 86.6, 0.0]}
const Act2 := preload("res://scripts/act2.gd")
const Campagne := preload("res://scripts/campagne.gd")
const Batiments := preload("res://scripts/batiments.gd")
const Souterrain := preload("res://scripts/souterrain.gd")
const Quetes := preload("res://scripts/quetes.gd")
const CELL := 1.5
const SEP_R := 0.95
const GREEN := Color("#8cff5c")

var env: Environment
var cam: Camera3D
var zroot: Node3D
var hud
var interact_cb: Callable
var attract_a := 0.0
var _au_titre := false                # on vient de l'écran titre : rendre l'arme et la lumière du dedans
var tour := ""
var fixed_dt := 0.0
var ready_done := false
var force_fire := false
var force_ads := false
var force_sprint := false            # captures : course forcée (geste de course des armes)
var _f3 := false
var film = null                   # --film=plan : bande-annonce (scripts/film.gd)
var _clock := 0.0                 # horloge du jeu (clignotements) : suit le temps du jeu, aussi quand Godot filme


func _ready() -> void:
	G.main = self
	if OS.has_environment("ZB_ESSAIS"): ProjectSettings.load_resource_pack(OS.get_environment("ZB_ESSAIS"))      # tools/essais_pck.gd
	if G.chapitre_voulu() == 2:      # menu « Chapitre 2 » ou raccourci du bureau (G.ouvrir_chapitre)
		set_process(false); set_physics_process(false)
		get_tree().change_scene_to_file.call_deferred("res://scenes/aero.tscn"); return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tour="):
			tour = a.substr(7)
			fixed_dt = 1.0 / 30.0
		if a.begins_with("--quality="):      # raccourci « PC léger » : qualité imposée au lancement
			G.q_imposee = int(G.settings.quality)
			G.settings.quality = clampi(int(a.substr(10)), 0, 3)
		if a.begins_with("--film=") or a.begins_with("--photo="):
			film = preload("res://scripts/film.gd").new()
			film.shot = a.substr(7) if a.begins_with("--film=") else "photo_" + a.substr(8)
			fixed_dt = 1.0 / 30.0
	hud = preload("res://scripts/hud.gd").new()
	G.hud = hud
	add_child(hud)
	hud.show_screen("load")
	await get_tree().process_frame
	await get_tree().process_frame
	# E4 : le monde se construit étape par étape (une image entre deux), la barre avance pour de vrai ; l'arbre est en
	# pause pendant ce temps (rien ne tourne à moitié construit)
	_chrono_start()
	var npre := Precharge.start()
	get_tree().paused = true
	get_viewport().disable_3d = true     # rien de la 3D n'est dessiné tant que l'écran de chargement la cache
	await _build()
	get_viewport().disable_3d = OS.has_environment("ZB_SANS_3D")      # tools/shaders.sh
	Precharge.finish()
	print("CHARGEMENT préchargés en parallèle : %d fichiers" % npre)
	get_tree().paused = false
	ready_done = true
	if OS.has_environment("ZB_MATIERES"): add_child(load("res://tools/matieres.gd").new())
	Grid.faire_secteurs(G.D.ZONES)
	if "--garde" in OS.get_cmdline_user_args():      # tools/windows.sh : les calculs du chargement, faits une fois pour toutes
		Garde.ecrire(); get_tree().quit(); return
	Garde.vider()
	if "--check" in OS.get_cmdline_user_args():
		while Zombie.prepare_un(): pass
		while not G.weapons._warm_q.is_empty(): G.weapons._process(0.0)
		await Occ.alleger(self)
		_check()
		get_tree().quit()
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--murs"):
			G.quest.power_now()
			_open_doors()
			AuditMurs.run(self, a.substr(7) if a.length() > 7 else "")
			get_tree().quit()
			return
	if "--histoire" in OS.get_cmdline_user_args():
		var eh: Node = load("res://tools/essai_histoire.gd").new()
		add_child(eh)
		eh.jouer()
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--photos="):
			var ep: Node = load("res://tools/photos.gd").new()
			add_child(ep)
			set_process(false)
			ep.lancer()
			return
	if "--serres" in OS.get_cmdline_user_args() or "--traverse" in OS.get_cmdline_user_args():
		var em: Node = load("res://tools/serres.gd" if "--serres" in OS.get_cmdline_user_args() else "res://tools/passe_murs.gd").new()
		add_child(em)
		set_process(false)
		em.lancer()
		return
	for es in ["zmbd", "bowling", "fluide", "gels", "mouvement"]:
		if "--" + es in OS.get_cmdline_user_args():
			var ez: Node = load("res://tools/essai_%s.gd" % es).new()
			add_child(ez)
			ez.lancer()
			return
	if "--mvt" in OS.get_cmdline_user_args(): var vm: Node = load("res://tools/vue_mouvement.gd").new(); add_child(vm); vm.lancer(); return
	if "--club" in OS.get_cmdline_user_args():
		var ec: Node = load("res://tools/essai_club.gd").new()
		add_child(ec)
		ec.lancer()
		return
	if "--quartiers" in OS.get_cmdline_user_args():
		var eq: Node = load("res://tools/essai_quartiers.gd").new()
		add_child(eq)
		eq.lancer()
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--net="):
			var en: Node = load("res://tools/essai_net.gd").new()
			add_child(en)
			en.lancer_net(a.get_slice("=", 1))
			return
		if a == "--casse":
			var ev: Node = load("res://tools/essai_vitres.gd").new()
			add_child(ev); ev.lancer(); return
		if a == "--vitres":
			var rv: Node = load("res://tools/releve_vitres.gd").new()
			add_child(rv); rv.lancer(); return
		if a.begins_with("--duo="):
			var ed: Node = load("res://tools/essai_duo.gd").new()
			add_child(ed)
			ed.jouer(a.substr(6))
			return
	if "--tris" in OS.get_cmdline_user_args():
		_tris()
		get_tree().quit()
		return
	if "--texmem" in OS.get_cmdline_user_args():
		_texmem()
		get_tree().quit()
		return
	if "--audit" in OS.get_cmdline_user_args():
		audit()
		get_tree().quit()
		return
	if OS.get_environment("ZB_SANS_OPTIM") != "1": Occ.alleger(self, true)         # se poursuit pendant le menu
	G.flux = Flux.new(); G.flux.name = "Flux"; add_child(G.flux)      # les grandes textures arrivent pendant le menu et la partie
	to_title()
	if tour != "":
		_tour()
	elif film != null:
		add_child(film)
		film.play(film.shot)


func _build() -> void:
	Act2.extend_data(G.D)        # acte 2 : salle des machines, grand portail, la ville
	Souterrain.extend_data(G.D)  # étape 14 bis e : les égouts et la station de métro
	Grid.build()
	await _ml("Grid.build")
	Act2.stamp_city()
	Campagne.stamp()
	Batiments.stamp()
	Souterrain.stamp()
	Quartiers.stamp()
	var we := WorldEnvironment.new()
	env = make_env()
	we.environment = env
	add_child(we)
	G.world_env = we
	cam = Camera3D.new()
	cam.name = "Camera"
	cam.fov = 75
	cam.near = 0.03
	cam.far = 200
	add_child(cam)
	cam.current = true
	G.camera = cam
	G.level = preload("res://scripts/level.gd").new()
	G.level.name = "Complexe"
	add_child(G.level)
	G.level.build()
	await _ml("G.level.build")
	G.act2 = Act2.new()
	G.act2.name = "Acte2"
	add_child(G.act2)
	G.act2.build()
	await _ml("G.act2.build")
	G.campagne = Campagne.new()
	G.campagne.name = "Campagne"
	add_child(G.campagne)
	G.campagne.build()
	await _ml("G.campagne.build")
	G.batiments = Batiments.new()
	G.batiments.name = "Batiments"
	add_child(G.batiments)
	G.batiments.build()
	await _ml("G.batiments.build")
	G.souterrain = Souterrain.new()
	G.souterrain.name = "Souterrain"
	add_child(G.souterrain)
	G.souterrain.build()
	await _ml("G.souterrain.build")
	G.quetes = Quetes.new()
	G.quetes.name = "Quetes"
	add_child(G.quetes)
	G.quetes.build()
	await _ml("G.quetes.build")
	zroot = Node3D.new()
	zroot.name = "Zombies"
	add_child(zroot)
	G.inp = preload("res://scripts/inp.gd").new()
	add_child(G.inp)
	G.fx = preload("res://scripts/fx.gd").new()
	G.fx.name = "Effets"
	add_child(G.fx)
	G.player = preload("res://scripts/player.gd").new()
	G.player.name = "Joueur"
	add_child(G.player)
	G.director = preload("res://scripts/director.gd").new()
	add_child(G.director)
	G.shop = preload("res://scripts/shop.gd").new()
	add_child(G.shop)
	G.sac = preload("res://scripts/sac.gd").new()
	G.sac.name = "Sac"
	add_child(G.sac)
	G.bless = preload("res://scripts/blessures.gd").new()
	G.bless.name = "Blessures"
	add_child(G.bless)
	G.troc = preload("res://scripts/troc.gd").new()
	G.troc.name = "Troc"
	add_child(G.troc)
	G.acces = preload("res://scripts/acces.gd").new()
	G.acces.name = "Acces"
	add_child(G.acces)
	G.quest = preload("res://scripts/quest.gd").new()
	G.quest.name = "PiecesPlan"
	add_child(G.quest)
	G.loot = preload("res://scripts/loot.gd").new()
	G.loot.name = "Butin"
	add_child(G.loot)
	G.bruit = preload("res://scripts/bruit.gd").new()
	G.bruit.name = "Bruit"
	add_child(G.bruit)
	G.peur = preload("res://scripts/peur.gd").new()
	G.peur.name = "Peur"
	add_child(G.peur)
	G.speciaux = preload("res://scripts/speciaux.gd").new()
	G.speciaux.name = "Speciaux"
	add_child(G.speciaux)
	G.extraction = preload("res://scripts/extraction.gd").new()
	G.extraction.name = "Extraction"
	add_child(G.extraction)
	G.weapons = preload("res://scripts/weapons.gd").new()
	G.weapons.name = "Armes"
	add_child(G.weapons)
	Zombie.build_shared()
	await _ml("Zombie.build_shared")
	G.acces.build()
	await _ml("G.acces.build")
	G.quest.build()
	await _ml("G.quest.build")
	G.craft = preload("res://scripts/craft.gd").new()
	G.craft.name = "Craft"
	add_child(G.craft)
	G.craft.build()
	await _ml("G.craft.build")
	G.radio = preload("res://scripts/radio.gd").new()
	add_child(G.radio)
	G.sauve = preload("res://scripts/sauvegarde.gd").new()
	add_child(G.sauve)
	G.bricole = preload("res://scripts/bricole.gd").new()
	G.bricole.name = "Bricole"
	add_child(G.bricole)
	G.barricades = preload("res://scripts/barricades.gd").new()
	G.barricades.name = "Barricades"
	add_child(G.barricades)
	G.barricades.build()
	G.fouille = preload("res://scripts/fouille.gd").new()
	G.fouille.name = "Fouille"
	add_child(G.fouille)
	G.fouille.build()
	await _ml("G.fouille.build")
	G.docs = preload("res://scripts/documents.gd").new()
	G.docs.name = "Documents"
	add_child(G.docs)
	G.docs.build()
	await _ml("G.docs.build")
	G.caches = preload("res://scripts/caches.gd").new()
	G.caches.name = "Caches"
	add_child(G.caches)
	G.caches.build()
	await _ml("G.caches.build")
	G.zmbd = preload("res://scripts/zmbd.gd").new()
	G.zmbd.name = "Zmbd"
	add_child(G.zmbd)
	G.kill.connect(func(zb, _h, _how): G.zmbd.envoler(zb))
	G.melee = preload("res://scripts/melee.gd").new()
	G.melee.name = "Melee"
	add_child(G.melee)
	G.melee.build()
	G.boites = Boites.new(); G.boites.name = "Boites"; add_child(G.boites); G.boites.build()
	G.esprits = Esprits.new(); G.esprits.name = "Esprits"; add_child(G.esprits); G.esprits.build()
	await _ml("G.melee.build")
	G.refuges = preload("res://scripts/refuges.gd").new()
	G.refuges.name = "Refuges"
	add_child(G.refuges)
	G.refuges.build()                            # H7 : on ne sauvegarde plus qu'aux refuges
	G.inter = preload("res://scripts/interphones.gd").new()
	G.inter.name = "Interphones"
	add_child(G.inter)
	G.inter.build()
	await _ml("G.inter.build")
	G.recit = preload("res://scripts/recit.gd").new()
	G.recit.name = "Recit"
	add_child(G.recit)
	G.recit.build()
	await _ml("G.recit.build")
	var enc := Encombre.new()                                 # la rue après la fuite : bennes, gravats, valises, kiosque…
	enc.name = "Encombre"
	G.act2.add_child(enc)
	var eviter := []
	for sp in G.fouille.spots: eviter.append(sp.front); eviter.append(Vector2(sp.p.x, sp.p.z))
	for q in [G.docs, G.caches, G.inter, G.quest, G.refuges, G.acces, G.recit, G.craft, G.quetes, G.boites, G.bricole, G.barricades]:
		for ch in q.get_children(): if ch is Node3D and ch.position != Vector3.ZERO: eviter.append(Vector2(ch.position.x, ch.position.z))
	enc.build(eviter)
	Grid.invalidate_nav()
	await _ml("encombre")
	G.vivant = preload("res://scripts/vivant.gd").new()
	G.vivant.name = "Vivant"
	add_child(G.vivant)
	G.vivant.build()
	await _ml("G.vivant.build")
	G.equipe = preload("res://scripts/equipe.gd").new()
	G.equipe.name = "Equipe"
	add_child(G.equipe)
	G.equipe.build()
	G.voix = preload("res://scripts/voix_jeu.gd").new()
	G.voix.name = "VoixJeu"
	add_child(G.voix)
	G.vitres = Vitres.new()                                   # les vitres qui cassent
	G.vitres.name = "Vitres"
	add_child(G.vitres)
	G.cine = preload("res://scripts/cine.gd").new()
	G.cine.name = "Cine"
	add_child(G.cine)
	G.cine.build()
	G.cendres = preload("res://scripts/cendres.gd").new()
	G.cendres.name = "Cendres"
	add_child(G.cendres)
	G.reseau = preload("res://scripts/reseau.gd").new()       # jouer à deux en réseau local
	G.reseau.name = "Reseau"
	add_child(G.reseau)
	await _ml("histoire")
	# optimisation : les petits objets du décor ne sont plus dessinés quand ils ne font plus que quelques pixels
	# (ZB_SANS_OPTIM=1 : sans occlusion ni distances, pour comparer les images avant / après)
	var nc := 0
	if OS.get_environment("ZB_SANS_OPTIM") == "1":
		get_viewport().use_occlusion_culling = false
	else:
		for root in [G.level, G.act2, G.campagne, G.batiments, G.souterrain, G.quetes, G.fouille, G.docs, G.recit]:
			if root: nc += Occ.cull_small(root)
	print("OPTIM petits objets lointains : %d · occlusion %s" % [nc, get_viewport().use_occlusion_culling])
	await _ml("Occ.cull_small")
	if not OS.has_environment("ZB_SANS_PBR"):
		print("PBR matériaux remis à niveau : %s · ombres de contact : %d" % [Pbr.stats, Pbr.contact_shadows(self)])
	await _ml("Pbr.contact_shadows")
	G.weapons.warm()
	await _ml("G.weapons.warm")
	hud.make_icons()
	await _ml("hud.make_icons")
	G.player.reset(G.settings.mode if G.MODES.has(G.settings.mode) else "normal")
	await _ml("G.player.reset")
	G.shop.reset()
	G.acces.reset()
	G.troc.reset()
	G.sac.reset()
	G.bless.reset()
	if G.refuges: G.refuges.reset()
	G.quest.reset()
	G.act2.reset()
	G.campagne.reset()
	G.craft.reset()
	await _ml("G.act2.reset")
	G.radio.reset()
	G.director.reset()
	interact_cb = _interact
	apply_settings()
	await _ml("apply_settings")
	await _tout_pret([func(): G.act2._ambience(99.0, G.player, "sas"), func(): G.act2._ambience(99.0, G.player, "ville")])
	G.act2._ambience(99.0, G.player, Grid.zone_at(G.player.x, G.player.z))
	if not "--sans-tour" in OS.get_cmdline_user_args(): await _tour_du_monde()
	_chrono_end()

## Plus rien à fabriquer pendant la partie : toutes les armes, tous les infectés, la carte, puis toutes les matières dessinées une fois
## (scripts/chauffe.gd). C'était la cause des gels : première fois qu'on prend une arme, qu'on passe une porte, qu'on arrive au labo.
func _tout_pret(ambiances: Array, partout := false) -> void:
	hud.load_progress(0.97, "Les armes et les infectés")
	await get_tree().process_frame
	var t := Time.get_ticks_msec()
	if DisplayServer.get_name() != "headless":
		while Zombie.prepare_un():
			if Time.get_ticks_msec() - t > 100: await get_tree().process_frame; t = Time.get_ticks_msec()
		while not G.weapons._warm_q.is_empty():
			G.weapons._process(0.0)
			if Time.get_ticks_msec() - t > 100: await get_tree().process_frame; t = Time.get_ticks_msec()
		hud.refresh_map()
	if not Grid._mask_ok: Grid._build_mask()        # les chemins des infectés : une seconde, ici plutôt qu'au début de la partie
	Chauffe.veilleuses(self, Vector3(cam.global_position.x, 0, cam.global_position.z))
	await _ml("_tout_pret")
	# un de chaque infecté, de chaque arme de corps à corps et des morceaux : ils n'existent pas encore dans le monde
	var ech := Node3D.new(); ech.visible = false; ech.process_mode = Node.PROCESS_MODE_DISABLED; add_child(ech)
	if DisplayServer.get_name() != "headless":
		for k in Zombie.SHARED: ech.add_child(Zombie.SHARED[k].scene.instantiate())
		for a in G.melee.ARMES:
			var n: Node3D = G.melee.modele(a)
			if n == null: continue
			ech.add_child(n)
			G.mains._objet(n)                    # comme dans les mains de Julien, avec le sang par-dessus
			for m in n.find_children("*", "MeshInstance3D", true, false): m.material_overlay = G.mains.sang()
		for e in [[G.melee._sp, G.melee._chair], [G.melee._cy, G.melee._os]]:
			var m := MeshInstance3D.new(); m.mesh = e[0]; m.material_override = e[1]; ech.add_child(m)
	var t1 := Time.get_ticks_msec()
	await Chauffe.tout(self, ambiances, func(k): hud.load_progress(0.97 + 0.03 * k, "La carte graphique se prépare · %d %%%s" % [int(k * 100.0), " · long seulement la première fois" if Time.get_ticks_msec() - t1 > 6000 else ""]), partout)
	ech.free()
	await _ml("Chauffe.tout")

## Derrière l'écran de chargement, une image de chaque lieu : la carte graphique prépare tout ce qui n'a jamais été dessiné (matières,
## modèles, petites textures) maintenant, et plus au moment où on y entre (c'était l'à-coup des changements de zone).
const TOUR := [[9.5, 15.0, 0.0], [9.5, 8.0, 3.1], [20.0, -20.0, 0.6], [48.0, -20.0, 1.6], [48.0, -48.0, 0.0], [34.0, -62.0, 1.6], [-46.0, -58.0, 1.6], [-42.0, -36.0, 0.0],
	[20.0, 60.0, 0.0], [20.0, 60.0, 3.1], [68.0, 75.0, 0.8], [-20.0, 100.0, 0.4], [150.0, 50.0, 1.6], [-120.0, 80.0, 1.6], [12.0, 140.0, 0.0]]
func _tour_du_monde() -> void:
	if DisplayServer.get_name() == "headless" or OS.has_environment("ZB_SANS_3D"): return
	var t0 := Time.get_ticks_msec()
	var P = G.player
	get_viewport().disable_3d = false
	var av := [P.x, P.y, P.z, G.weapons.vm_root.visible, P.torch.visible]
	for v in TOUR:
		if Time.get_ticks_msec() - t0 > 12000 and not "--zones" in OS.get_cmdline_user_args(): break      # vieux PC : on n'attend pas plus
		P.x = v[0]; P.z = v[1]; P.y = Rues.floor_y(P.x, P.z)
		var z := Grid.zone_at(P.x, P.z)
		G.act2._ambience(99.0, P, z)
		var dessous: bool = z in G.souterrain.SOUS
		for n in [G.act2, G.batiments, G.campagne]: n.visible = not dessous
		G.souterrain.root.visible = dessous
		P.torch.visible = true; P.torch.light_energy = 5.0
		cam.global_transform = Transform3D(Basis.from_euler(Vector3(0, v[2], 0)), Vector3(P.x, P.y + 1.62, P.z))
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
	for n in [G.act2, G.batiments, G.campagne]: n.visible = true
	G.souterrain.root.visible = false; G.souterrain.under = false
	P.x = av[0]; P.y = av[1]; P.z = av[2]; G.weapons.vm_root.visible = av[3]; P.torch.visible = av[4]
	G.act2._ambience(99.0, P, Grid.zone_at(P.x, P.z))
	print("CHARGEMENT tour du monde ", Time.get_ticks_msec() - t0, " ms")


# ------------------------------------------------------------------ rendu : ambiance et qualité
func make_env() -> Environment:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.01, 0.012, 0.015)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.42, 0.44, 0.48)
	e.ambient_light_energy = 0.035
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = BASE_EXPOSURE
	e.tonemap_white = 6.0
	# reflets : la photo d'un sous-sol en ruine (Poly Haven), seulement pour les reflets ; le fond reste noir
	var hdr := Cat.path("hdri/debris_basement_corridor")
	if ResourceLoader.exists(hdr):
		var sm := PanoramaSkyMaterial.new()
		sm.panorama = load(hdr)
		sm.energy_multiplier = 0.35
		var sky := Sky.new()
		sky.sky_material = sm
		sky.radiance_size = Sky.RADIANCE_SIZE_256
		sky.process_mode = Sky.PROCESS_MODE_QUALITY
		e.sky = sky
		e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.ssao_enabled = true
	e.ssao_radius = 1.2
	e.ssao_intensity = 1.8
	e.ssao_detail = 0.6
	e.ssil_enabled = true
	e.sdfgi_enabled = true
	e.sdfgi_use_occlusion = true
	e.sdfgi_min_cell_size = 0.15
	e.sdfgi_bounce_feedback = 0.4
	e.sdfgi_energy = 0.9
	# halo doux autour des néons et du projecteur (niveaux larges, peu d'intensité)
	e.glow_enabled = true
	e.glow_intensity = 0.45
	e.glow_strength = 1.0
	e.glow_bloom = 0.03
	e.glow_hdr_threshold = 1.05
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	for k in 7:
		e.set_glow_level(k, [0.0, 0.0, 0.7, 0.6, 0.5, 0.3, 0.0][k])
	e.ssr_max_steps = 56
	e.ssr_fade_in = 0.15
	e.ssr_fade_out = 2.0
	e.ssr_depth_tolerance = 0.25
	e.volumetric_fog_enabled = true
	e.volumetric_fog_density = 0.013      # une brume légère (0,026 : un voile blanc devant tout)
	e.volumetric_fog_albedo = Color(0.8, 0.82, 0.86)
	e.volumetric_fog_anisotropy = 0.45
	e.volumetric_fog_length = 40.0
	e.volumetric_fog_gi_inject = 0.12
	e.adjustment_enabled = true
	# R2 : image bleu-gris, contrastée, peu saturée (la photo d'exemple du propriétaire)
	e.adjustment_contrast = 1.13
	e.adjustment_saturation = 0.8
	e.adjustment_color_correction = grade_lut()
	return e


## Étalonnage (table 32³) : ombres froides, bleu-gris ; hautes lumières à peine chaudes ; tons moyens un peu ternis
## (sauf les rouges : le sang et les voyants gardent leur teinte).
func grade_lut() -> ImageTexture3D:
	var N := 32
	var imgs: Array[Image] = []
	for b in N:
		var data := PackedByteArray()
		data.resize(N * N * 3)
		var i := 0
		for g in N:
			for r in N:
				var c := Vector3(r, g, b) / float(N - 1)
				var L := c.dot(Vector3(0.2126, 0.7152, 0.0722))
				var sh := (1.0 - L) * (1.0 - L) * (1.0 - L)
				var hi := L * L
				c += Vector3(-0.024, 0.006, 0.058) * sh
				c += Vector3(0.022, 0.012, -0.012) * hi
				# tons moyens : un peu vers le gris (sauf ce qui est franchement rouge)
				var red := smoothstep(0.15, 0.4, c.x - maxf(c.y, c.z))
				var mid := 4.0 * L * (1.0 - L)
				c = c.lerp(Vector3(L, L, L) * Vector3(0.97, 1.0, 1.04), 0.12 * mid * (1.0 - red))
				# léger relèvement des noirs vers le bleu-vert (pas de noir bouché)
				c += Vector3(0.0, 0.006, 0.012) * (1.0 - smoothstep(0.0, 0.12, L))
				data[i] = clampi(roundi(c.x * 255.0), 0, 255)
				data[i + 1] = clampi(roundi(c.y * 255.0), 0, 255)
				data[i + 2] = clampi(roundi(c.z * 255.0), 0, 255)
				i += 3
		imgs.append(Image.create_from_data(N, N, false, Image.FORMAT_RGB8, data))
	var t := ImageTexture3D.new()
	t.create(Image.FORMAT_RGB8, N, N, N, false, imgs)
	return t


## BASSE (PC portable sans carte graphique) · MOYENNE · HAUTE · ULTRA (grosse carte graphique)
func apply_settings() -> void:
	var q: int = clampi(int(G.settings.quality), 0, 3)
	var vp := get_viewport()
	env.sdfgi_enabled = q >= 2
	env.ssil_enabled = q >= 3
	env.glow_enabled = true
	env.ssao_enabled = true            # V1 : aussi en BASSE (qualité très basse) : les objets ne flottent plus
	env.ssr_enabled = q >= 2
	# la lumière sous la peau change la façon de dessiner TOUTE l'image dès qu'une main ou un visage est à l'écran (70 programmes refaits
	# d'un coup, une passe de plus) : en HAUTE seulement, où elle est toujours là
	RenderingServer.sub_surface_scattering_set_quality(RenderingServer.SUB_SURFACE_SCATTERING_QUALITY_MEDIUM if q >= 2 else RenderingServer.SUB_SURFACE_SCATTERING_QUALITY_DISABLED)
	env.volumetric_fog_enabled = q >= 1
	## « PC léger » (OpenGL) : ni éclairage indirect ni brouillard en volume, on compense pour que les murs ne soient pas noirs
	var gl := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	# BASSE et « PC léger » un peu plus lumineux (demande du propriétaire : sans éclairage indirect, c'était sombre)
	env.ambient_light_energy = 0.26 if gl else (0.06 if q >= 2 else (0.1 if q == 1 else 0.12))
	env.tonemap_exposure = BASE_EXPOSURE * float(G.settings.bright) * (1.42 if gl else (1.1 if q == 0 else 1.0))
	G.level.shadow_lights = [0, 4, 8, 14][q]
	G.level.led_k = 2.8 if gl else 1.8
	G.level.set_quality(q)
	G.level._apply_lamps(true)
	G.level._pool_t = 0.0
	if hud: hud.apply_subs()
	G.player.torch.light_volumetric_fog_energy = 0.55 if q >= 1 else 0.0
	# BASSE : la lampe torche n'a plus d'ombres (une passe de moins pour tout ce qu'elle éclaire)
	G.player.torch.shadow_enabled = q >= 1
	# OpenGL (« PC léger ») : sans ce décalage, les grands murs plats des bâtiments de la ville se couvrent de rayures
	G.player.torch.shadow_bias = 0.35 if gl else 0.03
	G.player.torch.shadow_normal_bias = 2.2 if gl else 1.0
	# OpenGL ne sait pas projeter le cache flou de la lampe : c'est le cône lui-même qui s'éteint en douceur
	G.player.torch.spot_angle = G.reg("lampe", "angle") + (2.0 if gl else 0.0)
	G.player.torch.spot_angle_attenuation = 0.3 if gl else 0.75
	G.weapons.muzzle_light.shadow_enabled = q >= 2 and not gl
	# R3 : flou de profondeur en visée (HAUTE et ULTRA, pas en OpenGL)
	if q >= 2 and not gl:
		if cam.attributes == null:
			var ca := CameraAttributesPractical.new()
			ca.dof_blur_near_distance = 0.24
			ca.dof_blur_near_transition = 0.18
			ca.dof_blur_amount = 0.0
			cam.attributes = ca
	else:
		cam.attributes = null
	# BASSE : modèles simplifiés plus tôt au loin, filtrage des textures allégé
	vp.mesh_lod_threshold = [3.0, 2.0, 1.0, 1.0][q]
	vp.positional_shadow_atlas_size = [2048, 4096, 8192, 8192][q]      # 8192 = 256 Mo de mémoire vidéo, seulement pour HAUTE et ULTRA
	vp.anisotropic_filtering_level = [Viewport.ANISOTROPY_2X, Viewport.ANISOTROPY_4X, Viewport.ANISOTROPY_8X, Viewport.ANISOTROPY_8X][q]
	if gl:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		_echelle = [0.9, 0.95, 1.0, 1.0][q]          # vise une GTX 960 ou 1050 Ti ; baisse seule s'il le faut (_fluidite)
		vp.use_taa = false
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	else:
		# HAUTE : FSR 2 (anticrénelage temporel) ; ULTRA : image pleine + FSR 2 en anticrénelage
		# (plus de MSAA 4× par-dessus : FSR 2 à pleine résolution lisse déjà les bords, le MSAA doublait
		# presque le coût de l'image et ~250 Mo de mémoire vidéo en 1080p pour une différence invisible)
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2 if q >= 2 else Viewport.SCALING_3D_MODE_FSR
		_echelle = [0.6, 0.77, 0.87, 1.0][q]
		vp.use_taa = q == 1
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if q <= 1 else Viewport.SCREEN_SPACE_AA_DISABLED
		vp.use_debanding = q >= 2
	_cran = 0; _allege = false
	if G.settings.get("auto", true) and G.settings.get("cran") is Dictionary: _cran = clampi(int(G.settings.cran.get(_cle_cran(), 0)), 0, CRANS.size() - 1)
	vp.scaling_3d_scale = maxf(0.5, _echelle * CRANS[_cran])
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
	RenderingServer.positional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][q])
	var fv: int = [64, 64, 96, 128][q]
	RenderingServer.environment_set_volumetric_fog_volume_size(fv, fv)
	RenderingServer.environment_set_ssao_quality([RenderingServer.ENV_SSAO_QUALITY_VERY_LOW, RenderingServer.ENV_SSAO_QUALITY_LOW, RenderingServer.ENV_SSAO_QUALITY_MEDIUM, RenderingServer.ENV_SSAO_QUALITY_HIGH][q], true, 0.5, 2, 50, 300)
	var fs: bool = G.settings.fullscreen
	if tour == "" and film == null and DisplayServer.get_name() != "headless":
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if fs else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != want:
			DisplayServer.window_set_mode(want)
		# PC modeste : synchro adaptative (si l'image prend du retard, pas de chute brutale à 30 i/s, donc moins d'à-coups)
		# (toutes qualités : si une image arrive en retard, elle part tout de suite au lieu d'attendre l'écran suivant)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ADAPTIVE)
	Sfx.apply_volumes()
	if G.act2:
		G.act2.settings_changed()


## Fluidité automatique : si la carte graphique met plus de temps que les 16 ms d'une image à 60 par seconde, le jeu se
## calcule en un peu moins grand (l'écran et les textes restent nets) ; il remonte quand il y a de la marge. Au plus bas
## et toujours trop lent : moins d'ombres et plus de brouillard en volume.
const CRANS := [1.0, 0.9, 0.8, 0.7, 0.62]
var _echelle := 1.0
var _cran := 0
var _allege := false
var _fl_t := 0.0
var _fl_n := 0
var _fl_ms := 0.0
var _fl_calme := 0.0
var _fl_pire := 0.0
var _fl_lent := 0
var _fl_rate := {}                        # cran → quand la taille juste au-dessus était trop lourde
func _fluidite(dt: float) -> void:
	if not G.settings.get("auto", true) or fixed_dt > 0.0: return
	var vp := get_viewport()
	_fl_t += dt; _fl_n += 1
	_fl_ms += RenderingServer.viewport_get_measured_render_time_gpu(vp.get_viewport_rid())
	_fl_pire = maxf(_fl_pire, dt * 1000.0)
	if _fl_t < 0.8: return
	var gpu := _fl_ms / _fl_n; var image := _fl_t * 1000.0 / _fl_n
	var ms := gpu if gpu > 0.5 else (image if image > 19.0 else 12.0)      # carte qui ne se mesure pas : les images par seconde
	G.mesure = "carte graphique %.0f ms · image %.0f ms · pire %.0f ms · échelle %d %%" % [gpu, image, _fl_pire, roundi(vp.scaling_3d_scale * 100.0)]
	_fl_pire = 0.0
	_fl_calme += _fl_t
	_fl_t = 0.0; _fl_n = 0; _fl_ms = 0.0
	var lent := ms > 15.8 and image > 17.5
	_fl_lent = _fl_lent + 1 if lent else 0
	if lent:
		_fl_calme = 0.0
		if _fl_lent < 2: return                   # une seule mesure lente (une porte, un chargement) : on ne touche à rien
		if _cran < CRANS.size() - 1: _cran = mini(CRANS.size() - 1, _cran + (3 if ms > 28.0 else (2 if ms > 21.0 else 1)))
		elif not _allege and ms > 20.0:
			_allege = true
			env.volumetric_fog_enabled = false
			env.ssao_enabled = false; env.glow_enabled = false
			G.player.torch.shadow_enabled = false
			G.level.shadow_lights = mini(G.level.shadow_lights, 2); G.level._pool_t = 0.0
		else: return
		_fl_rate[_cran] = Time.get_ticks_msec()
	# changer de taille fait un petit accroc : on ne remonte que s'il y a vraiment de la marge à la taille du dessus, et jamais tout de suite
	# à une taille qui vient d'être trop lourde
	elif gpu > 0.5 and _cran > 0 and _fl_calme > 45.0 and ms * pow(CRANS[_cran - 1] / CRANS[_cran], 2.0) < 12.0 and Time.get_ticks_msec() - int(_fl_rate.get(_cran, -999999)) > 300000:
		_cran -= 1; _fl_calme = 0.0
	else: return
	_fl_lent = 0
	vp.scaling_3d_scale = maxf(0.5, _echelle * CRANS[_cran])
	if not G.settings.cran is Dictionary: G.settings.cran = {}
	G.settings.cran[_cle_cran()] = _cran; G.save_settings()

## La taille de calcul qui va avec ce PC est gardée d'une partie à l'autre : le jeu ne la cherche plus à chaque lancement.
func _cle_cran() -> String:
	return "%d%s" % [int(G.settings.quality), "g" if RenderingServer.get_current_rendering_method() == "gl_compatibility" else "v"]


# ------------------------------------------------------------------ états de la partie
## demo = mode Démo : 80 000 points illimités, invincible, sans zombies, pièces repérées.
func start_game(diff: String, demo: bool) -> void:
	if not demo:
		G.settings.mode = diff
		G.save_settings()
	G.cheat = {"god": demo, "noz": demo, "see": demo}
	while Zombie.prepare_un(): pass                 # parti très vite du menu : on finit de préparer les infectés maintenant, pas en plein combat
	clear_zombies()
	G.fx.clear()
	G.shop.reset()
	G.acces.reset()
	G.troc.reset()
	G.sac.reset()
	G.bless.reset()
	G.refuges.reset()
	G.diff = diff
	G.demo = demo
	G.time = 0.0
	G.kills = 0
	G.heads = 0
	G.cheated = false
	G.win = false
	G.zone = ""
	G.guns_got = [G.D.START_WEAPON]
	G.player.reset(diff)
	Grid.flow_now(G.player.x, G.player.z)
	G.director.reset()
	G.quest.reset()
	G.caches.reset()
	if G.club: G.club.reset()
	if G.bowling: G.bowling.reset()
	if G.esprits: G.esprits.reset()
	if G.boites: G.boites.reset()
	G.melee.reset()
	G.weapons.reset_drops()
	G.loot.reset()
	G.bruit.reset()
	G.fouille.reset()
	G.docs.reset()
	G.inter.reset()
	G.vivant.reset()
	G.peur.reset()
	G.speciaux.reset()
	G.extraction.reset()
	G.act2.reset()
	G.campagne.reset()
	G.batiments.reset()
	G.vitres.reset()
	G.souterrain.reset()
	G.quetes.reset()
	G.craft.reset()
	G.bricole.reset()
	G.radio.reset()
	G.cine.reset()
	G.equipe.reset()
	G.cendres.reset()
	G.act2.quartiers.reset()
	G.barricades.reset()
	G.voix.reset()
	G.zmbd.reset()
	hud.map_dirty = true
	G.weapons.vm_model(G.D.START_WEAPON)
	G.mode = "play"
	hud.show_screen("")
	Sfx.music("")
	Sfx.stop_all()
	Sfx.play("sting", -6.0)
	_capture(true)
	if G.reseau: G.reseau.nouvelle_partie()
	G.say("MODE DÉMO" if demo else G.MODES[diff].name, GREEN if demo else (Color("#ff5a40") if diff == "hard" else Color("#e8e0c0")))

func pause() -> void:
	if G.mode != "play":
		return
	G.mode = "pause"
	hud.show_screen("pause")
	_capture(false)

## L'établi (craft.gd) : le jeu s'arrête pendant qu'on choisit l'arme à fabriquer.
func open_bench() -> void:
	if G.mode != "play":
		return
	G.mode = "etabli"
	G.weapons.recharge_energy()                  # H5 : le bâton se branche sur la batterie de l'établi
	hud.show_screen("etabli")
	_capture(false)

## H2 : l'écran de troc avec un survivant (troc.gd, hud.gd « troc »).
func open_troc(m: String) -> void:
	if G.mode != "play":
		return
	G.troc.marchand = m                          # « coffre » : le coffre partagé des refuges (refuges.gd)
	G.mode = "troc"
	hud.show_screen("troc")
	_capture(false)

## H4 : le sac (sac.gd, hud.gd « sac »). Le jeu s'arrête pendant qu'on range.
func open_sac() -> void:
	if G.mode != "play":
		return
	G.mode = "sac"
	hud.show_screen("sac")
	_capture(false)

func close_sac() -> void:
	if G.mode != "sac":
		return
	G.mode = "play"
	hud.show_screen("")
	_capture(true)

func close_troc() -> void:
	if G.mode != "troc":
		return
	G.mode = "play"
	hud.show_screen("")
	_capture(true)

func close_bench() -> void:
	if G.mode != "etabli":
		return
	G.mode = "play"
	hud.show_screen("")
	_capture(true)

func resume() -> void:
	if G.mode != "pause":
		return
	G.mode = "play"
	hud.show_screen("")
	_capture(true)

func to_title() -> void:
	G.reseau.quitter()
	G.mode = "title"
	G.mains.visible = false; G.mains.k = 0.0; G.melee.en_main = false
	clear_zombies()
	G.fx.clear()
	G.extraction.reset()
	G.cine.reset()
	G.equipe.reset()
	G.voix.taire()
	hud.show_screen("title")
	Sfx.music("title")
	_capture(false)

func _capture(on: bool) -> void:
	if tour != "" or film != null:
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE

func _on_dead() -> void:
	G.mode = "dead"
	G.player.dead_t = 0.0
	G.win = false

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and ready_done and tour == "" and film == null:
		pause()

func set_cheat(k: String, on: bool) -> void:
	G.cheat[k] = on
	if on and G.mode != "title": G.cheated = true        # pas de record pour cette partie (étape 14)
	if k == "noz" and on:
		clear_zombies()

func demo_do(id: String) -> void:
	match id:
		"doors":
			_open_doors()
		"items":
			G.quest.give_items()
		"power":
			G.quest.power_now()
		"zed":
			spawn_front(5.0, 0.0)
		"labo", "plan":
			_open_doors()
			_goto(id)
		"forte", "etabli":
			_open_doors()
			G.quest.open_secret_now()
			_goto(id)
		"pieces":
			G.craft.give_all()
		"machines":                  # acte 2 : courant rétabli, salle des machines
			G.quest.power_now()
			_open_doors()
			_goto(id)
		"turbine":
			G.quest.power_now()
			_open_doors()
			G.act2.done_now()
		"ville":
			G.quest.power_now()
			_open_doors()
			G.act2.done_now()
			_goto(id)
		"maison", "camp":                # quête 3 : devant la maison du docteur ; quête 8 : au camp médical (vaccin fini)
			G.quest.power_now()
			_open_doors()
			G.act2.done_now()
			G.act2.city_seen = true
			if id == "camp":
				G.campagne.house_in = true
				G.campagne.give_vaccine()
				G.quetes.give("plan")
				G.quetes.sous = 3
			_goto(id)
		"vaccin":
			G.campagne.give_vaccine()
		"pharmacie", "hopital", "commissariat", "egouts":   # quêtes 4 à 7 (étape 14 bis f) : ce qu'il faut pour en être là
			G.quest.power_now()
			_open_doors()
			G.act2.done_now()
			G.act2.city_seen = true
			G.campagne.house_in = true
			G.campagne.give_vaccine()
			var need := {"pharmacie": "", "hopital": "stab", "commissariat": "fini", "egouts": "plan"}
			if need[id] != "": G.quetes.give(need[id])
			_goto(id)
		"colosse":                       # quête 8 : vaccin livré, le Colosse arrive
			G.quest.power_now()
			_open_doors()
			G.act2.done_now()
			G.act2.city_seen = true
			G.campagne.give_vaccine()
			G.quetes.give("plan")
			G.quetes.sous = 3
			_goto("camp")
			G.campagne.deliver()
	if id != "zed" and id != "wind" and G.radio:
		G.radio.skip()
	if G.mode == "pause":
		resume()

func _open_doors() -> void:
	for d in G.D.DOORS:
		if not d.get("locked", false) and not d.open and (not d.get("secret", false) or d.get("shown", false)):
			G.shop.open_door(d)

func _goto(k: String) -> void:
	var g: Array = GOTO[k]
	var P = G.player
	P.x = g[0]; P.z = g[1]; P.yaw = g[2]; P.pitch = 0.0; P.vx = 0.0; P.vz = 0.0
	Grid.flow_now(P.x, P.z)

func spawn_front(d: float, side: float, kind := "walk", speed := 0.9, type := "") -> Zombie:
	var P = G.player
	var x: float = P.x - sin(P.yaw) * d + cos(P.yaw) * side
	var z: float = P.z - cos(P.yaw) * d - sin(P.yaw) * side
	var zb: Zombie = G.director.spawn(x, z, {"kind": kind, "speed": speed, "hp": 400, "level": G.director.level, "type": type})
	zb.t = 2.0
	zb.state = "chase"
	return zb

func clear_zombies() -> void:
	for zb in G.zombies:
		zb.remove()
		zb.queue_free()
	G.zombies.clear()

func _interact() -> Variant:
	var it = G.reseau.interact()             # relever son coéquipier : avant tout le reste
	if it == null:
		it = G.shop.near_interact()
	if it == null:
		it = G.cendres.interact()            # les survivants, le registre, Élise : avant le reste
	if it == null:
		it = G.quest.interact()
	if it == null:
		it = G.act2.interact()
	if it == null:
		it = G.campagne.interact()
	if it == null:
		it = G.quetes.interact()
	if it == null:
		it = G.batiments.interact()
	if it == null:
		it = G.act2.quartiers.interact()     # le mini-golf
	if it == null:
		it = G.souterrain.interact()
	if it == null:
		it = G.extraction.interact()
	if it == null:
		it = G.melee.interact()              # armes de corps à corps posées
	if it == null:
		if G.club: it = G.club.interact()
	if it == null:
		if G.bowling: it = G.bowling.interact()
	if it == null:
		if G.esprits: it = G.esprits.interact()
	if it == null:
		if G.boites: it = G.boites.interact()
	if it == null:
		it = G.caches.interact()             # H3 : armes au sol, caisses cadenassées (avant la fouille)
	if it == null:
		it = G.sac.interact()                # H4 : ce qu'on a jeté par terre
	if it == null:
		it = G.refuges.interact()            # H7 : lits et radio, les seuls endroits où l'on sauvegarde
	if it == null:
		it = G.weapons.mag_interact()        # H5 : chargeurs entamés tombés par terre
	if it == null:
		it = G.craft.interact()
	if it == null:
		it = G.docs.interact()
	if it == null:
		it = G.inter.interact()
	if it == null:
		it = G.barricades.interact()
	if it == null:
		it = G.equipe.interact()             # parler à un survivant
	if it == null:
		it = G.fouille.interact()            # en dernier : un objet de quête posé sur un meuble passe avant
	return it


# ------------------------------------------------------------------ zombies : ils s'écartent les uns des autres
func separate() -> void:
	var cells := {}
	for zb in G.zombies:
		zb.sep_x = 0.0; zb.sep_z = 0.0
		if not zb.active:
			continue
		var k := Vector2i(floori(zb.x / CELL), floori(zb.z / CELL))
		if not cells.has(k):
			cells[k] = []
		cells[k].append(zb)
	for a in G.zombies:
		if not a.active:
			continue
		var ci := floori(a.x / CELL)
		var cj := floori(a.z / CELL)
		for di in [-1, 0, 1]:
			for dj in [-1, 0, 1]:
				var l = cells.get(Vector2i(ci + di, cj + dj))
				if l == null:
					continue
				for b in l:
					if b == a:
						continue
					var dx: float = a.x - b.x
					var dz: float = a.z - b.z
					var d2 := dx * dx + dz * dz
					if d2 >= SEP_R * SEP_R or d2 < 1e-8:
						continue
					var d := sqrt(d2)
					var k2 := (SEP_R - d) / SEP_R
					a.sep_x += dx / d * k2; a.sep_z += dz / d * k2
					if d < 0.55:
						var push := (0.55 - d) * 0.25
						a.x += dx / d * push; a.z += dz / d * push


# ------------------------------------------------------------------ écran titre : la caméra flotte dans le sas
## Derrière l'écran titre : la rue du bourg, déserte, la caméra avance très lentement.
func attract(dt: float) -> void:
	attract_a += dt * 0.05
	G.act2._ambience(dt if attract_a > 0.02 else 99.0, G.player, "ville")
	_au_titre = true
	G.weapons.vm_root.visible = false
	G.player.torch.visible = false
	# le carrefour de l'accident, vu d'un premier étage (à droite : la place du texte est à gauche)
	var o := Vector3(27.0 + sin(attract_a) * 0.8, 7.4 + sin(attract_a * 0.7) * 0.5, 29.0 + sin(attract_a * 0.6) * 1.6)
	cam.global_transform = Transform3D(Basis.looking_at(Vector3(35.5, 4.2, 66.0) - o, Vector3.UP), o)
	cam.fov = 56.0


# ------------------------------------------------------------------ boucle
var _memlog_t := 0.0
var _mains: Node                      # les vraies commandes
var _sans_mains: Node                 # des commandes vides (à deux, menu ouvert)
## essais de mémoire (ZMB_MEMLOG=1) : où part la mémoire pendant la construction
## E4 : le chronométrage du chargement. Chaque jalon : le temps de l'étape (journal « CHARGEMENT »), la barre de
## l'écran de chargement (poids = durées du chargement précédent, user://chargement.json), puis une image dessinée.
const LOAD_NAMES := {"Grid.build": "La grille", "G.level.build": "Le complexe", "G.act2.build": "La ville",
	"G.campagne.build": "La maison et le camp", "G.batiments.build": "Les bâtiments", "G.souterrain.build": "Les égouts et le métro",
	"G.quetes.build": "Les quêtes", "Zombie.build_shared": "Les zombies", "G.acces.build": "Les portes",
	"G.quest.build": "Les pièces du plan", "G.caches.build": "Les armes et les caches", "G.craft.build": "L'établi", "G.fouille.build": "La fouille",
	"G.docs.build": "Les documents", "G.inter.build": "Les interphones", "G.recit.build": "Le décor qui raconte",
	"G.vivant.build": "La ville vivante", "Occ.cull_small": "Les distances d'affichage", "Pbr.contact_shadows": "Les matériaux",
	"G.weapons.warm": "Les armes", "hud.make_icons": "Les icônes", "G.player.reset": "Le joueur", "G.act2.reset": "La partie",
	"apply_settings": "Les réglages"}
var _chrono: Array = []
var _chrono_t := 0
var _chrono_t0 := 0
var _chrono_w := {}                   # durées du chargement précédent (ms) par étape
var _chrono_done := 0.0

func _chrono_start() -> void:
	_chrono.clear()
	_chrono_t0 = Time.get_ticks_msec(); _chrono_t = _chrono_t0
	_chrono_done = 0.0
	var f := FileAccess.open("user://chargement.json", FileAccess.READ)
	if f:
		var j = JSON.parse_string(f.get_as_text())
		if j is Dictionary: _chrono_w = j
	hud.load_progress(0.0, "")

func _chrono_end() -> void:
	var tot := Time.get_ticks_msec() - _chrono_t0
	var w := {}
	var parts := []
	for e in _chrono:
		w[e[0]] = e[1]
		parts.append("%s %d" % [e[0], e[1]])
	print("CHARGEMENT total %d ms · %s" % [tot, " · ".join(parts)])
	print("CHARGEMENT fichiers : modèles %d ms (%d) · remise à niveau PBR %d ms · matières %d ms" % [Cat.load_us / 1000, Cat.used.size(), Cat.pbr_us / 1000, Mat.load_us / 1000])
	var f := FileAccess.open("user://chargement.json", FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(w))
	hud.load_progress(1.0, "")

func _ml(what: String) -> void:
	if "--memoire" in OS.get_cmdline_user_args():
		print("MEM étape %s : statique %d · vidéo %d Mo" % [what, Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576])
	var now := Time.get_ticks_msec()
	var dt := now - _chrono_t
	_chrono.append([what, dt])
	_chrono_t = now
	if OS.has_environment("ZMB_MEMLOG"):
		print("BUILD %-22s %6d ms  stat %d Mo  vid %d Mo  tex %d Mo" % [what, Time.get_ticks_msec(), OS.get_static_memory_usage() / 1048576,
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576])
	# la barre : part faite selon les durées connues (sinon un pas égal par étape)
	var total := 0.0
	for k in LOAD_NAMES: total += float(_chrono_w.get(k, 400.0))
	_chrono_done += float(_chrono_w.get(what, 400.0))
	var nxt := ""
	var keys := LOAD_NAMES.keys()
	var i := keys.find(what)
	if i >= 0 and i + 1 < keys.size(): nxt = LOAD_NAMES[keys[i + 1]]
	hud.load_progress(clampf(_chrono_done / maxf(1.0, total), 0.0, 1.0), nxt)
	await get_tree().process_frame
	if OS.has_environment("ZB_CAPTURE_CHARGEMENT") and what == "G.souterrain.build":     # capture de l'écran de chargement
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("ZB_CAPTURE_CHARGEMENT"))
func _process(delta: float) -> void:
	# essais de mémoire (ZMB_MEMLOG=1) : mémoire, vidéo, textures, tampons, pipelines compilés, chaque seconde
	if OS.has_environment("ZMB_MEMLOG"):
		_memlog_t += delta
		if _memlog_t >= 1.0:
			_memlog_t = 0.0
			print("MEM t=%d stat %d vid %d tex %d buf %d | pipe mesh %d surf %d draw %d spec %d | img %d" % [Time.get_ticks_msec() / 1000,
				Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576,
				Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576, Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576,
				Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH), Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE),
				Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW), Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION),
				Engine.get_frames_drawn()])
	if not ready_done:
		return
	if G.melee: G.melee.avance()
	if G.mode == "play": _fluidite(delta)
	else:
		_fl_t = 0.0; _fl_n = 0; _fl_ms = 0.0
		if G.mode == "title" and not Zombie._reste.is_empty() and Engine.get_process_frames() % 3 == 0: Zombie.prepare_un()
	if _au_titre and G.mode != "title":
		_au_titre = false
		if G.mode != "cine": G.weapons.vm_root.visible = true
		G.act2._ambience(99.0, G.player, Grid.zone_at(G.player.x, G.player.z))
	var raw := fixed_dt if fixed_dt > 0.0 else minf(0.05, delta)
	_clock += fixed_dt if fixed_dt > 0.0 else delta
	var now := _clock
	if _mains == null:
		_mains = G.inp
		_sans_mains = _mains.get_script().new()
		_sans_mains.dev = _mains.dev
	var I = G.inp
	I.poll()
	if force_fire:
		I.fire = true
		I.fire_p = true
	if force_ads:
		I.ads = true
	if force_sprint:
		I.sprint_k = true
		I.mz = 1.0
	if film != null:
		film.drive(I, raw)
	G.zmbd.commandes(I, raw)
	var f3 := Input.is_physical_key_pressed(KEY_F3)
	if f3 and not _f3:
		hud.show_fps = not hud.show_fps
	_f3 = f3
	match G.mode:
		"title":
			# options et crédits ouverts depuis le titre : Échap ou B y ramène (le reste se fait avec les boutons)
			if hud.cur_screen != "title" and (I.pause_p or I.b_p) and not hud.key_busy():
				hud.show_screen("title")
		"over":
			if I.b_p:
				to_title()
		"pause":
			if G.docs.busy():
				if G.docs.reading != null: G.docs.tick_ui(raw, I)
				elif I.pause_p or I.b_p: G.docs.close_list()
			elif (I.pause_p or I.b_p) and not hud.key_busy():
				resume()
		"lire":
			G.docs.tick_ui(raw, I)
		"etabli":
			if I.pause_p or I.b_p:
				close_bench()
		"troc":
			if I.pause_p or I.b_p:
				close_troc()
		"sac":
			if I.pause_p or I.b_p or I.sac_p or I.journal_p:
				close_sac()
		"play":
			if I.pause_p:
				pause()
			elif I.sac_p:
				open_sac()
			elif I.journal_p:
				open_sac(); hud.sac_scr.set_tab("quetes")
		"fin":
			if I.pause_p or I.b_p or I.a_p:
				G.extraction.skip()
	# à deux, rien ne s'arrête : pendant qu'on est dans un menu, le monde continue (sans les commandes)
	var fond := ""
	if G.mode in ["pause", "sac", "etabli", "troc", "lire"] and G.reseau.ami_la():
		fond = G.mode
		G.mode = "play"
		_sans_mains.dev = _mains.dev
		G.inp = _sans_mains; I = _sans_mains
	var dt := raw * 0.4 if G.mode == "dead" else raw
	var prompt = null
	if G.mode == "play" or G.mode == "dead":
		var P = G.player
		if G.mode == "play":
			G.time += dt
			prompt = G.reseau.tick_terre(dt, I) if G.reseau.terre else P.tick(dt, I, interact_cb)
			var z := Grid.zone_at(P.x, P.z)
			if z != "" and z != G.zone:
				G.zone = z
				G.zone_enter.emit(z)
			Grid.update_flow(P.x, P.z)
			G.director.tick(dt, P.x, P.z)
			if G.mode == "play" and not P.alive and not G.reseau.terre and not G.reseau.tomber():
				_on_dead()
		else:
			P.dead_t += minf(delta, 0.25) if fixed_dt == 0.0 else raw
			if P.dead_t > 2.6:
				G.mode = "over"
				hud.show_over()
				_capture(false)
		separate()
		var playing: bool = G.mode == "play" and not G.reseau.terre
		var kz: float = G.zn("zombies")
		for zb in G.zombies:
			if G.zmbd.danser(zb, dt) or (kz <= 0.0 and not zb.dead and not zb.loin): continue
			var zdt: float = dt if zb.dead or zb.loin else dt * kz
			# loin (plus de 24 m), il se calcule une image sur deux, avec le temps des deux : invisible, et deux fois moins de travail
			if not zb.boss and not zb.dead and not zb.loin and absf(zb.x - P.x) + absf(zb.z - P.z) > 34.0:
				if (Engine.get_process_frames() + zb.get_index()) & 1 and zb.retard == 0.0:
					zb.retard = zdt; continue
			zdt += zb.retard; zb.retard = 0.0
			zb.tick(zdt, playing)
		for i in range(G.zombies.size() - 1, -1, -1):
			if G.zombies[i].gone:
				G.zombies[i].queue_free()
				G.zombies.remove_at(i)
		G.level.update_doors(dt)
		G.quest.tick(dt, now)
		G.act2.tick(dt, now)
		G.campagne.tick(dt, now)
		G.batiments.tick(dt, now)
		G.souterrain.tick(dt, now)
		G.quetes.tick(dt, now)
		if G.mode == "play" and G.campagne.after_win(dt):
			G.mode = "over"
			hud.show_over()
			_capture(false)
		G.craft.tick(dt, now)
		G.bricole.tick(dt)
		G.loot.tick(dt)
		G.bruit.tick(dt)
		G.fouille.tick(dt)
		G.bless.tick(dt)
		G.docs.tick(dt)
		G.recit.tick(dt)
		G.vivant.tick(dt)
		G.peur.tick(dt)
		G.speciaux.tick(dt)
		G.extraction.tick(dt)
		if G.mode == "play" or G.mode == "dead":
			G.equipe.tick(dt)
			if G.club: G.club.tick(dt)
			if G.bowling: G.bowling.tick(dt)
			if G.esprits: G.esprits.tick(dt)
			if G.boites: G.boites.tick(dt)
			G.cendres.tick(dt)
			G.act2.quartiers.tick(dt)
			G.voix.tick(dt)
		G.fx.tick(dt)
		if G.mode != "cine":                 # une cinématique vient de commencer : elle a la caméra
			P.update_camera(dt)
			if fond == "": hud.tick(raw, prompt)
	elif G.mode == "cine":
		G.cine.tick(raw)
		G.fx.tick(raw)
		G.vivant.tick(raw)
	elif G.mode == "fin":
		G.extraction.outro(raw)
	elif G.mode == "title":
		attract(raw)
	elif G.mode == "pause" or G.mode == "over" or G.mode == "etabli":
		hud.tick(0.0, null)
	if fond != "":
		G.inp = _mains
		if G.mode == "play" and not G.reseau.terre:
			G.mode = fond
			if fond == "pause" or fond == "etabli": hud.tick(0.0, null)
		else:                                        # tombé, ou une scène commence : le menu se ferme
			hud.show_screen("over" if G.mode == "over" else "")
			if G.mode != "over": _capture(true)
	G.level.update_lights(raw, cam.global_position, now)


# ------------------------------------------------------------------ vérification (--check, sans image) : la ville est-elle praticable ?
## --texmem : mémoire vidéo estimée de chaque texture utilisée par un matériau de la scène (en ULTRA)
func _texmem() -> void:
	G.level.set_quality(3)
	var mats := {}
	var stack: Array = [get_tree().root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		var gi := n as GeometryInstance3D
		if gi == null:
			continue
		var ms: Array = [gi.material_override, gi.material_overlay]
		var mesh: Mesh = null
		if gi is MeshInstance3D:
			mesh = (gi as MeshInstance3D).mesh
			for k in (gi as MeshInstance3D).get_surface_override_material_count():
				ms.append((gi as MeshInstance3D).get_surface_override_material(k))
		elif gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh:
			mesh = (gi as MultiMeshInstance3D).multimesh.mesh
		if mesh:
			for k in mesh.get_surface_count():
				ms.append(mesh.surface_get_material(k))
		for m in ms:
			while m != null and not mats.has(m):
				mats[m] = true
				m = (m as Material).next_pass
	var texs := {}
	for m in mats:
		if m is BaseMaterial3D:
			for k in BaseMaterial3D.TEXTURE_MAX:
				var t = m.get_texture(k)
				if t: texs[t] = true
		elif m is ShaderMaterial and m.shader:
			for u in m.shader.get_shader_uniform_list():
				var t = m.get_shader_parameter(u.name)
				if t is Texture2D: texs[t] = true
	var rows: Array = []
	var tot := 0
	for t: Texture2D in texs:
		var w := t.get_width(); var h := t.get_height()
		var f := Image.FORMAT_DXT5
		if t is CompressedTexture2D: f = (t as CompressedTexture2D).get_format()
		elif t is ImageTexture: f = (t as ImageTexture).get_format()
		var bpp := 1.0
		match f:
			Image.FORMAT_DXT1, Image.FORMAT_RGTC_R, Image.FORMAT_ETC2_RGB8: bpp = 0.5
			Image.FORMAT_RGBA8: bpp = 4.0
			Image.FORMAT_RGB8: bpp = 4.0
			Image.FORMAT_RGBAH: bpp = 8.0
			Image.FORMAT_RGBH, Image.FORMAT_RGBE9995: bpp = 8.0 if f == Image.FORMAT_RGBH else 4.0
			Image.FORMAT_L8, Image.FORMAT_R8: bpp = 1.0
		var b := int(w * h * bpp * 4.0 / 3.0)
		tot += b
		rows.append([b, "%dx%d f%d %s" % [w, h, f, t.resource_path if t.resource_path != "" else t.get_class()]])
	rows.sort_custom(func(x, y): return x[0] > y[0])
	print("TEXMEM %d matériaux · %d textures · %d Mo" % [mats.size(), rows.size(), tot >> 20])
	for r in rows.slice(0, 200):
		print("TEXMEM %6d Ko %s" % [r[0] >> 10, r[1]])


## --tris : quels modèles pèsent le plus en triangles dans toute la carte (instances × triangles)
func _tris() -> void:
	var cache := {}
	var by := {}
	# --tris-at=x,z,cap : seulement ce qui est dans le champ de vision (75°, yeux à 1,65 m) et à portée d'affichage
	var view: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tris-at="):
			var f := a.trim_prefix("--tris-at=").split(",")
			var cm := Camera3D.new()
			add_child(cm)
			cm.fov = 75.0
			cm.far = 600.0
			cm.global_transform = Transform3D(Basis(Vector3.UP, float(f[2])), Vector3(float(f[0]), 1.65, float(f[1])))
			view = [cm.get_frustum(), cm.global_position]
	var stack: Array = [get_tree().root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		var mesh: Mesh = null
		var count := 1
		if n is MeshInstance3D: mesh = n.mesh
		elif n is MultiMeshInstance3D and n.multimesh:
			mesh = n.multimesh.mesh; count = n.multimesh.instance_count
		if mesh == null or not n.is_visible_in_tree(): continue
		if not view.is_empty():
			var gi := n as GeometryInstance3D
			var wb: AABB = gi.global_transform * gi.get_aabb()
			var d := wb.get_center().distance_to(view[1])
			if gi.visibility_range_end > 0.0 and d > gi.visibility_range_end + wb.size.length() * 0.5: continue
			var inside := true
			for pl: Plane in view[0]:
				var far_pt := Vector3(wb.end.x if pl.normal.x < 0 else wb.position.x, wb.end.y if pl.normal.y < 0 else wb.position.y, wb.end.z if pl.normal.z < 0 else wb.position.z)
				if pl.is_point_over(far_pt): inside = false
			if not inside: continue
		var tri := 0
		if view.is_empty():
			if not cache.has(mesh): cache[mesh] = mesh.get_faces().size() / 3
			tri = cache[mesh]
		else:
			# la version simplifiée (LOD) que le moteur choisirait : erreur < 1 pixel sur 1920 (HAUTE, ULTRA)
			var gi2 := n as GeometryInstance3D
			var wb2: AABB = gi2.global_transform * gi2.get_aabb()
			var cp: Vector3 = view[1].clamp(wb2.position, wb2.end)
			var dist := maxf(0.1, cp.distance_to(view[1]))
			var sc: float = gi2.global_transform.basis.get_scale().abs().x
			for si in mesh.get_surface_count():
				var d: Dictionary = RenderingServer.mesh_get_surface(mesh.get_rid(), si)
				var t: int = int(d.get("index_count", 0)) / 3 if d.get("index_count", 0) > 0 else int(d.get("vertex_count", 0)) / 3
				for e in d.get("lods", []):
					if float(e.edge_length) * sc / (dist * 2.70) * 1920.0 > 1.0: break
					t = (e.index_data as PackedByteArray).size() / 12
				tri += t
		var key := ""
		var a: Node = n
		while a and key == "" and a != self:
			if a.scene_file_path != "": key = a.scene_file_path.get_file()
			a = a.get_parent()
		if key == "":
			var pth := str(n.get_path()).split("/")
			key = "/".join(pth.slice(2, mini(pth.size(), 5)))
		var e: Dictionary = by.get(key, {"tri": 0, "n": 0, "vr": 0.0})
		e.tri += tri * count; e.n += count
		e.vr = maxf(e.vr, (n as GeometryInstance3D).visibility_range_end)
		by[key] = e
	var keys := by.keys()
	keys.sort_custom(func(x, y): return by[x].tri > by[y].tri)
	var tot := 0
	for k in keys: tot += by[k].tri
	print("TRIS total %d" % tot)
	for k in keys.slice(0, 45):
		print("TRIS %9d  x%-5d vr %5.0f  %s" % [by[k].tri, by[k].n, by[k].vr, k])

## H1 : les portes s'ouvrent sans argent. Badge sur le technicien du sas, code dans un casier des galeries,
## pied-de-biche dans une caisse ; l'objectif de la radio suit ce qu'on a.
func _check_acces() -> void:
	var A = G.acces
	var m0: String = G.mode
	var door := func(id: String): return G.D.DOORS.filter(func(d): return d.id == id)[0]
	var spot := func(id: String): return G.fouille.spots.filter(func(s): return s.id == id)[0]
	var bb := RegEx.create_from_string("\\[[^\\]]*\\]")
	var txt := func(it) -> String: return bb.sub(String(it.text.call()), "", true) if it != null else "(rien)"
	var obj0: String = G.radio.steps[0].obj.call()
	var no_badge: String = txt.call(A.door_it(door.call("d1")))
	G.fouille.search(spot.call("sas_technicien"))
	var obj1: String = G.radio.steps[0].obj.call()
	var it = A.door_it(door.call("d1"))
	var with_badge: String = txt.call(it)
	it.use.call()
	var no_code: String = txt.call(A.door_it(door.call("d2")))
	G.fouille.search(spot.call("gal_casier"))
	var paper: bool = G.docs.reading != null and G.acces.fill(String(G.docs.reading.texte)).contains(A.code("labo"))
	G.docs.close()
	var with_code: String = txt.call(A.door_it(door.call("d2")))
	A.door_it(door.call("d2")).use.call()
	G.fouille.search(spot.call("gal_caisse"))
	var force = A.door_it(door.call("p3"))
	print("CHECK accès : objectif « %s » → « %s » · sans badge « %s » · avec « %s » · galeries %s · sans code « %s » · pense-bête avec le code %s %s · « %s » · labo %s · pied-de-biche %s, maintenir %.1f s · panneaux %s" % [
		obj0, obj1, no_badge, with_badge, G.shop.zone_open("galeries"), no_code, A.code("labo"), paper, with_code,
		G.shop.zone_open("labo"), A.has("pied_de_biche"), float(force.get("hold", 0.0)),
		G.D.DOORS.map(func(d): return d.id + " " + A.sign(d))])
	G.fouille.reset(); G.docs.reset(); A.reset(); G.shop.reset()
	G.mode = m0

## H3 : plus de caisse mystère ; armes à côté des corps, caches cadenassées, échange quand on a les mains pleines.
func _check_caches() -> void:
	var C = G.caches
	var P = G.player
	var g0: Array = P.guns.duplicate(true); var c0: int = P.cur
	var spot := func(id: String): return G.fouille.spots.filter(func(s): return s.id == id)[0]
	var gun := func(k: String): return C.guns.filter(func(e): return e.key == k)[0]
	var shown: int = C.guns.filter(func(e): return e.shown).size()
	C.take(gun.call("gal_soldat"))
	var two: Array = P.guns.map(func(g): return g.id)
	C.take(gun.call("tech_soldat"))
	var swapped: Array = P.guns.map(func(g): return g.id)
	var drop: Array = C.guns.filter(func(e): return e.key == "pose" and not e.taken).map(func(e): return e.id)
	var lk_before: bool = C.locked("forte_caisse")
	var fc: Dictionary = spot.call("forte_caisse")
	P.x = fc.front.x; P.z = fc.front.y
	var it = C.interact()
	var cut_txt: String = String(it.text.call()) if it != null else "(rien)"
	C._cut("forte_caisse")
	var in_crate: bool = gun.call("forte_caisse").shown
	G.fouille.search(fc)
	var st: Dictionary = C.state()
	print("CHECK caches : %d armes au sol, %d caisses, %d cadenas · prises %s puis mains pleines %s, posée %s · cadenas %s « %s » · après fouille arme visible %s → %s · état %s · armes retirées absentes %s" % [
		shown, C.CRATES.size(), C.locks.size(), two, swapped, drop, lk_before, cut_txt, in_crate, gun.call("forte_caisse").shown, st,
		not (G.WEAPONS.has("m134") or G.WEAPONS.has("fulg") or G.WEAPONS.has("souffleur"))])
	C.reset(); G.fouille.reset()
	P.guns = g0; P.cur = c0

## H2 : plus de Z-Dollars ; ce qu'on trouve se troque avec le survivant du gymnase.
func _check_troc() -> void:
	var T = G.troc
	var P = G.player
	var g0: Array = P.guns.duplicate(true)
	var found := [T.find("commode"), T.find("casier"), T.find("trousse")]
	T.biens = {"conserve": 3, "cigarettes": 1, "alcool": 0}
	var a0: Dictionary = P.ammo.duplicate()
	P.ammo = {}
	var r0: int = G.weapons.loose("9mm")
	var ok0: bool = T.trade("gymnase", 0)
	var r1: int = G.weapons.loose("9mm")
	var no: bool = T.trade("gymnase", 2)            # alcool + conserve : il manque l'alcool
	var m0: String = G.mode
	G.mode = "play"
	open_troc("gymnase")
	var cards: int = hud.troc_grid.get_child_count()
	var shown: bool = hud.screens.troc.visible
	close_troc()
	print("CHECK troc : trouvés %s · 2 conserves → munitions %s (9 mm dans le sac %d → %d), reste %s · sans alcool refusé %s · écran %s, %d offres, refermé %s · Z-Dollars retirés %s" % [
		found, ok0, r0, r1, T.biens, not no, shown, cards, G.mode == "play", not ("points" in P)])
	G.mode = m0
	T.reset(); P.guns = g0; P.ammo = a0

## H4 : le sac de 6 × 4 cases, 2 armes longues et 1 arme de poing.
func _check_sac() -> void:
	var S = G.sac
	var P = G.player
	var g0: Array = P.guns.duplicate(true); var c0: int = P.cur; var m0: int = P.meds; var j0: Array = P.jets.duplicate()
	var a0: Dictionary = P.ammo.duplicate()
	P.meds = 10; P.jets = ["bouteille", "bouteille"]; G.troc.biens = {}; P.ammo = {}
	var full_cells: int = S.cells_used()
	var room_full: bool = S.room("brique")
	var med_ok: bool = G.loot._take("med")
	S.drop("trousse")
	var after: bool = S.room("brique")
	var it = S.interact()
	var pick_txt: String = String(it.text.call()) if it != null else "(rien)"
	if it != null: it.use.call()
	var back: int = P.meds
	P.guns = [G.weapons.new_gun("xd")]; P.cur = 0
	var r_pistol: int = G.weapons.replaced("deagle")
	G.weapons.take_gun("m4a1"); G.weapons.take_gun("ak74")
	var three: Array = P.guns.map(func(g): return g.id)
	P.cur = 1
	var r_long: int = G.weapons.replaced("spas12")
	G.weapons.take_gun("spas12")
	var after_long: Array = P.guns.map(func(g): return g.id)
	G.mode = "play"
	open_sac()
	var shown: bool = hud.screens.sac.visible
	var drops: int = hud.sac_scr.panels.size()
	close_sac()
	print("CHECK sac : %d/24 cases pleines, place pour une brique %s, trousse refusée %s · après en avoir jeté une %s · « %s » → trousses %d · arme de poing remplacée à %d · 3 armes %s · arme longue remplacée à %d → %s · écran %s (%d cadres)" % [
		full_cells, room_full, not med_ok, after, pick_txt, back, r_pistol, three, r_long, after_long, shown, drops])
	S.reset(); G.troc.reset()
	P.guns = g0; P.cur = c0; P.meds = m0; P.jets = j0; P.ammo = a0

## H5 : chargeurs comptés, calibres dans le sac, garnir, fusil à pompe, enrayement, entretien, bâton.
func _check_armes() -> void:
	var Wp = G.weapons
	var P = G.player
	var g0: Array = P.guns.duplicate(true); var c0: int = P.cur; var a0: Dictionary = P.ammo.duplicate()
	var m0: int = P.meds; var j0: Array = P.jets.duplicate()
	P.meds = 0; P.jets = []; G.troc.biens = {}
	# recharger avec un chargeur entamé : il tombe par terre ; on le ramasse
	P.guns = [Wp.new_gun("m4a1", 12, [30, 0])]; P.cur = 0; P.reload = 0.0; P.swap = 0.0
	P.ammo = {"556": 40}
	var g: Dictionary = P.gun()
	Wp.start_reload()
	var started: bool = P.reload > 0.0
	P.reload = 0.0; Wp._end_reload(g, G.WEAPONS.m4a1)
	var after := "%d | %s | par terre %s" % [g.mag, g.mags, Wp.drops.map(func(e): return e.n)]
	var it = Wp.mag_interact()
	var txt: String = String(it.text.call()) if it != null else "(rien)"
	if it != null: it.use.call()
	var picked := "%s · par terre %d" % [g.mags, Wp.drops.size()]
	# R tenu : garnir (le plus plein d'abord), une cartouche à la fois
	Wp.garnit = true
	var steps := 0
	while Wp.garnit and steps < 200:
		Wp._garnish(Wp.GARNIR + 0.001, g); steps += 1
	var garn := "%s · en vrac %d · %d cartouches glissées" % [g.mags, Wp.loose("556"), steps - 1]
	# fusil à pompe : cartouche par cartouche depuis le sac
	P.guns = [Wp.new_gun("spas12", 2)]; P.ammo = {"12": 3}
	g = P.gun()
	Wp.start_reload()
	var dur: float = P.reload
	P.reload = 0.0; Wp._end_reload(g, G.WEAPONS.spas12)
	var tube := "%d cartouches, sac %d, %.1f s" % [g.mag, Wp.loose("12"), dur]
	# enrayement : neuve contre usée
	var jams := []
	for wr in [0.0, 1.0]:
		var n := 0
		for k in 20000:
			var gg: Dictionary = Wp.new_gun("m4a1", 30, [], wr)
			Wp.wear_shot(G.WEAPONS.m4a1, gg)
			if gg.jam: n += 1
		jams.append("%.2f %%" % (n / 200.0))
	P.guns = [Wp.new_gun("m4a1", 20, [30], 0.9)]; g = P.gun(); g.jam = true
	Wp.start_reload()
	var jk: String = Wp._rel_kind
	P.reload = 0.0; Wp._end_reload(g, G.WEAPONS.m4a1)
	var cleared := "%s → enrayée %s, %d cartouches" % [jk, g.jam, g.mag]
	G.troc.biens = {"entretien": 1}
	var mt: bool = Wp.maintain(0)
	var kept := "%s → état %d %%, kits %d" % [mt, roundi(100.0 * (1.0 - g.wear)), G.troc.count("entretien")]
	# le sac : boîtes par calibre
	G.troc.biens = {}
	P.ammo = {"9mm": 120}
	var boxes: int = G.sac.contents().count("mun_9mm")
	var room: int = G.sac.ammo_room("9mm")
	var out: int = G.sac.take_out("mun_9mm")
	G.sac.put_in("mun_9mm", out)
	G.sac.drop("mun_9mm")
	var it2 = G.sac.interact()
	var t2: String = String(it2.text.call()) if it2 != null else "(rien)"
	if it2 != null: it2.use.call()
	var sac_rt := "%d boîtes, place %d, boîte entamée %d, jetée puis reprise « %s » → %d" % [boxes, room, out, t2, Wp.loose("9mm")]
	# butin : une boîte du calibre porté
	P.guns = [Wp.new_gun("ak74")]; P.ammo = {}
	var lt: bool = G.loot._take("ammo")
	var loot := "%s → %s" % [lt, P.ammo]
	# le bâton : accumulateur usé, recharge à l'établi
	P.guns = [Wp.new_gun("baton", 1, [], 0.8)]; g = P.gun()
	var cp: int = Wp.cap(g)
	var rc: bool = Wp.recharge_energy()
	var bat := "plafond %d, rechargé %s → %d" % [cp, rc, g.mag]
	print("CHECK armes : recharger %s → %s · « %s » → %s · garnir %s · pompe %s · enrayement neuve %s, usée %s · désenrayer %s · entretien %s · sac %s · butin %s · bâton %s" % [
		started, after, txt, picked, garn, tube, jams[0], jams[1], cleared, kept, sac_rt, loot, bat])
	Wp.reset_drops(); G.sac.reset(); G.troc.reset()
	P.guns = g0; P.cur = c0; P.ammo = a0; P.meds = m0; P.jets = j0; P.reload = 0.0

## H6 : plaies, jambe, morsure, soins ; plus de vie qui remonte seule.
func _check_bless() -> void:
	var B = G.bless
	var P = G.player
	var m0: String = G.mode; var hp0: float = P.hp; var meds0: int = P.meds
	G.mode = "play"
	B.reset(); P.hp = 100.0; P.alive = true
	B.on_hit(null, {"bleed": true, "bite": false, "leg": false})
	B.on_hit(null, {"bleed": true, "bite": false, "leg": false})
	for i in 100: B.tick(0.1)
	var lost: float = 100.0 - P.hp
	B.items = {"bandage": 1, "attelle": 1, "dose": 2}
	var band: bool = B.use("bandage")
	var band2: bool = B.use("bandage")
	var after_b: int = B.bleed
	P.meds = 1; P.hp = 60.0; P.heal_left = 0.0
	var med: bool = P.use_med()
	var bleed_med: int = B.bleed
	B.on_hit(null, {"bleed": false, "bite": false, "leg": true})
	var k_leg: float = B.speed_k(); var run_leg: bool = B.can_sprint()
	B.use("attelle")
	var k_sp: float = B.speed_k()
	B.on_hit(null, {"bleed": false, "bite": true, "leg": false})
	for i in 3600: B.tick(0.1)                    # 6 min
	var inf3: float = B.infect
	B.use("dose")
	var inf_d: float = B.infect
	for i in 600: B.tick(0.1)                     # 1 min : retenue
	var held: bool = absf(B.infect - inf_d) < 0.01
	var st: Dictionary = B.state()
	B.reset(); B.restore(st)
	var rt: bool = B.bite and absf(B.infect - inf_d) < 0.01 and B.leg == 2
	# dans le sac : place prise
	G.troc.biens = {}
	var in_sac: int = G.sac.contents().count("dose")
	# la vie ne remonte plus seule
	var no_regen: bool = not FileAccess.get_file_as_string("res://scripts/player.gd").contains("m.regen * dt")
	print("CHECK blessures : 2 plaies, 10 s → %.1f pv perdus · bandage %s %s → plaies %d · trousse %s → plaies %d · jambe vitesse %.2f course %s · attelle %.2f · morsure 6 min → %.1f %% · dose → %.1f %%, retenue 1 min %s · sauvegarde %s · doses dans le sac %d · plus de vie qui remonte seule %s · état « %s »" % [
		lost, band, band2, after_b, med, bleed_med, k_leg, run_leg, k_sp, inf3, inf_d, held, rt, in_sac, no_regen, B.status()])
	B.reset(); G.mode = m0; P.hp = hp0; P.meds = meds0; P.heal_left = 0.0

## H7 : refuges (lits, radio du camp), seuls endroits où l'on sauvegarde.
func _check_refuges() -> void:
	var R = G.refuges
	var P = G.player
	var m0: String = G.mode; var d0: bool = G.demo; var x0: float = P.x; var z0: float = P.z
	G.mode = "play"; G.demo = false
	var built: Array = R.spots.map(func(r): return r.id)
	var r0 = R.at("forte")
	P.x = r0.p.x + 1.2; P.z = r0.p.z
	var it = R.interact()
	var txt: String = String(it.text.call()) if it != null else "(rien)"
	var zb = spawn_front(4.0, 0.0)
	var risky: bool = R.danger()
	var it2 = R.interact()
	var txt2: String = String(it2.text.call()) if it2 != null else "(rien)"
	clear_zombies()
	var had: bool = G.sauve.exists()
	var ok: bool = R.rest(r0)
	var d = G.sauve._read()
	var v: int = int(d.get("v", 0)) if d != null else -1
	var ref: String = String(d.get("refuge", "")) if d != null else ""
	var auto: bool = FileAccess.get_file_as_string("res://scripts/radio.gd").contains("G.sauve.write")
	var paused: bool = hud.save_b.disabled if hud.save_b else false
	print("CHECK refuges : %s · « %s » · zombie près %s « %s » · dormir %s (sauvegarde v%d, refuge %s) · écriture aux étapes %s · bouton de la pause désactivé %s" % [
		built, txt, risky, txt2, ok, v, ref, auto, paused])
	if not had: G.sauve.erase()
	G.mode = m0; G.demo = d0; P.x = x0; P.z = z0
	R.reset()

func _check() -> void:
	Precharge.write()                    # E4 : ce que la construction a chargé, dans l'ordre (data/precharge.json)
	_check_acces()
	_check_caches()
	_check_troc()
	_check_sac()
	_check_armes()
	_check_bless()
	_check_refuges()
	G.quest.power_now()
	_open_doors()
	G.act2.done_now()
	for d in G.D.DOORS:
		if d.id == "portail" and not d.open: G.shop.open_door(d)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--grille="):
			# plan vu de dessus (1 pixel = 1 m) : murs, obstacles, grillage, pièces couvertes, sol libre
			var img := Image.create(Grid.NX, Grid.NZ, false, Image.FORMAT_RGB8)
			for j in Grid.NZ:
				for i in Grid.NX:
					var c := Grid.idx(i, j)
					var col := Color(0.16, 0.17, 0.16)
					if Grid.fence[c] == 1: col = Color(0.95, 0.75, 0.2)
					elif Grid.solid[c] >= 2.5: col = Color(0.05, 0.05, 0.06)
					elif Grid.solid[c] > 0.0: col = Color(0.45, 0.33, 0.25)
					elif Grid.ceil[c] > 0.0: col = Color(0.5, 0.55, 0.6)
					else: col = Color(0.72, 0.72, 0.68)
					img.set_pixel(i, j, col)
			img.save_png(a.substr(9))
			print("GRILLE %d × %d depuis (%d, %d)" % [Grid.NX, Grid.NZ, Grid.OX, Grid.OZ])
	# toutes les cases qu'on atteint à pied depuis le sas, puis depuis la sortie du métro derrière le barrage
	var flood := func(from: Vector2) -> Dictionary:
		var got := {}
		var q := [Grid.cell_at(from.x, from.y)]
		got[q[0]] = true
		var h := 0
		while h < q.size():
			var c: int = q[h]; h += 1
			var i := c % Grid.NX
			var j := c / Grid.NX
			for e in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
				var n := Grid.idx(i + e[0], j + e[1])
				if n >= 0 and not got.has(n) and Grid.walkable(n):
					got[n] = true
					q.append(n)
		return got
	var seen: Dictionary = flood.call(Vector2(G.D.START.x, G.D.START.z))
	var camp: Dictionary = flood.call(Vector2(35.0, 126.5))
	var near := func(x: float, z: float, from := seen) -> float:
		var best := 99.0
		for dz in range(-3, 4):
			for dx in range(-3, 4):
				var c := Grid.cell_at(x + dx, z + dz)
				if c >= 0 and from.has(c):
					best = minf(best, Vector2(Grid.OX + c % Grid.NX + 0.5 - x, Grid.OZ + c / Grid.NX + 0.5 - z).length())
		return best
	print("CHECK cases atteintes : %d" % seen.size())
	for m in G.act2.MANHOLES:
		print("CHECK égout (%d, %d) : %.2f m" % [m[0], m[1], near.call(m[0] + 0.5, m[1] + 0.5)])
	for v in G.act2.valves:
		print("CHECK vanne %d : %.2f m" % [v.at.x, near.call(v.at.x, v.at.y)])
	print("CHECK ville : %.2f m · salle des machines : %.2f m" % [near.call(28.0, 22.0), near.call(28.0, 13.5)])
	# étape 14 bis f : chaque objet de quête se rejoint à pied (le barrage est fermé : le camp seulement par le métro)
	var Qt = G.quetes
	for p in [["clé réserve", Qt.RESERVE], ["stabilisant", Vector2(Qt.STAB.x, Qt.STAB.z)], ["machine", Vector2(Qt.MACHINE.x - 0.8, Qt.MACHINE.z)],
			["plan", Vector2(Qt.PLAN.x, Qt.PLAN.z)], ["plaque", Qt.MANHOLE], ["armurerie", Qt.ARMORY], ["gymnase", Qt.GYM],
			["jerrican", Vector2(Qt.JERRY.x, Qt.JERRY.z)], ["groupe électrogène", Qt.GENE], ["sas du camp", G.campagne.HATCH],
			["zone d'atterrissage", G.extraction.LZ]]:
		print("CHECK quête %s : %.2f m · depuis le métro : %.2f m" % [p[0], near.call(p[1].x, p[1].y), near.call(p[1].x, p[1].y, camp)])
	var lz: Vector2 = G.extraction.LZ
	var busy := 0
	for dz in range(-8, 9):
		for dx in range(-8, 9):
			if dx * dx + dz * dz > 64: continue
			var c := Grid.cell_at(lz.x + dx, lz.y + dz)
			if c < 0 or not Grid.walkable(c): busy += 1
	print("CHECK zone d'atterrissage : %d cases prises dans 8 m" % busy)
	# la longueur du chemin principal à pied (pour estimer la durée d'une partie : marche à 4,2 m/s)
	G.batiments.open_lock("RÉSERVE", true)
	var legs := [["sas → portail", Vector2(G.D.START.x, G.D.START.z), Vector2(28.0, 22.0)], ["portail → maison", Vector2(28.0, 23.5), Vector2(68.0, 71.0)],
		["maison → pharmacie (réserve)", Vector2(68.0, 71.0), Vector2(Qt.STAB.x, Qt.STAB.z + 0.9)], ["pharmacie → quai de l'hôpital", Vector2(Qt.STAB.x, Qt.STAB.z + 0.9), Qt.DOCK],
		["quai → machine", Qt.DOCK, Vector2(Qt.MACHINE.x - 0.8, Qt.MACHINE.z)], ["machine → plan du commissariat", Vector2(Qt.MACHINE.x - 0.8, Qt.MACHINE.z), Vector2(Qt.PLAN.x + 0.3, Qt.PLAN.z - 1.0)],
		["plan → plaque", Vector2(Qt.PLAN.x + 0.3, Qt.PLAN.z - 1.0), Qt.MANHOLE], ["regard → mur cassé", Vector2(-16.5, 4.9), Vector2(-65.0, -44.0)],
		["mur cassé → escalier", Vector2(-65.0, -44.0), Vector2(-46.5, -59.5)], ["bouche de métro → sas du camp", Vector2(35.0, 126.5), G.campagne.HATCH]]
	# distance à pied sans la limite de 65 m du champ des zombies : parcours en largeur (8 voisins, coins non coupés)
	var steps := func(a: Vector2, b: Vector2) -> float:
		var s0 := Grid.cell_at(a.x, a.y)
		var goal := Grid.cell_at(b.x, b.y)
		var dd := {s0: 0}
		var q := [s0]
		var h := 0
		while h < q.size():
			var c: int = q[h]; h += 1
			if c == goal: return dd[c] * 1.08
			var i := c % Grid.NX
			var j := c / Grid.NX
			for e in Grid.N8:
				var n := Grid.idx(i + e[0], j + e[1])
				if n < 0 or dd.has(n) or not Grid.walkable(n): continue
				if e[0] != 0 and e[1] != 0 and (not Grid.walkable(Grid.idx(i + e[0], j)) or not Grid.walkable(Grid.idx(i, j + e[1]))): continue
				dd[n] = dd[c] + 1
				q.append(n)
		return -1.0
	var total := 0.0
	for lg in legs:
		var wd: float = steps.call(lg[1], lg[2])
		total += maxf(0.0, wd)
		print("CHECK trajet %s : %.0f m" % [lg[0], wd])
	print("CHECK chemin principal à pied : %.0f m · %.1f min de marche pure" % [total, total / 4.2 / 60.0])
	# le catalogue des modèles (data/assets.json) : chaque fichier existe, chaque id demandé est connu
	var absents := Cat.ids().filter(func(k): return not Cat.has(k) and not Cat.QUARANTAINE.has(k))
	print("CHECK catalogue : %d modèles · fichiers absents %s · ids inconnus demandés %s · en quarantaine %s" % [Cat.ids().size(), absents, Cat.missing, Cat.QUARANTAINE])
	# E2 : un zombie perdu (hors du champ de marche) est replacé hors de vue, à portée de marche du joueur
	var P2 = G.player
	P2.x = 28.0; P2.z = 30.0; P2.yaw = 0.0
	Grid.flow_now(P2.x, P2.z)
	var far := Vector2.ZERO
	for c in range(0, Grid.NX * Grid.NZ, 7):
		if Grid.dist[c] < 0 and Grid.walkable(c) and Grid.zone_of[c] == "ville":
			far = Vector2(Grid.OX + c % Grid.NX + 0.5, Grid.OZ + c / Grid.NX + 0.5)
			if far.distance_to(Vector2(P2.x, P2.z)) > 80.0: break
	var m2 := G.md()
	var lost_z = G.director.spawn(far.x, far.y, G.director.zombie_stats(G.director.curves(4.0, m2), m2))
	lost_z.state = "chase"
	var wd0 := Grid.walk_dist(lost_z.x, lost_z.z)
	for k in 160: lost_z.tick(0.05, true)
	print("CHECK zombie perdu : %.0f m à vol d'oiseau, marche %.0f → %.0f m · replacé %d" % [far.distance_to(Vector2(P2.x, P2.z)), wd0, Grid.walk_dist(lost_z.x, lost_z.z), G.director.relocated])
	# E1 : les bornes d'interphone (une par lieu d'étape) ; l'écoute donne le message de l'étape en cours
	var bl := []
	for b in G.inter.bornes: bl.append("(%.0f, %.0f) %s" % [b.p.x, b.p.z, b.zone])
	var lost_at := []
	for a in G.inter._anchors():
		var has_b := false
		for b in G.inter.bornes: if Vector2(b.p.x, b.p.z).distance_to(a) < 8.0: has_b = true
		if not has_b: lost_at.append(a)
	if G.inter.bornes.size() > 0:
		G.inter.listen(G.inter.bornes[0])
	print("CHECK interphones : %d bornes · lieux sans borne %s · message « %s » · plan %s · %s" % [G.inter.bornes.size(), lost_at, G.radio.last_id, G.inter.panel.visible, bl])
	# E3 : les petits objets isolés se heurtent comme un cercle (plus toute leur case de 1 m)
	var near_post := -1.0
	if not Grid.post.is_empty():
		var q: Vector3 = Grid.post.values()[0]
		var pq := Grid.collide(Vector2(q.x + 0.2, q.y), 0.36)
		near_post = pq.distance_to(Vector2(q.x, q.y))
	print("CHECK obstacles ronds : %d · le joueur s'arrête à %.2f m du centre (avant : jusqu'à 0,86 m de la case)" % [Grid.post.size(), near_post])
	G.radio.skip(); G.inter.reset()
	clear_zombies()
	var sans := Mat.names().filter(func(n): return not ResourceLoader.exists(Mat.file(n)))
	var muets := []                              # la version 12 est partie sans aucun son : plus jamais
	for n in ["zdie", "zrun", "zatk", "groan", "step", "flesh", "flesh_head", "tranche", "arrache", "tronco_demarre", "tronco_ralenti", "tronco_fond", "tronco_coupe",
			"golf_ping", "poele_gong", "amb_bunker", "amb_wind", "title", "tension", "helico", "thunder", "door", "clunk", "heart", "pickup", "mag_in", "ui_ok", "goutte"]:
		if not Sfx.groups.has(n): muets.append(n)
	for id in ["xd", "m4a1", "ak74", "spas12", "sniper", "deagle", "m134", "saiga", "scorpion"]:
		if not Sfx.groups.has("shot_" + id): muets.append("shot_" + id)
	for id in G.melee.ARMES:
		if not Sfx.groups.has(G.melee.ARMES[id].son): muets.append(G.melee.ARMES[id].son)
	print("CHECK sons : %d familles · manquants %s" % [Sfx.groups.size(), muets])
	print("CHECK matières : %d dans la bibliothèque · fichiers absents %s · noms inconnus demandés %s" % [Mat.names().size(), sans, Mat.missing])
	G.batiments.reset()


# ------------------------------------------------------------------ captures d'essai (--tour=prefixe)
func _snap(nm: String, frames: int) -> void:
	for i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(tour + "_" + nm + ".png")
	print("MEMOIRE %s : textures %.0f Mo · tampons %.0f Mo · vidéo %.0f Mo · statique %.0f Mo" % [nm, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1e6, Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1e6, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1e6, Performance.get_monitor(Performance.MEMORY_STATIC) / 1e6])
	print("capture ", nm, " ", Engine.get_frames_per_second(), " i/s · mémoire %d Mo · vidéo %d Mo · textures %d Mo" % [
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576,
		Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576])

## Contrôle des mires : les sommets de l'arme calculés ici (peau), en points jaunes par-dessus l'arme dessinée.
func _nuage(id: String, nm: String) -> void:
	var vm: Dictionary = G.weapons.vm_model(id)
	var sc0: Node3D = vm.sc
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_POINTS)
	for mi in sc0.find_children("*", "MeshInstance3D", true, false):
		if not mi.visible or mi.mesh == null: continue
		var vs: PackedVector3Array = G.weapons._posed_vertices(mi)
		for vi in range(0, vs.size(), 3): im.surface_add_vertex(mi.global_transform * vs[vi])
	im.surface_end()
	var cl := MeshInstance3D.new(); cl.mesh = im
	var cmat := StandardMaterial3D.new(); cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; cmat.albedo_color = Color(1, 1, 0); cmat.no_depth_test = true
	G.weapons._vm_flags(cmat, vm.cfg.get("fov", 58.0)); cl.layers = 2
	cl.material_override = cmat
	add_child(cl)
	await _snap("arme_%s_nuage_%s" % [id, nm], 1)
	cl.queue_free()

## R1 · audit de la charte réaliste : dans toute la scène construite, ce qui est encore un pavé (forme simple de
## Godot : boîte, cylindre, sphère… qui n'est pas une dalle plate texturée) et ce qui est encore une couleur unie
## (matière sans image, ni voyant ni écran). Rangé par partie du jeu (le nœud sous main = le script qui l'a fait).
## But : 0 et 0 à la fin de R5. `--audit` (sans image) ou `--only=audit` ; résultat aussi dans user://audit.json.
func audit() -> Dictionary:
	var parts := {}
	var tops := get_children()
	for top in tops:
		var row := {"maillages": 0, "modeles": 0, "blocs": 0, "paves": 0, "unies": 0, "detail": {}, "ud": {}}
		for n in top.find_children("*", "GeometryInstance3D", true, false) + ([top] if top is GeometryInstance3D else []):
			if n is Label3D or n is GPUParticles3D or n is CPUParticles3D: continue
			var mesh: Mesh = null
			var k := 1
			if n is MeshInstance3D: mesh = n.mesh
			elif n is MultiMeshInstance3D and n.multimesh:
				mesh = n.multimesh.mesh
				k = n.multimesh.visible_instance_count if n.multimesh.visible_instance_count >= 0 else n.multimesh.instance_count
			if mesh == null or k <= 0: continue
			row.maillages += k
			var mats := []
			if n.material_override: mats.append(n.material_override)
			else:
				for i in mesh.get_surface_count():
					var m: Material = n.get_surface_override_material(i) if n is MeshInstance3D else null
					if m == null: m = mesh.surface_get_material(i)
					if m: mats.append(m)
			var textured := false
			var plain := false
			for m in mats:
				if m is StandardMaterial3D:
					var sm := m as StandardMaterial3D
					if sm.albedo_texture or sm.normal_texture: textured = true
					elif not sm.emission_enabled:
						plain = true
						var ck := "%s %s" % [n.name.left(14), sm.albedo_color.to_html(false)]
						row.ud[ck] = row.ud.get(ck, 0) + k
				else:
					textured = true            # shader : ville, sol, eau, ciel…
			if mesh is PrimitiveMesh:
				var flat := false
				var bb := mesh.get_aabb().size
				var lo := minf(bb.x, minf(bb.y, bb.z))
				var hi := maxf(bb.x, maxf(bb.y, bb.z))
				if mesh is PlaneMesh or mesh is QuadMesh or (hi > 0.0 and lo / hi < 0.08): flat = true
				if not (flat and textured):
					row.paves += k
					var key: String = mesh.get_class()
					row.detail[key] = row.detail.get(key, 0) + k
			elif mesh.resource_name == "bloc":
				row.blocs += k             # R5 a : pièce taillée (scripts/bloc.gd : chanfreins, UV en mètres)
			else:
				row.modeles += k
			if plain: row.unies += k
		if row.maillages > 0: parts[String(top.name)] = row
	var tot := {"maillages": 0, "modeles": 0, "blocs": 0, "paves": 0, "unies": 0}
	print("AUDIT partie · maillages · modèles · pièces taillées · pavés · couleurs unies · (formes)")
	var names := parts.keys()
	names.sort_custom(func(a, b): return parts[a].paves + parts[a].unies > parts[b].paves + parts[b].unies)
	for nm in names:
		var r: Dictionary = parts[nm]
		for kk in tot: tot[kk] += r[kk]
		print("AUDIT %-14s %6d %6d %6d %6d %6d  %s" % [nm, r.maillages, r.modeles, r.blocs, r.paves, r.unies, r.detail])
		var uk: Array = r.ud.keys()
		uk.sort_custom(func(x, y): return r.ud[x] > r.ud[y])
		if uk.size(): print("AUDIT   unies : ", ", ".join(uk.slice(0, 12).map(func(x): return "%s ×%d" % [x, r.ud[x]])))
	print("AUDIT TOTAL          %6d %6d %6d %6d %6d" % [tot.maillages, tot.modeles, tot.blocs, tot.paves, tot.unies])
	var f := FileAccess.open("user://audit.json", FileAccess.WRITE)
	if f: f.store_string(JSON.stringify({"parties": parts, "total": tot}, "\t"))
	return tot

func _want(only: String, k: String) -> bool:
	return only == "" or k in only.split(",")

func _tour() -> void:
	var only := ""
	var vues := ""                    # --vues=ville_portail,… : seulement ces vues de la ville (mémoire du rendu logiciel)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7)
		if a.begins_with("--vues="):
			vues = a.substr(7)
	var P = G.player
	if _want(only, "titre"):
		await _snap("titre", 40)
	start_game("normal", true)
	if only.split(",").has("audit"):
		audit()
	if _want(only, "sas"):
		await _snap("sas", 40)
	if _want(only, "sas2"):
		P.x = 9.0; P.z = 7.6; P.yaw = PI; P.pitch = -0.06
		await _snap("sas_sud", 40)
		P.x = 12.5; P.z = 9.5; P.yaw = PI / 4; P.pitch = 0.12
		await _snap("sas_coin", 30)
		P.x = 9.5; P.z = 11.5; P.yaw = 0.0; P.pitch = 0.0
	if only.contains("interphone"):     # E1 : la borne vue de près, puis son plan de zone après l'écoute
		G.cheat.noz = true
		_open_doors()
		var picks := [0]
		for k in G.inter.bornes.size():
			if G.inter.bornes[k].zone in ["ville", "egouts"] and picks.size() < 3 and (picks.size() == 1 or G.inter.bornes[k].zone != G.inter.bornes[picks[-1]].zone):
				picks.append(k)
		for k in picks:
			var b: Dictionary = G.inter.bornes[k]
			var f := Vector2(sin(b.yaw), cos(b.yaw))
			P.x = b.p.x + f.x * 1.3; P.z = b.p.z + f.y * 1.3; P.yaw = atan2(f.x, f.y); P.pitch = -0.12
			G.inter.reset()
			await _snap("interphone_%d" % k, 30)
			G.inter.listen(b)
			await _snap("interphone_%d_plan" % k, 20)
		G.radio.skip(); G.inter.reset()
		G.cheat.noz = false
	if only.contains("armes"):          # H5 : chargeurs comptés, chargeur entamé par terre, arme enrayée, sac et calibres
		G.cheat.noz = true
		var Wp = G.weapons
		Wp.take_gun("m4a1", Wp.new_gun("m4a1", 11, [30, 0], 0.42))
		P.cur = P.guns.size() - 1; P.swap = 0.0; P.swap_to = -1
		P.ammo = {"556": 45, "9mm": 60}
		G.troc.biens = {"entretien": 1, "conserve": 2}
		P.pitch = -0.05
		await _snap("armes_hud", 40)
		Wp.start_reload()
		for i in 400:
			if P.reload <= 0.0: break
			await get_tree().process_frame
		P.pitch = -1.05
		await _snap("armes_chargeur", 20)
		P.pitch = -0.05
		P.gun().jam = true
		await _snap("armes_enrayee", 10)
		P.gun().jam = false
		G.mode = "play"
		open_sac()
		await _snap("armes_sac", 8)
		close_sac()
		G.cheat.noz = false
	if only.contains("ref_"):           # H7 : ref_forte, ref_camp, ref_maison (une prise par lancement : mémoire)
		G.cheat.noz = true
		G.demo = false
		_open_doors()
		for id in ["forte", "camp", "maison"]:
			if not only.contains("ref_" + id): continue
			var r = G.refuges.at(id)
			if r == null: continue
			var off := Vector2(1.5, 0.0).rotated(-r.yaw) if r.kind != "radio" else Vector2(0.0, 1.3).rotated(-r.yaw)
			P.x = r.p.x + off.x; P.z = r.p.z + off.y
			P.yaw = atan2(P.x - r.p.x, P.z - r.p.z); P.pitch = -0.45 if r.kind != "radio" else -0.3
			await _snap("refuge_" + id, 40)
		G.cheat.noz = false
	if only.contains("blessures"):      # H6 : plaies, jambe, morsure : le bas de l'écran et la silhouette du sac
		G.cheat.noz = true
		G.bless.items = {"bandage": 2, "attelle": 1, "dose": 1}
		G.bless.on_hit(null, {"bleed": true, "bite": true, "leg": true})
		G.bless.on_hit(null, {"bleed": true, "bite": false, "leg": false})
		G.bless.infect = 37.0
		P.hp = 46.0
		await _snap("blessures_hud", 30)
		G.mode = "play"
		open_sac()
		var sb = hud.sac_scr
		for e in G.sac.layout():
			if e[0] == "attelle": sb.cursor = Vector2i(e[1], e[2])
		sb._select_cursor()
		await _snap("blessures_sac", 6)
		close_sac()
		G.bless.reset()
		G.cheat.noz = false
	if only.contains("sacinv"):         # H4 : l'écran du sac (grille 6 × 4, armes, ceinture)
		G.cheat.noz = true
		P.meds = 2; P.jets = ["bouteille", "brique"]
		G.troc.biens = {"conserve": 3, "cigarettes": 2, "alcool": 1, "antibio": 1}
		G.acces.items = {"badge_service": true, "pied_de_biche": true}
		G.weapons.take_gun("m4a1")
		G.mode = "play"
		open_sac()
		await _snap("sac_ecran", 8)
		var sc = hud.sac_scr
		sc.cursor = Vector2i(2, 0); sc._select_cursor()
		await _snap("sac_detail", 4)
		sc.cursor = Vector2i(0, 4); sc._select_cursor()
		await _snap("sac_arme", 4)
		sc.set_tab("carte")
		await _snap("sac_carte", 6)
		sc.set_tab("quetes")
		await _snap("sac_quetes", 6)
		sc.set_tab("inv"); sc.sel = null
		close_sac()
		G.cheat.noz = false
	if only.contains("troc"):           # H2 : le troc avec le survivant du gymnase, à travers la porte
		G.cheat.noz = true
		G.quetes.survivor = 1
		var gy: Vector2 = G.quetes.GYM
		var st := gy
		for k in 16:
			var q: Vector2 = gy + Vector2.from_angle(k * TAU / 16.0) * 1.1
			if Grid.walkable(Grid.cell_at(q.x, q.y)): st = q; break
		P.x = st.x; P.z = st.y; P.yaw = atan2(st.x - gy.x, st.y - gy.y); P.pitch = 0.0
		G.troc.biens = {"conserve": 3, "cigarettes": 2, "cafe": 1, "antibio": 1}
		await _snap("troc_porte", 30)
		G.mode = "play"
		open_troc("gymnase")
		await _snap("troc_ecran", 8)
		close_troc()
		G.cheat.noz = false
	if only.contains("acces"):          # H1 : lecteur de badge, technicien, pense-bête, digicode, porte à forcer
		G.cheat.noz = true
		var dr := func(id: String): return G.D.DOORS.filter(func(d): return d.id == id)[0]
		var sp := func(id: String): return G.fouille.spots.filter(func(s): return s.id == id)[0]
		P.x = 10.25; P.z = 1.1; P.yaw = 0.0; P.pitch = -0.15
		await _snap("acces_badge", 30)
		var t: Dictionary = sp.call("sas_technicien")
		P.x = t.front.x + 0.3; P.z = t.front.y + 1.6; P.yaw = 0.0; P.pitch = -0.55
		await _snap("acces_technicien", 20)
		G.fouille.search(t)
		G.shop.open_door(dr.call("d1")); G.acces._lit(dr.call("d1"))
		G.fouille.search(sp.call("gal_casier"))
		await _snap("acces_pensebete", 10)
		G.docs.close(); G.mode = "play"
		P.x = 33.0; P.z = -21.75; P.yaw = -PI / 2; P.pitch = -0.1
		await _snap("acces_digicode", 30)
		var gs: Dictionary = G.caches.guns.filter(func(e): return e.key == "gal_soldat")[0]
		P.x = gs.p.x + 1.2; P.z = gs.p.z + 1.2; P.yaw = atan2(1.0, 1.0); P.pitch = -0.6
		await _snap("caches_soldat", 20)
		G.shop.open_door(dr.call("d2"))
		G.acces.give("pied_de_biche")
		P.x = 48.0; P.z = -38.0; P.yaw = 0.0; P.pitch = 0.05
		await _snap("acces_couloir", 30)
		G.cheat.noz = false
	if _want(only, "zombies"):
		G.cheat.noz = true
		P.yaw = 0.0
		P.x = 9.5; P.z = 12.0
		_open_doors()
		G.weapons.take_gun("m4a1")
		for s in [[4.5, -0.8], [6.5, 1.2], [8.5, -1.5]]:
			spawn_front(s[0], s[1], "walk", 0.35)
		await _snap("zombies", 50)
		force_fire = true
		for i in 3:
			await get_tree().process_frame
		await _snap("tir", 1)
		force_fire = false
		clear_zombies()
	if only.contains("z3d"):           # zombies en modèle 3D : marche, coup, mort (pas dans les captures normales)
		G.cheat.noz = true
		G.cheat.god = true
		P.yaw = 0.0
		P.x = 9.5; P.z = 12.0; P.pitch = -0.05
		_open_doors()
		G.weapons.take_gun("m4a1")
		var zs := []
		zs.append(spawn_front(4.2, -0.9, "walk", 1.2, "soldat"))
		zs.append(spawn_front(4.6, 0.9, "walk", 0.8, "hazmat"))
		await _snap("z3d_marche", 60)
		for zb in zs:
			zb.x = P.x - sin(P.yaw) * 1.6 + cos(P.yaw) * (-0.6 if zb.type == "soldat" else 0.6)
			zb.z = P.z - cos(P.yaw) * 1.6
		await _snap("z3d_coup", 28)
		for zb in zs:
			zb.die(zb.type == "hazmat")
		await _snap("z3d_mort", 45)
		clear_zombies()
	if only.contains("zoo"):           # tous les zombies (modèles 3D) en rang face au joueur, puis de près
		G.cheat.noz = true
		G.cheat.god = true
		P.yaw = 0.0
		P.x = 9.5; P.z = 12.0; P.pitch = -0.03
		_open_doors()
		var types := ["civil", "femme", "blouse", "brute", "soldat", "hazmat", "costume", "ouvrier", "policier", "employee"]
		for i in types.size():
			spawn_front(6.6 + (i % 2) * 0.9, -4.7 + i * 1.05, "walk", 0.35, types[i])
		await _snap("zoo", 70)
		clear_zombies()
		var pres := types.slice(types.size() - 4)      # les 4 derniers venus, de près
		for i in 4:
			spawn_front(2.8 + i * 0.3, -1.3 + i * 0.85, "walk", 0.5, pres[i])
		await _snap("zoo_pres", 40)
		clear_zombies()
	if only.contains("armes"):         # armes en main : hanche, visée, tir, rechargement (--armes=xd,ak74…)
		G.cheat.noz = true
		G.cheat.god = true
		_open_doors()
		P.x = 9.5; P.z = 12.0; P.yaw = 0.0; P.pitch = -0.03
		var ids: Array = G.weapons.PACKS.keys()
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--armes="): ids = Array(a.substr(8).split(","))
		for id in ids:
			G.weapons.take_gun(id)
			await _snap("arme_%s_sortie" % id, 12)          # geste de sortie de l'arme, en cours
			await _snap("arme_%s_hanche" % id, 38)
			force_sprint = true                             # geste de course
			await _snap("arme_%s_course" % id, 24)
			force_sprint = false
			P.x = 9.5; P.z = 12.0
			for i in 20:
				await get_tree().process_frame
			if OS.get_cmdline_user_args().has("--nuage"): await _nuage(id, "hanche")
			force_ads = true
			await _snap("arme_%s_visee" % id, 30)
			var vm: Dictionary = G.weapons.vm_model(id)
			if vm.get("s_rear") != null:
				var cm: Camera3D = G.camera
				var sc0: Node3D = vm.sc
				print("MIRE %s · os : cran %s guidon %s · réglé : cran %s guidon %s · g %s" % [id,
					cm.to_local((vm.s_rear as Node3D).global_position), cm.to_local((vm.s_front as Node3D).global_position),
					cm.to_local(sc0.global_transform * (vm.cfg.rear as Vector3)), cm.to_local(sc0.global_transform * (vm.cfg.front as Vector3)),
					(vm.g as Node3D).transform.origin])
				if OS.get_cmdline_user_args().has("--nuage"): await _nuage(id, "visee")
				# contrôle : le haut du modèle, recalculé maintenant (peau calculée ici), dans le repère de la caméra
				var sm2: Dictionary = G.weapons._measure_sights(vm)
				print("MIRE %s · modèle maintenant : cran %s guidon %s" % [id, cm.to_local(sc0.global_transform * (sm2.rear as Vector3)), cm.to_local(sc0.global_transform * (sm2.front as Vector3))])
			force_fire = true
			await _snap("arme_%s_tir" % id, 3)
			force_fire = false
			force_ads = false
			P.gun().mag = 1
			for i in 20:
				await get_tree().process_frame
			G.weapons.start_reload()
			await _snap("arme_%s_recharge" % id, 35)
			P.reload = 0.0
			P.gun().mag = G.WEAPONS[id].mag
	if only.contains("poses"):         # armes posées (postes d'achat, caisse) : les 10 en rang devant le joueur
		G.cheat.noz = true
		_open_doors()
		P.x = 9.5; P.z = 12.0; P.yaw = 0.0; P.pitch = -0.25
		var i := 0
		for id in G.weapons.PACKS:
			var d: Dictionary = G.weapons.gun_instance(id, false)
			add_child(d.g)
			d.g.position = Vector3(9.5 - 1.2 + (i % 5) * 0.6, 1.3 - (i / 5) * 0.4, 12.0 - 1.9)
			d.g.rotation.y = PI / 2
			i += 1
		await _snap("armes_posees", 40)
	if _want(only, "couloir"):         # survival-horror : les galeries de service, sombres et embrumées
		_open_doors()
		P.x = 9.0; P.z = -2.5; P.yaw = 0.0; P.pitch = -0.02
		await _snap("couloir", 40)
		P.x = 12.5; P.z = -23.5; P.yaw = -PI / 2; P.pitch = -0.02
		await _snap("couloir2", 30)
	if only.contains("speciaux"):       # étape 11 : hurleur (cri, renforts), gonflé (nuage), rampant (au sol)
		G.cheat.noz = true
		G.cheat.god = true
		G.weapons.take_gun("ak74")
		P.x = 9.5; P.z = 11.3; P.yaw = 0.0; P.pitch = -0.04
		var m := G.md()
		var mk := func(kind: String, zx: float, zz: float):
			G.speciaux.forced = kind
			var st: Dictionary = G.director.zombie_stats(G.director.curves(4.0, m), m)
			G.speciaux.roll(st, 4.0)
			var zb = G.director.spawn(zx, zz, st)
			zb.yaw = atan2(P.x - zx, P.z - zz)
			return zb
		# le hurleur : il voit le joueur, s'arrête et hurle ; au bout, des coureurs arrivent
		var h = mk.call("hurleur", 9.5, 2.5)
		h.cri_cd = 0.6
		var n0: int = G.director.alive_count()
		var shot_h := false
		for i in 600:
			await get_tree().process_frame
			if h.state == "cri" and h.cri_t > 1.0 and not shot_h:
				shot_h = true
				await _snap("sp_hurleur", 1)
			if shot_h and h.state == "chase": break
		print("SPECIAUX hurleur : cri fini %s · zombies %d → %d" % [shot_h, n0, G.director.alive_count()])
		clear_zombies()
		# le gonflé : il avance, éclate au contact, le nuage reste
		var g = mk.call("gonfle", 9.5, 6.0)
		await _snap("sp_gonfle", 30)
		var hp0: float = P.hp
		G.cheat.god = false
		for i in 900:
			await get_tree().process_frame
			if g.dead: break
		await _snap("sp_nuage", 12)
		print("SPECIAUX gonflé : éclaté %s · vie %.0f → %.0f · nuages %d" % [g.dead, hp0, P.hp, G.speciaux.clouds.size()])
		G.cheat.god = true
		P.hp = 100.0
		clear_zombies()
		G.speciaux.reset()
		# le rampant : vu de côté, puis de face
		var r = mk.call("rampant", 13.0, 3.0)
		P.x = 9.0; P.z = 9.0; P.yaw = 0.0
		for i in 60: await get_tree().process_frame
		var t0 := Poupee.cost_us
		for i in 90: await get_tree().process_frame
		P.yaw = atan2(P.x - r.x, P.z - r.z)
		P.pitch = -0.35
		await _snap("sp_rampant", 2)
		print("SPECIAUX rampant : poupée %s · rampe %s · bassin à %.2f m · tête à %.2f m · %.1f ms pour 90 images · à %.1f m" % [
			r.doll != null, r.doll != null and r.doll.crawl, r.doll.pos[Poupee.HIP].y if r.doll else -1.0,
			r.doll.pos[Poupee.HED].y if r.doll else -1.0, (Poupee.cost_us - t0) / 1000.0, Vector2(P.x - r.x, P.z - r.z).length()])
		P.x = r.x + 2.6; P.z = r.z; P.yaw = PI / 2; P.pitch = -0.3
		r.x = P.x - 2.6
		await _snap("sp_rampant_cote", 6)
		G.weapons.damage_zombie(r, 9999.0, false, "test", Vector3(r.x, 0.3, r.z))
		await _snap("sp_rampant_mort", 40)
	if only.contains("options"):        # étape 14 : records sur l'écran titre, touches, sous-titres, score de fin
		G.cheat.noz = true
		G.records = {"normal": {"score": 18450, "time": 2712.0}, "hard": {"score": 9120, "time": 0.0}}
		hud.show_screen("title")
		await _snap("opt_titre", 10)
		hud.show_screen("")
		pause()
		hud._key_ask("lampe")
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_T; ev.keycode = KEY_T; ev.pressed = true
		hud._input(ev)
		print("OPTIONS lampe → %s · busy %s" % [G.key_name("lampe"), hud.key_busy()])
		await _snap("opt_pause", 10)
		G.settings.keys = {}
		resume()
		G.settings.subs = 1.5
		apply_settings()
		G.radio.say("intro", true)
		await _snap("opt_soustitres", 120)
		G.settings.subs = 1.0
		apply_settings()
		var was_demo := G.demo
		G.demo = false
		for k in G.cheat:
			G.cheat[k] = false
		G.cheated = false
		G.win = true; G.kills = 214; G.heads = 77; G.time = 2410.0
		G.mode = "over"
		hud.show_over()
		print("OPTIONS score %d · records %s" % [G.score(), G.records])
		await _snap("opt_score", 10)
		G.demo = was_demo
		G.win = false; G.mode = "play"
		hud.show_screen("")
	if only.contains("barrage"):        # étape 14 bis a : le barrage de l'armée et les rues bloquées
		G.cheat.god = true
		G.cheat.noz = true
		G.act2.done_now()
		clear_zombies()
		var look := func(px: float, pz: float, tx: float, tz: float, pitch: float):
			P.x = px; P.z = pz
			P.yaw = atan2(px - tx, pz - tz); P.pitch = pitch
		if only.contains("bus"):        # seulement le bus (essai rapide)
			pass
		elif only.contains("est"):      # seulement le barrage est (essai rapide)
			look.call(83.0, 100.0, 88.0, 116.0, 0.0)
			await _snap("barrage_est", 30)
		else:
			look.call(28.0, 96.0, 28.0, 120.0, 0.02)
			await _snap("barrage_milieu", 40)
			look.call(-24.0, 104.0, -31.0, 118.0, 0.0)
			await _snap("barrage_ouest", 30)
			look.call(83.0, 100.0, 88.0, 116.0, 0.0)
			await _snap("barrage_est", 30)
			look.call(27.0, 40.0, 27.0, 56.0, -0.05)
			await _snap("bloque_avenue", 40)
		look.call(84.0, 42.0, 85.0, 56.0, -0.05)
		await _snap("bloque_bus", 30)
		var bus_n = G.act2.find_children("*", "MeshInstance3D", true, false).filter(func(m): return m.global_position.distance_to(Vector3(85, 1, 55.5)) < 8.0)
		print("BARRAGE bus : %d morceaux près de (85, 55)" % bus_n.size())
		var cb := Grid.cell_at(27.5, 116.5)
		var cw := Grid.cell_at(0.5, 116.5)
		var ca := Grid.cell_at(27.5, 55.5)
		print("BARRAGE passage %.1f · grillage %.1f · avenue %.1f" % [Grid.solid[cb], Grid.solid[cw], Grid.solid[ca]])
	if only.contains("batiments"):      # étape 14 bis b : la pharmacie et le commissariat, dehors et dedans
		G.cheat.god = true
		G.cheat.noz = true
		G.act2.done_now()
		clear_zombies()
		var look := func(px: float, pz: float, tx: float, tz: float, pitch: float):
			P.x = px; P.z = pz
			P.yaw = atan2(px - tx, pz - tz); P.pitch = pitch
		var B = G.batiments
		for v in [["rue", 24.0, 92.0, -4.0, 70.0, 0.02], ["pharma_facade", 9.0, 84.0, 9.0, 72.0, 0.08],
				["pharma_dedans", 9.0, 71.0, 5.0, 64.0, -0.12], ["pharma_rayons", 15.6, 65.2, 4.0, 70.5, -0.1],
				["pharma_reserve", 2.2, 61.6, 14.0, 60.2, -0.08], ["police_facade", -11.5, 86.0, -11.5, 71.0, 0.16],
				["police_accueil", -10.6, 70.6, -17.5, 66.0, -0.1], ["police_cellules", -12.6, 64.2, -6.5, 59.0, -0.08],
				["police_bureaux", -14.8, 63.8, -18.5, 59.0, -0.1], ["police_armurerie", -6.5, 67.6, -3.0, 70.4, -0.12],
				["police_classeur", -16.9, 61.2, -14.9, 59.2, -0.3]]:
			if only.contains("vite") and not ["rue", "pharma_dedans", "police_cellules"].has(v[0]): continue
			if only.contains("vues:") and not only.get_slice("vues:", 1).split("+").has(v[0]): continue
			if only.contains("facade") and not v[0].ends_with("facade"): continue
			if only.contains("armu") and v[0] != "police_armurerie": continue
			look.call(v[1], v[2], v[3], v[4], v[5])
			await _snap(v[0], 30 if v[0].ends_with("facade") or v[0] == "rue" else 80)
			print("BATIMENTS %s : dedans %s · pharmacie dessinée %s · commissariat dessiné %s" % [v[0], B.inside(), B.inn.pharmacie.visible, B.inn.commissariat.visible])
		var cells := []
		for c in [[8.5, 72.5], [4.5, 72.5], [12.5, 63.5], [-11.5, 71.5], [-11.5, 65.5], [-9.5, 59.5], [-9.5, 62.5], [-8.5, 67.5], [-13.5, 61.5]]:
			cells.append("%.0f" % Grid.solid[Grid.cell_at(c[0], c[1])])
		print("BATIMENTS grille (porte pharma, vitrine, réserve, porte police, couloir, cellule 1 ouverte, cellule 2, armurerie, bureau) : ", " ".join(cells))
		for lk in B.LOCKS:
			P.x = lk[1].x; P.z = lk[1].y
			var it = B.interact()
			print("BATIMENTS porte fermée : ", it.text.call() if it else "rien")
		var sp := 0
		for s in G.D.SPAWNS:
			if s.zone == "ville" and B.covers(s.x + 0.5, s.z + 0.5, 0.0): sp += 1
		print("BATIMENTS arrivées de zombies dans les bâtiments : ", sp)
		look.call(60.0, 120.0, 60.0, 130.0, 0.0)
		B.tick(0.016, 0.0)
		print("BATIMENTS loin : pharmacie dessinée %s · commissariat dessiné %s" % [B.inn.pharmacie.visible, B.inn.commissariat.visible])
	if only.contains("hopital"):        # étape 14 bis c : l'hôpital (urgences condamnées, quai, dedans) et la horde endormie
		G.cheat.god = true
		G.cheat.noz = true
		G.act2.done_now()
		clear_zombies()
		var look := func(px: float, pz: float, tx: float, tz: float, pitch: float):
			P.x = px; P.z = pz
			P.yaw = atan2(px - tx, pz - tz); P.pitch = pitch
		var B = G.batiments
		B.reset()
		if not only.contains("sanshorde"): B.spawn_horde()      # sanshorde : sans les zombies (mémoire du rendu logiciel)
		look.call(70.0, 135.0, 70.0, 140.0, 0.0)
		for i in 20:
			B._horde_tick(0.02)
			await get_tree().process_frame
		print("HOPITAL horde : %d zombies, %d endormis" % [B.horde.size(), B.horde_sleeping()])
		for v in [["hop_quai", 75.2, 116.0, 70.0, 112.6, 0.1], ["hop_facade", 59.0, 84.5, 59.0, 97.0, 0.16],
				["hop_reserve", 75.8, 110.9, 64.0, 108.2, -0.12], ["hop_couloir", 66.5, 104.9, 41.0, 105.0, -0.04],
				["hop_chambre", 59.0, 106.0, 60.4, 111.0, -0.2], ["hop_bloc", 47.6, 106.9, 44.4, 110.0, -0.22],
				["hop_urgences", 60.2, 104.6, 56.5, 99.0, -0.14], ["hop_soins", 71.0, 104.4, 73.4, 98.6, -0.16],
				["hop_labo", 46.0, 103.2, 42.6, 99.2, -0.16], ["hop_machine", 44.0, 101.6, 50.4, 100.9, -0.1],
				["horde_fenetre", 43.2, 104.9, 28.0, 107.0, -0.02], ["horde_rue", 30.0, 88.0, 29.0, 106.0, 0.02],
				["hop_tri", 65.2, 89.6, 72.0, 94.0, -0.3]]:
			if only.contains("vite") and not ["hop_facade", "hop_couloir", "horde_rue"].has(v[0]): continue
			if only.contains("quai") and not ["hop_quai", "hop_facade"].has(v[0]): continue
			if only.contains("refait") and not ["hop_facade", "hop_quai", "hop_reserve", "hop_labo", "hop_machine", "horde_fenetre"].has(v[0]): continue
			if only.contains("vues:") and not only.get_slice("vues:", 1).split("+").has(v[0]): continue
			look.call(v[1], v[2], v[3], v[4], v[5])
			hud.msg_l.text = ""
			if G.radio: G.radio.skip()
			await _snap(v[0], 30 if ["hop_facade", "horde_rue", "hop_quai", "hop_tri"].has(v[0]) else 80)
			print("HOPITAL %s : dedans %s · dessiné %s · horde endormie %d" % [v[0], B.inside(), B.inn.hopital.visible, B.horde_sleeping()])
		var cells := []
		for c in [[70.5, 112.5], [57.5, 97.5], [46.5, 103.5], [43.5, 103.5], [59.5, 103.5], [65.5, 106.5], [40.5, 100.5], [51.5, 100.5]]:
			cells.append("%.0f" % Grid.solid[Grid.cell_at(c[0], c[1])])
		print("HOPITAL grille (quai, urgences condamnées, porte labo, vitre labo, hall, porte réserve, fenêtre ouest, cloison) : ", " ".join(cells))
		var sp := 0
		for s in G.D.SPAWNS:
			if s.zone == "ville" and B.covers(s.x + 0.5, s.z + 0.5, 0.0): sp += 1
		print("HOPITAL arrivées de zombies dans les bâtiments : ", sp)
		# le réveil : un coup de feu près de la horde, les voisins suivent
		look.call(30.0, 92.0, 29.0, 106.0, 0.0)
		G.cheat.noz = false
		G.shot_t = G.time
		for i in 10: await get_tree().process_frame
		var a: int = B.horde_sleeping()
		for i in 120: await get_tree().process_frame
		print("HOPITAL tir à 10 m : endormis %d → %d → %d (sur %d)" % [B.horde.size(), a, B.horde_sleeping(), B.horde.size()])
		if not only.contains("vite"):
			await _snap("horde_reveil", 1)
		look.call(-30.0, 140.0, -30.0, 150.0, 0.0)
		B.tick(0.016, 0.0)
		print("HOPITAL loin : dessiné %s" % B.inn.hopital.visible)
	if only.contains("lieux"):          # étape 14 bis d : supermarché, station-service, école (et leurs endormis)
		G.cheat.god = true
		G.cheat.noz = true
		G.act2.done_now()
		clear_zombies()
		var look := func(px: float, pz: float, tx: float, tz: float, pitch: float):
			P.x = px; P.z = pz
			P.yaw = atan2(px - tx, pz - tz); P.pitch = pitch
		var B = G.batiments
		B.reset()
		if not only.contains("sanshorde"):
			B.spawn_horde("ecole")
			B.spawn_horde("supermarche")
		hud.sub_p.visible = false
		look.call(10.0, 75.0, 10.0, 80.0, 0.0)
		for i in 20:
			B._horde_tick(0.02)
			await get_tree().process_frame
		print("LIEUX endormis : %d zombies, %d endormis" % [B.horde.size(), B.horde_sleeping()])
		for v in [["super_facade", 0.0, 85.5, -1.0, 97.0, 0.14], ["super_allee", -1.0, 98.0, -0.5, 107.0, -0.06],
				["super_rayons", -2.2, 100.2, -17.5, 104.5, -0.08], ["super_frigos", 2.5, 101.0, 8.0, 106.8, -0.1],
				["super_stock", 9.0, 109.6, -2.5, 110.2, -0.1], ["station", -20.0, 90.0, -31.0, 103.0, 0.1],
				["station_dedans", -28.3, 105.0, -33.5, 109.8, -0.14], ["ecole_facade", 50.0, 29.5, 54.0, 37.0, 0.16],
				["ecole_hall", 49.5, 38.6, 49.5, 52.5, -0.04], ["ecole_classe", 45.6, 51.6, 41.0, 46.4, -0.2],
				["ecole_classe_c", 52.8, 51.6, 60.0, 49.0, -0.16], ["ecole_cantine", 52.9, 42.6, 66.0, 39.4, -0.12],
				["ecole_porte_gym", 53.0, 45.6, 60.5, 46.0, -0.02], ["ecole_gym", 75.8, 52.2, 62.0, 46.0, -0.14],
				["ecole_camp", 68.0, 47.0, 76.5, 51.0, -0.22]]:
			if only.contains("vite") and not ["super_facade", "super_rayons", "station", "ecole_facade", "ecole_classe", "ecole_camp"].has(v[0]): continue
			if only.contains("vues:") and not only.get_slice("vues:", 1).split("+").has(v[0]): continue
			look.call(v[1], v[2], v[3], v[4], v[5])
			hud.msg_l.text = ""
			if G.radio: G.radio.skip()
			await _snap(v[0], 30 if v[0].ends_with("facade") or v[0] == "station" else 80)
			print("LIEUX %s : dedans %s · super %s · station %s · école %s · endormis %d" % [v[0], B.inside(), B.inn.supermarche.visible, B.inn.station.visible, B.inn.ecole.visible, B.horde_sleeping()])
		var cells := []
		for c in [[-1.5, 97.5], [-14.5, 97.5], [12.5, 97.5], [-15.5, 107.5], [-4.5, 109.5], [4.5, 112.5], [-30.5, 104.5], [-27.5, 107.5],
				[49.5, 37.5], [49.5, 53.5], [60.5, 46.5], [58.5, 44.5], [47.5, 41.5]]:
			cells.append("%.0f" % Grid.solid[Grid.cell_at(c[0], c[1])])
		print("LIEUX grille (super : porte, vitrine, rideau, cloison, stock, quai · station : porte, vitre cassée · école : sud, nord, gymnase, cantine, classe A) : ", " ".join(cells))
		for lk in B.LOCKS:
			P.x = lk[1].x; P.z = lk[1].y
			var it = B.interact()
			print("LIEUX porte fermée : ", it.text.call() if it else "rien")
		var sp := 0
		for s in G.D.SPAWNS:
			if s.zone == "ville" and B.covers(s.x + 0.5, s.z + 0.5, 0.0): sp += 1
		print("LIEUX arrivées de zombies dans les bâtiments : ", sp)
		look.call(52.0, 46.0, 45.0, 49.0, 0.0)
		var e0: int = B.group_sleeping("ecole")
		var s0: int = B.group_sleeping("supermarche")
		G.cheat.noz = false
		G.noise(Vector3(P.x, 0.0, P.z), 32.0, "tir")     # étape 20 : un coup de feu (G.noise)
		for i in 10: await get_tree().process_frame
		var a: int = B.group_sleeping("ecole")
		for i in 120: await get_tree().process_frame
		print("LIEUX tir dans l'école : école endormis %d → %d → %d · supermarché (loin) %d → %d" % [e0, a, B.group_sleeping("ecole"), s0, B.group_sleeping("supermarche")])
		G.cheat.noz = true
		look.call(-60.0, 30.0, -60.0, 20.0, 0.0)
		B.tick(0.016, 0.0)
		print("LIEUX loin : super %s · station %s · école %s" % [B.inn.supermarche.visible, B.inn.station.visible, B.inn.ecole.visible])
	if only.contains("souterrain"):     # étape 14 bis e : les égouts et la station de métro Bellevigne
		G.cheat.god = true
		G.cheat.noz = true
		G.act2.done_now()
		clear_zombies()
		var look := func(px: float, pz: float, tx: float, tz: float, pitch: float):
			P.x = px; P.z = pz
			P.yaw = atan2(px - tx, pz - tz); P.pitch = pitch
		var B = G.batiments
		var S = G.souterrain
		B.reset()
		B.spawn_horde("egouts")
		B.spawn_horde("metro")
		hud.sub_p.visible = false
		look.call(-40.0, -36.0, -40.0, -40.0, 0.0)
		for i in 30:
			B._horde_tick(0.02)
			await get_tree().process_frame
		print("SOUS endormis : égouts %d · métro %d" % [B.group_sleeping("egouts"), B.group_sleeping("metro")])
		for v in [["sous_arrivee", -16.0, 1.2, -24.0, 3.0, 0.06], ["sous_collecteur", -22.0, 1.7, -45.0, 3.0, 0.0],
				["sous_passerelle", -34.5, 4.5, -27.0, 2.2, -0.08], ["sous_deversoir", -49.0, 4.4, -58.0, 3.0, -0.05],
				["sous_galerie", -43.0, -1.5, -43.0, -22.0, 0.0], ["sous_alcove", -43.6, -15.0, -51.0, -15.0, -0.18],
				["sous_vannes", -48.8, -31.0, -38.0, -38.0, -0.12], ["sous_vannes_passerelle", -42.0, -32.0, -42.0, -41.0, -0.05],
				["sous_mur_casse", -65.0, -41.0, -65.0, -50.0, -0.05], ["metro_quai", -69.3, -48.7, -30.0, -52.5, 0.04],
				["metro_quai_2", -25.5, -56.5, -60.0, -52.5, 0.04], ["metro_rame_porte", -54.8, -47.8, -55.05, -52.0, 0.02],
				["metro_rame_dedans", -61.0, -52.3, -47.0, -52.5, 0.0], ["metro_tunnel", -30.0, -49.5, -14.0, -52.0, -0.1],
				["metro_sorties", -48.0, -49.5, -58.5, -44.0, 0.05], ["metro_escalier", -46.5, -56.5, -46.5, -66.0, 0.22],
				["ville_bouche", 30.5, 126.5, 38.5, 126.5, 0.05], ["ville_bouche_haut", 35.2, 126.5, 39.5, 126.5, -0.55], ["ville_plaque", -8.5, 81.5, -5.5, 84.5, -0.32]]:
			if only.contains("vite") and not ["sous_collecteur", "sous_vannes", "metro_quai", "metro_rame_dedans", "ville_bouche"].has(v[0]): continue
			if only.contains("vues:") and not only.get_slice("vues:", 1).split("+").has(v[0]): continue
			look.call(v[1], v[2], v[3], v[4], v[5])
			hud.msg_l.text = ""
			await _snap(v[0], 60 if v[0].begins_with("ville") else 90)
			print("SOUS %s : zone %s · dessous dessiné %s · ville cachée %s" % [v[0], G.zone, S.root.visible, not G.act2.visible])
		var cells := []
		for c in [[-17.5, 3.5], [-30.5, 3.5], [-35.5, 2.5], [-35.5, 1.5], [-42.5, -36.5], [-45.5, -36.5], [-55.5, -48.5], [-55.5, -50.5], [-55.5, -52.5],
				[-58.5, -50.5], [-50.5, -53.5], [-46.5, -59.5], [-46.5, -60.5], [38.5, 126.5]]:
			cells.append("%.2f" % Grid.solid[Grid.cell_at(c[0], c[1])])
		print("SOUS grille (regard, passerelle, cunette, trottoir, caillebotis, bassin, quai, porte de la rame, rame, paroi, porte sud, palier, escalier, bouche) : ", " ".join(cells))
		print("SOUS plafonds : collecteur %.2f · quai %.2f · rame %.2f · chambre %.2f" % [Grid.ceil[Grid.cell_at(-35.5, 3.0)], Grid.ceil[Grid.cell_at(-47.5, -48.5)], Grid.ceil[Grid.cell_at(-55.5, -52.5)], Grid.ceil[Grid.cell_at(-42.5, -36.5)]])
		for lk in S.LINKS:
			P.x = lk[0].x; P.z = lk[0].y
			var it = S.interact()
			print("SOUS passage : ", it.text.call() if it else "rien")
			if it:
				S._jump(lk[3])
				print("    → (%.1f, %.1f) zone %s · marchable %s" % [P.x, P.z, Grid.zone_at(P.x, P.z), Grid.walkable(Grid.cell_at(P.x, P.z))])
		Grid.flow_now(-55.0, -48.0)
		print("SOUS à pied du quai 1 au quai 2 par la rame : %.0f m · du quai 1 au mur cassé des égouts : %.0f m" % [Grid.walk_dist(-50.0, -56.0), Grid.walk_dist(-65.0, -42.0)])
		Grid.flow_now(-42.5, -36.0)
		print("SOUS à pied de la chambre des vannes au collecteur : %.0f m · au quai 1 : %.0f m" % [Grid.walk_dist(-43.0, 1.5), Grid.walk_dist(-60.0, -48.0)])
	if only.contains("quetes"):         # étape 14 bis f : les quêtes 4 à 8, pas à pas (clé, réserve, machine, plan, plaque…)
		G.cheat.god = true
		G.act2.done_now()
		G.act2.city_seen = true
		clear_zombies()
		hud.sub_p.visible = false
		var X = G.quetes
		var C = G.campagne
		var look := func(px: float, pz: float, tx: float, tz: float, pitch: float):
			P.x = px; P.z = pz
			P.yaw = atan2(px - tx, pz - tz); P.pitch = pitch
			Grid.flow_now(px, pz)
		var use := func(px: float, pz: float) -> String:
			P.x = px; P.z = pz
			var it = _interact()
			if it == null: return "rien"
			var t: String = it.text.call()
			it.use.call()
			return t
		var want := func(nm: String) -> bool:
			return not only.contains("vues:") or only.get_slice("vues:", 1).split("+").has(nm)
		var obj := func(): print("QUETES objectif : ", G.radio.steps[G.radio._current()].act, " · ", G.radio.objective())
		C.house_in = true
		C.give_vaccine()
		obj.call()
		# quête 4 : le pharmacien
		G.cheat.noz = false
		look.call(9.0, 86.0, 9.0, 76.0, -0.05)
		for i in 5: await get_tree().process_frame
		if X.pharmacist == null: X._spawn_pharmacist()
		var ph = X.pharmacist
		print("QUETES pharmacien : %s · type %s · vie %d · en (%.1f, %.1f)" % [ph != null, ph.type if ph else "", ph.hp if ph else 0, ph.x if ph else 0.0, ph.z if ph else 0.0])
		G.cheat.noz = true
		if ph:
			ph.t = 0.0
			look.call(ph.x + 3.0, ph.z + 3.0, ph.x, ph.z, -0.1)
			if want.call("q_pharmacien"): await _snap("q_pharmacien", 70)
			ph.die(false)
		for i in 4: await get_tree().process_frame
		print("QUETES clé tombée : %d en (%.1f, %.1f)" % [X.key, X.key_at.x, X.key_at.z])
		obj.call()
		look.call(X.key_at.x + 1.6, X.key_at.z + 1.2, X.key_at.x, X.key_at.z, -0.5)
		if want.call("q_cle"): await _snap("q_cle", 50)
		print("QUETES ", use.call(X.key_at.x + 0.4, X.key_at.z + 0.3))
		print("QUETES ", use.call(X.RESERVE.x, X.RESERVE.y))
		for i in 90: await get_tree().process_frame
		obj.call()
		look.call(13.0, 64.6, 13.5, 60.0, -0.3)
		if want.call("q_reserve"): await _snap("q_reserve", 60)
		print("QUETES ", use.call(13.5, 60.9))
		obj.call()
		# quête 5 : l'hôpital, la machine
		look.call(70.5, 116.0, 70.5, 110.0, 0.0)
		if want.call("q_quai"): await _snap("q_quai", 60)
		look.call(48.3, 100.9, 51.0, 100.9, -0.1)
		for i in 3: await get_tree().process_frame
		obj.call()
		if want.call("q_machine"): await _snap("q_machine", 60)
		print("QUETES ", use.call(49.6, 100.9))
		obj.call()
		X.machine_t = 40.0
		look.call(48.3, 100.9, 51.0, 100.9, -0.1)
		for i in 30: await get_tree().process_frame
		print("QUETES machine : %d · reste %.0f s · vagues encore %d · écran « %s »" % [X.machine, X.machine_t, X.wave_left, X.screen.text])
		if want.call("q_synthese"): await _snap("q_synthese", 40)
		X.machine_t = 0.05
		for i in 3: await get_tree().process_frame
		obj.call()
		if want.call("q_vaccin_fini"): await _snap("q_vaccin_fini", 40)
		print("QUETES ", use.call(49.6, 100.9))
		print("QUETES fini %s · sac : %s" % [X.fini(), ", ".join(X.bag())])
		obj.call()
		# quête 6 : le commissariat (la plaque est scellée tant qu'on n'a pas la clé)
		var lk = G.souterrain.LINKS[0]
		P.x = lk[0].x; P.z = lk[0].y
		var it0 = _interact()
		print("QUETES plaque avant le plan : ", it0.text.call() if it0 else "rien")
		look.call(-16.6, 62.9, X.PLAN.x, X.PLAN.z, -0.5)
		if want.call("q_plan"): await _snap("q_plan", 60)
		print("QUETES ", use.call(-17.2, 63.2))
		obj.call()
		P.x = lk[0].x; P.z = lk[0].y
		it0 = _interact()
		print("QUETES plaque avec le plan : ", it0.text.call() if it0 else "rien")
		# quête 7 : le souterrain (passages)
		G.souterrain._jump(lk[3])
		for i in 3: await get_tree().process_frame
		obj.call()
		P.x = -65.0; P.z = -47.0
		for i in 3: await get_tree().process_frame
		obj.call()
		G.souterrain._jump(G.souterrain.LINKS[2][3])
		for i in 3: await get_tree().process_frame
		obj.call()
		# à côté : le survivant, l'armurerie, le jerrican, les projecteurs
		print("QUETES ", use.call(X.GYM.x, X.GYM.y))
		print("QUETES ", use.call(X.ARMORY.x, X.ARMORY.y))
		for i in 90: await get_tree().process_frame
		look.call(-12.2, 68.0, -6.0, 68.0, -0.05)
		if want.call("q_armurerie"): await _snap("q_armurerie", 50)
		look.call(-29.5, 99.6, X.JERRY.x, X.JERRY.z, -0.35)
		if want.call("q_jerrican"): await _snap("q_jerrican", 50)
		print("QUETES ", use.call(X.JERRY.x + 0.6, X.JERRY.z + 0.5))
		print("QUETES sac : ", ", ".join(X.bag()))
		print("QUETES ", use.call(X.GENE.x - 1.2, X.GENE.y - 0.6))
		for i in 60: await get_tree().process_frame
		print("QUETES projecteurs : ", X.floods.map(func(f): return snappedf(f.light_energy, 0.1)))
		# le barrage fermé, vu de la ville ; la zone d'atterrissage côté camp
		look.call(28.0, 108.0, 28.0, 118.0, -0.02)
		if want.call("q_barrage"): await _snap("q_barrage", 60)
		look.call(52.0, 140.0, 70.0, 142.0, -0.1)
		if want.call("q_lz"): await _snap("q_lz", 60)
		# quête 8 : le sas
		print("QUETES ", use.call(C.HATCH.x, C.HATCH.y + 0.6))
		for i in 3: await get_tree().process_frame
		obj.call()
		# le soir tombe pendant le combat final : les projecteurs éclairent la place
		G.act2.dusk = 1.0
		look.call(10.0, 135.0, 30.0, 139.0, 0.06)
		if want.call("q_projecteurs"): await _snap("q_projecteurs", 80)
		print("QUETES soir %.2f · Colosse %s" % [G.act2.dusk, C.boss != null])
		# la sauvegarde : écrite, relue, tout revient
		G.demo = false
		var st0: Dictionary = X.state()
		print("QUETES sauvegarde écrite : ", G.sauve.write("essai"), " · ", G.sauve.summary())
		G.sauve.load_game()
		for i in 3: await get_tree().process_frame
		var st1: Dictionary = X.state()
		print("QUETES état avant : ", st0)
		print("QUETES état relu  : ", st1)
		print("QUETES portes ouvertes relues : ", G.batiments.unlocked.keys(), " · vaccin ", C.vaccine, " · objectif ", G.radio.objective())
		G.sauve.erase()
	if only.contains("fin"):            # étape 13 : fusée verte, hélicoptère, tenir la zone, monter, scène finale, générique
		G.cheat.god = true
		G.cheat.noz = true
		G.act2.done_now()
		var E = G.extraction
		var face := func(tx: float, tz: float, pitch: float):
			P.yaw = atan2(P.x - tx, P.z - tz); P.pitch = pitch
		G.campagne.final = 2
		G.director.final = true
		E.begin()
		P.x = E.LZ.x - 17.0; P.z = E.LZ.y + 1.0
		face.call(E.LZ.x, E.LZ.y, -0.12)
		await _snap("fin_fusee", 110)
		print("FIN fumée : %d particules" % G.fx.SMOKE.n)
		# dans la zone : l'hélicoptère arrive (placé tout de suite sur son orbite pour l'essai)
		G.cheat.noz = false
		P.x = E.LZ.x + 3.0; P.z = E.LZ.y + 4.0
		for i in 3: await get_tree().process_frame
		print("FIN dans la zone %s · étape %d" % [E.in_zone(), E.st])
		E.orb = 0.6
		E.hpos = Vector3(E.LZ.x + cos(E.orb) * 24.0, 28.0, E.LZ.y + sin(E.orb) * 24.0)
		E.phase = "orbite"
		E.hold = 30.0
		E.spawn_t = 0.0
		for i in 90: await get_tree().process_frame
		face.call(E.hpos.x, E.hpos.z, 0.0)
		P.pitch = atan2(E.hpos.y - 1.6, Vector2(E.hpos.x - P.x, E.hpos.z - P.z).length())
		await _snap("fin_orbite", 2)
		print("FIN tenu %.0f / %.0f s · zombies %d" % [E.hold, E.hold_max, G.director.alive_count()])
		# la fin du temps : il se pose
		E.hold = E.hold_max - 0.5
		E.phase = "stationnaire"
		E.hpos = Vector3(E.LZ.x, 14.0, E.LZ.y)
		for i in 40: await get_tree().process_frame
		E.desc_t = 5.5
		for i in 90:
			await get_tree().process_frame
			if E.st == 3: break
		G.cheat.noz = true
		clear_zombies()
		var dr: Vector3 = E._door()
		var side: Vector3 = (dr - E.heli.global_position).normalized()
		P.x = E.heli.global_position.x + side.x * 9.0 + 3.0; P.z = E.heli.global_position.z + side.z * 9.0
		face.call(E.heli.global_position.x, E.heli.global_position.z, -0.05)
		await _snap("fin_pose", 20)
		P.x = dr.x; P.z = dr.z
		for i in 3: await get_tree().process_frame
		var it = E.interact()
		print("FIN posé %s · étape %d · « %s »" % [E.phase, E.st, it.text.call() if it else "rien"])
		if it: it.use.call()
		await _snap("fin_cabine", 75)
		await _snap("fin_envol", 150)
		E.skip()
		await _snap("fin_epilogue", 25)
		E.skip()
		await _snap("fin_generique", 300)
		E.skip()
		await _snap("fin_victoire", 10)
		print("FIN mode %s · victoire %s" % [G.mode, G.win])
	if only.contains("tir"):            # étape 12 : marque de touche (tête), il titube, il boite, blessures qui restent
		G.cheat.noz = true
		G.cheat.god = true
		G.weapons.take_gun("ak74")
		P.x = 9.5; P.z = 11.3; P.yaw = 0.0; P.pitch = -0.06
		var m := G.md()
		var st: Dictionary = G.director.zombie_stats(G.director.curves(2.0, m), m)
		st.type = "civil"; st.kind = "walk"; st.speed = 0.9
		var zb = G.director.spawn(9.5, 5.5, st)
		zb.yaw = atan2(P.x - zb.x, P.z - zb.z)
		zb.hp = 600.0; zb.max_hp = 600.0
		for i in 200:
			await get_tree().process_frame
			if zb.state == "chase": break
		var cam: Vector3 = G.camera.global_position
		var at := func(y: float, side: float) -> Vector3:
			var c: Vector3 = G.camera.global_position
			var to := Vector3(c.x - zb.x, 0.0, c.z - zb.z).normalized()
			return Vector3(zb.x, y, zb.z) + to * zb.body_r * 0.9 + to.cross(Vector3.UP) * side
		# trois balles dans le buste, deux dans les jambes : blessures, il boite
		for k in 3:
			G.weapons.damage_zombie(zb, 30.0, false, "gun", at.call(1.15 + k * 0.12, (k - 1) * 0.09))
			for i in 6: await get_tree().process_frame
		await _snap("tir_touche", 1)
		zb.stag_cd = 0.0; zb.stag = 0.0
		for k in 2:
			G.weapons.damage_zombie(zb, 130.0, false, "gun", at.call(0.55, 0.1 - k * 0.18))
			for i in 4: await get_tree().process_frame
		var lame: bool = zb.lame
		zb.stag_cd = 0.0; zb.stag = 0.0
		for i in 50: await get_tree().process_frame
		# tir à la tête (non mortel) : marque orangée, il titube en arrière
		zb.stag_cd = 0.0; zb.stag = 0.0
		var z0 := Vector2(zb.x, zb.z)
		G.weapons.damage_zombie(zb, 90.0, true, "gun", zb.head_pos() + (cam - zb.head_pos()).normalized() * 0.12)
		await _snap("tir_tete", 1)
		for i in 8: await get_tree().process_frame
		await _snap("tir_titube", 1)
		var t_st: float = zb.stag_t
		for i in 40: await get_tree().process_frame
		print("TIR blessures %d · boite %s · titube %s (recul %.2f m) · vitesse %.2f" % [zb.wounds, lame, t_st > 0.0, Vector2(zb.x, zb.z).distance_to(z0), zb.speed])
		# de près : les blessures, il est figé face au joueur
		zb.statue = 30.0
		P.x = zb.x; P.z = zb.z + 1.9; P.yaw = 0.0; P.pitch = -0.12
		zb.yaw = 0.0
		G.cheat.noz = true
		await _snap("tir_blessures", 20)
		zb.statue = 0.0
		G.weapons.damage_zombie(zb, 2000.0, false, "gun", at.call(1.3, 0.0))
		await _snap("tir_abattu", 1)
		await _snap("tir_corps", 70)
	if only.contains("peur"):           # étape 10 : apparition dans les galeries, lampe à piles, cycle du directeur
		G.cheat.noz = true
		G.cheat.god = false
		_open_doors()
		P.x = 9.0; P.z = -2.5; P.yaw = 0.0; P.pitch = -0.02
		await _snap("peur_avant", 40)
		print("PEUR apparition : ", G.peur.start("silhouette"))
		var shots := [[0.4, "peur_noir"], [3.1, "peur_silhouette"], [5.9, "peur_partie"]]
		for i in 900:
			await get_tree().process_frame
			if shots.size() > 0 and G.peur.cur_t >= shots[0][0]:
				await _snap(shots[0][1], 1)
				print("PEUR %s à %.1f s · fantôme %s" % [shots[0][1], G.peur.cur_t, G.peur.ghost != null])
				shots.pop_front()
			if G.peur.cur == "": break
		# la lampe : piles faibles, puis vides
		P.battery = 18.0
		await _snap("lampe_faible", 20)
		P.battery = 0.0
		await _snap("lampe_vide", 20)
		G.loot.drop("pile", P.x + 0.3, P.z - 1.6)
		P.pitch = -0.6
		await _snap("lampe_piles", 30)
		P.x += 0.2; P.z -= 1.5
		await _snap("lampe_rechargee", 20)
		print("PEUR piles ramassées : lampe %.0f %%" % P.battery)
		# le cycle du directeur, en accéléré
		for k in 4:
			G.director._pace_next()
			G.director.tick(0.016, P.x, P.z)
			print("PEUR cycle %s · %.0f s · menace %.2f" % [G.director.pace, G.director.pace_len, G.director.level])
		G.peur.cooldown = 0.0
		print("PEUR derrière : ", G.peur.start("derriere"), " · porte : ", G.peur.start("porte"))
	if only.contains("campagne"):       # quêtes 3 à 5 : maison du docteur, glacière, camp médical, le Colosse, victoire
		G.cheat.noz = true
		G.cheat.god = true
		demo_do("maison")
		Grid.flow_now(P.x, P.z)
		await _snap("q3_maison", 40)
		P.x = 64.6; P.z = 62.7; P.yaw = 0.0; P.pitch = -0.3
		await _snap("q3_glaciere", 30)
		P.x = 72.0; P.z = 67.8; P.yaw = 0.6; P.pitch = -0.05
		await _snap("q3_sejour", 20)
		P.x = 64.6; P.z = 61.6
		G.campagne.take_vaccine()
		demo_do("camp")
		await _snap("q4_camp", 40)
		P.x = 18.6; P.z = 138.6; P.yaw = PI + 0.25; P.pitch = 0.05
		await _snap("q4_sas", 25)
		G.campagne.deliver()
		for i in 260:
			await get_tree().process_frame
		var bz = G.campagne.boss
		print("CAMPAGNE boss ", bz != null, " final ", G.campagne.final, " reste ", G.campagne.final_left, " objectif ", G.radio.objective())
		pause()
		await _snap("q_pause", 10)
		resume()
		if bz:
			P.yaw = atan2(P.x - bz.x, P.z - bz.z)
			await _snap("q5_colosse", 20)
			bz.die(false)
		for i in 30:
			await get_tree().process_frame
		print("CAMPAGNE après le boss : final ", G.campagne.final, " victoire ", G.win, " objectif ", G.radio.objective())
		for i in 300:
			await get_tree().process_frame
		print("CAMPAGNE écran : ", G.mode)
		await _snap("q5_victoire", 10)
	if _want(only, "craft"):          # pièces de craft (dedans, dehors), inventaire, établi, menu, fabrication
		var C = G.craft
		var zs := {}
		for pid in C.PARTS:
			var z0 := Grid.zone_at(C.it[pid].at.x, C.it[pid].at.z)
			zs[z0] = zs.get(z0, 0) + 1
		print("CRAFT places possibles : %d dedans, %d dehors · zones des 25 pièces : %s" % [C.cand_in.size(), C.cand_out.size(), zs])
		G.cheat.noz = true
		G.cheat.god = true
		_open_doors()
		G.quest.open_secret_now()
		var shown := 0
		for pid in C.PARTS:
			var at: Vector3 = C.it[pid].at
			var zn := Grid.zone_at(at.x, at.z)
			if (shown == 0 and zn != "ville") or (shown == 1 and zn == "ville"):
				# le joueur à 1,2 m de la pièce, du côté libre, tourné vers elle
				for k in 8:
					var a := k * TAU / 8.0
					var px := at.x + sin(a) * 1.2
					var pz := at.z + cos(a) * 1.2
					if Grid.walkable(Grid.cell_at(px, pz)):
						P.x = px; P.z = pz; break
				P.yaw = atan2(-(at.x - P.x), -(at.z - P.z)); P.pitch = -0.55
				Grid.flow_now(P.x, P.z)
				await _snap("craft_piece" if shown == 0 else "craft_dehors", 30)
				print("CRAFT ", pid, " en ", zn, " ", at)
				shown += 1
			if shown == 2: break
		for pid in ["ferraille", "ressort", "chassis", "disque", "cristal", "hampe"]:
			C.pick(pid)
		_goto("etabli")
		P.pitch = -0.2
		await _snap("craft_etabli", 40)
		open_bench()
		await _snap("craft_menu", 10)
		var ok: bool = C.make("riveteuse")
		close_bench()
		print("CRAFT fabriquée : ", ok, " · armes faites ", C.made, " · ressort ", C.it.ressort.st, " · trouvées ", C.found(), "/25 · prêtes ", C.ready_arms().size())
		await _snap("craft_apres", 20)
		G.cheat.noz = false
	if only.contains("sauve"):          # sauvegarde : partie avancée → écriture → écran titre (Continuer) → reprise
		G.cheat.noz = true
		demo_do("ville")
		for pid in ["ferraille", "ressort", "chassis", "disque", "moteur"]: G.craft.pick(pid)
		G.craft.make("riveteuse")
		G.troc.biens = {"conserve": 3, "cafe": 1}; P.hp = 73.0; P.meds = 2
		P.x = 30.0; P.z = 40.0; P.yaw = 1.0
		G.time = 754.0; G.kills = 87
		G.demo = false
		var etat := func() -> String:
			return "zones %s · courant %d · turbine %d · ville %s · vaccin %d · craft %d/25 faites %s · armes %s · troc %s · pv %d · pos (%d, %d) · temps %d · tués %d" % [
				G.shop.zones.keys().filter(func(k): return G.shop.zones[k]).size(), G.quest.power, G.act2.turbine, G.act2.city_seen,
				G.campagne.vaccine, G.craft.found(), G.craft.made, P.guns.map(func(g): return g.id), G.troc.biens, int(P.hp), int(P.x), int(P.z), int(G.time), G.kills]
		print("SAUVE avant   : ", etat.call())
		print("SAUVE écrite : ", G.sauve.write("essai"), " · ", G.sauve.summary())
		to_title()
		await _snap("sauve_titre", 30)
		print("SAUVE titre   : ", etat.call())
		print("SAUVE relue : ", G.sauve.load_game())
		G.cheat.noz = true
		print("SAUVE reprise : ", etat.call())
		await _snap("sauve_reprise", 40)
		pause()
		await _snap("sauve_pause", 10)
		resume()
		G.sauve.erase()
		print("SAUVE effacée : ", not G.sauve.exists())
		G.demo = true
	if only.contains("bricole"):        # les 8 armes de l'établi : en main, puis tir sur 3 zombies (--armes=riveteuse,…)
		G.cheat.noz = true
		G.cheat.god = true
		_open_doors()
		var ids: Array = G.craft.ARMS.map(func(a): return a.id)
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--armes="): ids = Array(a.substr(8).split(","))
		# [tir pendant f images, capture après k images, placement des zombies]
		var plan := {"riveteuse": [12, 12], "lancescie": [2, 7], "impulsion": [2, 3], "acide": [2, 10], "chalumeau": [40, 30],
			"arbalete": [2, 27], "masse": [2, 6], "baton": [2, 2]}
		for id in ids:
			P.x = 9.5; P.z = 12.0; P.yaw = 0.0; P.pitch = -0.04; P.hp = P.hp_max
			Grid.flow_now(P.x, P.z)
			G.weapons.take_gun(id)
			var near: bool = id == "masse" or id == "chalumeau"
			var spots := [[1.9, 0.0], [2.9, 1.1], [3.4, -1.1]] if id == "masse" else ([[3.0, 0.0], [3.8, 0.7], [4.4, -0.6]] if near else [[4.5, -0.8], [5.5, 0.9], [6.5, 0.0]])
			var zs := []
			for sp in spots: zs.append(spawn_front(sp[0], sp[1], "walk", 0.2))
			await _snap("b_%s" % id, 40)
			if not G.WEAPONS[id].get("noads", 0):
				# visée : le point rouge du viseur doit être au centre de l'écran (x et y ≈ 0 dans le repère de la caméra)
				force_ads = true
				await _snap("b_%s_visee" % id, 30)
				var dot = (G.weapons.vm_model(id).g as Node3D).find_child("glow_dot", true, false)
				if dot: print("BRICOLE %s visée : point rouge %s (caméra)" % [id, G.camera.to_local((dot as Node3D).global_position)])
				force_ads = false
				for i in 20: await get_tree().process_frame
			var pl: Array = plan.get(id, [2, 6])
			force_fire = true
			for i in pl[1]:
				if i == pl[0]: force_fire = false
				await get_tree().process_frame
			await _snap("b_%s_tir" % id, 1)
			force_fire = false
			for i in 40:
				await get_tree().process_frame
			var morts := zs.filter(func(z): return z.dead).size()
			print("BRICOLE %s : %d/3 tués · pv %s · chargeur %d/%d" % [id, morts, zs.map(func(z): return int(z.hp)), P.gun().mag, G.weapons.spare(P.gun())])
			clear_zombies()
			G.bricole.reset()
		# le bâton sur le Colosse : ×4,5 et étourdi
		if "baton" in ids:
			G.weapons.take_gun("baton")
			P.gun().mag = 10
			var bz: Zombie = spawn_front(6.0, 0.0, "walk", 0.2)
			bz.boss = true
			var hp0: float = bz.hp
			for i in 30: await get_tree().process_frame
			force_fire = true
			await get_tree().process_frame
			await get_tree().process_frame
			force_fire = false
			print("BRICOLE bâton sur boss : dégâts %d · étourdi %.1f s" % [int(hp0 - bz.hp), bz.stun])
			clear_zombies()
		G.cheat.noz = false
	if only.contains("poupee"):         # chute des corps : 4 zombies abattus (corps, tête, souffle), vus pendant et après
		G.cheat.noz = true
		G.cheat.god = true
		_open_doors()
		G.weapons.take_gun("m4a1")
		P.x = 9.5; P.z = 12.0; P.yaw = 0.0; P.pitch = -0.12
		Grid.flow_now(P.x, P.z)
		var zs := []
		var types := ["civil", "soldat", "brute", "hazmat", "femme"]
		var spots := [[3.2, -1.2], [4.0, 0.2], [4.6, 1.5], [5.6, -0.4], [3.6, 2.6]]
		for i in spots.size():
			zs.append(spawn_front(spots[i][0], spots[i][1], "walk", 0.5, types[i]))
		for i in 40: await get_tree().process_frame
		await _snap("p_debout", 1)
		var fr := 0
		for i in zs.size():
			var zb: Zombie = zs[i]
			var pt := zb.head_pos() if i == 1 else Vector3(zb.x, 1.2 * zb.scale_k, zb.z)
			G.weapons.damage_zombie(zb, 1e5, i == 1, "gun", pt)
			if i == 3: zb.fling(-sin(P.yaw) * 9.0, 4.0, -cos(P.yaw) * 9.0)
			print("POUPEE %s : poupée %s" % [zb.type, zb.doll != null])
			for k in 3: await get_tree().process_frame
		for i in 6: await get_tree().process_frame
		await _snap("p_chute", 1)
		for i in 40: await get_tree().process_frame
		await _snap("p_sol", 1)
		var t0 := Time.get_ticks_msec()
		for i in 200: await get_tree().process_frame
		print("POUPEE 200 images en %d ms · calcul des poupées %d ms en tout" % [Time.get_ticks_msec() - t0, Poupee.cost_us / 1000])
		await _snap("p_pose", 1)
		for zb in zs:
			var d: Poupee = zb.doll
			if d == null: continue
			print("POUPEE %s : éveillée %s · bassin %.2f m · tête %.2f m · pieds %.2f/%.2f m · bassin à (%.1f, %.1f)" % [zb.type, d.awake,
				d.pos[Poupee.HIP].y, d.pos[Poupee.HED].y, d.pos[Poupee.PL].y, d.pos[Poupee.PR].y, d.pos[Poupee.HIP].x, d.pos[Poupee.HIP].z])
		# de côté et d'en haut
		P.x = 12.8; P.z = 6.5; P.yaw = PI * 0.5 + 0.25; P.pitch = -0.4
		await _snap("p_cote", 30)
		P.x = 9.8; P.z = 10.6; P.yaw = 0.0; P.pitch = -0.75
		await _snap("p_dessus", 30)
		# 25 s plus tard : ils s'enfoncent dans le sol puis disparaissent
		for zb in zs: zb.t = Zombie.CORPSE_T + 1.2
		await _snap("p_enfonce", 4)
		for i in 120: await get_tree().process_frame
		print("POUPEE restants après 27 s : %d" % G.zombies.filter(func(z): return z.dead).size())
		clear_zombies()
		G.cheat.noz = false
	if only.contains("colosse"):        # le boss : de près, sa barre de vie, la frappe au sol (onde de choc)
		G.cheat.noz = true
		demo_do("colosse")
		P.x = 18.0; P.z = 128.0; P.yaw = PI; P.pitch = 0.12
		for i in 240:
			await get_tree().process_frame
			if G.campagne.boss and G.campagne.boss.state == "chase": break
		var bz = G.campagne.boss
		bz.x = P.x; bz.z = P.z + 7.5; bz.slam_cd = 99.0
		P.hp = 100.0; G.cheat.god = false
		await _snap("colosse_face", 20)
		bz.hp = bz.max_hp * 0.42
		bz.z = P.z + 5.0; bz.slam_cd = 0.0
		var hp0: float = P.hp
		var t0 := 0
		var shot_w := false
		var shot_f := false
		for i in 240:
			await get_tree().process_frame
			if bz.state == "slam" and t0 == 0: t0 = i
			if t0 > 0 and not shot_w and bz.slam_t > 0.75:
				shot_w = true
				await _snap("colosse_annonce", 1)       # bras levés au ralenti, cercle rouge au sol
			if t0 > 0 and not shot_f and bz.slam_done:
				shot_f = true
				await _snap("colosse_frappe", 1)
			if bz.state == "chase" and t0 > 0: break
		print("COLOSSE enragé %s · vitesse %.2f · zombies en renfort %d" % [bz.rage, bz.speed, G.director.alive_count() - 1])
		print("COLOSSE frappe au sol : vie %.0f → %.0f · recul (%.1f, %.1f) · distance %.1f m · PV du boss %.0f / %.0f" % [hp0, P.hp, P.vx, P.vz, Vector2(bz.x - P.x, bz.z - P.z).length(), bz.hp, bz.max_hp])
		G.cheat.god = true
		P.hp = 100.0
		bz.slam_cd = 99.0
		P.x = 18.0; P.z = 128.0; P.yaw = PI; P.pitch = 0.08
		bz.x = 17.2; bz.z = 132.0
		await _snap("colosse_pres", 20)
	if _want(only, "labo"):
		_open_doors()
		_goto("labo")
		await _snap("labo", 40)
		# une paillasse de près (postes d'analyse, microscopes, chaises), puis tout le labo vers le nord
		P.x = 47.6; P.z = -31.2; P.yaw = PI / 2 + 0.35; P.pitch = -0.32
		await _snap("labo_paillasse", 30)
		P.x = 47.5; P.z = -13.5; P.yaw = 0.0; P.pitch = 0.05
		await _snap("labo_nord", 30)
	if _want(only, "plan"):
		_open_doors()
		G.quest.give_items()
		_goto("plan")
		await _snap("plan", 40)
		G.quest.power_now()
		await _snap("plan_courant", 110)   # 1/30 s par image : 3,7 s, après le clignotement du retour du courant
	if _want(only, "forte"):
		_open_doors()
		G.quest.open_secret_now()
		_goto("forte")
		await _snap("forte", 40)
		# H3 : la cache de l'armée de près, cadenassée, puis ouverte (le fusil à pompe posé dessus)
		var fc: Dictionary = G.fouille.spots.filter(func(s): return s.id == "forte_caisse")[0]
		var ff := Vector2(sin(fc.yaw), cos(fc.yaw))
		P.x = fc.p.x + ff.x * 1.6; P.z = fc.p.z + ff.y * 1.6; P.yaw = atan2(ff.x, ff.y); P.pitch = -0.45
		await _snap("forte_caisse", 20)
		G.caches._cut("forte_caisse"); G.fouille.search(fc)
		await _snap("forte_caisse_ouverte", 10)
		G.caches.reset(); G.fouille.reset(); G.weapons.reset_drops()
	if _want(only, "machines"):          # acte 2 : la salle des machines, puis la turbine qui tourne
		G.cheat.noz = true
		demo_do("machines")
		await _snap("machines", 30)
		P.x = 22.2; P.z = 3.6; P.yaw = PI / 2 - 0.25; P.pitch = -0.05
		await _snap("machines_vanne", 20)
		G.act2.done_now()
		P.x = 28.0; P.z = 14.0; P.yaw = 0.0; P.pitch = 0.1
		await _snap("machines_turbine", 40)
	if _want(only, "ville"):
		G.cheat.noz = true
		demo_do("ville")
		for v in [["ville", [28.0, 22.0, PI, 0.0]], ["ville_convoi", [27.0, 33.0, PI + 0.15, -0.05]],
				["ville_carrefour", [24.0, 79.0, -PI / 2 + 0.3, 0.0]], ["ville_portail", [30.0, 44.0, 0.15, 0.08]],
				["ville_rue", [-26.0, 60.0, PI - 0.2, 0.0]], ["ville_horde", [-30.0, 86.0, PI / 2 + 0.12, 0.02]],
				["ville_horde_n", [28.0, 137.0, PI - 0.08, 0.02]], ["ville_maison", [-66.0, 29.0, 2.51, 0.06]],
				["ville_maison2", [-34.0, 50.0, 1.92, 0.08]], ["ville_fenetre", [-40.5, 55.0, PI / 2 + 0.2, 0.0]], ["ville_commissariat", [-30.0, 66.0, -PI / 2 + 0.35, 0.12]],
				["ville_ecole", [33.0, 30.0, -PI / 2 - 0.5, 0.1]], ["ville_poteaux", [-27.0, 40.0, PI - 0.18, 0.12]], ["ville_abribus", [-29.0, 57.5, -2.356, 0.04]],
				["ville_panneaux", [22.0, 66.0, PI + 0.15, 0.05]], ["ville_lierre", [64.0, 118.0, -2.18, 0.15]],
				["ville_valcourt", [64.0, 80.0, -0.3, 0.14]], ["ville_valcourt_in", [69.6, 68.6, 0.25, 0.04]], ["ville_valcourt_bureau", [72.0, 66.8, 0.55, 0.06]], ["ville_valcourt_jour", [68.5, 65.6, 2.05, 0.02]],
				["ville_lotissement", [-60.0, 27.0, PI / 2 + 0.25, 0.02]]]:
			if vues != "" and not (v[0] in vues.split(",")):
				continue
			P.x = v[1][0]; P.z = v[1][1]; P.yaw = v[1][2]; P.pitch = v[1][3]
			var t0 := Time.get_ticks_usec()
			Grid.flow_now(P.x, P.z)
			var t1 := Time.get_ticks_usec()
			Grid._nav_cell = -2
			Grid.update_flow(P.x, P.z)
			print("chemin des zombies : tout %.1f ms · une image %.2f ms" % [(t1 - t0) / 1000.0, (Time.get_ticks_usec() - t1) / 1000.0])
			Grid.flow_now(P.x, P.z)
			if G.act2.horde:
				G.act2.horde.warm(90.0)
				if OS.get_cmdline_user_args().has("--debug-horde2"):
					var k := 0
					for T in G.act2.horde.types:
						var a = T.ags[0]
						a.st = 3; a.x = P.x - sin(P.yaw) * 5.0 + (k - 2) * 1.2; a.z = P.z - cos(P.yaw) * 5.0; a.y = 0.0
						k += 1
					G.act2.horde._draw(0.0)
					G.act2.horde.set_process(false)
					G.act2.horde.ags.clear()
			if G.act2.horde and OS.get_cmdline_user_args().has("--debug-shoot"):
				# essai du tir : on vise la poitrine de 3 zombies du grillage, comme le ferait une balle
				var hz2 = G.act2.horde
				for i in 5:
					await get_tree().process_frame
				var o: Vector3 = G.camera.global_position
				var n := 0
				for a in hz2.ags:
					if a.st != 3 or n >= 3: continue
					var tgt := Vector3(a.x, a.y + 1.2, a.z)
					var dr := (tgt - o).normalized()
					var hh = hz2.ray_hit(o, dr, Grid.ray_t(o, dr, 150.0, true))
					print("HORDE tir ", n, " ", tgt, " → ", hh.t if hh else null, " tête ", hh.head if hh else null, " même ", hh.a == a if hh else null,
						" mur ", Grid.ray_t(o, dr, 150.0), " grillage traversé ", Grid.ray_t(o, dr, 150.0, true))
					if hh: hz2.damage(hh.a, 999.0, hh.head, o + dr * hh.t, dr)
					n += 1
				for i in 40:
					await get_tree().process_frame
			await _snap(v[0], 25)
			if G.act2.horde and OS.get_cmdline_user_args().has("--debug-horde"):
				var hz = G.act2.horde
				print("HORDE après : visible ", hz.is_visible_in_tree(), " nature ", G.act2.nature.is_visible_in_tree())
				for T in hz.types:
					var mi: MultiMeshInstance3D = null
					for c in hz.get_children():
						if c is MultiMeshInstance3D and c.multimesh == T.mm: mi = c
					print("HORDE ", T.id, " n ", T.mm.instance_count, " vis ", mi.visible if mi else null, " couches ", mi.layers if mi else 0,
						" 1er ", T.mm.get_instance_transform(0).origin if T.mm.instance_count > 0 else null)
				print("HORDE caméra ", G.camera.cull_mask, " ", G.camera.global_position)
				for a in hz.ags:
					if a.st == 3:
						var T = hz.types[a.t]
						print("HORDE grillage ", T.id, " ", a.i, " ", Vector3(a.x, a.y, a.z), " mm ", T.mm.get_instance_transform(a.i).origin, " clip ", a.clip, " ", T.mm.get_instance_custom_data(a.i))
	if _want(only, "ville") and only != "":   # étape 24 : la ville vivante (corbeaux, papiers au vent, hélicoptère, bruits lointains)
		G.cheat.noz = true
		G.cheat.god = true
		clear_zombies()
		G.act2.city_seen = true
		var V = G.vivant
		var step := 1.0 / 30.0
		var run := func(sec: float) -> void:                # sans image : la ville vit à la main
			for i in int(sec / step):
				G.time += step
				V.tick(step)
		var at := func(px: float, pz: float) -> void:
			P.x = px; P.z = pz; P.y = Rues.floor_y(px, pz); P.vx = 0.0; P.vz = 0.0
			P.global_position = Vector3(px, P.y, pz)
		at.call(28.0, 30.0)
		for i in 10: await get_tree().process_frame
		# où ils sont posés
		var kinds := {"epave": 0, "toit": 0}
		var bad := 0
		var lines := []
		for f in V.flocks:
			var k := "toit" if f.home.y > 4.0 else "epave"
			kinds[k] += f.birds.size()
			for sp in f.spots:
				var gy := Rues.floor_y(sp.x, sp.z)
				if sp.y < gy + 0.9: bad += 1
			lines.append("(%.0f, %.0f) %s %d à %.1f m" % [f.home.x, f.home.z, k, f.birds.size(), f.home.y])
		print("VILLE corbeaux : %d volées, %d oiseaux (%d sur des épaves, %d sur les toits) · posés au sol par erreur %d" % [V.flocks.size(), V._count_birds(), kinds.epave, kinds.toit, bad])
		print("VILLE volées : %s" % ", ".join(lines))
		# on approche d'une volée
		var f0: Dictionary = V.flocks[0]
		var nz0 := G.noises.size()
		at.call(f0.home.x + 6.0, f0.home.z + 3.0)
		V.events.clear()
		run.call(0.2)
		var cri := 0
		for nz in G.noises.slice(nz0):
			if nz.k == "cri": cri += 1
		var ev: Array = V.events.filter(func(e): return e.e == "envol")
		print("VILLE approche à %.1f m : envol %s (%s) · cri entendu par les morts %d" % [Vector2(P.x - f0.home.x, P.z - f0.home.z).length(), ev.size() > 0, ev[0].why if ev.size() else "-", cri])
		run.call(3.0)
		var up := 0.0
		for c in f0.birds: up = maxf(up, c.p.y - f0.home.y)
		print("VILLE après 3 s : état %s · le plus haut à %.1f m au-dessus du perchoir" % [f0.st, up])
		run.call(12.0)
		print("VILLE après 15 s : état %s · oiseaux cachés %d/%d" % [f0.st, f0.birds.filter(func(c): return not c.n.visible).size(), f0.birds.size()])
		# le joueur reste là : ils ne reviennent pas ; il s'éloigne : ils reviennent se poser
		run.call(45.0)
		print("VILLE 60 s, joueur resté à côté : état %s" % f0.st)
		at.call(f0.home.x + 35.0, f0.home.z)
		var back := 0.0
		while f0.st != "perche" and back < 60.0:
			run.call(1.0); back += 1.0
		var off := 0.0
		for c in f0.birds: off = maxf(off, c.p.distance_to(f0.spots[c.spot]))
		print("VILLE joueur éloigné à 35 m : reposés après %.0f s · écart au perchoir %.3f m · évènements %s" % [back, off, V.events.map(func(e): return e.e)])
		# un coup de feu à 30 m d'une autre volée
		var f1: Dictionary = V.flocks[V.flocks.size() - 1]
		at.call(f1.home.x + 30.0, f1.home.z)
		V.events.clear()
		G.noise(Vector3(P.x, 1.0, P.z), 40.0, "tir")
		run.call(0.2)
		ev = V.events.filter(func(e): return e.e == "envol")
		print("VILLE coup de feu à 30 m : envol %s (%s)" % [ev.size() > 0, ev[0].why if ev.size() else "-"])
		var f2: Dictionary = V.flocks[1]
		at.call(f2.home.x + 60.0, f2.home.z)
		V.events.clear()
		G.noise(Vector3(P.x, 1.0, P.z), 40.0, "tir")
		run.call(0.2)
		print("VILLE coup de feu à 60 m : envol %s" % (V.events.size() > 0))
		for f in V.flocks: V._land_all(f)
		# papiers et feuilles
		at.call(28.0, 40.0)
		for i in 20: await get_tree().process_frame
		var cam: Camera3D = G.camera
		var p0 := {}
		run.call(0.5)
		for bi in V.bits.size(): p0[bi] = V.bits[bi].p
		var air := 0
		var moved := 0.0
		for i in 30:
			run.call(1.0)
			for b in V.bits: if b.air: air += 1
		var far_n := 0
		var inside_n := 0
		for bi in V.bits.size():
			var b: Dictionary = V.bits[bi]
			if b.on: moved += b.p.distance_to(p0[bi])
			if Vector2(b.p.x - P.x, b.p.z - P.z).length() > 14.5: far_n += 1
			if not V._outdoor(b.p.x, b.p.z): inside_n += 1
		print("VILLE papiers et feuilles dehors (dehors %.2f) : %d actifs sur %d · en l'air %.1f en moyenne · %.1f m parcourus en moyenne en 30 s · trop loin %d · dans un mur ou une maison %d" % [G.act2.outside, V.bits.filter(func(b): return b.on).size(), V.bits.size(), air / 30.0, moved / maxf(1.0, V.bits.size()), far_n, inside_n])
		at.call(12.0, 66.0)                       # dans la pharmacie
		for i in 90: await get_tree().process_frame
		print("VILLE dans la pharmacie (dehors %.2f) : papiers actifs %d" % [G.act2.outside, V.bits.filter(func(b): return b.on).size()])
		at.call(28.0, 40.0)
		for i in 90: await get_tree().process_frame
		# l'hélicoptère
		V.heli_pass(Vector3(P.x, 0, P.z))
		var seen := 0
		var hmin := 1e9
		var hy := 0.0
		for i in 30:
			run.call(1.0)
			if V.heli_x.heli.visible:
				seen += 1
				hmin = minf(hmin, V.heli_x.heli.global_position.distance_to(Vector3(P.x, 1.7, P.z)))
				hy = V.heli_x.heli.global_position.y
		var hf = V.events.filter(func(e): return e.e == "helico_fin")
		print("VILLE hélicoptère : visible %d s · au plus près %.0f m (à %.0f m de haut) · fini %s · son %s · prochain dans %.0f s" % [seen, hmin, hy, hf.size() > 0, V.heli_x.snd.playing, V.heli_t])
		# les bruits du monde
		var fs := []
		for kd in ["tirs_loin", "chien", "sirene_loin"]:
			V.far_sound(kd, Vector3(P.x, 0, P.z))
			var a: AudioStreamPlayer3D = V.far[{"tirs_loin": 0, "chien": 1, "sirene_loin": 2}[kd]]
			fs.append("%s %s à %.0f m (%.1f s)" % [kd, a.playing, a.global_position.distance_to(Vector3(P.x, 6.0, P.z)), a.stream.get_length() if a.stream else 0.0])
		print("VILLE bruits lointains : %s" % ", ".join(fs))
		# le haut-parleur
		at.call(30.0, 108.0)
		for i in 30: await get_tree().process_frame
		V.hp_say()
		var subs := []
		for i in 24:
			await get_tree().process_frame
			run.call(1.0)
			var stx: String = V.subtitle()
			if stx != "" and (subs.is_empty() or subs[-1] != stx): subs.append(stx)
		print("VILLE haut-parleur près du barrage : %s · %d phrases sous-titrées : %s" % [V.hp_snd.map(func(a): return a.playing), subs.size(), " | ".join(subs)])
		V.hp_say()
		at.call(-34.0, 20.0)
		run.call(3.0)
		print("VILLE haut-parleur loin (%.0f m) : sous-titre « %s »" % [Vector3(-34, 0, 20).distance_to(V.HP[0]), V.subtitle()])
		V.reset()
		if not only.contains("sansvue"):
			G.vivant.heli_t = 1e9
			G.vivant.hp_t = 1e9
			var look := func(px: float, pz: float, tx: float, ty: float, tz: float) -> void:
				at.call(px, pz)
				P.yaw = atan2(px - tx, pz - tz)
				P.pitch = atan2(ty - (P.y + 1.6), Vector2(px - tx, pz - tz).length())
			# un endroit de la rue d'où l'on voit la volée (rien entre les deux), à r mètres
			var spot := func(f: Dictionary, r: float) -> Vector2:
				for k in 24:
					var a := k * TAU / 24.0
					var q := Vector2(f.home.x + cos(a) * r, f.home.z + sin(a) * r)
					if not V._outdoor(q.x, q.y): continue
					var eye := Vector3(q.x, Rues.floor_y(q.x, q.y) + 1.6, q.y)
					if Grid.line_of_sight(eye, f.home + Vector3(0, 0.3, 0)) and Grid.walk_clear(q.x, q.y, f.home.x, f.home.z, 0.1):
						return q
				return Vector2(f.home.x + r, f.home.z)
			var quiet := func() -> void:
				G.radio.skip()
			var fe = null
			var ft = null
			for f in V.flocks:
				if fe == null and f.home.y < 4.0 and f.home.z > 90.0: fe = f
				if ft == null and f.home.y > 4.0 and f.home.y < 7.0 and f.home.z < 100.0: ft = f
			if fe and not only.contains("vpap"):
				var q: Vector2 = spot.call(fe, 10.0)
				look.call(q.x, q.y, fe.home.x, fe.home.y, fe.home.z)
				quiet.call()
				await _snap("vivant_corbeaux_epave", 40)
				V.calm = true
				var q2: Vector2 = spot.call(fe, 2.6)
				look.call(q2.x, q2.y, fe.home.x, fe.home.y + 0.1, fe.home.z)
				quiet.call()
				await _snap("vivant_corbeaux_pres", 30)
				V.calm = false
			if ft and not only.contains("vpap"):
				var q: Vector2 = spot.call(ft, 10.5)
				look.call(q.x, q.y, ft.home.x, ft.home.y, ft.home.z)
				quiet.call()
				await _snap("vivant_corbeaux_toit", 40)
				P.pitch += 0.15
				V._flee(ft, Vector3(q.x, 0, q.y), "approche")
				for i in 30: V.tick(1.0 / 30.0)
				quiet.call()
				await _snap("vivant_corbeaux_envol", 2)
			# papiers et feuilles : on les pose devant, le vent fait le reste
			look.call(28.0, 33.0, 28.6, 0.3, 40.0)
			for i in 20: await get_tree().process_frame
			var fw := Vector3(-sin(P.yaw), 0, -cos(P.yaw))
			var k := 0
			for b in V.bits:
				var p := Vector3(P.x, 0, P.z) + fw * (1.3 + (k % 4) * 0.6) + fw.cross(Vector3.UP) * ((k % 3) - 1) * 0.7
				if V._outdoor(p.x, p.z):
					b.p = Vector3(p.x, Rues.floor_y(p.x, p.z) + 0.004 + (0.6 + (k % 2) * 0.5 if k % 3 == 0 else 0.0), p.z)
					b.air = k % 3 == 0; b.on = true; b.n.visible = true; b.still = 0.0
				k += 1
			for i in 20: V.tick(1.0 / 30.0)
			P.pitch = -0.5
			quiet.call()
			for i in 2: await get_tree().process_frame
			await _snap("vivant_papiers", 4)
			if only.contains("vpap"):
				get_tree().quit()
				return
			at.call(28.0, 40.0)
			V.heli_pass(Vector3(P.x, 0, P.z))
			V.heli.t = V.heli.dur * 0.42
			V.tick(0.0)
			var hp: Vector3 = V.heli_x.heli.global_position
			look.call(28.0, 40.0, hp.x, hp.y, hp.z)
			quiet.call()
			await _snap("vivant_helico", 6)
			look.call(30.0, 112.0, V.HP[0].x, 5.0, V.HP[0].z)
			V.hp_say(); V.hp_play = 4.0
			quiet.call()
			await _snap("vivant_hautparleur", 20)
	if only.contains("contourne"):     # essai : le joueur derrière un meuble, un zombie en face doit en faire le tour
		G.cheat.noz = true
		G.cheat.god = true
		_open_doors()
		for sc in [["bureau du sas", 8.5, 4.4, 8.5, 8.2], ["paillasse du labo", 42.0, -34.6, 42.0, -31.4],
				["étagère", 0.0, -12.5, 0.5, -15.5], ["caisses", 16.0, 9.5, 16.0, 12.0]]:
			P.x = sc[1]; P.z = sc[2]; P.yaw = 0.0; P.vx = 0.0; P.vz = 0.0
			Grid.flow_now(P.x, P.z)
			clear_zombies()
			var zb: Zombie = G.director.spawn(sc[3], sc[4], {"kind": "walk", "speed": 1.0, "hp": 400, "level": 1.0, "type": "civil"})
			zb.t = 2.0
			zb.state = "chase"
			var best := 99.0
			var when := -1.0
			for i in 900:
				await get_tree().process_frame
				P.x = sc[1]; P.z = sc[2]
				var dd := Vector2(zb.x - P.x, zb.z - P.z).length()
				if dd < best: best = dd
				if dd < 1.3 and when < 0.0: when = i * (fixed_dt if fixed_dt > 0.0 else 1.0 / 60.0)
			print("CONTOURNE %s : au plus près %.2f m, arrivé en %s" % [sc[0], best, ("%.1f s" % when) if when >= 0.0 else "JAMAIS"])
		clear_zombies()
	if only.contains("meubles"):        # outil : où sont les meubles (pour placer la fouille à la main), lignes MEUBLE
		var rx := RegEx.create_from_string("(?i)desk|cabinet|crate|bookshelf|toolbox|tool_chest|locker|casier|armoire|bureau|shelf|etagere|medical|ammo|suitcase|drawer|lit|bed|table|frigo|bench|chair|chaise")
		var seen := {}
		for n in get_tree().root.find_children("*", "Node3D", true, false):
			var nm := String(n.name)
			var m := rx.search(nm)
			if m == null or n is MeshInstance3D: continue
			var gp: Vector3 = (n as Node3D).global_position
			var key := "%s@%d,%d" % [nm.get_slice("_", 0), roundi(gp.x), roundi(gp.z)]
			if seen.has(key): continue
			seen[key] = true
			var bl := ""
			for id in G.batiments.BUILDINGS:
				var r: Array = G.batiments.BUILDINGS[id].rect
				if gp.x > r[0] and gp.x < r[2] and gp.z > r[1] and gp.z < r[3]: bl = id
			print("MEUBLE %s · (%.1f, %.2f, %.1f) · zone %s %s · parent %s" % [nm, gp.x, gp.y, gp.z, Grid.zone_at(gp.x, gp.z), bl, n.get_parent().name])
	if only.contains("bruit"):          # étape 20 : un tir attire, le couteau non, une bouteille détourne, une alarme sonne
		G.cheat.god = true
		G.cheat.noz = true
		G.act2.done_now()
		G.batiments.reset()
		clear_zombies()
		hud.sub_p.visible = false
		var st0 := {"kind": "walk", "speed": 1.0, "hp": 400, "level": 1.0, "type": "civil", "erre": true}
		var put := func(px: float, pz: float, yw: float, pose := "") -> Zombie:
			var st: Dictionary = st0.duplicate(); st.yaw = yw; st.pose = pose
			return G.director.spawn(px, pz, st)
		var run := func(n: int) -> void:
			for i in n: await get_tree().process_frame
		var stand := func(px: float, pz: float, tx: float, tz: float) -> void:
			P.x = px; P.z = pz; P.vx = 0.0; P.vz = 0.0; P.yaw = atan2(px - tx, pz - tz); P.pitch = 0.0
			Grid.flow_now(P.x, P.z)
		# la grande rue des urgences : le joueur à l'ouest, un zombie qui erre à 14 m, tourné vers l'est (dos au joueur)
		var A := Vector2(14.0, 89.5)
		var free_near := func(c: Vector2) -> Vector2:
			for r in range(0, 6):
				for k in 16:
					var q := c + Vector2.from_angle(k * TAU / 16.0) * r * 0.5
					if Grid.walkable(Grid.cell_at(q.x, q.y)) and Grid.walkable(Grid.cell_at(q.x + 0.4, q.y)) and Grid.walkable(Grid.cell_at(q.x - 0.4, q.y)) and Grid.walkable(Grid.cell_at(q.x, q.y + 0.4)) and Grid.walkable(Grid.cell_at(q.x, q.y - 0.4)):
						return q
			return c
		A = free_near.call(A)
		var B1: Vector2 = free_near.call(A + Vector2(14.0, 0.0))
		var B2: Vector2 = free_near.call(A + Vector2(16.0, 1.0))
		print("BRUIT places : joueur %s · zombie %s · 2e zombie %s" % [A, B1, B2])
		stand.call(A.x, A.y, A.x + 14.0, A.y)
		var zb: Zombie = put.call(B1.x, B1.y, PI / 2)
		zb.erre_wait = 99.0
		await run.call(30)
		if only.contains("seulvues"): clear_zombies()
		while not only.contains("seulvues"):        # (rendu logiciel : 1 image/s, les essais se font sans image)
			# 1) le couteau : presque rien
			G.weapons.knife_start()
			await run.call(180)
			print("BRUIT couteau : état %s · cherche %s · a bougé %.2f m" % [zb.state, zb.alert_t > 0.0, Vector2(zb.x, zb.z).distance_to(B1)])
			# 2) un coup de feu (Springfield XD : %d m de marche)
			var d0 := Vector2(zb.x - P.x, zb.z - P.z).length()
			G.noise(Vector3(P.x, 1.0, P.z), float(G.WEAPONS.xd.bruit), "tir")
			await run.call(20)
			print("BRUIT tir : il cherche %s (%.1f s)" % [zb.alert_t > 0.0 or zb.state == "chase", zb.alert_t])
			await run.call(400)
			print("BRUIT tir : état %s · distance %.1f → %.1f m" % [zb.state, d0, Vector2(zb.x - P.x, zb.z - P.z).length()])
			# 3) la bouteille : un autre zombie, dos tourné ; on la lance à 10 m sur le côté, il va voir là-bas
			clear_zombies()
			stand.call(A.x, A.y, A.x + 14.0, A.y)
			zb = put.call(B2.x, B2.y, PI / 2)
			zb.erre_wait = 99.0
			await run.call(20)
			P.yaw = atan2(-1.0, -0.35); P.pitch = 0.05
			P.jets = ["bouteille"]
			G.bruit.throw()
			var land := Vector3.INF
			for i in 240:
				await get_tree().process_frame
				if G.bruit.flying.is_empty():
					land = G.bruit.last_land
					break
			print("BRUIT bouteille : tombée à %s (%.1f m du joueur) · reste %d à lancer" % [land, Vector2(land.x - P.x, land.z - P.z).length() if land != Vector3.INF else -1.0, P.jets.size()])
			await run.call(10)
			var dl0 := Vector2(zb.x - land.x, zb.z - land.z).length()
			print("BRUIT bouteille : il cherche %s · cible à %.1f m de la bouteille" % [zb.alert_t > 0.0, zb.alert_p.distance_to(Vector2(land.x, land.z))])
			stand.call(A.x - 22.0, A.y, A.x - 40.0, A.y)          # le joueur s'est éloigné sans bruit (hors de vue)
			Grid.flow_now(P.x, P.z)
			await run.call(360)
			print("BRUIT bouteille : état %s · distance à la bouteille %.1f → %.1f m" % [zb.state, dl0, Vector2(zb.x - land.x, zb.z - land.z).length()])
			# un chasseur qui ne voit pas le joueur : la bouteille le détourne aussi
			var hid := Vector2.INF
			stand.call(A.x, A.y, A.x + 14.0, A.y)
			for j in range(-16, 17):
				for i in range(-18, 19):
					var c := Vector2(A.x + i + 0.5, A.y + j + 0.5)
					if hid == Vector2.INF and Grid.walkable(Grid.cell_at(c.x, c.y)) and not Grid.line_of_sight(Relief.p(c.x, 1.6, c.y), Relief.p(P.x, 1.5, P.z)) and Grid.walk_dist(c.x, c.y) > 4.0 and Grid.walk_dist(c.x, c.y) < 16.0:
						hid = c
			if hid != Vector2.INF:
				clear_zombies()
				var zc: Zombie = G.director.spawn(hid.x, hid.y, {"kind": "walk", "speed": 1.0, "hp": 400, "level": 1.0, "type": "civil"})
				zc.t = 2.0; zc.state = "chase"; zc.position.y = 0.0
				G.noise(Vector3(hid.x + 3.0, 0.2, hid.y), 15.0, "leurre")
				print("BRUIT chasseur caché à %s : détourné %s (il reprend la chasse ensuite : %s)" % [hid, zc.state == "erre" and zc.hunter, zc.hunter])
			else:
				print("BRUIT chasseur caché : pas de place trouvée")
			break
		# 4) l'alarme de voiture : une balle dans la carrosserie
		clear_zombies()
		G.bruit._ensure_alarms()
		print("BRUIT alarmes : %d voitures" % G.bruit.alarms.size())
		if not G.bruit.alarms.is_empty():
			var al: Dictionary = G.bruit.alarms[0]
			var cp := Vector2(al.x, al.z)
			var zp := Vector2.INF
			var fa: Dictionary = Grid.sound_field(cp.x, cp.y, 20.0)
			for c in fa:
				if fa[c] > 120 and fa[c] < 170 and Grid.walkable(c):
					zp = Vector2(Grid.OX + c % Grid.NX + 0.5, Grid.OZ + c / Grid.NX + 0.5); break
			var sp2 := cp + Vector2(6.0, 6.0)
			for c in fa:
				if fa[c] > 70 and fa[c] < 95 and Grid.walkable(c) and Grid.line_of_sight(Vector3(Grid.OX + c % Grid.NX + 0.5, 1.6, Grid.OZ + c / Grid.NX + 0.5), Relief.p(cp.x, 0.8, cp.y)):
					sp2 = Vector2(Grid.OX + c % Grid.NX + 0.5, Grid.OZ + c / Grid.NX + 0.5); break
			stand.call(sp2.x, sp2.y, cp.x, cp.y)
			var za: Zombie = put.call(zp.x, zp.y, atan2(zp.x - cp.x, zp.y - cp.y)) if zp != Vector2.INF else null
			if za: za.erre_wait = 99.0
			await run.call(20)
			var sp0: float = G.director.spike_v
			G.bruit.impact(Vector3(al.x, 0.8, al.z))
			var blink := 0.0
			for i in 40:
				await get_tree().process_frame
				blink = maxf(blink, al.lights[0].light_energy)
			print("BRUIT alarme : sonne %s · %.1f s · clignotants %.1f · menace %.2f → %.2f" % [G.bruit.ringing() == 1, al.t, blink, sp0, G.director.spike_v])
			if za and not only.contains("seulvues"):
				var dz0 := za.position.distance_to(Vector3(al.x, za.position.y, al.z))
				await run.call(420)
				print("BRUIT alarme : le zombie va voir %s · distance à la voiture %.1f → %.1f m (état %s, cherche %.1f s, mort %s)" % [za.alert_t > 0.0 or za.state == "chase" or za.state == "attack", dz0, za.position.distance_to(Vector3(al.x, za.position.y, al.z)), za.state, za.alert_t, za.dead])
			if not only.contains("sansvue"):
				P.pitch = -0.05
				await _snap("alarme", 6)
		# 5) les poses : penché sur un corps, tourné vers un mur
		clear_zombies()
		for a2 in G.bruit.alarms: G.bruit._alarm_off(a2)
		stand.call(A.x, A.y, A.x + 6.0, A.y + 1.5)
		var zp: Zombie = put.call(A.x + 5.5, A.y + 1.8, 0.15, "corps")
		var mp: Vector2 = free_near.call(A + Vector2(9.0, 4.0))
		var mbest := 99.0
		for j in range(-8, 9):
			for i in range(-4, 12):
				var c := Vector2(A.x + i + 0.5, A.y + j + 0.5)
				if not Grid.walkable(Grid.cell_at(c.x, c.y)) or not Grid.line_of_sight(Relief.p(A.x, 1.6, A.y), Relief.p(c.x, 1.2, c.y)): continue
				for k in 8:
					var r := Grid.ray_t(Relief.p(c.x, 1.0, c.y), Vector3(sin(k * TAU / 8.0), 0, cos(k * TAU / 8.0)), 1.5)
					if r < 1.4 and r > 0.3 and absf(c.distance_to(A) - 7.0) < mbest:
						mbest = absf(c.distance_to(A) - 7.0); mp = c
		var zm: Zombie = put.call(mp.x, mp.y, 0.0, "mur")
		P.torch_on = true
		await run.call(20)
		var hips := zp.skel.global_transform * zp.skel.get_bone_global_pose(Zombie._bone(zp.skel, "Hips")).origin
		var hd := zp.head_pos()
		var fw := Vector3(sin(zp.yaw), 0, cos(zp.yaw))
		print("BRUIT penché : tête %.2f m devant le bassin, %.2f m de haut · corps à %.2f m devant ses pieds" % [(hd - hips).dot(fw), hd.y, (zp.body.global_position - zp.global_position).dot(fw) if zp.body else -1.0])
		var bsk: Skeleton3D = zp.body.find_children("*", "Skeleton3D", true, false)[0]
		var bh := bsk.global_transform * bsk.get_bone_global_pose(Zombie._bone(bsk, "Hips")).origin
		print("BRUIT penché : bassin du corps à %.2f m devant ses pieds, %.2f m de côté" % [(bh - zp.global_position).dot(fw), (bh - zp.global_position).dot(Vector3(fw.z, 0, -fw.x))])
		print("BRUIT mur : en (%.1f, %.1f), case libre %s, mur à %.2f m devant lui (posé en %.1f, %.1f)" % [zm.x, zm.z, Grid.walkable(Grid.cell_at(zm.x, zm.z)), Grid.ray_t(Relief.p(zm.x, 1.0, zm.z), Vector3(sin(zm.yaw), 0, cos(zm.yaw)), 5.0), mp.x, mp.y])
		if not only.contains("sansvue"):
			await _snap("poses", 20)
		clear_zombies()
		# la sauvegarde garde les objets à lancer
		P.jets = ["brique", "bouteille"]
		G.demo = false
		var wrote: bool = G.sauve.write("essai")
		P.jets = []
		var back = G.sauve.load_game()
		print("BRUIT sauvegarde : écrite %s · relue %s · objets à lancer %s" % [wrote, back, P.jets])
		G.sauve.erase()
		G.demo = true
		G.mode = "play"
	if only.contains("carte"):          # outil : plan des cases (. libre, o meuble, # mur) autour de quelques lieux
		for c in [["police", -21, 56, -1, 73], ["plan", 45, -69, 63, -55]]:
			print("CARTE %s x %d..%d" % [c[0], c[1], c[3]])
			for j in range(c[2], c[4]):
				var row := ""
				for i in range(c[1], c[3]):
					var cc := Grid.cell_at(i + 0.5, j + 0.5)
					row += "." if Grid.walkable(cc) else ("#" if Grid.solid[cc] >= 3.0 else "o")
				print("CARTE z%4d %s" % [j, row])
	if only.contains("fouille"):        # étape 21 : chaque point se fouille depuis une case libre, en maintenant utiliser
		G.cheat.god = true
		G.cheat.noz = true
		G.act2.done_now()
		clear_zombies()
		hud.sub_p.visible = false
		var F = G.fouille
		var run := func(n: int) -> void:
			for i in n: await get_tree().process_frame
		var go := func(sp: Dictionary) -> void:
			P.x = sp.front.x; P.z = sp.front.y; P.vx = 0.0; P.vz = 0.0
			P.yaw = atan2(sp.front.x - sp.p.x, sp.front.y - sp.p.z); P.pitch = -0.35
			P.y = Rues.floor_y(P.x, P.z)
		F.reset()
		var bad := 0
		var per := {}
		for sp in F.spots:
			go.call(sp)
			var it = F.interact()
			var ok: bool = it != null and String(it.id) == String(sp.id)
			var w := Grid.walkable(Grid.cell_at(sp.front.x, sp.front.y))
			var g := String(sp.id).get_slice("_", 0)
			per[g] = int(per.get(g, 0)) + 1
			if not ok or not w:
				bad += 1
				print("FOUILLE ✗ %s (%s) : case libre %s · trouvé %s · devant (%.2f, %.2f) → (%.2f, %.2f)" % [sp.id, sp.kind, w, it.id if it != null else "rien", sp.front.x, sp.front.y, sp.p.x, sp.p.z])
				for j in range(-5, 6):
					var row := ""
					for i in range(-6, 7):
						var cx: float = floorf(sp.p.x) + i + 0.5
						var cz: float = floorf(sp.p.z) + j + 0.5
						row += ("X" if i == 0 and j == 0 else ("." if Grid.walkable(Grid.cell_at(cx, cz)) else ("#" if Grid.is_wall(Grid.cell_at(cx, cz)) else "o")))
					print("FOUILLE   z%4d %s" % [floori(sp.p.z) + j, row])
		print("FOUILLE points : %d · ratés %d · par lieu %s" % [F.spots.size(), bad, per])
		# maintenir : 0,6 s puis on lâche → rien ; on maintient jusqu'au bout → fouillé, la porte s'ouvre
		var sc: Dictionary = F.spots.filter(func(q): return q.id == "sas_casier")[0]
		go.call(sc)
		var it2 = F.interact()
		for i in 6: P.hold_tick(it2, true, 0.1)
		var mid: float = P.hold_k
		P.hold_tick(it2, false, 0.1)
		print("FOUILLE lâché à %.0f %% : fouillé %s · barre %.2f" % [mid * 100.0, sc.done, P.hold_k])
		var n := 0
		while not sc.done and n < 40:
			P.hold_tick(F.interact() if not sc.done else null, true, 0.05); n += 1
		await run.call(60)
		print("FOUILLE maintenu %.2f s : fouillé %s · porte %.0f° · trouvé %s · encore proposé %s" % [n * 0.05, sc.done, rad_to_deg(sc.open.rotation.y), F.last_got, F.interact() != null and F.interact().id == "sas_casier"])
		# ce qu'on trouve : 2000 tirages par sorte, munitions pleines puis vides
		for full in [true, false]:
			for g2 in P.guns:
				g2.mags = G.weapons.new_gun(g2.id).mags if full else []
				g2.mag = int(G.WEAPONS[g2.id].mag) if full else 0
			if not full: P.ammo = {}
			for kd in ["casier", "caisse_mil", "trousse", "corps_soldat", "bureau"]:
				var cnt := {"rien": 0}
				for i in 2000:
					var r: Array = F.roll(kd)
					if r.is_empty(): cnt.rien += 1
					for x in r: cnt[x] = int(cnt.get(x, 0)) + 1
				var line := PackedStringArray()
				for k2 in cnt: line.append("%s %d %%" % [k2, roundi(cnt[k2] / 20.0)])
				print("FOUILLE butin %s (%s) : %s" % [kd, "plein" if full else "à sec", ", ".join(line)])
		# fouiller pour de vrai : les munitions arrivent
		var r0: int = G.weapons.loose(G.weapons.cal(P.guns[0].id))
		var got_any := 0
		for sp in F.spots:
			if sp.done: continue
			if sp.kind in ["caisse_mil", "munitions"]:
				go.call(sp); F.search(sp)
				if F.last_got.size() > 0: got_any += 1
		print("FOUILLE caisses de l'armée : %d sur %d donnent quelque chose · réserve %d → %d" % [got_any, F.spots.filter(func(q): return q.kind in ["caisse_mil", "munitions"]).size(), r0, G.weapons.loose(G.weapons.cal(P.guns[0].id))])
		# la sauvegarde garde ce qui est fouillé
		G.demo = false
		var d0: Array = F.done.duplicate()
		var wrote: bool = G.sauve.write("essai")
		F.reset()
		var back = G.sauve.load_game()
		print("FOUILLE sauvegarde : écrite %s · relue %s · %d fouillés avant, %d après · casier ouvert %s" % [wrote, back, d0.size(), F.done.size(), absf(sc.open.rotation.y) > 1.0])
		G.sauve.erase()
		G.demo = true
		G.mode = "play"
		G.cheat.god = true
		G.cheat.noz = true
		if not only.contains("sansvue"):
			F.reset()
			# (pas l'hôpital ni plusieurs lieux de la ville : le rendu logiciel d'ici manque de mémoire)
			for v in [["sas_casier", "casier", 0.9, 0.35, 0.0], ["sas_trousse", "trousse", 1.2, -0.35, -0.1], ["labo_medecin", "corps", 1.7, 0.3, -0.95], ["labo_classeur", "classeur", 1.3, -0.45, -0.45], ["maison_commode", "commode", 1.4, 0.5, -0.4]]:
				if only.contains("meubles") and not ["casier", "trousse", "classeur"].has(v[1]): continue
				clear_zombies()
				var sp: Dictionary = F.spots.filter(func(q): return q.id == v[0])[0]
				var fw: Vector2 = (sp.front - Vector2(sp.p.x, sp.p.z)).normalized()
				var side: Vector2 = Vector2(fw.y, -fw.x)
				var at: Vector2 = Vector2(sp.p.x, sp.p.z) + fw * float(v[2]) + side * float(v[3])
				P.x = at.x; P.z = at.y; P.y = Rues.floor_y(at.x, at.y)
				P.yaw = atan2(at.x - sp.p.x, at.y - sp.p.z); P.pitch = float(v[4])
				P.torch_on = true
				var it3 = F.interact()
				if it3 != null and v[1] != "corps":
					for i in 5: P.hold_tick(it3, true, 0.12)
					P.hold_freeze = true
				await _snap("fouille_" + v[1] + "_avant", 8)
				P.hold_freeze = false
				if it3 != null:
					while not sp.done: P.hold_tick(F.interact(), true, 0.1)
				await run.call(30)
				await _snap("fouille_" + v[1], 6)
	if only.contains("documents"):      # étape 22 : documents posés, lus, écoutés, rangés dans la fouille, sauvegardés
		G.cheat.god = true
		G.cheat.noz = true
		G.act2.done_now()
		clear_zombies()
		hud.sub_p.visible = false
		var D = G.docs
		var run := func(n: int) -> void:
			for i in n: await get_tree().process_frame
		var stand_near := func(p: Vector3) -> bool:
			var best := Vector2(1e9, 0); var bq := Vector2.ZERO
			for r in range(1, 9):
				for k in 16:
					var q := Vector2(p.x, p.z) + Vector2.from_angle(k * TAU / 16.0) * r * 0.18
					if Grid.walkable(Grid.cell_at(q.x, q.y)) and q.distance_to(Vector2(p.x, p.z)) < best.x:
						best.x = q.distance_to(Vector2(p.x, p.z)); bq = q
				if best.x < 1e8: break
			if best.x > 1e8: return false
			P.x = bq.x; P.z = bq.y; P.y = Rues.floor_y(bq.x, bq.y); P.vx = 0.0; P.vz = 0.0
			P.yaw = atan2(bq.x - p.x, bq.y - p.z); P.pitch = -0.6
			return true
		# les vérifications sans image (en capture, on va droit aux images : 20 téléportations sans rendu puis une image
		# font monter la mémoire du rendu logiciel au-delà de 12 Go)
		if only.contains("sansvue") or only.contains("doctest"):
			D.reset()
			var bad := 0
			for d in D.docs:
				if d.node == null:
					print("DOCUMENTS %s (%s) : rangé dans « %s » (fouille)" % [d.id, d.kind, d.fouille])
					continue
				var ok: bool = stand_near.call(d.p)
				var it = D.interact()
				var got: bool = ok and it != null and D._near() != null and D._near().id == d.id
				var line := "DOCUMENTS %s (%s, quête %d) : posé sur %s à %.2f m · ramassable %s" % [d.id, d.kind, int(d.quete), d.on, d.p.y - Rues.floor_y(d.p.x, d.p.z), got]
				if not got or (String(d.at[3]) == "sur" and d.on == "sol"):
					bad += 1; line = "✗ " + line
					for mi in find_children("*", "MeshInstance3D", true, false):
						var bb: AABB = mi.global_transform * mi.get_aabb()
						if bb.size.x < 8 and bb.size.z < 8 and Vector2(bb.get_center().x, bb.get_center().z).distance_to(Vector2(d.p.x, d.p.z)) < 2.0 and bb.end.y < 2.0 and bb.end.y > 0.3:
							print("DOCUMENTS     près : %s/%s centre (%.2f, %.2f) taille (%.2f × %.2f) dessus %.2f" % [mi.get_parent().name, mi.name, bb.get_center().x, bb.get_center().z, bb.size.x, bb.size.z, bb.end.y])
				print(line)
			for t in G.docs.find_children("Ecrit_*", "MeshInstance3D", false, false):
				var n := Vector3(sin(t.rotation.y), 0, cos(t.rotation.y))
				var front: Vector3 = t.global_position + n * 0.5
				var back: Vector3 = t.global_position - n * 0.3
				var good := Grid.walkable(Grid.cell_at(front.x, front.z)) and not Grid.walkable(Grid.cell_at(back.x, back.z))
				if not good:
					bad += 1
					var fc = Grid.cell_at(front.x, front.z)
					print("DOCUMENTS     case devant %s hauteur %.2f" % [fc, Grid.solid[fc] if fc is int and fc >= 0 and fc < Grid.solid.size() else -1.0])
					for nn in get_tree().root.find_children("*", "Node3D", true, false):
						if nn is Node3D and nn.is_inside_tree() and Vector2(nn.global_position.x, nn.global_position.z).distance_to(Vector2(front.x, front.z)) < 0.7 and not nn is MeshInstance3D:
							print("DOCUMENTS     près de la case : %s (%s)" % [nn.get_path(), nn.get_class()])
				print("DOCUMENTS %s %s : devant libre %s, mur derrière %s" % ["" if good else "✗", t.name, Grid.walkable(Grid.cell_at(front.x, front.z)), not Grid.walkable(Grid.cell_at(back.x, back.z))])
			print("DOCUMENTS posés : %d · ratés %d" % [D.docs.size(), bad])
			print("DOCUMENTS scènes : %s · soldats du dernier carré %d" % [G.recit.scenes.keys(), int(G.recit.scenes.get("carre_corps", 0))])
			for k in ["camp", "barricade", "bureau", "carre", "porte"]:
				var sp: Vector3 = G.recit.scenes[k]
				print("DOCUMENTS scène %s : %d objets à moins de 3 m" % [k, G.recit.get_children().filter(func(n): return n is Node3D and Vector2(n.position.x, n.position.z).distance_to(Vector2(sp.x, sp.z)) < 3.0).size()])
			# lire : le jeu s'arrête, la feuille s'affiche ; reposer
			D.read(D.by_id.d04)
			await run.call(3)
			print("DOCUMENTS lecture : mode %s · feuille %s · trouvés %d" % [G.mode, D.sheet.visible, D.found.size()])
			D.close()
			print("DOCUMENTS reposé : mode %s" % G.mode)
			# écouter : la voix et le sous-titre
			D.listen(D.by_id.d05)
			await run.call(10)
			print("DOCUMENTS dictaphone : joue %s · sous-titre « %s… » · qui %s" % [G.radio.playing, G.radio.subtitle().substr(0, 40), G.radio.speaker()])
			G.radio.skip()
			# rangé dans un meuble : on le trouve en fouillant
			var sc: Dictionary = G.fouille.spots.filter(func(q): return q.id == "maison_commode")[0]
			G.fouille.search(sc)
			print("DOCUMENTS fouille de la commode : document ouvert %s · mode %s" % [D.reading.id if D.reading else "aucun", G.mode])
			D.close()
			# la liste dans la pause
			G.mode = "play"; pause()
			D.open_list()
			await run.call(2)
			print("DOCUMENTS liste : %s · lignes %d" % [D.list_count.text, D.list_box.get_child_count()])
			D.close_list(); resume()
			# sauvegarde
			G.demo = false
			var f0: Array = D.found.duplicate()
			var wrote: bool = G.sauve.write("essai")
			D.reset()
			var back = G.sauve.load_game()
			print("DOCUMENTS sauvegarde : écrite %s · relue %s · trouvés %s → %s" % [wrote, back, f0, D.found])
			G.sauve.erase()
		G.demo = true; G.mode = "play"; G.cheat.god = true; G.cheat.noz = true
		if not only.contains("sansvue"):
			D.reset()
			clear_zombies()
			var pa: bool = not (only.contains("docscenes") or only.contains("docville"))      # captures en deux fois (mémoire)
			var pb: bool = not only.contains("doclire")
			for v in ([["d04", "rapport"], ["d09", "lettre"], ["d10", "photo"]] if pa else []):
				D.read(D.by_id[v[0]])
				await _snap("doc_" + v[1], 4)
				D.close()
			if pa:
				G.mode = "play"; pause(); D.open_list(); await _snap("doc_liste", 4); D.close_list(); resume()
			for v in ([] if not pa else [["d04", "labo", 1.3], ["d12", "affiche", 1.4], ["d02", "carnet", 1.2]]):
				D.reset(); clear_zombies()
				var d: Dictionary = D.by_id[v[0]]
				stand_near.call(d.p)
				# recul jusqu'à environ 1,3 m (ou 1,8 m pour l'affiche) s'il y a de la place, regard posé sur le papier
				var dir := Vector2(P.x - d.p.x, P.z - d.p.z)
				if d.on == "mur": dir = Vector2(sin(d.node.rotation.y), cos(d.node.rotation.y))
				dir = dir.normalized() if dir.length() > 0.01 else Vector2(0, 1)
				var want: float = 1.8 if d.on == "mur" else 1.3
				for st in range(int(want / 0.1), 3, -1):
					var q := Vector2(d.p.x, d.p.z) + dir * st * 0.1
					if Grid.walkable(Grid.cell_at(q.x, q.y)):
						P.x = q.x; P.z = q.y; P.y = Rues.floor_y(q.x, q.y); break
				var fl := Vector2(P.x - d.p.x, P.z - d.p.z).length()
				P.yaw = atan2(P.x - d.p.x, P.z - d.p.z)
				P.pitch = -atan2(P.y + 1.62 - d.p.y, maxf(fl, 0.2))
				P.torch_on = true
				await _snap("doc_place_" + v[1], 8)
			for scn in ([["camp", Vector3(5.2, 0, 9.6), Vector3(1.2, 0, 7.0)], ["barricade", Vector3(28.5, 0, -24.6), Vector3(23.5, 0, -23.2)],
					["bureau", Vector3(48.3, 0, -29.2), Vector3(44.4, 0, -30.8)], ["trainee", Vector3(36.4, 0, -25.2), Vector3(37.8, 0, -16.5)],
					["carre", Vector3(-63.6, 0, -47.6), Vector3(-67.2, 0, -47.0)], ["porte", Vector3(68.6, 0, 67.6), Vector3(71.6, 0, 65.6)]] if pb else []):
				# « docville » : seulement les scènes de la ville (carré, porte) et l'écriture des gaines ; « docscenes » : les 4 du complexe
				var ville: bool = scn[0] in ["carre", "porte"]
				if (only.contains("docville") and not ville) or (only.contains("docscenes") and ville): continue
				if only.contains("seulcamp") and scn[0] != "camp": continue
				D.reset(); clear_zombies()
				var a: Vector3 = scn[1]; var b: Vector3 = scn[2]
				P.x = a.x; P.z = a.z; P.y = Rues.floor_y(a.x, a.z); P.vx = 0.0; P.vz = 0.0
				P.yaw = atan2(a.x - b.x, a.z - b.z); P.pitch = -0.38
				P.torch_on = true
				await _snap("scene_" + scn[0], 10)
			var tg = G.docs.find_child("Ecrit_t_gaines", false, false)
			if tg and pb and not only.contains("docscenes"):
				var n := Vector3(sin(tg.rotation.y), 0, cos(tg.rotation.y))
				P.x = tg.global_position.x + n.x * 3.2; P.z = tg.global_position.z + n.z * 3.2; P.y = Rues.floor_y(P.x, P.z)
				P.yaw = atan2(n.x, n.z); P.pitch = 0.05
				D.listen(D.by_id.d03)
				await _snap("doc_gaines", 30)
				G.radio.skip()
	if only.contains("souffle"):        # étape 23 : endurance, souffle, visée qui tremble, souffle retenu, lampe secouée
		G.cheat.god = true
		G.cheat.noz = true
		clear_zombies()
		var I = G.inp
		var step := 1.0 / 60.0
		var walk := func(sec: float, run: bool) -> void:          # sans image : on fait tourner l'endurance à la main
			for i in int(sec / step):
				P.vx = 0.0 if not run else 6.4; P.vz = 0.0
				P._stamina_tick(step, run and not P.winded, I)
				P.sprinting = run and not P.winded
		P.stamina = 1.0; P.winded = false; P.puff = 0.0; P.heard = {}
		var t := 0.0
		while not P.winded and t < 20.0:
			walk.call(step, true); t += step
		print("SOUFFLE sprint depuis le plein : à bout après %.1f s · endurance %.2f · essoufflement %.2f · souffles forts entendus %d" % [t, P.stamina, P.puff, int(P.heard.get("fort", 0))])
		var t2 := 0.0
		while P.winded and t2 < 30.0:
			walk.call(step, true); t2 += step                   # on appuie toujours sur sprint : refusé
		print("SOUFFLE sprint refusé à bout pendant %.1f s (reprise à 35 %%) · endurance %.2f" % [t2, P.stamina])
		var t3 := 0.0
		P.vx = 1.5
		while P.stamina < 0.999 and t3 < 30.0:
			P._stamina_tick(step, false, I); t3 += step
		print("SOUFFLE endurance pleine en marchant après %.1f s de plus · souffles %s" % [t3, P.heard])
		walk.call(6.0, false)
		print("SOUFFLE au repos : essoufflement %.2f · souffles %s" % [P.puff, P.heard])
		# la visée qui tremble
		P.ads = 1.0
		P.puff = 0.0
		var amp := func() -> float:
			var m := 0.0
			for i in 120:
				G.time += step
				m = maxf(m, P.aim_sway().length())
			return m
		var rest: float = amp.call()
		P.puff = 1.0
		var tired: float = amp.call()
		# souffle retenu : il faut une arme à lunette
		var zid := ""
		for k in G.WEAPONS:
			if G.WEAPONS[k].get("zoom", 0): zid = k; break
		var g0: Dictionary = P.gun().duplicate()
		P.gun().id = zid
		I.sprint_k = true
		P.heard = {}
		for i in 30: P._stamina_tick(step, false, I)
		var held: float = amp.call()
		var hold_len := 0.0
		while P.held_b > 0.0 and hold_len < 10.0:
			P._stamina_tick(step, false, I); hold_len += step
		I.sprint_k = false
		var after: float = amp.call()
		print("SOUFFLE visée (lunette %s) : tremblement au calme %.4f · après la course %.4f · souffle retenu %.4f · retenu %.1f s puis relâché %.4f · %s" % [zid, rest, tired, held, hold_len + 0.5, after, P.heard])
		P.gun().id = g0.id
		P.ads = 0.0; P.puff = 0.0; P.hold_cool = 0.0
		# lampe secouée
		P.torch_on = true
		P.battery = 12.0; P.shake_boost = 0.0
		var lows := 0
		for i in 240:
			P._torch_tick(step, I); G.time += step
			if P.torch_k < 0.2: lows += 1
		P.shake_lamp()
		var lows2 := 0
		for i in 240:
			P._torch_tick(step, I); G.time += step
			if P.torch_k < 0.2: lows2 += 1
		P.battery = 0.0; P.shake_boost = 0.0
		for i in 60: P._torch_tick(step, I)
		var k0: float = P.torch_k
		P.shake_cd = 0.0; P.shake_lamp()
		for i in 30: P._torch_tick(step, I)
		print("SOUFFLE lampe à 12 %% : images presque éteintes sur 4 s %d avant, %d après l'avoir secouée · vide : %.2f → %.2f secouée" % [lows, lows2, k0, P.torch_k])
		P.battery = 100.0; P.shake_boost = 0.0
		# pièce fermée
		var where := []
		for q in [["sas", Vector2(9.5, 9.0)], ["rue", Vector2(30.0, 40.0)], ["pharmacie", Vector2(12.0, 66.0)], ["commissariat", Vector2(-17.0, 64.0)], ["métro", Vector2(-66.0, -47.0)]]:
			P.x = q[1].x; P.z = q[1].y
			where.append("%s %s (%s)" % [q[0], P.enclosed(), Grid.zone_at(P.x, P.z)])
		print("SOUFFLE pièce fermée : %s" % ", ".join(where))
		P.x = 9.5; P.z = 9.0; P.stamina = 0.0; P.winded = true; P.puff = 1.0
		await get_tree().process_frame; await get_tree().process_frame
		print("SOUFFLE voile (sans image) : essoufflement %.2f · voile %.2f · mode %s" % [P.puff, float(hud.fx_mat.get_shader_parameter("puff")), G.mode])
		if not only.contains("sansvue"):
			P.x = 9.5; P.z = 9.0; P.y = Rues.floor_y(P.x, P.z); P.yaw = PI; P.pitch = -0.1; P.vx = 0.0; P.vz = 0.0
			P.stamina = 1.0; P.puff = 0.0; P.winded = false
			await _snap("souffle_repos", 12)
			P.stamina = 0.0; P.winded = true; P.puff = 1.0
			await _snap("souffle_a_bout", 4)
			print("SOUFFLE voile : essoufflement %.2f · voile %.2f" % [P.puff, float(hud.fx_mat.get_shader_parameter("puff"))])
	if only.contains("butin"):          # munitions et trousses lâchées par les zombies, ramassées en marchant dessus
		G.cheat.noz = true
		G.cheat.god = true
		P.x = 9.5; P.z = 12.0; P.yaw = 0.0; P.pitch = -0.32
		_open_doors()
		var g0: Dictionary = P.gun()
		P.ammo = {"9mm": 10}; g0.mag = 5
		P.hp = 38.0; P.meds = 0
		var n_ammo := 0
		var n_med := 0
		for i in 40:
			var zb := spawn_front(1.6 + (i % 4) * 0.5, -0.9 + (i % 3) * 0.9)
			G.weapons.damage_zombie(zb, 1e6, i % 5 == 0, "gun", Vector3(zb.x, 1.2, zb.z))
		for it in G.loot.items:
			if it.kind == "ammo": n_ammo += 1
			else: n_med += 1
		print("BUTIN 40 zombies : %d boîtes de munitions, %d trousses (chance actuelle %.0f %%)" % [n_ammo, n_med, G.loot.chance() * 100.0])
		if n_med == 0:
			G.loot.drop("med", P.x - 0.2, P.z - 1.8)
		await _snap("butin", 40)
		var res0: int = G.weapons.loose("9mm")
		var keep: Array = G.loot.items.duplicate()
		for it in keep:
			P.x = it.x; P.z = it.z
			for f in 3:
				await get_tree().process_frame
		print("BUTIN ramassé : 9 mm dans le sac %d → %d · trousses %d · au sol %d" % [res0, G.weapons.loose("9mm"), P.meds, G.loot.items.size()])
		var hp0: float = P.hp
		P.use_med()
		for f in 60:
			await get_tree().process_frame
		print("BUTIN trousse : vie %.0f → %.0f (reste %d)" % [hp0, P.hp, P.meds])
		P.x = 9.5; P.z = 12.0
		clear_zombies()
		G.loot.reset()
		P.hp = 100.0
	if _want(only, "pause"):
		pause()
		await _snap("pause", 10)
	if only.contains("bench"):        # mesure : temps réel par image à 5 endroits (pas dans les captures normales)
		G.cheat.noz = true
		_open_doors()
		G.quest.give_items()
		G.quest.power_now()
		for v in [["sas", [9.5, 12.0, 0.0]], ["labo", GOTO.labo], ["plan", GOTO.plan],
				["ville", [28.0, 22.0, PI]], ["carrefour", [24.0, 79.0, -PI / 2 + 0.3]]]:
			if only != "bench" and not only.contains("bench_" + v[0]) and v[0] != "carrefour":
				continue            # --only=bench_ville : seulement certains endroits
			if v[0] == "ville" or (v[0] == "carrefour" and not only.contains("bench_ville") and only != "bench"):
				demo_do("ville")        # dehors : la scène la plus lourde (forêts, immeubles, voitures)
			P.x = v[1][0]; P.z = v[1][1]; P.yaw = v[1][2]; P.pitch = 0.0
			Grid.flow_now(P.x, P.z)
			clear_zombies()
			var ty := ["soldat", "hazmat", "civil", "soldat", "hazmat"]
			var k := 0
			for s in [[4.5, -0.8], [6.5, 1.2], [8.5, -1.5], [10.0, 0.5], [12.0, -1.0]]:
				spawn_front(s[0], s[1], "walk", 0.35, ty[k])
				k += 1
			for i in 20:
				await get_tree().process_frame
			var t0 := Time.get_ticks_usec()
			var n := 40
			for i in n:
				await get_tree().process_frame
			var ms := (Time.get_ticks_usec() - t0) / 1000.0 / n
			print("BENCH %s %.1f ms/image · %d appels · %d triangles · %d objets · vidéo %d Mo (textures %d, tampons %d)" % [v[0], ms,
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) >> 20,
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) >> 20,
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) >> 20])
			var hide_arg := ""
			for a in OS.get_cmdline_user_args():
				if a.begins_with("--bench-hide="): hide_arg = a.trim_prefix("--bench-hide=")
			if hide_arg != "":
				# ce que coûte un modèle ou les ombres du soleil : on le cache, on mesure, on le remet
				var info := func() -> Array:
					for i in 3: await get_tree().process_frame
					return [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
						RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)]
				var base: Array = await info.call()
				for tok in hide_arg.split(","):
					var hid: Array = []
					if tok == "soleil":
						for l: DirectionalLight3D in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
							if l.visible and l.shadow_enabled: l.shadow_enabled = false; hid.append(l)
					else:
						for hn: Node in get_tree().root.find_children("*", "", true, false):
							if hn is Node3D and hn.visible and hn.scene_file_path.get_file().begins_with(tok):
								hn.visible = false; hid.append(hn)
					var r: Array = await info.call()
					for hn in hid:
						if hn is DirectionalLight3D: hn.shadow_enabled = true
						else: hn.visible = true
					print("BENCH sans %s (x%d) : %d appels · %d triangles" % [tok, hid.size(), base[0] - r[0], base[1] - r[1]])
			if OS.get_cmdline_user_args().has("--bench-horde") and G.act2.horde and G.act2.horde.visible:
				var hz = G.act2.horde
				for l: Light3D in get_tree().root.find_children("*", "Light3D", true, false):
					if l.is_visible_in_tree() and l.shadow_enabled:
						print("BENCH lampe ombre ", l.get_class(), " ", l.get_path(), " ", l.global_position, " masque ", l.light_cull_mask)
				for T in hz.types:
					print("BENCH horde ", T.id, " n ", T.mm.instance_count)
				for mode in ["sans ombre", "cachée"]:
					for T in hz.types:
						T.mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					if mode == "cachée": hz.visible = false
					for i in 4:
						await get_tree().process_frame
					print("BENCH horde %s : %d appels · %d triangles" % [mode,
						RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
						RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
				hz.visible = true
	get_tree().quit()
