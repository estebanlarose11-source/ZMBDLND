class_name AeroCamion
extends AeroVoiturette
## Le camion des pompiers de l'aéroport : lourd, lent à lancer, il écrase les morts et pousse les épaves (epave.gd). On le conduit vu de
## derrière. Tir : la sirène et les gyrophares (les morts l'entendent de loin).
var gyros: Array = []
var sirene := false
var hurle: AudioStreamPlayer3D
var _st := 0.0
var pousse := 0.0                      # secondes depuis la dernière épave poussée

func _carrosserie(c: Node3D) -> void:
	vmax = 14.5; arriere = 4.5; empat = 4.6; rayon = 1.32; cercles = [2.9, 0.97, -0.97, -2.9]; essieu = 2.3; voie = 1.0; largeur = 2.25; nom = "le camion"; libre = true
	var t := M.modele("ville/pompiers"); t.rotation.y = PI / 2.0; c.add_child(t)
	for s in [-0.95, 0.95]:
		var l := SpotLight3D.new(); l.position = Vector3(-4.2, 0.95, s); l.rotation = Vector3(-0.07, PI / 2.0, 0); l.spot_range = 60.0; l.spot_angle = 32.0; l.light_energy = 12.0; l.light_color = Color(1.0, 0.96, 0.86); l.visible = false; l.shadow_enabled = false
		c.add_child(l); phares.append(l); l.set_meta("m", StandardMaterial3D.new())
	for s in [-0.7, 0.7]:
		var g := OmniLight3D.new(); g.position = Vector3(-3.3, 3.25, s); g.omni_range = 22.0; g.light_color = Color(0.15, 0.4, 1.0); g.light_energy = 0.0; c.add_child(g); gyros.append(g)
	moteur = AudioStreamPlayer3D.new(); moteur.bus = "SFX"; moteur.unit_size = 9.0; moteur.max_distance = 140.0; add_child(moteur)
	var s2 = load("res://assets/sfx/bimoteur.ogg"); s2 = s2.duplicate(); s2.loop = true; moteur.stream = s2
	hurle = AudioStreamPlayer3D.new(); hurle.bus = "SFX"; hurle.unit_size = 16.0; hurle.max_distance = 400.0; add_child(hurle)
	var s3 = load("res://assets/sfx/sirene.ogg").duplicate(); s3.loop = true; hurle.stream = s3

func bruit_moteur() -> void:
	moteur.pitch_scale = 0.42 + absf(v) / vmax * 0.34; moteur.volume_db = lerpf(-13.0, -4.0, clampf(absf(v) / 6.0, 0.0, 1.0))
func descendre() -> void:
	super(); if sirene: alarme()
func remettre() -> void:
	super(); if sirene: alarme()

## Au volant, haut dans la cabine.
func siege(i: int) -> Transform3D:
	return (global_transform * Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(-2.9 if i < 2 else -1.9, 0.75, 0.55 if i != 1 else -0.55))).orthonormalized()

## Vu de derrière, un peu de haut ; un mur derrière lui rapproche la caméra.
func camera(cam: Camera3D) -> void:
	var P = G.player; var b := Basis(Vector3.UP, P.yaw) * Basis(Vector3.RIGHT, clampf(P.pitch - 0.14, -0.9, 0.12))
	var o := position + Vector3(0, 3.3, 0); var d := b * Vector3(0, 0, 1)
	var l: float = clampf(Grid.ray_t(o, d, 11.0) - 0.4, 3.0, 10.6)
	cam.global_transform = Transform3D(b, o + d * l)

func alarme() -> void:
	sirene = not sirene; _st = 0.0
	if sirene: hurle.play()
	else:
		hurle.stop()
		for g in gyros: g.light_energy = 0.0

func rouler(dt: float, gaz: float, dir: float) -> void:
	pousse += dt
	if pousse < 0.25: v = clampf(v, -2.6, 4.4)
	super(dt, gaz, dir)
	for e in G.main.final.epaves: if e.pousser(self, dt): pousse = 0.0

func _process(dt: float) -> void:
	if not sirene or G.mode != "play": return
	_st += dt
	for i in 2: gyros[i].light_energy = 9.0 * maxf(0.0, sin(_st * 9.0 + i * PI))
	if int(_st / 3.0) != int((_st - dt) / 3.0): G.noise(position, 60.0, "leurre")

## Il ne bute pas sur un mort : il lui passe dessus. Ceux qui l'entourent restent contre la tôle.
func _percuter(f: Vector2) -> void:
	for zb in G.zombies:
		if zb.dead or not zb.active: continue
		var w := Vector2(zb.x - x, zb.z - z); var av := w.dot(f); var co := absf(w.cross(f))
		if absf(av) > 4.8 or co > 1.5 or absf(zb.gy() - position.y) > 1.5: continue
		var pt := Vector3(zb.x, position.y + 0.9, zb.z)
		Sfx.play3d("zhit", pt, 3.0, 0.7)
		G.weapons.damage_zombie(zb, 400.0 * absf(v), false, "voiturette", pt)
		if not zb.dead: zb.stag_dir = f * signf(v); zb.stag_dur = 1.4; zb.stag_t = 1.4
		v *= 0.985

func ecarter() -> void:
	for zb in G.zombies:
		if zb.dead or zb.loin or absf(zb.x - x) > 6.0 or absf(zb.z - z) > 6.0: continue
		var q := repousser(Vector2(zb.x, zb.z), 0.75); zb.x = q.x; zb.z = q.y
