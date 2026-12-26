extends Node3D
## Le joueur : regard, déplacement (marche, sprint, saut), santé, caméra (balancement, secousses) et lampe torche.
## Même comportement que src/game/player.js du jeu web.

const HIP_FOV := 75.0

var x := 0.0
var z := 0.0
var y := 0.0
var eye_y := 0.0                    # hauteur des yeux suivie en douceur (bordures de trottoir)
var vx := 0.0
var vy := 0.0
var vz := 0.0
var yaw := 0.0
var pitch := 0.0
var recoil := 0.0
var recoil_h := 0.0                 # petit écart du recul sur le côté (revient tout seul)
var hp := 100.0
var hp_max := 100.0
var hurt_t := -99.0
var alive := true
var meds := 1                       # trousses de soin portées (MEDS_MAX au plus)
var jets: Array = []                # étape 20 : objets à lancer portés (« bouteille », « brique »), 3 au plus (bruit.gd)
var heal_left := 0.0                # vie encore à rendre par la trousse en cours
## Lampe torche à piles (étape 10) : elle s'use allumée (BATT_S secondes de 100 à 0), faiblit et clignote sous 25 %,
## ne garde qu'une faible lueur à 0. L (ou haut de la croix de la manette) l'allume ou l'éteint ; des piles tombent
## des zombies (loot.gd).
var battery := 100.0
var hold_t := 0.0                    # fouille en cours (étape 21)
var hold_k := 0.0
var hold_id := ""
var hold_freeze := false             # essais : la barre reste figée pour la capture
var torch_on := true
var torch_k := 1.0                  # intensité affichée (piles, clignotement, coupures)
var torch_e0 := 7.5                 # intensité pleine (réglée par la qualité dans main.gd)
var torch_near := 1.0               # R3 : plus faible quand un mur est tout près
var torch_cut := 0.0                # coupure (peur.gd) : la lampe grésille et s'éteint ce temps-là
const BATT_S := 360.0
var spd_k := 1.0
var rel_k := 1.0
var rof_k := 1.0
var perks: Array = []
var guns: Array = []
var ammo := {}                      # H5 : cartouches en vrac dans le sac, par calibre (weapons.gd CAL)
var cur := 0
var ads := 0.0
var ads_was := false
var sprint := false
var sprinting := false
var next_shot := 0.0
var reload := 0.0
var rel_dur := 0.0
var swap := 0.0
var swap_to := -1
var knife := 0.0
var knife_hit := false
var bob := 0.0
var shake := 0.0
var breath := 1.0                   # R3 : souffle (plus fort après une course, retenu en visée)
## Étape 23 : endurance (environ 8 s de sprint), essoufflement, souffle retenu à la lunette, lampe qu'on secoue.
const STAM_RUN := 8.0                # secondes de sprint, endurance pleine
const STAM_BACK := 7.0               # secondes pour la refaire en marchant (plus vite à l'arrêt)
const HOLD_MAX := 4.0                # souffle retenu à la lunette
var stamina := 1.0
var winded := false                  # à bout : plus de sprint tant qu'on n'a pas repris 35 %
var puff := 0.0                      # essoufflement ressenti (0 → 1) : souffle, voile, visée qui tremble
var stam_wait := 0.0                 # petit délai avant que l'endurance revienne
var breath_t := 0.0                  # prochain souffle qu'on entend
var calm_left := 0                   # souffles calmes après une course
var held_b := 0.0                    # souffle retenu (lunette)
var hold_cool := 0.0                 # on a relâché : il faut reprendre son souffle
var shake_boost := 0.0               # lampe secouée : elle repart un moment
var shake_cd := 0.0
var heard := {}                      # souffles entendus par sorte (essai --only=souffle)
var spread_boost := 0.0
var heart_t := 0.0
var on_ground := true
var dead_t := 0.0
var hit_dir := 0.0
var hit_dir_t := 0.0
var step_t := 0.0
var fwd := Vector3.FORWARD
var right := Vector3.RIGHT

var cam: Camera3D
var torch: SpotLight3D
var torch_fill: OmniLight3D
var vm_key: DirectionalLight3D
var vm_rim: DirectionalLight3D

