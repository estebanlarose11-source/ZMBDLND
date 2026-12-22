extends Node3D
## Le décor du complexe, construit à partir du plan (data/game.json ← src/world/layout.js) : sols, murs, plafonds,
## néons (vraies lumières, ombres pour les plus proches), portes blindées, obstacles, brèches, tuyaux et accessoires.

const ACCES := preload("res://scripts/acces.gd")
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
var probes := []               # sondes de reflets (une par grande pièce)
var decals := []               # décalcomanies du décor (humidité, fissures, saleté, sang)
var flood: SpotLight3D         # projecteur de chantier du sas
var _small := []               # petits objets du décor : [MeshInstance3D, distance max en BASSE]
var _taken := {}               # cases déjà habillées à la main (le sas)

# ------------------------------------------------------------------ matériaux
func tex(name: String) -> Texture2D:
	var p := PH + "tex/" + name + ".jpg"
	if not ResourceLoader.exists(p): return null
	Precharge.note(p)
	return load(p)

## Murs, sols, plafonds : texture (Poly Haven ou ambientCG), taille réelle en mètres, mètres par UV du maillage, teinte,
## métal, crasse, macro, grille (carrelage ou dalles alignés : pas de double lecture décalée, elle doublerait les joints).
## 2026 : le complexe est récent (plâtre peint blanc, inox brossé, carrelage clinique, dalles de faux plafond) ;
## seules les galeries de service et les couloirs techniques gardent le béton brut.
var SHELL := {}       # rempli depuis la bibliothèque des matières (data/materiaux.json, entrées « coque_… »)
## « PC léger » (OpenGL) : l'image est éclaircie pour compenser l'éclairage indirect absent ; le carrelage blanc du labo et
## les dalles du plafond y devenaient blanc pur (sans texture). Ces surfaces très claires sont un peu assombries dans ce mode.
const GL_DIM := {"f_labo": 0.66, "ceil": 0.8, "low_tiles": 0.82, "s_tile": 0.8}
## Zones dessinées par d'autres scripts (la ville : act2.gd ; les égouts et le métro : souterrain.gd)
const OWN := ["ville", "egouts", "metro"]
var SURF: Shader
var NOISE: ImageTexture
var tex_hi := false          # textures 4K (qualité HAUTE et ULTRA)

func noise_tex() -> ImageTexture:
	var nz := FastNoiseLite.new()
	nz.seed = 7
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.frequency = 0.012
	nz.fractal_octaves = 4
	var img := nz.get_seamless_image(512, 512)
	img.convert(Image.FORMAT_L8)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func shell_tex(name: String, hi: bool) -> Texture2D:
	if hi:
		var p := PH + "tex4k/" + name + ".jpg"
		if ResourceLoader.exists(p):
			return load(p)
	return tex(name)

func _shell_textures(m: ShaderMaterial, name: String, hi: bool) -> void:
	m.set_shader_parameter("tex_diff", shell_tex(name + "_diff", hi))
	m.set_shader_parameter("tex_nor", shell_tex(name + "_nor", hi))
	# rugosité / occlusion / métal : en 2K même en HAUTE et ULTRA (aucune différence à l'œil, ~130 Mo de mémoire vidéo en moins)
	m.set_shader_parameter("tex_arm", shell_tex(name + "_arm", false))

## Qualité : textures 4K (HAUTE, ULTRA), double lecture anti-répétition (sauf BASSE), sondes de reflets, décalcomanies.
func set_quality(q: int) -> void:
	var hi := q >= 2
	var gl := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	for k in SHELL:
		var m: ShaderMaterial = MAT[k]
		var c := Color(SHELL[k].teinte)
		var dim: float = GL_DIM.get(k, 1.0) if gl else 1.0
		m.set_shader_parameter("tint", Color(c.r * dim, c.g * dim, c.b * dim, c.a))
		m.set_shader_parameter("anti_tile", 1.0 if q >= 1 and not SHELL[k].get("grille", false) else 0.0)
		if hi != tex_hi:
			_shell_textures(m, SHELL[k].tex, hi)
	tex_hi = hi
	for p in probes:
		p.visible = q >= 2
	for dc in decals:
		dc.visible = q >= 1 or dc.get_meta("keep", false)
	if flood:
		flood.shadow_enabled = q >= 1
	# BASSE : les petits objets du décor ne sont plus dessinés au loin (beaucoup moins d'appels de dessin)
	if _small.is_empty() and is_inside_tree():
		for mi in find_children("*", "MeshInstance3D", true, false):
			if not (mi.mesh is ArrayMesh):
				continue          # formes faites par le jeu (néons, portes, murs) : toujours visibles
			var sz: Vector3 = mi.get_aabb().size * mi.global_transform.basis.get_scale()
			var m := maxf(sz.x, maxf(sz.y, sz.z))
			if m < 1.6:
				_small.append([mi, 13.0 if m < 0.6 else 22.0])
	for e in _small:
		var mi: MeshInstance3D = e[0]
		if is_instance_valid(mi):
			mi.visibility_range_end = e[1] if q == 0 else float(mi.get_meta("vr_far", 0.0))
	# BASSE : les néons lointains s'éteignent plus tôt (moins de lumières à calculer par pixel)
	for l in LAMPS:
		if l.has("light"):
			l.light.distance_fade_begin = 28.0 if q == 0 else 34.0
			l.light.distance_fade_length = 6.0 if q == 0 else 8.0

func make_materials() -> void:
	SURF = load("res://shaders/surface.gdshader")
	NOISE = noise_tex()
	tex_hi = int(G.settings.get("quality", 2)) >= 3          # 4K en ULTRA seulement (1 Go de mémoire vidéo)
	for n in Mat.names("coque_"):
		var k: String = n.trim_prefix("coque_")
		SHELL[k] = Mat.info(n)
		MAT[k] = Mat.of(n)
		MAT[k].set_shader_parameter("tex_noise", NOISE)        # bruit fait au démarrage (pas un fichier)
		if tex_hi: _shell_textures(MAT[k], SHELL[k].tex, true)
	# inox brossé (liserés, plans de travail, boîtiers des LED), bureaux et paillasses : bibliothèque des matières
	for k in ["trim", "metal", "door", "dark", "painted", "cab", "cab2"]:
		MAT[k] = Mat.of("complexe_" + k)
	MAT.led = Mat.of("kit_inox")          # R5 b : boîtiers des LED en aluminium brossé
	for k in ["grate", "rubble", "rubble2"]:
		MAT[k] = Mat.of("complexe_" + k)
	for k in MAT:
		if MAT[k] is StandardMaterial3D:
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
	_bake_power()
	build_lamps()
	build_doors()
	build_obstacles()
	build_spawns_and_pipes()
	build_sas()
	build_dressing()
	build_decals()
	build_probes()

func room_at(x: float, z: float) -> Variant:
	for r in G.D.ROOMS:
		if x >= r.r[0] and x < r.r[2] and z >= r.r[1] and z < r.r[3]:
			return r
	return null

## Salles récentes (murs blancs, LED plus puissantes qui portent plus loin) ; les galeries et couloirs techniques restent glauques.
const MODERN := ["sas", "labo", "plan", "forte"]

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
		var first := LAMPS.size()
		for a in nx:
			for b in nz:
				var x: float = r[0] + (a + 0.5) * w / nx
				var z: float = r[1] + (b + 0.5) * d / nz
				if Grid.solid[Grid.cell_at(x, z)] >= Grid.WALL:
					continue
				var u := rng.randf()
				# R2 f : les galeries de service (anciennes) ont des réglettes blanc chaud, le reste du complexe blanc froid
				# survival-horror : dans les couloirs (pièces étroites), plus de néons cassés, faibles ou qui clignotent
				var corridor: bool = minf(w, d) <= 5.0
				var broken: bool = u < room.lamps.broken + (0.17 if corridor else 0.0)
				var red: bool = not broken and rng.randf() < room.lamps.red
				# un néon sur deux presque éteint : des flaques de lumière et des zones d'ombre, pas un éclairage uniforme
				var dim: bool = (nx * nz >= 2 and (a + b) % 2 == 1 or corridor and rng.randf() < 0.3) and not red and room.lamps.get("dim", true)
				var l := {"pos": Vector3(x, room.lamps.get("y", room.ceil - 0.06), z), "rk": room.lamps.get("k", 1.0), "along": "x" if w >= d else "z", "broken": broken, "red": red,
					"flick": not broken and not dim and rng.randf() < (0.22 if corridor else 0.12), "col": Color(1.0, 0.16, 0.08) if red else (Color(1.0, 0.8, 0.58) if room.zone == "galeries" else Color(0.9, 0.95, 1.0)),
					"I": 0.0 if broken else (0.12 if dim else 1.0), "pw": false, "on": 1.0, "zone": room.zone, "dim": dim, "buzz": false,
					"modern": room.zone in MODERN}
				if room.get("power", false):
					# secteur C sans courant : un néon sur trois en veilleuse rouge, les autres éteints
					l.pw = true; l.flick = false
					l.off_col = Color(1.0, 0.1, 0.05)
					l.off_I = 0.55 if (not broken and n_pw % 3 == 0) else 0.0
					n_pw += 1
				else:
					l.off_col = l.col; l.off_I = l.I
				LAMPS.append(l)
		# dans chaque pièce, un néon principal grésille un peu (intensité qui tremble, petites chutes)
		var mains := []
		for k in range(first, LAMPS.size()):
			var lk: Dictionary = LAMPS[k]
			if not lk.dim and not lk.broken and not lk.red and not lk.flick:
				mains.append(lk)
		if mains.size() >= 2:
			mains[rng.randi() % mains.size()].buzz = true

