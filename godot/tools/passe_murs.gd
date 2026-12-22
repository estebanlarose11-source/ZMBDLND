extends "res://tools/serres.gd"
## L'inverse de serres.gd : ce qu'on voit mais qu'on traverse. `-- --traverse` (avec le rendu, --quality=0).
## 1) portes fermées, depuis le départ : quelles zones atteint-on sans rien avoir trouvé ? (sauts d'étape)
## 2) partout où l'on marche : un pas de 25 cm coupe-t-il quelque chose de visible à hauteur de genou, de taille et de tête ?
## Écrit user://traverse.txt (une ligne par endroit : x, z, zone, nombre de pas, objets).
const P := 0.25
const R := 0.36
var ox := 0.0
var oz := 0.0
var nx := 0
var nz := 0

## Ce qui ne doit pas être bouché : une porte (elle s'ouvre), un décor caché du complexe, un rayon de lumière, des branches.
const PASSE := ["Rayon", "sapin", "biblio.glb", "Bowling_verre", "Bowling_chrome", "Quetes/", "Dehors/"]
func _a_boucher(q: Vector2i, noms: Dictionary) -> bool:
	var c := Grid.cell_at(q.x + 0.5, q.y + 0.5)
	if c < 0 or Grid.door_of[c] != null: return false
	var dedans: bool = Grid.zone_of[c] != "ville"
	for k in noms.keys():
		var s: String = k
		if PASSE.any(func(m): return s.contains(m)) or dedans and (s.begins_with("Ville/") or s.begins_with("Acte2/")): noms.erase(k)
	return not noms.is_empty()

