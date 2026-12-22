extends Node3D
## Étape 24 : une ville vivante dehors. La ville est morte, mais pas vide :
##  - des corbeaux sur les toits et les épaves : ils picorent, se tournent, sautillent ; quand le joueur approche à
##    moins de 9 m, ou qu'un coup de feu claque pas loin, ils s'envolent en criant (le cri est un bruit, étape 20 :
##    les morts du coin l'entendent) et reviennent se poser 25 à 40 s plus tard, si le joueur s'est éloigné ;
##  - des papiers et des feuilles mortes que le vent pousse, seulement autour du joueur (une douzaine, recyclés) ;
##  - de temps en temps, un hélicoptère qui passe loin, haut, sans jamais s'arrêter (le modèle de l'extraction) ;
##  - les bruits du monde au loin : sirènes, coups de feu d'autres survivants, chiens ; et le haut-parleur de
##    l'armée qui répète le message d'évacuation, depuis le barrage et depuis le camp (sous-titré).
## Les sons sont faits par tools/sfx.py (groupe « vivant ») et tools/vivant.py (le message du haut-parleur).

const Maisons := preload("res://scripts/maisons.gd")
const Act2 := preload("res://scripts/act2.gd")

## épaves où des corbeaux se posent (positions d'act2._props)
const WRECKS := [[31.0, 61.0], [27.0, 86.0], [31.5, 124.0], [86.5, 131.0], [4.0, 22.5], [-28.0, 70.0], [84.0, 100.0]]
const ALARM_R := 9.0                  # le joueur approche : ils partent
const SHOT_R := 45.0                  # un coup de feu dans ce rayon : ils partent
const BACK_R := 20.0                  # ils ne reviennent que si le joueur est plus loin que ça
const WIND := Vector3(0.83, 0.0, 0.56)   # le vent vient de l'ouest-sud-ouest (comme la fumée et la brume)
## haut-parleurs de l'armée : sur un poteau derrière le barrage, et au camp médical
const HP := [Vector3(34.6, 0.0, 118.6), Vector3(9.6, 0.0, 137.4)]
const HP_EVERY := 75.0

var rng := RandomNumberGenerator.new()
var flocks: Array = []                # {home: Vector3, spots: [Vector3], birds: [], st, t, cd}
var _body_mesh: ArrayMesh
var _wing_mesh: ArrayMesh
var _crow_mat: StandardMaterial3D
var _crow_scene: PackedScene = null   # le vrai corbeau animé (vivant/corbeau), sinon celui fait ici
var bits: Array = []                  # papiers et feuilles : {n, p, v, rot, w, air, kind, still}
var _bit_mats: Array = []
var heli_x: Node3D                    # instance d'extraction.gd qui ne sert qu'à porter le modèle
var heli: Dictionary = {}             # passage en cours : {a, b, t, dur}
var heli_t := 0.0                     # prochain passage
var far: Array = []                   # lecteurs des bruits lointains
var far_t := {}                       # sorte → temps avant le prochain
var hp_snd: Array = []
var hp_t := 0.0                       # temps avant le prochain message
var hp_play := -1.0                   # temps écoulé dans le message en cours (-1 : silence)
var hp_text := ""
var hp_dur := 21.0
var events: Array = []                   # ce qui s'est passé (essai --only=ville)
var _gust := 0.0
var _time := 0.0
var _noise_seen := -1.0
var _built := false
var calm := false                     # essai : ils ne partent pas (vue rapprochée du modèle)


func build() -> void:
	rng.seed = 2424
	_crow_meshes()
	_perches()
	_bits_make()
	_heli_make()
	_far_make()
	_hp_make()
	# tout est dehors : éclairé par le soleil (act2.LAYER_OUT), sinon ils sortent presque noirs
	for mi in find_children("*", "GeometryInstance3D", true, false):
		(mi as GeometryInstance3D).layers = 1 | Act2.LAYER_OUT
	_built = true
	print("VIVANT %d volées de corbeaux (%d oiseaux), %d papiers et feuilles, %d haut-parleurs" % [flocks.size(), _count_birds(), bits.size(), hp_snd.size()])


func reset() -> void:
	_time = 0.0
	heli = {}
	heli_t = rng.randf_range(50.0, 90.0)
	far_t = {"tirs_loin": rng.randf_range(20.0, 40.0), "chien": rng.randf_range(30.0, 60.0), "sirene_loin": rng.randf_range(45.0, 80.0)}
	hp_t = 12.0
	hp_play = -1.0
	_noise_seen = -1.0
	events.clear()
	if heli_x and heli_x.heli:
		heli_x.heli.visible = false
		heli_x.snd.stop()
	for s in hp_snd: s.stop()
	for f in flocks:
		_land_all(f)


func _count_birds() -> int:
	var n := 0
	for f in flocks: n += f.birds.size()
	return n

