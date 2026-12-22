extends Node
## Directeur de la menace : PAS de manches. Un niveau de menace monte en continu avec le temps et les éliminations,
## et décide combien de zombies peuvent être là en même temps, leur rythme d'arrivée, leur vie, leur vitesse.
## Même comportement que src/game/director.js.

var level := 0.0
var base := 0.0
var spike_v := 0.0
var max_active := 0
var respawn_delay := 0.0
var cooldown := 0.0
var alarm_t := 0.0
var first_done := false
var calm_t := 0.0                   # moment calme après une quête : plus d'arrivées pendant ce temps
## Plafond de la menace pendant chaque quête (1 à 5), pour que le rythme suive l'histoire ; +1,5 en COMPLIQUÉ.
const CAP := [0.0, 3.2, 5.6, 6.6, 7.2, 7.8, 8.2, 8.6, 99.0]   # par quête (8 quêtes, étape 14 bis f)
var final := false                    # dernière bataille (campagne.gd) : plus d'arrivées normales
var T: Dictionary
## survival-horror : un bruit lointain au hasard (cri, métal qui gémit, coups, souffle) toutes les 25 à 60 s
const HORROR := ["horror_cri", "horror_metal", "horror_coups", "horror_souffle", "horror_ferraille"]
var horror_t := 30.0
var horror_last := ""
var horror_snd: AudioStreamPlayer3D
## Rythme de peur (étape 10) : la menace ne monte plus d'un bloc. Un cycle se répète :
##   montée (55–95 s, la courbe normale) → assaut (18–26 s : menace +1,6, arrivées serrées, un cri annonce la vague)
##   → accalmie (24–38 s : plus aucune arrivée, menace ×0,5, bruits plus fréquents, une apparition de peur.gd).
const PACE := {"montee": [55.0, 95.0], "assaut": [18.0, 26.0], "accalmie": [24.0, 38.0]}
var pace := "montee"
var pace_t := 0.0
var pace_len := 80.0

func _ready() -> void:
	T = G.THREAT
	G.kill.connect(_on_kill)
	horror_snd = AudioStreamPlayer3D.new()
	horror_snd.bus = "SFX"
	horror_snd.unit_size = 12.0
	horror_snd.max_distance = 140.0
	horror_snd.attenuation_filter_cutoff_hz = 5000.0
	horror_snd.attenuation_filter_db = -12.0
	add_child(horror_snd)

## un zombie tué n'est remplacé qu'après le délai de réapparition (qui raccourcit avec la menace)
func _on_kill(_z, _h, _how) -> void:
	cooldown = maxf(cooldown, respawn_delay * randf_range(0.8, 1.2))

func reset() -> void:
	level = 0.0; base = 0.0; spike_v = 0.0; cooldown = T.grace; alarm_t = 0.0; first_done = false
	horror_t = randf_range(20.0, 35.0)
	final = false
	calm_t = 0.0
	pace = "montee"; pace_t = 0.0; pace_len = randf_range(70.0, 100.0)

## Fin d'une quête : on souffle un peu (pas de nouveaux zombies, la tension retombe).
func calm(sec: float) -> void:
	calm_t = maxf(calm_t, sec)
	spike_v = 0.0

## Un bruit d'horreur loin du joueur : sur une brèche à 15–45 m (on l'entend venir des couloirs), sinon au hasard.
func horror(px: float, pz: float) -> void:
	var pool := HORROR.filter(func(n): return n != horror_last)
	var n: String = pool.pick_random()
	horror_last = n
	var far := []
	for s in G.D.SPAWNS:
		var d := Vector2(s.x + 0.5 - px, s.z + 0.5 - pz).length()
		if d > 15.0 and d < 45.0: far.append(s)
	var pos: Vector3
	if far.size() > 0:
		var s = far.pick_random()
		pos = Relief.p(s.x + 0.5, 1.5, s.z + 0.5)
	else:
		var a := randf() * TAU
		pos = Vector3(px + sin(a) * 28.0, 2.0, pz + cos(a) * 28.0)
	var st := Sfx.pick(n)
	if st == null: return
	horror_snd.stream = st
	horror_snd.global_position = pos
	horror_snd.volume_db = randf_range(-2.0, 3.0)
	horror_snd.pitch_scale = randf_range(0.9, 1.05)
	horror_snd.play()

## Pic de tension ponctuel (porte ouverte, courant rétabli…), puis retour à la courbe.
func spike(amount: float, reason: String) -> void:
	spike_v = minf(T.spikeMax, spike_v + amount)
	cooldown = minf(cooldown, 0.4)
	alarm_t = 6.0
	Sfx.play("alarm", -4.0)
	G.spike.emit(amount, reason)