func _ready() -> void:
	cam = G.camera
	# lampe torche : un vrai projecteur avec ombres et rayon dans la poussière
	torch = SpotLight3D.new()
	torch.light_color = Color(1.0, 0.88, 0.72)       # R3 : ampoule plus chaude
	torch.light_energy = 7.5          # réglée chaque image (data/reglages.json, « lampe »)
	torch.spot_range = G.reg("lampe", "portee")
	torch.spot_angle = G.reg("lampe", "angle")                    # plus large que la tache : son bord n'est jamais visible
	torch.spot_angle_attenuation = 0.75
	torch.spot_attenuation = G.reg("lampe", "baisse")
	torch.shadow_enabled = true
	torch.shadow_bias = 0.03
	torch.shadow_normal_bias = 1.0
	torch.light_size = 0.04
	torch.light_volumetric_fog_energy = 0.55
	torch.position = Vector3(0.16, -0.12, 0.05)
	torch.rotation = Vector3(0.02, 0.02, 0)
	torch.light_projector = _torch_cookie()
	torch.light_cull_mask = 0xFFFFF & ~2          # pas sur l'arme en main (calque 2) : elle est collée à la lampe
	cam.add_child(torch)
	# éclairage de l'arme en main seulement (calque 2) : une lumière douce du dessus, comme sur la version web
	vm_key = DirectionalLight3D.new()
	vm_key.light_color = Color(0.87, 0.91, 1.0)
	vm_key.light_energy = 0.85
	vm_key.light_cull_mask = 2
	vm_key.shadow_enabled = false
	vm_key.light_volumetric_fog_energy = 0.0
	vm_key.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	cam.add_child(vm_key)
	vm_key.look_at_from_position(Vector3(-0.6, 1.0, 0.5), Vector3.ZERO)
	vm_rim = DirectionalLight3D.new()
	vm_rim.light_color = Color(1.0, 0.25, 0.19)
	vm_rim.light_energy = 0.0
	vm_rim.light_cull_mask = 2
	vm_rim.light_volumetric_fog_energy = 0.0
	cam.add_child(vm_rim)
	vm_rim.look_at_from_position(Vector3(0.8, 0.2, -1.0), Vector3.ZERO)
	# un peu de lumière douce autour de soi (les mains et l'arme ne sont jamais tout noirs)
	torch_fill = OmniLight3D.new()
	torch_fill.light_color = Color(0.85, 0.9, 1.0)
	torch_fill.light_energy = G.reg("lampe", "halo")
	torch_fill.omni_range = G.reg("lampe", "halo_rayon")
	torch_fill.light_volumetric_fog_energy = 0.0
	torch_fill.light_specular = 0.2
	torch_fill.position = Vector3(0, 0.1, 0)
	cam.add_child(torch_fill)

## Tache de lumière de la lampe : centre fort, anneau, bord doux (comme une vraie lampe à réflecteur).
func _torch_cookie() -> ImageTexture:
	var n := 256
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	for j in n:
		for i in n:
			var dx := (i - n / 2.0) / (n / 2.0)
			var dy := (j - n / 2.0) / (n / 2.0)
			var r := sqrt(dx * dx + dy * dy)
			# R3 : centre chaud, halo qui s'éteint doucement jusqu'au bord (plus de disque blanc à bord net sur les murs)
			# 22 décembre 2026 : le tour est flou, la lumière se perd dans le noir sans qu'on voie où elle s'arrête
			var v := 0.4 * exp(-r * r * 9.0) + 0.6 * exp(-r * r * 3.6)
			var f := 1.0 - smoothstep(0.18, 0.98, r)
			v *= f * f
			v *= 1.0 + (sin(atan2(dy, dx) * 7.0 + r * 20.0) * 0.025)
			# le bord du faisceau tire sur le jaune (réflecteur), le centre est plus blanc
			img.set_pixel(i, j, Color(v, v * lerpf(0.97, 0.88, r), v * lerpf(0.92, 0.72, r)))
	return ImageTexture.create_from_image(img)

const MEDS_MAX := 3
const MED_HEAL := 0.55                # part de la vie max rendue par une trousse (en 1,4 s)

## Survival-horror : la vie ne remonte seule que jusqu'au haut de son quart (75 → 75, 60 → 75) ; en dessous, il faut
## une trousse (H ou croix bas). Les trousses se trouvent sur les zombies (loot.gd) et s'achètent aux pharmacies.
func regen_cap() -> float:
	var seg := hp_max * 0.25
	return minf(hp_max, ceilf(hp / seg - 0.001) * seg)

func use_med() -> bool:
	if meds <= 0 or heal_left > 0.0 or (hp >= hp_max - 0.5 and G.bless.bleed == 0) or not alive:
		return false
	meds -= 1
	heal_left = hp_max * MED_HEAL
	G.bless.on_med()                         # H6 : la trousse arrête les saignements
	Sfx.play("drink", -6.0)
	G.say("TROUSSE DE SOIN", Color("#7ee08a"))
	return true

