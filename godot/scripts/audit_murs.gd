class_name AuditMurs
extends RefCounted
## E3 : les murs invisibles. La collision du jeu est la grille de 1 m (Grid.solid ≥ 0,3 bloque la case entière).
## On projette vue de dessus tout ce qui est visible entre 0,25 m et 1,9 m au-dessus du sol, en sous-cases de
## 25 cm, et on compare : une case bloquée sans rien de visible est un mur invisible ; une case bloquée où l'objet
## ne couvre qu'un coin (poteau, borne, panneau) arrête le joueur trop loin de lui.
## `godot --path . -- --murs=/chemin/image.png` (avec le rendu : il faut la scène entière).

const SUB := 4                          # sous-cases par mètre
const LO := 0.25
const HI := 1.9

static var cov := PackedByteArray()     # sous-cases couvertes (NX*SUB × NZ*SUB)
static var W := 0
static var H := 0
static var empty := 0

static func _mark(x0: float, z0: float, x1: float, z1: float) -> void:
	# une face posée pile sur la limite de deux sous-cases compte pour les deux
	var a0 := int(floor((x0 - Grid.OX) * SUB + 1e-3)); var a1 := int(floor((x1 - Grid.OX) * SUB - 1e-3))
	var b0 := int(floor((z0 - Grid.OZ) * SUB + 1e-3)); var b1 := int(floor((z1 - Grid.OZ) * SUB - 1e-3))
	var i0 := maxi(0, mini(a0, a1)); var i1 := mini(W - 1, maxi(a0, a1))
	var j0 := maxi(0, mini(b0, b1)); var j1 := mini(H - 1, maxi(b0, b1))
	for j in range(j0, j1 + 1):
		var row := j * W
		for i in range(i0, i1 + 1):
			cov[row + i] = 1

static func _mesh(mesh: Mesh, xf: Transform3D) -> void:
	if mesh == null: return
	var g: AABB = xf * mesh.get_aabb()
	var fy := Rues.floor_y(g.get_center().x, g.get_center().z)
	if g.end.y < fy + LO or g.position.y > fy + HI: return
	if g.size.x < 1.6 and g.size.z < 1.6:
		# petit objet : sa boîte suffit (resserrée au milieu de la hauteur utile)
		_mark(g.position.x, g.position.z, g.end.x, g.end.z)
		return
	var f := mesh.get_faces()
	if f.is_empty():                      # sans les sommets en mémoire (rendu sans carte) : la boîte
		_mark(g.position.x, g.position.z, g.end.x, g.end.z)
		empty += 1
		return
	for k in range(0, f.size(), 3):
		var a: Vector3 = xf * f[k]
		var b: Vector3 = xf * f[k + 1]
		var c: Vector3 = xf * f[k + 2]
		var ylo := minf(a.y, minf(b.y, c.y))
		var yhi := maxf(a.y, maxf(b.y, c.y))
		if yhi < fy + LO or ylo > fy + HI: continue
		_mark(minf(a.x, minf(b.x, c.x)), minf(a.z, minf(b.z, c.z)), maxf(a.x, maxf(b.x, c.x)), maxf(a.z, maxf(b.z, c.z)))

static func _walk(n: Node) -> void:
	if n is Node3D and not n.visible: return
	if n.name == "OmbresContact": return
	if n is MeshInstance3D:
		_mesh(n.mesh, n.global_transform)
	elif n is MultiMeshInstance3D and n.multimesh != null:
		var mm: MultiMesh = n.multimesh
		var cnt := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
		if mm.transform_format == MultiMesh.TRANSFORM_3D:
			for i in cnt:
				_mesh(mm.mesh, n.global_transform * mm.get_instance_transform(i))
	for ch in n.get_children():
		_walk(ch)

