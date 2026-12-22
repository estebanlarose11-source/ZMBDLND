extends Node
## Essai « --duo=hote » et « --duo=invite » (sans écran) : deux jeux sur la même machine jouent ensemble l'histoire.
## Ils se donnent rendez-vous par des petits fichiers (dossier ZMB_DUO) et comparent ce que chacun voit.
## tools/essai_duo.sh lance les deux et réunit les résultats.

var ok := 0
var rates: Array = []
var qui := ""
var dos := ""

func dit(nom: String, bon: bool, info := "") -> void:
	if bon: ok += 1
	else: rates.append(nom)
	print("DUO-%s %s %s %s" % [qui, "ok   " if bon else "RATÉ ", nom, "" if bon else info])

func sec(t: float) -> void: await get_tree().create_timer(t).timeout

## Attend qu'une chose devienne vraie, et le dit.
func attend(nom: String, f: Callable, t := 8.0, info := Callable()) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < t * 1000.0:
		if f.call():
			dit(nom, true)
			return true
		await get_tree().process_frame
	dit(nom, false, str(info.call()) if info.is_valid() else "")
	return false

func poste(nom: String, v = true) -> void:
	var f := FileAccess.open(dos.path_join(qui + "_" + nom + ".tmp"), FileAccess.WRITE)
	f.store_string(JSON.stringify(v)); f.close()
	DirAccess.rename_absolute(dos.path_join(qui + "_" + nom + ".tmp"), dos.path_join(qui + "_" + nom))

func lit(nom: String, t := 60.0) -> Variant:
	var p := dos.path_join(("invite" if qui == "hote" else "hote") + "_" + nom)
	var t0 := Time.get_ticks_msec()
	while not FileAccess.file_exists(p):
		if Time.get_ticks_msec() - t0 > t * 1000.0:
			dit("rendez-vous " + nom, false); return null
		await get_tree().process_frame
	return JSON.parse_string(FileAccess.get_file_as_string(p))

func rdv(nom: String) -> void:
	poste(nom)
	await lit(nom)

func va(x: float, z: float) -> void:
	var P = G.player
	P.x = x; P.z = z; P.vx = 0.0; P.vz = 0.0
	Grid.flow_now(x, z)

func morts() -> Dictionary:
	var d := {}
	for zb in G.zombies:
		if not zb.dead and not zb.prive: d[str(zb.nid)] = [snappedf(zb.x, 0.01), snappedf(zb.z, 0.01), zb.loin, zb.mkey, zb.state]
	return d

func compare(nom: String) -> void:
	poste("m_" + nom, morts())
	var a := morts()
	var b = await lit("m_" + nom)
	if b == null: return
	var manque := 0; var deux := 0; var loin := 0.0; var autre := 0
	for k in a:
		if not b.has(k): manque += 1; continue
		if a[k][2] == b[k][2]: deux += 1
		if a[k][3] != b[k][3]: autre += 1
		loin = maxf(loin, Vector2(a[k][0] - b[k][0], a[k][1] - b[k][1]).length())
	for k in b: if not a.has(k): manque += 1
	dit("mêmes morts · " + nom, a.size() > 0 and manque == 0 and deux == 0 and autre == 0 and loin < 1.6,
		"%d ici, %d là, %d manquent, %d sans un seul meneur, %d autre modèle, écart %.2f m" % [a.size(), b.size(), manque, deux, autre, loin])

## Les cinématiques communes ont-elles commencé au même moment chez les deux ?
func _scenes_ensemble() -> void:
	if not G.cine.rapide: return
	poste("dates", G.cine.dates)
	var b = await lit("dates")
	if b == null: return
	var n := 0; var pire := 0.0; var qui_seul := []
	for id in G.cine.A_DEUX:
		if G.cine.dates.has(id) != b.has(id): qui_seul.append(id)
		elif b.has(id): n += 1; pire = maxf(pire, absf(float(b[id]) - G.cine.dates[id]))
	dit("cinématiques en même temps (%d, écart %.2f s)" % [n, pire], n >= 4 and pire < 0.35 and qui_seul.is_empty(), str([qui_seul, G.cine.dates, b]))

