extends Node3D
## Refonte H4 (19 décembre 2026) : un sac de 6 × 4 cases (G.sac). Chaque chose prend sa place (une trousse 2 × 1,
## une bouteille 1 × 2…) : quand rien ne rentre plus, on ne ramasse plus (« SAC PLEIN ») et il faut choisir quoi jeter.
## Le sac ne range pas lui-même : les trousses restent P.meds, les objets à lancer P.jets, les biens G.troc.biens ;
## il dit seulement s'il y a la place (room) et comment tout tient dans la grille (layout, écran « sac » de hud.gd).
## Les badges et les outils sont à la ceinture (acces.gd), hors du sac : on ne les perd jamais.
## Jeter pose l'objet par terre (on peut le reprendre) ; sauvegardé (state / restore).
## Armes : 2 armes longues et 1 arme de poing (weapons.take_gun, caches.take).
## H5 : les cartouches, par calibre (P.ammo), en boîtes d'une case (« mun_<calibre> », weapons.gd CAL : combien par boîte).

const W := 6
const H := 4
## objet → [largeur, hauteur, nom, couleur de la case]
const ITEMS := {
	"trousse": [2, 1, "Trousse de soin", Color("#3f7a4a")], "bouteille": [1, 2, "Bouteille vide", Color("#4d6f74")],
	"brique": [1, 1, "Brique", Color("#8a4a36")], "conserve": [1, 1, "Conserve", Color("#7a6a46")],
	"cigarettes": [1, 1, "Cigarettes", Color("#6e6656")], "alcool": [1, 2, "Alcool", Color("#6f5a3a")],
	"cafe": [1, 1, "Café", Color("#5a4232")], "antibio": [1, 1, "Antibiotiques", Color("#5e6f86")],
	"entretien": [1, 1, "Kit d'entretien", Color("#5c5f52")],
}

## [largeur, hauteur, nom, couleur] d'un objet (les boîtes de cartouches sont faites à la demande).
func info(id: String) -> Array:
	if ITEMS.has(id): return ITEMS[id]
	if id.begins_with("mun_"):
		return [1, 1, "Munitions " + G.weapons.cal_name(id.substr(4)), Color("#6b5a2e")]
	return [1, 1, id, Color("#555555")]
const NEAR := 1.3

var poses: Array = []                  # objets jetés : {id, p (Vector3), node}

## Ce qu'il y a dans le sac, une entrée par objet.
func contents() -> Array:
	var P = G.player
	var out: Array = []
	for i in P.meds: out.append("trousse")
	for j in P.jets: out.append(String(j))
	if G.troc:
		for b in G.troc.biens:
			for i in int(G.troc.biens[b]): out.append(String(b))
	for c in P.ammo:
		for i in ceili(float(int(P.ammo[c])) / float(G.weapons.box(c))): out.append("mun_" + String(c))
	return out

## Cartouches de ce calibre qu'on peut encore ranger (la boîte entamée, puis des boîtes neuves tant qu'elles tiennent).
func ammo_room(c: String) -> int:
	var b: int = G.weapons.box(c)
	var have: int = G.weapons.loose(c)
	var free: int = ceili(float(have) / float(b)) * b - have
	var l := contents()
	var k := 0
	while k < W * H:
		l.append("mun_" + c)
		if pack(l) == null: break
		k += 1
	return free + k * b

## Range une liste dans la grille (les plus hauts d'abord, première place libre) : [[id, x, y, w, h], …] ou null.
func pack(list: Array) -> Variant:
	var l := list.duplicate()
	l.sort_custom(func(a, b): return info(a)[1] * 10 + info(a)[0] > info(b)[1] * 10 + info(b)[0])
	var used := PackedByteArray(); used.resize(W * H)
	var out: Array = []
	for id in l:
		var w: int = info(id)[0]; var h: int = info(id)[1]
		var ok := false
		for y in H - h + 1:
			for x in W - w + 1:
				var free := true
				for yy in h:
					for xx in w:
						if used[(y + yy) * W + x + xx] != 0: free = false
				if free:
					for yy in h:
						for xx in w: used[(y + yy) * W + x + xx] = 1
					out.append([id, x, y, w, h]); ok = true
					break
			if ok: break
		if not ok: return null
	return out

func room(id: String) -> bool:
	return pack(contents() + [id]) != null

func layout() -> Array:
	var p = pack(contents())
	return p if p != null else []

func cells_used() -> int:
	var n := 0
	for id in contents(): n += info(id)[0] * info(id)[1]
	return n

