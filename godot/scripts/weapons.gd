extends Node3D
## Armes : arme en main (modèles Blender du jeu + bras), tir (balles qui traversent, dispersion, portée), recul,
## flamme et lumière du canon, douilles, rechargement, changement d'arme, couteau, Le Souffleur, Le Fulgurant.
## Même comportement que src/game/weapons.js. La cadence est « programmée » : juste même si les images/s baissent.

const VM_FOV := 58.0
var W: Dictionary
var vm_root: Node3D                 # suit la caméra
var models := {}
var cur_m = null
var knife_m: Dictionary
var kick := 0.0
var kick_r := 0.0
var flash_t := 0.0
var sway := Vector2.ZERO
var last_yaw := INF
var last_pitch := INF
var muzzle_light: OmniLight3D
var flash_mat: StandardMaterial3D
var arms := {}
var P

func _ready() -> void:
	W = G.WEAPONS
	P = G.player
	vm_root = Node3D.new()
	G.camera.add_child(vm_root)
	var ar: Node3D = load("res://assets/game/models/arms.glb").instantiate()
	for mi in ar.find_children("*", "MeshInstance3D", true, false):
		arms[String(mi.name)] = mi
	add_child(ar)
	ar.visible = false
	flash_mat = StandardMaterial3D.new()
	flash_mat.albedo_texture = _flash_tex()
	flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	flash_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	flash_mat.no_depth_test = false
	flash_mat.albedo_color = Color(1.0, 0.82, 0.62) * 3.0
	_vm_flags(flash_mat)
	muzzle_light = OmniLight3D.new()
	muzzle_light.light_color = Color(1.0, 0.69, 0.38)
	muzzle_light.omni_range = 12.0
	muzzle_light.omni_attenuation = 1.6
	muzzle_light.light_energy = 0.0
	muzzle_light.shadow_enabled = false
	muzzle_light.light_volumetric_fog_energy = 2.0
	G.main.add_child(muzzle_light)
	knife_m = gun_instance("knife", true)
	knife_m.g.visible = false
	G.camera.add_child(knife_m.g)

## Étoile de la flamme du canon (dessinée ici).
func _flash_tex() -> ImageTexture:
	var n := 128
	var img := Image.create(n, n, true, Image.FORMAT_RGBA8)
	var rays := []
	for i in 7:
		rays.append([i / 7.0 * TAU + randf_range(-0.2, 0.2), randf_range(0.6, 0.98)])
	for j in n:
		for i in n:
			var dx := (i - n / 2.0) / (n / 2.0)
			var dy := (j - n / 2.0) / (n / 2.0)
			var r := sqrt(dx * dx + dy * dy)
			var a := atan2(dy, dx)
			var v := exp(-r * r * 14.0) * 1.2
			for ry in rays:
				var da := absf(wrapf(a - ry[0], -PI, PI))
				var w = 0.16 * (1.0 - r / ry[1])
				if r < ry[1] and da < w:
					v += (1.0 - da / w) * (1.0 - r / ry[1]) * 0.9
			v = clampf(v, 0.0, 1.0)
			img.set_pixel(i, j, Color(1.0, 0.75 + 0.25 * v, 0.45 + 0.55 * v * v, v))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

## Matériaux de l'arme en main : champ de vision fixe à 58° et jamais dans les murs.
func _vm_flags(m: BaseMaterial3D) -> void:
	m.use_fov_override = true
	m.fov_override = VM_FOV
	m.use_z_clip_scale = true
	m.z_clip_scale = 0.15

func anchors_of(root: Node3D) -> Dictionary:
	var a := {}
	for n in root.find_children("*", "Node3D", true, false):
		var nm := String(n.name)
		var re := RegEx.create_from_string("[._]\\d+$")
		nm = re.sub(nm, "")
		if nm in ["muzzle", "sight", "front", "rh", "lh"] and not a.has(nm):
			a[nm] = G.level._rel(root, n).origin
	return a

