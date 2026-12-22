extends Node3D
## Étape 20 (le bruit compte) : les objets à lancer et les alarmes de voiture. Le bruit lui-même, sa portée et qui
## l'entend : G.noise (g.gd), Grid.sound_field (grid.gd), Zombie.hear (zombie.gd).
##
## Objets à lancer : bouteille, brique. G ou LB sur la manette, 3 au plus (player.gd : jets), trouvés en fouillant
## (étape 21). Ils volent (gravité, murs de la grille), et à l'impact font un bruit de 15 m de marche (« leurre ») :
## ceux qui errent, et ceux qui chassent sans voir le joueur, vont voir pendant quelques secondes. Un zombie touché de
## plein fouet encaisse un peu.
##
## Alarmes de voiture : sur quelques épaves de la ville (act2.gd : alarm_cars). Une balle ou une explosion dans la
## voiture : sirène 20 s, clignotants, bruit de 40 m répété toutes les 3 s, menace un peu plus haute. Elle se réarme
## une minute après.

const MAX_JETS := 3
const JET_BRUIT := 15.0
const JET_V := 13.5                   # vitesse du lancer (m/s)
const ALARM_T := 20.0
const ALARM_BRUIT := 40.0
const ALARM_REARM := 60.0
var flying: Array = []                # {"n", "kind", "p", "v", "t"}
var lying: Array = []                 # briques tombées : {"n", "t"}
var alarms: Array = []                # {"g", "x", "z", "r", "t", "cd", "lights", "snd", "beat"}
var cd := 0.0
var last_land := Vector3.INF          # dernier point d'impact d'un objet lancé (essai --only=bruit)
var _mats := {}
var _meshes := {}

func reset() -> void:
	for f in flying: f.n.queue_free()
	for b in lying: b.n.queue_free()
	flying.clear(); lying.clear()
	for a in alarms: _alarm_off(a); a.cd = 0.0
	cd = 0.0

# ------------------------------------------------------------------ lancer
func _model(kind: String) -> Node3D:
	if _mats.is_empty():
		var gl := StandardMaterial3D.new()
		gl.albedo_color = Color(0.16, 0.32, 0.18, 0.82)
		gl.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gl.roughness = 0.12; gl.metallic_specular = 0.7
		_mats.verre = gl
		_mats.brique = Mat.detail(Color(0.52, 0.24, 0.17), 0.0, 0.92, 30.0)
		_meshes.corps = Bloc.cyl(0.036, 0.19, 12, 0.006)
		_meshes.epaule = Bloc.cyl(0.036, 0.05, 12, 0.0, 0.014)
		_meshes.col = Bloc.cyl(0.014, 0.075, 10, 0.003)
		_meshes.brique = Bloc.box(Vector3(0.215, 0.065, 0.102), 0.006)
	var n := Node3D.new()
	if kind == "bouteille":
		for e in [["corps", 0.0], ["epaule", 0.12], ["col", 0.18]]:
			var m := MeshInstance3D.new()
			m.mesh = _meshes[e[0]]; m.material_override = _mats.verre; m.position.y = e[1]
			n.add_child(m)
	else:
		var m := MeshInstance3D.new()
		m.mesh = _meshes.brique; m.material_override = _mats.brique
		n.add_child(m)
	for m in n.get_children():
		(m as MeshInstance3D).gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(n)
	return n

## Le joueur lance ce qu'il a pris en dernier (la touche « lancer »).
func throw() -> void:
	var P = G.player
	if cd > 0.0 or not P.alive: return
	if P.jets.is_empty():
		G.say("RIEN À LANCER", Color(0.7, 0.7, 0.7))
		cd = 0.6
		return
	cd = 0.7
	var kind: String = P.jets.pop_back()
	var cam: Camera3D = G.camera
	var b := cam.global_transform.basis
	var dir := -b.z
	var p := cam.global_position + dir * 0.35 + b.x * 0.18 - b.y * 0.08
	var v := (dir + Vector3(0, 0.22, 0)).normalized() * JET_V + Vector3(P.vx, 0.0, P.vz) * 0.6
	if G.reseau: G.reseau.jet(kind, p, v)
	var n := _model(kind)
	n.position = p
	flying.append({"n": n, "kind": kind, "p": p, "v": v, "t": 0.0, "spin": Vector3(randf_range(6, 12), randf_range(-3, 3), randf_range(-2, 2))})
	Sfx.play("lancer", -10.0)
	P.rumble(0.15, 0.1, 0.08)