func jouer(role: String) -> void:
	qui = role; dos = OS.get_environment("ZMB_DUO")
	Engine.max_fps = 60
	G.settings.pseudo = "Karim" if role == "hote" else "Nadia"
	G.reseau.etat = ""
	G.cine.rapide = "--cine" in OS.get_cmdline_user_args()      # avec les cinématiques (en accéléré)
	if "--coupure" in OS.get_cmdline_user_args(): await _coupure()
	elif role == "hote": await _hote()
	else: await _invite()
	print("DUO-%s BILAN %d bons, %d ratés %s" % [qui, ok, rates.size(), rates])
	get_tree().quit()

## Un des deux jeux disparaît d'un coup (plantage, câble) : l'autre continue ; puis il revient ; puis c'est l'hôte qui disparaît.
func _coupure() -> void:
	var R = G.reseau
	var retour := "--retour" in OS.get_cmdline_user_args()
	if qui == "hote":
		dit("héberge", R.heberger())
		G.main.start_game("normal", false); G.cheat.noz = true; G.cheat.god = true
		poste("ouvert")
		if not await attend("l'invité arrive", func(): return R.ami_la(), 60.0): return
		G.shop.open_door(G.D.DOORS.filter(func(d): return not d.open and not d.get("locked", false) and not d.get("secret", false) and not d.get("portal", false))[0])
		await attend("invité disparu : vu", func(): return not R.ami_la(), 40.0)
		dit("la partie continue", G.mode == "play" and R.hote)
		await attend("il est revenu", func(): return R.ami_la(), 60.0)
		await lit("revenu")
		print("DUO-hote BILAN %d bons, %d ratés %s · puis coupé" % [ok, rates.size(), rates])
		OS.kill(OS.get_process_id())
	else:
		G.main.to_title()
		await lit("ouvert", 90.0)
		R.rejoindre("127.0.0.1")
		if not await attend("retour dans la partie" if retour else "entré", func(): return R.ami_la() and G.mode == "play", 40.0): return
		await sec(1.0)
		if not retour:
			print("DUO-invite coupé ", Time.get_ticks_msec()); OS.kill(OS.get_process_id())
			return
		dit("porte ouverte avant la coupure", G.D.DOORS.any(func(d): return d.open))
		poste("revenu")
		await attend("hôte disparu : écran « jouer à deux »", func(): return not R.actif() and G.hud.cur_screen == "duo", 40.0, func(): return [G.mode, G.hud.cur_screen])
		print("DUO-invite message : ", R.etat)