# ------------------------------------------------------------------ les corbeaux
## Le corbeau : corps, tête, bec, queue et pattes en un seul maillage partagé ; deux ailes qui se replient ou battent.
## 45 cm du bec à la queue, plumage noir aux reflets bleutés. Les pieds sont à l'origine, le bec vers +Z.
func _crow_meshes() -> void:
	if Cat.has("vivant/corbeau"):
		_crow_scene = Cat.scene("vivant/corbeau")
		return
	_crow_mat = StandardMaterial3D.new()
	_crow_mat.albedo_color = Color(0.028, 0.028, 0.034)
	_crow_mat.roughness = 0.36
	_crow_mat.metallic_specular = 0.65
	_crow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var beak_mat := StandardMaterial3D.new()
	beak_mat.albedo_color = Color(0.05, 0.048, 0.045)
	beak_mat.roughness = 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sph := SphereMesh.new(); sph.radius = 0.075; sph.height = 0.15; sph.radial_segments = 14; sph.rings = 8
	st.append_from(sph, 0, Transform3D(Basis().scaled(Vector3(0.82, 0.8, 1.55)), Vector3(0, 0.125, -0.01)))
	var hd := SphereMesh.new(); hd.radius = 0.043; hd.height = 0.086; hd.radial_segments = 12; hd.rings = 6
	st.append_from(hd, 0, Transform3D(Basis().scaled(Vector3(0.95, 1.0, 1.1)), Vector3(0, 0.178, 0.115)))
	var nk := CylinderMesh.new(); nk.top_radius = 0.04; nk.bottom_radius = 0.055; nk.height = 0.07; nk.radial_segments = 10
	st.append_from(nk, 0, Transform3D(Basis(Vector3.RIGHT, 0.9), Vector3(0, 0.155, 0.085)))
	# queue : un éventail plat, en coin
	var tl := BoxMesh.new(); tl.size = Vector3(0.075, 0.014, 0.15)
	st.append_from(tl, 0, Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0, 0.118, -0.175)))
	var tl2 := BoxMesh.new(); tl2.size = Vector3(0.05, 0.012, 0.09)
	st.append_from(tl2, 0, Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0, 0.122, -0.26)))
	# pattes
	for sx in [-1.0, 1.0]:
		var lg := CylinderMesh.new(); lg.top_radius = 0.006; lg.bottom_radius = 0.005; lg.height = 0.075; lg.radial_segments = 5
		st.append_from(lg, 0, Transform3D(Basis(), Vector3(sx * 0.024, 0.037, 0.0)))
		var ft := BoxMesh.new(); ft.size = Vector3(0.012, 0.006, 0.05)
		st.append_from(ft, 0, Transform3D(Basis(), Vector3(sx * 0.024, 0.003, 0.012)))
	st.set_material(_crow_mat)
	_body_mesh = st.commit()
	# bec : un cône qui pointe vers +Z
	var bk := CylinderMesh.new(); bk.top_radius = 0.0; bk.bottom_radius = 0.016; bk.height = 0.07; bk.radial_segments = 8
	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	st2.append_from(bk, 0, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.172, 0.178)))
	st2.set_material(beak_mat)
	st2.commit(_body_mesh)
	# aile droite (vers +X) : bord d'attaque arrondi, rémiges écartées au bout
	var pts := [Vector2(0.0, 0.045), Vector2(0.09, 0.06), Vector2(0.2, 0.05), Vector2(0.3, 0.02), Vector2(0.36, -0.02),
		Vector2(0.33, -0.045), Vector2(0.35, -0.06), Vector2(0.3, -0.07), Vector2(0.31, -0.09), Vector2(0.25, -0.09),
		Vector2(0.24, -0.11), Vector2(0.15, -0.1), Vector2(0.06, -0.085), Vector2(0.0, -0.05)]
	var sw := SurfaceTool.new()
	sw.begin(Mesh.PRIMITIVE_TRIANGLES)
	sw.set_normal(Vector3.UP)
	var c := Vector3(0.12, 0, -0.02)
	for i in pts.size():
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % pts.size()]
		for v in [c, Vector3(a.x, 0.004 * (1.0 - a.x / 0.36), a.y), Vector3(b.x, 0.004 * (1.0 - b.x / 0.36), b.y)]:
			sw.set_uv(Vector2(v.x, v.z))
			sw.add_vertex(v)
	sw.set_material(_crow_mat)
	_wing_mesh = sw.commit()


