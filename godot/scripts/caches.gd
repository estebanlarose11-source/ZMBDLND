extends Node3D
## Refonte H3 (19 décembre 2026) : plus de caisse mystère (G.caches). Les armes se trouvent là où elles seraient
## vraiment :
##   sur les soldats et les policiers morts : l'arme est posée au sol à côté du corps ;
##   dans les caches de l'armée : caisses fermées par un cadenas qu'on coupe à la pince coupante (acces.gd), puis
##     qu'on fouille ; l'arme est posée dessus ;
##   à l'armurerie du commissariat (fermée par le code que donne le survivant du gymnase, quetes.gd).
## On porte 2 armes longues et 1 arme de poing (H4, weapons.replaced) : prendre une arme quand sa place est prise pose
## l'ancienne par terre (échange).
## Sauvegardé : cadenas coupés, armes prises, armes posées par le joueur (state / restore).

## arme au sol à côté d'un corps : point de fouille → arme
const BODIES := {"gal_soldat": "kdw", "tech_soldat": "m4a1", "pharma_soldat": "scorpion", "hop_soldat": "saiga",
	"metro_soldat": "ak74", "camp_soldat2": "m4a1", "police_policier": "deagle"}
## caisse fermée : point de fouille → [arme dedans, cadenas (à couper à la pince) ou non]
const CRATES := {"forte_caisse": ["spas12", true], "egout_caisse_mil": ["sniper", true], "metro_caisse_mil": ["ak74", true],
	"camp_caisse_mil": ["sniper", true], "police_caisse": ["spas12", false]}
const NEAR := 1.4

var guns: Array = []                   # {key, id, mag, mags, wear, p (Vector3), yaw, node, shown, taken}
var cut: Array = []                    # caisses dont le cadenas est coupé
var locks := {}                        # point → Node3D du cadenas
var _lock_mat: Material

func build() -> void:
	_lock_mat = Mat.detail(Color(0.55, 0.52, 0.45), 0.9, 0.35, 30.0)
	# la cache de la salle forte, à la place de l'ancienne caisse mystère (case bloquée par g.gd)
	var fc: Node3D = G.level.fit("wooden_military_crate", 1.0, 0.55, 0.6)
	fc.position = Vector3(39.0, 0.0, -67.45)
	add_child(fc)
	for sp in G.fouille.spots:
		if BODIES.has(sp.id):
			# l'arme est tombée à côté du corps, sur le flanc (le corps est couché dans l'axe de sp.yaw)
			var at := _beside(sp.front, sp.yaw)
			_add(String(sp.id), BODIES[sp.id], Vector3(at.x, Rues.floor_y(at.x, at.y) + 0.03, at.y), randf() * TAU, true)
		elif CRATES.has(sp.id):
			var c: Array = CRATES[sp.id]
			var top: float = G.docs.top_at(sp.p.x, sp.p.z).y          # sur le dessus de la pile de caisses
			_add(String(sp.id), c[0], Vector3(sp.p.x, top + 0.03, sp.p.z), sp.yaw + PI / 2, false)
			if c[1]: locks[sp.id] = _padlock(sp)

	# le fusil du président, au-dessus de la cheminée du clubhouse
	var f := _add("club_fusil", "spas12", Vector3(-175.5, Club.H + Relief.HAUT + 1.62, Club.Z0 + 0.49), 0.0, true)
	f.node.rotation = Vector3(0, PI / 2, 0)

## H5 : l'arme telle qu'on la trouve. Sur un mort : chargeur entamé, un chargeur de rechange, déjà usée (elle a servi) ;
## dans une caisse : graissée, deux chargeurs pleins. Tirage fixe par cache (les mêmes à chaque partie).
func _fresh(e: Dictionary) -> void:
	var w: Dictionary = G.WEAPONS[e.id]
	var r := RandomNumberGenerator.new()
	r.seed = hash(e.key)
	var m: int = int(w.mag)
	if BODIES.has(e.key):
		e.mag = r.randi_range(maxi(1, m / 4), m)
		e.mags = [r.randi_range(maxi(1, m / 2), m)] if G.weapons.feed(e.id) == "mag" else []
		e.wear = r.randf_range(0.25, 0.55)
	elif e.key != "pose":
		e.mag = m
		e.mags = [m, m] if G.weapons.feed(e.id) == "mag" else []
		e.wear = 0.04