## À deux : l'autre joueur a lancé quelque chose. On le voit voler et casser ; les dégâts et le bruit viennent de chez lui.
func lancer_loin(kind: String, p: Vector3, v: Vector3) -> void:
	var n := _model(kind)
	n.position = p
	flying.append({"n": n, "kind": kind, "p": p, "v": v, "t": 0.0, "loin": true, "spin": Vector3(9, 1, 0)})

func give(kind: String) -> bool:
	var P = G.player
	if G.sac and not G.sac.room(kind): return false      # H4 : ce qui rentre dans le sac
	P.jets.append(kind)
	return true

func tick(dt: float) -> void:
	cd = maxf(0.0, cd - dt)
	for i in range(flying.size() - 1, -1, -1):
		var f: Dictionary = flying[i]
		f.t += dt
		var v: Vector3 = f.v
		v.y -= 9.8 * dt
		f.v = v
		var p0: Vector3 = f.p
		var step := v * dt
		var L := step.length()
		var dn := step / maxf(L, 1e-6)
		var hit_t := Grid.ray_t(p0, dn, L)
		var normal := -dn
		var zb_hit = null
		for zb in G.zombies:
			if zb.dead: continue
			var h = zb.ray_hit(p0, dn)
			if h != null and h.t < minf(hit_t, L): hit_t = h.t; zb_hit = zb
		var fy := Rues.floor_y(p0.x, p0.z)
		var p1 := p0 + step
		if p1.y <= fy and hit_t >= L:
			hit_t = L * clampf((p0.y - fy) / maxf(p0.y - p1.y, 1e-4), 0.0, 1.0); normal = Vector3.UP
		elif hit_t < L and zb_hit == null:
			normal = _wall_normal(p0 + dn * hit_t, dn)
		if hit_t < L or f.t > 6.0:
			var at := p0 + dn * minf(hit_t, L)
			flying.remove_at(i)
			_land(f, at, normal, zb_hit)
			continue
		f.p = p1
		f.n.position = p1
		f.n.rotation += f.spin * dt
	for i in range(lying.size() - 1, -1, -1):
		lying[i].t += dt
		if lying[i].t > 40.0:
			lying[i].n.queue_free(); lying.remove_at(i)
	_alarm_tick(dt)

func _wall_normal(p: Vector3, d: Vector3) -> Vector3:
	# la face touchée : l'axe sur lequel on vient de passer d'une case libre à une case pleine
	var back := p - d * 0.06
	if Grid.cell_at(back.x, p.z) != Grid.cell_at(p.x, p.z) and absf(d.x) > 0.01: return Vector3(-signf(d.x), 0, 0)
	if absf(d.z) > 0.01: return Vector3(0, 0, -signf(d.z))
	return Vector3(-signf(d.x), 0, 0)

func _land(f: Dictionary, p: Vector3, n: Vector3, zb) -> void:
	var kind: String = f.kind
	last_land = p
	if zb != null and not f.get("loin", false):
		G.weapons.damage_zombie(zb, 30.0 if kind == "brique" else 15.0, false, "jet", p)
	if n.y < 0.5 and not f.get("loin", false): G.vitres.balle(p - f.v.normalized() * 0.4, p, f.v.normalized())
	if kind == "bouteille":
		f.n.queue_free()
		Sfx.play3d("verre", p, 2.0)
		for k in 16:
			var sv := (n * randf_range(0.6, 2.6) + Vector3(randf_range(-2.2, 2.2), randf_range(0.6, 2.4), randf_range(-2.2, 2.2)))
			G.fx.spark(p + n * 0.02, sv, randf_range(0.35, 0.8), 0.018, Color(0.75, 0.95, 0.8, 0.9), Color(0.25, 0.45, 0.3, 0.5), 9.0)
		# une flaque de verre sur le sol
		if n.y > 0.5 and G.level and G.level.has_method("floor_decal"):
			G.level.floor_decal("dirt_1", p.x, p.z, 0.45, randf() * TAU, Color(0.35, 0.5, 0.4))
	else:
		Sfx.play3d("brique", p, 2.0)
		G.fx.impact(p, f.v.normalized(), n, Grid.M_BETON)
		# elle reste par terre
		var fy := Rues.floor_y(p.x, p.z)
		f.n.position = Vector3(p.x, fy + 0.033, p.z) + Vector3(n.x, 0, n.z) * 0.12
		f.n.rotation = Vector3(0, randf() * TAU, 0)
		lying.append({"n": f.n, "t": 0.0})
	if f.get("loin", false): return
	G.noise(p, JET_BRUIT, "leurre")
	# une alarme de voiture touchée par une brique se déclenche aussi
	impact(p)

