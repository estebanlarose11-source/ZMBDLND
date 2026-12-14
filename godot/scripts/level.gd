extends Node3D
## Le décor du complexe, construit à partir du plan (data/game.json ← src/world/layout.js) : sols, murs, plafonds,
## néons (vraies lumières, ombres pour les plus proches), portes blindées, obstacles, brèches, tuyaux et accessoires.

const PH := "res://assets/ph/"
var rng := RandomNumberGenerator.new()
var MAT := {}
var LAMPS: Array = []          # { pos, along, red, broken, flick, pw, col, I, off_col, off_I, light, tubes, on }
var power := 0.0               # courant du secteur C : 0 coupé (veilleuses rouges), 1 rétabli
var _power_was := -1.0
var _pool_t := 0.0
var shadow_lights := 8         # nombre de néons avec ombres (réglé par la qualité)
var light_range_k := 1.0
var _props := {}               # modèles Poly Haven déjà chargés

# ------------------------------------------------------------------ matériaux
func tex(name: String) -> Texture2D:
	var p := PH + "tex/" + name + ".jpg"
	return load(p) if ResourceLoader.exists(p) else null

func pbr(name: String, o := {}) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex(name + "_diff")
	var n := tex(name + "_nor")
	if n:
		m.normal_enabled = true
		m.normal_texture = n
		m.normal_scale = o.get("ns", 1.0)
	var arm := tex(name + "_arm")
	if arm:
		m.ao_enabled = true
		m.ao_texture = arm
		m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.ao_light_affect = 0.6
		m.roughness_texture = arm
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.roughness = o.get("rough", 1.0)
		if o.get("metal", 0.0) > 0.0:
			m.metallic_texture = arm
			m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
			m.metallic = 1.0
	else:
		m.roughness = o.get("rough", 0.9)
		m.metallic = o.get("metal", 0.0)
	if o.has("color"):
		m.albedo_color = Color(o.color)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if o.get("vcol", false):
		m.vertex_color_use_as_albedo = true
	if o.has("uv"):
		m.uv1_scale = Vector3(o.uv, o.uv, o.uv)
	return m

func make_materials() -> void:
	MAT.f_sas = pbr("concrete_floor_worn_001", {"vcol": true, "color": "#9a9a98"})
	MAT.f_gal = pbr("damaged_concrete_floor", {"vcol": true, "color": "#a8a8a4"})
	MAT.f_labo = pbr("floor_tiles_06", {"vcol": true})
	MAT.f_hangar = pbr("hangar_concrete_floor", {"vcol": true, "color": "#c4c6c8"})
	MAT.f_c = pbr("garage_floor", {"vcol": true, "color": "#9c9c98"})
	MAT.wall = pbr("concrete_wall_006", {"vcol": true, "color": "#d8d6cc"})
	MAT.wall_block = pbr("concrete_block_wall", {"vcol": true, "color": "#cfcac0"})
	MAT.low = pbr("green_metal_rust", {"vcol": true, "metal": 1.0, "color": "#c6ccc2"})
	MAT.low_tiles = pbr("dirty_tiles", {"vcol": true})
	MAT.ceil = pbr("concrete_slab_wall", {"vcol": true, "color": "#9a9a96"})
	MAT.trim = pbr("metal_plate", {"metal": 1.0, "color": "#6d7472"})
	MAT.door = pbr("painted_metal_shutter", {"metal": 1.0, "color": "#b8b09a"})
	MAT.metal = pbr("metal_plate", {"metal": 1.0, "color": "#a4aaaa"})
	MAT.dark = pbr("metal_plate", {"metal": 1.0, "color": "#4c5256"})
	MAT.painted = pbr("blue_metal_plate", {"metal": 1.0, "color": "#7f9488"})
	MAT.grate = pbr("rusty_metal_grid", {"metal": 1.0})
	MAT.rubble = pbr("concrete_debris")
	MAT.rubble2 = pbr("concrete_wall_006", {"color": "#8c8a84"})
	for k in MAT:
		MAT[k].resource_name = k
	var hole := StandardMaterial3D.new()
	hole.albedo_color = Color(0.01, 0.01, 0.01)
	hole.roughness = 1.0
	MAT.hole = hole
	MAT.stripes = StandardMaterial3D.new()
	MAT.stripes.albedo_texture = stripes_tex()
	MAT.stripes.roughness = 0.7
	MAT.stripes.metallic = 0.3
	MAT.stripes.uv1_triplanar = true
	MAT.stripes.uv1_scale = Vector3(1.4, 1.4, 1.4)