## Étape 20 : un gros bruit (rafale, alarme de voiture) fait monter un peu la menace, sans alerte à l'écran.
func bump(amount: float) -> void:
	spike_v = minf(T.spikeMax, spike_v + amount)

func _pace_next() -> void:
	match pace:
		"montee": pace = "assaut"
		"assaut": pace = "accalmie"
		_: pace = "montee"
	pace_t = 0.0
	pace_len = randf_range(PACE[pace][0], PACE[pace][1])
	if pace == "assaut":
		# un cri, pas si loin : la vague arrive
		horror_t = maxf(horror_t, 20.0)
		var st := Sfx.pick("horror_cri")
		if st:
			horror_snd.stream = st
			var a := randf() * TAU
			horror_snd.global_position = Vector3(G.player.x + sin(a) * 18.0, 2.0, G.player.z + cos(a) * 18.0)
			horror_snd.volume_db = 4.0
			horror_snd.play()
		cooldown = minf(cooldown, 1.0)
	elif pace == "accalmie":
		horror_t = minf(horror_t, randf_range(6.0, 12.0))
		if G.peur: G.peur.lull()

## Effet du cycle sur la menace.
func pace_k() -> float:
	return 0.5 if pace == "accalmie" else 1.0

func curves(lv: float, m: Dictionary) -> Dictionary:
	# en temps normal : moins de monde et plus lents à revenir (data/reglages.json) ; quand il faut tenir : la pression prévue
	var tient: bool = G.on_tient()
	var ma: Array = m.maxActive if tient else G.reg("zombies", "maximum")
	var rs: Array = m.respawn if tient else G.reg("zombies", "retour")
	return {
		"max_active": mini(int(ma[2]), int(floor(ma[0] + lv * ma[1]))),
		"respawn": maxf(rs[2], rs[0] * exp(-rs[1] * lv)),
		"hp": m.hp[0] * (1.0 + m.hp[1] * lv),
		"p_jog": clampf((lv - m.joggers) * 0.25, 0.0, 0.7),
		"p_run": clampf((lv - m.runners) * 0.12, 0.0, 0.75),
	}

func zombie_stats(c: Dictionary, m: Dictionary) -> Dictionary:
	var u := randf()
	var kind := "run" if u < c.p_run else ("jog" if u < c.p_run + c.p_jog * (1.0 - c.p_run) else "walk")
	var b := randf_range(3.3, 4.0) if kind == "run" else (randf_range(2.1, 2.6) if kind == "jog" else randf_range(1.05, 1.5))
	return {"kind": kind, "speed": b * m.speed * (1.0 + minf(0.15, level * 0.012)), "hp": round(c.hp * randf_range(0.88, 1.12)), "level": level}

## Une brèche : zone ouverte, assez loin à pied, pas trop loin, et de préférence hors de vue du joueur.
func pick_spawn(px: float, pz: float, hidden_only := false) -> Variant:
	var ok := []
	var hidden := []
	var P = G.player
	var cam: Vector3 = G.camera.global_position
	for s in G.D.SPAWNS:
		if not G.shop.zone_open(s.zone): continue
		var x: float = s.x + 0.5
		var z: float = s.z + 0.5
		var wd := Grid.walk_dist(x, z)
		if wd < 0.0 or wd < T.minSpawnDist or wd > T.maxSpawnDist: continue
		ok.append(s)
		var dx := x - px
		var dz := z - pz
		var dl := sqrt(dx * dx + dz * dz)
		var in_front: bool = (dx * -sin(P.yaw) + dz * -cos(P.yaw)) / dl > 0.35
		if not in_front or not Grid.line_of_sight(cam, Relief.p(x, 1.0, z)): hidden.append(s)
	if hidden.size() > 0: return hidden.pick_random()
	if Quartiers.contient(px, pz): return G.act2.quartiers.point_cache()
	if hidden_only: return null
	if ok.size() > 0: return ok.pick_random()
	return null

## E2 : un zombie perdu (coincé, ou trop loin pour le champ de marche) est replacé hors de vue, à 14–40 m de marche
## du joueur : un point d'apparition caché, sinon une case accessible derrière un mur ou dans le dos. Pas s'il est
## lui-même sous les yeux du joueur (sauf `force`, après 20 s). Renvoie true s'il a été replacé.
var relocated := 0                  # zombies perdus replacés (journal)

