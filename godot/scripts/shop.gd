extends Node
## Économie : Z-Dollars (touches, éliminations), postes d'achat d'armes au mur, portes blindées payantes.
## Même comportement que src/game/shop.js.

const WALLDIR := {"N": [0, -1], "S": [0, 1], "E": [1, 0], "O": [-1, 0]}
var zones := {}
var P

func _ready() -> void:
	P = G.player
	G.hit.connect(func(_z, _h, _how): add_pts(G.POINTS.hit))
	G.kill.connect(_on_kill)

func _on_kill(zb, head: bool, how: String) -> void:
	var n: int = G.POINTS.knife if how == "knife" else (G.POINTS.head if head else G.POINTS.kill)
	if zb.type == "brute": n += G.POINTS.brute
	add_pts(n)

func zone_open(z: String) -> bool:
	return zones.get(z, false)

func add_pts(n: int) -> void:
	P.points += n
	G.points.emit(n)

func pay(cost: int) -> bool:
	if G.t_on("pts") and P.points - cost < G.D.TEST_LOW:
		P.points = G.D.TEST_PTS + cost          # mode démo : points illimités
	if P.points < cost:
		Sfx.play("deny", -6.0)
		G.say("PAS ASSEZ DE Z-DOLLARS", Color("#ff6450"))
		return false
	add_pts(-cost)
	return true

static func key() -> String:
	if G.inp.dev == "pad":
		return "[bgcolor=#2f7fd6][color=#ffffff][b] X [/b][/color][/bgcolor]"
	return "[bgcolor=#e8e0c8][color=#101010][b] %s [/b][/color][/bgcolor]" % G.key_name("utiliser")

const NO := "[color=#ff7060]"
const EM := "[color=#ffd84a]"

# ------------------------------------------------------------------ postes d'achat au mur
func build_stations() -> void:
	for s in G.D.STATIONS:
		var dd: Array = WALLDIR[s.wall]
		var cx: float = s.x + 0.5 + dd[0] * 0.48
		var cz: float = s.z + 0.5 + dd[1] * 0.48
		var g := Node3D.new()
		g.position = Vector3(cx, 1.5, cz)
		g.rotation.y = atan2(-dd[0], -dd[1])
		G.level.add_child(g)
		var w: Dictionary = G.WEAPONS[s.gun]
		var cost: int = s.cost
		var tex := Paint.make(512, 256, _draw_board.bind(w.name, cost))
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = tex
		mat.emission_enabled = true
		mat.emission_texture = tex
		mat.emission_energy_multiplier = 0.3
		mat.roughness = 0.7
		var q := QuadMesh.new(); q.size = Vector2(1.7, 0.85)
		var p := MeshInstance3D.new(); p.mesh = q; p.material_override = mat; p.position.z = 0.01
		g.add_child(p)
		var back = G.level.plate(1.8, 0.95, 0.04, G.level.MAT.dark); back.position.z = -0.012
		g.add_child(back)
		s["board"] = mat
		var m: Dictionary = G.weapons.gun_instance(s.gun, false)
		m.g.scale = Vector3.ONE * 1.2
		m.g.rotation.y = PI / 2
		m.g.position = Vector3(0, -0.02, 0.09)
		g.add_child(m.g)
		s["use"] = Vector2(s.x + 0.5, s.z + 0.5)

func _draw_board(c: CanvasItem, nm: String, cost: int) -> void:
	c.draw_rect(Rect2(0, 0, 512, 256), Color("#15181b"))
	c.draw_rect(Rect2(5, 5, 502, 246), Color("#3c4246"), false, 10.0)
	for x in range(30, 512, 60):
		c.draw_rect(Rect2(x, 60, 6, 130), Color("#2b2f33"))
	Paint.text(c, "bebas", 50, 256, 236, nm.to_upper(), Color("#e3ddcc"))
	Paint.text(c, "bebas", 40, 256, 48, G.money(cost), Color("#ffd84a"))

