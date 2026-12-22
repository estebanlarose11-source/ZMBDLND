extends Node3D
## Le dehors en plein jour (acte 2, demande du propriétaire du 15 décembre 2026 : « en plein jour comme sur l'image »,
## une photo de jeu avec soleil bas, brume, montagnes et sapins) : la ville est au fond d'une vallée. Autour : collines
## couvertes de forêts de sapins, puis les montagnes ; derrière le complexe, la colline boisée.
##
##  - terrain : une grille de hauteurs (fine près du complexe, large au loin), en tuiles ; shaders/terrain.gdshader ;
##  - arbres près de la zone de jeu : vrais modèles (assets/nature, Sketchfab CC BY), posés par milliers (MultiMesh) ;
##  - arbres au loin : une image par sapin tournée vers la caméra (shaders/arbre_loin.gdshader) ;
##  - rochers et arbres morts au pied des collines ;
##  - au sol, près de la zone de jeu : herbes hautes en croix sur les pelouses de la ville (carte assets/nature/pelouse.png)
##    et dans les prés, fougères, branches mortes et souches sous les arbres, buissons au bord des jardins (Poly Haven CC0).
## Tout est tiré d'une graine fixe : la même vallée à chaque partie.

const LAYER_OUT := 1024
## la ville et le quartier des tours : sol plat (le sol du modèle et le grand sol de act2)
const TOWN := Rect2(-205.0, 17.0, 466.0, 373.0)
## les quartiers au nord du mur, de chaque côté de la colline du complexe : plats aussi
const PLATS := [Rect2(-205.0, -93.0, 129.0, 112.0), Rect2(132.0, -93.0, 129.0, 112.0)]
const COLLINE := Vector2(-76.0, 132.0)       # la colline du complexe, entre les deux
## la partie de la ville où l'on va (act2.PLAY) : les arbres proches de là sont de vrais modèles
const PLAY := Rect2(-38.0, -60.0, 132.0, 211.0)
## étendue du terrain (x0, z0, largeur, profondeur)
const MAP := Rect2(-2600.0, -2400.0, 5300.0, 5200.0)
## centre de la vallée (pour les distances au loin)
const MID := Vector2(30.0, 150.0)
## direction du soleil vue d'en haut (act2.SUN_DIR)
const SUN_XZ := Vector2(0.406, 0.914)
## le trou du grand portail dans le mur du complexe (x de début et de fin, act2.PORTAL)
const PORTAL_X := Vector2(20.0, 36.0)
const NEAR := 110.0             # au-delà (depuis la zone de jeu) : arbres en image
const TREE_MAX := 1500.0        # au-delà (depuis le centre) : plus d'arbres un par un, la couleur du terrain suffit
## arbres : [modèle, hauteur min, hauteur max, part]
const NEAR_KINDS := [["sapin", 15.0, 27.0, 0.38], ["sapin2", 13.0, 23.0, 0.24], ["pin", 12.0, 21.0, 0.2],
	["sapin_noble", 4.5, 9.0, 0.12], ["mort", 9.0, 17.0, 0.04], ["mort2", 6.0, 11.0, 0.02]]
## teinte de chaque sapin (le sapin de K1TT3N est vert vif : on le passe au vert bleuté sombre des forêts du nord)
const TINT := {"sapin": Color(0.62, 0.72, 0.66), "sapin2": Color(0.64, 0.72, 0.62), "pin": Color(0.68, 0.74, 0.62),
	"sapin_noble": Color(0.66, 0.74, 0.64), "fougere": Color(0.78, 0.76, 0.56), "fougere2": Color(0.84, 0.78, 0.54),
	"buisson": Color(0.8, 0.78, 0.62)}
## les pelouses de la ville vues du dessus (tools/blender/nature/pelouse.py) : R = herbe, G = hauteur du sol ((h + 1) × 50)
const PELOUSE := Rect2(-145.0, -85.0, 352.0, 352.0)
## le sol du modèle de la ville (au-delà : le terrain)
const CITY := Rect2(-132.9, -76.9, 338.5, 335.5)
const COVER := 115.0            # herbes et fougères jusqu'à cette distance de la zone de jeu