func _hote() -> void:
	var R = G.reseau; var P = G.player
	G.sauve.erase()
	dit("héberge", R.heberger())
	G.main.start_game("normal", false)
	if G.cine.rapide: G.cendres.commencer()
	G.cheat.noz = true
	poste("ouvert")
	if not await attend("l'invité arrive", func(): return R.ami_la(), 60.0): return
	dit("nom reçu", R.ami.nom == "Nadia", R.ami.nom)
	await rdv("dedans")
	# portes et pièces
	var portes: Array = G.D.DOORS.filter(func(d): return not d.open and not d.get("locked", false) and not d.get("secret", false) and not d.get("portal", false))
	G.shop.open_door(portes[0])
	G.quest.pick_item(G.D.ITEMS[0].id)
	G.acces.give(G.acces.ITEMS.keys()[0])
	await rdv("porte1")
	await attend("porte et pièces de l'invité", func(): return portes[1].open and G.quest.it[G.D.ITEMS[1].id].st == "portee" and G.quest.it[G.D.ITEMS[2].id].st == "portee")
	await rdv("porte2")
	G.quest.place_items()
	await attend("le courant", func(): return G.quest.power >= 1)
	# les morts : chacun les voit pareil, un seul meneur chacun
	G.cheat.god = true
	va(P.x, P.z)
	G.director.final = true
	for i in 6:
		var s: Vector2 = G.equipe.libre(Vector2(P.x, P.z), 3.0 + i * 0.8, 9.0 + i)
		var zb = G.director.spawn(s.x, s.y, {"kind": "walk", "speed": 1.0, "hp": 300.0, "level": 2.0})
		zb.t = 2.0; zb.state = "chase"
	await rdv("morts"); await sec(3.0)
	await compare("groupe")
	await rdv("tir"); await sec(1.5)
	dit("tué par l'invité, mort ici", G.zombies.filter(func(z): return not z.dead).size() == 5, str(G.zombies.filter(func(z): return not z.dead).size()))
	await compare("après un tir")
	G.main.clear_zombies()
	await rdv("propre")
	# à terre, relevé
	G.cheat.god = false
	P.hp = 0.0; P.alive = false
	await attend("à terre, pas mort", func(): return R.terre and G.mode == "play")
	await rdv("terre")
	await attend("relevé par l'invité", func(): return not R.terre and P.alive and P.hp > 10.0, 12.0)
	await rdv("releve")
	# vannes, turbine
	G.act2._open_valve(G.act2.valves[0])
	await rdv("vanne")
	await attend("vannes de l'invité, turbine lancée", func(): return G.act2.turbine >= 1)
	G.act2.hold_t = 999.0
	await attend("grand portail", func(): return G.act2.turbine == 2)
	# en ville
	G.act2.city_seen = true
	va(28.0, 58.0); G.zone = "ville"
	await rdv("ville")
	await attend("première dose prise par l'invité", func(): return G.campagne.vaccine == 1)
	G.cheat.noz = false; G.cheat.god = true
	await attend("le pharmacien", func(): return G.quetes.pharmacist != null, 10.0)
	await rdv("pharma")
	await attend("clé tombée (tué par l'invité)", func(): return G.quetes.key >= 2, 10.0)
	G.cheat.noz = true
	G.quetes._take_key()
	G.batiments.open_lock("RÉSERVE")
	await rdv("cle")
	await attend("stabilisant de l'invité", func(): return G.quetes.stab >= 1)
	G.cendres.sauver_marc()
	await attend("Marc suit", func(): return G.equipe.gens.marc.etat == 2)
	await rdv("marc")
	await attend("machine lancée par l'invité", func(): return G.quetes.machine >= 1)
	G.quetes.machine_t = 0.1
	await attend("vaccin prêt", func(): return G.quetes.machine == 2)
	G.quetes._take_vaccine()
	await rdv("vaccin")
	await attend("plan, jerrican, Camille, groupe (invité)", func(): return G.quetes.plan and G.quetes.jerrican == 2 and G.equipe.gens.camille.etat == 2, 14.0,
		func(): return [G.quetes.plan, G.quetes.jerrican, G.equipe.gens.camille.etat])
	G.cendres.photographier(); G.cendres.liberer(); G.quetes.sous = 3
	await rdv("elise")
	# une planche
	G.barricades.poser(G.barricades.portes[0]); G.barricades.poser(G.barricades.portes[0])
	await rdv("planche")
	await attend("planche retirée par l'invité", func(): return G.barricades.portes[0].n == 1)
	# sauvegarde demandée par l'invité
	await rdv("sauve")
	await attend("sauvegarde écrite ici", func(): return G.sauve.exists() and G.sauve._read().has("ami"))
	# le Colosse
	va(19.5, 138.0)
	await rdv("camp")
	await attend("mallette remise par l'invité", func(): return G.campagne.final == 1)
	G.campagne.final_left = 3
	G.cheat.noz = false
	if G.campagne.boss_t > 1.0: G.campagne.boss_t = 1.0
	await attend("le Colosse sort", func(): return G.campagne.boss_alive(), 15.0)
	await rdv("boss"); await sec(2.0)
	await compare("Colosse")
	await rdv("boss2")
	await attend("Colosse tué par l'invité", func(): return not G.campagne.boss_alive(), 10.0)
	var t0 := Time.get_ticks_msec()
	while G.campagne.final == 1 and Time.get_ticks_msec() - t0 < 40000:
		for zb in G.zombies.duplicate():
			if not zb.dead: G.weapons.damage_zombie(zb, 99999.0, false, "gun", Vector3(zb.x, 1.2, zb.z))
		await sec(0.3)
	dit("dernière vague finie", G.campagne.final == 2, str([G.campagne.final, G.campagne.final_left, G.campagne.final_t, G.campagne.boss_t, G.director.alive_count(), G.mode, G.zombies.filter(func(z): return not z.dead).map(func(z): return [z.type, z.state, z.loin, z.nid, z.hp])]))
	G.cheat.noz = true; G.main.clear_zombies()
	await rdv("fusee")
	va(G.extraction.LZ.x, G.extraction.LZ.y)
	await attend("zone tenue", func(): return G.extraction.st == 2)
	G.extraction.hold = G.extraction.hold_max - 12.0
	await attend("hélicoptère posé", func(): return G.extraction.st == 3, 60.0, func(): return [G.extraction.phase, G.extraction.hold])
	var dr: Vector3 = G.extraction._door()
	G.melee.donner("batte")
	await sec(0.4); G.melee.frapper(); await rdv("batte")
	await rdv("batte2"); G.melee.en_main = false
	va(dr.x, dr.z)
	await rdv("pose")
	await attend("départ à deux", func(): return G.mode == "fin" or G.mode == "cine" or G.win, 10.0)
	dit("sauvegarde effacée", not G.sauve.exists())
	await _scenes_ensemble()
	await rdv("fin")
	# les deux à terre, puis on relance
	G.main.start_game("normal", false); G.cheat.noz = true
	await attend("l'invité repart avec l'hôte", func(): return R.ami_la(), 15.0)
	await rdv("repart")
	G.player.hp = 0.0; G.player.alive = false
	await attend("tous les deux à terre : perdu", func(): return G.mode in ["dead", "over"], 10.0)
	await attend("écran de fin", func(): return G.mode == "over", 8.0)
	await rdv("perdu")
	G.main.start_game("normal", false); G.cheat.noz = false; G.cheat.god = true
	await attend("on repart encore", func(): return R.ami_la(), 15.0)
	# trois quarts de minute de vrai jeu : les arrivées des deux directeurs
	await sec(35.0)
	await compare("35 s de jeu")
	await rdv("adieu")
	await attend("l'invité est parti", func(): return not R.ami_la(), 15.0)
	await sec(0.5)
	dit("tous les morts sont à l'hôte", G.zombies.filter(func(z): return z.loin).is_empty() and G.mode == "play")

