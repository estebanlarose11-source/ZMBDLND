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
func etape(i: int) -> void: dit(m.histoire.etape == i, "étape %d « %s » (est à %d)" % [i, AeroHistoire.ETAPES[mini(i, 16)][1], m.histoire.etape])

func lancer(q: String) -> void:
	m = G.main
	m.start_game("normal", false)
	G.cheat = {"god": true, "noz": q != "vivant", "see": false}
	G.cine.rapide = true
	await im(5)
	await call("_" + q)
	print("ESSAI %s : %d / %d" % [q, ok, ok + ko]); get_tree().quit(0 if ko == 0 else 1)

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
	await pose("carburant"); await agit("vanne"); await im(1900); etape(15)
	await pose("petit_avion"); await agit("plein"); await im(30)
	dit(G.mode == "fin", "le décollage joue (mode %s)" % G.mode)
	await im(1150); dit(G.mode == "over", "écran de fin (mode %s)" % G.mode)

func _portes() -> void:
	m.histoire.va(16)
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

