extends Node
## Salle forte : la caisse mystère. On paie, le couvercle se lève, les armes défilent, puis une arme sort au hasard
## (BOX_POOL) ; quelques secondes pour la prendre. Le Souffleur y est rare. Même comportement que src/game/mystery.js.

const ROLL := 3.8
const OFFER := 9.0
var st := "idle"
var t := 0.0
var gun := ""
var cur := ""
var swap_t := 0.0
var lid: Node3D
var glow_m: StandardMaterial3D
var beam_m: StandardMaterial3D
var holder: Node3D
var light: OmniLight3D
var shows := {}
var P

func _ready() -> void:
	P = G.player

# ------------------------------------------------------------------ Le Souffleur (modèle de l'arme, fait ici)
func make_souffleur() -> Node3D:
	var iron := _m(Color("#3a3d40"), 1.0, 0.42)
	var brass := _m(Color("#b58b3c"), 1.0, 0.3)
	var copper := _m(Color("#c0653a"), 1.0, 0.32)
	var wood := _m(Color("#5b3a22"), 0.0, 0.6)
	var dark := _m(Color("#111214"), 0.0, 0.8); dark.cull_mode = BaseMaterial3D.CULL_DISABLED
	var glow := _m(Color("#0a2a33"), 0.0, 0.3); glow.emission_enabled = true; glow.emission = Color("#6fe3ff"); glow.emission_energy_multiplier = 3.0
	var root := Node3D.new()
	var g := Node3D.new(); g.name = "gun_souffleur_root"; g.scale = Vector3.ONE * 0.72
	root.add_child(g)
	var X := Vector3(PI / 2, 0, 0)
	# réservoir principal, cerclé de laiton
	_add(g, _zc(0.052, 0.052, 0.3), iron, Vector3(0, 0.03, 0.02), X)
	for zz in [-0.1, 0.0, 0.1]: _add(g, _zc(0.056, 0.056, 0.018), brass, Vector3(0, 0.03, zz), X)
	_add(g, _zc(0.03, 0.03, 0.04), brass, Vector3(0, 0.03, 0.18), X)
	# bouteille sous le réservoir, tuyau de cuivre
	_add(g, _zc(0.03, 0.03, 0.22), copper, Vector3(0, -0.045, -0.02), X)
	var tb := Bloc.torus(0.052, 0.068, 24, 8)
	_add(g, tb, copper, Vector3(0.03, 0.0, -0.13), Vector3(0, 0, PI / 2))
	# carter de la turbine et ailettes
	_add(g, _zc(0.074, 0.074, 0.09, 28), brass, Vector3(0, 0.03, -0.18), X)
	for i in 10:
		var a := i / 10.0 * TAU
		var fb := Bloc.box(Vector3(0.008, 0.035, 0.08))
		_add(g, fb, iron, Vector3(cos(a) * 0.083, 0.03 + sin(a) * 0.083, -0.18), Vector3(0, 0, a))
	# pavillon (le gros cône qui souffle), bord de laiton, intérieur sombre
	_add(g, _zc(0.1, 0.062, 0.32, 28, true), iron, Vector3(0, 0.03, -0.38), Vector3(-PI / 2, 0, 0))
	_add(g, _zc(0.096, 0.058, 0.31, 28, true), dark, Vector3(0, 0.03, -0.38), Vector3(-PI / 2, 0, 0))
	var rim := Bloc.torus(0.089, 0.111, 32, 10)
	_add(g, rim, brass, Vector3(0, 0.03, -0.54), X)
	_add(g, _zc(0.062, 0.062, 0.004, 20), glow, Vector3(0, 0.03, -0.23), X, "glow_fan")
	# manomètre (cadran qui luit) et voyants
	_add(g, _zc(0.026, 0.026, 0.02), brass, Vector3(-0.05, 0.085, 0.06), Vector3(0, 0, PI / 2))
	_add(g, _zc(0.021, 0.021, 0.003), glow, Vector3(-0.061, 0.085, 0.06), Vector3(0, 0, PI / 2), "glow_gauge")
	for s in [-1, 1]:
		var vb := Bloc.box(Vector3(0.004, 0.012, 0.16))
		_add(g, vb, glow, Vector3(s * 0.053, 0.03, 0.02), Vector3.ZERO, "glow_vent")
	# poignées (bois), crosse, mire haute
	var gb := Bloc.box(Vector3(0.034, 0.12, 0.05))
	_add(g, gb, wood, Vector3(0, -0.075, 0.13), Vector3(0.35, 0, 0))
	var sb := Bloc.box(Vector3(0.04, 0.07, 0.14))
	_add(g, sb, wood, Vector3(0, 0.0, 0.26))
	_add(g, _zc(0.016, 0.016, 0.1, 10), wood, Vector3(0, -0.075, -0.1))
	var m1 := Bloc.box(Vector3(0.012, 0.13, 0.012))
	_add(g, m1, iron, Vector3(0, 0.14, 0.06))
	var m2 := Bloc.box(Vector3(0.012, 0.03, 0.012))
	_add(g, m2, iron, Vector3(0, 0.18, -0.52))
	# repères pour les mains et la visée (comme dans les modèles Blender)
	for a in [["muzzle", 0, 0.03, -0.56], ["sight", 0, 0.205, 0.06], ["front", 0, 0.2, -0.52], ["rh", 0, -0.055, 0.12], ["lh", 0, -0.06, -0.1]]:
		var o := Node3D.new(); o.name = a[0]; o.position = Vector3(a[1], a[2], a[3]); g.add_child(o)
	return root