func _crow(parent: Node3D) -> Dictionary:
	var root := Node3D.new()
	parent.add_child(root)
	var tilt := Node3D.new()               # le corps se penche (picorer, voler à plat)
	root.add_child(tilt)
	if _crow_scene:
		# le vrai corbeau : 95 cm d'envergure, bec vers +Z ; ses pattes sont à 19 cm au-dessus de l'origine du modèle
		var m: Node3D = _crow_scene.instantiate()
		m.position = Vector3(0, -0.19, -0.17)
		tilt.add_child(m)
		var ap: AnimationPlayer = m.find_children("*", "AnimationPlayer", true, false)[0]
		var anims := {}
		for a in ap.get_animation_list():
			var k := String(a).get_slice("|", String(a).get_slice_count("|") - 1)
			anims[k] = a
			if k in ["Crow_Look", "Crow_Look2", "Crow_Fly", "Crow_Float", "Crow_Walk"]:
				ap.get_animation(a).loop_mode = Animation.LOOP_LINEAR
		for mi in m.find_children("*", "GeometryInstance3D", true, false):
			(mi as GeometryInstance3D).visibility_range_end = 140.0
			if int(G.settings.quality) == 0: (mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ap.play(anims.get("Crow_Look", ""))
		ap.seek(rng.randf() * 5.0, true)
		return {"n": root, "tilt": tilt, "w": [], "ap": ap, "an": anims, "cur": "Crow_Look", "look": "Crow_Look", "p": Vector3.ZERO, "v": Vector3.ZERO, "yaw": 0.0,
			"flap": rng.randf() * TAU, "bank": 0.0, "st": "perche", "t": rng.randf_range(0.5, 3.0), "act": "", "act_t": 0.0, "spot": 0,
			"delay": 0.0, "hop": 0.0}
	var bm := MeshInstance3D.new()
	bm.mesh = _body_mesh
	bm.visibility_range_end = 140.0
	tilt.add_child(bm)
	var wings := []
	for side in [1.0, -1.0]:
		var pv := Node3D.new()
		pv.position = Vector3(side * 0.05, 0.168, 0.03)
		tilt.add_child(pv)
		var wm := MeshInstance3D.new()
		wm.mesh = _wing_mesh
		wm.scale = Vector3(side, 1, 1)
		wm.visibility_range_end = 140.0
		wm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pv.add_child(wm)
		wings.append(pv)
	if int(G.settings.quality) == 0:
		bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return {"n": root, "tilt": tilt, "w": wings, "p": Vector3.ZERO, "v": Vector3.ZERO, "yaw": 0.0, "flap": rng.randf() * TAU,
		"bank": 0.0, "st": "perche", "t": rng.randf_range(0.5, 3.0), "act": "", "act_t": 0.0, "spot": 0, "delay": 0.0, "hop": 0.0}


## Où se posent les volées : sur le toit de quelques épaves, et sur le faîtage des maisons proches des carrefours.
func _perches() -> void:
	var holder := Node3D.new()
	holder.name = "Corbeaux"
	add_child(holder)
	var sites: Array = []
	for w in WRECKS:
		var spots: Array = []
		for k in 14:
			if spots.size() >= 2 + (sites.size() % 3): break
			var x: float = w[0] + rng.randf_range(-0.9, 0.9)
			var z: float = w[1] + rng.randf_range(-1.4, 1.4)
			var t: Dictionary = G.docs.top_at(x, z, 4.5) if G.docs else {"on": "sol"}
			if t.on == "sol" or t.y < Rues.floor_y(x, z) + 0.9: continue
			var ok := true
			for s in spots:
				if Vector2(s.x - x, s.z - z).length() < 0.45: ok = false
			if ok: spots.append(Vector3(x, t.y, z))
		if spots.size() >= 2: sites.append(spots)
	# les toits : la maison la plus proche de chaque carrefour (à moins de 30 m), un faîtage par maison
	var used := {}
	for sx in Act2.ST_X:
		for sz in Act2.ST_Z:
			var best = null
			var bd := 30.0
			for i in Maisons.plan().size():
				if used.has(i): continue
				var b: Array = Maisons.plan()[i].b[0]
				var d := Vector2((b[0] + b[2]) * 0.5 - sx, (b[1] + b[3]) * 0.5 - sz).length()
				if d < bd: bd = d; best = i
			if best == null: continue
			used[best] = true
			var spots := _ridge_spots(Maisons.plan()[best], 2 + (sites.size() % 3))
			if spots.size() >= 2: sites.append(spots)
	for spots in sites:
		var f := {"spots": spots, "birds": [], "st": "perche", "t": 0.0, "cd": 0.0, "home": Vector3.ZERO, "flee": Vector3.ZERO}
		var hm := Vector3.ZERO
		for s in spots: hm += s
		f.home = hm / spots.size()
		for i in spots.size():
			var c := _crow(holder)
			c.spot = i
			c.p = spots[i]
			c.yaw = rng.randf() * TAU
			f.birds.append(c)
		flocks.append(f)
		_land_all(f)


## Des places le long du faîtage (hauteur du toit de maisons.gd), loin des bouts et de la cheminée.
func _ridge_spots(h: Dictionary, n: int) -> Array:
	var b: Array = h.b[0]
	var x0: float = b[0]; var z0: float = b[1]; var x1: float = b[2]; var z1: float = b[3]
	var along_x := (x1 - x0) >= (z1 - z0)
	var Lr := (x1 - x0) if along_x else (z1 - z0)
	var w := (z1 - z0) if along_x else (x1 - x0)
	var pitch := deg_to_rad(42.0 if h.toit == "ardoise" else 38.0)
	var top := Maisons.FL + int(h.et) * Maisons.ETAGE + 0.15
	var yr := top + w * 0.5 * tan(pitch)
	var hl := Lr * 0.5
	var hw := w * 0.5
	var rl := (hl - hw) if Lr / w < 1.3 else hl + 0.3
	var c := Vector3((x0 + x1) * 0.5, yr, (z0 + z1) * 0.5)
	var e := Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1)
	var out: Array = []
	var cut := _chimney_y(c, e, rl, yr) if not Bourg.pret() else {}
	var tries := 0
	while out.size() < n and tries < 40:
		tries += 1
		var u := rng.randf_range(-0.75, 0.75) * maxf(rl, 0.8)
		var p := c + e * u
		if cut.has(int(round(u * 2.0))) or cut.has(int(round(u * 2.0)) - 1) or cut.has(int(round(u * 2.0)) + 1): continue
		if Bourg.pret(): p.y = Bourg.toit(p.x, p.z)
		var ok := p.y > 3.0
		for s in out:
			if s.distance_to(p) < 0.5: ok = false
		if ok: out.append(p)
	return out


## Les cheminées sont posées au hasard (graine de la maison) : on les cherche dans le maillage du quartier, en
## regardant ce qui dépasse du faîtage tous les 50 cm. Renvoie les pas (u × 2) occupés.
func _chimney_y(c: Vector3, e: Vector3, rl: float, yr: float) -> Dictionary:
	var out := {}
	var mis: Array = []
	if G.act2 and G.act2.maisons:
		for mi in G.act2.maisons.find_children("Murs", "MeshInstance3D", true, false):
			var bb: AABB = mi.global_transform * mi.get_aabb()
			if bb.grow(1.0).has_point(Vector3(c.x, bb.get_center().y, c.z)): mis.append(mi)
	for mi in mis:
		var tm: TriangleMesh = _tm(mi)
		if tm == null: continue
		var inv: Transform3D = mi.global_transform.affine_inverse()
		for k in range(-int(rl * 2.0) - 1, int(rl * 2.0) + 2):
			var p := c + e * (k * 0.5)
			var a := inv * Vector3(p.x, yr + 4.0, p.z)
			var bpt := inv * Vector3(p.x, yr + 0.25, p.z)
			var hit: Dictionary = tm.intersect_segment(a, bpt)
			if not hit.is_empty(): out[k] = true
	return out