# ------------------------------------------------------------------ alarmes de voiture
func _ensure_alarms() -> void:
	if not alarms.is_empty() or G.act2 == null: return
	for g in G.act2.alarm_cars:
		if not is_instance_valid(g): continue
		var bb: AABB = L_aabb(g)
		var c := bb.get_center()
		var long_x := bb.size.x >= bb.size.z
		var hl := (bb.size.x if long_x else bb.size.z) * 0.47
		var hw := (bb.size.z if long_x else bb.size.x) * 0.44
		var lights: Array = []
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var o := OmniLight3D.new()
				o.light_color = Color(1.0, 0.55, 0.12)
				o.omni_range = 3.2
				o.light_energy = 0.0
				o.shadow_enabled = false
				var lp := Vector3(sx * hl, bb.position.y + bb.size.y * 0.42, sz * hw) if long_x else Vector3(sz * hw, bb.position.y + bb.size.y * 0.42, sx * hl)
				o.position = Relief.p(c.x, 0, c.z) + lp
				g.add_child(o)
				lights.append(o)
		var snd := AudioStreamPlayer3D.new()
		var s = Sfx.pick("sirene")
		if s is AudioStreamOggVorbis: s.loop = true
		snd.stream = s
		snd.bus = "SFX"
		snd.unit_size = 10.0
		snd.max_distance = 120.0
		snd.volume_db = 2.0
		snd.position = Relief.p(c.x, 0.8, c.z)
		g.add_child(snd)
		alarms.append({"g": g, "x": g.global_position.x, "z": g.global_position.z, "r": maxf(bb.size.x, bb.size.z) * 0.55,
			"t": -1.0, "cd": 0.0, "lights": lights, "snd": snd, "beat": 0.0})

static func L_aabb(g: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in g.find_children("*", "MeshInstance3D", true, false):
		var bb: AABB = (g.global_transform.affine_inverse() * mi.global_transform) * mi.get_aabb()
		if first: out = bb; first = false
		else: out = out.merge(bb)
	return out

## Une balle (ou une brique) arrive en p : une voiture à alarme touchée se met à hurler.
func impact(p: Vector3, r := 0.0) -> void:
	_ensure_alarms()
	for a in alarms:
		if a.t >= 0.0 or a.cd > 0.0: continue
		if p.y - Relief.h(p.x, p.z) < 2.2 and Vector2(p.x - a.x, p.z - a.z).length() < a.r + r:
			trigger(a)

func trigger(a: Dictionary, recu := false) -> void:
	a.t = ALARM_T; a.beat = 0.0
	a.snd.play()
	a.recu = recu                          # à deux : un seul PC appelle les morts
	if recu: return
	if G.reseau: G.reseau.alarme(alarms.find(a))
	if G.director and G.mode == "play": G.director.bump(0.6)

func _alarm_off(a: Dictionary) -> void:
	a.t = -1.0
	if is_instance_valid(a.snd): a.snd.stop()
	for o in a.lights:
		if is_instance_valid(o): o.light_energy = 0.0

func _alarm_tick(dt: float) -> void:
	for a in alarms:
		if a.t < 0.0:
			a.cd = maxf(0.0, a.cd - dt)
			continue
		a.t -= dt
		a.beat -= dt
		if a.beat <= 0.0:
			a.beat = 3.0
			if not a.get("recu", false): G.noise(Relief.p(a.x, 0.5, a.z), ALARM_BRUIT, "leurre")
		var on := fmod(a.t, 0.8) < 0.4
		for o in a.lights: o.light_energy = 2.2 if on else 0.0
		if a.t <= 0.0:
			_alarm_off(a)
			a.cd = ALARM_REARM

func ringing() -> int:
	var n := 0
	for a in alarms:
		if a.t >= 0.0: n += 1
	return n
