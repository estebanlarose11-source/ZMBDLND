extends "res://tools/essai_quartiers.gd"
## Essai du corps à corps, de la tronçonneuse, du clubhouse et d'Hubert : `-- --club`.

class Gachette extends "res://scripts/inp.gd":
	func poll() -> void:
		super()
		fire = true

func _un(d := 1.5) -> Variant:
	M.clear_zombies()
	var P = G.player
	P.yaw = 0.0; P.pitch = 0.0
	var st: Dictionary = G.director.zombie_stats(G.director.curves(1.0, G.md()), G.md())
	var zb = G.director.spawn(P.x, P.z - d, st)
	zb.active = true; zb.dormant = false; zb.statue = 0.0
	zb.x = P.x; zb.z = P.z - d; zb.yaw = 0.0
	return zb

## Frappe jusqu'à la mort (au plus n coups) ; renvoie le nombre de coups.
func _tue(arme: String, lourd := false, n := 8, pitch := 0.0) -> Array:
	var Me = G.melee; var P = G.player
	if not arme in Me.possede: Me.possede.append(arme)
	Me.arme = arme; Me.en_main = true; Me.journal.clear()
	var zb = _un()
	var pv: float = zb.hp
	for k in n:
		zb.x = P.x; zb.z = P.z - 1.4
		P.yaw = 0.0; P.pitch = pitch if pitch != 0.0 else (0.04 if zb.H > 1.6 else -0.1)
		Me.coup = null
		Me.frapper(lourd)
		for i in 36:
			M._process(1.0 / 30.0); P.yaw = 0.0
			if pitch != 0.0: P.pitch = pitch
			if zb.dead: break
			zb.x = P.x; zb.z = P.z - 1.4
		if zb.dead: await pas(10); return [k + 1, pv, Me.journal.duplicate()]
	return [99, zb.hp, Me.journal.duplicate()]

func lancer() -> void:
	M = G.main
	M.fixed_dt = 1.0 / 30.0
	M.start_game("normal", false)
	G.quest.power_now(); M._open_doors(); G.act2.done_now(); M._goto("ville")
	G.cine.rapide = true
	for i in 20: await pas(2)
	G.mode = "play"; G.cheat.god = true; G.cheat.noz = true
	M.clear_zombies()
	var Me = G.melee
	aller(-150.0, 25.0)
	var quoi := "armes" if "--armes" in OS.get_cmdline_user_args() else "lieu"
	if quoi == "armes":
		await _armes(); _fin(); return
	Me.donner("tronco")
	await _lieu(); _fin()

func _fin() -> void:
	print("QUARTIERS BILAN %d ok, %d ratés %s" % [ok, rates.size(), rates])
	get_tree().quit()

func _armes() -> void:
	var Me = G.melee
	var tetes := 0; var membres := 0
	for a in Me.ORDRE:
		if a == "tronco": continue
		var r: Array = await _tue(a)
		var r2: Array = await _tue(a, true)
		for x in [r, r2]:
			if x[2].has("tete"): tetes += 1
			for p in ["bras_g", "bras_d", "jambe_g", "jambe_d"]: membres += int(x[2].get(p, 0))
		dit("tuer avec : " + a, r[0] < 9 and r2[0] < 9, "%d coups, lourd %d · %s %s" % [r[0], r2[0], r[2], r2[2]])
	dit("des têtes volent", tetes >= 3, str(tetes))
	for a in ["hache", "katana", "machette", "hachoir", "pelle", "katana"]:
		var r: Array = await _tue(a, false, 8, -0.5)
		for p in ["bras_g", "bras_d", "jambe_g", "jambe_d"]: membres += int(r[2].get(p, 0))
		print("  bas ", a, r, " ", Me.dernier)
	dit("des membres tombent", membres >= 2, str(membres))
	var g: Array = await _tue("golf")
	dit("le club arrache la tête", g[2].has("tete"), str(g[2]))
	# la tronçonneuse, dans le coffre du bijoutier
	Me.possede = ["couteau"]; Me.arme = "couteau"; Me.en_main = false
	var tr = Me.ramasses.filter(func(e): return e.arme == "tronco")[0]
	dit("cachée tant que le coffre est fermé", tr.cache and not tr.node.visible)
	var sp = G.fouille.spots.filter(func(s): return s.id == Quartiers.COFFRE)[0]
	aller(sp.front.x, sp.front.y); G.player.yaw = atan2(-(sp.p.x - sp.front.x), -(sp.p.z - sp.front.y))
	G.acces.give("pince"); G.fouille.search(sp)
	var it = Me.interact()
	dit("elle est là", it != null and "Tronçonneuse" in it.text.call(), it.text.call() if it else "rien")
	if it: it.use.call()
	for i in 60:                                    # sa cinématique
		if G.mode == "play" and Me.arme == "tronco": break
		await pas(10)
	dit("en main", Me.arme == "tronco" and Me.en_main)
	aller(-150.0, 25.0)
	Me.journal.clear()
	var zb = _un(1.3)
	var vraies = G.inp
	G.inp = Gachette.new(); add_child(G.inp)
	for i in 150:
		M._process(1.0 / 30.0)
		G.player.yaw = 0.0; G.player.pitch = 0.0
		if zb.dead: break
		zb.x = G.player.x; zb.z = G.player.z - 1.2
	G.inp = vraies
	dit("elle démarre et coupe", zb.dead and not Me.journal.is_empty(), "%s essence %d" % [Me.journal, Me.essence])
	await pas(60)
	dit("les morceaux s'arrêtent", Me.bouts.all(func(b): return b.n.position.y > -0.5), str(Me.bouts.size()))

