extends RefCounted
## Migration Unreal, lot U7 : les objets de jeu de la carte, pour les acteurs d'Unreal (portes, points de fouille, corps,
## armes des caches, documents). La carte (tools/export_ue5.gd) ne les met plus dans le décor fixe : ils bougent,
## s'ouvrent ou disparaissent. Tout en coordonnées Godot (mètres, Y en haut) ; Unreal convertit (ZCoord.h).
##     godot --headless --path godot -- --jeu-ue5=../unreal/ZMBLAND/Content/Data/jeu.json
## Sans « = » : seulement le relevé.

const ACCES := preload("res://scripts/acces.gd")
const CACHES := preload("res://scripts/caches.gd")
const FOUILLE := preload("res://scripts/fouille.gd")

static func _r(v: float) -> float:
	return snappedf(v, 0.001)

## Les nœuds que l'export de la carte doit laisser de côté (ils deviennent des acteurs) : export_ue5.gd l'appelle.
static func dyn_nodes() -> Dictionary:
	var out := {}
	for d in G.D.DOORS:
		if d.has("mesh"): out[d.mesh.g] = "porte"
		if d.get("patch") != null: out[d.patch] = "porte"
	if G.fouille:
		for sp in G.fouille.spots:
			if sp.node != null and FOUILLE.KINDS[sp.kind][2] not in ["", "decor"]: out[sp.node] = "corps"
	if G.recit:
		for b in G.recit.bodies: out[b] = "corps"
	if G.caches:
		for e in G.caches.guns: out[e.node] = "arme"
		for k in G.caches.locks: out[G.caches.locks[k]] = "cadenas"
	if G.docs:
		for d in G.docs.docs:
			if d.node != null: out[d.node] = "document"
	return out

static func run(path: String) -> void:
	var doors := []
	for d in G.D.DOORS:
		if not d.has("mesh"): continue
		var e := {"id": d.id, "label": d.label, "x": _r(d.mesh.center.x), "z": _r(d.mesh.center.y), "y": _r(Rues.floor_y(d.mesh.center.x, d.mesh.center.y)),
			"largeur": _r(d.mesh.width), "h": _r(d.h), "le_long_de_x": d.mesh.along_x, "zones": d.get("zones", []),
			"ouverture": float(d.get("t_open", 1.6))}
		for k in ["locked", "portal", "sealed", "secret", "needs_power"]:
			if d.get(k, false): e[k] = true
		var a = ACCES.DOORS.get(d.id)
		if a != null:
			e["acces"] = a.how
			if a.has("item"): e["objet"] = a.item
			if a.has("code"): e["code"] = a.code
		if d.get("secret", false):
			var room = null
			for rr in G.D.ROOMS:
				if rr.zone == d.zones[0]: room = rr; break
			var wm: Array = G.level.wall_mats_of(room)
			e["pan"] = {"r": d.r, "haut": _r(Grid.ceil[Grid.cell_at(d.mesh.center.x, d.mesh.center.y)]),
				"bas": "coque_" + String(wm[0]), "mur": "coque_" + String(wm[1])}
		doors.append(e)
	var spots := []
	for sp in G.fouille.spots:
		var kd: Array = FOUILLE.KINDS[sp.kind]
		var e := {"id": sp.id, "sorte": sp.kind, "nom": kd[0], "duree": kd[1], "x": _r(sp.p.x), "h": _r(sp.p.y), "z": _r(sp.p.z),
			"y": _r(Rues.floor_y(sp.p.x, sp.p.z)), "avant_x": _r(sp.front.x), "avant_z": _r(sp.front.y), "yaw": _r(sp.yaw)}
		if kd[2] not in ["", "decor"]: e["corps"] = kd[2]
		var it: String = ACCES.SPOT_ITEMS.get(sp.id, "")
		if it != "": e["objet"] = it
		if CACHES.CRATES.has(sp.id): e["cadenas"] = bool(CACHES.CRATES[sp.id][1])
		for doc in G.docs.docs:
			if String(doc.get("fouille", "")) == sp.id: e["document"] = doc.id
		spots.append(e)
	var corpses := []
	for b in G.recit.bodies:
		var n := b as Node3D
		var t: Vector3 = n.get_meta("tgt", n.position)
		var id := ""
		for c in n.get_children():
			if c.scene_file_path != "": id = c.scene_file_path.get_file().get_basename()
		corpses.append({"type": id, "x": _r(t.x), "z": _r(t.z), "y": _r(n.position.y), "yaw": _r(n.rotation.y)})
	var guns := []
	for e in G.caches.guns:
		guns.append({"cle": e.key, "arme": e.id, "x": _r(e.p.x), "y": _r(e.p.y), "z": _r(e.p.z), "yaw": _r(e.yaw),
			"visible": e.shown, "corps": CACHES.BODIES.has(e.key)})
	var docs := []
	for d in G.docs.docs:
		if d.node == null: continue
		var n := d.node as Node3D
		docs.append({"id": d.id, "sorte": d.kind, "x": _r(n.global_position.x), "y": _r(n.global_position.y), "z": _r(n.global_position.z),
			"yaw": _r(n.rotation.y), "mur": String(d.at[3]) == "mur", "taille": [_r(G.docs._paper_size(d.kind).x), _r(G.docs._paper_size(d.kind).y)]})
	var out := {"version": 1, "portes": doors, "fouille": spots, "corps": corpses, "armes": guns, "documents": docs,
		"objets_acces": ACCES.ITEMS, "codes_documents": ACCES.CODE_DOCS, "fouille_tables": FOUILLE.LOOT,
		"armes_corps": CACHES.BODIES, "caisses": CACHES.CRATES}
	print("JEU UE5 : %d portes · %d points de fouille · %d corps posés · %d armes · %d documents" % [doors.size(), spots.size(), corpses.size(), guns.size(), docs.size()])
	if path == "": return
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(out, " ", false))
	f.close()
	print("JEU UE5 écrit : ", path)