func relocate(zb, force := false) -> bool:
	var P = G.player
	var cam: Vector3 = G.camera.global_position
	var seen := func(x: float, z: float) -> bool:
		var dx: float = x - P.x
		var dz: float = z - P.z
		var dl := maxf(sqrt(dx * dx + dz * dz), 1e-3)
		return (dx * -sin(P.yaw) + dz * -cos(P.yaw)) / dl > 0.2 and Grid.line_of_sight(cam, Relief.p(x, 1.2, z))
	if not force and seen.call(zb.x, zb.z): return false
	var to = null
	var s = pick_spawn(P.x, P.z, true)
	if s != null:
		to = Vector2(s.x + 0.5, s.z + 0.5)
	else:
		var zone := Grid.zone_at(P.x, P.z)
		for k in 40:
			var a := randf() * TAU
			var r := randf_range(12.0, 30.0)
			var q := Vector2(P.x + sin(a) * r, P.z + cos(a) * r)
			var wd := Grid.walk_dist(q.x, q.y)
			if wd < 14.0 or wd > 40.0 or Grid.zone_at(q.x, q.y) != zone: continue
			if Grid.collide(q, 0.3).distance_to(q) > 0.05 or seen.call(q.x, q.y): continue
			to = q
			break
	if to == null: return false
	zb.x = to.x; zb.z = to.y; zb.vx = 0.0; zb.vz = 0.0
	zb.stuck_t = 0.0; zb.last_d = 1e9
	zb.position = Vector3(zb.x, zb.gy(), zb.z)
	relocated += 1
	return true

func alive_count() -> int:
	if G.reseau and G.reseau.ami_la(): return G.reseau.compte()
	var n := 0
	for zb in G.zombies:
		if not zb.dead and not zb.calm: n += 1           # la horde endormie et ceux qui errent ne comptent pas : ils attendent
	return n

func tick(dt: float, px: float, pz: float) -> void:
	var m := G.md()
	base = (G.time / 60.0) * m.perMin + G.kills * m.perKill
	spike_v *= exp(-dt * 3.0 / T.spikeDecay)
	var act: int = G.radio.steps[G.radio.cur].act if G.radio and G.radio.cur >= 0 else 1
	var cap: float = CAP[clampi(act, 1, 8)] + (1.5 if G.diff == "hard" else 0.0)
	calm_t = maxf(0.0, calm_t - dt)
	# le cycle avance pendant la partie (pas pendant le calme d'après quête ni au combat final)
	if G.mode == "play" and calm_t <= 0.0 and not final:
		pace_t += dt
		if pace_t >= pace_len: _pace_next()
	level = minf(base, cap) * (0.6 if calm_t > 0.0 else 1.0) * pace_k() + spike_v + (1.6 if pace == "assaut" and not final else 0.0)
	var c := curves(level, m)
	if G.reseau: c.max_active = int(c.max_active * G.reseau.plafond_k())
	max_active = c.max_active; respawn_delay = c.respawn
	alarm_t = maxf(0.0, alarm_t - dt)
	Sfx.tension(level / 10.0)
	horror_t -= dt
	if horror_t <= 0.0:
		horror_t = randf_range(25.0, 60.0)
		horror(px, pz)
	cooldown -= dt
	if G.t_on("noz") or final or calm_t > 0.0 or pace == "accalmie": return
	if cooldown > 0.0: return
	if alive_count() >= c.max_active:
		cooldown = 0.25; return
	var s = pick_spawn(px, pz)
	if s == null:
		cooldown = 1.0; return
	var st := zombie_stats(c, m)
	if G.speciaux: G.speciaux.roll(st, level)
	if s.get("debout", false): st.erre = true
	var ne := spawn(s.x + 0.5 + randf_range(-0.15, 0.15), s.z + 0.5 + randf_range(-0.15, 0.15), st)
	if s.get("debout", false): ne.hunter = true; ne.spot()
	if not first_done and alive_count() < T.firstWave: cooldown = 0.8
	else:
		first_done = true; cooldown = c.respawn * randf_range(0.7, 1.3) * (0.55 if pace == "assaut" else 1.0)

## Un mort annoncé par l'autre PC (reseau.gd) : le même, ici.
## Un mort, ou un esprit du bowling.
func _neuf(stats: Dictionary) -> Zombie:
	return Esprit.new() if String(stats.get("special", "")) == "esprit" else Zombie.new()

func poser_loin(x: float, z: float, stats: Dictionary) -> Zombie:
	var zb := _neuf(stats)
	G.main.zroot.add_child(zb)
	zb.setup(x, z, stats)
	G.zombies.append(zb)
	G.zmbd.mesurer(zb)
	return zb

func spawn(x: float, z: float, stats: Dictionary) -> Zombie:
	var zb := _neuf(stats)
	G.main.zroot.add_child(zb)
	zb.setup(x, z, stats)
	G.zombies.append(zb)
	G.zmbd.mesurer(zb)
	if G.za("fantome"): G.zmbd._perdu(zb)
	if G.reseau: G.reseau.apparu(zb, stats)
	return zb

func label_of(lv: float) -> Array:
	var r: Array = T.levels[0]
	for l in T.levels:
		if lv >= l[0]: r = l
	return r