## Copie d'un modèle d'arme ; hands = avec les bras du joueur (arme en main).
func gun_instance(id: String, hands: bool) -> Dictionary:
	var sc: Node3D
	if id == "souffleur":
		sc = G.box.make_souffleur()
	else:
		sc = load("res://assets/game/models/gun_%s.glb" % id).instantiate()
	var a := anchors_of(sc)
	var g := Node3D.new()
	g.add_child(sc)
	if hands:
		if a.has("rh"):
			var h: MeshInstance3D = arms.arm_grip.duplicate()
			h.transform = Transform3D(arms.arm_grip.transform.basis, a.rh)
			sc.add_child(h)
		if a.has("lh") and id != "p38" and id != "knife":
			var src: MeshInstance3D = arms.arm_gripL if (W.has(id) and W[id].get("fg", 0)) else arms.arm_support
			var h2: MeshInstance3D = src.duplicate()
			h2.transform = Transform3D(src.transform.basis, a.lh)
			sc.add_child(h2)
	for mi in g.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		if hands:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			m.layers = 2
			for s in m.mesh.get_surface_count():
				var mat = m.get_active_material(s)
				if mat is BaseMaterial3D:
					var mm: BaseMaterial3D = mat.duplicate()
					_vm_flags(mm)
					var nm := String(m.name)
					if nm.begins_with("glow"):
						mm.emission_energy_multiplier = 4.0
					elif nm.begins_with("arm"):
						# peau : la lumière passe un peu sous la surface (doigts moins « plastique »)
						mm.subsurf_scatter_enabled = true
						mm.subsurf_scatter_strength = 0.35
						mm.subsurf_scatter_skin_mode = true
					else:
						# arme : acier brossé (reflets étirés) et bois verni (vernis brillant par-dessus)
						mm.roughness *= 0.85
						mm.clearcoat_enabled = true
						mm.clearcoat = 0.35
						mm.clearcoat_roughness = 0.25
						mm.anisotropy_enabled = true
						mm.anisotropy = 0.3
					m.set_surface_override_material(s, mm)
		else:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var muzzle: Vector3 = a.get("muzzle", Vector3(0, 0.03, -0.5))
	var sight: Vector3 = a.get("sight", Vector3(0, 0.06, 0))
	return {"g": g, "a": a, "muzzle": muzzle, "sx": sight.x, "sy": sight.y, "sz": sight.z, "id": id}

func vm_model(id: String) -> Dictionary:
	if not models.has(id):
		var m := gun_instance(id, true)
		m.g.visible = false
		vm_root.add_child(m.g)
		var q := QuadMesh.new(); q.size = Vector2(0.22, 0.22)
		var fl := MeshInstance3D.new(); fl.mesh = q; fl.material_override = flash_mat
		fl.position = m.muzzle + Vector3(0, 0, -0.02); fl.visible = false; fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.g.add_child(fl)
		var q2 := QuadMesh.new(); q2.size = Vector2(0.11, 0.34)
		var fl2 := MeshInstance3D.new(); fl2.mesh = q2; fl2.material_override = flash_mat
		fl2.position = m.muzzle + Vector3(0, 0, -0.16); fl2.rotation.x = PI / 2; fl2.visible = false
		fl2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.g.add_child(fl2)
		var fl3 := MeshInstance3D.new(); fl3.mesh = q2; fl3.material_override = flash_mat
		fl3.position = fl2.position; fl3.rotation = Vector3(PI / 2, 0, PI / 2); fl3.visible = false
		fl3.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.g.add_child(fl3)
		m.fl = fl; m.fl2 = fl2; m.fl3 = fl3
		models[id] = m
	return models[id]

func warm() -> void:
	for id in W:
		vm_model(id)

# ------------------------------------------------------------------ actions
func start_reload() -> void:
	var g: Dictionary = P.gun()
	var w: Dictionary = W[g.id]
	if P.reload > 0.0 or P.swap > 0.0 or g.mag >= w.mag or g.res <= 0: return
	P.reload = w.rel * P.rel_k; P.rel_dur = P.reload; P.sprint = false
	Sfx.reload(g.id, P.rel_dur)

func swap_to_idx(to: int) -> void:
	if P.guns.size() < 2 or P.swap > 0.0 or P.knife > 0.0: return
	if to < 0: to = (P.cur + 1) % P.guns.size()
	if to == P.cur or to >= P.guns.size(): return
	P.swap = 0.5; P.swap_to = to; P.reload = 0.0
	Sfx.play("swap", -8.0)