class Bucket:
	var st := SurfaceTool.new()
	var n := 0
	var bake: Callable              # R2 f : lumière précalculée (courant coupé, rétabli) à chaque sommet
	func _init(b := Callable()) -> void:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		bake = b
		if bake.is_valid():
			st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_HALF)
			st.set_custom_format(1, SurfaceTool.CUSTOM_RGBA_HALF)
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
			if bake.is_valid():
				var e: Array = bake.call(p, nrm)
				st.set_custom(0, e[0])
				st.set_custom(1, e[1])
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
	return c >= 0 and Grid.ceil[c] > 0.0 and not OWN.has(Grid.zone_of[c])

func is_room_wall(c: int) -> bool:
	return c < 0 or (Grid.ceil[c] == 0.0 and Grid.zone_of[c] != "ville")   # la ville (acte 2) : pas un mur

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
		"plan", "forte", "technique": return "f_hangar"
	return "f_c"

func wall_mats_of(room) -> Array:
	if room == null: return ["low", "wall"]
	if room.zone == "labo": return ["low_tiles", "wall"]
	if room.zone.begins_with("c"): return ["low", "wall_block"]
	if room.zone in ["galeries", "technique"]: return ["low_raw", "wall_raw"]
	return ["low", "wall"]

## Faux plafond à dalles dans les salles récentes, béton brut dans les galeries et les couloirs techniques.
func ceil_mat_of(room) -> String:
	if room == null: return "ceil"
	if room.zone in ["galeries", "technique"] or room.zone.begins_with("c"): return "ceil_raw"
	return "ceil"

func build_shell() -> void:
	var B := {}
	var runs := {}
	var g0 = Garde.prendre("coque")
	if g0 != null:                        # murs, sols et plafonds déjà assemblés (tools/windows.sh)
		for k in g0[0]:
			var am := ArrayMesh.new()
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, g0[0][k][0], [], {}, g0[0][k][1])
			_shell_mi(k, am)
		_shell_trims(g0[1]); _occluders()
		return
	_bake_field()
	for k in ["f_sas", "f_gal", "f_labo", "f_hangar", "f_c", "wall", "wall_raw", "wall_block", "low", "low_raw", "low_tiles", "ceil", "ceil_raw", "trim"]:
		B[k] = Bucket.new(_bake_at)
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
			B[ceil_mat_of(room)].quad(Vector3(x, h, z), Vector3(x + 1, h, z), Vector3(x + 1, h, z + 1), Vector3(x, h, z + 1), Vector3.DOWN, 3.0)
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
					# R2 e : plinthe, cimaise (entre le bas du mur et le haut) et moulure du plafond : profils du kit,
					# posés plus bas par longueurs de mur entières
					var line := a.x if absf(n.x) > 0.5 else a.y
					var key := "%d|%d|%.2f|%.2f|%s" % [int(n.x), int(n.z), line, h, room.zone if room else "-"]
					if not runs.has(key): runs[key] = []
					runs[key].append(minf(a.y, b.y) if absf(n.x) > 0.5 else minf(a.x, b.x))
				elif Grid.ceil[nc] < h - 0.01 and Grid.zone_of[nc] != "ville":
					var y0b: float = Grid.ceil[nc]
					B[wm[1]].quad(Vector3(a.x, y0b, a.y), Vector3(b.x, y0b, b.y), Vector3(b.x, h, b.y), Vector3(a.x, h, a.y), n, 2.0)
	var gm := {}
	for k in B:
		if B[k].n == 0: continue
		B[k].st.generate_tangents()
		var am: ArrayMesh = B[k].st.commit()
		gm[k] = [am.surface_get_arrays(0), am.surface_get_format(0)]
		_shell_mi(k, am)
	Garde.ranger("coque", [gm, runs])
	_shell_trims(runs)
	_occluders()

func _shell_mi(k: String, am: ArrayMesh) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = am; mi.material_override = MAT[k]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED if k != "trim" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi); mi.name = "shell_" + k

## Occlusion (optimisation) : chaque case de mur plein du complexe, du sol jusqu'au plafond le plus bas des salles
## qu'elle borde, cache ce qui est derrière elle. Pas de case qui touche la ville ou une zone construite ailleurs
## (bâtiments, souterrain : leurs murs ne sont pas faits ici), ni de case de porte. Cases voisines d'une même rangée
## et de même hauteur : un seul pavé. 2 cm de retrait (ce qui est posé contre le mur reste dessiné).
func _occluders() -> void:
	var g0 = Garde.prendre("occ")
	if g0 != null: Occ.boxes(self, "Occulteurs", g0); return
	var list := []
	for j in Grid.NZ:
		var run_i := -1
		var run_h := 0.0
		for i in Grid.NX + 1:
			var h := 0.0
			if i < Grid.NX:
				var c := Grid.idx(i, j)
				if is_room_wall(c) and c >= 0 and Grid.door_of[c] == null:
					var ok := true
					for dj in [-1, 0, 1]:
						for di in [-1, 0, 1]:
							var nc := Grid.idx(i + di, j + dj)
							if nc < 0 or (di == 0 and dj == 0): continue
							if is_floor_like(nc):
								if di == 0 or dj == 0:
									h = Grid.ceil[nc] if h == 0.0 else minf(h, Grid.ceil[nc])
							elif not is_room_wall(nc):
								ok = false          # la ville, ou une zone faite ailleurs
					if not ok: h = 0.0
			if run_i >= 0 and absf(h - run_h) > 0.001:
				var x0 := float(Grid.OX + run_i) + 0.02
				var x1 := float(Grid.OX + i) - 0.02
				var z := float(Grid.OZ + j)
				list.append(AABB(Vector3(x0, 0.0, z + 0.02), Vector3(x1 - x0, run_h, 0.96)))
				run_i = -1
			if h > 0.0 and run_i < 0:
				run_i = i
				run_h = h
	Occ.boxes(self, "Occulteurs", list)
	Garde.ranger("occ", list)
	print("OCCLUSION complexe : %d pavés" % list.size())

# ------------------------------------------------------------------ R2 f : lumière précalculée
## La lumière qui rebondit (sol, murs, plafond) est calculée une fois, au chargement, pour les deux états du courant :
## pour chaque case de sol, la somme des néons qu'elle voit (la grille arrête la lumière aux murs), adoucie d'une case
## à l'autre, teintée par le béton et la peinture qu'elle touche. Elle est rangée dans chaque sommet de la coque
## (CUSTOM0 : courant coupé, CUSTOM1 : rétabli) ; surface.gdshader mélange les deux selon le courant et l'ajoute
## à la lumière des néons. LightmapGI ne se calcule pas hors de l'éditeur (ni sans carte graphique) : ceci le remplace,
## au même coût en jeu (rien).
const BAKE_R := 11.0
const BAKE_K := 0.7
var _b_off := PackedColorArray()
var _b_on := PackedColorArray()
var bake_stats := ""

func _bake_field() -> void:
	var t0 := Time.get_ticks_msec()
	var N := Grid.NX * Grid.NZ
	var g0 = Garde.prendre("lumiere")
	if g0 != null and g0[0].size() == N: _b_on = g0[0]; _b_off = g0[1]; return
	_b_off.resize(N); _b_on.resize(N)
	_b_off.fill(Color(0, 0, 0)); _b_on.fill(Color(0, 0, 0))
	var nl := 0
	for l in LAMPS:
		var i_on: float = l.I
		var i_off: float = l.off_I
		if l.broken or (i_on <= 0.0 and i_off <= 0.0):
			continue
		nl += 1
		var p: Vector3 = l.pos
		var r: float = BAKE_R * l.rk
		var c_on: Color = l.col * i_on
		var c_off: Color = l.off_col * i_off * (1.8 if l.pw else 1.0)          # les veilleuses rouges : seule lumière, on la sent
		for j in range(int(floor(p.z - r)) - Grid.OZ, int(ceil(p.z + r)) - Grid.OZ + 1):
			for i in range(int(floor(p.x - r)) - Grid.OX, int(ceil(p.x + r)) - Grid.OX + 1):
				var c := Grid.idx(i, j)
				if c < 0 or not is_floor_like(c):
					continue
				var cx := Grid.OX + i + 0.5
				var cz := Grid.OZ + j + 0.5
				var d := Vector2(cx - p.x, cz - p.z).length()
				if d > r or not _sees(p.x, p.z, cx, cz):
					continue
				var dy: float = p.y - 1.0
				var g := 1.0 / (1.0 + (d * d + dy * dy) / 5.0) * (1.0 - smoothstep(r * 0.55, r, d))
				_b_on[c] += c_on * g
				_b_off[c] += c_off * g
	# la lumière rebondie est douce : deux passes de flou entre cases de sol voisines (pas à travers les murs)
	for _k in 2:
		_b_on = _blur(_b_on)
		_b_off = _blur(_b_off)
	# teinte du rebond : le béton et la peinture beige le réchauffent (froid des néons, chaud du rebond)
	for c in N:
		if not is_floor_like(c):
			continue
		var z: String = Grid.zone_of[c]
		var tint := Color(1.0, 0.86, 0.7) if z in ["galeries", "technique"] or z.begins_with("c") else (Color(0.95, 0.92, 0.86) if z == "labo" else Color(1.0, 0.9, 0.78))
		_b_on[c] = _clamp_c(_b_on[c] * tint, 1.5)
		_b_off[c] = _clamp_c(_b_off[c] * tint, 1.5)
	Garde.ranger("lumiere", [_b_on, _b_off])
	bake_stats = "%d néons, %d ms" % [nl, Time.get_ticks_msec() - t0]
	print("LUMIÈRE PRÉCALCULÉE ", bake_stats)

