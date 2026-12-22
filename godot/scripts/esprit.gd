class_name Esprit
extends Zombie
## Un esprit du bowling (esprits.gd). Il flotte, passe à travers les murs, fonce, griffe et recule. À peine visible, il
## encaisse mal les balles dans le noir : la lampe torche le fige et le rend solide. Ni sang, ni corps : il part en fumée.
## « raymond » : le champion mort en 1987. Il lance des boules fantômes et appelle les siens.

const TEINTES := {"esprit": Color(0.40, 0.80, 1.0), "raymond": Color(0.45, 1.0, 0.52)}
static var _bruit: NoiseTexture2D
var mat: Array[ShaderMaterial] = []
var chef := false                       # Raymond
var eclaire := 0.0                      # 0 dans le noir, 1 en plein dans la lampe
var _bas := 0.0
var _phase := 0.0
var _cote := 1.0
var _recul := 0.0
var _lumiere: OmniLight3D
var _boule_t := 4.0
var _elan := -1.0
var _appels := 0

func setup(px: float, pz: float, stats: Dictionary) -> void:
	type = "civil"; special = "esprit"; boss = false
	mkey = String(stats.get("mkey", "esprit"))
	if mkey == "": mkey = "esprit"
	chef = mkey == "raymond"
	kind = "walk"; x = px; z = pz
	yaw = atan2(G.player.x - x, G.player.z - z)
	hp = float(stats.get("hp", 260.0)); max_hp = hp
	speed = float(stats.get("speed", 2.6)); dmg_k = 0.9 if chef else 0.6
	scale_k = 1.0; H = 2.6 if chef else 2.0
	body_r = 0.55 if chef else 0.42; body_h = H * 0.86
	head_off = 0.0
	_phase = randf() * TAU; _cote = [-1.0, 1.0].pick_random()
	tilt = Node3D.new(); add_child(tilt)
	# un squelette d'un seul os : tout ce qui demande « où est sa tête ? » marche encore
	skel = Skeleton3D.new(); tilt.add_child(skel)
	skel.add_bone("Head")
	skel.set_bone_rest(0, Transform3D(Basis(), Vector3(0, H * 0.84, H * 0.08))); skel.reset_bone_poses()
	bi = {"head": 0, "neck": 0}
	model = load("res://assets/bowling/chaines.glb").instantiate()
	model.scale = Vector3.ONE * (H / 2.0)
	tilt.add_child(model)
	if _bruit == null:
		_bruit = NoiseTexture2D.new(); _bruit.width = 128; _bruit.height = 128; _bruit.seamless = true
		var nz := FastNoiseLite.new(); nz.frequency = 0.035; nz.fractal_octaves = 4; _bruit.noise = nz
	for m in model.find_children("*", "MeshInstance3D", true, false):
		m.layers = 4; m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.extra_cull_margin = 1.0; m.lod_bias = 6.0          # jamais la version simplifiée : la robe est faite de lambeaux, elle partirait en miettes
		if mi == null: mi = m
		for s in m.mesh.get_surface_count():
			var sm := ShaderMaterial.new(); sm.shader = preload("res://shaders/esprit.gdshader")
			var b := m.mesh.surface_get_material(s) as BaseMaterial3D
			if not chef and b and b.albedo_texture == null:          # seul Raymond traîne des chaînes
				var rien := StandardMaterial3D.new(); rien.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; rien.albedo_color = Color(0, 0, 0, 0); m.set_surface_override_material(s, rien); continue
			sm.set_shader_parameter("tex", b.albedo_texture if b else null)
			sm.set_shader_parameter("bruit", _bruit); sm.set_shader_parameter("teinte", TEINTES.get(mkey, TEINTES.esprit)); sm.set_shader_parameter("haut", H)
			m.set_surface_override_material(s, sm); mat.append(sm)
	_lumiere = OmniLight3D.new(); _lumiere.light_color = TEINTES.get(mkey, TEINTES.esprit); _lumiere.omni_range = 5.0 if chef else 3.2; _lumiere.light_energy = 0.0
	_lumiere.position.y = H * 0.6; _lumiere.light_specular = 0.1; tilt.add_child(_lumiere)
	voice = AudioStreamPlayer3D.new(); voice.position.y = 1.5; voice.bus = "SFX"; voice.unit_size = 6.0; voice.max_distance = 60.0
	add_child(voice)
	groan_t = randf_range(0.5, 3.0)
	_bas = gy() + 0.1
	state = "rise"
	position = Vector3(x, _bas, z); rotation.y = yaw
	_fondu(1.0)
	Sfx.play3d("esprit_vient", position + Vector3.UP, 2.0 if chef else -3.0, 0.7 if chef else randf_range(0.9, 1.15))

func gy() -> float:
	return ground_fn.call(x, z) if ground_fn.is_valid() else Rues.floor_y(x, z)