## Nouvelle arme : prend la place libre, sinon remplace celle en main.
func take_gun(id: String) -> void:
	var w: Dictionary = W[id]
	for g in P.guns:
		if g.id == id:
			g.mag = w.mag; g.res = w.res
			return
	var g := {"id": id, "mag": w.mag, "res": w.res}
	if P.guns.size() < G.D.MAX_GUNS:
		P.guns.append(g); P.swap = 0.5; P.swap_to = P.guns.size() - 1
	else:
		P.guns[P.cur] = g; P.swap = 0.5; P.swap_to = P.cur
	P.reload = 0.0
	if not id in G.guns_got: G.guns_got.append(id)
	Sfx.play("swap", -6.0)
	G.gun_taken.emit(id)

func knife_start() -> void:
	if P.knife > 0.0 or P.swap > 0.0: return
	P.knife = 0.5; P.knife_hit = false; P.reload = 0.0
	Sfx.play("knife", -4.0)

var _auto_reload := -1.0
func tick(dt: float, I, fwd: Vector3) -> void:
	var g: Dictionary = P.gun()
	var w: Dictionary = W[g.id]
	if P.swap > 0.0:
		P.swap -= dt
		if P.swap_to >= 0 and P.swap < 0.25:
			P.cur = P.swap_to; P.swap_to = -1
	if P.reload > 0.0:
		P.reload -= dt
		if P.reload <= 0.0:
			var n: int = mini(w.mag - g.mag, g.res)
			g.mag += n; g.res -= n
	if P.knife > 0.0:
		P.knife -= dt
		if not P.knife_hit and P.knife < 0.3:
			P.knife_hit = true; knife_strike(fwd)
	if _auto_reload >= 0.0:
		_auto_reload -= dt
		if _auto_reload < 0.0 and G.mode == "play": start_reload()
	var busy: bool = P.swap > 0.0 or P.reload > 0.0 or P.knife > 0.0
	var interval: float = 60.0 / (w.rpm * P.rof_k)
	var now := G.time
	var want: bool = I.fire if w.auto else I.fire_p
	if busy or not want:
		if P.next_shot < now: P.next_shot = now
		return
	if g.mag <= 0:
		if I.fire_p:
			if g.res > 0: start_reload()
			else: Sfx.play("dry", -6.0)
		return
	if P.next_shot < now - interval: P.next_shot = now
	var n2 := 0
	while P.next_shot <= now and g.mag > 0 and n2 < 4:
		fire(w, g); P.next_shot += interval; n2 += 1
		if not w.auto: break
	if g.mag == 0 and g.res > 0: _auto_reload = 0.25