func _clamp_c(c: Color, m: float) -> Color:
	var k := maxf(c.r, maxf(c.g, c.b))
	return c * (m / k) if k > m else c

func _blur(a: PackedColorArray) -> PackedColorArray:
	var o := a.duplicate()
	for j in Grid.NZ:
		for i in Grid.NX:
			var c := Grid.idx(i, j)
			if not is_floor_like(c):
				continue
			var acc: Color = a[c] * 2.0
			var w := 2.0
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nc := Grid.idx(i + d.x, j + d.y)
				if nc >= 0 and is_floor_like(nc):
					acc += a[nc]; w += 1.0
			o[c] = acc / w
	return o

## Une case voit-elle le néon ? On suit la droite case par case (grille de 1 m) : un mur l'arrête.
func _sees(x0: float, z0: float, x1: float, z1: float) -> bool:
	var i := int(floor(x0)); var j := int(floor(z0))
	var i1 := int(floor(x1)); var j1 := int(floor(z1))
	var dx := x1 - x0; var dz := z1 - z0
	var si := 1 if dx > 0 else -1
	var sj := 1 if dz > 0 else -1
	var tdx := absf(1.0 / dx) if absf(dx) > 1e-6 else INF
	var tdz := absf(1.0 / dz) if absf(dz) > 1e-6 else INF
	var tx := ((i + 1 - x0) if dx > 0 else (x0 - i)) * tdx
	var tz := ((j + 1 - z0) if dz > 0 else (z0 - j)) * tdz
	var guard := 64
	while (i != i1 or j != j1) and guard > 0:
		guard -= 1
		if tx < tz:
			tx += tdx; i += si
		else:
			tz += tdz; j += sj
		if is_room_wall(Grid.cell_at(i + 0.5, j + 0.5)):
			return false
	return true

## La lumière précalculée d'un sommet (position, normale) : moyenne des cases de sol devant lui.
func _bake_at(p: Vector3, nrm: Vector3) -> Array:
	var q := p + nrm * 0.3
	var a := Color(0, 0, 0); var b := Color(0, 0, 0)
	var w := 0
	for o: Vector2 in [Vector2(-0.45, -0.45), Vector2(0.45, -0.45), Vector2(-0.45, 0.45), Vector2(0.45, 0.45)]:
		var c := Grid.cell_at(q.x + o.x, q.z + o.y)
		if c >= 0 and is_floor_like(c):
			a += _b_off[c]; b += _b_on[c]; w += 1
	if w == 0:
		return [Color(0, 0, 0, 1), Color(0, 0, 0, 1)]
	# le plafond reçoit moins de rebond que le sol (les réglettes éclairent vers le bas) ; le haut des murs un peu moins
	var k := 0.4 if nrm.y < -0.5 else (1.0 if nrm.y > 0.5 else lerpf(0.95, 0.7, clampf(p.y / 4.0, 0.0, 1.0)))
	a = a * (k / w); b = b * (k / w)
	a.a = 1.0; b.a = 1.0
	return [a, b]

## Le courant (0 coupé → 1 rétabli) dans les matières de la coque.
func _bake_power() -> void:
	for k in SHELL:
		var m = MAT.get(k)
		if m is ShaderMaterial:
			m.set_shader_parameter("power", power)
			m.set_shader_parameter("bake_k", BAKE_K)

## Les profils du kit le long des murs du complexe : runs = {« normale|ligne|hauteur|zone » : [début de chaque mètre]}.
func _shell_trims(runs: Dictionary) -> void:
	var kb := Kit.Batch.new()
	var trim := {"peinture": MAT.trim, "metal": MAT.trim}
	var inox := {"peinture": Mat.of("kit_inox")}
	var sale := {"peinture": Mat.of("kit_peinture_sale")}
	var dark := {"peinture": MAT.dark}
	for key: String in runs:
		var p := key.split("|")
		var n := Vector3(float(p[0]), 0, float(p[1]))
		var line := float(p[2])
		var h := float(p[3])
		var zone := p[4]
		var starts: Array = runs[key]
		starts.sort()
		var segs := []
		for s: float in starts:
			if not segs.is_empty() and absf(segs[-1][1] - s) < 0.01: segs[-1][1] = s + 1.0
			else: segs.append([s, s + 1.0])
		var modern := MODERN.has(zone)
		for sg in segs:
			var a := Vector3(line, 0, sg[0]) if absf(n.x) > 0.5 else Vector3(sg[0], 0, line)
			var b := Vector3(line, 0, sg[1]) if absf(n.x) > 0.5 else Vector3(sg[1], 0, line)
			kb.run("plinthe", a, b, n, inox if zone == "labo" else (sale if modern else dark))
			kb.run("moulure", a + Vector3(0, 1.08, 0), b + Vector3(0, 1.08, 0), n, trim)
			if modern:
				kb.run("moulure", a + Vector3(0, h - 0.07, 0), b + Vector3(0, h - 0.07, 0), n, sale)
	kb.commit(self, "Kit_coque")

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

## 2026 : réglettes LED (boîtier fin en aluminium, diffuseur opale qui s'allume), à la place des vieux tubes.
const LED_E := 3.4          # éclat du diffuseur (la surface allumée est plus grande que deux tubes)
func build_lamps() -> void:
	var housing := Bloc.box(Vector3(1.5, 0.045, 0.24))
	var diff := Bloc.box(Vector3(1.42, 0.012, 0.17))
	var edge := Bloc.box(Vector3(1.52, 0.02, 0.012))
	for l in LAMPS:
		var g := Node3D.new()
		g.position = l.pos
		if l.along == "z":
			g.rotation.y = PI / 2
		add_child(g)
		var hm := MeshInstance3D.new(); hm.mesh = housing; hm.material_override = MAT.led; hm.position.y = 0.02; g.add_child(hm)
		for s in [-1, 1]:
			var em := MeshInstance3D.new(); em.mesh = edge; em.material_override = MAT.metal; em.position = Vector3(0, -0.006, s * 0.12); g.add_child(em)
		l.tubes = []
		var t := MeshInstance3D.new(); t.mesh = diff; t.position = Vector3(0, -0.008, 0)
		t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(t)
		l.tubes.append(t)
		if l.broken:
			g.rotation.x = rng.randf_range(-0.25, 0.25)        # néon cassé, de travers
		var L := OmniLight3D.new()
		L.position = l.pos + Vector3(0, -0.22, 0)
		L.omni_range = 10.0
		L.omni_attenuation = 1.45 if l.modern else 1.9
		L.light_size = 0.12
		L.shadow_bias = 0.04
		L.shadow_normal_bias = 1.5
		L.light_volumetric_fog_energy = 0.7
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

## Force des réglettes. En OpenGL, 8 lumières au plus par objet : elles doivent être fortes ; en Vulkan elles s'ajoutent
## toutes, et 5,2 donnait des murs blancs où l'on ne voyait plus rien.
var led_k := 5.2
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
	L.light_energy = I * (led_k if not l.red and not (l.pw and power < 0.5) else 1.8) * light_range_k * l.rk * (1.25 if l.modern else 1.0)
	L.omni_range = (9.0 if l.dim else 11.5) * l.rk * (1.12 if l.modern else 1.0)
	var em := Color(c.r / I, c.g / I, c.b / I)
	if l.buzz:
		if not l.has("bmat"):
			l.bmat = tube_mat(em, LED_E).duplicate()
		l.bmat.emission = em
		l.bmat.emission_energy_multiplier = LED_E * I
		l.base_e = L.light_energy
		l.base_i = I
		for t in l.tubes: t.material_override = l.bmat
		return
	for t in l.tubes: t.material_override = tube_mat(em, LED_E * I)

func _apply_lamps(all: bool) -> void:
	for l in LAMPS:
		if all or l.pw:
			_apply_lamp(l)

## Coupure (étape 10, peur.gd) : les néons à moins de r mètres clignotent, s'éteignent dur secondes, puis reviennent.
var bo_t := -1.0
var bo_len := 0.0
var bo_lamps: Array = []

func blackout(pos: Vector3, r: float, dur: float) -> void:
	_bo_end()
	bo_lamps = []
	for l in LAMPS:
		if not l.broken and l.pos.distance_to(pos) < r:
			l.bo = true
			bo_lamps.append(l)
	bo_t = 0.0; bo_len = dur
	if bo_lamps.size() > 0: Sfx.play3d("relay", pos + Vector3(0, 2.5, 0), -4.0)

