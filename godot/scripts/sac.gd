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
	"bandage": [1, 1, "Bandage", Color("#6e6a60")], "attelle": [1, 2, "Attelle", Color("#5f6a72")],
	"dose": [1, 1, "Dose d'inhibiteur", Color("#4f6e52")],
}

## [largeur, hauteur, nom, couleur] d'un objet (les boîtes de cartouches sont faites à la demande).
func info(id: String) -> Array:
	if ITEMS.has(id): return ITEMS[id]
	if id.begins_with("mun_"):
		return [1, 1, "Munitions " + G.weapons.cal_name(id.substr(4)), Color("#6b5a2e")]
	return [1, 1, id, Color("#555555")]
const NEAR := 1.3
## poids (kg) et description de chaque objet (écran du sac, sac_ecran.gd)
const KG := {"trousse": 0.6, "bouteille": 0.4, "brique": 2.2, "conserve": 0.45, "cigarettes": 0.1, "alcool": 1.1,
	"cafe": 0.25, "antibio": 0.08, "entretien": 0.35, "bandage": 0.1, "attelle": 0.4, "dose": 0.05}
## poids d'une cartouche par calibre (kg)
const KG_CAL := {"9mm": 0.012, "50ae": 0.03, "762": 0.025, "556": 0.012, "545": 0.011, "12": 0.04, "rivet": 0.01,
	"scie": 0.15, "cellule": 0.3, "acide": 0.1, "gaz": 0.004, "carreau": 0.06}
const KG_GUN := {"xd": 0.7, "deagle": 2.0, "sniper": 4.5, "kdw": 2.6, "scorpion": 2.8, "saiga": 3.6, "spas12": 4.4,
	"m4a1": 3.4, "ak74": 3.6, "riveteuse": 3.0, "lancescie": 5.0, "impulsion": 6.0, "acide": 1.8, "chalumeau": 4.0,
	"arbalete": 3.2, "masse": 6.0, "baton": 2.4}
const DESC := {
	"trousse": "Compresses, bande, désinfectant. Rend une bonne partie de la vie, en quelques secondes.",
	"bouteille": "Une bouteille vide. Lancée, elle se brise et attire les zombies là où elle tombe.",
	"brique": "Lourde. Lancée loin, elle fait du bruit et détourne les zombies.",
	"conserve": "Rare et précieuse : les survivants l'acceptent volontiers en échange.",
	"cigarettes": "Un paquet presque plein. Monnaie d'échange courante auprès des survivants.",
	"alcool": "Une bouteille entamée. Se troque bien.",
	"cafe": "Un paquet de café moulu, encore fermé. Se troque.",
	"antibio": "Contre l'infection. Très recherchés par les survivants.",
	"entretien": "Huile, écouvillon et brosse. Remet une arme usée en état : elle s'enraye moins.",
	"bandage": "Bande et compresse. Arrête une plaie qui saigne.",
	"attelle": "Attelle pliable. Une jambe touchée peut marcher presque normalement, sans courir, le temps de se remettre.",
	"dose": "Une seringue de l'inhibiteur du laboratoire. Fait redescendre l'infection d'une morsure et la retient quelques minutes.",
}

var poses: Array = []                  # objets jetés : {id, p (Vector3), node}
var place := {}                        # objet du sac (« id#n ») → case choisie à la souris (Vector2i)

## Ce qu'il y a dans le sac, une entrée par objet.
func contents() -> Array:
	var P = G.player
	var out: Array = []
	for i in P.meds: out.append("trousse")
	for j in P.jets: out.append(String(j))
	if G.troc:
		for b in G.troc.biens:
			for i in int(G.troc.biens[b]): out.append(String(b))
	if G.bless:
		for b in G.bless.items:
			for i in int(G.bless.items[b]): out.append(String(b))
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

## Chaque objet du sac avec un nom à lui : « trousse#0 », « trousse#1 »…
func keys() -> Array:
	var n := {}
	var out: Array = []
	for id in contents():
		var k: int = int(n.get(id, 0))
		n[id] = k + 1
		out.append([id, "%s#%d" % [id, k]])
	return out