func head_pos() -> Vector3:
	return position + Basis(Vector3.UP, rotation.y) * Vector3(0, H * 0.84, H * 0.08)

func _fondu(f: float) -> void:
	for m in mat: m.set_shader_parameter("fond", f)

## La part des coups qu'il prend : presque rien dans le noir, tout dans la lampe.
func prise() -> float: return lerpf(0.4, 1.5, eclaire)

func _lampe(dt: float) -> void:
	var P = G.player
	var v := position + Vector3(0, H * 0.5, 0) - G.camera.global_position
	var d := v.length()
	var on: bool = P.torch_on and P.torch_cut <= 0.0 and d < 15.0 and (d < 1.2 or v.normalized().dot(-G.camera.global_transform.basis.z) > 0.93)
	eclaire = move_toward(eclaire, 1.0 if on else 0.0, dt * (3.2 if on else 1.4))

func tick(dt: float, playing: bool) -> void:
	t += dt; hit_cd -= dt; flinch = maxf(0.0, flinch - dt); p_flinch = maxf(0.0, p_flinch - dt * 4.0)
	stun = maxf(0.0, stun - dt); stag_t = maxf(0.0, stag_t - dt)
	if state == "dead":
		if avale >= 0.0: _avale_tick(dt); return
		_fondu(clampf(t / 1.3, 0.0, 1.0)); position.y += dt * 0.7
		_lumiere.light_energy = maxf(0.0, 3.0 * (1.0 - t * 1.4))
		if t > 1.4: remove()
		return
	_lampe(dt)
	if tire_t > 0.0 and not loin: _tire_tick(dt)
	var P = G.player
	var dx: float = P.x - x
	var dz: float = P.z - z
	var d := maxf(sqrt(dx * dx + dz * dz), 0.001)
	if state == "rise":
		_fondu(1.0 - clampf(t / 1.2, 0.0, 1.0))
		if t >= 1.2: state = "chase"; _fondu(0.0)
	elif loin:
		var p := Vector2(x, z).lerp(Vector2(net.x, net.z), 1.0 - exp(-9.0 * dt)); x = p.x; z = p.y
		yaw = lerp_angle(yaw, net.y, minf(1.0, dt * 10.0))
		if chef and state == "cri":
			_elan += dt
	elif statue > 0.0: statue -= dt
	elif stun <= 0.0: _flotte(dt, playing, d, dx, dz)
	# à la hauteur de celui qu'il chasse
	var but: float = (P.y if d < 26.0 and not loin or d < 8.0 else gy()) + 0.12 + 0.12 * sin(t * 2.1 + _phase)
	_bas = G.damp(_bas, but, 3.0, dt)
	position = Vector3(x, _bas, z); rotation.y = yaw
	animate(dt, 0.0, false)
	groan_t -= dt
	if groan_t <= 0.0:
		groan_t = randf_range(3.0, 7.0)
		if d < 30.0: Sfx.play3d_on(voice, "esprit_rale")

func _flotte(dt: float, playing: bool, d: float, dx: float, dz: float) -> void:
	var P = G.player
	var sp := speed * (1.0 - 0.72 * eclaire) * (0.4 if flinch > 0.0 else 1.0)
	var u := Vector2(dx, dz) / d
	var lat := Vector2(-u.y, u.x) * _cote
	var v := Vector2.ZERO
	if state == "cri": sp = 0.0
	if _recul > 0.0:
		_recul -= dt; v = -u * sp * 1.5 + lat * sp * 0.8
	elif state == "attack":
		atk += dt
		v = u * (7.0 if atk > 0.35 and atk < 0.62 else -0.4) * (1.0 - 0.7 * eclaire)
		if not atk_hit and atk > 0.42 and d < 1.35:
			atk_hit = true
			if playing and absf(P.y - _bas) < 1.8: P.zombie_attack(self); Sfx.play3d("esprit_touche", position + Vector3.UP, 0.0)
		if atk > 0.95: state = "chase"; _recul = randf_range(0.9, 1.7); _cote = -_cote
	else:
		var loin_ := 5.5 if chef else 0.0                       # Raymond garde ses distances : il a ses boules
		v = u * sp * clampf((d - loin_) * 0.8, -0.6, 1.0) + lat * sp * (0.75 * sin(t * 1.3 + _phase) if not chef else 0.8 * _cote)
		if not chef and playing and d < 2.3 and atk_t < 0.0:
			state = "attack"; atk = 0.0; atk_hit = false; Sfx.play3d_on(voice, "esprit_cri")
		if chef and playing: _raymond(dt, d)
	vx = G.damp(vx, v.x + sep_x * 1.2, 4.0, dt); vz = G.damp(vz, v.y + sep_z * 1.2, 4.0, dt)
	x += vx * dt; z += vz * dt
	if chef and G.esprits: 
		var c: Vector2 = Bowling.PLANCHE
		var r := Vector2(x, z) - c
		if Bowling.grenier(P.x, P.z): x = clampf(x, 156.4, 163.2); z = clampf(z, 64.0, 77.0)
		elif r.length() > 60.0: x = c.x; z = c.y
	yaw += wrapf(atan2(dx, dz) - yaw, -PI, PI) * minf(1.0, dt * 6.0)