func _bo_end() -> void:
	for l in bo_lamps:
		l.bo = false
		l.on = 1.0
		_apply_lamp(l)
	bo_lamps = []
	bo_t = -1.0

func _bo_tick(dt: float, t: float) -> void:
	if bo_t < 0.0: return
	bo_t += dt
	if bo_t >= bo_len:
		_bo_end(); return
	var k := 0.0
	var flick := sin(t * 47.0) + sin(t * 19.0 + 1.0) > 0.3
	if bo_t < 0.7: k = 1.0 if flick else 0.04                     # ça grésille
	elif bo_t > bo_len - 0.6: k = 1.0 if flick else 0.1           # ça revient
	for l in bo_lamps:
		if absf(l.on - k) > 0.01:
			l.on = k
			_apply_lamp(l)

func update_lights(dt: float, cam_pos: Vector3, t: float) -> void:
	if power != _power_was:
		var back := _power_was >= 0.0
		_power_was = power
		_apply_lamps(false)
		_bake_power()
		if back:
			refresh_probes()
	_bo_tick(dt, t)
	# néons qui clignotent
	for i in LAMPS.size():
		var l: Dictionary = LAMPS[i]
		if not l.flick or l.get("bo", false):
			continue
		var on := 1.0 if sin(t * 13.0 + i * 7) + sin(t * 3.1 + i) > -0.6 else 0.06
		if on != l.on:
			l.on = on
			_apply_lamp(l)
	# néons qui grésillent : petite vibration permanente et, de temps en temps, une chute brève
	for i in LAMPS.size():
		var l: Dictionary = LAMPS[i]
		if not l.buzz or not l.has("base_e") or not l.light.visible:
			continue
		var k := 0.93 + 0.04 * sin(t * 50.0 + i) + 0.03 * sin(t * 31.7 + i * 3.0)
		if sin(t * 0.83 + i * 5.1) > 0.985 or sin(t * 1.37 + i * 2.3) > 0.993:
			k = 0.25 + 0.2 * absf(sin(t * 90.0))
		l.light.light_energy = l.base_e * k
		l.bmat.emission_energy_multiplier = LED_E * k * l.base_i
	# ombres : seulement les néons principaux les plus proches (le reste éclaire sans ombre)
	_pool_t -= dt
	if _pool_t <= 0.0:
		_pool_t = 0.3
		# dehors, les néons du complexe ne font plus d'ombres : cachées derrière la façade, elles redessinaient toute la
		# rue trois fois (6 millions de triangles sur 13 par image)
		var dehors: bool = G.act2 != null and G.act2.outside > 0.6
		if flood: flood.shadow_enabled = shadow_lights > 0 and not dehors
		var near := []
		for l in LAMPS:
			if l.light.visible and not l.dim:
				near.append([l, l.pos.distance_squared_to(cam_pos)])
			elif l.light.shadow_enabled:
				l.light.shadow_enabled = false
		near.sort_custom(func(a, b): return a[1] < b[1])
		for k in near.size():
			var L: OmniLight3D = near[k][0].light
			var want: bool = not dehors and k < shadow_lights and near[k][1] < 26.0 * 26.0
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
	mi.mesh = Bloc.box(Vector3(w, h, d), 0.006)          # R5 b : pièce taillée (scripts/bloc.gd)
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
			t1.position = Vector3(0, 1.72 - h / 2.0, s * 0.158); t1.rotation.y = 0.0 if s > 0 else PI; slab.add_child(t1)
			var sub := "S'OUVRE AVEC LA TURBINE" if d.get("portal", false) else "CONDAMNÉE" if d.get("sealed", false) else ("ACCÈS VERROUILLÉ" if d.get("locked", false) else ACCES.sign(d))
			var t2 := label(sub, 46, Color("#ff8a7a") if d.get("locked", false) else Color("#ffd84a"))
			t2.position = Vector3(0, 1.5 - h / 2.0, s * 0.158); t2.rotation.y = 0.0 if s > 0 else PI; slab.add_child(t2)
			# voyant au-dessus
			var led := MeshInstance3D.new()
			var lm := Bloc.box(Vector3(0.3, 0.08, 0.05)); led.mesh = lm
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
		d.anim = minf(1.0, d.anim + dt / float(d.get("t_open", 1.6)))
		var k2 := G.smooth(d.anim)
		d.mesh.slab.position.y = d.h / 2.0 + k2 * (d.h - 0.2)
		if d.anim >= 1.0:
			d.mesh.slab.visible = false

# ------------------------------------------------------------------ obstacles et accessoires
func prop(name: String) -> Node3D:
	if not _props.has(name):
		# Poly Haven (CC0), sinon le mobilier de 2026 du labo (Sketchfab, CC BY) : par le catalogue (cat.gd)
		# un id complet du catalogue (« hopital/lit ») est pris tel quel
		var id := (name if Cat.has(name) else "") if "/" in name else Cat.first(["ph/" + name, "labo/" + name])
		_props[name] = Cat.scene(id) if id != "" else null
		if id == "" and not "/" in name: Cat.path("ph/" + name)          # noté comme manquant pour --check
		if _props[name] and LABO_TEX.has(name):
			_retex(_props[name], LABO_TEX[name])
	var ps: PackedScene = _props[name]
	var n: Node3D = ps.instantiate() if ps else Node3D.new()
	if name == "armoire_labo":
		# portes vitrées arrachées (elles étaient mal placées dans le modèle) : on voit les étagères
		for mi in n.find_children("*_door_*", "MeshInstance3D", true, false):
			mi.visible = false
	return n

## Textures refaites en français (tools/labo_textures.py) : [ancienne texture, nouvelle, texture d'émission ou ""].
const LABO_TEX := {
	"panneaux_virus": [["panneaux_virus_0.webp", "panneaux_virus_0_fr.webp", ""], ["panneaux_virus_3.webp", "panneaux_virus_3_fr.webp", ""]],
	"ordinateur": [["ordinateur_0.webp", "ordinateur_0_fr.webp", "ordinateur_em.webp"]],
}

## Les matériaux d'un modèle importé sont partagés par toutes ses copies : on les change une seule fois au chargement.
func _retex(ps: PackedScene, rules: Array, dir := "res://assets/labo_fr/") -> void:
	var n := ps.instantiate()
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = mi.mesh
		for si in mesh.get_surface_count():
			var m := mesh.surface_get_material(si) as BaseMaterial3D
			if m == null or m.albedo_texture == null:
				continue
			for r in rules:
				if m.albedo_texture.resource_path.get_file() == r[0]:
					m.albedo_texture = load(dir + r[1])
					if r[2] != "":
						m.emission_enabled = true
						m.emission_texture = load(dir + r[2])
						m.emission = Color(1, 1, 1)
						m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
						m.emission_energy_multiplier = 1.6
	n.free()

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

## Écran mural allumé (état des secteurs, alerte) : cadre noir fin, image qui brille (tools/labo_textures.py).
var _screen_mat: StandardMaterial3D
func wall_screen(w: float, h: float) -> Node3D:
	if _screen_mat == null:
		_screen_mat = StandardMaterial3D.new()
		var t: Texture2D = load("res://assets/labo_fr/ecran_mural.webp")
		_screen_mat.albedo_color = Color(0.02, 0.02, 0.03)
		_screen_mat.emission_enabled = true
		_screen_mat.emission_texture = t
		_screen_mat.emission = Color(1, 1, 1)
		_screen_mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY      # l'image seule (pas blanc + image)
		_screen_mat.emission_energy_multiplier = 1.5
		_screen_mat.roughness = 0.18
		_screen_mat.metallic_specular = 0.6
	var g := Node3D.new()
	var frame := plate(w, h, 0.05, MAT.dark)
	frame.position = Vector3(0, h / 2, 0)
	g.add_child(frame)
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new(); qm.size = Vector2(w - 0.05, (w - 0.05) * 9.0 / 16.0)
	q.mesh = qm
	q.material_override = _screen_mat
	q.position = Vector3(0, h / 2, 0.026)
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(q)
	return g

## Copie d'un modèle mise à l'échelle pour tenir dans sx × sy × sz, posée au sol, centrée.
func fit(name: String, sx: float, sy: float, sz: float, stretch := false) -> Node3D:
	if name == "ecran":
		return wall_screen(sx, sy)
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

