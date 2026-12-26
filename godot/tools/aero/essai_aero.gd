extends Node
## Vérifications du chapitre 2 : --essai=histoire (l'aventure d'un bout à l'autre), route (la voiturette suit la route verte toute
## seule), portes (chaque escalier et chaque ascenseur), butin (tout ce qui se ramasse est sur un sol atteignable), carte (petite carte).
var m
var ok := 0
var ko := 0
func dit(b: bool, t: String) -> void:
	if b: ok += 1
	else: ko += 1
	print(("  ok  " if b else "  NON ") + t)
func im(n: int) -> void:
	for i in n: await get_tree().process_frame
func pose(rep: String, av := 0.0) -> void:
	var r: Dictionary = m.M.reperes[rep]
	if r.n != AeroNiveau.actuel: m.changer(r.n)
	G.player.x = r.x - sin(r.yaw) * av; G.player.z = r.z - cos(r.yaw) * av; G.player.yaw = r.yaw; G.player.vx = 0.0; G.player.vz = 0.0
	G.player.y = Rues.floor_y(G.player.x, G.player.z)
	await im(3)
func agit(t: String) -> void:
	var it = m._interact()
	var s: String = str(it.text.call()) if it != null else "rien"
	dit(it != null and it.has("use") and s.contains(t), "action « %s » (vu : %s)" % [t, s])
	if it != null and it.has("use"): it.use.call()
	await fin_scene()
func fin_scene() -> void:
	await im(2)
	var n := 0
	while (G.cine.actif or G.mode == "cine") and n < 900: await im(1); n += 1
	G.radio.queue.clear(); G.radio.playing = ""; G.radio.sub_left = 0.0
	await im(2)
func etape(i: int) -> void: dit(m.histoire.etape == i, "étape %d « %s » (est à %d)" % [i, AeroHistoire.ETAPES[mini(i, 20)][1], m.histoire.etape])

func lancer(q: String) -> void:
	m = G.main
	m.start_game("normal", false)
	G.cheat = {"god": true, "noz": q != "vivant", "see": false}
	G.cine.rapide = true
	await im(5)
	await call("_" + q)
	print("ESSAI %s : %d / %d" % [q, ok, ok + ko]); get_tree().quit(0 if ko == 0 else 1)

# ------------------------------------------------------------------ à deux : --essai=duo_hote et --essai=duo_invite, en même temps
var _dos := OS.get_environment("ZMB_DUO")
var _qui := ""
func att(t: String, f: Callable, s := 15.0) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0:
		if f.call(): dit(true, t); return true
		await im(1)
	dit(false, t); return false
func rdv(n: String) -> void:
	FileAccess.open(_dos.path_join(_qui + "_" + n), FileAccess.WRITE).store_string("ok")
	var p := _dos.path_join(("invite" if _qui == "hote" else "hote") + "_" + n)
	await att("rendez-vous " + n, func(): return FileAccess.file_exists(p), 90.0)
func _duo(q: String) -> void:
	_qui = q; m.fixed_dt = 0.0; Engine.max_fps = 60; G.settings.pseudo = "Karim" if q == "hote" else "Nadia"
func _pres_de(v, d := 1.4) -> void:
	G.player.x = v.x + cos(v.cap) * d; G.player.z = v.z - sin(v.cap) * d; G.player.y = Rues.floor_y(G.player.x, G.player.z); await im(4)
func _vivants() -> int: return G.zombies.filter(func(z): return not z.dead and not z.gone).size()
func _poser_morts(n: int) -> void:
	for i in n: G.director.spawn(G.player.x + 6.0 + i * 0.8, G.player.z + 4.0, {"kind": "walk", "speed": 1.0, "hp": 300.0, "level": 2.0})

func _duo_hote() -> void:
	_duo("hote"); var R = G.reseau; var H = m.histoire
	dit(R.heberger(), "héberge")
	await pose("elise", -1.5); await agit("Aider")
	H.va(4)
	await rdv("ouvert")
	if not await att("l'invité est là", func(): return R.ami_la(), 60.0): return
	await rdv("dedans")
	var v = m.voiturette_proche(false, 900.0)
	await _pres_de(v); m.monter(v); await im(10)
	dit(m.voit == v and G.equipe.assise, "au volant, Élise à côté")
	await rdv("volant")
	await att("l'invité est assis à côté", func(): return R.passager_de(v))
	await im(5)
	dit(G.equipe.gens.elise.position.distance_to(v.siege(2).origin) < 0.3, "Élise est passée à l'arrière")
	var x0 = v.x; var z0 = v.z
	for i in 90: v.v = 7.0; await im(1)
	dit(Vector2(v.x - x0, v.z - z0).length() > 3.0, "la voiturette a roulé de %.1f m" % Vector2(v.x - x0, v.z - z0).length())
	v.v = 0.0
	await rdv("roule")
	await rdv("descendu"); m.descendre(); await im(10)
	await rdv("a_pied")
	await att("l'invité conduit", func(): return R.conduit() != null)
	var c = R.conduit(); await _pres_de(c)
	var it = m._interact(); dit(it != null and str(it.text.call()).contains("côté de Nadia"), "« Monter à côté de Nadia »"); if it: it.use.call()
	await im(15); dit(m.passager == c and G.equipe.assise, "passager, Élise à l'arrière")
	await rdv("inverse"); m.descendre(); await rdv("fini_v")
	await pose("satellite"); await im(5); H.va(6); await rdv("sat")
	await pose("vue_t2"); await att("la scène de la lumière", func(): return "c2_lumiere" in G.cine.vues); await fin_scene(); etape(7)
	await rdv("lumiere")
	_poser_morts(5); await im(120); dit(_vivants() == 5, "5 morts ici (%d)" % _vivants()); await rdv("morts")
	await rdv("parti")                               # l'invité a changé d'étage
	await att("il est à l'hôtel", func(): return not R.meme_niveau()); await im(30)
	dit(_vivants() == 5 and G.zombies.all(func(z): return z.dead or not z.loin), "les 5 morts sont restés ici, menés par l'hôte (%d)" % _vivants())
	await rdv("seul"); await rdv("revenu"); await im(60)
	await rdv("compte")
	H.va(10); m.changer(m.M.reperes.chef.n); await pose("chef"); await agit("Kerven"); etape(11)
	await rdv("kerven")
	var d: Dictionary = G.sauve.etat("essai"); G.sauve.charger(JSON.parse_string(JSON.stringify(d))); await im(5)
	dit(H.etape == 11 and AeroNiveau.actuel.nom == "hotel" and absf(G.player.y - 24.0) < 0.3, "partie rechargée : étape %d, %s, %.1f m" % [H.etape, AeroNiveau.actuel.nom, G.player.y])
	await rdv("recharge")
	# la fin et les quêtes, à deux
	m.changer(m.M.dehors); H.va(16); var k = m.final.camion; await _pres_de(k, 2.6); m.monter(k); await im(5); etape(17); await rdv("camion")
	await rdv("a_bord"); await _pousser(m.final.epaves[0]); await rdv("poussee")
	m.descendre(); H.va(18); await att("l'invité a rallumé une armoire", func(): return H.vus.has("balise1")); await rdv("balise")
	await att("Lina suit chez moi aussi", func(): return m.missions.lina.suit); await att("la quête de l'invité est finie ici", func(): return m.missions.finie("douanes"))
	dit(G.player.guns.any(func(x): return x.id == "arbalete"), "l'hôte a sa récompense"); await rdv("quetes")
	await pose("boum"); m.missions.appat = 0.0; await rdv("citerne"); await att("l'alarme de l'invité appelle les morts ici", func(): return m.missions.appat > 0.0 and _vivants() >= 5, 30.0); await rdv("fin")