var _tms := {}
func _tm(mi: MeshInstance3D) -> TriangleMesh:
	if not _tms.has(mi.mesh):
		_tms[mi.mesh] = mi.mesh.generate_triangle_mesh()
	return _tms[mi.mesh]


func _land_all(f: Dictionary) -> void:
	f.st = "perche"
	f.t = 0.0
	for c in f.birds:
		c.st = "perche"
		c.p = f.spots[c.spot]
		c.v = Vector3.ZERO
		c.n.visible = true
		_pose(c, 0.0, true)


func _pose(c: Dictionary, dt: float, perched: bool) -> void:
	c.n.position = c.p + Vector3(0, c.hop, 0)
	c.n.rotation = Vector3(0, c.yaw, 0)
	if c.has("ap"):
		_pose_model(c, perched)
		return
	var w: Array = c.w
	if perched:
		var open: float = 0.0
		if c.act == "ailes": open = sin(clampf(c.act_t / 0.8, 0.0, 1.0) * PI)
		for i in 2:
			var side := 1.0 if i == 0 else -1.0
			w[i].rotation = Vector3(0.0, side * lerpf(1.52, 0.3, open), side * lerpf(-0.12, 0.5 + 0.3 * sin(_time * 22.0), open))
		var peck: float = sin(clampf(c.act_t / 0.5, 0.0, 1.0) * PI) * 0.75 if c.act == "picore" else 0.0
		c.tilt.rotation = Vector3(-0.42 + peck, 0, 0)
	else:
		var hs := Vector2(c.v.x, c.v.z).length()
		var climb: float = clampf(c.v.y / maxf(hs, 0.5), -1.0, 1.0)
		c.tilt.rotation = Vector3(-climb * 0.5, 0, c.get("bank", 0.0))
		var glide: bool = c.v.y < 0.3 and hs > 6.0 and fmod(c.flap * 0.11, 1.0) > 0.55
		for i in 2:
			var side := 1.0 if i == 0 else -1.0
			var a: float = 0.12 if glide else sin(c.flap) * 0.95 + 0.1
			w[i].rotation = Vector3(0.0, side * 0.12, side * a)


## Le vrai corbeau : il regarde autour de lui (Crow_Look), sautille (Crow_Walk), déploie les ailes en criant
## (Crow_Threat), décolle (Crow_FlyUp), bat des ailes (Crow_Fly) et plane (Crow_Float). Picorer = le corps penché.
func _pose_model(c: Dictionary, perched: bool) -> void:
	var want := "Crow_Look"
	if perched:
		var peck: float = sin(clampf(c.act_t / 0.5, 0.0, 1.0) * PI) * 0.6 if c.act == "picore" else 0.0
		c.tilt.rotation = Vector3(peck, 0, 0)
		if c.act == "saut": want = "Crow_Walk"
		elif c.act == "ailes": want = "Crow_Threat"
		else: want = c.look
	else:
		var hs := Vector2(c.v.x, c.v.z).length()
		var climb: float = clampf(c.v.y / maxf(hs, 0.5), -1.0, 1.0)
		c.tilt.rotation = Vector3(-climb * 0.35, 0, c.get("bank", 0.0))
		if c.st == "envol" and c.p.y < c.get("y0", c.p.y) + 1.5: want = "Crow_FlyUp"
		elif c.v.y < 0.3 and hs > 6.0 and fmod(c.flap * 0.11, 1.0) > 0.55: want = "Crow_Float"
		else: want = "Crow_Fly"
	if want != c.cur and c.an.has(want):
		c.cur = want
		c.ap.play(c.an[want], 0.25)
	c.ap.speed_scale = 1.4 if want == "Crow_Fly" and c.v.y > 0.5 else 1.0


func _tick_crows(dt: float, pp: Vector3, cam: Camera3D) -> void:
	# un bruit fort tout près (coup de feu, brique, alarme) : tout ce qui est perché dans le rayon s'envole
	var loud: Array = []
	for nz in G.noises:
		if nz.t > _noise_seen and nz.r >= 14.0: loud.append(nz)
	if not G.noises.is_empty(): _noise_seen = maxf(_noise_seen, G.noises[-1].t)
	for f in flocks:
		var d := Vector2(f.home.x - pp.x, f.home.z - pp.z).length()
		f.cd = maxf(0.0, f.cd - dt)
		match f.st:
			"perche", "retour":
				var why := ""
				if d < ALARM_R and absf(pp.y - f.home.y) < 8.0: why = "approche"
				for nz in loud:
					if nz.p.distance_to(f.home) < minf(SHOT_R, nz.r * 1.2): why = "bruit"
				if calm: why = ""
				if why != "" and (f.st == "perche" or f.t > 1.0):
					_flee(f, pp, why)
				elif f.st == "retour":
					f.t += dt
					var all := true
					for c in f.birds:
						if c.st != "perche": all = false
					if all:
						f.st = "perche"
						events.append({"t": _time, "e": "pose", "f": flocks.find(f)})
			"parti":
				f.t -= dt
				if f.t <= 0.0 and d > BACK_R:
					_come_back(f)
		var near := d < 70.0
		for c in f.birds:
			# le vrai corbeau n'est animé que près du joueur, ou en vol
			if c.has("ap"): c.ap.active = (near and c.st == "perche") or c.st in ["envol", "retour"]
			_tick_bird(f, c, dt, near)