## Les murs vus mais traversés deviennent des obstacles exacts : data/bouche.json, lu par quartiers.gd (stamp).
func _ecrire(ar: Array) -> void:
	var l := []
	ar.sort_custom(func(a, b): return a[2] < b[2])
	var pres := {}                                 # [sens, place à 2 cm près] → le pan en cours
	for e in ar:
		var u = null
		for d in [0, 1, -1]:
			var v = pres.get([e[0], roundi(e[1] / 0.02) + d])
			if v != null and e[2] - v[3] < P * 1.5: u = v; break
		if u == null:
			u = [e[0], e[1], e[2], e[2]]
			l.append(u); pres[[e[0], roundi(e[1] / 0.02)]] = u
		u[3] = e[2]
	var r := []
	for u in l:
		var a: float = u[2] - P * 0.5
		var b: float = u[3] + P * 0.5
		r.append(([u[1] - 0.04, a, u[1] + 0.04, b] if u[0] else [a, u[1] - 0.04, b, u[1] + 0.04]).map(func(v): return snappedf(v, 0.01)))
	var f := FileAccess.open("res://data/bouche.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"rects": r})); f.close()
	print("TRAVERSE bouchés : ", r.size(), " pans de mur")

func _libre(x: float, z: float) -> bool:
	var a := Vector2(x, z)
	return Grid.collide(a, R).distance_squared_to(a) < 0.0009

func _flot(dep: Array) -> PackedByteArray:
	var vu := PackedByteArray(); vu.resize(nx * nz); vu.fill(0)     # 1 = on y va, 2 = pris
	var pile := PackedInt32Array()
	for d in dep:
		var k := roundi((d.y - oz) / P) * nx + roundi((d.x - ox) / P)
		if k >= 0 and k < vu.size() and vu[k] == 0 and _libre(ox + (k % nx) * P, oz + (k / nx) * P): vu[k] = 1; pile.append(k)
	while not pile.is_empty():
		var k := pile[-1]; pile.remove_at(pile.size() - 1)
		var i := k % nx
		var j := k / nx
		for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
			var a: int = i + d[0]
			var b: int = j + d[1]
			if a < 1 or b < 1 or a >= nx - 1 or b >= nz - 1: continue
			var n := b * nx + a
			if vu[n]: continue
			if _libre(ox + a * P, oz + b * P): vu[n] = 1; pile.append(n)
			else: vu[n] = 2
	return vu

func _zones(vu: PackedByteArray) -> Dictionary:
	var o := {}
	for k in vu.size():
		if vu[k] != 1: continue
		var x := ox + (k % nx) * P
		var z := oz + (k / nx) * P
		var c := Grid.cell_at(x, z)
		var q: String = Grid.zone_of[c] if c >= 0 else "DEHORS"
		if q == "": q = "SANS ZONE"
		if not o.has(q): o[q] = [0, x, z]
		o[q][0] += 1
	return o

## Portes fermées : par où passe-t-on d'une zone à l'autre ? (premier passage vers chaque zone, avec les cases autour)
func _chemin(dep: Vector2) -> void:
	var de := {}
	var k0 := roundi((dep.y - oz) / P) * nx + roundi((dep.x - ox) / P)
	de[k0] = -1
	var file := [k0]
	var vues := {}
	var q := 0
	while q < file.size():
		var k: int = file[q]; q += 1
		var x := ox + (k % nx) * P
		var z := oz + (k / nx) * P
		var c := Grid.cell_at(x, z)
		var zo: String = Grid.zone_of[c]
		if not vues.has(zo):
			vues[zo] = true
			var l := []
			var m := k
			while m != -1 and l.size() < 40: l.append("%.2f,%.2f(%s %.1f%s)" % [ox + (m % nx) * P, oz + (m / nx) * P, Grid.zone_of[Grid.cell_at(ox + (m % nx) * P, oz + (m / nx) * P)], Grid.solid[Grid.cell_at(ox + (m % nx) * P, oz + (m / nx) * P)], " S" if Grid._sc[Grid.cell_at(ox + (m % nx) * P, oz + (m / nx) * P)] else ""]); m = de[m]
			print("CHEMIN vers ", zo, " : ", " < ".join(l))
		for d in [1, -1, nx, -nx]:
			var n: int = k + d
			if de.has(n) or not _libre(ox + (n % nx) * P, oz + (n / nx) * P): continue
			de[n] = k; file.append(n)
	# les cases pleines dont le centre est libre
	for c in Grid.solid.size():
		if Grid.solid[c] >= 90.0 and Grid._sc[c]:
			var fo := Grid._forme(c)
			if fo.size() > 4 and (fo[3] - fo[1] < 0.5 or fo[4] - fo[2] < 0.5): print("MINCI ", Grid.OX + c % Grid.NX, ",", Grid.OZ + c / Grid.NX, " ", Array(fo).map(func(v): return snappedf(v, 0.01)))

## Ce qu'on atteint seulement parce qu'un obstacle a été resserré (serres.json) : les fuites, une par endroit fermé.
func _fuites() -> void:
	for ouvert in [false, true]:
		if ouvert:
			for d in G.D.DOORS:
				if not d.get("sealed", false): Grid.open_door_cells(d)
		var dep := [Vector2(G.player.x, G.player.z)]
		if ouvert:
			for v in [Vector2(20, 60), Vector2(68, 75), Vector2(28, 8), Vector2(-18, 3), Vector2(-40, -50)]: dep.append(v)
		var avec := _flot(dep)
		var sc := Grid._sc.duplicate(); Grid._sc.fill(0)
		var sans := _flot(dep)
		Grid._sc = sc
		var gr := {}
		for k in avec.size():
			if avec[k] != 1 or sans[k] == 1: continue
			var x := ox + (k % nx) * P
			var z := oz + (k / nx) * P
			var c := Grid.cell_at(x, z)
			if Grid.solid[c] >= 0.3 or not _libre(x, z): continue
			var q := Vector2i(floori(x / 6.0), floori(z / 6.0))
			# un vrai passage gagné : la place était libre sans resserrer
			Grid._sc = PackedByteArray(); Grid._sc.resize(sc.size())
			var l := _libre(x, z)
			Grid._sc = sc
			if l:
				if not gr.has(q): gr[q] = [0, x, z, Grid.zone_of[c]]
				gr[q][0] += 1
		print("FUITES portes ouvertes ", ouvert, " : ", _zones(sans).keys(), " → ", gr.size(), " endroits ", gr.values())

## Un joueur qui fonce dans les murs : sprint, saccades de 50 ms (le pire du jeu), dans tous les sens, partout. Portes fermées
## puis ouvertes une à une : il ne doit jamais sortir de ce qu'on atteint à pied.
func _fonce() -> void:
	seed(7)
	var P0 = G.player
	var portes: Array = [null]
	for d in G.D.DOORS:
		if not d.get("sealed", false): portes.append(d)
	for d in portes:
		if d != null: Grid.open_door_cells(d); d.open = true
		var vu := _flot([Vector2(9.5, 11.5)])
		var ok := []
		for k in vu.size():
			if vu[k] == 1: ok.append(k)
		var zs := _zones(vu).keys()
		var bord := ok.filter(func(k): return vu[k + 1] == 2 or vu[k - 1] == 2 or vu[k + nx] == 2 or vu[k - nx] == 2)
		var rates := []
		for essai in 5000:
			var k: int = bord.pick_random()
			var p := Vector2(ox + (k % nx) * P, oz + (k / nx) * P)
			var a := randf() * TAU
			P0.x = p.x; P0.z = p.y; P0._sect = 0; P0._sect_p = p
			for im in 14:
				a += randf_range(-0.5, 0.5)
				var av := p
				p = Grid.glisse(p, p + Vector2(cos(a), sin(a)) * randf_range(0.2, 0.5), 0.36)
				P0.x = p.x; P0.z = p.y; P0._secteur(av); p = Vector2(P0.x, P0.z)
			var pres := false
			var i := roundi((p.x - ox) / P); var j := roundi((p.y - oz) / P)
			for dj in range(-2, 3):
				for di in range(-2, 3):
					if vu[(j + dj) * nx + i + di] == 1: pres = true
			if not pres: rates.append([snappedf(ox + (k % nx) * P, 0.01), snappedf(oz + (k / nx) * P, 0.01), snappedf(p.x, 0.01), snappedf(p.y, 0.01)])
		print("FONCE ", "portes fermées" if d == null else "+ " + d.id, " · zones ", zs, " · 5000 essais · sortis ", rates.size(), " ", rates.slice(0, 5), " · ramenés par le garde-fou ", P0.ramenes)
	print("FONCE secteurs ", Grid._joints.map(func(e): return [e[0].id, e[1], e[2]]))

func lancer() -> void:
	var M = G.main
	M.start_game("normal", false)
	for i in 20: M._process(1.0 / 30.0)
	ox = Grid.OX; oz = Grid.OZ; nx = Grid.NX * 4; nz = Grid.NZ * 4
	var t0 := Time.get_ticks_msec()
	var dep := [Vector2(G.player.x, G.player.z)]
	print("TRAVERSE départ, portes fermées : ", _zones(_flot(dep)), " · ", Time.get_ticks_msec() - t0, " ms")
	if "--fonce" in OS.get_cmdline_user_args(): _fonce(); get_tree().quit(); return
	if "--fuites" in OS.get_cmdline_user_args(): _fuites(); get_tree().quit(); return
	if "--chemin" in OS.get_cmdline_user_args(): _chemin(dep[0]); get_tree().quit(); return
	for d in G.D.DOORS:                                    # porte après porte, dans l'ordre
		if d.get("sealed", false): continue
		Grid.open_door_cells(d)
		var zs := _zones(_flot(dep)).keys(); print("TRAVERSE + ", d.id, " : ", zs)
	for s in G.D.SPAWNS: dep.append(Vector2(s.x, s.z))
	for k in G.batiments.inn: pass
	var vu := _flot(dep)
	print("TRAVERSE tout ouvert : ", _zones(vu), " · ", Time.get_ticks_msec() - t0, " ms")
	for d in get_tree().root.find_children("Dessous", "Node3D", true, false): d.visible = true
	G.act2.visible = true; G.act2.quartiers.visible = true
	for k in G.batiments.inn:
		if G.batiments.inn[k] is Node3D: G.batiments.inn[k].visible = true
	_ranger(M)
	print("TRAVERSE maillages %d · %d ms" % [_tm.size(), Time.get_ticks_msec() - t0])
	var out := {}                                          # carreau de 1 m → [pas, noms]
	var aretes := []
	var part := 0; var parts := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--part="): part = int(a.substr(7)); parts = 4
	for j in range(1, nz - 1):
		if (j * parts / nz) != part: continue
		for i in range(1, nx - 1):
			var k := j * nx + i
			if vu[k] != 1: continue
			var x := ox + i * P
			var z := oz + j * P
			var tuile: Array = par.get(Vector2i(floori(x / T), floori(z / T)), [])
			if tuile.is_empty(): continue
			var y := Rues.floor_y(x, z)
			for d in [Vector2(P, 0), Vector2(0, P)]:
				if vu[k + (1 if d.x > 0 else nx)] != 1: continue
				var n := 0
				for h in [1.0, 0.55, 1.45]:
					if _touche(Vector3(x, y + h, z), Vector3(x + d.x, y + h, z + d.y), tuile) <= 1.0: n += 1
					elif h == 1.0: break
				if n < 3: continue
				var q := Vector2i(floori(x), floori(z))
				var a0 := Vector3(x, y + 1.0, z)
				var b0 := Vector3(x + d.x, y + 1.0, z + d.y)
				var noms := {}
				for e in tuile:
					if (e[2] as AABB).intersects_segment(a0, b0) and not (e[0] as TriangleMesh).intersect_segment(e[1] * a0, e[1] * b0).is_empty(): noms[_noms.get(e[3], "?")] = e
				if not _a_boucher(q, noms): continue
				var tt := _touche(a0, b0, noms.values())
				aretes.append([d.x > 0, snappedf((x if d.x > 0 else z) + P * tt, 0.02), z if d.x > 0 else x])
				if not out.has(q): out[q] = [0, {}]
				out[q][0] += 1
				var a := Vector3(x, y + 1.0, z)
				var b := Vector3(x + d.x, y + 1.0, z + d.y)
				for e in tuile:
					if (e[2] as AABB).intersects_segment(a, b) and not (e[0] as TriangleMesh).intersect_segment(e[1] * a, e[1] * b).is_empty(): out[q][1][_noms.get(e[3], "?")] = true
	var f := FileAccess.open("user://traverse%d.txt" % part, FileAccess.WRITE)
	for q in out:
		f.store_line("%d\t%d\t%s\t%d\t%s" % [q.x, q.y, Grid.zone_of[maxi(0, Grid.cell_at(q.x + 0.5, q.y + 0.5))], out[q][0], " | ".join(out[q][1].keys())])
	f.close()
	if "--ecrire" in OS.get_cmdline_user_args(): _ecrire(aretes)
	print("TRAVERSE FIN %d carreaux · %d ms · %s" % [out.size(), Time.get_ticks_msec() - t0, ProjectSettings.globalize_path("user://traverse%d.txt" % part)])
	get_tree().quit()