func reset(diff: String) -> void:
	var st: Dictionary = G.D.START
	x = st.x; z = st.z; y = 0.0; vx = 0.0; vy = 0.0; vz = 0.0; yaw = st.yaw; pitch = 0.0; recoil = 0.0; recoil_h = 0.0
	hp = 100.0; hp_max = 100.0; hurt_t = -99.0; coup_t = -99.0; alive = true
	meds = 1; heal_left = 0.0
	jets = ["bouteille"]                # une bouteille au départ ; les autres se trouvent en fouillant (étape 21)
	battery = 100.0; torch_on = true; torch_k = 1.0; torch_cut = 0.0
	spd_k = 1.0; rel_k = 1.0; rof_k = 1.0; perks = []
	var sw: String = G.D.START_WEAPON
	# H5 : le pistolet de départ, un chargeur de rechange et une poignée de cartouches
	guns = [{"id": sw, "mag": int(G.WEAPONS[sw].mag), "mags": [int(G.WEAPONS[sw].mag)], "wear": 0.12, "jam": false}]
	ammo = {String(G.WEAPONS[sw].get("cal", "9mm")): int(G.reg("munitions", "depart"))}
	cur = 0
	ads = 0.0; sprint = false; sprinting = false; next_shot = 0.0; reload = 0.0; rel_dur = 0.0; swap = 0.0; swap_to = -1
	knife = 0.0; knife_hit = false; bob = 0.0; shake = 0.0; spread_boost = 0.0; heart_t = 0.0; on_ground = true
	stamina = 1.0; winded = false; puff = 0.0; held_b = 0.0; hold_cool = 0.0; shake_boost = 0.0; calm_left = 0
	dead_t = 0.0; hit_dir = 0.0; hit_dir_t = 0.0

## Vol libre (ZMBD menu) : on va là où l'on regarde, à travers tout.
func _voler(dt: float, I) -> void:
	var v: float = 9.0 * G.zn("vitesse") * (2.6 if sprinting or I.sprint_k else 1.0)
	var haut: bool = G.touche(G.key_of("sauter")) or (I._pad >= 0 and Input.is_joy_button_pressed(I._pad, JOY_BUTTON_A) and not G.zmbd.ouvert)
	var d: Vector3 = (fwd * cos(pitch) + Vector3.UP * sin(pitch)) * I.mz + right * I.mx + Vector3.UP * (0.8 if haut else 0.0)
	vx = G.damp(vx, d.x * v, 9.0, dt); vz = G.damp(vz, d.z * v, 9.0, dt)
	x = clampf(x, Grid.OX + 2.0, Grid.OX + Grid.NX - 2.0); z = clampf(z, Grid.OZ + 2.0, Grid.OZ + Grid.NZ - 2.0)
	y = clampf(y + d.y * v * dt, Rues.floor_y(x, z), 90.0)
	on_ground = false

func gun() -> Dictionary:
	return guns[cur]

var course_t := -99.0                   # dernière image de course
var coup_t := -99.0                     # dernier coup reçu
func zombie_attack(zb) -> void:
	if not alive or G.mode != "play": return
	if G.time - coup_t < G.reg("difficulte", "ecart_coups"): return      # à plusieurs, ils ne frappent pas tous à la fois
	coup_t = G.time
	if not G.t_on("god"):
		hp -= G.reg("difficulte", "degats") * zb.dmg_k
	hurt_t = G.time; shake = 0.35
	hit_dir = atan2(zb.x - x, zb.z - z); hit_dir_t = 1.0
	Sfx.play("hurt", -2.0)
	Sfx.play3d("zhit", Relief.p(zb.x, 1.4, zb.z), 0.0)
	rumble(1.0, 0.6, 0.26)
	var p := cam.global_position
	G.fx.blood_burst(p + fwd * 0.6 + Vector3(0, -0.2, 0), 10, 1.2)
	G.player_hurt.emit(zb)
	G.bless.on_hit(zb)                       # H6 : plaie, morsure, jambe
	if hp <= 0.0:
		hp = 0.0; alive = false
		G.player_dead.emit()

## Un infecté lève le bras hors de notre vue : une lueur au bord de l'écran, de son côté, avant le coup.
func menace(zb) -> void:
	if not G.reg("difficulte", "alerte_dos") or not alive or hit_dir_t > 0.4: return
	var a := atan2(zb.x - x, zb.z - z)
	if Vector2(zb.x - x, zb.z - z).normalized().dot(Vector2(fwd.x, fwd.z)) > 0.35: return
	hit_dir = a; hit_dir_t = 0.4