func fire(w: Dictionary, g: Dictionary) -> void:
	g.mag -= 1; P.sprint = false
	if w.get("blast", 0):
		blast(w); return
	var cam: Camera3D = G.camera
	var moving: bool = sqrt(P.vx * P.vx + P.vz * P.vz) > 1.0
	var spread: float = lerpf(w.spr, w.ads, P.ads) * (1.35 if moving else 1.0) * (1.0 if P.on_ground else 2.0) + P.spread_boost
	var o := cam.global_position
	var pt: float = P.pitch + P.recoil
	var cp := cos(pt)
	var base := Vector3(-sin(P.yaw) * cp, sin(pt), -cos(P.yaw) * cp)
	var rgt := Vector3(cos(P.yaw), 0, -sin(P.yaw))
	var up := rgt.cross(base)
	var acc := {}
	var mz = o + base * 0.7 + rgt * (0.16 * (1.0 - P.ads)) + up * (-0.12 + 0.07 * P.ads)   # bout du canon
	var pel: int = w.get("pel", 1)
	for i in pel:
		var a := randf() * TAU
		var r := sqrt(randf()) * spread
		var d := (base + rgt * cos(a) * r + up * sin(a) * r).normalized()
		var res := shoot_ray(o, d, w, acc)
		var e = o + d * res.end
		if w.get("splash", 0):
			G.fx.zap(mz, e); splash(e, w)
		else:
			if randf() < (0.25 if pel > 1 else 0.6): G.fx.tracer(mz, e)
			if not res.zombie and res.end < 150.0: G.fx.impact(e, d, res.normal)
	for zb in acc:
		var e2: Dictionary = acc[zb]
		damage_zombie(zb, e2.dmg, e2.head, "gun", e2.pt)
	# recul : la visée monte et revient toute seule, un peu de dérive sur le côté
	var rk: float = w.rec * (1.0 - P.ads * 0.45)
	P.recoil += rk; P.yaw += randf_range(-1, 1) * rk * 0.3; P.spread_boost = minf(0.04, P.spread_boost + rk * 0.35)
	kick = minf(1.0, kick + (1.0 if w.get("pel", 0) else (0.4 if w.auto else 0.75))); kick_r = randf_range(-1, 1)
	flash_t = 0.05
	muzzle_light.global_position = mz
	muzzle_light.light_energy = 6.0 if w.get("splash", 0) else 9.0
	muzzle_light.light_color = Color("#5cf2ff") if w.get("splash", 0) else Color(1.0, 0.69, 0.38)
	if not w.get("splash", 0):
		G.fx.muzzle_smoke(mz, base, pel > 1)
		# étincelles de poudre qui jaillissent du canon
		for i in (8 if pel > 1 else 5):
			var sv := (base + rgt * randf_range(-0.3, 0.3) + up * randf_range(-0.25, 0.3)).normalized() * randf_range(5.0, 12.0)
			G.fx.spark(mz + base * 0.06, sv, randf_range(0.05, 0.13), 0.022, Color(1.0, 0.86, 0.55, 1), Color(1.0, 0.42, 0.12, 1), 2.0)
	if not w.get("splash", 0) and g.id != "trench" and g.id != "dbl" and g.id != "mosin":
		G.fx.casing(mz - base * 0.45 + rgt * 0.1, rgt * randf_range(1.6, 2.4) + Vector3(0, randf_range(1.4, 2.0), 0) + base * -0.4)
	Sfx.shot(g.id)
	P.rumble(0.6 if (w.get("pel", 0) or w.get("zoom", 0)) else 0.25, 0.4 if w.auto else 0.5, 0.06 if w.auto else 0.11)

# ------------------------------------------------------------------ Le Souffleur : bourrasque en cône
func blast(w: Dictionary) -> void:
	var cam: Camera3D = G.camera
	var o := cam.global_position
	var cp := cos(P.pitch)
	var fx := -sin(P.yaw)
	var fz := -cos(P.yaw)
	var dir := Vector3(fx * cp, sin(P.pitch), fz * cp)
	for zb in G.zombies:
		if zb.dead: continue
		var dx: float = zb.x - o.x
		var dz: float = zb.z - o.z
		var d := sqrt(dx * dx + dz * dz)
		if d > w.blast or d < 1e-3: continue
		if (dx * fx + dz * fz) / d < (0.25 if d < 2.2 else w.cone): continue
		if not Grid.line_of_sight(Vector3(o.x, 1.2, o.z), Vector3(zb.x, 1.2, zb.z)): continue
		var k: float = 1.0 - d / w.blast
		damage_zombie(zb, 1e7, false, "wind", Vector3(zb.x, 1.2, zb.z))
		zb.fling(dx / d * (7 + 13 * k), 3 + 5 * k, dz / d * (7 + 13 * k))
	G.fx.wind_blast(o + dir * 0.9, dir, P.yaw)
	P.recoil += w.rec; P.vx -= fx * 3.0; P.vz -= fz * 3.0; P.shake = maxf(P.shake, 0.22)
	kick = 1.0; kick_r = randf_range(-1, 1)
	Sfx.shot("souffleur")
	P.rumble(1.0, 0.8, 0.32)