func _zc(r0: float, r1: float, h: float, seg := 20, open := false) -> Mesh:
	if not open: return Bloc.cyl(r1, h, seg, 0.004, r0)          # R5 b : pièce taillée (scripts/bloc.gd)
	var c := CylinderMesh.new(); c.top_radius = r0; c.bottom_radius = r1; c.height = h; c.radial_segments = seg; c.rings = 1
	c.cap_top = false; c.cap_bottom = false
	return c

func _add(g: Node3D, mesh: Mesh, mat: Material, p: Vector3, r := Vector3.ZERO, nm := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = mat; mi.position = p; mi.rotation = r
	if nm != "": mi.name = nm
	g.add_child(mi)
	return mi

func _part(g: Node3D, w: float, h: float, d: float, p: Vector3, m: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = G.level.plate(w, h, d, m); mi.position = p; g.add_child(mi)
	return mi

func _m(col: Color, metal: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = col; m.metallic = metal; m.roughness = rough
	return m

# ------------------------------------------------------------------ la caisse
func build() -> void:
	var B: Dictionary = G.D.BOX
	var g := Node3D.new(); g.position = Vector3(B.x, 0, B.z)
	G.level.add_child(g)
	var mat: StandardMaterial3D = G.level.MAT.painted.duplicate()
	mat.albedo_color = Color("#6f7a52")
	var W := 1.7
	var H := 0.72
	var D := 0.8
	var th := 0.05
	if Cat.has("butin/caisse_mystere"):
		_build_real(g, mat)
		return
	_part(g, W, th, D, Vector3(0, th / 2, 0), mat)
	_part(g, W, H, th, Vector3(0, H / 2, D / 2 - th / 2), mat)
	_part(g, W, H, th, Vector3(0, H / 2, -D / 2 + th / 2), mat)
	_part(g, th, H, D, Vector3(-W / 2 + th / 2, H / 2, 0), mat)
	_part(g, th, H, D, Vector3(W / 2 - th / 2, H / 2, 0), mat)
	for x in [-0.6, 0.0, 0.6]:
		_part(g, 0.06, H + 0.02, D + 0.02, Vector3(x, H / 2, 0), G.level.MAT.dark)
	# pochoir sur la face avant
	var tx := Paint.make(512, 200, _draw_stencil)
	var sm := StandardMaterial3D.new()
	sm.albedo_texture = tx; sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; sm.roughness = 0.8
	sm.emission_enabled = true; sm.emission_texture = tx; sm.emission_energy_multiplier = 0.25
	var q := QuadMesh.new(); q.size = Vector2(1.0, 0.39)
	var st_mi := MeshInstance3D.new(); st_mi.mesh = q; st_mi.material_override = sm; st_mi.position = Vector3(0, 0.38, D / 2 + 0.004)
	g.add_child(st_mi)
	# lueur à l'intérieur, lumière, couvercle à charnière (côté mur)
	glow_m = StandardMaterial3D.new()
	glow_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; glow_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow_m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; glow_m.albedo_color = Color(0.5, 0.85, 1.0, 0.25)
	var gq := QuadMesh.new(); gq.size = Vector2(W - 0.12, D - 0.12); gq.orientation = PlaneMesh.FACE_Y
	var gmi := MeshInstance3D.new(); gmi.mesh = gq; gmi.material_override = glow_m; gmi.position.y = H - 0.1
	gmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(gmi)
	light = OmniLight3D.new()
	light.light_color = Color(0.5, 0.85, 1.0); light.light_energy = 0.4; light.omni_range = 4.0; light.position.y = H + 0.3
	light.shadow_enabled = true
	g.add_child(light)
	lid = Node3D.new(); lid.position = Vector3(0, H, -D / 2)
	g.add_child(lid)
	var lm: MeshInstance3D = G.level.plate(W + 0.04, 0.05, D + 0.04, mat); lm.position = Vector3(0, 0.025, D / 2)
	lid.add_child(lm)
	var lq := QuadMesh.new(); lq.size = Vector2(0.9, 0.35); lq.orientation = PlaneMesh.FACE_Y
	var lst := MeshInstance3D.new(); lst.mesh = lq; lst.material_override = sm; lst.position = Vector3(0, 0.052, D / 2)
	lid.add_child(lst)
	beam_m = StandardMaterial3D.new()
	beam_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; beam_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; beam_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam_m.albedo_color = Color(0.5, 0.85, 1.0, 0.0)
	var bm := CylinderMesh.new(); bm.top_radius = 0.7; bm.bottom_radius = 0.5; bm.height = 3.0; bm.cap_top = false; bm.cap_bottom = false; bm.radial_segments = 24
	var bmi := MeshInstance3D.new(); bmi.mesh = bm; bmi.material_override = beam_m; bmi.position.y = H + 1.5
	bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(bmi)
	holder = Node3D.new(); holder.position.y = H
	g.add_child(holder)
	_fill_holder()

## Les armes qui défilent au-dessus de la caisse (cachées jusqu'au tirage).
func _fill_holder() -> void:
	for e in G.D.BOX_POOL:
		var m: Dictionary = G.weapons.gun_instance(e[0], false)
		m.g.rotation.y = PI / 2; m.g.scale = Vector3.ONE * 1.25; m.g.visible = false
		holder.add_child(m.g)
		shows[e[0]] = m.g

## La vraie caisse d'armes de l'armée (Sketchfab), longue de 1,7 m : le couvercle est découpé du modèle (triangles
## au-dessus de la feuillure) et tourne sur sa charnière arrière ; pochoir sur la face avant, lueur dedans.
func _build_real(g: Node3D, _mat: Material) -> void:
	var k := 1.7 / 1.2
	var seam := 0.245                                  # hauteur de la feuillure dans le modèle
	var W := 1.7; var D := 0.445 * k; var H := seam * k
	var m := Cat.inst("butin/caisse_mystere")
	var body := Node3D.new(); body.rotation.y = PI / 2; body.scale = Vector3.ONE * k; g.add_child(body)
	lid = Node3D.new(); lid.position = Vector3(0, H, -D / 2); g.add_child(lid)
	var lid_in := Node3D.new(); lid_in.transform = lid.transform.affine_inverse() * body.transform; lid.add_child(lid_in)
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var rel := Transform3D()
		var n: Node = mi
		while n != m:
			rel = (n as Node3D).transform * rel
			n = n.get_parent()
		var parts := _split((mi as MeshInstance3D).mesh, rel, seam)
		for j in 2:
			if parts[j] == null: continue
			var o := MeshInstance3D.new(); o.mesh = parts[j]; o.transform = rel
			o.material_override = (mi as MeshInstance3D).material_override
			(body if j == 0 else lid_in).add_child(o)
	m.free()
	# dedans : un fond sombre juste sous la feuillure (le modèle est creux), la lueur, la lumière
	var inner := StandardMaterial3D.new(); inner.albedo_color = Color(0.05, 0.06, 0.05); inner.roughness = 0.9
	_part(g, W - 0.1, 0.02, D - 0.1, Vector3(0, H - 0.04, 0), inner)
	# pochoir sur la face avant
	var tx := Paint.make(512, 200, _draw_stencil)
	var sm := StandardMaterial3D.new()
	sm.albedo_texture = tx; sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; sm.roughness = 0.8
	sm.emission_enabled = true; sm.emission_texture = tx; sm.emission_energy_multiplier = 0.25
	var q := QuadMesh.new(); q.size = Vector2(0.72, 0.28)
	var st_mi := MeshInstance3D.new(); st_mi.mesh = q; st_mi.material_override = sm; st_mi.position = Vector3(0, H * 0.5, D / 2 + 0.012)
	g.add_child(st_mi)
	glow_m = StandardMaterial3D.new()
	glow_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; glow_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow_m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; glow_m.albedo_color = Color(0.5, 0.85, 1.0, 0.25)
	var gq := QuadMesh.new(); gq.size = Vector2(W - 0.14, D - 0.14); gq.orientation = PlaneMesh.FACE_Y
	var gmi := MeshInstance3D.new(); gmi.mesh = gq; gmi.material_override = glow_m; gmi.position.y = H - 0.025
	gmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(gmi)
	light = OmniLight3D.new()
	light.light_color = Color(0.5, 0.85, 1.0); light.light_energy = 0.4; light.omni_range = 4.0; light.position.y = H + 0.3
	light.shadow_enabled = true
	g.add_child(light)
	beam_m = StandardMaterial3D.new()
	beam_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; beam_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; beam_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam_m.albedo_color = Color(0.5, 0.85, 1.0, 0.0)
	var bm := CylinderMesh.new(); bm.top_radius = 0.7; bm.bottom_radius = 0.5; bm.height = 3.0; bm.cap_top = false; bm.cap_bottom = false; bm.radial_segments = 24
	var bmi := MeshInstance3D.new(); bmi.mesh = bm; bmi.material_override = beam_m; bmi.position.y = H + 1.5
	bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(bmi)
	holder = Node3D.new(); holder.position.y = 0.72
	g.add_child(holder)
	_fill_holder()

## Coupe un maillage en deux selon la hauteur (dans le repère « xf ») du centre de chaque triangle : [dessous, dessus].
func _split(mesh: Mesh, xf: Transform3D, y: float) -> Array:
	var out := [ArrayMesh.new(), ArrayMesh.new()]
	var has := [false, false]
	for si in mesh.get_surface_count():
		var arr: Array = mesh.surface_get_arrays(si)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		if idx.is_empty():
			idx.resize(v.size())
			for i in v.size(): idx[i] = i
		var parts := [PackedInt32Array(), PackedInt32Array()]
		for t in range(0, idx.size(), 3):
			var c: Vector3 = xf * ((v[idx[t]] + v[idx[t + 1]] + v[idx[t + 2]]) / 3.0)
			var j := 1 if c.y > y else 0
			parts[j].append(idx[t]); parts[j].append(idx[t + 1]); parts[j].append(idx[t + 2])
		for j in 2:
			if parts[j].is_empty(): continue
			var a2 := arr.duplicate()
			a2[Mesh.ARRAY_INDEX] = parts[j]
			out[j].add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a2)
			var sm: Material = mesh.surface_get_material(si)
			if sm: out[j].surface_set_material(out[j].get_surface_count() - 1, sm)
			has[j] = true
	return [out[0] if has[0] else null, out[1] if has[1] else null]

func _draw_stencil(c: CanvasItem) -> void:
	var col := Color(0.9, 0.88, 0.78, 0.85)
	Paint.text(c, "bebas", 70, 256, 80, "? ? ?", col)
	Paint.text(c, "bebas", 52, 256, 136, "CAISSE MYSTÈRE", col)
	Paint.text(c, "bebas", 40, 256, 182, G.money(G.D.BOX_COST), Color(1.0, 0.85, 0.29, 0.9))

func reset() -> void:
	st = "idle"; t = 0.0; gun = ""; show("")
	lid.rotation.x = 0.0; holder.position.y = 0.72

func show(id: String) -> void:
	if cur != "": shows[cur].visible = false
	cur = id
	if id != "": shows[id].visible = true

func roll() -> String:
	var tot := 0.0
	for e in G.D.BOX_POOL: tot += e[1]
	for k in 12:
		var u := randf() * tot
		var id: String = G.D.BOX_POOL[0][0]
		for e in G.D.BOX_POOL:
			u -= e[1]
			if u < 0.0:
				id = e[0]; break
		var own := false
		for g in P.guns:
			if g.id == id: own = true
		if not own: return id
	return "m134"

func interact() -> Variant:
	var B: Dictionary = G.D.BOX
	if Vector2(P.x - B.x, P.z - (B.z + 1.1)).length() > 1.9: return null
	var k = G.shop.key()
	if st == "idle":
		return {"text": func(): return k + "  Caisse mystère · arme au hasard [color=#ffd84a][lb]%s[rb][/color]" % G.money(G.D.BOX_COST) + (" [color=#ff7060]· pas assez[/color]" if P.points < G.D.BOX_COST else ""),
			"use": _buy}
	if st == "offer":
		return {"text": func(): return k + "  Prendre · " + G.WEAPONS[gun].name, "use": _take}
	return null

func _buy() -> void:
	if not G.shop.pay(G.D.BOX_COST): return
	st = "roll"; t = 0.0; gun = roll(); swap_t = 0.0
	Sfx.play3d("box", Vector3(G.D.BOX.x, 1.0, G.D.BOX.z), 2.0)
	G.box_roll.emit()

func _take() -> void:
	G.weapons.take_gun(gun)
	Sfx.play("buy", -4.0)
	if gun == "souffleur": G.say("LE SOUFFLEUR !", Color("#6fe3ff"))
	st = "close"; t = 0.0; show("")

func tick(dt: float, time: float) -> void:
	t += dt
	var op := st == "roll" or st == "offer"
	lid.rotation.x = clampf(lid.rotation.x + (-dt * 4.0 if op else dt * 3.0), -1.85, 0.0)
	var ga := 0.55 + sin(time * 12.0) * 0.15 if op else 0.18 + sin(time * 2.0) * 0.06
	glow_m.albedo_color.a = ga
	light.light_energy = ga * (4.0 if op else 1.5)
	beam_m.albedo_color.a = clampf(beam_m.albedo_color.a + (dt * 0.6 if op else -dt * 0.8), 0.0, 0.22 if st == "roll" else 0.1)
	if st == "roll":
		swap_t -= dt
		if swap_t <= 0.0:
			swap_t = 0.06 + pow(t / ROLL, 2.0) * 0.35
			var id := cur
			while id == cur:
				id = G.D.BOX_POOL.pick_random()[0]
			show(id)
		holder.position.y = 0.72 + minf(1.0, t) * 0.55
		holder.rotation.y = 0.0
		if t >= ROLL:
			st = "offer"; t = 0.0; show(gun)
			P.rumble(0.4, 0.4, 0.15)
			for i in 30:
				G.fx.spark(Vector3(G.D.BOX.x, 1.3, G.D.BOX.z), Vector3(randf_range(-2, 2), randf_range(0, 3), randf_range(-2, 2)), randf_range(0.4, 0.8), 0.05, Color(0.6, 0.95, 1), Color(0.3, 0.6, 1), 4.0)
	elif st == "offer":
		var sink := clampf((t - OFFER * 0.6) / (OFFER * 0.4), 0.0, 1.0)
		holder.position.y = 1.27 + sin(time * 2.4) * 0.03 - sink * 0.6
		holder.rotation.y = sin(time * 0.9) * 0.35
		if t >= OFFER:
			st = "close"; t = 0.0; show("")
	elif st == "close" and t > 0.8:
		st = "idle"; holder.position.y = 0.72