func _flee(f: Dictionary, pp: Vector3, why: String) -> void:
	f.st = "vol"
	f.t = rng.randf_range(25.0, 40.0)
	var away := Vector3(f.home.x - pp.x, 0, f.home.z - pp.z)
	if away.length() < 0.5: away = Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1))
	away = away.normalized().rotated(Vector3.UP, rng.randf_range(-0.5, 0.5))
	f.flee = away
	for c in f.birds:
		c.st = "envol"
		c.delay = rng.randf_range(0.0, 0.35)
		c.v = Vector3.ZERO
		c.act = ""
		c.hop = 0.0
	Sfx.play3d("envol", f.home + Vector3(0, 0.3, 0), 2.0)
	Sfx.play3d("corbeau", f.home + Vector3(0, 0.6, 0), 4.0)
	# le cri porte : les morts du coin viennent voir (étape 20)
	if G.mode == "play": G.noise(f.home, 16.0, "cri")
	events.append({"t": _time, "e": "envol", "f": flocks.find(f), "why": why})


func _come_back(f: Dictionary) -> void:
	f.st = "retour"
	f.t = 0.0
	var from: Vector3 = f.home + f.flee.rotated(Vector3.UP, rng.randf_range(-0.6, 0.6)) * 55.0 + Vector3(0, 22.0, 0)
	for c in f.birds:
		c.st = "retour"
		c.p = from + Vector3(rng.randf_range(-3, 3), rng.randf_range(-2, 2), rng.randf_range(-3, 3))
		c.v = (f.spots[c.spot] - c.p).normalized() * 9.0
		c.n.visible = true
	events.append({"t": _time, "e": "retour", "f": flocks.find(f)})


func _tick_bird(f: Dictionary, c: Dictionary, dt: float, near: bool) -> void:
	match c.st:
		"perche":
			if not near: return
			c.t -= dt
			if c.act != "":
				c.act_t += dt
				if c.act == "saut":
					c.hop = sin(clampf(c.act_t / 0.3, 0.0, 1.0) * PI) * 0.09
				if c.act_t > (0.3 if c.act == "saut" else (1.6 if c.has("ap") else 0.8) if c.act == "ailes" else 0.5):
					c.act = ""; c.hop = 0.0
			if c.t <= 0.0:
				c.t = rng.randf_range(0.8, 4.0)
				var r := rng.randf()
				if c.has("ap") and rng.randf() < 0.15: c.look = "Crow_Look2" if c.look == "Crow_Look" else "Crow_Look"
				if r < 0.35: c.yaw += rng.randf_range(-1.2, 1.2)
				elif r < 0.65: c.act = "picore"
				elif r < 0.8: c.act = "saut"; c.yaw += rng.randf_range(-0.6, 0.6)
				elif r < 0.88: c.act = "ailes"
				elif r < 0.93 and G.player:
					# un cri de temps en temps, quand on est assez près pour l'entendre
					var pd: float = c.p.distance_to(G.player.global_position)
					if pd < 45.0: Sfx.play3d("corbeau", c.p + Vector3(0, 0.2, 0), -6.0, rng.randf_range(0.95, 1.08))
				c.act_t = 0.0
			_pose(c, dt, true)
		"envol":
			c.delay -= dt
			if c.delay > 0.0:
				_pose(c, dt, true)
				return
			if c.v == Vector3.ZERO:
				c.v = f.flee * 2.5 + Vector3(rng.randf_range(-1, 1), 4.5, rng.randf_range(-1, 1))
				c.y0 = c.p.y
			var want: Vector3 = f.flee * 10.0 + Vector3(0, 3.5 if c.p.y < f.home.y + 20.0 else 0.0, 0)
			var turn := sin(_time * 1.3 + c.spot) * 0.25
			want = want.rotated(Vector3.UP, turn)
			c.v = c.v.lerp(want, 1.0 - exp(-1.6 * dt))
			c.bank = lerpf(c.get("bank", 0.0), -turn * 1.4, 1.0 - exp(-3.0 * dt))
			c.p += c.v * dt
			c.yaw = atan2(c.v.x, c.v.z)
			c.flap += dt * (16.0 if c.v.y > 0.5 else 11.0)
			_pose(c, dt, false)
			if Vector2(c.p.x - f.home.x, c.p.z - f.home.z).length() > 80.0:
				c.st = "parti"
				c.n.visible = false
				var gone := true
				for o in f.birds:
					if o.st != "parti": gone = false
				if gone: f.st = "parti"
		"retour":
			var tgt: Vector3 = f.spots[c.spot]
			var to: Vector3 = tgt - c.p
			var dist: float = to.length()
			var spd := clampf(dist * 0.9, 1.6, 9.0)
			c.v = c.v.lerp(to.normalized() * spd, 1.0 - exp(-2.5 * dt))
			c.p += c.v * dt
			if Vector2(c.v.x, c.v.z).length() > 0.3: c.yaw = atan2(c.v.x, c.v.z)
			c.bank = 0.0
			c.flap += dt * (14.0 if dist < 3.0 else 8.0)
			_pose(c, dt, false)
			if dist < 0.12:
				c.st = "perche"
				c.p = tgt
				c.v = Vector3.ZERO
				c.act = "ailes"; c.act_t = 0.4
				_pose(c, dt, true)

