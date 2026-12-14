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
var T: Dictionary

func _ready() -> void:
	T = G.THREAT
	G.kill.connect(_on_kill)

## un zombie tué n'est remplacé qu'après le délai de réapparition (qui raccourcit avec la menace)
func _on_kill(_z, _h, _how) -> void:
	cooldown = maxf(cooldown, respawn_delay * randf_range(0.8, 1.2))

func reset() -> void:
	level = 0.0; base = 0.0; spike_v = 0.0; cooldown = T.grace; alarm_t = 0.0; first_done = false

## Pic de tension ponctuel (porte ouverte, courant rétabli…), puis retour à la courbe.
func spike(amount: float, reason: String) -> void:
	spike_v = minf(T.spikeMax, spike_v + amount)
	cooldown = minf(cooldown, 0.4)
	alarm_t = 6.0
	Sfx.play("alarm", -4.0)
	G.spike.emit(amount, reason)

func curves(lv: float, m: Dictionary) -> Dictionary:
	var ma: Array = m.maxActive
	var rs: Array = m.respawn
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
func pick_spawn(px: float, pz: float) -> Variant:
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
		if not in_front or not Grid.line_of_sight(cam, Vector3(x, 1.0, z)): hidden.append(s)
	if hidden.size() > 0: return hidden.pick_random()
	if ok.size() > 0: return ok.pick_random()
	return null

func alive_count() -> int:
	var n := 0
	for zb in G.zombies:
		if not zb.dead: n += 1
	return n

func tick(dt: float, px: float, pz: float) -> void:
	var m := G.md()
	base = (G.time / 60.0) * m.perMin + G.kills * m.perKill
	spike_v *= exp(-dt * 3.0 / T.spikeDecay)
	level = base + spike_v
	var c := curves(level, m)
	max_active = c.max_active; respawn_delay = c.respawn
	alarm_t = maxf(0.0, alarm_t - dt)
	Sfx.tension(level / 10.0)
	cooldown -= dt
	if G.t_on("noz"): return
	if cooldown > 0.0: return
	if alive_count() >= c.max_active:
		cooldown = 0.25; return
	var s = pick_spawn(px, pz)
	if s == null:
		cooldown = 1.0; return
	spawn(s.x + 0.5 + randf_range(-0.15, 0.15), s.z + 0.5 + randf_range(-0.15, 0.15), zombie_stats(c, m))
	if not first_done and alive_count() < T.firstWave: cooldown = 0.8
	else:
		first_done = true; cooldown = c.respawn * randf_range(0.7, 1.3)

func spawn(x: float, z: float, stats: Dictionary) -> Zombie:
	var zb := Zombie.new()
	G.main.zroot.add_child(zb)
	zb.setup(x, z, stats)
	G.zombies.append(zb)
	return zb

func label_of(lv: float) -> Array:
	var r: Array = T.levels[0]
	for l in T.levels:
		if lv >= l[0]: r = l
	return r