func shoot_ray(o: Vector3, d: Vector3, w: Dictionary, acc: Dictionary) -> Dictionary:
	var max_t := Grid.ray_t(o, d, 150.0)
	var hits := []
	for zb in G.zombies:
		if zb.dead: continue
		var h = zb.ray_hit(o, d)
		if h != null and h.t < max_t: hits.append({"z": zb, "t": h.t, "head": h.head})
	hits.sort_custom(func(a, b): return a.t < b.t)
	var end := max_t
	var pen: int = w.pen
	var hit_any := false
	for h in hits:
		if pen <= 0: break
		if not acc.has(h.z): acc[h.z] = {"dmg": 0.0, "head": false, "pt": Vector3.ZERO}
		var e: Dictionary = acc[h.z]
		var dm: float = w.dmg * (w.head if h.head else 1.0) * (0.7 if pen < w.pen else 1.0)
		dm *= clampf(1.0 - (h.t - w.range) / (w.range * 2.5), 0.15 if w.get("pel", 0) else 0.6, 1.0)
		e.dmg += dm; e.head = e.head or h.head; e.pt = o + d * h.t
		pen -= 1; hit_any = true
		if pen <= 0: end = h.t
	# normale du mur / du sol touché (pour les impacts)
	var p := o + d * end
	var nrm := -d
	if absf(p.y) < 0.02: nrm = Vector3.UP
	else:
		var fx = p.x - floor(p.x)
		var fz = p.z - floor(p.z)
		var ex := minf(fx, 1.0 - fx)
		var ez := minf(fz, 1.0 - fz)
		var c := Grid.cell_at(p.x, p.z)
		if c >= 0 and Grid.ceil[c] > 0.0 and p.y > Grid.ceil[c] - 0.03: nrm = Vector3.DOWN
		elif ex < ez: nrm = Vector3(-signf(d.x), 0, 0)
		else: nrm = Vector3(0, 0, -signf(d.z))
	return {"end": end, "zombie": hit_any and end < max_t, "normal": nrm}

## Dégâts sur un zombie (balle, couteau, explosion). Les points et la menace écoutent les signaux.
func damage_zombie(zb, dmg: float, head: bool, how: String, pt: Vector3) -> void:
	if zb.dead: return
	zb.hp -= dmg
	G.fx.blood_burst(pt, 16 if head else 8, 1.0)
	Sfx.play3d("flesh_head" if head else "flesh", pt, -2.0)
	if zb.hp <= 0.0:
		zb.die(head); G.kills += 1
		if head: G.heads += 1
		P.rumble(0.3, 0.3, 0.08)
		G.kill.emit(zb, head, how)
	else:
		zb.hit(pt); G.hit.emit(zb, head, how)

func splash(p: Vector3, w: Dictionary) -> void:
	for zb in G.zombies:
		if zb.dead: continue
		var d := Vector3(zb.x - p.x, (0.9 - p.y) * 0.5, zb.z - p.z).length()
		if d < w.splash: damage_zombie(zb, w.sdmg * (1.0 - d / w.splash * 0.5), false, "gun", Vector3(zb.x, 1.1, zb.z))

func knife_strike(fwd: Vector3) -> void:
	var best = null
	var bd := 2.6
	for zb in G.zombies:
		if not zb.active: continue
		var dx: float = zb.x - P.x
		var dz: float = zb.z - P.z
		var d := sqrt(dx * dx + dz * dz)
		if d < bd and (dx * fwd.x + dz * fwd.z) / d > 0.55: bd = d; best = zb
	if best == null: return
	if bd > 1.4:
		var k := (bd - 1.1) / bd
		P.x += (best.x - P.x) * k; P.z += (best.z - P.z) * k
		var c := Grid.collide(Vector2(P.x, P.z), 0.36); P.x = c.x; P.z = c.y
	P.rumble(0.7, 0.3, 0.12)
	Sfx.play3d("stab", Vector3(best.x, 1.3, best.z), 0.0)
	damage_zombie(best, 150, false, "knife", Vector3(best.x, 1.2, best.z))