# ------------------------------------------------------------------ papiers et feuilles
func _bits_make() -> void:
	var holder := Node3D.new()
	holder.name = "Envolees"
	add_child(holder)
	var pap := load("res://assets/rues/papiers.png") as Texture2D
	var fe := load("res://assets/vivant/feuilles.png") as Texture2D
	# papiers de l'atlas de la rue : journal, cahier, tract, avis, enveloppe, ticket
	for k in [0, 1, 3, 4, 6, 7]:
		var m := StandardMaterial3D.new()
		m.albedo_texture = pap
		m.uv1_scale = Vector3(0.25, 0.5, 1)
		m.uv1_offset = Vector3((k % 4) * 0.25, (k / 4) * 0.5, 0)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.4
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.92
		m.albedo_color = Color(0.68, 0.64, 0.58)        # salis, comme ceux qui traînent par terre
		_bit_mats.append({"m": m, "s": Vector2.ONE * [0.26, 0.3, 0.26, 0.27, 0.27, 0.26][[0, 1, 3, 4, 6, 7].find(k)], "leaf": false})
	for k in 4:
		var m := StandardMaterial3D.new()
		m.albedo_texture = fe
		m.uv1_scale = Vector3(0.5, 0.5, 1)
		m.uv1_offset = Vector3((k % 2) * 0.5, (k / 2) * 0.5, 0)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.5
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.8
		_bit_mats.append({"m": m, "s": Vector2(0.17, 0.17), "leaf": true})   # feuilles de platane : 15 à 25 cm
	var n: int = [8, 12, 14, 16][clampi(int(G.settings.quality), 0, 3)]
	for i in n:
		var bm: Dictionary = _bit_mats[(i * 7) % _bit_mats.size()] if i % 3 == 0 else _bit_mats[6 + i % 4]
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = bm.s * rng.randf_range(0.85, 1.15)
		q.orientation = PlaneMesh.FACE_Y
		mi.mesh = q
		mi.material_override = bm.m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		holder.add_child(mi)
		bits.append({"n": mi, "p": Vector3.ZERO, "v": Vector3.ZERO, "rot": Vector3.ZERO, "w": Vector3.ZERO, "air": false,
			"leaf": bm.leaf, "still": 0.0, "on": false, "k": rng.randf_range(0.7, 1.3), "ph": rng.randf() * TAU})


## Une rafale de temps en temps sur un vent de fond.
func wind_at(t: float) -> float:
	var g := sin(t * 0.37) * sin(t * 0.131 + 1.7) + 0.5 * sin(t * 0.83 + 0.4)
	return 1.6 + 2.8 * clampf(g, 0.0, 1.5)


func _outdoor(x: float, z: float) -> bool:
	if Grid.zone_at(x, z) != "ville": return false
	var c := Grid.cell_at(x, z)
	if c < 0 or not Grid.walkable(c): return false
	if Maisons.covers(x, z, 0.3): return false
	if G.batiments and G.batiments.covers(x, z, 0.3): return false
	return true


func _respawn(b: Dictionary, pp: Vector3, cam: Camera3D, first: bool) -> bool:
	for k in 10:
		var ang := rng.randf_range(-1.1, 1.1)
		var r := rng.randf_range(2.0, 11.0) if first else rng.randf_range(7.0, 11.5)
		var dir := (-WIND).rotated(Vector3.UP, ang) if not first else Vector3(1, 0, 0).rotated(Vector3.UP, rng.randf() * TAU)
		var p := pp + dir * r
		if not _outdoor(p.x, p.z): continue
		p.y = Rues.floor_y(p.x, p.z) + 0.004
		# pas sous les yeux du joueur (sauf au début : ils sont déjà là, posés)
		if not first and cam and cam.is_position_in_frustum(p) and r < 11.0: continue
		b.p = p
		b.v = Vector3.ZERO
		b.air = not first and rng.randf() < 0.35
		if b.air: b.p.y += rng.randf_range(0.3, 1.6)
		b.rot = Vector3(0, rng.randf() * TAU, 0)
		b.w = Vector3.ZERO
		b.still = 0.0
		b.on = true
		b.n.visible = true
		return true
	return false


func _tick_bits(dt: float, pp: Vector3, cam: Camera3D, out: bool) -> void:
	if not out:
		for b in bits:
			if b.on: b.on = false; b.n.visible = false
		return
	var wv := wind_at(_time)
	_gust = wv
	for b in bits:
		if not b.on:
			_respawn(b, pp, cam, true)
			continue
		var dpp := Vector2(b.p.x - pp.x, b.p.z - pp.z).length()
		if dpp > 14.0 or (b.still > 8.0 and dpp > 6.0 and not (cam and cam.is_position_in_frustum(b.p))):
			_respawn(b, pp, cam, false)
			continue
		var gy := Rues.floor_y(b.p.x, b.p.z)
		var k: float = b.k * (1.5 if b.leaf else 1.0)
		var w := WIND * wv
		if b.air:
			# en l'air : porté par le vent, il tombe en virevoltant (vitesse limite faible, surtout la feuille)
			b.v.x = lerpf(b.v.x, w.x * 0.9, 1.0 - exp(-1.8 * k * dt))
			b.v.z = lerpf(b.v.z, w.z * 0.9, 1.0 - exp(-1.8 * k * dt))
			b.v.y = maxf(b.v.y - 3.0 * dt, -0.55 if b.leaf else -0.75) + sin(_time * 5.0 + b.ph) * 0.9 * dt
			b.w = b.w.lerp(Vector3(sin(_time * 2.3 + b.ph), cos(_time * 1.7 + b.ph), sin(_time * 3.1 + b.ph)) * 7.0, 1.0 - exp(-2.0 * dt))
			if b.p.y <= gy + 0.004 and b.v.y < 0.0:
				b.air = false
				b.p.y = gy + 0.004
				b.v.y = 0.0
		else:
			# par terre : il glisse quand la rafale est assez forte, se soulève parfois
			var push := maxf(0.0, wv - (2.2 if b.leaf else 3.0) / k)
			var tgt := WIND * push * (0.55 if b.leaf else 0.4)
			b.v.x = lerpf(b.v.x, tgt.x, 1.0 - exp(-3.0 * dt))
			b.v.z = lerpf(b.v.z, tgt.z, 1.0 - exp(-3.0 * dt))
			b.v.y = 0.0
			b.p.y = gy + 0.004
			b.w = b.w.lerp(Vector3(0, push * (2.0 if b.leaf else 0.6) * sin(b.ph), 0), 1.0 - exp(-3.0 * dt))
			b.rot.x = lerp_angle(b.rot.x, 0.0, 1.0 - exp(-6.0 * dt))
			b.rot.z = lerp_angle(b.rot.z, 0.0, 1.0 - exp(-6.0 * dt))
			if push > 0.6 and rng.randf() < dt * push * (0.5 if b.leaf else 0.25):
				b.air = true
				b.v.y = rng.randf_range(1.0, 2.6)
		# contre un mur, une voiture, une bordure haute : il s'arrête là (comme les tas de feuilles dans les coins)
		var np: Vector3 = b.p + b.v * dt
		if (np.x != b.p.x or np.z != b.p.z) and not _outdoor(np.x, np.z):
			b.v.x = 0.0; b.v.z = 0.0
			np = b.p + Vector3(0, b.v.y * dt, 0)
		b.still = b.still + dt if Vector2(b.v.x, b.v.z).length() < 0.05 else 0.0
		b.p = np
		b.rot += b.w * dt
		b.n.position = b.p
		b.n.rotation = b.rot