## L'onde de choc du Colosse : dégâts, recul (vitesse vx, vz), secousse.
func slam_hit(dmg: float, zb, pvx: float, pvz: float) -> void:
	if not alive or G.mode != "play": return
	if not G.t_on("god"):
		hp -= dmg
	hurt_t = G.time
	hit_dir = atan2(zb.x - x, zb.z - z); hit_dir_t = 1.0
	vx += pvx; vz += pvz
	Sfx.play("hurt", -1.0)
	G.player_hurt.emit(zb)
	if hp <= 0.0:
		hp = 0.0; alive = false
		G.player_dead.emit()

## Dégâts du décor (nuage toxique, souffle) : pas de zombie qui frappe, juste la vie qui baisse.
func env_hurt(dmg: float, from: Vector3, snd := true) -> void:
	if not alive or G.mode != "play": return
	if not G.t_on("god"):
		hp -= dmg
	hurt_t = G.time
	hit_dir = atan2(from.x - x, from.z - z); hit_dir_t = 0.6
	if snd: Sfx.play("hurt", -5.0)
	if hp <= 0.0:
		hp = 0.0; alive = false
		G.player_dead.emit()

func rumble(weak: float, strong: float, dur: float) -> void:
	if G.inp.dev == "pad":
		Input.start_joy_vibration(0, weak, strong, dur)

## Cible la plus proche du centre de l'écran (petite aide à la visée à la manette seulement).
func aim_target(max_ang: float) -> Variant:
	var o := cam.global_position
	var best = null
	var ba := max_ang
	var cp := cos(pitch)
	var d0 := Vector3(-sin(yaw) * cp, sin(pitch), -cos(yaw) * cp)
	for zb in G.zombies:
		if not zb.active: continue
		var v := Vector3(zb.x - o.x, 1.15 - o.y, zb.z - o.z)
		var d := v.length()
		if d > 35.0: continue
		var a := acos(clampf(v.dot(d0) / d, -1.0, 1.0))
		if a < ba and Grid.line_of_sight(o, Relief.p(zb.x, 1.15, zb.z)):
			ba = a
			best = {"z": zb, "yaw": atan2(-v.x, -v.z), "pitch": asin(v.y / d)}
	return best

## Garde-fou de la progression : à pied, on ne passe d'un secteur du complexe à l'autre que par une porte ouverte. Sinon on
## revient au dernier endroit sûr.
var _sect := 0
var _sur := Vector2.ZERO               # dernier endroit sûr du secteur
var _sect_p := Vector2.INF             # où l'on était à l'image d'avant
var ramenes := 0                       # combien de fois (essais)
func _secteur(avant: Vector2) -> void:
	if avant.distance_squared_to(_sect_p) > 1.0: _sect = 0          # déplacé par le jeu (échelle, cinématique, sauvegarde)
	var s := Grid.secteur[Grid.cell_at(x, z)] if Grid.cell_at(x, z) >= 0 and not Grid.secteur.is_empty() else 0
	if s and _sect and s != _sect and not Grid.secteurs_joints(_sect, s):
		x = _sur.x; z = _sur.y; vx = 0.0; vz = 0.0; ramenes += 1
	elif s: _sect = s; _sur = Vector2(x, z)
	_sect_p = Vector2(x, z)

