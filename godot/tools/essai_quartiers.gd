extends Node
## Essai des quartiers : `-- --quartiers`. Tout est-il joignable à pied ? le barrage tient-il ? murs, balles, golf, coffre.
var M
var ok := 0
var rates := []

func dit(n: String, b: bool, d := "") -> void:
	print("QUARTIERS %s : %s %s" % [n, "ok" if b else "RATÉ", d])
	if b: ok += 1
	else: rates.append(n)

func pas(n: int, dt := 1.0 / 30.0) -> void:
	for i in n: M._process(dt)
	await get_tree().process_frame

func aller(x: float, z: float) -> void:
	var P = G.player
	P.x = x; P.z = z; P.vx = 0.0; P.vz = 0.0
	Grid.flow_now(x, z)
	M._process(1.0 / 30.0)

## Toutes les cases joignables depuis (x, z), sans limite de distance.
func inonde(x: float, z: float) -> PackedByteArray:
	if not Grid._mask_ok: Grid._build_mask()
	var vu := PackedByteArray(); vu.resize(Grid.NX * Grid.NZ)
	var q := PackedInt32Array([Grid.cell_at(x, z)])
	vu[q[0]] = 1
	var h := 0
	while h < q.size():
		var c := q[h]; h += 1
		for k in 8:
			if Grid._mask[c] & (1 << k):
				var n := c + Grid._off[k]
				if vu[n] == 0: vu[n] = 1; q.append(n)
	return vu

func pris(vu: PackedByteArray, x: float, z: float) -> bool:
	for dz in [0.0, 0.7, -0.7]:
		for dx in [0.0, 0.7, -0.7]:
			var c := Grid.cell_at(x + dx, z + dz)
			if c >= 0 and vu[c]: return true
	return false