func _duo_invite() -> void:
	_duo("invite"); var R = G.reseau; var H = m.histoire
	m.to_title(); await rdv("ouvert")
	R.rejoindre("127.0.0.1")
	if not await att("entré dans la partie", func(): return R.ami_la() and G.mode == "play", 60.0): return
	G.cheat = {"god": true, "noz": true, "see": false}
	etape(4); await att("Élise est là", func(): return G.equipe.gens.elise.etat == 2)
	await rdv("dedans"); await rdv("volant")
	await att("l'hôte conduit", func(): return R.conduit() != null)
	var c = R.conduit(); await _pres_de(c)
	var it = m._interact(); dit(it != null and str(it.text.call()).contains("côté de Karim"), "« Monter à côté de Karim »"); if it: it.use.call()
	await im(20); dit(m.passager == c, "assis à côté")
	var x0 = c.x; var z0 = c.z
	await rdv("roule"); await im(20)
	dit(Vector2(c.x - x0, c.z - z0).length() > 3.0 and Vector2(G.player.x - c.x, G.player.z - c.z).length() < 1.0, "emmené par l'hôte sur %.1f m" % Vector2(c.x - x0, c.z - z0).length())
	m.descendre(); await im(5); await rdv("descendu"); await rdv("a_pied"); await im(15)
	await _pres_de(c); m.monter(c); await im(5); dit(m.voit == c, "au volant à mon tour")
	await rdv("inverse"); await rdv("fini_v"); m.descendre()
	await rdv("sat"); await att("étape rattrapée", func(): return H.etape >= 6)
	await att("la même scène ici", func(): return "c2_lumiere" in G.cine.vues, 30.0); await fin_scene(); await att("étape 7", func(): return H.etape == 7)
	await rdv("lumiere"); await rdv("morts"); await att("5 morts vus ici", func(): return _vivants() == 5)
	m.changer(m.M.reperes.hotel.n); await pose("hotel"); await rdv("parti"); await im(30)
	dit(_vivants() == 0, "aucun mort d'en bas à l'hôtel (%d)" % _vivants())
	await rdv("seul"); m.changer(m.M.dehors); await pose("vue_t2"); await rdv("revenu")
	await att("les 5 morts retrouvés", func(): return _vivants() == 5); await rdv("compte")
	await att("la scène de Kerven ici, au bon étage", func(): return "c2_kerven" in G.cine.vues and AeroNiveau.actuel.nom == "hotel", 40.0); await fin_scene()
	await rdv("kerven"); await rdv("recharge")
	await att("reparti avec l'hôte", func(): return R.ami_la() and G.mode == "play" and H.etape == 11 and AeroNiveau.actuel.nom == "hotel", 20.0)
	await rdv("camion"); m.changer(m.M.dehors); await att("le camion roule ici", func(): return R.conduit() is AeroCamion)
	var k = m.final.camion; await _pres_de(k, 2.6); var w = m._interact(); dit(w != null and str(w.text.call()).contains("côté de"), "monter dans le camion"); if w: w.use.call()
	await im(10); dit(m.passager == k, "passager du camion"); await rdv("a_bord"); await rdv("poussee"); await im(20)
	dit(m.final.epaves[0].fini and absf(m.final.epaves[0].z + 770.0) > 20.0, "l'épave a bougé ici aussi (z %.0f)" % m.final.epaves[0].z); m.descendre()
	await att("étape 18", func(): return H.etape == 18); await pose("balise1"); await agit("balisage"); await rdv("balise")
	m.missions.noter("pull", "lina"); m.missions.finir("douanes"); await rdv("quetes")
	await pose("boum"); G.player.x = 948.9; G.player.z = 535.0; await rdv("citerne"); await agit("alarme"); await rdv("fin")

func _histoire() -> void:
	G.cine.jouer("c2_ouverture"); await fin_scene()
	etape(0)
	await pose("elise", -1.5); await agit("Aider"); etape(1)
	dit(G.equipe.gens.elise.etat == 2, "Élise est avec Julien")
	await pose("fret1"); await im(4); etape(2)
	await pose("voiturettes"); await fin_scene(); etape(3)
	await pose("bureau_navettes"); await agit("clé"); etape(4)
	var v = m.voiturette_proche(false, 200.0)
	dit(v != null, "une voiturette chargée est là")
	G.player.x = v.a_cote().x; G.player.z = v.a_cote().y; G.player.y = Rues.floor_y(G.player.x, G.player.z); await im(3)
	await agit("Conduire"); await im(3); etape(5)
	dit(m.voit == v and G.equipe.assise, "Julien au volant, Élise à côté")
	await agit("Descendre"); dit(m.voit == null, "descendu")
	await pose("satellite"); await fin_scene(); etape(6)
	await pose("vue_t2"); await fin_scene(); etape(7)
	dit("c2_lumiere" in G.cine.vues, "la scène de la lumière a joué")
	await pose("pharmacie2"); await im(4); G.radio.queue.clear(); etape(8)
	await agit("Soigner"); etape(9)
	await pose("ascenseur_hotel")
	for a in m.M.ascenseurs: if a.nom == "hotel": G.player.x = a.x; G.player.z = a.z
	await im(3); await agit("Monter"); await im(420)
	dit(AeroNiveau.actuel == m.M.reperes.chef.n, "arrivé à l'hôtel (%s, %.1f m)" % [AeroNiveau.actuel.nom, G.player.y]); etape(10)
	await pose("chef"); await agit("Kerven"); etape(11)
	await pose("courant1"); await agit("courant"); etape(12)
	await pose("labo"); await agit("dossier"); etape(13)
	await pose("radio_tour"); await agit("radio"); etape(14)
	dit(H_reste() == 0, "personne tant qu'on n'est pas à l'hôtel"); await pose("ascenseur_hotel"); await _vagues(); etape(15)
	await pose("carburant"); await agit("vanne"); await im(1900); etape(16)
	var c = m.final.camion; await _pres_de(c, 2.6); await agit("Conduire le camion"); await im(3); etape(17)
	for e in m.final.epaves: await _pousser(e)
	etape(18); c.v = 0.0; await im(2); await agit("Descendre")
	for i in 3: await pose("balise%d" % i); await agit("balisage")
	await im(100); etape(19); dit(m.final._feux[1][0].multimesh.visible_instance_count > 50, "la piste brille")
	await pose("petit_avion"); await agit("plein"); await im(30)
	dit(G.mode == "fin", "le décollage joue (mode %s)" % G.mode)
	await im(1150); dit(G.mode == "over", "écran de fin (mode %s)" % G.mode)