func tick(dt: float, I, interact: Callable) -> Variant:
	var W: Dictionary = G.WEAPONS[gun().id]
	var S: Dictionary = G.settings
	var fov := HIP_FOV - ads * (55.0 if W.get("zoom", 0) else 16.0)
	var ads_k := tan(deg_to_rad(fov) / 2.0) / tan(deg_to_rad(HIP_FOV) / 2.0)
	var assist := 0.55 if (I.dev == "pad" and aim_target(0.075) != null) else 1.0
	var inv := -1.0 if S.invert else 1.0
	yaw -= I.pad_lx * 3.2 * S.sens_pad * ads_k * assist * dt
	pitch -= I.pad_ly * 2.4 * S.sens_pad * ads_k * assist * dt * inv
	yaw -= I.mouse_x * 0.0022 * S.sens_mouse * ads_k
	pitch -= I.mouse_y * 0.0022 * S.sens_mouse * ads_k * inv
	pitch = clampf(pitch, -1.5, 1.5)
	fwd = Vector3(-sin(yaw), 0, -cos(yaw)); right = Vector3(cos(yaw), 0, -sin(yaw))
	# sprint (clic du stick = bascule, Maj = maintenu)
	# viser coupe la course tout de suite : pas besoin de s'arrêter, l'élan retombe tout seul pendant que l'arme se lève
	var vise: bool = I.ads and not W.get("noads", 0) and not G.melee.en_main
	if vise: sprint = false
	elif I.sprint_p and I.mz > 0.3: sprint = not sprint
	var sprint_on: bool = (sprint or I.sprint_k) and I.mz > 0.3 and not vise and not I.fire and not winded and G.bless.can_sprint()
	if I.mz <= 0.3: sprint = false
	sprinting = sprint_on
	_stamina_tick(dt, sprint_on, I)
	# déplacement
	var spd: float = (6.4 if sprint_on else 4.2 * (1.0 - ads * 0.42)) * spd_k * G.bless.speed_k() * G.zn("vitesse")
	var tx: float = (right.x * I.mx + fwd.x * I.mz) * spd
	var tz: float = (right.z * I.mx + fwd.z * I.mz) * spd
	var acc := 14.0 if on_ground else 3.0
	vx = G.damp(vx, tx, acc, dt); vz = G.damp(vz, tz, acc, dt)
	if G.za("vol"): _voler(dt, I)
	var avant := Vector2(x, z)
	x += vx * dt; z += vz * dt
	for zb in G.zombies:
		if G.za("vol"): break
		if not zb.active: continue
		var dx: float = x - zb.x
		var dz: float = z - zb.z
		var d := sqrt(dx * dx + dz * dz)
		if d < 0.62 and d > 1e-4:
			x = zb.x + dx / d * 0.62; z = zb.z + dz / d * 0.62
	var c := Grid.glisse(avant, Vector2(x, z), 0.36) if not G.za("vol") else Vector2(x, z)
	x = c.x; z = c.y
	if not G.za("vol"): _secteur(avant)
	# saut
	if I.jump_p and on_ground:
		vy = 5.4 * G.zn("saut"); on_ground = false
		Sfx.play("jump", -14.0)
	vy -= 17.0 * G.zn("gravite") * dt
	if G.za("vol"): vy = 0.0
	y += vy * dt
	# le sol de la ville : trottoirs 12 cm au-dessus de la chaussée (Rues.floor_y) ; on monte sur la bordure d'un pas
	var fy := Rues.floor_y(x, z)
	if on_ground and y > fy and y - fy < 0.2:
		y = fy
	if y <= fy:
		if not on_ground:
			if vy < -4.0: shake = maxf(shake, 0.08)
			G.bless.on_fall(vy)
			Sfx.play("land", -8.0)
		y = fy; vy = 0.0; on_ground = true
	var hs := sqrt(vx * vx + vz * vz)
	var was := bob
	bob += dt * hs * (1.55 if sprint_on else 1.9)
	# un pas à chaque demi-balancement
	if on_ground and hs > 0.8 and floor(was / PI) != floor(bob / PI):
		Sfx.play("step", -16.0 + (4.0 if sprint_on else 0.0) - ads * 4.0)
		# étape 20 : on s'entend marcher (sprint ≈ 8 m, marche ≈ 3 m, presque rien en visée)
		G.noise(Vector3(x, y, z), 8.0 if sprint_on else lerpf(3.0, 1.0, ads), "pas")
	# H6 : la vie ne remonte plus seule (trousse) ; plaies, jambe, infection : blessures.gd
	if heal_left > 0.0:
		var h := minf(heal_left, hp_max * MED_HEAL / 1.4 * dt)
		hp = minf(hp_max, hp + h); heal_left -= h
		if hp >= hp_max: heal_left = 0.0
	# le second souffle : seule, la vie ne remonte que jusqu'à une petite part (pas en saignant)
	elif hp < hp_max * G.reg("difficulte", "souffle") and G.time - hurt_t > G.reg("difficulte", "souffle_apres") and G.bless.bleed == 0:
		hp = minf(hp_max * G.reg("difficulte", "souffle"), hp + G.reg("difficulte", "souffle_vitesse") * dt)
	if I.throw_p and G.mode == "play": G.bruit.throw()
	if I.heal_p: G.bless.urgent()
	_torch_tick(dt, I)
	if hp < 50.0:
		heart_t -= dt
		if heart_t <= 0.0:
			heart_t = 0.9
			Sfx.play("heart", -6.0)
	hit_dir_t = maxf(0.0, hit_dir_t - dt)
	# viser (petit coup de pouce vers la cible à la manette)
	var can_ads: bool = I.ads and not W.get("noads", 0) and not sprint_on and reload <= 0.0 and swap <= 0.0 and knife <= 0.0 and not G.melee.en_main
	if sprint_on: course_t = G.time
	ads = G.damp(ads, 1.0 if can_ads else 0.0, G.reg("visee", "depuis_course") if can_ads and G.time - course_t < 0.5 else G.reg("visee", "vitesse"), dt)
	if I.ads and not ads_was:
		Sfx.play("ads", -18.0)
		if I.dev == "pad":
			var t = aim_target(0.12)
			if t != null:
				yaw += G.ang_diff(yaw, t.yaw) * 0.55; pitch += (t.pitch - pitch) * 0.55
	ads_was = I.ads
	# interactions, rechargement, armes
	var it = interact.call()
	var pad_r := false
	if it != null and it.has("hold"):
		hold_tick(it, I.use_h and G.mode == "play", dt)
	else:
		hold_tick(null, false, dt)
		if I.use_p or I.x_p:
			if it != null: it.use.call()
			elif I.x_p: pad_r = true
	# H5 : appui court = recharger, tenu = garnir les chargeurs (manette : X quand il n'y a rien à faire)
	G.weapons.reload_input(I.reload_p or pad_r, I.reload_h or (I.dev == "pad" and I.use_h and it == null), dt)
	if I.swap_p: G.weapons.swap_to_idx(I.swap_to)
	elif I.melee_p: G.melee.changer(2)
	if I.knife_p: G.weapons.knife_start()
	G.weapons.tick(dt, I, fwd)
	# le recul revient tout seul
	recoil = G.damp(recoil, 0.0, 7.0, dt)
	recoil_h = G.damp(recoil_h, 0.0, 9.0, dt)
	spread_boost = maxf(0.0, spread_boost - dt * 0.12)
	return it