func lancer() -> void:
	M = G.main
	M.fixed_dt = 1.0 / 30.0
	M.start_game("normal", false)
	G.quest.power_now(); M._open_doors(); G.act2.done_now(); M._goto("ville")
	G.cine.rapide = true
	for i in 30: await pas(2)
	G.mode = "play"; G.cheat.god = true; G.cheat.noz = true
	M.clear_zombies()
	var t0 := Time.get_ticks_msec()
	var a := inonde(28.5, 48.5)
	print("  inondation %d ms, grille %d × %d" % [Time.get_ticks_msec() - t0, Grid.NX, Grid.NZ])
	var b := inonde(28.5, 138.5)
	dit("le barrage tient", not pris(a, 28.5, 138.5))
	var D := Quartiers.data()
	var ko := []
	for s in D.sites:
		if not pris(a, s[0], s[1]) and not pris(b, s[0], s[1]): ko.append([s[2], s[0], s[1]])
	dit("45 bâtiments joignables", ko.is_empty(), str(ko))
	ko = []
	var na := 0
	for s in D.spots:
		if pris(a, s.avant_x, s.avant_z): na += 1
		elif not pris(b, s.avant_x, s.avant_z): ko.append(s.id)
	dit("180 fouilles joignables", ko.is_empty(), "%d avant le barrage, manquent %s" % [na, ko])
	for l in D.lieux: dit("lieu " + l[0], pris(a, l[1], l[2]) or pris(b, l[1], l[2]), "avant le barrage" if pris(a, l[1], l[2]) else "après")
	# murs et balles : la façade de la bijouterie
	var s0: Array = D.sites.filter(func(s): return s[2] == "Bijouterie")[0]
	aller(s0[0], s0[1]); await pas(3)
	dit("dans la bijouterie", Vector2(G.player.x - s0[0], G.player.z - s0[1]).length() < 0.8, "%.1f %.1f" % [G.player.x, G.player.z])
	var t := Grid.ray_t(Vector3(s0[0], 1.5, s0[1]), Vector3(1, 0, 0), 60.0)
	dit("une balle s'arrête au mur", t < 14.0, "%.2f m" % t)
	var p := Vector2(s0[0], s0[1])
	for i in 400: p = Grid.collide(p + Vector2(0.05, 0.0), 0.3)
	dit("le mur arrête le joueur", p.x < s0[0] + 12.0, "%.2f m" % (p.x - s0[0]))
	# le coffre : il faut la pince
	var sp = G.fouille.spots.filter(func(q): return q.id == Quartiers.COFFRE)[0]
	aller(sp.front.x, sp.front.y); G.player.yaw = atan2(-(sp.p.x - sp.front.x), -(sp.p.z - sp.front.y))
	var it = G.fouille.interact()
	dit("coffre fermé au cadenas", it != null and "Cadenas" in it.text.call(), it.text.call() if it else "rien")
	G.acces.items["pince"] = true
	it = G.fouille.interact()
	dit("coffre à couper", it != null and it.has("hold"), it.text.call() if it else "rien")
	if it: it.use.call(); await pas(2); dit("coffre ouvert", sp.done, str(G.fouille.last_got))
	# le mini-golf, trois trous
	var Q = G.act2.quartiers
	aller(Quartiers.GOLF.x - 8.6, -65.5); await pas(20)
	dit("le nom du lieu", Q.dedans == "Mini-golf", Q.dedans)
	dit("invite du golf", Q.interact() != null)
	Q.frapper(Vector2(1, 0), 7.9); for i in 300: Q._golf_tick(1.0 / 30.0)
	dit("trou 1 en ligne droite", Q._golf.piste == 1, str(Q._golf))
	var essais := 0
	while Q._golf.piste < 3 and not Q._golf.fin and essais < 60:       # viser le passage, puis le trou
		essais += 1
		var pos := Vector2(Q._golf.x, Q._golf.y)
		var but := Vector2(8.6, 0.0)
		if Q._golf.piste == 1 and pos.x < 0.2: but = Vector2(1.5, -1.9)
		if Q._golf.piste == 2: but = Vector2(-1.5, 1.6) if pos.x < -2.8 else (Vector2(4.5, -1.6) if pos.x < 3.2 else but)
		if Q._golf.piste == 2 and pos.x < -2.8 and pos.y < 0.6 and pos.x > -5.0: but = Vector2(-4.0, 1.6)
		Q.frapper((but - pos).rotated(randf_range(-0.03, 0.03)), minf(8.2, sqrt(2.0 * 1.8 * (but - pos).length()) + 0.4))
		for i in 90: Q._golf_tick(0.1)
	dit("les trois trous se jouent", Q._golf.fin, "%d coups" % Q._golf.coups)
	# les morts des quartiers
	G.cheat.noz = false
	aller(-137.0, 85.0)
	for i in 30: await pas(15)
	dit("des morts dans les Résidences", Q.vivants() > 0, "%d (%d zombies)" % [Q.vivants(), G.zombies.size()])
	var pc = Q.point_cache()
	dit("point caché pour les poursuivants", pc != null, str(pc))
	# la patrouille marche
	M.clear_zombies()
	for f in Q.foyers: f.list = []; f.tues = 0 if f.has("pts") else f.n
	aller(-150.0, 50.0)
	var ro: Dictionary = {}
	for i in 20:
		await pas(10)
		for f in Q.foyers:
			if f.has("pts") and not f.list.is_empty(): ro = f
		if not ro.is_empty(): break
	dit("une patrouille est là", not ro.is_empty(), "%d" % (ro.list.size() if not ro.is_empty() else 0))
	if not ro.is_empty():
		var p0 := Vector2(ro.list[0].x, ro.list[0].z); var chemin := 0.0; var der := p0
		G.player.x = -150.0; G.player.z = 43.0
		for i in 60:
			await pas(15)
			if ro.list.is_empty(): break
			var q := Vector2(ro.list[0].x, ro.list[0].z)
			chemin += q.distance_to(der); der = q
		dit("elle fait sa ronde", chemin > 12.0, "%.0f m en 30 s, au point %s" % [chemin, ro.get("ronde", {}).get("i")])
	Q.reset()
	# un zombie traverse une porte jusqu'à Julien
	M.clear_zombies(); G.cheat.noz = true
	var st := {"kind": "walk", "speed": 1.4, "hp": 100.0, "level": 1.0, "type": "civil", "erre": true}
	aller(-180.0, 43.0)
	G.cheat.noz = false
	var zb = G.director.spawn(-180.0, 26.0, st); zb.spot()
	var d0 := 99.0
	for i in 60:
		await pas(10)
		if not is_instance_valid(zb): break
		d0 = Vector2(zb.x - G.player.x, zb.z - G.player.z).length()
		if d0 < 1.6: break
	dit("un mort entre dans la maison Mercier", d0 < 1.6, "%.1f m" % d0)
	await _survie(st)
	print("QUARTIERS BILAN %d ok, %d ratés %s" % [ok, rates.size(), rates])
	get_tree().quit()