func _beside(c: Vector2, yaw: float) -> Vector2:
	var side := Vector2(cos(yaw), -sin(yaw))
	for d in [0.75, -0.75, 0.95, -0.95]:
		var q: Vector2 = c + side * d
		if Grid.walkable(Grid.cell_at(q.x, q.y)): return q
	return c + side * 0.75

func _add(key: String, id: String, p: Vector3, yaw: float, shown: bool) -> Dictionary:
	var w: Dictionary = G.WEAPONS[id]
	var e := {"key": key, "id": id, "mag": w.mag, "mags": [], "wear": 0.0, "p": p, "yaw": yaw, "node": null, "shown": shown, "taken": false}
	_fresh(e)
	var m: Dictionary = G.weapons.gun_instance(id, false)
	var g: Node3D = m.g
	g.position = p
	g.rotation = Vector3(0, yaw, PI / 2)        # couchée sur le flanc
	g.scale = Vector3.ONE * 1.2                # à la taille réelle (comme les anciens postes au mur)
	add_child(g)
	g.visible = shown
	e.node = g
	guns.append(e)
	return e

## Cadenas et moraillon sur l'avant de la caisse.
func _padlock(sp: Dictionary) -> Node3D:
	var fw := Vector2(sin(sp.yaw), cos(sp.yaw))
	var r := Node3D.new()
	r.position = Vector3(sp.p.x + fw.x * 0.31, 0.42, sp.p.z + fw.y * 0.31)          # sur le moraillon de la caisse du bas
	r.rotation.y = sp.yaw
	add_child(r)
	if Modeles.pose(r, "objet/cadenas", Vector3(0, -0.022, 0.006), 0.0, 1.35): return r
	var body := MeshInstance3D.new(); body.mesh = Bloc.box(Vector3(0.05, 0.045, 0.02), 0.004); body.material_override = _lock_mat
	r.add_child(body)
	var anse := MeshInstance3D.new()
	var t := TorusMesh.new(); t.inner_radius = 0.012; t.outer_radius = 0.018
	anse.mesh = t; anse.material_override = _lock_mat; anse.rotation.x = PI / 2; anse.position.y = 0.03
	r.add_child(anse)
	return r

func locked(id: String) -> bool:
	return locks.has(id) and not id in cut

func _cut(id: String) -> void:
	if not id in cut: cut.append(id)
	if locks.has(id): locks[id].visible = false
	Sfx.play3d("clunk", locks[id].global_position if locks.has(id) else Vector3(G.player.x, 1.0, G.player.z), -2.0)
	G.noise(Vector3(G.player.x, 1.0, G.player.z), 6.0, "pas")
	G.say("CADENAS COUPÉ", Color("#e8d8a8"))

## Une caisse qu'on vient de fouiller : l'arme apparaît dessus (fouille.gd).
func on_search(id: String) -> void:
	for e in guns:
		if e.key == id and not e.taken and not e.shown:
			e.shown = true; e.node.visible = true
			G.say("%s DANS LA CAISSE" % String(G.WEAPONS[e.id].name).to_upper(), Color("#e8d8a8"))

