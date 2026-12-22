extends Node
## Essai « --histoire » (sans écran) : toute l'histoire du chapitre 1, étape par étape, comme un joueur qui fait chaque
## action au bon endroit (invites de main._interact), avec les cinématiques en accéléré, une sauvegarde relue au milieu,
## le piège de Roussel, le Colosse, l'extraction. Dit ce qui manque.

var ok := 0
var rates: Array = []

func dit(nom: String, bon: bool, info := "") -> void:
	if bon: ok += 1
	else: rates.append(nom)
	print("HISTOIRE %s %s %s" % ["ok   " if bon else "RATÉ ", nom, info])

func pas(n := 1, dt := 1.0 / 30.0) -> void:
	for i in n:
		G.main._process(dt)
	await get_tree().process_frame

## Laisse finir cinématique et radio.
func finir(nom := "") -> void:
	var g := 0
	while (G.mode == "cine" or G.cendres.radio_occupee()) and g < 6000:
		g += 1
		G.main._process(1.0 / 15.0)
		if G.mode != "cine": G.radio.skip()
	if g >= 6000: dit("fin de " + nom, false, "bloqué")
	await get_tree().process_frame

func aller(x: float, z: float) -> void:
	var P = G.player
	P.x = x; P.z = z; P.vx = 0.0; P.vz = 0.0
	Grid.flow_now(x, z)
	G.main._process(1.0 / 30.0)

## Va à côté d'un point et cherche l'invite qui contient « mot » ; l'utilise.
func utiliser(nom: String, at: Vector2, mot: String) -> bool:
	for r in [0.0, 0.8, 1.2, 1.6, 2.2]:
		for k in 8:
			var q: Vector2 = at + Vector2.from_angle(k * TAU / 8.0) * r
			if r > 0.0 and not Grid.walkable(Grid.cell_at(q.x, q.y)): continue
			G.player.x = q.x; G.player.z = q.y
			G.zone = Grid.zone_at(q.x, q.y)
			var it = G.main._interact()
			if it != null and mot in String(it.text.call()):
				it.use.call()
				dit(nom, true)
				await finir(nom)
				return true
	var it2 = G.main._interact()
	dit(nom, false, "invite : " + (String(it2.text.call()) if it2 != null else "aucune"))
	return false