func stripes_tex() -> ImageTexture:
	var img := Image.create(128, 128, true, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var k := ((x + y) / 32) % 2
			var c := Color("#d6a51e") if k == 0 else Color("#141414")
			c = c.darkened(randf() * 0.15)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

# ------------------------------------------------------------------ construction
func build() -> void:
	rng.seed = 4242
	make_materials()
	place_lamps()
	build_shell()
	build_lamps()
	build_doors()
	build_obstacles()
	build_spawns_and_pipes()
	build_dressing()

func room_at(x: float, z: float) -> Variant:
	for r in G.D.ROOMS:
		if x >= r.r[0] and x < r.r[2] and z >= r.r[1] and z < r.r[3]:
			return r
	return null

# néons : même placement que le jeu web (écart par pièce, part de rouges et de cassés)
func place_lamps() -> void:
	var n_pw := 0
	for room in G.D.ROOMS:
		if room.lamps == null:
			continue
		var r: Array = room.r
		var sp: float = room.lamps.sp
		var w: float = r[2] - r[0]
		var d: float = r[3] - r[1]
		var nx := maxi(1, roundi(w / sp))
		var nz := maxi(1, roundi(d / sp))
		for a in nx:
			for b in nz:
				var x: float = r[0] + (a + 0.5) * w / nx
				var z: float = r[1] + (b + 0.5) * d / nz
				if Grid.solid[Grid.cell_at(x, z)] >= Grid.WALL:
					continue
				var u := rng.randf()
				var broken: bool = u < room.lamps.broken
				var red: bool = not broken and rng.randf() < room.lamps.red
				var l := {"pos": Vector3(x, room.ceil - 0.06, z), "along": "x" if w >= d else "z", "broken": broken, "red": red,
					"flick": not broken and rng.randf() < 0.18, "col": Color(1.0, 0.16, 0.08) if red else Color(0.86, 0.93, 1.0),
					"I": 0.0 if broken else (1.0 if red else 1.0), "pw": false, "on": 1.0, "zone": room.zone}
				if room.get("power", false):
					# secteur C sans courant : un néon sur trois en veilleuse rouge, les autres éteints
					l.pw = true; l.flick = false
					l.off_col = Color(1.0, 0.1, 0.05)
					l.off_I = 0.55 if (not broken and n_pw % 3 == 0) else 0.0
					n_pw += 1
				else:
					l.off_col = l.col; l.off_I = l.I
				LAMPS.append(l)

class Bucket:
	var st := SurfaceTool.new()
	var n := 0
	func _init() -> void:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	## Quadrilatère a-b-c-d (sens inverse des aiguilles vu de devant), normale nrm, texture en mètres / s.
	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, nrm: Vector3, s := 2.0, ao := [1.0, 1.0, 1.0, 1.0]) -> void:
		var pts := [a, b, c, d]
		for k in 4:
			var p: Vector3 = pts[k]
			st.set_normal(nrm)
			var uv: Vector2
			if absf(nrm.y) > 0.5: uv = Vector2(p.x / s, p.z / s)
			elif absf(nrm.x) > 0.5: uv = Vector2(p.z / s, -p.y / s)
			else: uv = Vector2(p.x / s, -p.y / s)
			st.set_uv(uv)
			st.set_color(Color(ao[k], ao[k], ao[k]))
			st.add_vertex(p)
		# Godot : faces avant dans le sens des aiguilles d'une montre
		st.add_index(n); st.add_index(n + 2); st.add_index(n + 1)
		st.add_index(n); st.add_index(n + 3); st.add_index(n + 2)
		n += 4
	func box(c: Vector3, s: Vector3, faces := 63) -> void:
		var h := s * 0.5
		var P := [c + Vector3(-h.x, -h.y, -h.z), c + Vector3(h.x, -h.y, -h.z), c + Vector3(h.x, h.y, -h.z), c + Vector3(-h.x, h.y, -h.z),
			c + Vector3(-h.x, -h.y, h.z), c + Vector3(h.x, -h.y, h.z), c + Vector3(h.x, h.y, h.z), c + Vector3(-h.x, h.y, h.z)]
		if faces & 1: quad(P[4], P[5], P[6], P[7], Vector3(0, 0, 1), 1.0)
		if faces & 2: quad(P[1], P[0], P[3], P[2], Vector3(0, 0, -1), 1.0)
		if faces & 4: quad(P[5], P[1], P[2], P[6], Vector3(1, 0, 0), 1.0)
		if faces & 8: quad(P[0], P[4], P[7], P[3], Vector3(-1, 0, 0), 1.0)
		if faces & 16: quad(P[7], P[6], P[2], P[3], Vector3(0, 1, 0), 1.0)
		if faces & 32: quad(P[0], P[1], P[5], P[4], Vector3(0, -1, 0), 1.0)
	func mesh(parent: Node3D, mat: Material, shadows := true) -> MeshInstance3D:
		if n == 0:
			return null
		st.generate_tangents()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
		return mi

func is_floor_like(c: int) -> bool:
	return c >= 0 and Grid.ceil[c] > 0.0

func is_room_wall(c: int) -> bool:
	return c < 0 or Grid.ceil[c] == 0.0

## Assombrit les coins (nombre de murs autour d'un point de la grille).
func corner_ao(x: float, z: float) -> float:
	var n := 0
	for o in [[-0.5, -0.5], [0.5, -0.5], [-0.5, 0.5], [0.5, 0.5]]:
		if is_room_wall(Grid.cell_at(x + o[0], z + o[1])):
			n += 1
	return 1.0 - n * 0.13

func floor_mat_of(room) -> String:
	if room == null: return "f_sas"
	match room.zone:
		"sas": return "f_sas"
		"galeries": return "f_gal"
		"labo": return "f_labo"
		"plan", "forte": return "f_hangar"
	return "f_c"

func wall_mats_of(room) -> Array:
	if room == null: return ["low", "wall"]
	if room.zone == "labo": return ["low_tiles", "wall"]
	if room.zone.begins_with("c"): return ["low", "wall_block"]
	return ["low", "wall"]