func H_reste() -> int: return m.final.reste()
## Les trois vagues de l'hôtel : on tue tout ce qui arrive.
func _vagues() -> void:
	var total := 0; var maxi_ := 0; var n := 0
	while m.histoire.etape == 14 and n < 5000:
		await im(1); n += 1
		var v := _vivants(); maxi_ = maxi(maxi_, v)
		if n % 20 == 0:
			for zb in G.zombies:
				if not zb.dead: total += 1; G.weapons.damage_zombie(zb, 9999.0, false, "gun", Vector3(zb.x, zb.gy() + 1.0, zb.z)); break
	dit(total >= 33, "%d morts en trois vagues (%d images)" % [total, n]); dit(maxi_ <= 11, "jamais plus de %d à la fois" % maxi_)
## Le camion arrive droit sur l'épave et la sort de la piste.
func _pousser(e) -> void:
	var c = m.final.camion; var s := -1.0 if e.z > -770.0 else 1.0
	c.x = e.x; c.z = e.z + s * 12.0; c.cap = 0.0 if s > 0.0 else PI; c.v = 0.0; c.poser(9.0)
	for k in 1500:
		G.inp.mz = 1.0; c.rouler(1.0 / 30.0, 1.0, clampf(wrapf(atan2(c.x - e.x, c.z - e.z) - c.cap, -PI, PI) * -2.0, -1.0, 1.0)); m.final.tick(1.0 / 30.0)
		if k % 10 == 0: await im(1)
		if e.fini: break
	dit(e.fini, "épave %d hors de la piste (z %.0f, x %.0f)" % [e.num, e.z, e.x])

## Le camion trouve-t-il un passage de la caserne à la piste nord ?
func _passage() -> void:
	var c = m.final.camion; var vu := {}; var f := [Vector2i(roundi(c.x / 3.0), roundi(c.z / 3.0))]; vu[f[0]] = f[0]; var i := 0; var but := Vector2i(roundi(480 / 3.0), roundi(-745 / 3.0)); var ok2 := false
	var ouvert := func(q: Vector2) -> bool: return Grid.collide(q, 1.45).distance_to(q) < 0.02 and c._permis(q, 0.0)
	dit(ouvert.call(Vector2(c.x, c.z)), "le camion n'est dans rien")
	while i < f.size():
		var k: Vector2i = f[i]; i += 1
		if k == but: ok2 = true; break
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var w: Vector2i = k + d
			if not vu.has(w) and ouvert.call(Vector2(w) * 3.0) and ouvert.call((Vector2(w) + Vector2(k)) * 1.5): vu[w] = k; f.append(w)
	var l := 0; var t := ""
	if ok2:
		var k: Vector2i = but
		while vu[k] != k: k = vu[k]; l += 3; if l % 90 == 0: t = "(%d,%d) " % [k.x * 3, k.y * 3] + t
	dit(ok2, "chemin du camion : %d m, %d cases · %s" % [l, i, t])

