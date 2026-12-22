extends Node
## Les murs invisibles : `-- --serres`. Chaque obstacle de la grille (cases pleines, rectangles, poteaux) est comparé à ce
## qu'on voit vraiment (les triangles entre 25 cm et 1,55 m du sol). Écrit data/serres.json : pour chaque case pleine à
## portée du joueur, le rectangle réellement occupé (Grid s'en sert à la place de la case d'un mètre), et la liste des
## obstacles où il n'y a rien à voir (serres.txt, à corriger à la main).
const HAUT := [0.3, 0.62, 0.95, 1.3, 1.55]
const T := 4.0
var par := {}                          # carreau de 4 m → [[TriangleMesh, inverse, boîte], …]
var _tm := {}
var n_seg := 0
var _id := 0
var _noms := {}                       # numéro → d'où vient ce maillage

func lancer() -> void:
	var M = G.main
	M.start_game("normal", false)
	for i in 20: M._process(1.0 / 30.0)
	var t0 := Time.get_ticks_msec()
	for d in get_tree().root.find_children("Dessous", "Node3D", true, false): d.visible = true      # cachés tant qu'on est ailleurs
	G.act2.visible = true; G.act2.quartiers.visible = true
	for k in G.batiments.inn:
		if G.batiments.inn[k] is Node3D: G.batiments.inn[k].visible = true
	_ranger(M)
	print("SERRES maillages %d · carreaux %d · %d ms" % [_tm.size(), par.size(), Time.get_ticks_msec() - t0])
	var out := {}
	var vides := []
	var serres := 0
	var proche := _proches()
	for c in proche:
		var x: float = Grid.OX + c % Grid.NX
		var z: float = Grid.OZ + c / Grid.NX
		var r = _occupe(x, z, x + 1.0, z + 1.0, 0.1)
		if r == null and _occupe(x, z, x + 1.0, z + 1.0, 0.1, 0.06) != null: continue      # le mur est dessiné sur le bord
		if r == null:
			var ferme := 0                           # entouré de parois : l'intérieur d'une remorque, d'une trémie
			for d in [Vector2(1.6, 0), Vector2(-1.6, 0), Vector2(0, 1.6), Vector2(0, -1.6)]:
				if _occupe(minf(x + 0.5, x + 0.5 + d.x) - 0.05, minf(z + 0.5, z + 0.5 + d.y) - 0.05, maxf(x + 0.5, x + 0.5 + d.x) + 0.05, maxf(z + 0.5, z + 0.5 + d.y) + 0.05, 0.1) != null: ferme += 1
			vides.append([x, z, snappedf(Grid.solid[c], 0.01), Grid.zone_of[c], ferme])
			if Grid.zone_of[c] == "ville" and Grid.solid[c] < 50.0 and ferme < 3: out["%d,%d" % [x, z]] = [snappedf(Grid.solid[c], 0.01)]
			continue
		# vers un voisin plein, on va jusqu'au bord : pas d'alcôve, pas de mur mince qu'on traverserait
		if _plein(c, -1, 0): r[0] = x
		if _plein(c, 1, 0): r[2] = x + 1.0
		if _plein(c, 0, -1): r[1] = z
		if _plein(c, 0, 1): r[3] = z + 1.0
		if r[2] - r[0] < 0.94 or r[3] - r[1] < 0.94:
			serres += 1
			out["%d,%d" % [x, z]] = [snappedf(Grid.solid[c], 0.01), snappedf(r[0] - x, 0.01), snappedf(r[1] - z, 0.01), snappedf(r[2] - x, 0.01), snappedf(r[3] - z, 0.01)]
	print("SERRES ouvertes ", vides.filter(func(v): return out.has("%d,%d" % [v[0], v[1]])))
	print("SERRES cases pleines %d · resserrées %d · sans rien de visible %d · %d ms" % [proche.size(), serres, vides.size(), Time.get_ticks_msec() - t0])
	var faits := {}
	var rv := []
	var rs := []
	var rects := {}
	for c in Grid.minces:
		for e in Grid.minces[c]:
			var k := "%.3f,%.3f,%.3f,%.3f" % [e[0], e[1], e[2], e[3]]
			if faits.has(k) or e.size() > 6: continue
			faits[k] = true
			var L := maxf(e[2] - e[0], e[3] - e[1])
			var cloison: bool = minf(e[2] - e[0], e[3] - e[1]) < 0.3 and Bowling.dans((e[0] + e[2]) * 0.5, (e[1] + e[3]) * 0.5, 0.5)      # bâties au centimètre, à cheval sur deux étages
			if L <= 6.0 and not cloison:                                    # un meuble, une voiture : à sa vraie taille
				var long: bool = e[2] - e[0] > e[3] - e[1]      # par tranches de 60 cm : une voiture de biais n'est pas un rectangle
				var nt := maxi(1, roundi(L / 0.6)) if minf(e[2] - e[0], e[3] - e[1]) > 0.9 else 1
				var bandes := []
				var gagne := 0.0
				for i in nt:
					var q := [e[0], e[1], e[2], e[3]]
					if long: q[0] = e[0] + (e[2] - e[0]) * i / nt; q[2] = e[0] + (e[2] - e[0]) * (i + 1) / nt
					else: q[1] = e[1] + (e[3] - e[1]) * i / nt; q[3] = e[1] + (e[3] - e[1]) * (i + 1) / nt
					var w = _occupe(q[0], q[1], q[2], q[3], 0.1, 0.0, e[4])
					if w == null: gagne = 1.0; continue
					if nt > 1:                                 # les tranches se touchent
						if long: w[0] = q[0]; w[2] = q[2]
						else: w[1] = q[1]; w[3] = q[3]
					gagne = maxf(gagne, maxf(maxf(w[0] - q[0], q[2] - w[2]), maxf(w[1] - q[1], q[3] - w[3])))
					bandes.append(w.map(func(v): return snappedf(v, 0.01)))
				# un plein bâti exprès (derrière l'escalier du bowling) : on n'en voit que la face, il reste entier
				var plein: bool = Bowling.dans(e[0], e[1], 0.5) and bandes.any(func(w): return minf(w[2] - w[0], w[3] - w[1]) < 0.15)
				if gagne > 0.12 and not bandes.is_empty() and not plein: rects[k] = bandes
			var n := maxi(1, ceili(L / 2.0))              # par morceaux de 2 m
			for i in n:
				var q := [e[0], e[1], e[2], e[3]]
				if e[2] - e[0] > e[3] - e[1]: q[0] = e[0] + (e[2] - e[0]) * i / n; q[2] = e[0] + (e[2] - e[0]) * (i + 1) / n
				else: q[1] = e[1] + (e[3] - e[1]) * i / n; q[3] = e[1] + (e[3] - e[1]) * (i + 1) / n
				var r = _occupe(q[0], q[1], q[2], q[3], 0.12, 0.12, e[4])
				if r == null: rv.append([q, e[4]])
				elif maxf(maxf(r[0] - q[0], q[2] - r[2]), maxf(r[1] - q[1], q[3] - r[3])) > 0.3: rs.append([q, r, e[4]])
	var vues := PackedStringArray()                      # de quoi photographier les cases vides : on se tient devant
	for v in vides:
		if v[3] in ["egouts", "metro"]: continue
		for d in Grid.N8:
			var cx: float = v[0] + 0.5 + d[0] * 2.0
			var cz: float = v[1] + 0.5 + d[1] * 2.0
			if Grid.walkable(Grid.cell_at(cx, cz)) and Grid.walkable(Grid.cell_at(cx - d[0], cz - d[1])):
				vues.append("v%d_%d:%.1f,%.1f,%.0f,-24" % [v[0], v[1], cx, cz, rad_to_deg(atan2(d[0], d[1]))]); break
	print("SERRES vues ", ";".join(vues))
	print("SERRES rectangles resserrés %d" % rects.size())
	print("SERRES rectangles %d · vides %d · trop larges %d · %d segments · %d ms" % [faits.size(), rv.size(), rs.size(), n_seg, Time.get_ticks_msec() - t0])
	var pv := []
	for c in Grid.post:
		var q: Vector3 = Grid.post[c]
		if _occupe(q.x - q.z - 0.15, q.y - q.z - 0.15, q.x + q.z + 0.15, q.y + q.z + 0.15, 0.06) == null: pv.append([snappedf(q.x, 0.01), snappedf(q.y, 0.01), snappedf(q.z, 0.01)])
	print("SERRES poteaux %d · vides %d" % [Grid.post.size(), pv.size()])
	var f := FileAccess.open("res://data/serres.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"cases": out, "rects": rects})); f.close()
	var g := FileAccess.open("user://serres.txt", FileAccess.WRITE)
	g.store_string(JSON.stringify({"cases_vides": vides, "rects_vides": rv, "rects_larges": rs, "poteaux_vides": pv})); g.close()
	print("SERRES FIN ", ProjectSettings.globalize_path("user://serres.txt"))
	get_tree().quit()

## Les cases pleines qui touchent un endroit où l'on marche.
func _proches() -> Array:
	var N := Grid.NX * Grid.NZ
	var vu := PackedByteArray(); vu.resize(N); vu.fill(0)
	var out := []
	var front := []
	for c in N:
		if Grid.walkable(c): front.append(c)
	for tour in 1:
		var suite := []
		for c in front:
			var i: int = c % Grid.NX
			var j: int = c / Grid.NX
			for d in Grid.N8:
				var n := Grid.idx(i + d[0], j + d[1])
				if n < 0 or vu[n] or Grid.solid[n] < 0.3 or Grid.post.has(n) or Grid.door_of[n] != null: continue
				vu[n] = 1; out.append(n); suite.append(n)
		front = suite
	return out

func _plein(c: int, di: int, dj: int) -> bool:
	var n := Grid.idx(c % Grid.NX + di, c / Grid.NX + dj)
	return n < 0 or Grid.solid[n] >= 0.3 and not Grid.post.has(n)

func _ranger(M) -> void:
	var saute := [G.player, G.weapons, G.camera]
	for gi in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		if not (gi is MeshInstance3D or gi is MultiMeshInstance3D): continue
		if M.cam and M.cam.is_ancestor_of(gi): continue
		var mesh: Mesh = gi.mesh if gi is MeshInstance3D else (gi.multimesh.mesh if gi.multimesh else null)
		if mesh == null: continue
		if gi is MeshInstance3D and gi.skin != null or not gi.is_visible_in_tree() or gi.name == "OmbresContact": continue
		var p: Node = gi
		var non := false
		while p:
			if p is Skeleton3D or p is Zombie or p is Humain or p is SubViewport or p is CanvasLayer: non = true; break
			p = p.get_parent()
		if non: continue
		var mat := (gi as GeometryInstance3D).material_override
		if mat == null and mesh.get_surface_count() > 0: mat = mesh.surface_get_material(0)
		if mat is ShaderMaterial and mat.shader and mat.shader.resource_path.get_file() in ["herbe.gdshader", "ciel.gdshader", "nuages.gdshader"]: continue
		var tr := []
		if gi is MeshInstance3D: tr.append(gi.global_transform)
		else:
			for i in gi.multimesh.instance_count: tr.append(gi.global_transform * gi.multimesh.get_instance_transform(i))
		for t in tr:
			var bb: AABB = t * mesh.get_aabb()
			var c := bb.get_center()                     # la colline et les étages du bowling : on regarde aussi en hauteur
			var haut := 9.2 if bb.position.x < Relief.XE and bb.position.z < 16.5 or Bowling.dans(c.x, c.z, 1.0) else 1.55
			if bb.end.y < 0.3 or bb.position.y > haut: continue
			if not _tm.has(mesh): _tm[mesh] = mesh.generate_triangle_mesh()
			if _tm[mesh] == null: continue
			_id += 1; _noms[_id] = String(gi.get_parent().name) + "/" + String(gi.name) + " " + mesh.resource_path.get_file()
			var e := [_tm[mesh], (t as Transform3D).affine_inverse(), bb, _id]
			for j in range(floori(bb.position.z / T), floori(bb.end.z / T) + 1):
				for i in range(floori(bb.position.x / T), floori(bb.end.x / T) + 1):
					var k := Vector2i(i, j)
					if not par.has(k): par[k] = []
					par[k].append(e)

func _touche(a: Vector3, b: Vector3, l: Array) -> float:
	n_seg += 1
	var best := 2.0
	var L := a.distance_to(b)
	for e in l:
		if not (e[2] as AABB).intersects_segment(a, b): continue
		var inv: Transform3D = e[1]
		var h: Dictionary = (e[0] as TriangleMesh).intersect_segment(inv * a, inv * b)
		if h.is_empty(): continue
		best = minf(best, a.distance_to(inv.affine_inverse() * (h.position as Vector3)) / L)
	return best

## Le rectangle occupé par ce qu'on voit dans (x0, z0) – (x1, z1) ; null : rien.
func _occupe(x0: float, z0: float, x1: float, z1: float, pas: float, marge := 0.0, haut := 9.0) -> Variant:
	var l := []
	var deja := {}
	var y0: float = Rues.floor_y((x0 + x1) * 0.5, (z0 + z1) * 0.5)
	var zone := AABB(Vector3(x0 - marge, y0 + 0.2, z0 - marge), Vector3(x1 - x0 + 2 * marge, 1.45, z1 - z0 + 2 * marge))
	for j in range(floori((z0 - marge) / T), floori((z1 + marge) / T) + 1):
		for i in range(floori((x0 - marge) / T), floori((x1 + marge) / T) + 1):
			for e in par.get(Vector2i(i, j), []):
				if (e[2] as AABB).intersects(zone) and not deja.has(e[3]): deja[e[3]] = true; l.append(e)
	if l.is_empty(): return null
	x0 -= marge; z0 -= marge; x1 += marge; z1 += marge
	var r := [1e9, 1e9, -1e9, -1e9]
	var nz := maxi(2, ceili((z1 - z0) / pas))
	var nx := maxi(2, ceili((x1 - x0) / pas))
	for h in HAUT:
		if h > haut + 0.15: break
		var y: float = y0 + h
		for k in nz:
			var z: float = z0 + (z1 - z0) * (k + 0.5) / nz
			var t := _touche(Vector3(x0, y, z), Vector3(x1, y, z), l)
			if t > 1.0: continue
			var u := _touche(Vector3(x1, y, z), Vector3(x0, y, z), l)
			r[0] = minf(r[0], x0 + (x1 - x0) * t); r[2] = maxf(r[2], x1 - (x1 - x0) * minf(u, 1.0))
			r[1] = minf(r[1], z - (z1 - z0) * 0.5 / nz); r[3] = maxf(r[3], z + (z1 - z0) * 0.5 / nz)
		for k in nx:
			var x: float = x0 + (x1 - x0) * (k + 0.5) / nx
			var t := _touche(Vector3(x, y, z0), Vector3(x, y, z1), l)
			if t > 1.0: continue
			var u := _touche(Vector3(x, y, z1), Vector3(x, y, z0), l)
			r[1] = minf(r[1], z0 + (z1 - z0) * t); r[3] = maxf(r[3], z1 - (z1 - z0) * minf(u, 1.0))
			r[0] = minf(r[0], x - (x1 - x0) * 0.5 / nx); r[2] = maxf(r[2], x + (x1 - x0) * 0.5 / nx)
	for k in nz:                                   # et d'en haut : étagères, plateaux
		for i in nx:
			var q := Vector3(x0 + (x1 - x0) * (i + 0.5) / nx, y0 + 1.6, z0 + (z1 - z0) * (k + 0.5) / nz)
			if q.x > r[0] and q.x < r[2] and q.z > r[1] and q.z < r[3]: continue
			if _touche(q, Vector3(q.x, y0 + 0.27, q.z), l) > 1.0: continue
			r[0] = minf(r[0], q.x - (x1 - x0) * 0.5 / nx); r[2] = maxf(r[2], q.x + (x1 - x0) * 0.5 / nx)
			r[1] = minf(r[1], q.z - (z1 - z0) * 0.5 / nz); r[3] = maxf(r[3], q.z + (z1 - z0) * 0.5 / nz)
	if r[0] > r[2]: return null
	return r