func _invite() -> void:
	var R = G.reseau; var P = G.player
	G.main.to_title()
	await lit("ouvert", 120.0)
	R.chercher()
	await attend("partie trouvée sur le réseau", func(): return not R.jeux.is_empty(), 12.0)
	dit("nom et version", not R.jeux.is_empty() and R.jeux[0].nom == "Karim" and R.jeux[0].build == G.BUILD, str(R.jeux))
	R.rejoindre("127.0.0.1")
	if not await attend("entré dans la partie", func(): return R.ami_la() and G.mode == "play", 30.0): return
	if G.cine.rapide: dit("prologue vu ici aussi", "prologue" in G.cine.vues)
	G.cheat.noz = true; G.cheat.god = true
	await sec(0.6)
	dit("à côté de l'hôte", R._dist_ami(Vector2(P.x, P.z)) < 8.0, str(R._dist_ami(Vector2(P.x, P.z))))
	await rdv("dedans")
	await rdv("porte1")
	await attend("porte, pièce et objet de l'hôte", func(): return G.D.DOORS.filter(func(d): return d.open).size() == 1 and G.quest.it[G.D.ITEMS[0].id].st == "portee" and G.acces.has(G.acces.ITEMS.keys()[0]))
	var portes: Array = G.D.DOORS.filter(func(d): return not d.open and not d.get("locked", false) and not d.get("secret", false) and not d.get("portal", false))
	G.shop.open_door(portes[0])
	G.quest.pick_item(G.D.ITEMS[1].id); G.quest.pick_item(G.D.ITEMS[2].id)
	await rdv("porte2")
	await attend("le courant revient ici aussi", func(): return G.quest.power >= 1)
	G.director.final = true
	await rdv("morts"); await sec(3.0)
	await compare("groupe")
	var l: Array = G.zombies.filter(func(z): return not z.dead and z.loin)
	var k0 := G.kills
	if l.is_empty(): l = G.zombies.filter(func(z): return not z.dead)
	print("DUO-invite tire sur un mort mené par l'autre : ", l[0].loin if not l.is_empty() else "aucun")
	if not l.is_empty(): G.weapons.damage_zombie(l[0], 9999.0, false, "gun", Vector3(l[0].x, 1.2, l[0].z))
	await rdv("tir"); await sec(1.5)
	dit("élimination comptée", G.kills == k0 + 1, "%d → %d" % [k0, G.kills])
	await compare("après un tir")
	G.main.clear_zombies()
	await rdv("propre")
	await rdv("terre")
	await attend("je vois l'hôte à terre", func(): return R.ami.terre)
	va(R.ami.x + 0.8, R.ami.z)
	var it = R.interact()
	dit("invite « relever »", it != null, "")
	if it != null: it.use.call()
	await rdv("releve")
	await rdv("vanne")
	await attend("vanne de l'hôte", func(): return G.act2.valves[0].open)
	G.act2._open_valve(G.act2.valves[1]); G.act2._open_valve(G.act2.valves[2])
	await attend("grand portail ouvert ici", func(): return G.act2.turbine == 2, 12.0)
	await rdv("ville")
	va(30.0, 60.0); G.zone = "ville"
	G.campagne.take_vaccine()
	G.cheat.noz = false
	await rdv("pharma")
	await attend("le même pharmacien", func(): return G.quetes.pharmacist != null and is_instance_valid(G.quetes.pharmacist) and G.quetes.pharmacist.type == "blouse", 6.0)
	G.cheat.noz = true
	if G.quetes.pharmacist != null: G.weapons.damage_zombie(G.quetes.pharmacist, 99999.0, true, "gun", Vector3(G.quetes.pharmacist.x, 1.6, G.quetes.pharmacist.z))
	await rdv("cle")
	await attend("clé et réserve", func(): return G.quetes.key == 3 and G.batiments.unlocked.has("RÉSERVE"))
	G.quetes._take_stab()
	await rdv("marc")
	await attend("Marc suit ici aussi", func(): return G.equipe.gens.marc.etat == 2 and G.equipe.gens.marc.visible)
	await attend("Marc au même endroit que chez l'hôte", func(): return R._allies.has("marc") and Vector2(G.equipe.gens.marc.x - R._allies.marc[0], G.equipe.gens.marc.z - R._allies.marc[1]).length() < 0.6)
	G.quetes._start_machine()
	await rdv("vaccin")
	await attend("vaccin fini", func(): return G.quetes.machine == 3)
	G.quetes._take_plan(); G.quetes._take_jerry(); G.quetes._fuel(); G.quetes._knock()
	await rdv("elise")
	await attend("Élise libre, registre, Camille", func(): return G.equipe.elise > 0 and G.cendres.preuve and G.equipe.gens.camille.etat == 2)
	await rdv("planche")
	await attend("deux planches", func(): return G.barricades.portes[0].n == 2)
	G.barricades.retirer(G.barricades.portes[0])
	await rdv("sauve")
	dit("demande de sauvegarde", G.sauve.write("refuge essai"))
	va(19.5, 137.0)
	await rdv("camp")
	await sec(1.0)
	G.campagne.remettre()
	await rdv("boss")
	await attend("le Colosse est là", func(): return G.campagne.boss_alive(), 6.0)
	await sec(2.0)
	await compare("Colosse")
	await rdv("boss2")
	G.weapons.damage_zombie(G.campagne.boss, 9999999.0, false, "gun", Vector3(G.campagne.boss.x, 1.5, G.campagne.boss.z))
	await rdv("fusee")
	await attend("fusée verte", func(): return G.campagne.final == 2 and G.extraction.st >= 1)
	va(G.extraction.LZ.x + 2.0, G.extraction.LZ.y)
	await attend("hélicoptère posé ici", func(): return G.extraction.st == 3, 75.0, func(): return [G.extraction.st, G.extraction.phase, G.extraction.hold])
	var dr: Vector3 = G.extraction._door()
	await rdv("batte")
	dit("je vois sa batte", R.ami.arme == "+batte" and R._h != null and R._h.arme != null, R.ami.arme)
	await rdv("batte2")
	va(dr.x + 1.0, dr.z)
	await rdv("pose"); await sec(0.5)
	var ib = G.extraction.interact()
	dit("monter à bord", ib != null and "Monter" in ib.text.call(), "" if ib == null else ib.text.call())
	if ib != null: ib.use.call()
	await _scenes_ensemble()
	await rdv("fin")
	await attend("reparti avec l'hôte", func(): return R.ami_la() and G.mode == "play" and G.time < 20.0, 15.0, func(): return [G.mode, G.time])
	G.cheat.noz = true
	await rdv("repart")
	await attend("je vois l'hôte à terre (2)", func(): return R.ami.terre, 10.0)
	P = G.player
	P.hp = 0.0; P.alive = false
	await attend("perdu aussi ici", func(): return G.mode in ["dead", "over"], 10.0)
	await rdv("perdu")
	await attend("encore reparti", func(): return R.ami_la() and G.mode == "play", 15.0)
	G.cheat.god = true
	# dans un menu, le monde continue
	var tg := G.time
	G.main.open_sac()
	await sec(1.5)
	dit("sac ouvert, le monde continue", G.mode == "sac" and G.time > tg + 1.0, "%s %.1f" % [G.mode, G.time - tg])
	G.main.close_sac()
	await sec(33.0)
	await compare("35 s de jeu")
	await rdv("adieu")
	G.main.to_title()
	dit("retour au titre", G.mode == "title" and not R.actif())