## Sur les paillasses et les bureaux de 2026 : postes d'analyse, microscopes, masques à gaz, verrerie, classeurs.
const LAB_PROPS := ["ordinateur", "microscope", "chemistry_set", "ordinateur", "bunsen_burner", "medical_box", "microscope", "binder_notebook", "masque_gaz", "office_notepads"]
const DESK_PROPS := ["ordinateur", "masque_gaz", "clipboard", "binder_notebook", "medical_box", "office_notepads"]
## Ces objets ont une face avant (écran) : tournés vers l'allée, pas au hasard.
const FACING := ["ordinateur", "microscope"]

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
		# R3 : la matière pour les impacts (cartons et bacs : bois, sonore et sourd ; fûts, meubles et étagères : métal)
		var om: int = {"crate": Grid.M_BOIS, "crate2": Grid.M_BOIS, "crates": Grid.M_BOIS, "box": Grid.M_BOIS}.get(o.kind, Grid.M_BETON if o.kind == "rubble" else Grid.M_METAL)
		Grid.set_mat(r[0], r[1], r[2], r[3], om)
		match o.kind:
			"crate":
				# deux bacs en plastique empilés
				var m := fit("plastic_crate_02", 0.9, h * 0.5, 0.9); m.rotation.y = ry; g.add_child(m)
				var m2 := fit("plastic_crate_02", 0.9, h * 0.5, 0.9); m2.position.y = h * 0.5; m2.rotation.y = ry + rng.randf_range(-0.3, 0.3); g.add_child(m2)
			"crate2":
				# cartons de matériel
				var m := fit("cardboard_box_01", 0.95, h * 0.58, 0.95); m.rotation.y = ry; g.add_child(m)
				var m2 := fit("cardboard_box_01", 0.7, h * 0.42, 0.7); m2.position.y = h * 0.58; m2.rotation.y = rng.randf() * 6.0; g.add_child(m2)
			"barrel":
				var m := fit("Barrel_01" if rng.randf() < 0.5 else "barrel_03", 0.8, h, 0.8); m.rotation.y = rng.randf() * 6.0; g.add_child(m)
			"crates":
				for k in int(w * d):
					var m := fit("plastic_crate_02" if k % 2 == 0 else "cardboard_box_01", 0.95, 0.62, 0.95)
					m.position = Vector3(-w / 2 + 0.5 + (k % int(w)), 0, -d / 2 + 0.5 + floor(k / w)); m.rotation.y = rng.randf() * 0.4; g.add_child(m)
				var top := fit("cardboard_box_01", 0.8, h - 0.62, 0.8); top.position.y = 0.62; top.rotation.y = 0.5; g.add_child(top)
			"desk", "bench":
				var lab: bool = o.kind == "bench"
				var tp := plate(w - 0.06, 0.06, d - 0.06, MAT.metal); tp.position.y = h - 0.03; g.add_child(tp)
				var body := plate(w - 0.22, h - 0.1, d - 0.26, MAT.cab if lab else MAT.painted); body.position.y = (h - 0.1) / 2; g.add_child(body)
				# tiroirs / portes du meuble
				var along := w >= d
				var L := w if along else d
				for k in int(L / 0.8):
					var pos := -L / 2 + 0.4 + k * 0.8 + 0.05
					for s in [1, -1]:
						var dr := plate(0.68 if along else 0.02, h - 0.3, 0.02 if along else 0.68, MAT.cab2 if lab else MAT.dark)
						dr.position = Vector3(pos if along else s * (w / 2 - 0.12), (h - 0.1) / 2, s * (d / 2 - 0.12) if along else pos)
						g.add_child(dr)
				# objets posés dessus
				var n := int(L / 1.25)
				for k in n:
					var pool: Array = LAB_PROPS if lab else DESK_PROPS
					var kind: String = pool[rng.randi() % pool.size()]
					var m := fit(kind, 0.55, 0.45, 0.4)
					var along_pos := -L / 2 + 0.8 + k * (L - 1.2) / maxf(1, n - 1) + rng.randf_range(-0.2, 0.2)
					m.position = Vector3(along_pos if along else rng.randf_range(-0.15, 0.15), h, rng.randf_range(-0.15, 0.15) if along else along_pos)
					var side := 1.0 if rng.randf() < 0.5 else -1.0
					if kind in FACING:
						# l'écran (face +Z du modèle) regarde un côté de la paillasse
						m.rotation.y = (0.0 if side > 0 else PI) + (0.0 if along else PI / 2) + rng.randf_range(-0.25, 0.25)
					else:
						m.rotation.y = rng.randf() * 6.0
					g.add_child(m)
					# une chaise de bureau devant les postes et les microscopes
					if kind in FACING and rng.randf() < 0.75:
						var ch := fit("chaise_bureau", 0.62, 1.0, 0.62)
						var off := d / 2 + 0.42 if along else w / 2 + 0.42
						ch.position = Vector3(along_pos + rng.randf_range(-0.15, 0.15), 0, side * off) if along else Vector3(side * off, 0, along_pos + rng.randf_range(-0.15, 0.15))
						# l'assise (face +Z) tournée vers la paillasse, un peu de travers
						ch.rotation.y = (PI if side > 0 else 0.0) + (0.0 if along else PI / 2) + rng.randf_range(-0.6, 0.6)
						g.add_child(ch)
			"rubble":
				# éboulement : blocs de béton tombés du plafond, ferraille (le couloir s'arrête là)
				for k in 22:
					var s := 0.25 + rng.randf() * 0.6
					var m := plate(s * (1 + rng.randf()), s * (0.6 + rng.randf() * 0.6), s * (1 + rng.randf()), MAT.rubble if k % 4 else MAT.dark)
					m.position = Vector3((rng.randf() - 0.5) * (w - 0.3), rng.randf() * h * (1 - k / 26.0), (rng.randf() - 0.5) * (d - 0.2))
					m.rotation = Vector3(rng.randf() * 0.8, rng.randf() * 3, rng.randf() * 0.8)
					g.add_child(m)
				for k in 5:
					var bar := MeshInstance3D.new(); var cm := Bloc.cyl(0.012, 1.2 + rng.randf(), 14, 0.004, 0.012)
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
						var kind: String = ["cardboard_box_01", "plastic_crate_02", "masque_gaz", "industrial_pastic_container", "medical_box", "binder_notebook"][rng.randi() % 6]
						var it := fit(kind, 0.7, 0.55, 0.45)
						it.position = m.position + Vector3(rng.randf_range(-0.15, 0.15), y + 0.02, rng.randf_range(-0.05, 0.05))
						it.rotation.y = rng.randf_range(-0.4, 0.4) + (0.0 if along else PI / 2)
						g.add_child(it)
			_:
				pass   # (anciens : caisse mystère et distributeurs de sérums, retirés par la refonte H1 et H3)

# brèches : grille au sol (les zombies en sortent) et tuyaux au plafond
func build_spawns_and_pipes() -> void:
	var grate := Bloc.box(Vector3(1.15, 0.04, 1.15))
	var hole := PlaneMesh.new(); hole.size = Vector2(1.1, 1.1)
	for s in G.D.SPAWNS:
		if s.get("nogrille", false): continue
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
			if not Grid.walkable(c) or Grid.door_of[c] != null or OWN.has(Grid.zone_of[c]):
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
	# [modèle, largeur, hauteur, profondeur, hauteur de pose (murs), rotation en plus (face avant du modèle)]
	var WALL_ITEMS := [["fire_alarm", 0.25, 0.3, 0.15, 1.55], ["power_box_01", 0.5, 0.6, 0.25, 1.35], ["utility_box_01", 0.6, 0.8, 0.3, 1.2],
		["security_light", 0.3, 0.3, 0.3, 2.4], ["security_camera_01", 0.35, 0.3, 0.5, 2.6], ["extincteur", 0.32, 0.6, 0.22, 0.75],
		["panneaux_virus", 0.72, 0.84, 0.03, 1.45], ["wall_clock", 0.35, 0.35, 0.1, 2.2], ["ecran", 1.5, 0.89, 0.05, 1.45],
		["ecran", 1.5, 0.89, 0.05, 1.45]]
	var WALL_RAW := [["fire_alarm", 0.25, 0.3, 0.15, 1.55], ["power_box_01", 0.5, 0.6, 0.25, 1.35], ["utility_box_01", 0.6, 0.8, 0.3, 1.2],
		["industrial_caged_sconce", 0.25, 0.35, 0.25, 2.1], ["security_light", 0.3, 0.3, 0.3, 2.4], ["extincteur", 0.32, 0.6, 0.22, 0.75]]
	var FLOOR_ITEMS := [["baie_serveurs", 0.65, 2.0, 0.65, 0.0, PI], ["armoire_labo", 1.0, 1.9, 0.42], ["chaise_bureau", 0.62, 1.0, 0.62, 0.0, PI],
		["cardboard_box_01", 0.6, 0.5, 0.6], ["plastic_crate_02", 0.6, 0.45, 0.45], ["industrial_pastic_container", 0.7, 1.0, 0.6],
		["baie_serveurs", 0.65, 2.0, 0.65, 0.0, PI], ["metal_trash_can", 0.45, 0.7, 0.45]]
	var FLOOR_RAW := [["cardboard_box_01", 0.6, 0.5, 0.6], ["propane_tank", 0.4, 1.1, 0.4], ["hand_truck", 0.6, 1.2, 0.5],
		["metal_tool_chest", 0.7, 1.0, 0.5], ["portable_generator", 0.8, 0.7, 0.6], ["plastic_crate_02", 0.6, 0.45, 0.45],
		["small_lpg_tank", 0.35, 0.6, 0.35], ["tool_cart", 0.8, 1.0, 0.5], ["worn_metal_rack", 1.0, 1.9, 0.45]]
	spots.shuffle()
	var n_wall := 0
	var n_floor := 0
	for s in spots:
		if used.has(s.c) or _taken.has(s.c) or near_door.call(s.x, s.z):
			continue
		var ry := atan2(s.n.x, s.n.z)
		var room = room_at(s.x, s.z)
		var raw: bool = room == null or room.zone in ["galeries", "technique"] or room.zone.begins_with("c")
		if n_wall < 70 and rng.randf() < 0.22:
			var pool: Array = WALL_RAW if raw else WALL_ITEMS
			var it: Array = pool[rng.randi() % pool.size()]
			var m := fit(it[0], it[1], it[2], it[3])
			var base: Vector3 = Vector3(s.x, it[4], s.z) - s.n * 0.5
			m.position = base + s.n * (it[3] * 0.5 + 0.01)
			m.rotation.y = ry
			add_child(m)
			n_wall += 1
			used[s.c] = true
		elif n_floor < 55 and rng.randf() < 0.12 and Grid.solid[s.c] == 0.0 and _roomy(s.x, s.z):
			var pool: Array = FLOOR_RAW if raw else FLOOR_ITEMS
			var it: Array = pool[rng.randi() % pool.size()]
			var m := fit(it[0], it[1], it[2], it[3])
			m.position = Vector3(s.x, 0, s.z) - s.n * (0.5 - it[3] * 0.5 - 0.04)
			m.rotation.y = ry + (it[5] if it.size() > 5 else 0.0) + rng.randf_range(-0.2, 0.2)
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