# ------------------------------------------------------------------ arme en main (position, balancement, recul, flamme)
func update_viewmodel(dt: float, bob_x: float, bob_y: float) -> Dictionary:
	var g: Dictionary = P.gun()
	var w: Dictionary = W[g.id]
	var m := vm_model(g.id)
	if cur_m != m:
		if cur_m != null: cur_m.g.visible = false
		cur_m = m; m.g.visible = true
	kick = maxf(0.0, kick - dt * 9.0)
	if last_yaw == INF: last_yaw = P.yaw; last_pitch = P.pitch
	var look_x: float = (P.yaw - last_yaw) / maxf(dt, 1e-3)
	var look_y: float = (P.pitch - last_pitch) / maxf(dt, 1e-3)
	last_yaw = P.yaw; last_pitch = P.pitch
	sway.x = G.damp(sway.x, clampf(look_x, -6, 6), 10.0, dt); sway.y = G.damp(sway.y, clampf(look_y, -6, 6), 10.0, dt)
	var pistol: bool = w.get("pistol", 0) == 1
	var zoom: bool = w.get("zoom", 0) == 1
	var hip := Vector3(0.14, -0.15, -0.38) if pistol else Vector3(0.15, -0.165, -0.43)
	var adsp := Vector3(-m.sx, -m.sy - (0.022 if zoom else 0.008), (-0.3 if pistol else (-0.3 if zoom else -0.17)) - m.sz)
	var pos := hip.lerp(adsp, P.ads)
	var am: float = 1.0 - P.ads * 0.85
	var br := sin(G.time * 1.6) * 0.003 * am
	var heavy: bool = w.get("pel", 0) or zoom
	pos.x += bob_x * 0.6 * am + sway.x * 0.006 * am
	pos.y += -bob_y * 0.35 * am + br - sway.y * 0.005 * am
	pos.z += kick * (0.08 if heavy else 0.045) * (1.0 - P.ads * 0.5); pos.y += kick * 0.008
	var rx: float = kick * (0.16 if heavy else 0.06) * (1.0 - P.ads * 0.6) - sway.y * 0.012 * am
	var ry: float = 0.035 * (1.0 - P.ads) + sway.x * 0.02 * am
	var rz: float = kick_r * kick * 0.03 - 0.03 * (1.0 - P.ads) + sway.x * 0.03 * am
	if P.sprinting:
		pos += Vector3(0.02, -0.05, 0); ry += 0.75; rx -= 0.2; rz += 0.25
	if P.reload > 0.0:
		var k: float = 1.0 - P.reload / P.rel_dur
		var s := sin(minf(1.0, k * 1.15) * PI)
		pos.y -= s * 0.1; pos.x -= s * 0.04; rx += s * 0.35; rz += s * 0.75
	if P.swap > 0.0:
		var s2: float = sin((P.swap / 0.5) * PI)
		pos.y -= s2 * 0.3; rx -= s2 * 0.6
	if P.knife > 0.0: pos.y -= 0.25
	if G.mode == "dead": pos.y -= 0.6
	vm_root.position = Vector3(G.damp(vm_root.position.x, pos.x, 25, dt), G.damp(vm_root.position.y, pos.y, 25, dt), G.damp(vm_root.position.z, pos.z, 25, dt))
	vm_root.rotation = Vector3(rx, ry, rz)
	var kg: Node3D = knife_m.g
	kg.visible = P.knife > 0.0
	if P.knife > 0.0:
		var k2: float = 1.0 - P.knife / 0.5
		var s3 := sin(k2 * PI)
		kg.position = Vector3(0.14 - s3 * 0.12, -0.14 + s3 * 0.05, -0.28 - s3 * 0.22)
		kg.rotation = Vector3(-0.3 + s3 * 0.3, 0.4 - s3 * 0.6, -0.5 + s3 * 0.8)
	flash_t -= dt
	var on := flash_t > 0.0
	var blast: bool = w.get("blast", 0) == 1
	var spl: bool = w.get("splash", 0) == 1
	m.fl.visible = on and not blast
	m.fl2.visible = on and not spl and not blast
	m.fl3.visible = m.fl2.visible
	if on:
		m.fl.rotation.z = randf() * TAU
		m.fl.scale = Vector3.ONE * randf_range(0.8, 1.4) * (1.5 if w.get("pel", 0) else 1.0)
		flash_mat.albedo_color = (Color("#7ff6ff") if spl else Color(1.0, 0.82, 0.62)) * 3.0
	muzzle_light.light_energy = maxf(0.0, muzzle_light.light_energy - dt * 180.0)
	return w