## Les quêtes de l'aéroport, une par une.
func _quetes() -> void:
	var Q = m.missions; var H = m.histoire; var P = G.player
	await pose("elise", -1.5); await agit("Aider")
	dit(Q.prises.size() == 6 + 5 + 3 + 4 + 3, "%d choses à trouver" % Q.prises.size())
	for q in Q.prises:
		if q.n != AeroNiveau.actuel: m.changer(q.n)
		P.x = q.p.x; P.z = q.p.z; await im(1); Grid.flow_now(P.x, P.z)
		var c := Grid.collide(Vector2(q.p.x, q.p.z), 0.2); var pres := false
		for i in 12: var w := Vector2(q.p.x, q.p.z) + Vector2.from_angle(i * TAU / 12.0) * 1.3; pres = pres or Grid.walkable(Grid.cell_at(w.x, w.y)) and Grid.collide(w, 0.3).distance_to(w) < 0.05
		dit(pres and (q.reste or c.distance_to(Vector2(q.p.x, q.p.z)) < 0.25), "%s posé au %s (%.0f, %.1f, %.0f)" % [q.cle, q.n.nom, q.p.x, q.p.y, q.p.z])
	var va_a := func(q):
		if q.n != AeroNiveau.actuel: m.changer(q.n)
		P.x = q.p.x; P.z = q.p.z + 0.5; P.y = q.p.y; P.yaw = 0.0
	# 1 Lina
	m.changer(Q.lina.niv); P.x = Q.lina.x; P.z = Q.lina.z + 1.4; P.y = Q.lina.position.y; await im(3); await agit("petite fille"); dit(Q.lina.suit, "Lina suit")
	await pose("survivant0", 1.0); await im(40); dit(Q.finie("pull") and P.hp_max == 125.0, "Lina rendue à sa mère, vie %d" % P.hp_max)
	# 3 Rex
	m.changer(Q.rex.niv); P.x = Q.rex.x + 1.2; P.z = Q.rex.z; P.y = Q.rex.position.y; await im(3); await agit("chien"); dit(Q.rex.suit, "Rex suit")
	await pose("satellite"); await im(60); dit(Vector2(Q.rex.x - P.x, Q.rex.z - P.z).length() < 8.0 and Q.rex.niv == AeroNiveau.actuel, "Rex a suivi au Satellite")
	# ce qui se ramasse
	for q in Q.prises:
		if q.reste: continue
		va_a.call(q); await im(3); var it = m._interact(); var t: String = str(it.text.call()) if it else "rien"
		dit(it != null and t.contains(q.t), "%s : %s" % [q.cle, t])
		if it: it.use.call(); await im(1); if G.mode == "lire": G.docs.close()
		await fin_scene()
	dit(Q.finie("boites"), "les cinq enregistreurs")
	var g = m.M.reperes.survivant2; await pose("survivant2", 1.0); await agit("Parler"); dit(Q.finie("objets") and P.guns.any(func(x): return x.id == "kdw"), "objets rapportés")
	for q in Q.prises: if q.reste: va_a.call(q); P.z += 0.9; await im(3); await agit("4 · 1 · 7")
	dit(Q.finie("douanes") and P.guns.any(func(x): return x.id == "arbalete"), "coffre ouvert")
	await pose("infirmerie"); await agit("caisses"); dit(Q.finie("infirmerie"), "infirmerie servie"); P.hp = 30.0; await agit("soigner"); dit(P.hp == P.hp_max, "soigné")
	# 5 la navette
	var v = m.voitures[0]; await pose("atelier", -2.0); v.x = P.x + 4.0; v.z = P.z + 4.0; v.poser(9.0); await im(2)
	for k in 3: await agit("Monter")
	dit(Q.finie("navette") and v.bricole.size() == 3 and v.vmax > 12.0, "navette montée (%.1f m/s)" % v.vmax)
	# 6 le grand prix
	v.x = -875.0; v.z = 322.0; v.cap = 0.0; v.v = 0.0; v.poser(9.0); H.vus["vc"] = true; H.va(6); await _pres_de(v); m.monter(v); await im(130); dit(Q.course >= 0.0, "départ donné")
	for p in Q.PORTES: v.x = p.x; v.z = p.y; v.v = 0.0; await im(20)
	dit(Q.finie("prix") and Q.a("prix:0"), "arrivé, médaille d'or"); m.descendre()
	# 9 le golf
	await pose("swing"); await agit("club"); await im(10); dit(Q.golf and not G.weapons.vm_root.visible, "club en main, arme rangée (golf %s, arme %s, %s / %s)" % [Q.golf, G.weapons.vm_root.visible, AeroNiveau.actuel.nom, m.M.reperes.swing.n.nom])
	for c in Q.CIBLES:
		var gagne := false
		for f in range(4, 40):
			P.yaw = atan2(P.x - c.x, P.z - c.y); Q._frapper(f / 40.0)
			while not Q.balle.is_empty(): Q._balle(1.0 / 60.0)
			if Q.a("swing:%d" % Q.CIBLES.find(c)): gagne = true; print("    dose %.2f à %.0f m" % [f / 40.0, Vector2(P.x, P.z).distance_to(c)]); break
		dit(gagne, "fût (%d, %d) à portée" % [c.x, c.y])
	await im(3); dit(Q.finie("swing") and not Q.golf, "golf fini")
	# 10 le grand boum
	await pose("boum"); P.x = 948.9; P.z = 535.0; await im(3); await agit("alarme"); P.x = 951.0; P.z = 575.0; P.yaw = 0.0; P.pitch = 0.0; await im(500)
	print("    morts autour : ", G.zombies.size(), " appat ", Q.appat); P.x = 951.0; P.z = 575.0; P.yaw = 0.0; P.pitch = 0.0; await im(2); G.shot_t = G.time; Q._boum(0.01); await im(3)
	dit(Q.finie("boum") and Q.citerne.visible, "boum (%d morts)" % G.kills)
	dit(Q.recus.size() == 10, "dix quêtes finies (%d)" % Q.recus.size())
	# la sauvegarde garde tout
	G.sauve.write("essai"); m.start_game("normal", false); await im(3); dit(Q.recus.is_empty() and not Q.rex.suit and v.bricole.is_empty(), "partie neuve : rien n'est fait")
	G.sauve.load_game(); await im(5); dit(Q.recus.size() == 10 and Q.rex.suit and v.bricole.size() == 3 and P.hp_max == 125.0, "partie relue : tout est là")
	var vieux: Dictionary = JSON.parse_string(JSON.stringify(G.sauve.etat("essai")))
	var trouve := false
	for k in vieux: if vieux[k] is Dictionary and vieux[k].has("suivie"): trouve = true; for z in ["v", "epaves", "recus", "suivie"]: vieux[k].erase(z)
	if trouve: for k in vieux: if vieux[k] is Dictionary and vieux[k].has("etape"): vieux[k].etape = 14
	G.sauve.charger(vieux); await im(5); dit(trouve and H.etape == AeroHistoire.CARBURANT and m.final.epaves[0].reste() > 0.0, "partie de la version 19 relue (étape %d)" % H.etape)
	G.sauve.erase(); G.hud.sac_scr.set_tab("quetes"); await im(3); dit(true, "journal dessiné")

## Le grand boum pour de vrai : les morts viennent-ils à la citerne ?
func _boum() -> void:
	var Q = m.missions; var P = G.player; m.histoire.va(6)
	await pose("boum"); P.x = 948.9; P.z = 535.0; await im(3); await agit("alarme"); P.x = 951.0; P.z = 579.0; P.yaw = 0.0
	for k in 14:
		await im(100); var pr := G.zombies.filter(func(z): return not z.dead and Vector2(z.x - 951, z.z - 535).length() < 17.0).size(); print("    %d s : %d morts, %d près de la citerne" % [k * 3.3 + 3, G.zombies.size(), pr])
	G.shot_t = G.time; P.x = 951.0; P.z = 579.0; P.yaw = 0.0; P.pitch = 0.0; await im(2); G.shot_t = G.time; Q._boum(0.01); await im(2); dit(G.kills >= 8, "%d morts d'un coup" % G.kills)

## La sauvegarde : écrite, relue, sans toucher à celle du chapitre 1.
## Le menu des chapitres : les lignes, les textes, puis on passe pour de vrai au chapitre 1 (le jeu se relance).
func _chapitre() -> void:
	m.to_title(); await im(3)
	var t := []
	for l in G.hud.find_children("*", "Label", true, false): t.append(l.text)
	dit("CHAPITRE 2" in t and "Le Pont aérien" in t, "le titre annonce le chapitre 2")
	var b := []
	for x in G.hud.find_children("*", "Button", true, false): b.append(x.text)
	dit("Chapitre 1 : La Brèche" in b, "une ligne mène au chapitre 1")
	var a: PackedStringArray = G.args_chapitre(1)
	dit("--chapitre=1" in a and not "--chapitre=2" in a, "arguments : %s" % " ".join(a))
	dit(G.cle_record() == "normal_c2", "records à part")
	G.win = true; G.hud.show_over(); dit(not G.hud.over_suite.visible and G.hud.over_title.text == "FIN DU CHAPITRE 2", "écran de fin du chapitre 2")
	G.win = false; G.hud._pick_mode("chap")