# ------------------------------------------------------------------ sondes de reflets
## Une sonde par pièce assez grande : les sols, le métal et l'arme reflètent la pièce où l'on est (projection en boîte).
func build_probes() -> void:
	var q := int(G.settings.get("quality", 2))
	for room in G.D.ROOMS:
		var r: Array = room.r
		var w: float = r[2] - r[0]
		var d: float = r[3] - r[1]
		var h: float = room.ceil
		if w * d < 16.0:
			continue
		var p := ReflectionProbe.new()
		p.size = Vector3(w + 0.4, h + 0.3, d + 0.4)
		p.position = Vector3((r[0] + r[2]) * 0.5, h * 0.5, (r[1] + r[3]) * 0.5)
		p.origin_offset = Vector3(0, minf(1.7, h - 0.4) - h * 0.5, 0)
		p.box_projection = true
		p.interior = true
		p.enable_shadows = true
		p.update_mode = ReflectionProbe.UPDATE_ONCE
		p.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
		p.cull_mask = 1
		p.max_distance = maxf(w, d) + 2.0
		p.blend_distance = 0.8
		p.mesh_lod_threshold = 2.0
		p.visible = q >= 2
		add_child(p)
		probes.append(p)

## Le courant revient : les sondes refont leur image (petite modification qui les marque à refaire).
func refresh_probes() -> void:
	for p in probes:
		p.max_distance += 0.01 if int(p.max_distance * 100.0) % 2 == 0 else -0.01

# ------------------------------------------------------------------ décalcomanies : humidité, fissures, saleté, sang
var _dtex := {}
func dtex(name: String) -> Texture2D:
	if not _dtex.has(name):
		var p := "res://assets/decals/%s.png" % name
		_dtex[name] = load(p) if ResourceLoader.exists(p) else null
	return _dtex[name]

## Décalcomanie posée sur une surface de normale n (vers la pièce) : w × h mètres, tournée de rot autour de n.
func decal(name: String, pos: Vector3, n: Vector3, w: float, h: float, rot := 0.0, col := Color.WHITE, keep := false) -> Decal:
	var t := dtex(name)
	if t == null:
		return null
	var d := Decal.new()
	d.texture_albedo = t
	var nt := dtex(name + "_nor")
	if nt:
		d.texture_normal = nt
	d.size = Vector3(w, 0.5, h)
	var z := Vector3.DOWN if absf(n.y) < 0.5 else Vector3.BACK
	var bas := Basis(n.cross(z), n, z)
	if rot != 0.0:
		bas = bas.rotated(n, rot)
	d.transform = Transform3D(bas, pos)
	d.modulate = col
	d.upper_fade = 0.3
	d.lower_fade = 0.3
	d.normal_fade = 0.35
	d.cull_mask = 1
	d.distance_fade_enabled = true
	d.distance_fade_begin = 30.0
	d.distance_fade_length = 8.0
	d.set_meta("keep", keep)
	d.visible = keep or int(G.settings.get("quality", 2)) >= 1
	add_child(d)
	decals.append(d)
	return d

## Sur un mur : x, z = case de sol devant le mur, n = normale du mur, y = hauteur du centre.
func wall_decal(name: String, x: float, z: float, n: Vector3, y: float, w: float, h: float, rot := 0.0, col := Color.WHITE, keep := false) -> Decal:
	var p := Vector3(x, y, z) - n * 0.48
	return decal(name, p, n, w, h, rot, col, keep)

func floor_decal(name: String, x: float, z: float, s: float, rot := 0.0, col := Color.WHITE, keep := false) -> Decal:
	return decal(name, Vector3(x, 0.0, z), Vector3.UP, s, s, rot, col, keep)

func _shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = a[i]; a[i] = a[j]; a[j] = tmp

## Partout ailleurs que dans le sas (habillé à la main) : coulures d'humidité sous le plafond, fissures, saleté au pied
## des murs, coulures de rouille, traces de sang ; au sol : rapiéçages, saleté, sang, suie autour des brèches.
func build_decals() -> void:
	var spots := wall_spots()
	_shuffle(spots)
	var nw := 0
	for s in spots:
		if nw >= 240:
			break
		var room = room_at(s.x, s.z)
		if room == null or room.zone == "sas":
			continue
		var h: float = Grid.ceil[s.c]
		var u := rng.randf()
		var tint := Color.from_hsv(0.0, 0.0, rng.randf_range(0.75, 1.0))
		if u < 0.07:
			var w := rng.randf_range(1.8, 2.8)
			wall_decal("leak_%d" % (rng.randi() % 3), s.x, s.z, s.n, h - w * 0.25 + 0.02, w, w * 0.5, 0.0, tint)
		elif u < 0.11:
			var w := rng.randf_range(0.9, 1.6)
			wall_decal("crack_%d" % (rng.randi() % 3), s.x, s.z, s.n, rng.randf_range(1.4, h - 0.9), w, w, rng.randf() * TAU, tint)
		elif u < 0.17:
			wall_decal("dirt_%d" % (rng.randi() % 2), s.x, s.z, s.n, 0.3, rng.randf_range(1.6, 2.4), 1.3, 0.0, tint)
		elif u < 0.20:
			wall_decal("rust_drip", s.x + rng.randf_range(-0.3, 0.3) * absf(s.n.z), s.z + rng.randf_range(-0.3, 0.3) * absf(s.n.x), s.n, 1.75, 0.28, 1.1)
		elif u < 0.225:
			var w := rng.randf_range(0.8, 1.2)
			wall_decal("blood_wall_%d" % (rng.randi() % 3), s.x, s.z, s.n, rng.randf_range(1.0, 1.5), w, w, 0.0, Color.WHITE, true)
		else:
			continue
		nw += 1
	# sol
	var cells := []
	for j in Grid.NZ:
		for i in Grid.NX:
			var c := Grid.idx(i, j)
			if Grid.walkable(c) and Grid.door_of[c] == null and not OWN.has(Grid.zone_of[c]):
				cells.append(Vector2(Grid.OX + i + 0.5, Grid.OZ + j + 0.5))
	_shuffle(cells)
	var nf := 0
	for v in cells:
		if nf >= 130:
			break
		var room = room_at(v.x, v.y)
		if room == null or room.zone == "sas":
			continue
		var u := rng.randf()
		var x: float = v.x + rng.randf_range(-0.3, 0.3)
		var z: float = v.y + rng.randf_range(-0.3, 0.3)
		if u < 0.035:
			floor_decal("floor_patch", x, z, rng.randf_range(1.0, 1.8), rng.randf() * TAU, Color.from_hsv(0.0, 0.0, rng.randf_range(0.8, 1.0)))
		elif u < 0.065:
			floor_decal("dirt_%d" % (rng.randi() % 2), x, z, rng.randf_range(1.5, 2.6), rng.randf() * TAU)
		elif u < 0.075:
			floor_decal("blood_floor_%d" % (rng.randi() % 2), x, z, rng.randf_range(1.0, 1.8), rng.randf() * TAU, Color.WHITE, true)
		else:
			continue
		nf += 1
	# brèches : suie et sang séché autour de la grille d'où sortent les zombies
	for s in G.D.SPAWNS:
		var room = room_at(s.x + 0.5, s.z + 0.5)
		if (room != null and room.zone == "sas") or s.get("nogrille", false):
			continue
		floor_decal("soot_0", s.x + 0.5, s.z + 0.5, 2.6, rng.randf() * TAU, Color(1, 1, 1, 0.8))
		if rng.randf() < 0.5:
			floor_decal("blood_floor_%d" % (rng.randi() % 2), s.x + 0.5 + rng.randf_range(-0.8, 0.8), s.z + 0.5 + rng.randf_range(-0.8, 0.8), 1.2, rng.randf() * TAU, Color.WHITE, true)

