class_name AeroSuiveur
extends Node3D
## Quelqu'un qui suit Julien à pied : Rex (le chien de la sûreté) ou la petite Lina. Mêmes chemins que les morts, jamais semé
## (il réapparaît derrière, hors de vue), monte dans la voiturette. Rex aboie quand un mort approche et mord celui qui est trop près.
var genre := "rex"
var suit := false
var h: Humain
var ap: AnimationPlayer
var x := 0.0
var z := 0.0
var yaw := 0.0
var v := Vector2.ZERO
var niv: AeroNiveau
var _perdu := 0.0
var _mord := 0.0
var _aboie := 0.0
var _g := ""

func _init(g: String) -> void:
	genre = g
	if g == "lina": h = Humain.creer("lina"); add_child(h)
	else:
		var d: Node3D = load("res://assets/betes/chien.glb").instantiate(); add_child(d)
		ap = d.find_children("*", "AnimationPlayer", true, false)[0]
		for a in ["repos", "marche", "trot", "course", "dort", "content"]: if ap.has_animation(a): ap.get_animation(a).loop_mode = Animation.LOOP_LINEAR

func geste(n: String, fondu := 0.25, k := 1.0) -> void:
	if h:
		h.jouer("repos" if n in ["dort", "content", "aboie"] else n, fondu, k); return
	if ap.has_animation(n) and (n != _g or not ap.is_playing()): ap.play(n, fondu)
	ap.speed_scale = k; _g = n

func poser(p: Vector2, n: AeroNiveau, cap: float) -> void:
	x = p.x; z = p.y; niv = n; yaw = cap; v = Vector2.ZERO; _perdu = 0.0
	position = Vector3(x, n.sol(x, z), z); rotation.y = yaw; reset_physics_interpolation()

func tick(dt: float, rang: int) -> void:
	var P = G.player; var m = G.main
	var ici: bool = niv == AeroNiveau.actuel
	var to := Vector2(P.x - x, P.z - z); var d := to.length()
	visible = ici and d < 70.0
	process_mode = Node.PROCESS_MODE_INHERIT if visible and d < 35.0 else Node.PROCESS_MODE_DISABLED
	if not suit: return
	var c: AeroVoiturette = m.voit if m.voit else m.passager
	if c:                                                      # à l'arrière de la voiturette, dos à la route
		if c is AeroCamion: visible = false; x = c.x; z = c.z; niv = AeroNiveau.actuel; return
		var t := c.siege(2); t = t * Transform3D(Basis(), Vector3(0.3 if genre == "rex" else -0.22, 0.42 if genre == "rex" else 0.0, 0.0))
		visible = true; process_mode = Node.PROCESS_MODE_INHERIT; global_transform = t; x = t.origin.x; z = t.origin.z; niv = AeroNiveau.actuel; v = Vector2.ZERO
		geste("assis" if h else "repos"); return
	rotation.x = 0.0; rotation.z = 0.0
	if not ici or d > 26.0 or Grid.walk_dist(x, z) < 0.0: _perdu += dt if ici else 9.0
	else: _perdu = 0.0
	if _perdu > 1.0:
		var q: Vector2 = G.equipe.libre(Vector2(P.x + sin(P.yaw) * (3.0 + rang), P.z + cos(P.yaw) * (3.0 + rang)), 0.0, 5.0)
		poser(q, AeroNiveau.actuel, atan2(P.x - q.x, P.z - q.y)); return
	# Rex voit le mort le plus proche avant nous
	var proie = null; var bd := 7.0
	if genre == "rex":
		_mord -= dt; _aboie -= dt
		for zb in G.zombies:
			if zb.dead or not zb.active or zb.dormant: continue
			var e := Vector2(zb.x - P.x, zb.z - P.z).length()
			if e < 24.0 and _aboie <= 0.0 and zb.state in ["chase", "attack"] and absf(zb.gy() - P.y) < 2.5:
				_aboie = randf_range(5.0, 9.0); Sfx.play3d("chien", position + Vector3(0, 0.6, 0), -2.0, randf_range(0.92, 1.05)); if v.length() < 0.5: geste("aboie", 0.1)
			if e < bd and zb.state in ["chase", "attack"] and absf(zb.gy() - P.y) < 1.5: bd = e; proie = zb
	var but := Vector2.ZERO; var vit := 0.0
	if proie:
		var w := Vector2(proie.x - x, proie.z - z); var l := w.length()
		if l > 1.15 and Grid.walk_clear(x, z, proie.x - w.x / l * 0.6, proie.z - w.y / l * 0.6): but = w / l; vit = 6.0
		elif l <= 1.35 and _mord <= 0.0:
			_mord = 1.7; geste("aboie", 0.08); G.equipe.toucher(proie, 42.0, false)
			if not proie.dead and not proie.loin and not proie.boss: proie.stag_dir = w.normalized(); proie.stag_dur = 0.9; proie.stag_t = 0.9
	else:
		var ec := 2.2 + rang * 0.8
		if d > ec + (0.0 if v.length() > 0.3 else 1.0):
			if d < 7.0 and Grid.walk_clear(x, z, P.x - to.x / d * 0.6, P.z - to.y / d * 0.6): but = to / d
			else:
				var s = Grid.next_step(x, z); but = Vector2(s.x - x, s.y - z).normalized() if s != null else to / maxf(d, 0.01)
			vit = 1.4 if d < 4.5 and not P.sprinting else (3.2 if d < 8.0 else 6.0)
	var ecart := Vector2.ZERO
	if d < 0.9 and d > 0.01: ecart = -to / d * 1.8
	v = v.lerp(but * vit + ecart, 1.0 - exp(-7.0 * dt))
	var n := Grid.glisse(Vector2(x, z), Vector2(x, z) + v * dt, 0.26); x = n.x; z = n.y
	position = Vector3(x, lerpf(position.y, AeroNiveau.actuel.sol(x, z), 1.0 - exp(-12.0 * dt)), z)
	var sp := v.length(); var veut := yaw
	if proie: veut = atan2(proie.x - x, proie.z - z)
	elif sp > 0.35: veut = atan2(v.x, v.y)
	elif d < 5.0 and absf(wrapf(atan2(to.x, to.y) - yaw, -PI, PI)) > 1.2: veut = atan2(to.x, to.y)
	yaw += wrapf(veut - yaw, -PI, PI) * minf(1.0, dt * 8.0); rotation = Vector3(0, yaw, 0)
	if h:
		if sp > 0.25: h.marcher(sp)
		else: h.jouer("repos", 0.4)
		h.regarde = Vector3(P.x, P.y + 1.6, P.z) if d < 5.0 else null
	elif sp > 4.2: geste("course", 0.2, sp / 6.0)
	elif sp > 1.9: geste("trot", 0.2, sp / 3.0)
	elif sp > 0.25: geste("marche", 0.2, clampf(sp / 1.2, 0.6, 1.5))
	elif _g != "aboie" or not ap.is_playing(): geste("content" if d < 2.4 and int(G.time * 0.1) % 4 == 0 else "repos", 0.4)