func update_stations() -> void:
	for s in G.D.STATIONS:
		var d: float = Vector2(P.x, P.z).distance_to(s.use)
		s.board.emission_energy_multiplier = 0.3 + (0.9 * (1.0 - d / 6.0) if d < 6.0 else 0.0)

# ------------------------------------------------------------------ portes
func open_door(d: Dictionary) -> void:
	d.open = true; d.anim = 0.0
	Grid.open_door_cells(d); Grid.invalidate_nav()
	if d.get("zones") != null:
		for z in d.zones:
			if not zones.get(z, false):
				zones[z] = true
				G.zone_opened.emit(z)
	for s in [1, -1]:
		d["led%d" % s].material_override = G.level.tube_mat(Color("#30ff60"), 4.0)
	Sfx.play3d("door", Vector3(d.mesh.center.x, 1.5, d.mesh.center.y), 2.0)
	G.director.spike(1.2, "porte")

func reset() -> void:
	zones = {}
	for k in G.D.ZONES:
		zones[k] = k == "sas"
	for d in G.D.DOORS:
		if not d.open: continue
		d.open = false; d.anim = 0.0; Grid.close_door_cells(d)
		d.mesh.slab.visible = true; d.mesh.slab.position.y = d.h / 2.0
		for s in [1, -1]:
			d["led%d" % s].material_override = G.level.tube_mat(Color("#ffb020"), 4.0)
	Grid.invalidate_nav()

## Ce qu'on peut utiliser devant soi : {text: Callable → BBCode, use: Callable} ou null.
func near_interact() -> Variant:
	for d in G.D.DOORS:
		if d.open or (d.get("secret", false) and not d.shown): continue
		var c: Vector2 = d.mesh.center
		var half: float = d.mesh.width / 2.0 + 0.6
		var along: float = absf(P.x - c.x) if d.mesh.along_x else absf(P.z - c.y)
		var across: float = absf(P.z - c.y) if d.mesh.along_x else absf(P.x - c.x)
		if along > half or across > 1.9: continue
		if d.get("locked", false):
			if d.get("portal", false):
				return {"text": func(): return NO + "Le portail s'ouvrira quand la turbine tournera[/color] · " + d.label,
					"use": func(): Sfx.play("deny", -6.0)}
			return {"text": func(): return NO + ("Sortie condamnée" if d.get("sealed", false) else "Accès verrouillé") + "[/color] · " + d.label,
				"use": func(): Sfx.play("deny", -6.0)}
		if d.get("needs_power", false) and G.quest.power < 2:
			return {"text": func(): return NO + "Pas de courant[/color] · " + d.label + " · rétablissez le courant d'abord",
				"use": func(): Sfx.play("deny", -6.0)}
		var cost: int = d.cost
		return {"text": func(): return key() + "  Ouvrir · " + d.label + ((" " + EM + "[lb]%s[rb][/color]" % G.money(cost)) if cost > 0 else "") + ((" " + NO + "· pas assez[/color]") if P.points < cost else ""),
			"use": _use_door.bind(d)}
	for s in G.D.STATIONS:
		if Vector2(P.x, P.z).distance_to(s.use) > 1.5: continue
		var w: Dictionary = G.WEAPONS[s.gun]
		var own = null
		for g in P.guns:
			if g.id == s.gun: own = g
		var cost: int = int(round(s.cost / 2.0)) if own != null else s.cost
		return {"text": func(): return key() + ("  Munitions · " if own != null else "  Acheter · ") + w.name + " " + EM + "[lb]%s[rb][/color]" % G.money(cost) + ((" " + NO + "· pas assez[/color]") if P.points < cost else ""),
			"use": _use_station.bind(s, own, cost)}
	return null

func _use_door(d: Dictionary) -> void:
	if pay(d.cost): open_door(d)

func _use_station(s: Dictionary, own, cost: int) -> void:
	var w: Dictionary = G.WEAPONS[s.gun]
	if own != null and own.res >= w.res and own.mag >= w.mag: return
	if not pay(cost): return
	if own != null:
		own.res = w.res
	else:
		G.weapons.take_gun(s.gun)
	Sfx.play("buy", -4.0)
