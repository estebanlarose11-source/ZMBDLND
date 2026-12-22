extends Node
## --bowling : les pistes, la clé, le passage, les esprits, l'Aspire Z, joués pour de vrai.
var ok := 0
var rate := 0
var f0 := 0
func dit(t: String, c: bool, d := "") -> void:
	if c: ok += 1
	else: rate += 1
	print("BOWLING %s %s %s" % ["ok   " if c else "RATÉ ", t, d])
func att(s: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < s * 1000.0: await get_tree().process_frame
func aller(x: float, z: float, yaw := 0.0) -> void:
	var P = G.player
	P.x = x; P.z = z; P.y = Rues.floor_y(x, z); P.yaw = yaw; P.pitch = 0.0; P.vx = 0.0; P.vz = 0.0; P.vy = 0.0
	Grid.flow_now(x, z)

func lancer() -> void:
	G.main.start_game("normal", false)
	G.quest.power_now(); G.main._open_doors(); G.act2.done_now(); G.act2.city_seen = true; G.cine.rapide = true
	await att(2.0)
	G.mode = "play"; G.cheat.noz = true; G.cheat.god = true; G.main.clear_zombies()
	await run()

func run() -> void:
	var P = G.player; var B: Bowling = G.bowling; var Q: Pistes = B.pistes
	# les étages : on peut aller partout à pied, sauf au grenier fermé
	aller(150.0, 57.0)
	var va := func(x: float, z: float) -> bool: return Grid.walk_dist(x, z) >= 0.0
	for e in [["piste 1", 137.3, 50.0], ["arcade", 158.0, 42.0], ["entrée", 160.0, 56.0], ["dehors", 170.0, 56.0], ["haut de l'escalier", 153.4, 71.0], ["mezzanine", 141.0, 70.0], ["bureau", 146.0, 76.5]]: dit("à pied : " + e[0], va.call(e[1], e[2]), "%.1f m" % Grid.walk_dist(e[1], e[2]))
	dit("grenier fermé", not va.call(160.0, 67.5))
	if va.call(160.0, 67.5):
		var c := Vector2(160.5, 67.5); var ch := []
		for k in 40:
			var n = Grid.next_step(c.x, c.y)
			if n == null: break
			c = Vector2(n.x, n.y) if n is Vector2 else Vector2(n.x, n.z); ch.append(c)
		print("CHEMIN ", ch)
		if OS.has_environment("COURT"): get_tree().quit(); await att(5.0)
	dit("hauteurs", is_equal_approx(Rues.floor_y(140.0, 70.0), 3.6) and is_equal_approx(Rues.floor_y(160.0, 70.0), 7.4) and Rues.floor_y(153.0, 66.0) > 1.7)
	dit("la balle s'arrête sur la mezzanine", absf(Grid.ray_t(Vector3(142, 6.0, 68.6), Vector3.DOWN, 50.0) - 2.4) < 0.02)
	dit("on voit le hall depuis la mezzanine", Grid.line_of_sight(Vector3(144.0, 5.2, 64.4), Vector3(144.0, 1.2, 50.0)))
	dit("on ne voit pas à travers le plancher", not Grid.line_of_sight(Vector3(144.0, 5.2, 70.0), Vector3(144.0, 1.2, 60.0)))
	# monter l'escalier en marchant
	aller(153.4, 61.0, PI)
	# une vraie partie : un lancer droit, au centre de la piste 3
	aller(Pistes.piste_x(2), 55.0, 0.0)
	var T := []
	for tour in 2:                                    # huit boules à la fois, de plus en plus de travers
		for i in 8: Q.lancer(Vector3(Pistes.piste_x(i) + (i - 3.5) * 0.05, 0.25, 52.0), Vector3(0, 0, -(8.0 + tour * 3.0)), i % 5, true)
		var t0 := Time.get_ticks_msec()
		while Q.P.any(func(l): return l.lancers.is_empty()) and Time.get_ticks_msec() - t0 < 14000: await get_tree().process_frame
		T.append(Q.P.map(func(l): return l.lancers[0] if l.lancers.size() > 0 else -1))
		Q.reset()
	dit("tous les lancers comptés", T.all(func(l): return l.min() >= 0), str(T))
	dit("ça tombe, avec des strikes possibles", T.any(func(l): return l.max() >= 9))
	dit("règles : 12 strikes = 300", Pistes.total([10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10]) == 300)
	dit("règles : partie de 9/ partout = 190", Pistes.total([9, 1, 9, 1, 9, 1, 9, 1, 9, 1, 9, 1, 9, 1, 9, 1, 9, 1, 9, 1, 9]) == 190)
	dit("règles : fin de partie", Pistes.ou([10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10])[2] and not Pistes.ou([10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10])[2])
	# la boule fauche un zombie
	var zb = G.director.spawn(Pistes.piste_x(0), 48.0, {"type": "civil", "kind": "walk", "hp": 100.0, "speed": 0.0, "level": 1.0})
	zb.state = "chase"; zb.position.y = 0.1
	aller(Pistes.piste_x(0), 55.0, 0.0); Q.prendre(); Q.elan = 1.0; Q._lancer()
	await att(2.0)
	dit("la boule fauche un zombie", zb.dead)
	# la quille dorée, à la balle
	Q._relever(6, true); Q.cle_sortie = false; B.cle = false
	aller(Pistes.piste_x(6), 52.0, 0.0)
	var o := Vector3(P.x, 1.6, P.z); var or_: Vector3 = Q.P[6].q[4].global_position + Vector3(0, 0.3, 0)
	Q.P[6].q[0].visible = false; Q.P[6].q[0].position.y = -3.0
	Q.balle(o, (or_ - o).normalized(), 60.0)
	await att(2.5)
	dit("la quille dorée tombe, la clé sort", Q.cle_sortie)
	aller(150.3, 53.9, PI)
	var it = Q.interact(Vector2(P.x, P.z), "E")
	dit("on ramasse la clé", it != null and String(it.text.call()).contains("clé"))
	if it: it.use.call()
	aller(148.5, 76.6, -PI / 2.0)
	it = B.interact()
	dit("le passage s'ouvre avec la clé", B.cle and it != null)
	if it: it.use.call()
	Grid.flow_now(148.5, 76.6)
	dit("on monte au grenier", va.call(160.0, 67.5), "%.1f m" % Grid.walk_dist(160.0, 67.5))
	if G.esprits and G.esprits.has_method("essai"): await G.esprits.essai(self)
	# les boîtes mystères
	for i in G.boites.L.size():
		var b: Dictionary = G.boites.L[i]
		var f := Vector2(sin(b.yaw), cos(b.yaw)) * 1.0
		aller(b.p.x + f.x, b.p.y + f.y, b.yaw)
		var libre: bool = Grid.collide(Vector2(P.x, P.z), 0.28).distance_to(Vector2(P.x, P.z)) < 0.05
		var q = G.boites.interact()
		var titre: String = q.text.call() if q else "rien"
		if i > 0: G.troc.biens["conserve"] = 3
		q = G.boites.interact(); q.use.call(); b.id = ["m4a1", "nain", "spas12"][i]
		var debut := Time.get_ticks_msec()
		while b.etat == 1 and Time.get_ticks_msec() - debut < 15000: await att(0.1)
		var q2 = G.boites.interact()
		if q2: q2.use.call()
		dit("boîte mystère : " + b.nom, libre and (b.id == "nain" and q2 == null or q2 != null and P.guns.any(func(g): return g.id == b.id)), "%s · libre %s · état %d · mode %s" % [titre.right(60), libre, b.etat, G.mode])
	print("BOWLING FIN : %d ok, %d ratés" % [ok, rate])
	get_tree().quit()