# ------------------------------------------------------------------ devant soi
func interact() -> Variant:
	var P = G.player
	var me := Vector2(P.x, P.z)
	# une caisse cadenassée : la pince avant la fouille
	var sp = G.fouille._spot_for_me()
	if sp != null and locked(String(sp.id)):
		var NO: String = G.shop.NO
		if not G.acces.has("pince"):
			return {"text": func(): return NO + "Cadenas[/color] · il faut une pince coupante", "use": func(): Sfx.play("deny", -6.0)}
		var hold := "[b]Maintenir %s[/b]" % ("X" if G.inp.dev == "pad" else G.key_name("utiliser"))
		return {"text": func(): return hold + "  Couper le cadenas à la pince", "use": _cut.bind(String(sp.id)), "hold": G.acces.CUT_S,
			"id": "cadenas_" + String(sp.id), "start": func(): Sfx.play3d("horror_metal", sp.p, -10.0)}
	var best = null
	var bd := NEAR
	for e in guns:
		if e.taken or not e.shown: continue
		var d: float = me.distance_to(Vector2(e.p.x, e.p.z))
		if d < bd: bd = d; best = e
	if best == null: return null
	var w: Dictionary = G.WEAPONS[best.id]
	var at: int = G.weapons.replaced(best.id)
	var full: bool = at >= 0 and P.guns[at].id != best.id
	var k: String = G.shop.key()
	var cur: String = G.WEAPONS[P.guns[at].id].name if full else ""
	return {"text": func(): return k + "  Prendre · " + w.name + ((" [color=#a8a090]· pose le %s[/color]" % cur) if full else ""),
		"use": take.bind(best)}

func take(e: Dictionary) -> void:
	var P = G.player
	var mine = null
	for g in P.guns:
		if g.id == e.id: mine = g
	if mine != null:                             # la même arme : on prend ses chargeurs (le reste en cartouches)
		var all: Array = [int(e.mag)] + Array(e.mags)
		var spill := 0
		for n in all:
			if int(n) <= 0: continue
			if mine.mags.size() < int(G.WEAPONS[e.id].get("mags", 3)) and G.weapons.feed(e.id) == "mag": mine.mags.append(int(n))
			else: spill += int(n)
		if spill > 0: G.weapons.add_loose(G.weapons.cal(e.id), spill)
	else:
		var at: int = G.weapons.replaced(e.id)
		if at >= 0:                              # plus de place pour cette sorte d'arme : on pose l'ancienne
			var old: Dictionary = P.guns[at]
			var d := _add("pose", old.id, Vector3(P.x, Rues.floor_y(P.x, P.z) + 0.03, P.z) + Vector3(-sin(P.yaw), 0, -cos(P.yaw)) * 0.5, P.yaw, true)
			d.mag = old.mag; d.mags = Array(old.get("mags", [])).duplicate(); d.wear = float(old.get("wear", 0.0))
		G.weapons.take_gun(e.id, G.weapons.new_gun(e.id, int(e.mag), e.mags, float(e.wear)))
	e.taken = true
	e.node.visible = false
	Sfx.play("pickup", -6.0)
	G.say(String(G.WEAPONS[e.id].name).to_upper(), Color("#e8d8a8"))

func reset() -> void:
	cut.clear()
	for k in locks: locks[k].visible = true
	for i in range(guns.size() - 1, -1, -1):
		var e: Dictionary = guns[i]
		if e.key == "pose":
			e.node.queue_free(); guns.remove_at(i); continue
		e.taken = false
		_fresh(e)
		e.shown = BODIES.has(e.key) or e.key == "club_fusil"
		e.node.visible = e.shown

func state() -> Dictionary:
	var drops := []
	for e in guns:
		if e.key == "pose" and not e.taken: drops.append({"id": e.id, "mag": e.mag, "mags": e.mags, "wear": e.wear, "p": [e.p.x, e.p.y, e.p.z]})
	return {"cut": cut.duplicate(), "taken": guns.filter(func(e): return e.taken and e.key != "pose").map(func(e): return e.key),
		"drops": drops}

func restore(s) -> void:
	reset()
	if typeof(s) != TYPE_DICTIONARY: return
	for id in s.get("cut", []):
		if not String(id) in cut: cut.append(String(id))
		if locks.has(String(id)): locks[String(id)].visible = false
	for e in guns:
		if e.key in s.get("taken", []): e.taken = true; e.node.visible = false
		elif CRATES.has(e.key) and String(e.key) in G.fouille.done: e.shown = true; e.node.visible = true
	for d in s.get("drops", []):
		if not G.WEAPONS.has(String(d.id)): continue
		var e := _add("pose", String(d.id), Vector3(d.p[0], d.p[1], d.p[2]), 0.0, true)
		e.mag = int(d.mag); e.mags = Array(d.get("mags", [])).map(func(x): return int(x)); e.wear = float(d.get("wear", 0.3))