func _lieu() -> void:
	var Me = G.melee
	var it
	M.clear_zombies()
	G.voix.reset()
	aller(-169.0, -53.0)
	var vu := inonde(-169.0, -53.0)
	dit("on entre au bar", pris(vu, -182.5, -79.0)); dit("au vestiaire", pris(vu, -190.0, -77.5))
	for s in Club.SPOTS:
		var q = G.fouille.spots.filter(func(x): return x.id == s[0])[0]
		dit("fouille " + s[0], pris(vu, q.front.x, q.front.y) or s[0] == "club_commode", str(q.front))
	aller(-185.3, -81.1); G.player.yaw = PI / 2
	it = Me.interact()
	dit("le club au râtelier", it != null and "golf" in it.text.call(), it.text.call() if it else "rien")
	if it: it.use.call()
	aller(-178.9, -78.5); G.player.yaw = -PI / 2
	var c := Grid.collide(Vector2(-178.0, -78.5), 0.3)
	dit("la porte du salon arrête", absf(c.x + 178.0) > 0.25, str(c))
	await pas(4)
	it = G.club.interact()
	dit("frapper à la porte", it != null, it.text.call() if it else "rien")
	if it: it.use.call()
	for i in 40:
		if G.mode == "play" and G.club.ouvert: break
		await pas(15)
	await pas(30)
	dit("Hubert suit", G.equipe.gens.hubert.etat == 2 and G.equipe.gens.hubert.visible)
	dit("la porte s'ouvre", G.club.ouvert and Grid.collide(Vector2(-178.0, -78.5), 0.3).distance_to(Vector2(-178.0, -78.5)) < 0.05)
	var iv := inonde(-182.5, -79.0)
	for z in range(-84, -75):
		var L := ""
		for x in range(-183, -172): L += ("." if iv[Grid.cell_at(x + 0.5, z + 0.5)] else ("#" if Grid.solid[Grid.cell_at(x + 0.5, z + 0.5)] >= 0.3 else "o"))
		print("  carte ", z, " ", L)
	dit("le salon est joignable", pris(inonde(-182.5, -79.0), -175.6, -78.6))
	aller(-175.5, -83.2); G.player.yaw = 0.0
	it = G.caches.interact()
	dit("le fusil de la cheminée", it != null and "Prendre" in it.text.call(), it.text.call() if it else "rien")
	aller(-184.0, -66.0); await pas(120)
	var h = G.equipe.gens.hubert
	dit("il me rejoint", Vector2(h.x - G.player.x, h.z - G.player.z).length() < 6.0, "%.1f m" % Vector2(h.x - G.player.x, h.z - G.player.z).length())
	G.voix.taire(); G.radio.skip(); G.voix.cd.clear()
	G.player.yaw = atan2(-(h.x - G.player.x), -(h.z - G.player.z))
	h.x = G.player.x - sin(G.player.yaw) * 1.5; h.z = G.player.z - cos(G.player.yaw) * 1.5
	it = G.equipe.interact()
	dit("lui parler", it != null and "Hubert" in it.text.call(), it.text.call() if it else "rien")
	if it: it.use.call()
	dit("il répond", G.voix.occupe(), str(G.voix.journal.slice(-1)))
	var sons := 0
	for ev in G.voix.par_event:
		for e in G.voix.par_event[ev]:
			for x in e.lines:
				if G.voix._son(x.audio) == null: sons += 1
	dit("toutes les répliques ont leur voix", sons == 0, "%d manquent" % sons)
	# sauvegarde
	var s1: Dictionary = Me.state(); var e1: Dictionary = G.equipe.state()
	Me.reset(); G.club.reset(); G.equipe.reset()
	Me.restore(s1); G.equipe.restore(e1); await pas(4)
	dit("sauvegarde", "tronco" in Me.possede and "golf" in Me.possede and G.equipe.gens.hubert.etat == 2 and G.club.ouvert)