## Étape 21 : fouiller, c'est maintenir utiliser (E, F ou X) le temps qu'il faut ; on lâche ou on s'éloigne : ça repart
## de zéro. hold_k (0 à 1) remplit la barre du HUD.
func hold_tick(it, held: bool, dt: float) -> void:
	if hold_freeze: return
	if it == null or not held:
		hold_t = 0.0; hold_k = 0.0
		if it == null: hold_id = ""
		return
	if String(it.id) != hold_id:
		hold_id = String(it.id); hold_t = 0.0
	if hold_t == 0.0 and it.has("start"): it.start.call()
	hold_t += dt
	hold_k = clampf(hold_t / float(it.hold), 0.0, 1.0)
	if hold_t >= float(it.hold):
		hold_t = 0.0; hold_k = 0.0; hold_id = ""
		it.use.call()

## La lampe : piles qui s'usent, bascule, faiblesse et clignotement.
func _torch_tick(dt: float, I) -> void:
	if I.torch_p:
		torch_on = not torch_on
		Sfx.play("tick", -10.0, 1.4 if torch_on else 1.0)
	# étape 23 : secouer la lampe (T, gauche de la croix) : les piles se recalent, elle repart un moment
	shake_cd = maxf(0.0, shake_cd - dt)
	shake_boost = maxf(0.0, shake_boost - dt)
	if I.shake_p and torch_on and shake_cd <= 0.0:
		shake_lamp()
	if torch_on and not G.t_on("god"):
		battery = maxf(0.0, battery - 100.0 / BATT_S * dt)
	var want := 0.0
	if torch_on:
		if battery > 25.0: want = 1.0
		elif battery > 0.0:
			# piles faibles : plus faible, et elle clignote de temps en temps (plus souvent quand c'est presque fini)
			want = lerpf(0.35, 1.0, battery / 25.0)
			var f := sin(G.time * 23.0) + sin(G.time * 3.7 + 1.3) + sin(G.time * 0.9)
			if shake_boost > 0.0:
				want = maxf(want, lerpf(0.5, 0.85, minf(1.0, shake_boost / 3.0)))   # secouée : plus de clignotement
			elif f > 2.35 - (1.0 - battery / 25.0) * 0.9: want *= 0.08
		else:
			# vide : secouée, elle donne encore une faible lumière quelques secondes
			want = 0.12 if shake_boost <= 0.0 else lerpf(0.12, 0.4, minf(1.0, shake_boost / 2.0))
	if torch_cut > 0.0:
		torch_cut -= dt
		want *= 0.0 if (torch_cut > 0.25 and sin(G.time * 41.0) + sin(G.time * 17.0) < 1.2) else 1.0
	torch_k = G.damp(torch_k, want, 30.0, dt)
	# R3 : contre un mur proche, la tache ne « brûle » plus (l'œil s'habitue : moins fort à moins de 3 m)
	var fwd := -cam.global_transform.basis.z
	var wd := Grid.ray_t(cam.global_position, fwd, 6.0)
	# un mort tout près au milieu du faisceau : pareil, il ne devient pas tout blanc
	for zb in G.zombies:
		var vz2 := Vector3(zb.x - x, 0.0, zb.z - z)
		var dz2 := vz2.length()
		if dz2 < 4.5 and dz2 > 0.1 and vz2.dot(fwd) / dz2 > (0.86 if dz2 > 2.5 else 0.6): wd = minf(wd, maxf(1.3, dz2 * 0.9))
	for h in Humain.tous:                       # un visage qu'on éclaire de près : pareil
		if not h.is_visible_in_tree(): continue
		var vh: Vector3 = h.global_position - Relief.p(x, 0.0, z)
		vh.y = 0.0
		var dh := vh.length()
		if dh < 4.5 and dh > 0.1 and vh.dot(fwd) / dh > (0.8 if dh > 2.5 else 0.55): wd = minf(wd, maxf(0.9, dh * 0.7))
	torch_near = G.damp(torch_near, clampf(pow(wd / 5.2, 1.6), 0.06, 1.0), 8.0, dt)
	torch.light_energy = torch_e0 * torch_k * torch_near * G.reg("lampe", "force")
	torch.visible = torch_k > 0.01
	torch_fill.visible = torch_on