static func _hidden(n: Node, want: Dictionary, hid: bool) -> void:
	var h: bool = hid or (n is Node3D and not n.visible)
	if n is GeometryInstance3D and (n is MeshInstance3D or n is MultiMeshInstance3D):
		var g: AABB = n.global_transform * n.get_aabb()
		if g.size.x < 40.0 and g.size.z < 40.0:
			for j in range(int(floor(g.position.z)), int(floor(g.end.z)) + 1):
				for i in range(int(floor(g.position.x)), int(floor(g.end.x)) + 1):
					var c := Grid.cell_at(i + 0.5, j + 0.5)
					if want.has(c):
						var tag := ("CACHÉ " if h else "") + str(n.get_path()).replace("/root/Main/", "")
						if not want[c].has("near"): want[c]["near"] = []
						if want[c].near.size() < 4 and not want[c].near.has(tag): want[c].near.append(tag)
	for ch in n.get_children():
		_hidden(ch, want, h)

## Renvoie {cells: [{c, x, z, kind, frac}], ...} ; kind = "invisible" (rien) ou "mince" (moins d'un quart couvert).
static func run(root: Node, png := "") -> Dictionary:
	W = Grid.NX * SUB; H = Grid.NZ * SUB
	cov = PackedByteArray(); cov.resize(W * H)
	var t0 := Time.get_ticks_msec()
	# le souterrain est caché tant qu'on est en surface : on le montre le temps de l'audit
	var shown := []
	for d in root.find_children("Dessous", "Node3D", true, false):
		if not d.visible: d.visible = true; shown.append(d)
	_walk(root)
	var out := []
	var n_inv := 0
	var n_thin := 0
	var n_block := 0
	for j in Grid.NZ:
		for i in Grid.NX:
			var c := j * Grid.NX + i
			if Grid.solid[c] < 0.3 or Grid.zone_of[c] == "" or Grid.door_of[c] != null: continue
			# seulement ce qui touche un endroit où l'on marche (le cœur des murs ne compte pas)
			var edge := false
			for e in Grid.N8:
				var nb := Grid.idx(i + e[0], j + e[1])
				if nb >= 0 and Grid.solid[nb] < 0.3 and Grid.zone_of[nb] != "": edge = true
			if not edge: continue
			n_block += 1
			var k := 0
			for sj in SUB:
				for si in SUB:
					k += cov[(j * SUB + sj) * W + i * SUB + si]
			var frac := float(k) / (SUB * SUB)
			if k == 0:
				n_inv += 1
				out.append({"c": c, "x": Grid.OX + i + 0.5, "z": Grid.OZ + j + 0.5, "kind": "invisible", "zone": Grid.zone_of[c], "h": Grid.solid[c]})
			elif frac <= 0.25:
				n_thin += 1
				out.append({"c": c, "x": Grid.OX + i + 0.5, "z": Grid.OZ + j + 0.5, "kind": "mince", "frac": frac, "zone": Grid.zone_of[c], "h": Grid.solid[c]})
	# ce qui se trouve là mais n'est pas visible (caché selon la qualité, désactivé…) : nom et chemin
	var want := {}
	for e in out:
		if e.kind == "invisible": want[e.c] = e
	_hidden(root, want, false)
	for d in shown: d.visible = false
	if png != "":
		var im := Image.create(Grid.NX * 2, Grid.NZ * 2, false, Image.FORMAT_RGB8)
		for j in Grid.NZ:
			for i in Grid.NX:
				var c := j * Grid.NX + i
				var col := Color(0, 0, 0)
				if Grid.zone_of[c] != "":
					col = Color(0.75, 0.75, 0.75) if Grid.solid[c] < 0.3 else Color(0.3, 0.3, 0.32)
				im.fill_rect(Rect2i(i * 2, j * 2, 2, 2), col)
		for e in out:
			var i: int = e.c % Grid.NX
			var j: int = e.c / Grid.NX
			im.fill_rect(Rect2i(i * 2, j * 2, 2, 2), Color(1, 0.1, 0.1) if e.kind == "invisible" else Color(1, 0.75, 0.1))
		im.save_png(png)
		var fj := FileAccess.open(png.get_basename() + ".json", FileAccess.WRITE)
		fj.store_string(JSON.stringify({"ox": Grid.OX, "oz": Grid.OZ, "nx": Grid.NX, "cells": out}))
	print("MURS cases bloquées au bord du praticable %d · invisibles %d · minces %d · %d ms · maillages sans sommets %d" % [n_block, n_inv, n_thin, Time.get_ticks_msec() - t0, empty])
	return {"cells": out, "block": n_block, "inv": n_inv, "thin": n_thin}