# ------------------------------------------------------------------ l'hélicoptère qui passe au loin
func _heli_make() -> void:
	heli_x = load("res://scripts/extraction.gd").new()
	heli_x.name = "HelicoLointain"
	add_child(heli_x)
	heli_x._heli_build()
	heli_x.phase = ""
	heli_x.heli.visible = false
	heli_x.snd.stop()
	heli_x.spot.visible = false           # de jour, pas de phare
	heli_x.snd.volume_db = 0.0
	heli_x.snd.max_distance = 700.0
	heli_x.snd.unit_size = 30.0
	for m in heli_x.heli.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Un passage : une ligne droite, haute (70 à 95 m), qui passe à 110-200 m du joueur ; 900 m en 20 s environ.
func heli_pass(pp: Vector3) -> void:
	var ang := rng.randf() * TAU
	var side := Vector3(cos(ang), 0, sin(ang))
	var dir := side.rotated(Vector3.UP, PI / 2)
	var c := Vector3(pp.x, 0, pp.z) + side * rng.randf_range(110.0, 200.0)
	var y := rng.randf_range(70.0, 95.0)
	heli = {"a": c - dir * 450.0 + Vector3(0, y, 0), "b": c + dir * 450.0 + Vector3(0, y - rng.randf_range(0.0, 12.0), 0),
		"t": 0.0, "dur": rng.randf_range(19.0, 24.0), "min": 1e9}
	heli_x.heli.visible = true
	heli_x.heli.position = heli.a
	heli_x.snd.play()
	events.append({"t": _time, "e": "helico"})


func _tick_heli(dt: float, pp: Vector3, cam: Camera3D) -> void:
	var busy: bool = G.extraction != null and G.extraction.heli != null
	if heli.is_empty():
		heli_t -= dt
		if heli_t <= 0.0 and not busy and G.act2.city_seen:
			heli_pass(pp)
		return
	heli.t += dt
	var k: float = heli.t / heli.dur
	var a: Vector3 = heli.a
	var b: Vector3 = heli.b
	var p := a.lerp(b, k)
	var h: Node3D = heli_x.heli
	h.position = p
	var d := b - a
	h.rotation = Vector3(0.12, atan2(d.x, d.z), sin(heli.t * 0.4) * 0.04)   # nez un peu bas : il file
	heli_x.rotor.rotation.y += dt * 26.0
	heli_x.rotor_t.rotation.x += dt * 60.0
	heli.min = minf(heli.min, Vector2(p.x - pp.x, p.z - pp.z).length())
	if k >= 1.0 or busy:
		h.visible = false
		heli_x.snd.stop()
		events.append({"t": _time, "e": "helico_fin", "min": heli.min})
		heli = {}
		heli_t = rng.randf_range(110.0, 200.0)

# ------------------------------------------------------------------ les bruits du monde, au loin
func _far_make() -> void:
	for i in 3:
		var a := AudioStreamPlayer3D.new()
		a.bus = "SFX"
		a.unit_size = 40.0
		a.max_distance = 0.0
		a.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		a.attenuation_filter_cutoff_hz = 20500.0
		a.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		add_child(a)
		far.append(a)


func far_sound(kind: String, pp: Vector3) -> void:
	var a: AudioStreamPlayer3D = far[{"tirs_loin": 0, "chien": 1, "sirene_loin": 2}[kind]]
	var s := Sfx.pick(kind)
	if s == null: return
	var r: float = {"tirs_loin": rng.randf_range(160.0, 320.0), "chien": rng.randf_range(90.0, 200.0), "sirene_loin": rng.randf_range(260.0, 420.0)}[kind]
	var ang := rng.randf() * TAU
	a.stream = s
	a.global_position = Vector3(pp.x, 6.0, pp.z) + Vector3(cos(ang), 0, sin(ang)) * r
	a.volume_db = {"tirs_loin": 14.0, "chien": 8.0, "sirene_loin": 16.0}[kind] + lerpf(-12.0, 0.0, G.act2.outside)
	a.pitch_scale = rng.randf_range(0.94, 1.05)
	a.play()
	events.append({"t": _time, "e": kind, "d": r})


func _tick_far(dt: float, pp: Vector3) -> void:
	for kind in far_t:
		far_t[kind] -= dt
		if far_t[kind] <= 0.0:
			far_t[kind] = {"tirs_loin": rng.randf_range(35.0, 80.0), "chien": rng.randf_range(40.0, 90.0), "sirene_loin": rng.randf_range(90.0, 160.0)}[kind]
			if G.act2.outside > 0.1: far_sound(kind, pp)

