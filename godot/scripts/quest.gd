extends Node
## Secteur C : 3 pièces cachées (place tirée au hasard à chaque partie), inventaire à l'écran, le mur du plan avec ses
## 3 emplacements ; les 3 posées : le courant revient (néons, distributeurs de sérums) et un pan de mur descend
## (porte secrète vers la salle forte). Même comportement que src/game/quest.js.

const SOCK := [-2.15, 0.0, 2.15]   # emplacements (m depuis le centre du mur), à 1,3 m du sol
const SOCK_Y := 1.3
const WALLDIR := {"N": [0, -1], "S": [0, 1], "E": [1, 0], "O": [-1, 0]}
const NO := "[color=#ff7060]"
const EM := "[color=#ffd84a]"

var it := {}                       # id → {st: cachee | portee | posee, at, m, halo, beam, light, sp}
var power := 0                     # 0 coupé, 1 en train de revenir, 2 rétabli
var power_t := 0.0
var flick_t := 0.0
var lit := false
var sockets := []
var SECRET: Dictionary
var M := {}
var P
var _dust_t := 0.0

func _ready() -> void:
	P = G.player
	for d in G.D.DOORS:
		if d.get("secret", false): SECRET = d

func _mat(col: Color, metal: float, rough: float, emis := Color.BLACK, e := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col; m.metallic = metal; m.roughness = rough
	if e > 0.0:
		m.emission_enabled = true; m.emission = emis; m.emission_energy_multiplier = e
	return m

func _mi(mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new(); m.mesh = mesh; m.material_override = mat; m.position = pos; m.rotation = rot
	return m

func _cyl(r0: float, r1: float, h: float, seg := 16) -> CylinderMesh:
	var c := CylinderMesh.new(); c.top_radius = r0; c.bottom_radius = r1; c.height = h; c.radial_segments = seg; c.rings = 1
	return c

# ------------------------------------------------------------------ les 3 pièces (modèles faits ici)
func item_model(id: String) -> Node3D:
	var g := Node3D.new()
	if id == "fusible":            # gros fusible en céramique, capuchons de laiton, fenêtre orange
		g.add_child(_mi(_cyl(0.03, 0.03, 0.13), M.ceram, Vector3.ZERO, Vector3(0, 0, PI / 2)))
		for s in [-1, 1]:
			g.add_child(_mi(_cyl(0.035, 0.035, 0.03), M.brass, Vector3(s * 0.075, 0, 0), Vector3(0, 0, PI / 2)))
			g.add_child(_mi(_cyl(0.012, 0.012, 0.03, 8), M.brass, Vector3(s * 0.1, 0, 0), Vector3(0, 0, PI / 2)))
		g.add_child(_mi(_cyl(0.031, 0.031, 0.03), M.glow_o, Vector3.ZERO, Vector3(0, 0, PI / 2)))
		g.position.y = 0.035
	elif id == "lampe":            # lampe à vide : culot de bakélite, ampoule, filament
		g.add_child(_mi(_cyl(0.032, 0.034, 0.035), M.bakel, Vector3(0, 0.0175, 0)))
		for i in 6:
			var a := i / 6.0 * TAU
			g.add_child(_mi(_cyl(0.003, 0.003, 0.02, 5), M.brass, Vector3(cos(a) * 0.018, -0.008, sin(a) * 0.018)))
		g.add_child(_mi(_cyl(0.03, 0.028, 0.1), M.glass, Vector3(0, 0.085, 0)))
		var sp := SphereMesh.new(); sp.radius = 0.028; sp.height = 0.056; sp.is_hemisphere = true
		g.add_child(_mi(sp, M.glass, Vector3(0, 0.135, 0)))
		var bx := BoxMesh.new(); bx.size = Vector3(0.03, 0.05, 0.008)
		g.add_child(_mi(bx, M.iron, Vector3(0, 0.08, 0)))
		var bf := BoxMesh.new(); bf.size = Vector3(0.012, 0.045, 0.012)
		g.add_child(_mi(bf, M.glow_o, Vector3(0, 0.08, 0)))
		g.position.y = 0.012
	else:                          # bobine de cuivre sur noyau de fer, flasques de bakélite, étincelle bleue
		g.add_child(_mi(_cyl(0.016, 0.016, 0.12, 10), M.iron, Vector3(0, 0.06, 0)))
		g.add_child(_mi(_cyl(0.042, 0.042, 0.075, 20), M.copper, Vector3(0, 0.06, 0)))
		for i in 6:
			var t := TorusMesh.new(); t.inner_radius = 0.039; t.outer_radius = 0.047; t.rings = 20; t.ring_segments = 6
			g.add_child(_mi(t, M.copper, Vector3(0, 0.03 + i * 0.012, 0)))
		for y in [0.018, 0.102]:
			g.add_child(_mi(_cyl(0.055, 0.055, 0.008, 20), M.bakel, Vector3(0, y, 0)))
		var s2 := SphereMesh.new(); s2.radius = 0.012; s2.height = 0.024
		g.add_child(_mi(s2, M.glow_b, Vector3(0, 0.13, 0)))
	var w := Node3D.new(); w.add_child(g)
	return w

# ------------------------------------------------------------------ construction
func build() -> void:
	M.brass = _mat(Color("#b8913f"), 1.0, 0.32)
	M.ceram = _mat(Color("#e9e3d3"), 0.0, 0.45)
	M.bakel = _mat(Color("#1c1612"), 0.0, 0.5)
	M.copper = _mat(Color("#c8693c"), 1.0, 0.3)
	M.iron = _mat(Color("#4a4e52"), 1.0, 0.45)
	M.glass = _mat(Color(0.81, 0.89, 1.0, 0.3), 0.2, 0.05)
	M.glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	M.glow_o = _mat(Color("#ff8a2a"), 0.0, 0.4, Color("#ff8a2a"), 6.0)
	M.glow_b = _mat(Color("#6fd0ff"), 0.0, 0.4, Color("#6fd0ff"), 8.0)
	var beam_m := StandardMaterial3D.new()
	beam_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; beam_m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	beam_m.albedo_color = Color(0.55, 1.0, 0.36, 0.35); beam_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	for one in G.D.ITEMS:
		var st := {"st": "cachee", "at": one.at[0], "sp": randf()}
		st.m = item_model(one.id)
		st.m.scale = Vector3.ONE * 1.45
		G.level.add_child(st.m)
		var bm := CylinderMesh.new(); bm.top_radius = 0.05; bm.bottom_radius = 0.05; bm.height = 7.0; bm.cap_top = false; bm.cap_bottom = false
		st.beam = _mi(bm, beam_m, Vector3(0, 3.5, 0))
		st.beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		st.m.add_child(st.beam)
		# petite lueur chaude pour les repérer dans le noir
		var L := OmniLight3D.new()
		L.light_color = Color(1.0, 0.78, 0.5); L.light_energy = 0.6; L.omni_range = 1.6; L.shadow_enabled = false
		L.position = Vector3(0, 0.15, 0)
		st.m.add_child(L)
		st.light = L
		it[one.id] = st
	# mur du plan
	var PW: Dictionary = G.D.PLAN_WALL
	var W := 1400
	var H := int(round(W * PW.h / PW.w))
	var tex := Paint.make(W, H, _draw_plan.bind(W, H))
	var pm := StandardMaterial3D.new()
	pm.albedo_texture = tex; pm.roughness = 0.85
	pm.emission_enabled = true; pm.emission_texture = tex; pm.emission_energy_multiplier = 0.12
	var q := QuadMesh.new(); q.size = Vector2(PW.w, PW.h)
	G.level.add_child(_mi(q, pm, Vector3(PW.x, PW.y, PW.z + 0.045)))
	var fr = G.level.plate(PW.w + 0.2, PW.h + 0.2, 0.05, G.level.MAT.dark); fr.position = Vector3(PW.x, PW.y, PW.z + 0.01)
	G.level.add_child(fr)
	# un projecteur au-dessus du plan
	var sp := SpotLight3D.new()
	sp.light_color = Color(1.0, 0.88, 0.7); sp.light_energy = 3.0; sp.spot_range = 6.0; sp.spot_angle = 50.0
	sp.position = Vector3(PW.x, PW.y + PW.h / 2.0 + 0.5, PW.z + 1.4); sp.rotation = Vector3(-1.1, 0, 0)
	sp.shadow_enabled = true
	G.level.add_child(sp)
	for i in 3:
		var one: Dictionary = G.D.ITEMS[i]
		var g := Node3D.new(); g.position = Vector3(PW.x + SOCK[i], SOCK_Y, PW.z + 0.075)
		G.level.add_child(g)
		var tr := TorusMesh.new(); tr.inner_radius = 0.19; tr.outer_radius = 0.25; tr.rings = 32; tr.ring_segments = 10
		g.add_child(_mi(tr, M.brass, Vector3.ZERO, Vector3(PI / 2, 0, 0)))
		var hole := _mi(_cyl(0.2, 0.2, 0.02, 32), _mat(Color(0.02, 0.02, 0.02), 0.0, 1.0), Vector3(0, 0, -0.01), Vector3(PI / 2, 0, 0))
		g.add_child(hole)
		var gm := _mat(Color(0.55, 1.0, 0.36), 0.0, 1.0, Color(0.55, 1.0, 0.36), 0.0)
		var glow := _mi(_cyl(0.2, 0.2, 0.002, 32), gm, Vector3(0, 0, 0.003), Vector3(PI / 2, 0, 0))
		glow.visible = false
		g.add_child(glow)
		var m := item_model(one.id)
		m.scale = Vector3.ONE * 1.9
		m.position = Vector3(0, -0.07 if one.id == "fusible" else (-0.14 if one.id == "lampe" else -0.12), 0.12)
		m.visible = false
		g.add_child(m)
		sockets.append({"g": g, "m": m, "glow": glow})
	for s in G.D.SERUMS: build_serum(s)

func _draw_plan(c: CanvasItem, W: int, H: int) -> void:
	var PW: Dictionary = G.D.PLAN_WALL
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	# vieux papier : taches, bords brûlés
	c.draw_rect(Rect2(0, 0, W, H), Color("#c8b185"))
	for i in 90:
		Paint.blot(c, rng.randf_range(0, W), rng.randf_range(0, H), rng.randf_range(20, 120), Color(rng.randf_range(0.35, 0.55), rng.randf_range(0.24, 0.35), 0.12, 0.5))
	for k in 18:
		var t := k / 18.0
		var col := Color(0.2, 0.09, 0.02, 0.06 + t * 0.05)
		var e := (1.0 - t) * 120.0
		c.draw_rect(Rect2(0, 0, W, e), col); c.draw_rect(Rect2(0, H - e, W, e), col)
		c.draw_rect(Rect2(0, 0, e, H), col); c.draw_rect(Rect2(W - e, 0, e, H), col)
	var ink := Color("#3b2614")
	c.draw_rect(Rect2(18, 18, W - 36, H - 36), Color(0.24, 0.14, 0.06, 0.8), false, 6.0)
	c.draw_rect(Rect2(30, 30, W - 60, H - 60), Color(0.24, 0.14, 0.06, 0.8), false, 2.0)
	Paint.text_l(c, "serif_b", 46, 60, 92, "PLAN DU COMPLEXE", ink)
	Paint.text_l(c, "serif_i", 28, 60, 134, "Remettre les trois pièces à leur place", ink)
	Paint.text_l(c, "serif_i", 28, 60, 168, "pour rendre le courant au secteur C.", ink)
	# le plan, vu de dessus
	var bx: Dictionary = G.D.BOUNDS
	var k2: float = (H * 0.58) / (bx.z1 - bx.z0)
	var mx: float = W / 2.0 - (bx.x1 - bx.x0) * k2 / 2.0
	var my := 34.0
	for r in G.D.ROOMS:
		if r.zone == "forte": continue
		var rc := Rect2(mx + (r.r[0] - bx.x0) * k2, my + (r.r[1] - bx.z0) * k2, (r.r[2] - r.r[0]) * k2, (r.r[3] - r.r[1]) * k2)
		c.draw_rect(rc, Color(0.27, 0.18, 0.08, 0.18))
		c.draw_rect(rc, ink, false, 3.0)
	# le chemin en pointillés rouges jusqu'à la salle du plan, et une croix
	var pts := [[9, 11], [9, -1], [9, -23.5], [34.5, -23.5], [46, -30], [48, -39], [48, -47], [56, -47], [56, -56], [54, -62]]
	var red := Color("#9a1a0c")
	for i in pts.size() - 1:
		var a := Vector2(mx + (pts[i][0] - bx.x0) * k2, my + (pts[i][1] - bx.z0) * k2)
		var b := Vector2(mx + (pts[i + 1][0] - bx.x0) * k2, my + (pts[i + 1][1] - bx.z0) * k2)
		c.draw_dashed_line(a, b, red, 4.0, 10.0)
	var cx: float = mx + (54 - bx.x0) * k2
	var cz: float = my + (-62 - bx.z0) * k2
	c.draw_line(Vector2(cx - 14, cz - 14), Vector2(cx + 14, cz + 14), red, 7.0)
	c.draw_line(Vector2(cx + 14, cz - 14), Vector2(cx - 14, cz + 14), red, 7.0)
	# rose des vents
	var rx := W - 150.0
	var ry := 130.0
	c.draw_colored_polygon(PackedVector2Array([Vector2(rx, ry - 70), Vector2(rx + 14, ry), Vector2(rx, ry + 70), Vector2(rx - 14, ry)]), ink)
	c.draw_colored_polygon(PackedVector2Array([Vector2(rx - 70, ry), Vector2(rx, ry - 14), Vector2(rx + 70, ry), Vector2(rx, ry + 14)]), ink)
	Paint.text(c, "serif_b", 30, rx, ry - 80, "N", ink)
	# les 3 emplacements : cercle, croix rouge, nom
	for i in 3:
		var sx: float = W / 2.0 + SOCK[i] / PW.w * W
		var sy: float = (PW.y + PW.h / 2.0 - SOCK_Y) / PW.h * H
		c.draw_arc(Vector2(sx, sy), 70, 0, TAU, 48, ink, 4.0)
		c.draw_line(Vector2(sx - 92, sy - 92), Vector2(sx - 74, sy - 74), Color(0.6, 0.1, 0.05, 0.85), 6.0)
		c.draw_line(Vector2(sx - 74, sy - 92), Vector2(sx - 92, sy - 74), Color(0.6, 0.1, 0.05, 0.85), 6.0)
		Paint.text(c, "serif_b", 30, sx, sy + 112, String(G.D.ITEMS[i].name).to_upper(), ink)

# ------------------------------------------------------------------ distributeurs de sérums
func build_serum(s: Dictionary) -> void:
	var dd: Array = WALLDIR[s.wall]
	var g := Node3D.new()
	g.position = Vector3(s.x + 0.5 + dd[0] * 0.2, 0, s.z + 0.5 + dd[1] * 0.2)
	g.rotation.y = atan2(-dd[0], -dd[1])
	G.level.add_child(g)
	var body = G.level.plate(0.92, 2.1, 0.56, G.level.MAT.painted); body.position.y = 1.05
	g.add_child(body)
	var tex := Paint.make(256, 600, _draw_serum.bind(s))
	var fm := StandardMaterial3D.new()
	fm.albedo_texture = tex; fm.emission_enabled = true; fm.emission_texture = tex; fm.emission_energy_multiplier = 0.03
	fm.roughness = 0.3; fm.metallic = 0.2
	var q := QuadMesh.new(); q.size = Vector2(0.8, 1.88)
	g.add_child(_mi(q, fm, Vector3(0, 1.05, 0.285)))
	var lm := _mat(Color(0.1, 0.1, 0.1), 0.0, 0.4, Color(s.color), 0.0)
	var sp := SphereMesh.new(); sp.radius = 0.06; sp.height = 0.12
	g.add_child(_mi(sp, lm, Vector3(0, 2.16, 0.1)))
	var L := OmniLight3D.new()
	L.light_color = Color(s.color); L.light_energy = 0.0; L.omni_range = 3.0; L.shadow_enabled = false
	L.position = Vector3(0, 1.3, 0.8)
	g.add_child(L)
	s["mat"] = fm; s["lamp"] = lm; s["light"] = L
	s["use"] = Vector2(s.x + 0.5 - dd[0], s.z + 0.5 - dd[1])

func _draw_serum(c: CanvasItem, s: Dictionary) -> void:
	var col := Color(s.color)
	c.draw_rect(Rect2(0, 0, 256, 600), Color("#1b1d1f"))
	c.draw_rect(Rect2(12, 12, 232, 76), Color("#0c0d0e"))
	Paint.text(c, "bebas", 40, 128, 66, String(s.name).to_upper(), col)
	c.draw_rect(Rect2(20, 110, 216, 250), Color("#0a0b0c"))
	for r in 3:
		for k in 5:
			var x := 38 + k * 45
			var y := 140 + r * 78
			c.draw_rect(Rect2(x - 9, y + 12, 18, 40), Color(col.r, col.g, col.b, 0.9))
			c.draw_rect(Rect2(x - 6, y, 12, 12), Color("#d9d9d9"))
			c.draw_rect(Rect2(x - 6, y + 16, 3, 30), Color(1, 1, 1, 0.5))
	c.draw_rect(Rect2(20, 110, 216, 250), Color("#555555"), false, 4.0)
	Paint.text(c, "inter_b", 19, 128, 402, s.what, Color("#e8e2d0"), 236)
	Paint.text(c, "bebas", 42, 128, 452, "%d POINTS" % s.cost, Color("#ffd84a"))
	c.draw_rect(Rect2(70, 490, 116, 60), Color("#0c0d0e"))
	c.draw_rect(Rect2(80, 500, 96, 40), Color("#333333"))

# ------------------------------------------------------------------ remise à zéro
func reset() -> void:
	for one in G.D.ITEMS:
		var st: Dictionary = it[one.id]
		st.st = "cachee"
		st.at = one.at.pick_random()
		st.m.position = Vector3(st.at[0], st.at[1], st.at[2])
		st.m.rotation = Vector3(0, randf() * TAU, 0)
		st.m.visible = true
	for s in sockets:
		s.m.visible = false; s.glow.visible = false
	power = 0; power_t = 0.0; lit = false; G.level.power = 0.0
	G.level.hide_secret(SECRET)
	for s in G.D.SERUMS:
		s.mat.emission_energy_multiplier = 0.03
		s.lamp.emission_energy_multiplier = 0.0
		s.light.light_energy = 0.0

# ------------------------------------------------------------------ interactions
func carried() -> Array:
	return G.D.ITEMS.filter(func(one): return it[one.id].st == "portee")

func placed() -> int:
	return G.D.ITEMS.filter(func(one): return it[one.id].st == "posee").size()

func found() -> int:
	return G.D.ITEMS.filter(func(one): return it[one.id].st != "cachee").size()

func interact() -> Variant:
	var k = G.shop.key()
	for one in G.D.ITEMS:
		var st: Dictionary = it[one.id]
		if st.st != "cachee": continue
		if Vector2(P.x - st.at[0], P.z - st.at[2]).length() > 1.5: continue
		return {"text": func(): return k + "  Ramasser · " + one.name, "use": pick_item.bind(one.id)}
	var PW: Dictionary = G.D.PLAN_WALL
	if Grid.zone_at(P.x, P.z) == "plan" and power == 0 and Vector2(P.x - PW.x, P.z - (PW.z + 1.3)).length() < 3.4:
		var c := carried().size()
		var miss := 3 - placed() - c
		if c > 0:
			return {"text": func(): return k + "  Poser " + ("les %d pièces" % c if c > 1 else "la pièce") + " sur le plan" + ((" " + NO + "· il en manque %d[/color]" % miss) if miss > 0 else ""),
				"use": place_items}
		return {"text": func(): return NO + "Il manque %d pièce%s[/color] · plan du complexe" % [miss, "s" if miss > 1 else ""], "use": func(): Sfx.play("deny", -6.0)}
	for s in G.D.SERUMS:
		if Vector2(P.x, P.z).distance_to(s.use) > 1.3: continue
		if s.id in P.perks: return {"text": func(): return s.name + " · " + NO + "déjà bu[/color]", "use": func(): pass}
		if power < 2: return {"text": func(): return NO + "Pas de courant[/color] · " + s.name, "use": _no_power}
		return {"text": func(): return k + "  Boire · " + s.name + " " + EM + "[lb]%d[rb][/color] · " % s.cost + s.what + ((" " + NO + "· pas assez[/color]") if P.points < s.cost else ""),
			"use": _buy_serum.bind(s)}
	return null

func _no_power() -> void:
	Sfx.play("deny", -6.0)
	G.say("PAS DE COURANT", Color("#ff6450"))

func _buy_serum(s: Dictionary) -> void:
	if G.shop.pay(s.cost): drink(s)

func pick_item(id: String) -> void:
	var st: Dictionary = it[id]
	if st.st != "cachee": return
	st.st = "portee"; st.m.visible = false
	Sfx.play("pickup", -4.0)
	var nm := ""
	for one in G.D.ITEMS:
		if one.id == id: nm = one.name
	G.say(nm.to_upper() + " · %d/3" % found(), Color("#ffd84a"))
	if found() < 3 and G.radio: G.radio.event("piece")

func place_items() -> void:
	for one in carried():
		it[one.id].st = "posee"
		var s: Dictionary = sockets[G.D.ITEMS.find(one)]
		s.m.visible = true; s.glow.visible = true
	Sfx.play3d("clunk", Vector3(G.D.PLAN_WALL.x, 1.3, G.D.PLAN_WALL.z), 0.0)
	P.rumble(0.4, 0.3, 0.12)
	if placed() == 3: power_on(false)
	else: G.say("PLAN · %d/3" % placed())

## Le courant revient : néons qui clignotent puis s'allument, distributeurs, puis la porte secrète.
func power_on(now: bool) -> void:
	if power != 0: return
	power = 1; power_t = 3.0 if now else 0.0
	if not now:
		Sfx.play("power", 0.0)
		G.say("LE COURANT REVIENT…", Color("#8cff5c"))

func drink(s: Dictionary) -> void:
	P.perks.append(s.id)
	match s.id:
		"vital": P.hp_max = 175.0; P.hp = P.hp_max
		"celerite": P.spd_k = 1.25
		"dexterite": P.rel_k = 0.5
		"frenesie": P.rof_k = 1.3
	Sfx.play("drink", -2.0)
	G.say(String(s.name).to_upper(), Color(s.color))

func _serums_lit(on: bool) -> void:
	for s in G.D.SERUMS:
		s.mat.emission_energy_multiplier = 1.0 if on else 0.03
		s.lamp.emission_energy_multiplier = 6.0 if on else 0.0
		s.light.light_energy = 0.9 if on else 0.0

# ------------------------------------------------------------------ chaque image
func tick(dt: float, time: float) -> void:
	for one in G.D.ITEMS:
		var st: Dictionary = it[one.id]
		if st.st != "cachee": continue
		st.m.rotation.y += dt * 0.6
		var k := 0.5 + 0.5 * sin(time * 3.0 + st.sp * 6.0)
		st.light.light_energy = 0.35 + k * 0.5
		st.beam.visible = G.t_on("see")
		st.sp -= dt
		if st.sp <= 0.0:
			st.sp = randf_range(0.5, 1.2)
			G.fx.spark(Vector3(st.at[0] + randf_range(-0.1, 0.1), st.at[1] + 0.15, st.at[2] + randf_range(-0.1, 0.1)), Vector3(randf_range(-0.3, 0.3), randf_range(0.4, 1.0), randf_range(-0.3, 0.3)), randf_range(0.4, 0.8), 0.03, Color(1, 0.85, 0.5), Color(1, 0.5, 0.15), 0.6)
	if power == 1:
		power_t += dt
		var t := power_t
		flick_t -= dt
		if t < 2.4:
			if flick_t <= 0.0:
				flick_t = randf_range(0.05, 0.14)
				G.level.power = 1.0 if (t > 0.5 and randf() < t / 2.4) else randf_range(0.0, 0.15)
				if randf() < 0.4: Sfx.play("relay", -10.0)
		else:
			G.level.power = 1.0
		_serums_lit(G.level.power > 0.5)
		if t >= 2.4 and not lit:
			lit = true; G.say("COURANT RÉTABLI", Color("#8cff5c"))
		if t >= 3.4:
			power = 2; lit = false
			G.level.reveal_secret(SECRET)
			var c := Vector3((SECRET.r[0] + SECRET.r[2]) / 2.0, 1.5, (SECRET.r[1] + SECRET.r[3]) / 2.0)
			Sfx.play3d("wall_slide", c, 4.0)
			P.rumble(1.0, 0.8, 0.6); P.shake = maxf(P.shake, 0.3)
			G.director.spike(1.5, "courant")
			G.say("UN PASSAGE S'OUVRE DANS LE MUR", Color("#ffd84a"))
	# poussière pendant que le pan de mur descend
	if SECRET.reveal >= 0.0 and SECRET.reveal < 1.0:
		_dust_t -= dt
		if _dust_t <= 0.0:
			_dust_t = 0.03
			var r: Array = SECRET.r
			G.fx.smoke(Vector3(r[2] + 0.2, randf_range(0, 3), randf_range(r[1], r[3])), Vector3(randf_range(0.2, 1), randf_range(-0.2, 0.4), randf_range(-0.3, 0.3)), randf_range(1.2, 2.2), 0.4, 1.6, Color(0.45, 0.43, 0.4, 0.5))
	if power == 2:
		for s in G.D.SERUMS:
			s.mat.emission_energy_multiplier = 1.0 + sin(time * 9.0 + s.x) * 0.06

# ------------------------------------------------------------------ mode démo
func give_items() -> void:
	for one in G.D.ITEMS:
		if it[one.id].st == "cachee": pick_item(one.id)

func power_now() -> void:
	give_items(); place_items()

## Démo : courant rétabli et porte secrète ouverte tout de suite.
func open_secret_now() -> void:
	if power < 2:
		give_items()
		for one in carried():
			it[one.id].st = "posee"
			var s: Dictionary = sockets[G.D.ITEMS.find(one)]
			s.m.visible = true; s.glow.visible = true
		power = 2; G.level.power = 1.0
		_serums_lit(true)
		G.level.reveal_secret(SECRET); SECRET.reveal = 1.0; SECRET.patch.visible = false
	if not SECRET.open: G.shop.open_door(SECRET)