func build_shell() -> void:
	var B := {}
	for k in ["f_sas", "f_gal", "f_labo", "f_hangar", "f_c", "wall", "wall_block", "low", "low_tiles", "ceil", "trim"]:
		B[k] = Bucket.new()
	for j in Grid.NZ:
		for i in Grid.NX:
			var c := Grid.idx(i, j)
			if not is_floor_like(c):
				continue
			var x := float(Grid.OX + i)
			var z := float(Grid.OZ + j)
			var h: float = Grid.ceil[c]
			var room = room_at(x + 0.5, z + 0.5)
			var fb: Bucket = B[floor_mat_of(room)]
			fb.quad(Vector3(x, 0, z + 1), Vector3(x + 1, 0, z + 1), Vector3(x + 1, 0, z), Vector3(x, 0, z), Vector3.UP, 2.0,
				[corner_ao(x, z + 1), corner_ao(x + 1, z + 1), corner_ao(x + 1, z), corner_ao(x, z)])
			B.ceil.quad(Vector3(x, h, z), Vector3(x + 1, h, z), Vector3(x + 1, h, z + 1), Vector3(x, h, z + 1), Vector3.DOWN, 3.0)
			var wm := wall_mats_of(room)
			var sides := [[-1, 0, Vector3(1, 0, 0), Vector2(x, z + 1), Vector2(x, z)], [1, 0, Vector3(-1, 0, 0), Vector2(x + 1, z), Vector2(x + 1, z + 1)],
				[0, -1, Vector3(0, 0, 1), Vector2(x, z), Vector2(x + 1, z)], [0, 1, Vector3(0, 0, -1), Vector2(x + 1, z + 1), Vector2(x, z + 1)]]
			for sd in sides:
				var nc := Grid.idx(i + sd[0], j + sd[1])
				var n: Vector3 = sd[2]
				var a: Vector2 = sd[3]
				var b: Vector2 = sd[4]
				if is_room_wall(nc):
					var ys := [0.0, 1.1, 1.1 + (h - 1.1) * 0.5, h]
					for k in 3:
						var y0: float = ys[k]
						var y1: float = ys[k + 1]
						var ao0 := 0.72 if k == 0 else 1.0
						var ao1 := 0.85 if k == 2 else 1.0
						(B[wm[0]] if k == 0 else B[wm[1]]).quad(Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y), n,
							1.0 if (k == 0 and wm[0] == "low_tiles") else 2.0, [ao0, ao0, ao1, ao1])
					# liseré métallique entre le bas du mur et le béton
					var m := (a + b) * 0.5 + Vector2(n.x, n.z) * 0.012
					var size := Vector3(absf(b.x - a.x) + 0.024 * absf(n.z), 0.06, absf(b.y - a.y) + 0.024 * absf(n.x))
					size.x = maxf(size.x, 0.024); size.z = maxf(size.z, 0.024)
					B.trim.box(Vector3(m.x, 1.1, m.y), size, 63 - 32)
				elif Grid.ceil[nc] < h - 0.01:
					var y0b: float = Grid.ceil[nc]
					B[wm[1]].quad(Vector3(a.x, y0b, a.y), Vector3(b.x, y0b, b.y), Vector3(b.x, h, b.y), Vector3(a.x, h, a.y), n, 2.0)
	for k in B:
		var mi: MeshInstance3D = B[k].mesh(self, MAT[k], k != "trim")
		if mi:
			mi.name = "shell_" + k

# ------------------------------------------------------------------ néons
var TUBE_ON: StandardMaterial3D
var TUBE_RED: StandardMaterial3D
var TUBE_OFF: StandardMaterial3D
var _tube_mats := {}

func tube_mat(col: Color, e: float) -> StandardMaterial3D:
	var key := "%s_%.2f" % [col.to_html(), e]
	if _tube_mats.has(key):
		return _tube_mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.9, 0.9, 0.9)
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = e
	m.roughness = 0.3
	_tube_mats[key] = m
	return m

func build_lamps() -> void:
	var housing := BoxMesh.new(); housing.size = Vector3(1.42, 0.06, 0.3)
	var tube := CylinderMesh.new(); tube.top_radius = 0.022; tube.bottom_radius = 0.022; tube.height = 1.22; tube.radial_segments = 10
	var cap := BoxMesh.new(); cap.size = Vector3(0.05, 0.05, 0.22)
	for l in LAMPS:
		var g := Node3D.new()
		g.position = l.pos
		if l.along == "z":
			g.rotation.y = PI / 2
		add_child(g)
		var hm := MeshInstance3D.new(); hm.mesh = housing; hm.material_override = MAT.dark; hm.position.y = 0.03; g.add_child(hm)
		for s in [-1, 1]:
			var cm := MeshInstance3D.new(); cm.mesh = cap; cm.material_override = MAT.metal; cm.position = Vector3(s * 0.64, -0.02, 0); g.add_child(cm)
		l.tubes = []
		for s in [-0.06, 0.06]:
			var t := MeshInstance3D.new(); t.mesh = tube; t.rotation.z = PI / 2; t.position = Vector3(0, -0.035, s)
			t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			g.add_child(t)
			l.tubes.append(t)
		if l.broken:
			g.rotation.x = rng.randf_range(-0.25, 0.25)        # néon cassé, de travers
		var L := OmniLight3D.new()
		L.position = l.pos + Vector3(0, -0.22, 0)
		L.omni_range = 10.0
		L.omni_attenuation = 1.9
		L.light_size = 0.12
		L.shadow_bias = 0.04
		L.shadow_normal_bias = 1.5
		L.light_volumetric_fog_energy = 1.4
		L.light_specular = 0.6
		L.distance_fade_enabled = true
		L.distance_fade_begin = 34.0
		L.distance_fade_length = 8.0
		L.shadow_enabled = false
		add_child(L)
		l.light = L
	_apply_lamps(true)