func jouer() -> void:
	var M = G.main
	G.cine.rapide = true
	M.fixed_dt = 1.0 / 30.0
	M.start_game("normal", false)
	G.cheat.god = true; G.cheat.noz = true
	G.cendres.commencer()
	dit("prologue lancé", G.mode == "cine", str(G.cine.acteurs.keys()))
	await finir("prologue")
	dit("prologue fini, on joue", G.mode == "play")
	# complexe : on passe vite
	G.quest.power_now(); M._open_doors()
	await finir()
	G.act2.done_now()
	M._goto("ville")
	for i in 30: await pas(2)
	await finir("ville")
	dit("vue de la ville", "ville" in G.cine.vues)
	G.campagne.house_in = true; G.campagne.give_vaccine()
	await finir()
	await utiliser("Camille", G.quetes.GYM, "Frapper")
	dit("Camille suit", G.equipe.gens.camille.etat == 2 and G.equipe.gens.camille.visible)
	G.quetes.give("stab")
	await finir()
	G.batiments.open_lock("RÉSERVE", true)
	aller(13.4, 62.5)
	await finir()
	await utiliser("Marc", Vector2(13.4, 62.0), "Marc")
	dit("Marc suit", G.equipe.gens.marc.etat == 2)
	aller(51.6, 109.0); await finir()
	await utiliser("Inès", Vector2(51.6, 109.0), "Inès")
	aller(43.0, 46.5); await finir()
	await utiliser("Sami", Vector2(43.0, 45.9), "Sami")
	dit("quatre survivants", G.equipe.sauves().size() == 4)
	# ils suivent : on marche 40 m, ils doivent être là
	aller(28.0, 32.0)
	G.player.yaw = PI
	for s in 10:
		G.player.z += 1.5
		await pas(30)
	await pas(60)
	dit("ils suivent", G.equipe.proches(12.0).size() == 4, str(G.equipe.gens.values().map(func(a): return snappedf(Vector2(a.x - G.player.x, a.z - G.player.z).length(), 0.1))))
	# un mort arrive : ils tirent
	G.cheat.noz = false
	var zb = G.director.spawn(G.player.x, G.player.z - 9.0,          # dans la rue qu'on vient de remonter (devant : des épaves)
		 {"kind": "walk", "speed": 0.5, "hp": 150.0, "level": 1.0, "type": ""})
	zb.t = 9.0; zb.state = "chase"
	var g := 0
	while is_instance_valid(zb) and not zb.dead and g < 40:
		g += 1; await pas(15)
	if is_instance_valid(zb) and not zb.dead:
		print("  mort : ", zb.state, " pv ", zb.hp, " à ", Vector2(zb.x - G.player.x, zb.z - G.player.z).length(), " actif ", zb.active, " statue ", zb.statue, " dormant ", zb.dormant)
		print("  ordre ", G.equipe.ordre, " vus ", G.equipe.gens.values().map(func(a): return Grid.line_of_sight(Vector3(a.x, 1.5, a.z), Vector3(zb.x, 1.2, zb.z))))
		for a in G.equipe.gens.values(): print("  ", a.nom, " corps ", a.h != null, " cible ", a.cible != null, " balles ", a.balles, " recharge ", a.recharge, " tir ", a.tir, " vise ", a.h._vise_k if a.h else -1, " lacet ", a.yaw, " pos ", a.position)
	dit("ils abattent un mort", not is_instance_valid(zb) or zb.dead, "%.1f s" % (g * 0.5))
	G.cheat.noz = true; M.clear_zombies()
	# l'hôpital, la machine, l'aveu
	G.quetes.stab = 1; G.quetes.lab_seen = true
	aller(49.6, 100.9)
	await utiliser("machine de synthèse", Vector2(49.6, 100.9), "machine")
	G.quetes.machine_t = 70.0
	await pas(3)
	dit("la voix d'Élise pendant la synthèse", G.cendres.onde)
	await finir()
	G.quetes.machine_t = 0.1
	for i in 5: await pas(3)
	await finir()
	await utiliser("vaccin fini", Vector2(49.6, 100.9), "Prendre")
	for i in 10: await pas(3)
	await finir("aveu")
	dit("l'aveu de Valcourt", "aveu" in G.cine.vues)
	aller(-17.0, 63.0)
	await utiliser("plan des égouts", Vector2(-17.45, 63.4), "plan")
	await utiliser("registre Cendres", Vector2(-17.45, 63.4), "registre")
	G.quetes.sous = 3
	# sauvegarde relue
	var vues: int = G.cine.vues.size()
	aller(22.0, 140.0)
	M.clear_zombies()
	G.mode = "play"
	var bon: bool = G.sauve.write("essai")
	var relu: bool = G.sauve.load_game()
	G.cheat.god = true; G.cheat.noz = true
	dit("sauvegarde relue", bon and relu and G.equipe.sauves().size() == 4 and G.cendres.preuve and G.cine.vues.size() == vues, "%s %s %d" % [bon, relu, G.equipe.sauves().size()])
	await pas(3)
	dit("sans Élise, pas de dépôt", G.cendres.depot_ok() != "")
	dit("étape : libérer Élise", "Élise" in G.radio.objective(), G.radio.objective())
	await utiliser("libérer Élise", Vector2(24.0, 140.6), "Élise")
	dit("Élise est là", G.equipe.elise == 1 and G.equipe.elise_corps != null)
	await utiliser("remettre la mallette", Vector2(19.5, 139.6), "mallette")
	dit("le piège, puis l'issue", G.cendres.ordre and G.cendres.sortie)
	G.cheat.noz = false
	g = 0
	while not G.campagne.boss_alive() and g < 60:
		g += 1; await pas(15); await finir()
	dit("le Colosse arrive", G.campagne.boss_alive())
	G.campagne.final_left = 0
	var b = G.campagne.boss
	if b:
		b.hp = b.max_hp * 0.4
		await pas(3); dit("il accélère", G.cendres.phase2)
		G.player.hp = 30.0; await pas(3); dit("la trousse de Marc", G.cendres.trousse)
		G.weapons.damage_zombie(b, 1e6, false, "gun", Vector3(b.x, 1.4, b.z))
	M.clear_zombies()
	g = 0
	while G.extraction.st == 0 and g < 40: g += 1; M.clear_zombies(); await pas(15)
	dit("extraction ouverte", G.extraction.st >= 1)
	G.cheat.noz = true
	aller(70.0, 142.0)
	await pas(5)
	G.extraction.hold = G.extraction.hold_max * 0.6
	await pas(5)
	dit("Roussel veut annuler, la pilote refuse", G.cendres.annule)
	await finir()
	G.extraction.hold = G.extraction.hold_max
	g = 0
	while G.extraction.st < 3 and g < 200: g += 1; await pas(15)
	dit("l'hélicoptère est posé", G.extraction.st == 3)
	var dr: Vector3 = G.extraction._door()
	await utiliser("monter à bord", Vector2(dr.x, dr.z), "Monter")
	g = 0
	while G.mode == "fin" and g < 400:
		g += 1; await pas(15)
		await finir()
		if g % 25 == 24: G.extraction.skip()                # décollage, cabine, épilogue, générique : on passe
	dit("fin du chapitre", G.mode == "over" and G.win, G.mode)
	print("HISTOIRE BILAN %d ok, %d ratés %s" % [ok, rates.size(), rates])
	get_tree().quit()