# ------------------------------------------------------------------ le sas d'entrée, habillé à la main
var _kit := {}
## Le maillage d'une pièce d'un modèle en kit (câbles, gaines…), dans son propre repère.
func kit_mesh(name: String, part: String) -> Mesh:
	var key := name + "/" + part
	if not _kit.has(key):
		var o := prop(name)
		var mi := o.find_child(part, true, false) as MeshInstance3D
		if mi == null:
			mi = o.find_child(part + "*", true, false) as MeshInstance3D
		_kit[key] = mi.mesh if mi else null
		o.free()
	return _kit[key]

## Pose une pièce de kit : bas = axes X, Y, Z du maillage dans le monde ; k = couleur plus sombre (1 = d'origine),
## metal = part de métal gardée (les gaines trop brillantes sous les néons).
func kit_at(name: String, part: String, bas: Basis, pos: Vector3, k := 1.0, metal := 1.0) -> MeshInstance3D:
	var m := kit_mesh(name, part)
	if m == null:
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.transform = Transform3D(bas, pos)
	if k != 1.0 or metal != 1.0:
		for s in m.get_surface_count():
			mi.set_surface_override_material(s, _dulled(m.surface_get_material(s), k, metal))
	add_child(mi)
	return mi

var _dull := {}
func _dulled(src: Material, k: float, metal: float) -> Material:
	if not (src is BaseMaterial3D):
		return src
	var key := "%d/%.2f/%.2f" % [src.get_instance_id(), k, metal]
	if not _dull.has(key):
		var mm: BaseMaterial3D = src.duplicate()
		mm.albedo_color = mm.albedo_color * Color(k, k, k)
		mm.metallic = mm.metallic * metal
		_dull[key] = mm
	return _dull[key]

## Groupe de pièces d'un kit (noms qui commencent par pre), posé au sol et centré.
func kit_group(name: String, pre: String) -> Node3D:
	var o := prop(name)
	var g := Node3D.new()
	var parts := o.find_children(pre + "*", "MeshInstance3D", true, false)
	for mi in parts:
		var t := _rel(o, mi)
		mi.owner = null
		mi.get_parent().remove_child(mi)
		mi.transform = t
		g.add_child(mi)
	o.free()
	var bb := aabb_of(g)
	var off := Vector3(bb.get_center().x, bb.position.y, bb.get_center().z)
	for c in g.get_children():
		c.position -= off
	return g

var _retex_mats := {}
## Remplace l'image (couleurs) d'un modèle par une des nôtres, en gardant son relief et sa rugosité.
func retex(n: Node3D, img: String) -> void:
	var t := dtex(img)
	if t == null:
		return
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		for k in (mi as MeshInstance3D).mesh.get_surface_count():
			var src = (mi as MeshInstance3D).get_active_material(k)
			if not (src is BaseMaterial3D):
				continue
			var key := img + str(src.get_instance_id())
			if not _retex_mats.has(key):
				var mm: BaseMaterial3D = src.duplicate()
				mm.albedo_texture = t
				_retex_mats[key] = mm
			(mi as MeshInstance3D).set_surface_override_material(k, _retex_mats[key])

## Cases occupées : obstacle de hauteur h (le joueur et les zombies contournent), pas d'autre habillage dessus.
func block(x0: float, z0: float, x1: float, z1: float, h: float) -> void:
	for j in range(floori(z0), ceili(z1)):
		for i in range(floori(x0), ceili(x1)):
			var c := Grid.cell_at(i + 0.5, j + 0.5)
			if c < 0:
				continue
			_taken[c] = true
			if h > 0.0 and Grid.solid[c] < h:
				Grid.solid[c] = h

## Câble électrique le long d'un mur (n = normale du mur, t = sens du câble), de a sur une longueur L, attaches régulières.
func cable_run(a: Vector3, t: Vector3, n: Vector3, L: float, double := true) -> void:
	# câbles sous gaine épaisse (×2,2) : à 4 m de haut, les fins câbles du kit ne se voyaient plus
	var part := "cable_double_alt_long" if double else "cable_straight_long"
	var seg := 1.83
	var th := 2.2
	var k := 0
	while k * seg < L - 0.05:
		var ln := minf(seg, L - k * seg)
		var p := a + t * (k * seg)
		kit_at("modular_electric_cables", part, Basis(n * th, t * (ln / 0.61), n.cross(t) * th), p, 0.45)
		kit_at("modular_electric_cables", "cable_double_mount" if double else "cable_mount", Basis(n * th, t * th, n.cross(t) * th), p + t * 0.3, 0.55)
		k += 1