## Couleur × intensité d'un néon, selon le courant pour ceux du secteur C.
func lamp_rgb(l: Dictionary) -> Color:
	var p := power if l.pw else 1.0
	var a: float = l.off_I * (1.0 - p)
	var b: float = l.I * p
	return Color(l.off_col.r * a + l.col.r * b, l.off_col.g * a + l.col.g * b, l.off_col.b * a + l.col.b * b)

func _apply_lamp(l: Dictionary) -> void:
	var c: Color = lamp_rgb(l) * l.on
	var I := maxf(c.r, maxf(c.g, c.b))
	var L: OmniLight3D = l.light
	if l.broken or I < 0.02:
		L.visible = false
		for t in l.tubes: t.material_override = tube_mat(Color(0.05, 0.05, 0.05), 0.0)
		return
	L.visible = true
	L.light_color = Color(c.r / I, c.g / I, c.b / I)
	L.light_energy = I * (4.2 if not l.red and not (l.pw and power < 0.5) else 1.8) * light_range_k
	var em := Color(c.r / I, c.g / I, c.b / I)
	for t in l.tubes: t.material_override = tube_mat(em, 5.0 * I)

func _apply_lamps(all: bool) -> void:
	for l in LAMPS:
		if all or l.pw:
			_apply_lamp(l)

func update_lights(dt: float, cam_pos: Vector3, t: float) -> void:
	if power != _power_was:
		_power_was = power
		_apply_lamps(false)
	# néons qui clignotent
	for i in LAMPS.size():
		var l: Dictionary = LAMPS[i]
		if not l.flick:
			continue
		var on := 1.0 if sin(t * 13.0 + i * 7) + sin(t * 3.1 + i) > -0.6 else 0.06
		if on != l.on:
			l.on = on
			_apply_lamp(l)
	# ombres : seulement les néons les plus proches (le reste éclaire sans ombre)
	_pool_t -= dt
	if _pool_t <= 0.0:
		_pool_t = 0.3
		var near := []
		for l in LAMPS:
			if l.light.visible:
				near.append([l, l.pos.distance_squared_to(cam_pos)])
		near.sort_custom(func(a, b): return a[1] < b[1])
		for k in near.size():
			var L: OmniLight3D = near[k][0].light
			var want: bool = k < shadow_lights and near[k][1] < 26.0 * 26.0
			if L.shadow_enabled != want:
				L.shadow_enabled = want

# ------------------------------------------------------------------ portes blindées
var FONT_T: Font
func label(text: String, size: int, col: Color, w := 0.0) -> Label3D:
	var lb := Label3D.new()
	lb.text = text
	lb.font = FONT_T
	lb.font_size = size
	lb.pixel_size = 0.0035
	lb.modulate = col
	lb.outline_size = 0
	lb.shaded = false
	lb.double_sided = false
	lb.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	if w > 0.0:
		lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lb.width = w / lb.pixel_size
	return lb