## Étape 23 : la lampe secouée (secousse de l'arme et de la lumière, piles qui cognent).
func shake_lamp() -> void:
	shake_cd = 1.0
	shake = maxf(shake, 0.25)
	torch_cut = 0.0
	if battery > 25.0: shake_boost = 1.0          # rien à ranimer : juste le geste
	elif battery > 0.0: shake_boost = 6.0
	else: shake_boost = 3.0
	Sfx.play("secouer", -8.0)

## Étape 23 : endurance, essoufflement, souffles qu'on entend (plus fort dans une pièce fermée).
func _stamina_tick(dt: float, run: bool, I) -> void:
	var god: bool = G.t_on("god") and not G.demo
	if run and not god:
		stamina = maxf(0.0, stamina - dt / STAM_RUN * G.bless.stamina_k())
		stam_wait = 0.6
		if stamina <= 0.0 and not winded:
			winded = true; sprint = false
			breath_t = 0.0
	else:
		stam_wait = maxf(0.0, stam_wait - dt)
		if stam_wait <= 0.0:
			var moving: bool = Vector2(vx, vz).length() > 1.0
			stamina = minf(1.0, stamina + dt / (STAM_BACK if moving else STAM_BACK * 0.6))
	if winded and stamina >= 0.35: winded = false
	# l'essoufflement suit l'endurance, avec du retard (on souffle encore un peu après s'être arrêté)
	var want := clampf((0.85 - stamina) / 0.85, 0.0, 1.0)
	if winded: want = 1.0
	puff = G.damp(puff, want, 1.6 if want > puff else 0.35, dt)
	# souffle retenu à la lunette (Maj, ou clic du stick gauche en visée)
	hold_cool = maxf(0.0, hold_cool - dt)
	var W: Dictionary = G.WEAPONS.get(gun().id, {}) if not guns.is_empty() else {}
	var want_hold: bool = ads > 0.6 and W.get("zoom", 0) and (I.sprint_k or I.hold_pad) and hold_cool <= 0.0
	if want_hold:
		held_b += dt
		if held_b >= HOLD_MAX: _release_breath()
	elif held_b > 0.0:
		_release_breath()
	# les souffles qu'on entend
	breath_t -= dt
	if held_b > 0.0: return
	if puff > 0.3:
		calm_left = 3
		if breath_t <= 0.0:
			breath_t = lerpf(1.5, 0.78, puff) * randf_range(0.92, 1.08)
			heard["fort"] = int(heard.get("fort", 0)) + 1
			Sfx.play("souffle_fort", lerpf(-24.0, -11.0, puff) + (3.5 if enclosed() else 0.0), randf_range(0.96, 1.04))
	elif calm_left > 0 and breath_t <= 0.0:
		calm_left -= 1
		breath_t = randf_range(2.6, 3.2)
		heard["calme"] = int(heard.get("calme", 0)) + 1
		Sfx.play("souffle_calme", -22.0 + (3.5 if enclosed() else 0.0) - (3 - calm_left) * 2.0)