## H12 et refuges : barricades, coffre partagé, sauvegarde.
func _survie(st: Dictionary) -> void:
	var B = G.barricades
	M.clear_zombies(); G.cheat.noz = true
	aller(-180.0, 43.0)
	var pr: Array = B.portes.filter(func(p): return absf(p.c.x + 180.0) < 1.0 and absf(p.c.y - 43.0) < 8.0)
	dit("deux portes à barricader", pr.size() == 2)
	aller(-180.0, pr[0].c.y + 1.0); G.player.yaw = 0.0; G.player.pitch = 0.0
	var it = M._interact()
	dit("invite de la barricade", it != null and "Barricader" in String(it.text.call()), str(it.text.call()) if it else "rien")
	for p in pr:
		for i in 3: B.poser(p)
	dit("trois planches, pas une de plus", pr[0].n == 3 and pr[0].reste == 0)
	var g := Grid.collide(Vector2(-180.0, pr[0].c.y), 0.35)
	dit("la barricade arrête un corps", absf(g.y - pr[0].c.y) > 0.3, str(g))
	dit("la barricade se sauvegarde", B.state().size() == 2)
	var mem: Dictionary = B.state()
	B.reset(); B.restore(mem)
	dit("et se recharge", pr[0].n == 3 and pr[0].rect != null)
	aller(-180.0, 43.0)
	G.cheat.noz = false
	var zb = G.director.spawn(-180.0, 33.0, st); zb.spot()
	var tenu := 0.0; var cede := false
	for i in 200:
		await pas(10)
		if not is_instance_valid(zb): break
		if pr[0].n == 0 and pr[0].bois.is_empty(): cede = true
		if cede: break
		tenu += 10.0 / 30.0
	dit("le mort cogne, la porte tient puis cède", cede and tenu > 8.0, "%.0f s · dernier %s" % [tenu, [zb.x, zb.z, pr[0].n, pr[0].pv]])
	# le coffre
	M.clear_zombies(); G.cheat.noz = true
	var R = G.refuges
	G.player.meds = 2
	dit("déposer au coffre", R.deposer("trousse") and G.player.meds == 1 and R.coffre.size() == 1)
	G.mode = "play"
	var ecrit: bool = G.sauve.write("essai")
	var lu = G.sauve._read()
	dit("le coffre est dans la sauvegarde", ecrit and lu is Dictionary and (lu.get("coffre", []) as Array).size() == 1, str(lu.get("coffre")) if lu is Dictionary else "illisible")
	dit("reprendre au coffre", R.reprendre(0) and G.player.meds == 2 and R.coffre.is_empty())
	var r = R.at("mercier")
	dit("un lit dans la maison Mercier", r != null)
	if r:
		aller(r.p.x + 1.2, r.p.z); G.player.pitch = -1.0
		it = R.interact()
		dit("invite du coffre", it != null and "coffre" in String(it.text.call()).to_lower())
		G.mode = "play"
		M.open_troc("coffre"); dit("écran du coffre", G.mode == "troc"); M.close_troc()
		G.player.pitch = 0.0
		R.rest(r); dit("refuge aménagé", R.niveau == R._niveau(), "niveau %d" % R.niveau)
	G.mode = "play"