func _sauve() -> void:
	var avant := FileAccess.file_exists("user://sauvegarde.json")
	var H = m.histoire
	await pose("elise", -1.5); await agit("Aider"); H.va(12); m.courant(); G.equipe.boite = false
	var v = m.voitures[1]; v.x += 30.0; v.cap = 1.0
	G.weapons.take_gun("m4a1")
	for q in [["sous1", "bas1"], ["hotel", "chef"], ["vigie", "vigie"], ["ville", "satellite"]]:
		await pose(q[1])
		var p := Vector3(G.player.x, G.player.y, G.player.z)
		dit(G.sauve.write("essai"), "écrite (%s) : %s" % [q[0], G.sauve.summary()])
		m.start_game("normal", false); await im(3); dit(H.etape == 0, "partie neuve entre les deux")
		dit(G.sauve.load_game(), "relue"); await im(8)
		dit(H.etape == 12 and AeroNiveau.actuel.nom == q[0] and Vector3(G.player.x, G.player.y, G.player.z).distance_to(p) < 0.6, "étape %d, %s, à %.2f m" % [H.etape, AeroNiveau.actuel.nom, Vector3(G.player.x, G.player.y, G.player.z).distance_to(p)])
	dit(m.courant_ok and not G.equipe.boite and G.equipe.gens.elise.etat == 2, "courant, jambe soignée, Élise")
	dit(absf(v.cap - 1.0) < 0.02 and absf(v.x - v._dep[0] - 30.0) < 0.1, "la voiturette est restée où on l'a laissée")
	dit(G.player.guns.any(func(g): return g.id == "m4a1"), "l'arme aussi")
	dit(FileAccess.file_exists("user://sauvegarde.json") == avant, "sauvegarde du chapitre 1 pas touchée")
	G.sauve.erase()

func _portes() -> void:
	m.histoire.va(20)
	for p in m.M.portes:
		for sens in [1, -1]:
			var de: AeroNiveau = p.bas if sens > 0 else p.haut
			var vers: AeroNiveau = p.haut if sens > 0 else p.bas
			if de != AeroNiveau.actuel: m.changer(de)
			var P = G.player
			var cx: float = (p.r[0] + p.r[2]) * 0.5; var cz: float = (p.r[1] + p.r[3]) * 0.5
			var fait := false
			if p.axe in ["x", "z"]:
				var long: float = 1.6
				for k in 40:
					var d: float = float(p.s) + sens * lerpf(-long, long, k / 39.0)
					if p.axe == "x": P.x = d; P.z = cz
					else: P.z = d; P.x = cx
					P.y = Rues.floor_y(P.x, P.z); await im(1)
					if AeroNiveau.actuel == vers: fait = true; break
			elif p.axe == "u":
				for k in 40:
					var w: Vector2 = p.o + p.u * (1.6 + sens * lerpf(-1.4, 1.4, k / 39.0))
					P.x = w.x; P.z = w.y; P.y = Rues.floor_y(P.x, P.z); await im(1)
					if AeroNiveau.actuel == vers: fait = true; break
			else:
				# l'escalier est dans les deux niveaux, sous et au-dessus du seuil
				fait = true
				for n in [de, vers]:
					var mi := 1e9; var ma := -1e9
					for a in 25: for b in 25:
						var y: float = n.sol(lerpf(p.r[0], p.r[2], (a + 0.5) / 25.0), lerpf(p.r[1], p.r[3], (b + 0.5) / 25.0)); mi = minf(mi, y); ma = maxf(ma, y)
					if mi > p.s - 0.3 or ma < p.s + 0.3: fait = false; print("    ", n.nom, " de ", mi, " à ", ma, " seuil ", p.s)
				P.x = cx; P.z = cz; P.y = Rues.floor_y(cx, cz)
			var h: float = Rues.floor_y(P.x, P.z)
			dit(fait and absf(h - P.y) < 0.7, "passage %s → %s (%.0f, %.0f) sol %.1f / %.1f" % [de.nom, vers.nom, cx, cz, P.y, h])
	for a in m.M.ascenseurs:
		for monte in [true, false]:
			var d: AeroNiveau = a.bas if monte else a.haut
			if d != AeroNiveau.actuel: m.changer(d)
			G.player.x = a.x; G.player.z = a.z; G.player.y = a.yb if monte else a.yh; await im(2)
			m.prendre_ascenseur(a, monte); await im(400)
			dit(AeroNiveau.actuel == (a.haut if monte else a.bas) and absf(G.player.y - (a.yh if monte else a.yb)) < 0.1, "ascenseur %s %s : %.1f m" % [a.nom, "monte" if monte else "descend", G.player.y])

func _route() -> void:
	m.histoire.va(4)
	var v = null
	for w in m.voitures: if w.batterie > 0.0 and (v == null or Vector2(w.x + 875, w.z - 345).length() < Vector2(v.x + 875, v.z - 345).length()): v = w
	G.player.x = v.x; G.player.z = v.z; await im(2)
	m.monter(v)
	var l := []
	for c in load("res://scripts/aero/lieux/sol.gd").CHEMIN:
		if l.is_empty() or l[-1].distance_to(c[0]) < 1.0: l.append(c[0].lerp(c[1], 9.0 / c[0].distance_to(c[1])) if c[0].distance_to(c[1]) > 20.0 else c[0])
		else: l.append(c[0])
		l.append(c[1])
	l.insert(l.size() - 2, Vector2(-204, 0)); l.insert(l.size() - 2, Vector2(-204, 90))
	var t := 0.0
	for but in l:
		var t0 := t; var dmin := 1e9; var bl := 0
		while Vector2(v.x, v.z).distance_to(but) > 5.0 and t - t0 < 75.0:
			var d: Vector2 = but - Vector2(v.x, v.z)
			var a := atan2(-d.x, -d.y)
			var e := wrapf(a - v.cap, -PI, PI)
			# le jeu lit les commandes ; ici on conduit à sa place
			v.rouler(1.0 / 30.0, clampf(1.2 - absf(e), 0.25, 1.0), clampf(-e * 2.0, -1.0, 1.0))
			t += 1.0 / 30.0
			if int(t * 30) % 20 == 0: await im(1)
		dit(Vector2(v.x, v.z).distance_to(but) <= 5.0, "voiturette au point %s en %.0f s (est à %.0f, %.0f, h %.1f)" % [but, t - t0, v.x, v.z, v.position.y])
		if Vector2(v.x, v.z).distance_to(but) > 5.0: v.x = but.x; v.z = but.y; v.v = 0.0
	print("  trajet %.0f s, %.0f m" % [t, v.parcours])