## Rien n'est laissé au hasard ici : c'est la première pièce que le joueur voit. Barrières en béton devant la sortie condamnée,
## projecteur de chantier, sacs de ciment, bidons rouillés, poubelle, pneus, chariot, câbles et gaine d'aération, caméra.
func build_sas() -> void:
	var sas = null
	for r in G.D.ROOMS:
		if r.zone == "sas":
			sas = r
			break
	if sas == null:
		return
	var R: Array = sas.r
	var x0: float = R[0]
	var z0: float = R[1]
	var x1: float = R[2]
	var z1: float = R[3]
	var H: float = sas.ceil
	# barrières en béton devant la sortie condamnée (sud)
	var bx := [x0 + 6.85, x0 + 8.4, x0 + 9.95, x0 + 11.35]
	var bry := [0.08, -0.03, 0.05, -0.32]
	for k in 4:
		var b := fit("concrete_road_barrier", 1.55, 0.83, 0.64)
		add_at(b, Vector3(bx[k], 0, z1 - 0.55 - (0.12 if k == 3 else 0.0)), bry[k])
	block(x0 + 6, z1 - 1, x0 + 12, z1, 0.83)
	# R2 f : le jour du dehors passe par les jours de la porte condamnée (de chaque côté du battant, et dessous)
	var day := Color(0.8, 0.85, 0.95)
	for sx in [x0 + 6.08, x0 + 11.92]:
		Rayons.beam(self, Vector3(sx, 1.45, z1 + 0.4), Vector3(0.12 if sx < x0 + 9 else -0.12, -0.3, -1.0), 0.13, 2.7, 5.5, day, 0.16)
	Rayons.beam(self, Vector3(x0 + 9.0, 0.04, z1 + 0.4), Vector3(0, 0.02, -1.0), 5.4, 0.05, 2.6, day, 0.14)
	# masse et pied-de-biche abandonnés au pied des barrières
	var sl := prop("sledgehammer_01")
	add_at(sl, Vector3(x0 + 7.6, 0.105, z1 - 1.25), 0.0)
	sl.rotation = Vector3(0.0, 0.35, PI / 2 + 0.09)
	var cb := prop("crowbar_01")
	add_at(cb, Vector3(x0 + 10.9, 0.025, z1 - 1.2), 0.0)
	cb.rotation = Vector3(0.0, -0.9, PI / 2)
	# projecteur de chantier sur pied, braqué vers le centre du sas (ombres longues)
	var fl := kit_group("flood_lights", "flood_lights_standing_double_a")
	var fpos := Vector3(x0 + 13.2, 0, z1 - 0.75)
	var target := Vector3(x0 + 8.0, 0.4, z0 + 6.0)
	var fd := (target - fpos)
	add_at(fl, fpos, atan2(fd.x, fd.z))
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.9, 0.85, 0.7)
	glass.emission_enabled = true
	glass.emission = Color(1.0, 0.88, 0.7)
	glass.emission_energy_multiplier = 9.0
	for mi in fl.find_children("*light_0*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).mesh.get_surface_count() > 1:
			(mi as MeshInstance3D).set_surface_override_material(1, glass)
	flood = SpotLight3D.new()
	var lp := fpos + Vector3(0, 1.58, 0) + Vector3(fd.x, 0, fd.z).normalized() * 0.16
	flood.transform = Transform3D(Basis.looking_at(target - lp, Vector3.UP), lp)
	flood.light_color = Color(1.0, 0.9, 0.74)
	flood.light_energy = 3.2          # 7 : les visages des scènes du sas étaient brûlés
	flood.spot_range = 16.0
	flood.spot_angle = 34.0
	flood.spot_angle_attenuation = 1.6
	flood.spot_attenuation = 1.2
	flood.shadow_enabled = int(G.settings.get("quality", 2)) >= 1
	flood.shadow_blur = 1.5
	flood.light_volumetric_fog_energy = 1.6
	add_child(flood)
	block(fpos.x - 0.5, fpos.z - 0.4, fpos.x + 0.5, fpos.z + 0.4, 1.6)
	# chariot de stockage le long du mur sud, à gauche des barrières
	add_at(fit("industrial_storage_cart", 1.6, 1.38, 1.1), Vector3(x0 + 4.6, 0, z1 - 0.62), PI + 0.04)
	block(x0 + 3.8, z1 - 0.95, x0 + 5.4, z1, 1.38)
	# sacs de ciment empilés contre le mur ouest
	var bags := [[0.0, 0.0, 0.0, 0.1], [0.5, 0.0, 0.0, -0.06], [0.25, 0.18, 0.02, 0.2], [0.0, 0.0, 0.75, 0.04], [0.5, 0.0, 0.75, -0.12], [0.25, 0.18, 0.72, -0.08], [0.25, 0.36, 0.38, 0.5]]
	for bg in bags:
		var m := fit("cement_bag", 0.46, 0.18, 0.7)
		retex(m, "sac_ciment")
		add_at(m, Vector3(x0 + 0.33 + bg[0], bg[1], z0 + 4.15 + bg[2]), bg[3])
	block(x0, z0 + 3.8, x0 + 1, z0 + 5.6, 0.55)
	# caisses en plastique entre la porte des galeries et la borne
	for k in 3:
		var m := fit("plastic_crate_02", 0.51, 0.25, 0.41)
		add_at(m, Vector3(x0 + 12.27 + (0.52 if k == 1 else 0.0) + (0.25 if k == 2 else 0.0), 0.25 if k == 2 else 0.0, z0 + 0.32), [0.02, -0.05, 0.3][k])
	block(x0 + 12, z0, x0 + 13.1, z0 + 1, 0.5)
	# poubelle rouillée et sac au bout du bureau
	add_at(kit_group("metal_trash_can", "metal_trash_can_rust"), Vector3(x0 + 5.35, 0, z0 + 5.45), 0.6)
	add_at(fit("trashbag", 0.53, 0.57, 0.46), Vector3(x0 + 5.2, 0, z0 + 6.35), 1.1)
	block(x0 + 5, z0 + 5, x0 + 6, z0 + 7, 0.9)
	# jerricanes et boîtes de conserve rouillées
	add_at(fit("metal_jerrycan", 0.35, 0.46, 0.17), Vector3(x0 + 4.35, 0, z0 + 2.25), 0.4)
	add_at(fit("metal_jerrycan", 0.35, 0.46, 0.17), Vector3(x0 + 4.75, 0, z0 + 2.6), -0.25)
	for c in [[3.4, 7.9], [7.3, 9.1], [12.7, 8.2], [12.9, 8.35]]:
		add_at(fit("can_rusted", 0.12, 0.15, 0.12), Vector3(x0 + c[0], 0, z0 + c[1]), rng.randf() * TAU)
	# pneus empilés contre les caisses de l'est
	for k in 2:
		var ty := prop("old_tyre")
		add_at(ty, Vector3(x0 + 14.45 + k * 0.05, 0.08 + k * 0.16, z0 + 10.4 - k * 0.04), 0.0)
		ty.rotation = Vector3(PI / 2, 0.0, rng.randf() * TAU)
	block(x0 + 14, z0 + 10, x0 + 15, z0 + 11, 0.4)
	# extincteur au pied du mur, à gauche de la porte des galeries
	add_at(fit("extincteur", 0.34, 0.62, 0.22), Vector3(x0 + 7.1, 0, z0 + 0.25), PI + 0.3)
	# écran mural d'alerte à droite de la porte des galeries
	add_at(wall_screen(1.7, 0.99), Vector3(x0 + 11.9, 1.6, z0 + 0.03), 0.0)
	# caméra de surveillance dans le coin nord-ouest, tournée vers la pièce
	var cam := prop("security_camera_01")
	add_at(cam, Vector3(x0 + 0.2, H - 0.75, z0 + 0.2), 0.0)
	cam.rotation = Vector3(-0.35, atan2(-1.0, -1.0), 0.0)
	# gaine d'aération sous le plafond, le long du mur nord (finit par une grille), suspentes
	var dy := H - 0.56
	var dz := z0 + 0.36
	var dbas := Basis(Vector3(0, 0, -1), Vector3.UP, Vector3(1, 0, 0))
	for k in 7:
		kit_at("modular_airduct_rectangular_01", "modular_airduct_rectangular_01_tripple_01", dbas, Vector3(x0 + k * 1.8, dy, dz), 0.62, 0.55)
		kit_at("modular_airduct_rectangular_01", "modular_airduct_rectangular_01_brace_wire_01", dbas, Vector3(x0 + k * 1.8 + 0.9, dy, dz), 0.7, 0.6)
	kit_at("modular_airduct_rectangular_01", "modular_airduct_rectangular_01_vent_02", dbas, Vector3(x0 + 7 * 1.8, dy, dz), 0.62, 0.55)
	# câbles électriques : mur nord sous la gaine, mur ouest, descente vers la borne
	cable_run(Vector3(x0 + 0.02, H - 1.02, z0 + 0.0), Vector3(1, 0, 0), Vector3(0, 0, 1), 17.9)
	cable_run(Vector3(x0 + 0.0, H - 1.1, z0 + 0.4), Vector3(0, 0, 1), Vector3(1, 0, 0), 13.2)
	cable_run(Vector3(x0 + 13.4, H - 1.02, z0 + 0.0), Vector3(0, -1, 0), Vector3(0, 0, 1), H - 2.4, false)
	cable_run(Vector3(x0 + 0.0, H - 1.1, z0 + 9.6), Vector3(0, -1, 0), Vector3(1, 0, 0), H - 2.6, false)
	kit_at("modular_electric_cables", "cable_box_4way", Basis(Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)), Vector3(x0 + 0.0, 1.35, z0 + 9.6))
	kit_at("modular_electric_cables", "cable_box_3way", Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), Vector3(x0 + 13.4, 1.2, z0 + 0.0))
	# décalcomanies posées à la main
	var N := Vector3(0, 0, 1)
	var S := Vector3(0, 0, -1)
	var W := Vector3(1, 0, 0)
	var E := Vector3(-1, 0, 0)
	wall_decal("leak_0", x0 + 3.5, z0 + 0.5, N, H - 0.6, 2.6, 1.3, 0.0, Color(0.9, 0.9, 0.9), true)
	wall_decal("leak_2", x0 + 16.2, z0 + 0.5, N, H - 0.55, 2.2, 1.1, 0.0, Color.WHITE, true)
	wall_decal("leak_1", x1 - 0.5, z0 + 11.0, E, H - 0.6, 2.8, 1.4, 0.0, Color(0.85, 0.85, 0.85), true)
	wall_decal("leak_2", x0 + 0.5, z0 + 2.0, W, H - 0.55, 2.4, 1.2, 0.0, Color.WHITE, true)
	wall_decal("crack_1", x0 + 0.5, z0 + 11.2, W, 2.3, 1.5, 1.5, 0.6, Color.WHITE, true)
	wall_decal("crack_0", x0 + 14.2, z1 - 0.5, S, 2.0, 1.3, 1.3, 2.1, Color.WHITE, true)
	wall_decal("crack_2", x1 - 0.5, z0 + 2.2, E, 2.6, 1.2, 1.2, 0.3, Color.WHITE, true)
	wall_decal("blood_wall_1", x0 + 11.3, z0 + 0.5, N, 1.35, 1.0, 1.0, 0.0, Color.WHITE, true)
	wall_decal("blood_wall_2", x1 - 0.5, z0 + 9.2, E, 1.2, 0.9, 0.9, 0.0, Color(0.85, 0.85, 0.85), true)
	wall_decal("rust_drip", x0 + 5.6, z0 + 0.5, N, 2.0, 0.3, 1.2, 0.0, Color.WHITE, true)
	wall_decal("rust_drip", x0 + 15.3, z0 + 0.5, N, 2.1, 0.26, 1.0, 0.0, Color.WHITE, true)
	wall_decal("soot_0", x0 + 9.0, z1 - 0.5, S, 2.4, 3.4, 3.4, 0.0, Color(1, 1, 1, 0.85), true)
	for k in 6:
		var sx: float = [1.6, 6.0, 12.2, 16.4, 9.0, 3.0][k]
		wall_decal("dirt_%d" % (k % 2), x0 + sx, z0 + 0.5, N, 0.3, 2.4, 1.3, 0.0, Color.WHITE, true)
	wall_decal("dirt_1", x0 + 0.5, z0 + 7.0, W, 0.3, 2.6, 1.3, 0.0, Color.WHITE, true)
	wall_decal("dirt_0", x1 - 0.5, z0 + 3.5, E, 0.3, 2.6, 1.3, 0.0, Color.WHITE, true)
	floor_decal("blood_floor_0", x0 + 7.6, z0 + 7.5, 1.7, 0.4, Color.WHITE, true)
	floor_decal("blood_floor_1", x0 + 11.6, z0 + 1.6, 1.3, 2.0, Color.WHITE, true)
	floor_decal("floor_patch", x0 + 9.3, z0 + 8.8, 1.6, 0.2, Color(0.9, 0.9, 0.9), true)
	floor_decal("floor_patch", x0 + 3.8, z0 + 6.4, 1.3, 1.1, Color(0.85, 0.85, 0.85), true)
	floor_decal("dirt_0", x0 + 13.0, z1 - 1.6, 2.6, 0.0, Color.WHITE, true)
	floor_decal("dirt_1", x0 + 2.2, z0 + 11.8, 2.4, 0.7, Color.WHITE, true)
	floor_decal("dirt_0", x0 + 9.0, z0 + 1.5, 2.8, 2.3, Color.WHITE, true)
	for s in G.D.SPAWNS:
		var room = room_at(s.x + 0.5, s.z + 0.5)
		if room != null and room.zone == "sas":
			floor_decal("soot_0", s.x + 0.5, s.z + 0.5, 2.4, rng.randf() * TAU, Color(1, 1, 1, 0.8), true)