func plate(w: float, h: float, d: float, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(w, h, d)
	mi.mesh = bm
	mi.material_override = m
	return mi

func build_doors() -> void:
	FONT_T = load("res://assets/fonts/BebasNeue.woff2")
	for d in G.D.DOORS:
		var r: Array = d.r
		var w: float = r[2] - r[0]
		var dep: float = r[3] - r[1]
		var along_x := w >= dep
		var cx: float = (r[0] + r[2]) / 2.0
		var cz: float = (r[1] + r[3]) / 2.0
		var width := w if along_x else dep
		var h: float = d.h
		var g := Node3D.new()
		g.position = Vector3(cx, 0, cz)
		if not along_x:
			g.rotation.y = PI / 2
		add_child(g)
		var slab := Node3D.new()
		slab.position.y = h / 2.0
		g.add_child(slab)
		var sm := plate(width - 0.3, h, 0.22, MAT.door.duplicate())
		sm.material_override.uv1_scale = Vector3(width / 2.0, h / 2.0, 1)
		slab.add_child(sm)
		# renforts horizontaux et bande de danger en bas
		for y in [-h / 2.0 + 0.5, 0.0, h / 2.0 - 0.45]:
			for s in [1, -1]:
				var rb := plate(width - 0.36, 0.12, 0.04, MAT.dark); rb.position = Vector3(0, y, s * 0.13); slab.add_child(rb)
		for s in [1, -1]:
			var st := plate(width - 0.36, 0.28, 0.02, MAT.stripes); st.position = Vector3(0, -h / 2.0 + 0.2, s * 0.115); slab.add_child(st)
			# panneau : plaque sombre, nom de la zone et prix
			var pw := minf(1.9, width * 0.85)
			var pl := plate(pw, 0.62, 0.03, MAT.dark); pl.position = Vector3(0, 1.62 - h / 2.0, s * 0.13); slab.add_child(pl)
			var t1 := label(d.label, 64, Color("#ff5a4a") if d.get("locked", false) else Color("#ece6d6"))
			t1.position = Vector3(0, 1.72 - h / 2.0, s * 0.147); t1.rotation.y = 0.0 if s > 0 else PI; slab.add_child(t1)
			var sub := "CONDAMNÉE" if d.get("sealed", false) else ("ACCÈS VERROUILLÉ" if d.get("locked", false) else ("OUVRIR · %d POINTS" % d.cost if d.cost > 0 else "ACCÈS LIBRE"))
			var t2 := label(sub, 46, Color("#ff8a7a") if d.get("locked", false) else Color("#ffd84a"))
			t2.position = Vector3(0, 1.5 - h / 2.0, s * 0.147); t2.rotation.y = 0.0 if s > 0 else PI; slab.add_child(t2)
			# voyant au-dessus
			var led := MeshInstance3D.new()
			var lm := BoxMesh.new(); lm.size = Vector3(0.3, 0.08, 0.05); led.mesh = lm
			led.material_override = tube_mat(Color("#ff2010") if d.get("locked", false) else Color("#ffb020"), 4.0)
			led.position = Vector3(0, h - 0.12, s * 0.27)
			g.add_child(led)
			d["led%d" % s] = led
		# cadre (montants et linteau) avec bandes de danger
		for sx in [-1, 1]:
			var f := plate(0.18, h, 0.5, MAT.dark); f.position = Vector3(sx * (width / 2.0 - 0.09), h / 2.0, 0); g.add_child(f)
			var fs := plate(0.06, h - 0.3, 0.52, MAT.stripes); fs.position = Vector3(sx * (width / 2.0 - 0.2), h / 2.0 - 0.15, 0); g.add_child(fs)
		var top := plate(width, 0.22, 0.5, MAT.dark); top.position.y = h - 0.11; g.add_child(top)
		d["mesh"] = {"g": g, "slab": slab, "center": Vector2(cx, cz), "along_x": along_x, "width": width}
		d["open"] = false
		d["anim"] = 0.0
		d["shown"] = true
		if d.get("secret", false):
			secret_patch(d)

## Porte secrète : un pan de mur (mêmes matériaux que le mur autour) la cache tant que le courant n'est pas revenu.
func secret_patch(d: Dictionary) -> void:
	var r: Array = d.r
	var x0: float = r[0]; var z0: float = r[1]; var x1: float = r[2]; var z1: float = r[3]
	var along_x := x1 - x0 >= z1 - z0
	var in_zone := func(x: float, z: float) -> bool:
		for rr in G.D.ROOMS:
			if rr.zone == d.zones[0] and x >= rr.r[0] and x < rr.r[2] and z >= rr.r[1] and z < rr.r[3]:
				return true
		return false
	var n: Vector3; var a: Vector2; var b: Vector2
	if along_x:
		if in_zone.call(x0 + 0.5, z1 + 0.5): n = Vector3(0, 0, 1); a = Vector2(x0, z1); b = Vector2(x1, z1)
		else: n = Vector3(0, 0, -1); a = Vector2(x1, z0); b = Vector2(x0, z0)
	elif in_zone.call(x1 + 0.5, z0 + 0.5): n = Vector3(1, 0, 0); a = Vector2(x1, z1); b = Vector2(x1, z0)
	else: n = Vector3(-1, 0, 0); a = Vector2(x0, z0); b = Vector2(x0, z1)
	var room = null
	for rr in G.D.ROOMS:
		if rr.zone == d.zones[0]: room = rr; break
	var h: float = room.ceil
	var top: float = Grid.ceil[Grid.cell_at((x0 + x1) / 2.0, (z0 + z1) / 2.0)]
	var ys := [0.0, 1.1, 1.1 + (h - 1.1) * 0.5, top]
	var lo := Bucket.new(); var hi := Bucket.new(); var tr := Bucket.new()
	var length := x1 - x0 if along_x else z1 - z0
	for s in int(length):
		var p0 := a.lerp(b, s / length)
		var p1 := a.lerp(b, (s + 1) / length)
		for k in 3:
			var y0: float = ys[k]
			var y1: float = minf(ys[k + 1], top)
			if y1 <= y0: continue
			(lo if k == 0 else hi).quad(Vector3(p0.x, y0, p0.y), Vector3(p1.x, y0, p1.y), Vector3(p1.x, y1, p1.y), Vector3(p0.x, y1, p0.y), n, 2.0,
				[0.72, 0.72, 1.0, 1.0] if k == 0 else [1.0, 1.0, 1.0, 1.0])
		var m := (p0 + p1) * 0.5 + Vector2(n.x, n.z) * 0.012
		tr.box(Vector3(m.x, 1.1, m.y), Vector3(maxf(absf(p1.x - p0.x), 0.024), 0.06, maxf(absf(p1.y - p0.y), 0.024)), 31)
	var wm := wall_mats_of(room)
	var root := Node3D.new()
	root.position = n * 0.004
	add_child(root)
	lo.mesh(root, MAT[wm[0]]); hi.mesh(root, MAT[wm[1]]); tr.mesh(root, MAT.trim, false)
	d["patch"] = root
	d.mesh.g.visible = false
	d["shown"] = false
	d["reveal"] = -1.0

func reveal_secret(d: Dictionary) -> void:
	if not d.get("secret", false) or d.shown: return
	d.shown = true; d.reveal = 0.0; d.mesh.g.visible = true

func hide_secret(d: Dictionary) -> void:
	if not d.get("secret", false): return
	d.shown = false; d.reveal = -1.0; d.mesh.g.visible = false
	d.patch.visible = true; d.patch.position.y = 0.0

func update_doors(dt: float) -> void:
	for d in G.D.DOORS:
		if d.get("secret", false) and d.reveal >= 0.0 and d.reveal < 1.0:
			d.reveal = minf(1.0, d.reveal + dt / 2.4)
			var k: float = d.reveal * d.reveal
			d.patch.position.y = -k * 4.4
			d.patch.visible = d.reveal < 1.0
		if not d.open or d.anim >= 1.0:
			continue
		d.anim = minf(1.0, d.anim + dt / 1.6)
		var k2 := G.smooth(d.anim)
		d.mesh.slab.position.y = d.h / 2.0 + k2 * (d.h - 0.2)
		if d.anim >= 1.0:
			d.mesh.slab.visible = false

# ------------------------------------------------------------------ obstacles et accessoires
func prop(name: String) -> Node3D:
	if not _props.has(name):
		var p := PH + "models/%s/%s.gltf" % [name, name]
		if not ResourceLoader.exists(p):
			p = "res://assets/game/models/p_%s.glb" % name.to_lower()
		_props[name] = load(p) if ResourceLoader.exists(p) else null
	var ps: PackedScene = _props[name]
	return ps.instantiate() if ps else Node3D.new()

static func aabb_of(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var t: Transform3D = n.global_transform.affine_inverse() * mi.global_transform if n.is_inside_tree() else _rel(n, mi)
		var bb: AABB = t * mi.get_aabb()
		if first: out = bb; first = false
		else: out = out.merge(bb)
	return out

static func _rel(root: Node3D, n: Node3D) -> Transform3D:
	var t := Transform3D()
	var cur: Node = n
	while cur and cur != root:
		if cur is Node3D: t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t

## Copie d'un modèle mise à l'échelle pour tenir dans sx × sy × sz, posée au sol, centrée.
func fit(name: String, sx: float, sy: float, sz: float, stretch := false) -> Node3D:
	var o := prop(name)
	var bb := aabb_of(o)
	var s := bb.size
	if s.x <= 0.0001 or s.y <= 0.0001 or s.z <= 0.0001:
		return o
	var g := Node3D.new()
	g.add_child(o)
	if stretch:
		o.scale = Vector3(sx / s.x, sy / s.y, sz / s.z)
	else:
		var k := minf(sx / s.x, minf(sy / s.y, sz / s.z))
		o.scale = Vector3.ONE * k
	var c := bb.get_center() * o.scale
	o.position = Vector3(-c.x, -bb.position.y * o.scale.y, -c.z)
	return g

func add_at(n: Node3D, pos: Vector3, ry := 0.0) -> Node3D:
	n.position = pos
	n.rotation.y = ry
	add_child(n)
	return n

const LAB_PROPS := ["vintage_microscope", "chemistry_set", "bunsen_burner", "retro_multimeter", "clipboard", "binder_notebook", "medical_box", "vintage_radio_transceiver", "office_notepads", "metal_toolbox"]
const DESK_PROPS := ["ammo_box", "old_gas_mask", "metal_jerrycan_green", "clipboard", "vintage_radio_transceiver", "oil_tin"]

func build_obstacles() -> void:
	for o in G.D.OBSTACLES:
		var r: Array = o.r
		var cx: float = (r[0] + r[2]) / 2.0
		var cz: float = (r[1] + r[3]) / 2.0
		var w: float = r[2] - r[0]
		var d: float = r[3] - r[1]
		var h: float = o.h
		var g := Node3D.new()
		g.position = Vector3(cx, 0, cz)
		add_child(g)
		var ry := rng.randf() * 0.3 - 0.15
		match o.kind:
			"crate":
				var m := fit("old_military_crate", 0.95, h, 0.95); m.rotation.y = ry; g.add_child(m)
			"crate2":
				var m := fit("wooden_military_crate", 0.95, h, 0.95); m.rotation.y = ry; g.add_child(m)
			"barrel":
				var m := fit("Barrel_01" if rng.randf() < 0.5 else "barrel_03", 0.8, h, 0.8); m.rotation.y = rng.randf() * 6.0; g.add_child(m)
			"crates":
				for k in int(w * d):
					var m := fit("old_military_crate" if k % 2 == 0 else "wooden_military_crate", 0.95, 0.62, 0.95)
					m.position = Vector3(-w / 2 + 0.5 + (k % int(w)), 0, -d / 2 + 0.5 + floor(k / w)); m.rotation.y = rng.randf() * 0.4; g.add_child(m)
				var top := fit("wooden_crate_01", 0.8, h - 0.62, 0.8); top.position.y = 0.62; top.rotation.y = 0.5; g.add_child(top)
			"desk", "bench":
				var lab: bool = o.kind == "bench"
				var tp := plate(w - 0.06, 0.06, d - 0.06, MAT.metal); tp.position.y = h - 0.03; g.add_child(tp)
				var body := plate(w - 0.22, h - 0.1, d - 0.26, MAT.painted); body.position.y = (h - 0.1) / 2; g.add_child(body)
				# tiroirs / portes du meuble
				var along := w >= d
				var L := w if along else d
				for k in int(L / 0.8):
					var pos := -L / 2 + 0.4 + k * 0.8 + 0.05
					for s in [1, -1]:
						var dr := plate(0.68 if along else 0.02, h - 0.3, 0.02 if along else 0.68, MAT.dark)
						dr.position = Vector3(pos if along else s * (w / 2 - 0.12), (h - 0.1) / 2, s * (d / 2 - 0.12) if along else pos)
						g.add_child(dr)
				# objets posés dessus
				var n := int(L / 1.7)
				for k in n:
					var pool: Array = LAB_PROPS if lab else DESK_PROPS
					var kind: String = pool[rng.randi() % pool.size()]
					var m := fit(kind, 0.55, 0.45, 0.4)
					var along_pos := -L / 2 + 0.8 + k * (L - 1.2) / maxf(1, n - 1) + rng.randf_range(-0.2, 0.2)
					m.position = Vector3(along_pos if along else rng.randf_range(-0.15, 0.15), h, rng.randf_range(-0.15, 0.15) if along else along_pos)
					m.rotation.y = rng.randf() * 6.0
					g.add_child(m)
			"rubble":
				# éboulement : blocs de béton tombés du plafond, ferraille (le couloir s'arrête là)
				for k in 22:
					var s := 0.25 + rng.randf() * 0.6
					var m := plate(s * (1 + rng.randf()), s * (0.6 + rng.randf() * 0.6), s * (1 + rng.randf()), MAT.rubble if k % 4 else MAT.dark)
					m.position = Vector3((rng.randf() - 0.5) * (w - 0.3), rng.randf() * h * (1 - k / 26.0), (rng.randf() - 0.5) * (d - 0.2))
					m.rotation = Vector3(rng.randf() * 0.8, rng.randf() * 3, rng.randf() * 0.8)
					g.add_child(m)
				for k in 5:
					var bar := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.012; cm.bottom_radius = 0.012; cm.height = 1.2 + rng.randf()
					bar.mesh = cm; bar.material_override = MAT.dark
					bar.position = Vector3((rng.randf() - 0.5) * w, 0.6 + rng.randf() * 0.6, (rng.randf() - 0.5) * d)
					bar.rotation = Vector3(rng.randf() * 1.5, rng.randf() * 3, rng.randf() * 1.5)
					g.add_child(bar)
			"shelf":
				var along := w >= d
				var L := w if along else d
				for k in int(L / 1.0):
					var m := fit("steel_frame_shelves_01", 1.0, 2.2, 0.62, true)
					m.position = Vector3(-L / 2 + 0.5 + k if along else 0.0, 0, 0.0 if along else -L / 2 + 0.5 + k)
					if not along: m.rotation.y = PI / 2
					g.add_child(m)
					for y in [0.04, 0.78, 1.5]:
						if rng.randf() < 0.4: continue
						var kind: String = ["cardboard_box_01", "ammo_box", "metal_jerrycan_green", "industrial_pastic_container", "oil_tin", "medical_box"][rng.randi() % 6]
						var it := fit(kind, 0.7, 0.55, 0.45)
						it.position = m.position + Vector3(rng.randf_range(-0.15, 0.15), y + 0.02, rng.randf_range(-0.05, 0.05))
						it.rotation.y = rng.randf_range(-0.4, 0.4) + (0.0 if along else PI / 2)
						g.add_child(it)
			_:
				pass   # caisse mystère (mystery.gd) et distributeurs de sérums (quest.gd)

# brèches : grille au sol (les zombies en sortent) et tuyaux au plafond
func build_spawns_and_pipes() -> void:
	var grate := BoxMesh.new(); grate.size = Vector3(1.15, 0.04, 1.15)
	var hole := PlaneMesh.new(); hole.size = Vector2(1.1, 1.1)
	for s in G.D.SPAWNS:
		var x: float = s.x + 0.5
		var z: float = s.z + 0.5
		var h := MeshInstance3D.new(); h.mesh = hole; h.material_override = MAT.hole; h.position = Vector3(x, 0.004, z); add_child(h)
		var gm := MeshInstance3D.new(); gm.mesh = grate; gm.material_override = MAT.grate; gm.position = Vector3(x, 0.02, z); gm.rotation.y = rng.randf() * 0.2; add_child(gm)
		s["mesh"] = gm
	var pipes := Bucket.new()
	for room in G.D.ROOMS:
		var r: Array = room.r
		var w: float = r[2] - r[0]
		var d: float = r[3] - r[1]
		if room.ceil > 3.7 or maxf(w, d) < 6:
			continue
		var along := w >= d
		for k in 3:
			var rad: float = [0.15, 0.09, 0.06][k]
			var off := 0.3 + k * 0.36
			var y: float = room.ceil - 0.22 - k * 0.09
			var a := Vector3(r[0] + 0.05, y, r[1] + off) if along else Vector3(r[0] + off, y, r[1] + 0.05)
			var b := Vector3(r[2] - 0.05, y, r[1] + off) if along else Vector3(r[0] + off, y, r[3] - 0.05)
			_pipe(pipes, a, b, rad)
			# colliers de fixation
			var L := a.distance_to(b)
			for t in range(1, int(L / 2.5)):
				var p := a.lerp(b, t * 2.5 / L)
				pipes.box(p + Vector3(0, (room.ceil - p.y) / 2.0, 0), Vector3(0.05 if along else 0.06, room.ceil - p.y, 0.06 if along else 0.05))
	pipes.mesh(self, MAT.dark)

func _pipe(b: Bucket, a: Vector3, c: Vector3, r: float, seg := 10) -> void:
	var axis := (c - a).normalized()
	var u := axis.cross(Vector3.UP).normalized()
	if u.length() < 0.5: u = axis.cross(Vector3.RIGHT).normalized()
	var v := axis.cross(u)
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var n0 := u * cos(a0) + v * sin(a0)
		var n1 := u * cos(a1) + v * sin(a1)
		var nm := (n0 + n1).normalized()
		b.quad(a + n1 * r, c + n1 * r, c + n0 * r, a + n0 * r, nm, 1.0)

# ------------------------------------------------------------------ habillage : objets aux murs, cartons, extincteurs…
func wall_spots() -> Array:
	# cases de sol le long d'un mur, avec la normale du mur (vers la pièce)
	var out := []
	for j in Grid.NZ:
		for i in Grid.NX:
			var c := Grid.idx(i, j)
			if not Grid.walkable(c) or Grid.door_of[c] != null:
				continue
			for e in [[-1, 0], [1, 0], [0, -1], [0, 1]]:
				var nc := Grid.idx(i + e[0], j + e[1])
				if is_room_wall(nc):
					out.append({"x": Grid.OX + i + 0.5, "z": Grid.OZ + j + 0.5, "n": Vector3(-e[0], 0, -e[1]), "c": c})
	return out

func build_dressing() -> void:
	var spots := wall_spots()
	var used := {}
	var near_door := func(x: float, z: float) -> bool:
		for d in G.D.DOORS:
			var r: Array = d.r
			if x > r[0] - 1.6 and x < r[2] + 1.6 and z > r[1] - 1.6 and z < r[3] + 1.6:
				return true
		for s in G.D.STATIONS:
			if absf(x - s.x - 0.5) < 1.6 and absf(z - s.z - 0.5) < 1.6:
				return true
		for s in G.D.SERUMS:
			if absf(x - s.x - 0.5) < 1.6 and absf(z - s.z - 0.5) < 1.6:
				return true
		for s in G.D.SPAWNS:
			if absf(x - s.x - 0.5) < 2.0 and absf(z - s.z - 0.5) < 2.0:
				return true
		for it in G.D.ITEMS:
			for a in it.at:
				if absf(x - a[0]) < 1.5 and absf(z - a[2]) < 1.5:
					return true
		var pw: Dictionary = G.D.PLAN_WALL
		if absf(z - pw.z) < 2.0 and absf(x - pw.x) < pw.w / 2.0 + 1.0:
			return true
		if absf(x - G.D.BOX.x) < 2.5 and absf(z - G.D.BOX.z) < 2.5:
			return true
		return false
	var WALL_ITEMS := [["fire_alarm", 0.25, 0.3, 0.15, 1.55], ["power_box_01", 0.5, 0.6, 0.25, 1.35], ["utility_box_01", 0.6, 0.8, 0.3, 1.2],
		["wall_clock", 0.35, 0.35, 0.1, 2.2], ["industrial_caged_sconce", 0.25, 0.35, 0.25, 2.1], ["security_light", 0.3, 0.3, 0.3, 2.4]]
	var FLOOR_ITEMS := [["cardboard_box_01", 0.6, 0.5, 0.6], ["propane_tank", 0.4, 1.1, 0.4], ["hand_truck", 0.6, 1.2, 0.5],
		["metal_tool_chest", 0.7, 1.0, 0.5], ["old_military_compressor", 0.9, 0.9, 0.6], ["portable_generator", 0.8, 0.7, 0.6],
		["small_lpg_tank", 0.35, 0.6, 0.35], ["tool_cart", 0.8, 1.0, 0.5], ["worn_metal_rack", 1.0, 1.9, 0.45]]
	spots.shuffle()
	var n_wall := 0
	var n_floor := 0
	for s in spots:
		if used.has(s.c) or near_door.call(s.x, s.z):
			continue
		var ry := atan2(s.n.x, s.n.z)
		if n_wall < 70 and rng.randf() < 0.22:
			var it: Array = WALL_ITEMS[rng.randi() % WALL_ITEMS.size()]
			var m := fit(it[0], it[1], it[2], it[3])
			var base: Vector3 = Vector3(s.x, it[4], s.z) - s.n * 0.5
			m.position = base + s.n * (it[3] * 0.5 + 0.01)
			m.rotation.y = ry
			add_child(m)
			n_wall += 1
			used[s.c] = true
		elif n_floor < 55 and rng.randf() < 0.12 and Grid.solid[s.c] == 0.0 and _roomy(s.x, s.z):
			var it: Array = FLOOR_ITEMS[rng.randi() % FLOOR_ITEMS.size()]
			var m := fit(it[0], it[1], it[2], it[3])
			m.position = Vector3(s.x, 0, s.z) - s.n * (0.5 - it[3] * 0.5 - 0.04)
			m.rotation.y = ry + rng.randf_range(-0.2, 0.2)
			add_child(m)
			# un objet au sol devient un petit obstacle (les zombies et le joueur le contournent)
			Grid.solid[s.c] = minf(it[2], 1.2)
			n_floor += 1
			used[s.c] = true

## Assez de place autour (les petits couloirs restent libres).
func _roomy(x: float, z: float) -> bool:
	var r = room_at(x, z)
	if r == null: return false
	return minf(r.r[2] - r.r[0], r.r[3] - r.r[1]) >= 5.0