func _butin() -> void:
	# depuis chaque repère on remplit la grille : tout doit être atteignable à pied dans son niveau
	var par := {}
	for n in m.M.niveaux: par[n] = []
	for k in m.M.reperes: var r: Dictionary = m.M.reperes[k]; par[r.n].append([k, r.x, r.z])
	for n in m.M.niveaux:
		if n != AeroNiveau.actuel: m.changer(n)
		var dep: Vector2
		if n == m.M.dehors: dep = Vector2(m.M.reperes.voiturettes.x, m.M.reperes.voiturettes.z)
		else:
			dep = Vector2.INF
			for p in m.M.portes: if n in [p.bas, p.haut]: dep = (p.o + p.u * 2.6) if p.axe == "u" else Vector2((p.r[0] + p.r[2]) * 0.5, (p.r[1] + p.r[3]) * 0.5) if p.axe == "y" else (Vector2(float(p.s) + (0.8 if p.haut == n else -0.8), (p.r[1] + p.r[3]) * 0.5) if p.axe == "x" else Vector2((p.r[0] + p.r[2]) * 0.5, float(p.s) + (0.8 if p.haut == n else -0.8)))
			for a in m.M.ascenseurs: if a.haut == n: dep = Vector2(a.x, a.z)
		if dep == Vector2.INF: print("  -- ", n.nom, " sans entrée"); continue
		var vu := _remplir(n, dep)
		for e in par[n]: dit(_atteint(vu, e[1], e[2]), "%s : %s atteignable" % [n.nom, e[0]])
		var t := 0; var bon := 0; var rate := []
		for b in m.M.butin:
			if b.n != n: continue
			t += 1
			if _atteint(vu, b.x, b.z): bon += 1
			elif rate.size() < 6: rate.append("%s (%.0f, %.0f)" % [b.k, b.x, b.z])
		print("  butin %s : %d / %d  %s" % [n.nom, bon, t, rate])
func _atteint(vu: PackedByteArray, x: float, z: float) -> bool:
	for dz in range(-2, 3):
		for dx in range(-2, 3):
			var c := Grid.cell_at(x + dx, z + dz)
			if c >= 0 and vu[c]: return true
	return false
func _remplir(n: AeroNiveau, dep: Vector2) -> PackedByteArray:
	var vu := PackedByteArray(); vu.resize(Grid.NX * Grid.NZ)
	var f := PackedInt32Array()
	for dz in range(-2, 3): for dx in range(-2, 3):
		var c0 := Grid.cell_at(dep.x + dx, dep.y + dz)
		if c0 >= 0 and Grid.walkable(c0): f.append(c0); vu[c0] = 1
	var i := 0
	while i < f.size():
		var c := f[i]; i += 1
		var x := Grid.OX + c % Grid.NX + 0.5; var z := Grid.OZ + c / Grid.NX + 0.5
		var h := n.sol(x, z)
		for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
			var q := c + int(d[1]) * Grid.NX + int(d[0])
			if q < 0 or q >= vu.size() or vu[q] or not Grid.walkable(q) or absf(n.sol(x + d[0], z + d[1]) - h) > 0.75: continue
			vu[q] = 1; f.append(q)
	return vu

## Ce qui bloque autour d'un point : --essai=quoi (ZB_LIEU=x,z,rayon)
func _quoi() -> void:
	var a := OS.get_environment("ZB_LIEU").split(",")
	var x := float(a[0]); var z := float(a[1]); var r := int(a[2])
	print("ICI ", m.M.avions.size(), " ", Grid.minces.get(Grid.cell_at(x, z), []))
	for j in range(-r, r + 1):
		var l := ""
		for i in range(-r, r + 1):
			var c := Grid.cell_at(x + i, z + j)
			var h := 0.0
			for g in Grid.minces.get(c, []): h = maxf(h, g[4])
			l += "#" if Grid.solid[c] > 1.0 else ("%d" % mini(9, int(h * 2)) if h > 0.3 else ("." if Grid.walkable(c) else "x"))
		print("%6.0f %s  sol %.2f" % [z + j, l, AeroNiveau.actuel.sol(x, z + j)])

func _carte() -> void:
	var M = m.M
	var W := int(M.X1 - M.X0); var H := int(M.Z1 - M.Z0)
	var i2 := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var plan: Image = M.get_meta("plan")
	for j in H:
		for i in W:
			var x: float = M.X0 + i + 0.5; var z: float = M.Z0 + j + 0.5
			var c := Color(0.12, 0.155, 0.11)
			var e: Array = M.dehors.zone_de(x, z)
			var q := Grid.cell_at(x, z)
			var pl: Color = plan.get_pixel(i, j)
			if pl.r > 0.5: c = Color(0.2, 0.205, 0.21)
			elif pl.g < 0.5: c = Color(0.31, 0.31, 0.3)
			if not e.is_empty() and float(e[5]) > 0.0: c = Color(0.46, 0.44, 0.38)
			var mur := false
			if q >= 0 and Grid.solid[q] > 1.0 and Grid.solid[q] < 90.0: mur = true
			elif q >= 0 and Grid.minces.has(q):
				for g in Grid.minces[q]: if g[4] > 1.6: mur = true
			if mur: c = Color(0.72, 0.7, 0.62)
			i2.set_pixel(i, j, c)
	# la route verte et les avions
	for v in M.avions:
		var u := Vector2(sin(v.ry), cos(v.ry)) if v.id != "jet" else Vector2(-cos(v.ry), sin(v.ry))
		var t: Vector3 = M.taille("aero/" + v.id).size; var L: float = maxf(t.x, t.z) * float(v.s); var o := Vector2(v.x - M.X0, v.z - M.Z0); var w := Vector2(-u.y, u.x)
		var bl := Color(0.86, 0.87, 0.88)
		for k in int(L * 2.0):
			var a := (k / (L * 2.0) - 0.5) * L
			for q in [-1.0, -0.5, 0.0, 0.5, 1.0]: var p: Vector2 = o + u * a + w * q * L * 0.045; i2.set_pixel(clampi(int(p.x), 0, W - 1), clampi(int(p.y), 0, H - 1), bl)
			for sg in [-1.0, 1.0]:
				for ep in 7: var p: Vector2 = o + u * (L * 0.08 - absf(a) * 0.55 - ep * 0.6) + w * sg * absf(a) * 0.95; i2.set_pixel(clampi(int(p.x), 0, W - 1), clampi(int(p.y), 0, H - 1), bl)
	for s in load("res://scripts/aero/lieux/sol.gd").CHEMIN:
		var L: float = s[0].distance_to(s[1])
		for k in int(L * 2.0):
			var p: Vector2 = s[0].lerp(s[1], k / (L * 2.0)) - Vector2(M.X0, M.Z0)
			for a in range(-1, 2): for b in range(-1, 2): i2.set_pixel(int(p.x) + a, int(p.y) + b, Color(0.25, 0.62, 0.34))
	i2.save_png("res://assets/aero_tex/carte.png"); dit(true, "carte %d x %d" % [W, H])