## La grille telle qu'on la voit : les objets déplacés à la souris restent où on les a mis, les autres prennent la
## première place libre ; si ça ne tient plus, tout est rangé à nouveau. [[id, x, y, w, h, clé], …]
func layout() -> Array:
	var ks := keys()
	if not place.is_empty():
		var used := PackedByteArray(); used.resize(W * H)
		var out: Array = []
		var rest: Array = []
		for e in ks:
			if place.has(e[1]) and _put(used, info(e[0]), place[e[1]]): out.append([e[0], place[e[1]].x, place[e[1]].y, info(e[0])[0], info(e[0])[1], e[1]])
			else: rest.append(e)
		rest.sort_custom(func(a, b): return info(a[0])[1] * 10 + info(a[0])[0] > info(b[0])[1] * 10 + info(b[0])[0])
		var ok := true
		for e in rest:
			var at := _free(used, info(e[0]))
			if at.x < 0: ok = false; break
			_put(used, info(e[0]), at)
			out.append([e[0], at.x, at.y, info(e[0])[0], info(e[0])[1], e[1]])
		if ok: return out
		place.clear()
	var p = pack(contents())
	if p == null: return []
	# les clés dans l'ordre du rangement (même sorte : même ordre)
	var n := {}
	for e in p:
		var k: int = int(n.get(e[0], 0)); n[e[0]] = k + 1
		e.append("%s#%d" % [e[0], k])
	return p

func _put(used: PackedByteArray, it: Array, at: Vector2i) -> bool:
	if at.x < 0 or at.y < 0 or at.x + int(it[0]) > W or at.y + int(it[1]) > H: return false
	for yy in int(it[1]):
		for xx in int(it[0]):
			if used[(at.y + yy) * W + at.x + xx] != 0: return false
	for yy in int(it[1]):
		for xx in int(it[0]): used[(at.y + yy) * W + at.x + xx] = 1
	return true

func _free(used: PackedByteArray, it: Array) -> Vector2i:
	for y in H - int(it[1]) + 1:
		for x in W - int(it[0]) + 1:
			var ok := true
			for yy in int(it[1]):
				for xx in int(it[0]):
					if used[(y + yy) * W + x + xx] != 0: ok = false
			if ok: return Vector2i(x, y)
	return Vector2i(-1, -1)

## Déplacer un objet (glisser à la souris) : les autres restent où ils sont. false si la place est prise.
func move(key: String, x: int, y: int) -> bool:
	var lay := layout()
	var used := PackedByteArray(); used.resize(W * H)
	var me = null
	for e in lay:
		if e[5] == key: me = e; continue
		_put(used, info(e[0]), Vector2i(e[1], e[2]))
	if me == null or not _put(used, info(me[0]), Vector2i(x, y)): return false
	for e in lay: place[e[5]] = Vector2i(e[1], e[2])
	place[key] = Vector2i(x, y)
	return true

## Poids porté (sac, cartouches, armes), en kg.
func weight() -> float:
	var kg := 0.0
	var P = G.player
	for id in contents():
		if not String(id).begins_with("mun_"): kg += float(KG.get(id, 0.2))
	for c in P.ammo: kg += float(KG_CAL.get(c, 0.015)) * int(P.ammo[c])
	for g in P.guns: kg += float(KG_GUN.get(g.id, 3.0))
	return kg

func describe(id: String) -> String:
	if id.begins_with("mun_"):
		var c := id.substr(4)
		return "Cartouches de %s en vrac (%d par boîte). Elles servent à garnir les chargeurs : R tenu, en jeu." % [G.weapons.cal_name(c), G.weapons.box(c)]
	return String(DESC.get(id, ""))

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
		"bandage", "attelle", "dose":
			if G.bless.count(id) <= 0: return 0
			G.bless.items[id] = G.bless.count(id) - 1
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
		"bandage", "attelle", "dose": G.bless.items[id] = G.bless.count(id) + 1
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
	if G.voix: G.voix.dire("bag")
	G.say("SAC PLEIN · %s POUR FAIRE DE LA PLACE" % ("SELECT" if G.inp.dev == "pad" else G.key_name("inventaire")), Color("#ffb070"))

func reset() -> void:
	for e in poses: e.node.queue_free()
	poses.clear()
	place.clear()

func state() -> Array:
	return poses.map(func(e): return {"id": e.id, "p": [e.p.x, e.p.y, e.p.z], "n": int(e.get("n", 1))})

func restore(s) -> void:
	reset()
	if typeof(s) != TYPE_ARRAY: return
	for e in s:
		var id := String(e.id)
		if ITEMS.has(id) or (id.begins_with("mun_") and G.weapons.CAL.has(id.substr(4))):
			_pose(id, Vector3(e.p[0], e.p[1], e.p[2]), int(e.get("n", 1)))