## Le champion : un temps d'élan, bras levés, et la boule part. Il change de place quand on l'a trop touché.
func _raymond(dt: float, d: float) -> void:
	_boule_t -= dt
	if _boule_t <= 0.0:
		_boule_t = randf_range(2.6, 3.8) * (0.7 if hp < max_hp * 0.4 else 1.0)
		state = "cri"; _elan = 0.0
		Sfx.play3d("esprit_elan", position + Vector3.UP * 1.5, 4.0)
	var tiers := 2 - int(ceilf(hp / max_hp * 3.0)) + 1
	if tiers > _appels:
		_appels = tiers
		G.esprits.renfort(self)

func _elan_tick(dt: float) -> void:
	if state != "cri" or loin: return
	_elan += dt
	if _elan > 0.85:
		state = "chase"; _elan = -1.0
		if G.esprits: G.esprits.boule(position + Vector3(0, 1.0, 0) + Basis(Vector3.UP, rotation.y) * Vector3(0.5, 0, 0.6), G.camera.global_position + Vector3(0, -0.45, 0))

func animate(dt: float, _v: float, _run: bool) -> void:
	_elan_tick(dt)
	for m in mat:
		m.set_shader_parameter("bas", position.y); m.set_shader_parameter("eclaire", eclaire); m.set_shader_parameter("touche", p_flinch)
	var pen := 0.0
	if state == "attack": pen = 0.5 * sin(clampf(atk / 0.95, 0.0, 1.0) * PI)
	elif state == "cri": pen = -0.45 * sin(clampf(_elan / 0.85, 0.0, 1.0) * PI * 0.8)
	tilt.rotation = Vector3(0.10 + pen + 0.05 * sin(t * 1.7 + _phase), 0.0, 0.08 * sin(t * 1.3 + _phase))
	_lumiere.light_energy = (1.5 if chef else 0.8) * (0.8 + 0.2 * sin(t * 6.0 + _phase)) * clampf(t, 0.0, 1.0) + p_flinch

func recu(nx: float, nz: float, nyaw: float, s: String, k: String, nhp: float, _dort: bool) -> void:
	net = Vector3(nx, nyaw, nz); kind = k; hp = nhp
	if s == state or state == "rise" and t < 1.2 or s == "dead": return
	state = s
	if s == "attack": atk = 0.0; Sfx.play3d_on(voice, "esprit_cri")
	elif s == "cri": _elan = 0.0; Sfx.play3d("esprit_elan", position + Vector3.UP * 1.5, 4.0)

func hit(_pt: Vector3, dmg := 0.0, _head := false, _dir := Vector3.ZERO, _mark := false) -> void:
	p_flinch = 1.0
	if not chef: flinch = 0.25
	if dmg > max_hp * 0.2 and not chef and state == "attack": state = "chase"; _recul = 0.8

func wound(_pt: Vector3, _dir: Vector3, _head: bool) -> void: pass
func fling(_a: float, _b: float, _c: float) -> void: pass
func wake(_d: float) -> void: pass
func spot() -> void: pass
func hear(_p: Vector3, _wd: float, _rng: float, _sort: String, _f: Dictionary) -> void: pass

func die(head: bool) -> void:
	if G.reseau: G.reseau.tombe(self, head)
	state = "dead"; dead = true; t = 0.0
	if arme == "aspire": avaler()
	voice.stop()
	Sfx.play3d("esprit_meurt", position + Vector3.UP, 6.0 if chef else 1.0, 0.65 if chef else randf_range(0.9, 1.15))
	ecto(position + Vector3(0, H * 0.55, 0), 60 if chef else 26, 1.5 if chef else 1.0)
	if G.esprits: G.esprits.tombe(self)

## Éclats de lumière à la place du sang.
func ecto(p: Vector3, n := 10, k := 1.0) -> void:
	var c: Color = TEINTES.get(mkey, TEINTES.esprit)
	for i in n:
		G.fx.spark(p + Vector3(randf_range(-0.2, 0.2), randf_range(-0.3, 0.3), randf_range(-0.2, 0.2)) * k, Vector3(randf_range(-1.6, 1.6), randf_range(-0.2, 2.6), randf_range(-1.6, 1.6)) * k,
			randf_range(0.4, 1.0), randf_range(0.02, 0.05), c, Color(c.r, c.g, c.b, 0.0), -0.8)