# ------------------------------------------------------------------ le haut-parleur de l'armée
func _hp_make() -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/vivant.json"))
	if d != null and d.has("hautparleur"):
		hp_text = d.hautparleur.texte
		hp_dur = float(d.hautparleur.dur)
	var s = load("res://assets/vivant/hautparleur.ogg")
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color(0.36, 0.38, 0.35)
	grey.roughness = 0.55
	grey.metallic = 0.6
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.1, 0.1, 0.1)
	dark.roughness = 0.7
	for i in HP.size():
		var base: Vector3 = HP[i]
		base.y = Rues.floor_y(base.x, base.z)
		var pole := Node3D.new()
		pole.name = "HautParleur%d" % i
		add_child(pole)
		pole.position = base
		if Cat.has("rue/hautparleurs"):
			# le vrai poteau : 5,5 m, pavillons rouillés tournés vers la ville
			var m := Cat.inst("rue/hautparleurs")
			m.rotation.y = PI if i == 0 else PI * 0.75
			pole.add_child(m)
		else:
			_hp_pole(pole, i, grey, dark)
		var a := AudioStreamPlayer3D.new()
		a.bus = "SFX"
		a.stream = s
		a.unit_size = 26.0
		a.max_distance = 320.0
		a.volume_db = 6.0
		a.attenuation_filter_cutoff_hz = 7000.0
		a.position = Vector3(0, 5.2, 0)
		pole.add_child(a)
		hp_snd.append(a)


## Repli : le poteau fait ici (tube, boîtier de l'ampli, bras, deux pavillons).
func _hp_pole(pole: Node3D, i: int, grey: Material, dark: Material) -> void:
	var cy := CylinderMesh.new(); cy.top_radius = 0.055; cy.bottom_radius = 0.075; cy.height = 6.2; cy.radial_segments = 10
	_mi(pole, cy, grey, Vector3(0, 3.1, 0))
	var bx := BoxMesh.new(); bx.size = Vector3(0.24, 0.32, 0.14)
	_mi(pole, bx, grey, Vector3(0, 2.2, 0.1))                # boîtier de l'ampli
	var arm := BoxMesh.new(); arm.size = Vector3(0.9, 0.05, 0.05)
	_mi(pole, arm, grey, Vector3(0, 5.75, 0))
	# deux pavillons : l'un vers la ville, l'autre de travers
	for k in 2:
		var hn := Node3D.new()
		hn.position = Vector3((k - 0.5) * 0.8, 5.65, 0.0)
		hn.rotation = Vector3(0.18, (PI if i == 0 else PI * 0.75) + (k - 0.5) * 1.1, 0)
		pole.add_child(hn)
		var cone := CylinderMesh.new(); cone.top_radius = 0.07; cone.bottom_radius = 0.24; cone.height = 0.42; cone.radial_segments = 16
		_mi(hn, cone, grey, Vector3(0, 0, 0.21), Vector3(PI / 2, 0, 0))
		var cap := CylinderMesh.new(); cap.top_radius = 0.09; cap.bottom_radius = 0.09; cap.height = 0.12; cap.radial_segments = 12
		_mi(hn, cap, dark, Vector3(0, 0, -0.04), Vector3(PI / 2, 0, 0))


func _mi(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	m.rotation = rot
	parent.add_child(m)
	return m


func hp_say() -> void:
	for a in hp_snd: a.play()
	hp_play = 0.0
	events.append({"t": _time, "e": "hautparleur"})


func _tick_hp(dt: float, pp: Vector3) -> void:
	if hp_play >= 0.0:
		hp_play += dt
		if hp_play > hp_dur + 0.5: hp_play = -1.0; hp_t = HP_EVERY
		return
	hp_t -= dt
	# il parle tant que l'armée tient le quartier : pas pendant l'extraction
	if hp_t <= 0.0 and G.act2.city_seen and not (G.extraction and G.extraction.heli):
		hp_say()


## Le sous-titre du haut-parleur : la phrase en cours (le texte est coupé en phrases, au prorata de leur longueur),
## seulement si on l'entend (à moins de 110 m d'un poteau, dehors).
func subtitle() -> String:
	if hp_play < 0.0 or hp_text == "" or G.player == null: return ""
	if G.act2 == null or G.act2.outside < 0.3: return ""
	var pp: Vector3 = G.player.global_position
	var near := false
	for a in hp_snd:
		if a.global_position.distance_to(pp) < 110.0: near = true
	if not near: return ""
	var parts: Array = []
	var cur := ""
	for ch in hp_text:
		cur += ch
		if ch == "." or ch == ":":
			parts.append(cur.strip_edges()); cur = ""
	if cur.strip_edges() != "": parts.append(cur.strip_edges())
	var tot := 0
	for p in parts: tot += p.length()
	var at := 0.4
	var t := hp_play
	for p in parts:
		var d: float = (hp_dur - 0.8) * p.length() / tot
		if t < at + d: return p if t >= at - 0.1 else ""
		at += d
	return ""

# ------------------------------------------------------------------
func tick(dt: float) -> void:
	if not _built or G.player == null: return
	_time += dt
	var pp: Vector3 = G.player.global_position
	var cam := G.camera
	var in_town: bool = G.act2 != null and G.act2.city_seen
	_tick_crows(dt, pp, cam)
	_tick_bits(dt, pp, cam, in_town and G.act2.outside > 0.5)
	_tick_heli(dt, pp, cam)
	if in_town:
		_tick_far(dt, pp)
		_tick_hp(dt, pp)