## Sortir un objet du sac (sans le poser) : combien on en a sorti (0 : on ne l'avait pas ; cartouches : une boîte).
func take_out(id: String) -> int:
	var P = G.player
	if id.begins_with("mun_"):
		var c := id.substr(4)
		var have: int = G.weapons.loose(c)
		if have <= 0: return 0
		var b: int = G.weapons.box(c)
		var n: int = have % b if have % b > 0 else b      # la boîte entamée d'abord
		P.ammo[c] = have - n
		if int(P.ammo[c]) <= 0: P.ammo.erase(c)
		return n
	match id:
		"trousse":
			if P.meds <= 0: return 0
			P.meds -= 1
		"bouteille", "brique":
			if not id in P.jets: return 0
			P.jets.erase(id)
		_:
			if G.troc.count(id) <= 0: return 0
			G.troc.biens[id] = G.troc.count(id) - 1
	return 1

func put_in(id: String, n := 1) -> void:
	var P = G.player
	if id.begins_with("mun_"):
		P.ammo[id.substr(4)] = G.weapons.loose(id.substr(4)) + n
		return
	match id:
		"trousse": P.meds += 1
		"bouteille", "brique": P.jets.append(id)
		_: G.troc.biens[id] = G.troc.count(id) + 1

## Jeter : l'objet est posé par terre devant soi.
func drop(id: String) -> void:
	var n := take_out(id)
	if n <= 0: return
	var P = G.player
	var f := Vector2(-sin(P.yaw), -cos(P.yaw))
	var at := Vector2(P.x, P.z) + f * 0.6
	if not Grid.walkable(Grid.cell_at(at.x, at.y)): at = Vector2(P.x, P.z)
	_pose(id, Vector3(at.x, Rues.floor_y(at.x, at.y), at.y), n)
	Sfx.play("pickup", -10.0, 0.8)

func _pose(id: String, p: Vector3, n := 1) -> void:
	var it: Array = info(id)
	var m := MeshInstance3D.new()
	var s := Vector3(0.11 * it[0], 0.08, 0.11 * it[1])
	m.mesh = Bloc.box(s, 0.01)
	m.material_override = Mat.detail(it[3], 0.0, 0.7, 20.0)
	m.position = p + Vector3(0, s.y / 2, 0)
	m.rotation.y = randf() * TAU
	add_child(m)
	poses.append({"id": id, "p": p, "node": m, "n": n})

func interact() -> Variant:
	var P = G.player
	var me := Vector2(P.x, P.z)
	var best = null
	var bd := NEAR
	for e in poses:
		var d: float = me.distance_to(Vector2(e.p.x, e.p.z))
		if d < bd: bd = d; best = e
	if best == null: return null
	var k: String = G.shop.key()
	var nm: String = info(best.id)[2]
	if String(best.id).begins_with("mun_"): nm += " (%d)" % int(best.n)
	if not _fits(best):
		return {"text": func(): return G.shop.NO + "Sac plein[/color] · " + nm, "use": func(): Sfx.play("deny", -6.0)}
	return {"text": func(): return k + "  Ramasser · " + nm, "use": _pick.bind(best)}

func _fits(e: Dictionary) -> bool:
	if String(e.id).begins_with("mun_"): return ammo_room(String(e.id).substr(4)) > 0
	return room(e.id)

func _pick(e: Dictionary) -> void:
	if not _fits(e): return
	if String(e.id).begins_with("mun_"):
		var k: int = G.weapons.add_loose(String(e.id).substr(4), int(e.n))
		if k < int(e.n):                         # pas tout : le reste de la boîte reste par terre
			e.n = int(e.n) - k
			Sfx.play("pickup", -6.0)
			return
	else:
		put_in(e.id)
	e.node.queue_free()
	poses.erase(e)
	Sfx.play("pickup", -6.0)
	G.say(String(info(e.id)[2]).to_upper(), Color("#e8d8a8"))

func full_msg() -> void:
	G.say("SAC PLEIN · %s POUR FAIRE DE LA PLACE" % ("SELECT" if G.inp.dev == "pad" else G.key_name("inventaire")), Color("#ffb070"))

func reset() -> void:
	for e in poses: e.node.queue_free()
	poses.clear()

func state() -> Array:
	return poses.map(func(e): return {"id": e.id, "p": [e.p.x, e.p.y, e.p.z], "n": int(e.get("n", 1))})

func restore(s) -> void:
	reset()
	if typeof(s) != TYPE_ARRAY: return
	for e in s:
		var id := String(e.id)
		if ITEMS.has(id) or (id.begins_with("mun_") and G.weapons.CAL.has(id.substr(4))):
			_pose(id, Vector3(e.p[0], e.p[1], e.p[2]), int(e.get("n", 1)))