func _release_breath() -> void:
	var held := held_b
	held_b = 0.0
	if held > 0.4:
		hold_cool = 2.5
		puff = maxf(puff, minf(0.75, held / HOLD_MAX))     # on souffle après l'avoir retenu
		breath_t = 1.4
		heard["relache"] = int(heard.get("relache", 0)) + 1
		Sfx.play("souffle_relache", -13.0 + (3.0 if enclosed() else 0.0))

## Dans une pièce fermée (complexe, égouts, bâtiments, maison) : le souffle résonne plus.
func enclosed() -> bool:
	var zn := Grid.zone_at(x, z)
	if zn != "ville" and zn != "": return true
	if G.batiments and G.batiments.has_method("inside") and G.batiments.inside(): return true
	if G.campagne and G.campagne.has_method("inside") and G.campagne.inside(): return true
	return false

## Tremblement de la visée (radians) : course récente, souffle retenu ou relâché.
func aim_sway() -> Vector2:
	var k := puff * 0.9
	if held_b > 0.0: k *= 0.08
	elif hold_cool > 0.0: k = maxf(k, 0.5 * hold_cool / 2.5)
	var t := G.time
	return Vector2(sin(t * 2.3) + 0.5 * sin(t * 5.1 + 1.7), sin(t * 1.7 + 0.6) + 0.5 * sin(t * 4.3)) * 0.009 * k * ads

func add_battery(pct: float) -> bool:
	if battery >= 99.5: return false
	battery = minf(100.0, battery + pct)
	return true

var _course_k := 0.0
func update_camera(dt: float) -> void:
	var bob_y := absf(sin(bob)) * 0.045 * (1.0 if on_ground else 0.0)
	var bob_x := cos(bob) * 0.025
	shake = maxf(0.0, shake - dt)
	# la marche d'un trottoir : l'œil suit en douceur (le saut, lui, reste direct)
	eye_y = G.damp(eye_y, y, 16.0, dt) if absf(y - eye_y) < 0.25 else y
	# demande du propriétaire (18 décembre 2026) : plus aucun tremblement de la caméra (ni secousse, ni balancement
	# de la marche, ni respiration, ni visée qui tremble après une course) : l'image et les textures restent nettes.
	# Seuls le recul des armes et la chute à la mort font encore bouger la vue. L'arme, elle, suit toujours le pas.
	cam.position = Vector3(x, 1.62 + eye_y, z)
	var roll := (vx * right.x + vz * right.z) * -0.004
	var sw := Vector2.ZERO
	var br_p := 0.0
	var br_y := 0.0
	if G.reseau and G.reseau.terre:
		# à deux, à terre : assis contre le sol, on regarde autour de soi
		var kt := G.smooth(dead_t / 0.9)
		cam.position.y = lerpf(y + 1.62, y + 0.55, kt)
		cam.rotation = Vector3(pitch, yaw, kt * 0.16)
	elif G.mode == "dead":
		var k := G.smooth(dead_t / 1.5)
		cam.position.y = lerpf(y + 1.62, y + 0.35, k)
		cam.rotation = Vector3(pitch + k * 0.6, yaw, k * 0.9)
	else:
		cam.rotation = Vector3(pitch + recoil + br_p + sw.y, yaw + recoil_h + br_y + sw.x, roll)
	if G.zmbd: G.zmbd.reculer(cam)
	var W: Dictionary = G.weapons.update_viewmodel(dt, bob_x, bob_y)
	var fov := HIP_FOV - ads * (55.0 if W.get("zoom", 0) else 16.0)
	_course_k = G.damp(_course_k, 1.0 if sprinting and G.mode == "play" else 0.0, 5.0, dt)      # courir ouvre un peu la vue
	cam.fov = fov * G.settings.fov / HIP_FOV * (1.0 + 0.05 * _course_k)
	# R3 : flou de profondeur en visée (HAUTE et ULTRA) : l'arrière de l'arme et les mains se brouillent un peu,
	# l'œil est sur les mires et la cible
	var ca := cam.attributes as CameraAttributesPractical
	if ca:
		ca.dof_blur_near_enabled = false          # l'arme et la vue restent nettes en visant (demande du propriétaire)
		ca.dof_blur_amount = 0.045 * ads
	# alarme : lueur rouge sur l'arme
	vm_rim.light_energy = 0.55 * minf(1.0, G.director.alarm_t / 2.0)
	# la lampe suit le regard avec un petit retard (plus vivant)
	torch.rotation.x = G.damp(torch.rotation.x, 0.02 - recoil * 0.5, 10.0, dt)