## Inventaire pour les documents : fouilles, corps, infectés, avions, vitres par zone.
func _liste() -> void:
	var M = m.M; var r := {}
	var ou := func(e: Dictionary) -> String:
		var n = e.get("n", M.dehors); var z: Array = n.zone_de(e.x, e.z)
		return n.nom + "/" + (String(z[4]) if not z.is_empty() else "-")
	for q in [["butin", M.butin], ["corps", M.corps], ["infectes", M.infectes]]:
		for e in q[1]:
			var k: String = ou.call(e); if not r.has(k): r[k] = {}
			var c: String = q[0] + (":" + str(e.k) if q[0] == "butin" else ""); r[k][c] = int(r[k].get(c, 0)) + 1
	var gen := {}
	for a in M.avions: var g := str(a.get("genre", a.get("id"))); gen[g] = int(gen.get(g, 0)) + 1
	var rep := {}
	for k in M.reperes: var q = M.reperes[k]; rep[k] = [snappedf(q.x, 0.1), snappedf(q.z, 0.1), snappedf(q.y, 0.1)]
	var f := FileAccess.open("/tmp/dl/liste.json", FileAccess.WRITE); f.store_string(JSON.stringify({"zones": r, "avions": gen, "reperes": rep, "vitres": M.vitres.size(), "lampes": M.lampes.size()}, " ")); f.close()
	dit(true, "inventaire écrit")

## Rien de démesuré : un sommet perdu à l'infini cache tout le décor.
func _tailles() -> void:
	var pire := 0
	for q in m.M.find_children("*", "MeshInstance3D", true, false):
		if q.mesh == null: continue
		var a: AABB = q.get_aabb()
		if a.size.length() > 3400.0 or a.position.y < -30.0 or a.end.y > 140.0 or not a.is_finite():
			pire += 1; if pire < 30: print("  démesuré : ", q.get_path(), " ", a, " ", q.material_override)
	dit(pire == 0, "aucun maillage démesuré (%d)" % pire)

## Ce que l'œil touche en premier (ZB_REP=repère,recul,site) : matière et maillage.
func _regard() -> void:
	var a := OS.get_environment("ZB_REP").split(",")
	pose(a[0], float(a[1])); await im(3)
	var P = G.player; var o := Vector3(P.x, m.M.reperes[a[0]].y + 1.68, P.z)
	for e in [[0.0, 0.0], [0.5, 0.0], [-0.5, 0.0], [0.0, -0.5], [0.0, 0.5]]:
		var d := Vector3(-sin(P.yaw + e[0]) * cos(e[1]), sin(e[1]), -cos(P.yaw + e[0]) * cos(e[1])); var l := []
		for q in m.M.find_children("*", "MeshInstance3D", true, false):
			if q.mesh == null or not q.is_visible_in_tree(): continue
			var bx: AABB = q.global_transform * q.get_aabb()
			if bx.intersects_ray(o, d) == null and not bx.has_point(o): continue
			var tm: TriangleMesh = q.mesh.generate_triangle_mesh()
			if tm == null: continue
			var inv: Transform3D = q.global_transform.affine_inverse(); var r := tm.intersect_ray(inv * o, (inv.basis * d).normalized())
			if not r.is_empty():
				var ma = q.mesh.surface_get_material(0); var nom := str(q.get_path())
				for k in AeroBati._m: if AeroBati._m[k] == ma: nom = k + " " + nom
				l.append([o.distance_to(q.global_transform * (r.position as Vector3)), nom.left(90), r.normal])
		l.sort_custom(func(u, v): return u[0] < v[0]); print("  regard ", e, " ", l.slice(0, 5))
	dit(true, "regardé")

## Couleurs des sommets et textures de chaque matière : rien de noir.
func _couleurs() -> void:
	var r := {}
	for q in m.M.find_children("*", "MeshInstance3D", true, false):
		if q.mesh == null or not String(q.get_path()).contains("/Gros/") and not String(q.get_path()).contains("/Details/"): continue
		var ma = q.mesh.surface_get_material(0); var nom := "?"
		for k in AeroBati._m: if AeroBati._m[k] == ma: nom = k
		var c: PackedColorArray = q.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]; var s := 0.0; var np := 0
		for i in range(0, c.size(), 7): s += c[i].get_luminance(); np += 1
		if not r.has(nom): r[nom] = [0, 0.0, 9.0, 0.0]
		r[nom][0] += 1; r[nom][1] += s / maxi(np, 1); r[nom][2] = minf(r[nom][2], s / maxi(np, 1))
	for k in r:
		var ma = AeroBati._m.get(k); var t := ""
		if ma is StandardMaterial3D and ma.albedo_texture:
			var im: Image = ma.albedo_texture.get_image(); if im: im = im.duplicate(); im.decompress(); im.resize(1, 1, Image.INTERPOLATE_TRILINEAR if im.has_mipmaps() else Image.INTERPOLATE_LANCZOS); t = str(im.get_pixel(0, 0))
		print("  couleur %s lots %d moyenne %.2f mini %.2f albedo %s texture %s" % [k, r[k][0], r[k][1] / r[k][0], r[k][2], ma.albedo_color if ma is StandardMaterial3D else "-", t])
	dit(true, "vu")

## Taille réelle de chaque objet posé (le plus grand exemplaire).
func _objets() -> void:
	for id in FileAccess.get_file_as_string("/tmp/dl/ids.txt").split("\n"):
		var i: Node3D = Cat.inst(id); add_child(i); var a := AABB(); var pr := true
		for q in i.find_children("*", "MeshInstance3D", true, false):
			var b: AABB = q.global_transform * q.get_aabb(); a = b if pr else a.merge(b); pr = false
		print("  objet %s %.2f x %.2f x %.2f bas %.2f" % [id, a.size.x, a.size.y, a.size.z, a.position.y]); i.queue_free()
	dit(true, "vu")


# ------------------------------------------------------------------ la vue au volant, le flou de mouvement, l'arme qui vit (--essai=mouvement)
## Des mains qui obéissent au test : ce qu'il met dans f remplace la souris et les touches.
class Faux extends "res://scripts/inp.gd":
	var f := {}
	func poll() -> void:
		super()
		for k in f: set(k, f[k])
static func faux():
	if not G.inp is Faux: G.inp = Faux.new(); G.main.add_child(G.inp)
	return G.inp