var hills := FastNoiseLite.new()
var ridges := FastNoiseLite.new()
var forest_n := FastNoiseLite.new()
var detail := FastNoiseLite.new()
var xs := PackedFloat32Array()
var zs := PackedFloat32Array()
var H := PackedFloat32Array()        # hauteurs de la grille (zs.size() rangées de xs.size())
var rng := RandomNumberGenerator.new()
var q := 2
var L: Node3D
var forest_tex: ImageTexture


func build(level: Node3D, quality: int) -> void:
	L = level
	q = quality
	rng.seed = 2026
	hills.seed = 11
	hills.frequency = 1.0 / 380.0
	hills.fractal_octaves = 4
	ridges.seed = 23
	ridges.frequency = 1.0 / 1500.0
	ridges.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	ridges.fractal_octaves = 3
	forest_n.seed = 37
	forest_n.frequency = 1.0 / 160.0
	forest_n.fractal_octaves = 3
	detail.seed = 41
	detail.frequency = 1.0 / 45.0
	_grid()
	_forest_map()
	_terrain()
	_trees()
	_cover()


# ------------------------------------------------------------------ hauteurs
static func _smooth(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

## distance au bord de la ville (0 dedans)
static func d_town(x: float, z: float) -> float:
	var dx := maxf(maxf(TOWN.position.x - x, x - TOWN.end.x), 0.0)
	var dz := maxf(maxf(TOWN.position.y - z, z - TOWN.end.y), 0.0)
	var d := sqrt(dx * dx + dz * dz)
	for p in PLATS:
		var ex := maxf(maxf(p.position.x - x, x - p.end.x), 0.0)
		var ez := maxf(maxf(p.position.y - z, z - p.end.y), 0.0)
		d = minf(d, sqrt(ex * ex + ez * ez))
	return d

## la colline au-dessus du complexe (même formule que l'ancienne colline de act2 jusqu'à z = −60, puis plus douce)
static func hill_c(x: float, z: float) -> float:
	var t := (16.5 - z) / 76.5
	var tt := t if t <= 1.0 else 1.0 + (t - 1.0) * 0.45
	var ta := minf(t, 1.5)
	return 9.2 + tt * 34.0 + sin(x * 0.031) * 4.0 * ta + sin(x * 0.11 + z * 0.07) * 1.4 * ta + cos(z * 0.13) * 0.8

func height(x: float, z: float) -> float:
	var d := d_town(x, z)
	var h := -0.5 + 0.5 * _smooth(0.0, 12.0, d)
	h += (0.5 + 0.5 * hills.get_noise_2d(x, z)) * 80.0 * _smooth(25.0, 340.0, d)
	h += detail.get_noise_2d(x, z) * 3.0 * _smooth(20.0, 120.0, d)
	var r := 0.5 + 0.5 * ridges.get_noise_2d(x, z)
	var m := Vector2(x, z).distance_to(MID)
	# la vallée s'ouvre vers le soleil couchant (sinon les montagnes le cacheraient) : montagnes plus basses de ce côté
	var gap := _smooth(0.8, 0.97, (Vector2(x, z) - MID).normalized().dot(SUN_XZ))
	h += (pow(r, 1.5) * 420.0 * _smooth(650.0, 1700.0, m) + 140.0 * _smooth(450.0, 1800.0, m)) * (1.0 - 0.78 * gap)
	if z < 17.0:
		# derrière le mur : la colline du complexe (elle s'efface après les bouts du mur)
		# sur les côtés, elle descend en talus raide jusqu'au mur des quartiers
		var cote := maxf(COLLINE.x - x, x - COLLINE.y)
		if z < 16.5:
			var hc := hill_c(x, z)
			if z > -93.0:
				if cote < 0.0: h = maxf(h, minf(hc, -cote * 1.5))
			else:
				h = maxf(h, lerpf(h, hc, 1.0 - _smooth(0.0, 90.0, cote)) * _smooth(0.0, 40.0, d + maxf(0.0, -cote) * 2.0))
	if x < COLLINE.x and z < 17.0:             # la colline du mini-golf (relief.gd) : la forêt autour monte avec elle
		var rl := Relief.h(x, z) * (1.0 - _smooth(330.0, 480.0, -x)) * (1.0 - _smooth(200.0, 330.0, -z))
		h += rl - (0.7 if d <= 0.0 and rl > 0.02 else 0.0)
	return h

func _axis(segs: Array) -> PackedFloat32Array:
	var a := PackedFloat32Array()
	for s in segs:
		var v: float = s[0]
		while v < s[1] - 0.01:
			a.append(v)
			v += s[2]
	a.append(segs[-1][1])
	return a

func _grid() -> void:
	var k := 1.0 if q >= 2 else 1.6          # moins de détail en qualité basse
	xs = _axis([[MAP.position.x, -700.0, 40.0 * k], [-700.0, -280.0, 16.0 * k], [-280.0, -205.0, 8.0 * k], [-205.0, -76.0, 16.0 * k], [-76.0, 132.0, 8.0 * k], [132.0, 261.0, 16.0 * k], [261.0, 340.0, 8.0 * k], [340.0, 760.0, 16.0 * k], [760.0, MAP.end.x, 40.0 * k]])
	# deux lignes juste derrière et devant le mur (z = 16 et 17) : la colline monte derrière, la rue reste plate devant
	zs = _axis([[MAP.position.y, -700.0, 40.0 * k], [-700.0, -93.0, 16.0 * k], [-93.0, 16.0, 4.0 * k], [16.0, 17.0, 1.0], [17.0, 420.0, 8.0 * k], [420.0, 900.0, 16.0 * k], [900.0, MAP.end.y, 40.0 * k]])
	var g0 = Garde.prendre("relief")
	if g0 != null and g0.size() == xs.size() * zs.size(): H = g0; return
	H.resize(xs.size() * zs.size())
	for j in zs.size():
		for i in xs.size():
			H[j * xs.size() + i] = height(xs[i], zs[j])
	Garde.ranger("relief", H)

func _find(a: PackedFloat32Array, v: float) -> int:
	var i := a.bsearch(v) - 1
	return clampi(i, 0, a.size() - 2)

## hauteur du terrain (la même que la grille dessinée)
func h_at(x: float, z: float) -> float:
	var i := _find(xs, x)
	var j := _find(zs, z)
	var fx := clampf((x - xs[i]) / (xs[i + 1] - xs[i]), 0.0, 1.0)
	var fz := clampf((z - zs[j]) / (zs[j + 1] - zs[j]), 0.0, 1.0)
	var w := xs.size()
	var a := lerpf(H[j * w + i], H[j * w + i + 1], fx)
	var b := lerpf(H[(j + 1) * w + i], H[(j + 1) * w + i + 1], fx)
	return lerpf(a, b, fz)

func slope_at(x: float, z: float) -> float:
	var e := 3.0
	var gx := (h_at(x + e, z) - h_at(x - e, z)) / (2.0 * e)
	var gz := (h_at(x, z + e) - h_at(x, z - e)) / (2.0 * e)
	return sqrt(gx * gx + gz * gz)


# ------------------------------------------------------------------ forêts : où poussent les arbres
func density(x: float, z: float, h: float) -> float:
	var d := d_town(x, z)
	if d < (22.0 if z >= 16.0 else 5.0):
		return 0.0                                   # pas dans la ville
	if z < 16.0 and z > 6.0:
		return 0.0                                   # pas collés au mur du complexe
	if h > 980.0:
		return 0.0                                   # limite des arbres en haut des montagnes
	var f := _smooth(-0.5, 0.12, forest_n.get_noise_2d(x, z))
	f *= 1.0 - _smooth(820.0, 980.0, h)
	if d < 190.0: f *= Hauteurs.foret(x, z)       # pas d'arbres sur la ville haute ni devant (hauteurs.gd)
	return f

## E4 : la carte des forêts ne dépend que des réglages fixes (graines, qualité) : calculée une fois (0,3 s), gardée
## dans user://cache pour les lancements suivants de la même version.
func _forest_map() -> void:
	var n := 256
	var cache := "user://cache/foret2_%d_%s.bin" % [G.BUILD, "fin" if q >= 2 else "gros"]
	var img: Image = null
	var g0 = Garde.prendre("foret")
	if g0 != null: img = Image.create_from_data(n, n, false, Image.FORMAT_L8, g0)
	elif FileAccess.file_exists(cache) and not OS.has_environment("ZB_SANS_CACHE") and not "--check" in OS.get_cmdline_user_args():
		var raw := FileAccess.get_file_as_bytes(cache)
		if raw.size() == n * n: img = Image.create_from_data(n, n, false, Image.FORMAT_L8, raw)
	if img == null:
		img = Image.create(n, n, false, Image.FORMAT_L8)
		for j in n:
			for i in n:
				var x := MAP.position.x + (i + 0.5) / n * MAP.size.x
				var z := MAP.position.y + (j + 0.5) / n * MAP.size.y
				var h := h_at(x, z)
				var v := density(x, z, h) * (1.0 - _smooth(1.0, 1.6, slope_at(x, z)))
				img.set_pixel(i, j, Color(v, v, v))
		DirAccess.make_dir_recursive_absolute("user://cache")
		var f := FileAccess.open(cache, FileAccess.WRITE)
		if f: f.store_buffer(img.get_data())
	Garde.ranger("foret", img.get_data())
	forest_tex = ImageTexture.create_from_image(img)


# ------------------------------------------------------------------ terrain
func _terrain() -> void:
	var sh: Shader = load("res://shaders/terrain.gdshader")
	var mat := ShaderMaterial.new()
	mat.shader = sh
	for p in [["grass", "grass_ground"], ["forest", "forrest_ground_03"], ["rock", "rocky_terrain_03"]]:
		mat.set_shader_parameter(p[0] + "_c", L.tex(p[1] + "_diff"))
		mat.set_shader_parameter(p[0] + "_n", L.tex(p[1] + "_nor"))
	mat.set_shader_parameter("macro_c", L.tex("aerial_grass_rock_diff"))
	mat.set_shader_parameter("noise_tex", L.NOISE)
	mat.set_shader_parameter("forest_map", forest_tex)
	mat.set_shader_parameter("map_rect", Vector4(MAP.position.x, MAP.position.y, MAP.size.x, MAP.size.y))
	var w := xs.size()
	# normales de la grille
	var N := PackedVector3Array()
	N.resize(H.size())
	for j in zs.size():
		for i in w:
			var i0 := maxi(i - 1, 0)
			var i1 := mini(i + 1, w - 1)
			var j0 := maxi(j - 1, 0)
			var j1 := mini(j + 1, zs.size() - 1)
			var gx := (H[j * w + i1] - H[j * w + i0]) / maxf(xs[i1] - xs[i0], 0.01)
			var gz := (H[j1 * w + i] - H[j0 * w + i]) / maxf(zs[j1] - zs[j0], 0.01)
			N[j * w + i] = Vector3(-gx, 1.0, -gz).normalized()
	# tuiles d'environ 48 × 48 points
	var T := 48
	var ti := 0
	while ti < w - 1:
		var i1 := mini(ti + T, w - 1)
		var tj := 0
		while tj < zs.size() - 1:
			var j1 := mini(tj + T, zs.size() - 1)
			_tile(ti, i1, tj, j1, N, mat)
			tj = j1
		ti = i1

func _tile(i0: int, i1: int, j0: int, j1: int, N: PackedVector3Array, mat: Material) -> void:
	var w := xs.size()
	# tuile entièrement sous la ville (sous le sol plat) : inutile
	var all_under := true
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			if H[j * w + i] > -0.45:
				all_under = false
				break
		if not all_under:
			break
	if all_under:
		return
	var V := PackedVector3Array()
	var NN := PackedVector3Array()
	var UV := PackedVector2Array()
	var TG := PackedFloat32Array()
	var I := PackedInt32Array()
	var cw := i1 - i0 + 1
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var k := j * w + i
			V.append(Vector3(xs[i], H[k], zs[j]))
			NN.append(N[k])
			UV.append(Vector2(xs[i], zs[j]) * 0.1)
			var t := Vector3(1.0, 0.0, 0.0)
			t = (t - N[k] * N[k].dot(t)).normalized()
			TG.append_array([t.x, t.y, t.z, -1.0])
	for j in range(j1 - j0):
		for i in range(cw - 1):
			# la marche de la colline au mur (z 16 → 17) est cachée dans l'épaisseur du mur, sauf dans le trou du grand
			# portail : là, pas de terrain (on voit la salle des machines)
			var cx := (xs[i0 + i] + xs[i0 + i + 1]) * 0.5
			var cz := (zs[j0 + j] + zs[j0 + j + 1]) * 0.5
			if cz > 16.0 and cz < 17.0 and cx > PORTAL_X.x and cx < PORTAL_X.y:
				continue
			var a := j * cw + i
			I.append_array([a, a + 1, a + cw, a + 1, a + cw + 1, a + cw])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = V
	arr[Mesh.ARRAY_NORMAL] = NN
	arr[Mesh.ARRAY_TANGENT] = TG
	arr[Mesh.ARRAY_TEX_UV] = UV
	arr[Mesh.ARRAY_INDEX] = I
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.layers = 1 | LAYER_OUT
	# l'ombre des collines lointaines ne sert à rien (et coûte cher) ; la colline du complexe et les proches en font
	var near := Vector2((xs[i0] + xs[i1]) * 0.5, (zs[j0] + zs[j1]) * 0.5).distance_to(MID) < 700.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if near else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


# ------------------------------------------------------------------ arbres et rochers
var _meshes := {}
func _tree_mesh(name: String) -> Array:
	## [maillage, repère du maillage dans son modèle] ; feuillage passé au shader des aiguilles
	if _meshes.has(name):
		return _meshes[name]
	var ps: PackedScene = Cat.scene("nature/" + name)
	var root: Node3D = ps.instantiate()
	var mi: MeshInstance3D = root.find_children("*", "MeshInstance3D", true, false)[0]
	var rel: Transform3D = L._rel(root, mi)
	var mesh: Mesh = mi.mesh
	var fol: Shader = load("res://shaders/foliage.gdshader")
	for s in mesh.get_surface_count():
		var m := mesh.surface_get_material(s) as BaseMaterial3D
		if m == null:
			continue
		if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			var sm := ShaderMaterial.new()
			sm.shader = fol
			sm.set_shader_parameter("albedo_tex", m.albedo_texture)
			sm.set_shader_parameter("normal_tex", m.normal_texture)
			sm.set_shader_parameter("has_normal", m.normal_texture != null)
			sm.set_shader_parameter("tint", TINT.get(name, Color(0.9, 0.9, 0.85)))
			if name.begins_with("fougere") or name == "buisson":
				sm.set_shader_parameter("fade_far", 46.0 if q < 3 else 62.0)
				sm.set_shader_parameter("wind", 2.5)
			Mat.retenir.append(m)
			mesh.surface_set_material(s, sm)
		else:
			# écorce, bois mort, rochers : mats, un peu plus sombres (lumière dure du soleil bas)
			m.roughness = 0.95
			m.albedo_color = Color(0.82, 0.8, 0.78)
	root.free()
	_meshes[name] = [mesh, rel]
	return _meshes[name]

func _pick(kinds: Array) -> Array:
	var r := rng.randf()
	for k in kinds:
		r -= k[3]
		if r <= 0.0:
			return k
	return kinds[0]

func _d_play(x: float, z: float) -> float:
	var dx := maxf(maxf(PLAY.position.x - x, x - PLAY.end.x), 0.0)
	var dz := maxf(maxf(PLAY.position.y - z, z - PLAY.end.y), 0.0)
	return sqrt(dx * dx + dz * dz)

## distance au bord de tout ce qu'on parcourt (les quartiers compris)
func _d_zone(x: float, z: float) -> float:
	var dx := maxf(maxf(Quartiers.ZONE.position.x - x, x - Quartiers.ZONE.end.x), 0.0)
	var dz := maxf(maxf(Quartiers.ZONE.position.y - z, z - Quartiers.ZONE.end.y), 0.0)
	return sqrt(dx * dx + dz * dz)

func _trees() -> void:
	var near := {}           # "nom|tuile" → Array de Transform3D
	var far := {}            # "tuile" → Array de [Transform3D, type, variation]
	var step := 7.5 if q >= 2 else (9.5 if q == 1 else 12.0)
	var z := maxf(MAP.position.y, MID.y - TREE_MAX)
	var n_near := 0
	var n_far := 0
	var g0 = Garde.prendre("arbres")
	if g0 != null: near = g0[0]; far = g0[1]; n_near = g0[2]; n_far = g0[3]; rng.state = g0[4]; z = INF
	while z < minf(MAP.end.y, MID.y + TREE_MAX):
		var x := maxf(MAP.position.x, MID.x - TREE_MAX)
		while x < minf(MAP.end.x, MID.x + TREE_MAX):
			var px := x + rng.randf() * step
			var pz := z + rng.randf() * step
			x += step
			var m := Vector2(px, pz).distance_to(MID)
			if m > TREE_MAX:
				continue
			var h := h_at(px, pz)
			var dens := density(px, pz, h)
			if dens <= 0.0 or rng.randf() > dens * 0.85:
				continue
			var sl := slope_at(px, pz)
			var dp := _d_zone(px, pz)
			if sl > (1.0 if dp < NEAR else 1.4):
				continue
			var b := Basis(Vector3.UP, rng.randf() * TAU)
			if dp < NEAR:
				var k: Array = _pick(NEAR_KINDS)
				var hh := rng.randf_range(k[1], k[2])
				var sq := rng.randf_range(0.9, 1.1)
				var bt := b.scaled(Vector3(hh * sq, hh, hh / sq))
				var t := Transform3D(bt, Vector3(px, h - 0.25 - sl * 0.4, pz))
				var key := "%s|%d|%d" % [k[0], int(floor(px / 120.0)), int(floor(pz / 120.0))]
				if not near.has(key): near[key] = []
				near[key].append(t)
				n_near += 1
			else:
				var ty := rng.randi_range(0, 2)
				var hh := rng.randf_range(13.0, 25.0) * (0.8 if ty == 2 else 1.0)
				var t := Transform3D(Basis().scaled(Vector3(hh, hh, hh)), Vector3(px, h - 0.4 - sl * 0.5, pz))
				var key := "%d|%d" % [int(floor(px / 500.0)), int(floor(pz / 500.0))]
				if not far.has(key): far[key] = []
				far[key].append([t, ty, rng.randf()])
				n_far += 1
		z += step
	if g0 == null: Garde.ranger("arbres", [near, far, n_near, n_far, rng.state])
	# vrais arbres : un MultiMesh par modèle et par tuile de 120 m (le moteur choisit le détail selon la distance)
	for key in near:
		var name: String = key.split("|")[0]
		var mr: Array = _tree_mesh(name)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mr[0]
		var arr: Array = near[key]
		mm.instance_count = arr.size()
		for i in arr.size():
			mm.set_instance_transform(i, arr[i] * mr[1])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.layers = 1 | LAYER_OUT
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mmi.lod_bias = 60.0 if name == "pin" else 4.0      # simplifié, le pin n'avait plus que sa cime, en l'air
		add_child(mmi)
	# arbres en image
	var qm := QuadMesh.new()
	qm.size = Vector2(0.845, 1.04)
	qm.center_offset = Vector3(0.0, 0.5, 0.0)
	var fm := ShaderMaterial.new()
	fm.shader = load("res://shaders/arbre_loin.gdshader")
	fm.set_shader_parameter("col_tex", load("res://assets/nature/loin_col.webp"))
	fm.set_shader_parameter("nor_tex", load("res://assets/nature/loin_nor.webp"))
	fm.set_shader_parameter("tint0", TINT.sapin)
	fm.set_shader_parameter("tint1", TINT.sapin2)
	fm.set_shader_parameter("tint2", TINT.pin)
	qm.material = fm
	for key in far:
		var arr: Array = far[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = qm
		mm.instance_count = arr.size()
		for i in arr.size():
			mm.set_instance_transform(i, arr[i][0])
			mm.set_instance_custom_data(i, Color(float(arr[i][1]), arr[i][2], 0.0, 0.0))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.layers = 1 | LAYER_OUT
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
	_rocks()
	print("nature : %d arbres proches, %d au loin" % [n_near, n_far])

func _rocks() -> void:
	var per := {"rocher": [], "rocher2": [], "tronc": []}
	var n := 0
	var tries := 0
	var want := 260 if q >= 1 else 120
	while n < want and tries < 20000:
		tries += 1
		var px := rng.randf_range(Quartiers.ZONE.position.x - NEAR, Quartiers.ZONE.end.x + NEAR)
		var pz := rng.randf_range(Quartiers.ZONE.position.y - NEAR * 0.8, Quartiers.ZONE.end.y + NEAR)
		var d := d_town(px, pz)
		if (pz >= 16.0 and d < 18.0) or (pz < 16.0 and pz > 4.0):
			continue
		if Quartiers.ZONE.grow(2.0).has_point(Vector2(px, pz)) and not Quartiers.BOURG.has_point(Vector2(px, pz)):
			continue                                       # pas de rocher au milieu des maisons
		var h := h_at(px, pz)
		var sl := slope_at(px, pz)
		var kind := "rocher" if rng.randf() < 0.45 else ("rocher2" if rng.randf() < 0.75 else "tronc")
		if kind == "tronc" and sl > 0.35:
			continue
		var s := rng.randf_range(0.5, 1.5) if kind != "tronc" else rng.randf_range(0.7, 1.1)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s)
		per[kind].append(Transform3D(b, Vector3(px, h - (0.6 + sl) * s, pz)))
		n += 1
	for kind in per:
		var arr: Array = per[kind]
		if arr.is_empty():
			continue
		var mr: Array = _tree_mesh(kind)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mr[0]
		mm.instance_count = arr.size()
		for i in arr.size():
			mm.set_instance_transform(i, arr[i] * mr[1])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.layers = 1 | LAYER_OUT
		add_child(mmi)


# ------------------------------------------------------------------ ce qui pousse au sol
## une touffe : 3 cartes de 1,2 × 0,6 m en étoile (vue du dessus), pied en 0
func _grass_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var uv := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	for k in 3:
		var a := k * PI / 3.0 + 0.2
		var d := Vector3(cos(a), 0.0, sin(a)) * 0.6
		var nrm := Vector3(-sin(a), 0.0, cos(a))
		var p := [-d + Vector3(0, 0.6, 0), d + Vector3(0, 0.6, 0), d, -d]
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_normal(nrm)
			st.set_uv(uv[idx])
			st.add_vertex(p[idx])
	return st.commit()

func _cover() -> void:
	if q <= 0:
		return
	var dens: float = [0.0, 0.3, 0.55, 0.85][q]       # touffes par m² sur une pelouse pleine
	var far: float = [0.0, 55.0, 75.0, 100.0][q]
	var tex: Texture2D = load("res://assets/nature/pelouse.png")
	var g0 = Garde.prendre("herbe")
	var img: Image = tex.get_image() if tex and g0 == null else null
	if img and img.is_compressed():
		img.decompress()
	var iw := img.get_width() if img else 1
	var grass := {}            # tuile de 24 m → [[Transform3D, Color]]
	var props := {}            # "modèle|tuile" → [Transform3D]
	var step := 1.0 / sqrt(dens)
	var x0 := PLAY.position.x - COVER
	var x1 := PLAY.end.x + COVER
	var z0 := PLAY.position.y - COVER * 0.6
	var z1 := PLAY.end.y + COVER
	var n_g := 0
	var n_p := 0
	var z := z0
	if g0 != null: grass = g0[0]; props = g0[1]; n_g = g0[2]; n_p = g0[3]; rng.state = g0[4]; z = INF
	while z < z1:
		var x := x0
		while x < x1:
			var px := x + rng.randf() * step
			var pz := z + rng.randf() * step
			x += step
			if _d_play(px, pz) > COVER or Quartiers.contient(px, pz):
				continue
			if preload("res://scripts/campagne.gd").covers(px, pz) or preload("res://scripts/batiments.gd").covers(px, pz):
				continue                                   # pas d'herbe dans la maison du docteur ni sous le camp
			var y := 0.0
			var p := 0.0              # chance d'une touffe ici
			var sz := 1.0             # taille
			var f := 0.0              # forêt
			if img and pz >= 17.4 and CITY.has_point(Vector2(px, pz)):
				# dans la ville : les pelouses (et quelques herbes folles dans les fissures)
				var ix := clampi(int((px - PELOUSE.position.x) / PELOUSE.size.x * iw), 0, iw - 1)
				var iz := clampi(int((pz - PELOUSE.position.y) / PELOUSE.size.y * iw), 0, iw - 1)
				var c := img.get_pixel(ix, iz)
				y = c.g8 / 50.0 - 1.0
				if c.r > 0.12:
					p = _smooth(0.12, 0.45, c.r)
					# au bord d'un jardin : un buisson de temps en temps
					if c.r > 0.3 and rng.randf() < 0.012 * step * step:
						var e := img.get_pixel(clampi(ix + 3, 0, iw - 1), iz).r + img.get_pixel(clampi(ix - 3, 0, iw - 1), iz).r + \
							img.get_pixel(ix, clampi(iz + 3, 0, iw - 1)).r + img.get_pixel(ix, clampi(iz - 3, 0, iw - 1)).r
						if e < 1.0:
							_put(props, "buisson", px, y, pz, rng.randf_range(0.9, 1.6))
							n_p += 1
				elif y < 0.6:
					# sol dur : herbes folles dans les fissures, plus nombreuses au bord des pelouses
					var e := img.get_pixel(clampi(ix + 4, 0, iw - 1), iz).r + img.get_pixel(clampi(ix - 4, 0, iw - 1), iz).r + \
						img.get_pixel(ix, clampi(iz + 4, 0, iw - 1)).r + img.get_pixel(ix, clampi(iz - 4, 0, iw - 1)).r
					p = 0.04 + 0.2 * minf(e, 1.0)
					sz = 0.5
			elif pz > 16.0 and pz < 17.4:
				continue                                   # le pied du mur du complexe
			else:
				y = h_at(px, pz)
				var sl := slope_at(px, pz)
				if sl > 0.8:
					continue
				f = density(px, pz, y)
				p = 0.85 * (1.0 - 0.65 * f)
				y -= 0.05 + sl * 0.3
				# sous les arbres : fougères, branches mortes, souches
				var r := rng.randf()
				if f > 0.2 and r < 0.05 * f * step * step:
					_put(props, "fougere" if rng.randf() < 0.6 else "fougere2", px, y, pz, rng.randf_range(0.8, 1.5))
					n_p += 1
				elif r > 1.0 - 0.006 * step * step * (0.3 + f):
					_put(props, "branches", px, y + 0.02, pz, rng.randf_range(0.9, 1.6))
					n_p += 1
				elif f > 0.3 and r > 0.5 and r < 0.5 + 0.0015 * step * step:
					_put(props, "souche", px, y - 0.08, pz, rng.randf_range(0.7, 1.2))
					n_p += 1
			if rng.randf() >= p:
				continue
			var s := rng.randf_range(0.7, 1.25) * sz
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.2), s))
			var key := Vector2i(floori(px / 24.0), floori(pz / 24.0))
			if not grass.has(key): grass[key] = []
			# couleur : par plaques, plus sèche dans la ville et loin des arbres
			var dry := clampf(0.55 + 0.7 * forest_n.get_noise_2d(px * 3.1, pz * 3.1) + rng.randf_range(-0.2, 0.2) - 0.3 * f, 0.0, 1.0)
			grass[key].append([Transform3D(b, Vector3(px, y, pz)), Color((rng.randi() % 4) / 4.0, dry, 0.0, 0.0)])
			n_g += 1
		z += step
	if g0 == null: Garde.ranger("herbe", [grass, props, n_g, n_p, rng.state])
	# herbes : un MultiMesh par tuile de 24 m, affiché jusqu'à « far » (le shader les rentre dans le sol avant)
	var gm := _grass_mesh()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/herbe.gdshader")
	mat.set_shader_parameter("atlas", load("res://assets/nature/herbe_col.webp"))
	mat.set_shader_parameter("fade_far", far)
	gm.surface_set_material(0, mat)
	for key in grass:
		var arr: Array = grass[key]
		var c := Vector3((key.x + 0.5) * 24.0, 0.0, (key.y + 0.5) * 24.0)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = gm
		mm.instance_count = arr.size()
		for i in arr.size():
			var t: Transform3D = arr[i][0]
			t.origin -= c
			mm.set_instance_transform(i, t)
			mm.set_instance_custom_data(i, arr[i][1])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.position = c
		mmi.layers = 1 | LAYER_OUT
		mmi.visibility_range_end = far + 18.0
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if q >= 3 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
	for key in props:
		var name: String = key.split("|")[0]
		var mr: Array = _tree_mesh(name)
		var arr: Array = props[key]
		var parts: PackedStringArray = (key as String).split("|")
		var c := Vector3((int(parts[1]) + 0.5) * 40.0, 0.0, (int(parts[2]) + 0.5) * 40.0)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mr[0]
		mm.instance_count = arr.size()
		for i in arr.size():
			var t: Transform3D = arr[i]
			t.origin -= c
			mm.set_instance_transform(i, t * mr[1])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.position = c
		mmi.layers = 1 | LAYER_OUT
		var small := name.begins_with("fougere") or name == "buisson"
		mmi.visibility_range_end = (50.0 if q < 3 else 66.0) if small else 120.0
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if q >= 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
	print("nature : %d touffes d'herbe, %d fougères, branches et souches" % [n_g, n_p])

func _put(props: Dictionary, name: String, x: float, y: float, z: float, s: float) -> void:
	var key := "%s|%d|%d" % [name, floori(x / 40.0), floori(z / 40.0)]
	if not props.has(key): props[key] = []
	var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s)
	props[key].append(Transform3D(b, Vector3(x, y, z)))
