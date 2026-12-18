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
	if e <= 0.0: return Mat.detail(col, metal, rough, 14.0)      # R5 b : vraie surface (relief, rugosité)
	var m := StandardMaterial3D.new()
	m.albedo_color = col; m.metallic = metal; m.roughness = rough
	if e > 0.0:
		m.emission_enabled = true; m.emission = emis; m.emission_energy_multiplier = e
	return m

func _mi(mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new(); m.mesh = mesh; m.material_override = mat; m.position = pos; m.rotation = rot
	return m

func _cyl(r0: float, r1: float, h: float, seg := 16) -> Mesh:
	var c := Bloc.cyl(r1, h, seg, 0.004, r0)
	return c

# ------------------------------------------------------------------ les 3 pièces (modèles faits ici)
func item_model(id: String) -> Node3D:
	var g := Node3D.new()
	if id == "fusible" and Cat.has("butin/fusible"):     # le vrai fusible (Sketchfab), agrandi en fusible haute tension
		var fm := Cat.inst("butin/fusible"); fm.scale = Vector3.ONE * 1.5; g.add_child(fm)
	elif id == "fusible":          # fusible haute tension : céramique, capuchons de laiton, témoin orange
		g.add_child(_mi(_cyl(0.03, 0.03, 0.13), M.ceram, Vector3.ZERO, Vector3(0, 0, PI / 2)))
		for s in [-1, 1]:
			g.add_child(_mi(_cyl(0.035, 0.035, 0.03), M.brass, Vector3(s * 0.075, 0, 0), Vector3(0, 0, PI / 2)))
			g.add_child(_mi(_cyl(0.012, 0.012, 0.03, 8), M.brass, Vector3(s * 0.1, 0, 0), Vector3(0, 0, PI / 2)))
		g.add_child(_mi(_cyl(0.031, 0.031, 0.03), M.glow_o, Vector3.ZERO, Vector3(0, 0, PI / 2)))
		g.position.y = 0.035
	elif id == "lampe":            # 2026 : carte de commande (circuit vert, puces, radiateur, connecteur doré, LED)
		var bx := func(x: float, y: float, z: float) -> Mesh:
			var b := Bloc.box(Vector3(x, y, z)); return b
		g.add_child(_mi(bx.call(0.13, 0.11, 0.006), M.pcb, Vector3(0, 0.067, 0)))
		g.add_child(_mi(bx.call(0.1, 0.012, 0.0065), M.gold, Vector3(0, 0.006, 0)))
		g.add_child(_mi(bx.call(0.038, 0.038, 0.006), M.chip, Vector3(-0.026, 0.078, 0.006)))
		for k in 3:
			g.add_child(_mi(bx.call(0.018, 0.012, 0.004), M.chip, Vector3(0.03, 0.105 - k * 0.022, 0.005)))
		g.add_child(_mi(bx.call(0.04, 0.03, 0.004), M.alu, Vector3(0.03, 0.035, 0.005)))
		for k in 5:
			g.add_child(_mi(bx.call(0.004, 0.03, 0.012), M.alu, Vector3(0.014 + k * 0.008, 0.035, 0.012)))
		for k in 3:
			g.add_child(_mi(_cyl(0.006, 0.006, 0.016, 10), M.cap, Vector3(-0.05 + k * 0.016, 0.03, 0.011), Vector3(PI / 2, 0, 0)))
		g.add_child(_mi(bx.call(0.006, 0.004, 0.004), M.glow_g, Vector3(-0.054, 0.112, 0.005)))
		g.add_child(_mi(bx.call(0.006, 0.004, 0.004), M.glow_b, Vector3(-0.044, 0.112, 0.005)))
	else:                          # 2026 : batterie de secours au lithium (boîtier, bande jaune, bornes, jauge à LED)
		var bx := func(x: float, y: float, z: float) -> Mesh:
			var b := Bloc.box(Vector3(x, y, z)); return b
		g.add_child(_mi(bx.call(0.1, 0.12, 0.062), M.case, Vector3(0, 0.06, 0)))
		g.add_child(_mi(bx.call(0.102, 0.03, 0.064), M.label, Vector3(0, 0.082, 0)))
		g.add_child(_mi(bx.call(0.104, 0.008, 0.066), M.chip, Vector3(0, 0.004, 0)))
		g.add_child(_mi(_cyl(0.008, 0.008, 0.012, 10), M.red, Vector3(-0.028, 0.126, 0)))
		g.add_child(_mi(_cyl(0.008, 0.008, 0.012, 10), M.chip, Vector3(0.028, 0.126, 0)))
		g.add_child(_mi(bx.call(0.05, 0.008, 0.016), M.chip, Vector3(0, 0.124, 0)))
		for k in 4:
			g.add_child(_mi(bx.call(0.014, 0.008, 0.004), M.glow_g if k < 3 else M.chip, Vector3(-0.024 + k * 0.016, 0.04, 0.032)))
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
	M.glow_g = _mat(Color("#36ff7a"), 0.0, 0.4, Color("#36ff7a"), 7.0)
	M.pcb = _mat(Color("#1d5a37"), 0.0, 0.42)
	M.gold = _mat(Color("#d9b24a"), 1.0, 0.25)
	M.chip = _mat(Color("#141516"), 0.0, 0.35)
	M.alu = _mat(Color("#b9bec4"), 1.0, 0.38)
	M.cap = _mat(Color("#2c3e8f"), 0.2, 0.3)
	M.case = _mat(Color("#2a2d31"), 0.1, 0.5)
	M.label = _mat(Color("#f2b705"), 0.0, 0.45)
	M.red = _mat(Color("#c8231d"), 0.1, 0.4)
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
	pm.albedo_texture = tex; pm.roughness = 0.32      # plastifié : un reflet doux
	pm.emission_enabled = true; pm.emission_texture = tex; pm.emission_energy_multiplier = 0.05
	var q := QuadMesh.new(); q.size = Vector2(PW.w, PW.h)
	G.level.add_child(_mi(q, pm, Vector3(PW.x, PW.y, PW.z + 0.045)))
	var fr = G.level.plate(PW.w + 0.2, PW.h + 0.2, 0.05, G.level.MAT.dark); fr.position = Vector3(PW.x, PW.y, PW.z + 0.01)
	G.level.add_child(fr)
	# un projecteur au-dessus du plan
	var sp := SpotLight3D.new()
	sp.light_color = Color(1.0, 0.93, 0.84); sp.light_energy = 1.2; sp.spot_range = 6.0; sp.spot_angle = 50.0
	sp.position = Vector3(PW.x, PW.y + PW.h / 2.0 + 0.5, PW.z + 1.4); sp.rotation = Vector3(-1.1, 0, 0)
	sp.shadow_enabled = true
	G.level.add_child(sp)
	for i in 3:
		var one: Dictionary = G.D.ITEMS[i]
		var g := Node3D.new(); g.position = Vector3(PW.x + SOCK[i], SOCK_Y, PW.z + 0.075)
		G.level.add_child(g)
		var tr := Bloc.torus(0.19, 0.25, 32, 10)
		g.add_child(_mi(tr, M.brass, Vector3.ZERO, Vector3(PI / 2, 0, 0)))
		var hole := _mi(_cyl(0.2, 0.2, 0.02, 32), _mat(Color(0.02, 0.02, 0.02), 0.0, 1.0), Vector3(0, 0, -0.01), Vector3(PI / 2, 0, 0))
		g.add_child(hole)
		var gm := _mat(Color(0.55, 1.0, 0.36), 0.0, 1.0, Color(0.55, 1.0, 0.36), 0.0)
		var glow := _mi(_cyl(0.2, 0.2, 0.002, 32), gm, Vector3(0, 0, 0.003), Vector3(PI / 2, 0, 0))
		glow.visible = false
		g.add_child(glow)
		var m := item_model(one.id)
		m.scale = Vector3.ONE * 1.9
		m.position = Vector3(0, -0.07 if one.id == "fusible" else -0.12, 0.12)
		m.visible = false
		g.add_child(m)
		sockets.append({"g": g, "m": m, "glow": glow})
	for s in G.D.SERUMS: build_serum(s)

func _draw_plan(c: CanvasItem, W: int, H: int) -> void:
	# 2026 : panneau plastifié « plan d'intervention » (comme les plans d'évacuation des bâtiments d'aujourd'hui)
	var PW: Dictionary = G.D.PLAN_WALL
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	var navy := Color("#13315c")
	var line := Color("#23303e")
	c.draw_rect(Rect2(0, 0, W, H), Color("#bcc3ca"))
	for i in 40:        # un peu de poussière et de traces de doigts : pas tout neuf
		Paint.blot(c, rng.randf_range(0, W), rng.randf_range(0, H), rng.randf_range(30, 140), Color(0.35, 0.36, 0.38, 0.05))
	c.draw_rect(Rect2(0, 0, W, 108), navy)
	c.draw_rect(Rect2(0, 108, W, 6), Color("#f2b705"))
	Paint.text_l(c, "inter_k", 40, 40, 62, "PLAN D'INTERVENTION · SECTEUR C", Color.WHITE)
	Paint.text_l(c, "inter", 20, 40, 94, "Remettre les 3 pièces dans l'armoire électrique pour rendre le courant au secteur C.", Color("#c9d6ea"))
	# pictogramme « danger électrique »
	var tx := W - 78.0
	c.draw_colored_polygon(PackedVector2Array([Vector2(tx, 14), Vector2(tx + 50, 96), Vector2(tx - 50, 96)]), Color("#111111"))
	c.draw_colored_polygon(PackedVector2Array([Vector2(tx, 26), Vector2(tx + 40, 90), Vector2(tx - 40, 90)]), Color("#f2b705"))
	c.draw_colored_polygon(PackedVector2Array([Vector2(tx + 5, 40), Vector2(tx - 12, 68), Vector2(tx, 68), Vector2(tx - 6, 86),
		Vector2(tx + 13, 58), Vector2(tx + 1, 58)]), Color("#111111"))
	# le plan, vu de dessus
	var bx := {"x0": -9.0, "z0": -70.0, "x1": 66.0, "z1": 17.0}   # le complexe seul (BOUNDS comprend aussi la ville de l'acte 2)
	var k2: float = 232.0 / (bx.z1 - bx.z0)
	var mx: float = W / 2.0 - (bx.x1 - bx.x0) * k2 / 2.0
	var my := 124.0
	var xy := func(x: float, z: float) -> Vector2: return Vector2(mx + (x - bx.x0) * k2, my + (z - bx.z0) * k2)
	for r in G.D.ROOMS:
		if r.zone == "forte" or r.r[0] < bx.x0 or r.r[2] > bx.x1 or r.r[1] < bx.z0 or r.r[3] > bx.z1: continue
		var a: Vector2 = xy.call(r.r[0], r.r[1])
		var b: Vector2 = xy.call(r.r[2], r.r[3])
		c.draw_rect(Rect2(a, b - a), Color("#9fabb8"))
	for r in G.D.ROOMS:
		if r.zone == "forte" or r.r[0] < bx.x0 or r.r[2] > bx.x1 or r.r[1] < bx.z0 or r.r[3] > bx.z1: continue
		var a: Vector2 = xy.call(r.r[0], r.r[1])
		var b: Vector2 = xy.call(r.r[2], r.r[3])
		c.draw_rect(Rect2(a, b - a), line, false, 4.0)
	# l'itinéraire depuis le sas, et « vous êtes ici »
	var pts := [[9, 11], [9, -1], [9, -23.5], [34.5, -23.5], [46, -30], [48, -39], [48, -47], [56, -47], [56, -56], [54, -62]]
	var org := Color("#e8590c")
	for i in pts.size() - 1:
		c.draw_dashed_line(xy.call(pts[i][0], pts[i][1]), xy.call(pts[i + 1][0], pts[i + 1][1]), org, 6.0, 10.0)
	var here: Vector2 = xy.call(54, -62)
	c.draw_circle(here, 11.0, Color.WHITE)
	c.draw_circle(here, 8.0, Color("#d0021b"))
	var ent: Vector2 = xy.call(9, 11)
	c.draw_rect(Rect2(ent - Vector2(11, 11), Vector2(22, 22)), Color("#1e9e4a"))
	c.draw_colored_polygon(PackedVector2Array([ent + Vector2(-6, 0), ent + Vector2(4, -7), ent + Vector2(4, 7)]), Color.WHITE)
	# à gauche : les 3 pièces ; à droite : la légende
	Paint.text_l(c, "inter_k", 22, 40, 160, "PIÈCES MANQUANTES", navy)
	for i in 3:
		var y := 196.0 + i * 38.0
		c.draw_circle(Vector2(54, y - 7), 14.0, navy)
		Paint.text(c, "inter_b", 18, 54, y, str(i + 1), Color.WHITE)
		Paint.text_l(c, "inter_s", 21, 80, y, String(G.D.ITEMS[i].name), Color("#1d2733"))
	Paint.text_l(c, "inter", 17, 40, 322, "Pièces de rechange : magasin, couloirs, culs-de-sac.", Color("#55606c"))
	var lx := W - 400.0
	Paint.text_l(c, "inter_k", 22, lx, 160, "LÉGENDE", navy)
	c.draw_circle(Vector2(lx + 14, 190), 11.0, Color.WHITE); c.draw_circle(Vector2(lx + 14, 190), 8.0, Color("#d0021b"))
	Paint.text_l(c, "inter_s", 20, lx + 36, 197, "Vous êtes ici", Color("#1d2733"))
	c.draw_dashed_line(Vector2(lx, 228), Vector2(lx + 28, 228), org, 4.0, 9.0)
	Paint.text_l(c, "inter_s", 20, lx + 36, 235, "Itinéraire depuis le sas", Color("#1d2733"))
	c.draw_rect(Rect2(lx + 3, 255, 22, 22), Color("#1e9e4a"))
	Paint.text_l(c, "inter_s", 20, lx + 36, 273, "Entrée du complexe", Color("#1d2733"))
	Paint.text_l(c, "inter", 15, lx, 322, "Réf. ZB-C-07 · mis à jour le 02/03/2026", Color("#7a858f"))
	# les 3 emplacements : anneau, numéro, nom
	for i in 3:
		var sx: float = W / 2.0 + SOCK[i] / PW.w * W
		var sy: float = (PW.y + PW.h / 2.0 - SOCK_Y) / PW.h * H
		c.draw_arc(Vector2(sx, sy), 68, 0, TAU, 48, navy, 4.0)
		c.draw_arc(Vector2(sx, sy), 76, 0, TAU, 48, Color("#f2b705"), 3.0)
		c.draw_circle(Vector2(sx - 66, sy - 62), 16.0, navy)
		Paint.text(c, "inter_b", 20, sx - 66, sy - 55, str(i + 1), Color.WHITE)
		Paint.text(c, "inter_b", 22, sx, sy + 110, String(G.D.ITEMS[i].name).to_upper(), navy)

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
	Paint.text(c, "bebas", 42, 128, 452, G.money(s.cost), Color("#ffd84a"))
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
		return {"text": func(): return k + "  Boire · " + s.name + " " + EM + "[lb]%s[rb][/color] · " % G.money(s.cost) + s.what + ((" " + NO + "· pas assez[/color]") if P.points < s.cost else ""),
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