func _mouvement() -> void:
	var P = G.player; var I = faux(); var cam: Camera3D = G.camera
	m.histoire.va(4); await im(3)
	var v = null
	for w in m.voitures: if w.batterie > 0.0 and not w is AeroCamion and (v == null or Vector2(w.x + 875, w.z - 345).length() < Vector2(v.x + 875, v.z - 345).length()): v = w
	P.x = v.x; P.z = v.z; await im(2)
	G.settings.vue_voit = 1; m.monter(v); P.yaw = v.cap; P.pitch = -0.1; await im(20)
	var d0: float = cam.global_position.distance_to(v.position)
	dit(d0 > 2.0 and d0 < 7.5, "la voiturette est vue de derrière (%.1f m)" % d0)
	dit(m._pilote != null and m._pilote.visible, "Julien est assis au volant")
	dit(cam.is_position_in_frustum(v.position + Vector3(0, 1, 0)), "elle est dans l'image")
	# la souris tourne autour, sans tourner la voiturette
	var c0: float = v.cap
	for i in 12: I.f.mouse_x = 60.0; await im(1)
	I.f.erase("mouse_x")
	var e0 := absf(wrapf(P.yaw - v.cap, -PI, PI))
	dit(e0 > 0.3 and absf(wrapf(v.cap - c0, -PI, PI)) < 0.01, "la souris fait le tour (%.2f rad), la voiturette ne tourne pas" % e0)
	dit(cam.is_position_in_frustum(v.position + Vector3(0, 1, 0)), "elle reste dans l'image")
	await im(75)
	dit(absf(absf(wrapf(P.yaw - v.cap, -PI, PI)) - e0) < 0.05, "à l'arrêt, la vue reste où on l'a mise")
	for i in 150: v.v = 7.0; await im(1)
	dit(absf(wrapf(P.yaw - v.cap, -PI, PI)) < 0.12, "en roulant, elle revient derrière (%.2f rad)" % absf(wrapf(P.yaw - v.cap, -PI, PI)))
	var fl := 0.0
	for i in 12: v.v = 8.0; await im(1); fl = maxf(fl, G.hud.mvt.dernier)
	dit(fl > 0.0016 and G.hud.mvt.r.visible, "à pleine vitesse, les bords filent (%.4f)" % fl)
	v.v = 0.0; await im(40)
	dit(not G.hud.mvt.r.visible, "à l'arrêt, image nette et rien à calculer")
	I.f.knife_p = true; await im(1); I.f.erase("knife_p"); await im(3)
	dit(v.dedans() and not m._pilote.visible and cam.global_position.distance_to(v.position) < 2.6, "la touche du couteau passe sur le siège")
	I.f.knife_p = true; await im(1); I.f.erase("knife_p"); await im(3)
	dit(not v.dedans(), "et revient derrière")
	m.descendre(); await im(20)
	dit(m.voit == null and not m._pilote.visible and absf(cam.global_position.y - P.y - 1.62) < 0.25, "à pied, la vue revient aux yeux")
	# le camion
	var c = m.final.camion
	if c:
		m.monter(c); await im(20)
		dit(m.voit == c and cam.global_position.distance_to(c.position) > 4.0, "le camion est vu de derrière (%.1f m)" % cam.global_position.distance_to(c.position))
		m.descendre(); await im(5)
	await _arme_vit(self, cam)

## Commun aux deux chapitres : en visant, l'arme suit avec du retard, revient, et la balle part où pointent les mires.
static func _arme_vit(t, cam: Camera3D) -> void:
	var P = G.player; var I = faux(); var W = G.weapons
	P.sprint = false; P.pitch = 0.0; P.vx = 0.0; P.vz = 0.0
	I.f.ads = true
	for i in 40: await t.im(1)
	t.dit(P.ads > 0.95, "il vise")
	t.dit(W.tenue.length() < 0.012, "sans bouger, l'arme respire à peine (%.4f)" % W.tenue.length())
	var mx := 0.0; var fl := 0.0
	I.f.ads = true
	for i in 10: I.f.mouse_x = 40.0; await t.im(1); mx = maxf(mx, absf(W.tenue.x)); fl = maxf(fl, G.hud.mvt.dernier)
	I.f.erase("mouse_x")
	t.dit(mx > 0.006 and mx < 0.045, "en tournant, elle traîne derrière le regard (%.4f rad)" % mx)
	var b: Dictionary = W.aim_basis(); var axe: Vector3 = -cam.global_transform.basis.z
	t.dit(b.d.angle_to(axe) < 0.09, "la balle part où pointent les mires (%.4f rad du centre)" % b.d.angle_to(axe))
	I.f.ads = true
	for i in 40: await t.im(1)
	t.dit(W.tenue.length() < 0.012, "puis elle revient au centre (%.4f)" % W.tenue.length())
	I.f.erase("ads")
	for i in 20: await t.im(1)
	for i in 10: I.f.mouse_x = 160.0; await t.im(1); fl = maxf(fl, G.hud.mvt.dernier)
	I.f.erase("mouse_x")
	t.dit(fl > 0.0016, "se retourner vite fait un flou (%.4f)" % fl)
	await t.im(30)
	t.dit(not G.hud.mvt.r.visible, "immobile, l'image est nette")
	var av: float = G.settings.flou; G.settings.flou = 0.0
	for i in 10: I.f.mouse_x = 160.0; await t.im(1)
	I.f.erase("mouse_x")
	t.dit(not G.hud.mvt.r.visible, "réglage à 0 : pas de flou"); G.settings.flou = av

## Images de la conduite (--essai=vues) : à l'arrêt, en tournant autour, à pleine vitesse, du siège, le camion.
func _vues() -> void:
	RenderingServer.render_loop_enabled = false
	var V = load("res://tools/vue_mouvement.gd").new(); add_child(V)
	var P = G.player; m.histoire.va(4); await im(3)
	var v = null
	for w in m.voitures: if w.batterie > 0.0 and not w is AeroCamion and (v == null or Vector2(w.x + 875, w.z - 345).length() < Vector2(v.x + 875, v.z - 345).length()): v = w
	P.x = v.x; P.z = v.z; await im(2); G.settings.vue_voit = 1; m.monter(v); P.yaw = v.cap; P.pitch = -0.1; await im(20)
	await V.clic("2_arret")
	P.yaw = v.cap + 2.4; await im(6); await V.clic("2_autour"); P.yaw = v.cap
	for i in 20: v.v = 8.5; await im(1)
	v.v = 8.5; await V.clic("2_vite", 2)
	G.settings.vue_voit = 0; for i in 12: v.v = 8.5; await im(1)
	v.v = 8.5; await V.clic("2_siege", 2); G.settings.vue_voit = 1; v.v = 0.0; m.descendre(); await im(5)
	var c = m.final.camion
	if c: m.monter(c); P.yaw = c.cap; await im(20); await V.clic("2_camion"); m.descendre()
	RenderingServer.render_loop_enabled = true
