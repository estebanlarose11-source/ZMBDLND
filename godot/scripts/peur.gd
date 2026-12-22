extends Node
## Apparitions préparées (étape 10, « rythme de peur ») : pendant les accalmies du directeur (director.gd), une fois
## de temps en temps, quelque chose arrive au joueur. Au plus une toutes les 70 s, jamais en démo ni au combat final.
##   silhouette : les néons et la lampe lâchent ; quand ça revient, un zombie immobile le fixe au bout du couloir
##                (coup de son) ; nouvelle coupure, il a disparu. Seulement dedans.
##   derriere   : un cri tout près, dans son dos : un coureur arrive de derrière.
##   porte      : une porte fermée toute proche se fait marteler (poussière, le sol tremble un peu).
##   coupure    : tout s'éteint quelques secondes autour de lui, un souffle grave au loin.

const GAP := 70.0
var t_next := -1.0                 # prochaine apparition (s) ; -1 = rien de prévu
var cooldown := 0.0
var cur := ""                      # apparition en cours
var cur_t := 0.0
var ghost = null                   # le zombie de la silhouette
var ghost_l: OmniLight3D           # lumière froide derrière lui : on le voit en ombre chinoise
var last := ""
var count := 0                     # apparitions jouées (essais)

func reset() -> void:
	t_next = -1.0; cooldown = 25.0; cur = ""; cur_t = 0.0; last = ""; count = 0
	_vanish()

## Début d'une accalmie : une apparition dans 4 à 10 s, si la dernière est assez loin.
func lull() -> void:
	if cooldown <= 0.0 and cur == "": t_next = randf_range(4.0, 10.0)

func _allowed() -> bool:
	if G.demo or G.t_on("noz") or G.mode != "play": return false
	if G.campagne and G.campagne.final != 0: return false
	return true

func tick(dt: float) -> void:
	cooldown -= dt
	if cur != "":
		cur_t += dt
		_run()
		return
	if t_next < 0.0: return
	t_next -= dt
	if t_next <= 0.0:
		t_next = -1.0
		if _allowed(): start("")

## Lance une apparition (kind vide : au hasard parmi celles qui marchent ici). Renvoie celle jouée, ou "".
func start(kind: String) -> String:
	var inside: bool = G.zone != "ville"
	var opts := {}
	if inside and _ghost_spot() != null: opts["silhouette"] = 0.35
	if _behind_spot() != null: opts["derriere"] = 0.3
	if _door_near() != null: opts["porte"] = 0.2
	if inside: opts["coupure"] = 0.15
	if kind == "":
		opts.erase(last)
		if opts.is_empty(): return ""
		var tot := 0.0
		for k in opts: tot += opts[k]
		var u := randf() * tot
		for k in opts:
			u -= opts[k]
			if u <= 0.0: kind = k; break
	elif not opts.has(kind):
		return ""
	cur = kind; cur_t = 0.0; last = kind; count += 1
	cooldown = GAP
	_begin()
	return kind

func _begin() -> void:
	var P = G.player
	var me := Relief.p(P.x, 1.6, P.z)
	match cur:
		"silhouette":
			G.level.blackout(me, 20.0, 2.6)
			P.torch_cut = 2.5
		"derriere":
			var s = _behind_spot()
			var st: Dictionary = G.director.zombie_stats(G.director.curves(maxf(G.director.level, 3.0), G.md()), G.md())
			st.kind = "run"
			st.prive = false
			var zb = G.director.spawn(s.x, s.y, st)
			Sfx.play3d("zrun", Vector3(s.x, 1.5, s.y), 6.0)
			Sfx.play3d("horror_cri", Vector3(s.x, 1.6, s.y), -2.0)
			P.shake = maxf(P.shake, 0.08)
			if zb: zb.yaw = atan2(P.x - s.x, P.z - s.y)
		"porte":
			var d = _door_near()
			var c := _door_center(d)
			Sfx.play3d("horror_coups", Relief.p(c.x, 1.4, c.y), 8.0)
			for k in 6: G.fx.dust(Vector3(c.x + randf_range(-0.8, 0.8), 2.4, c.y + randf_range(-0.8, 0.8)), 3)
			P.rumble(0.3, 0.2, 0.5)
		"coupure":
			G.level.blackout(me, 26.0, 5.0)
			P.torch_cut = 1.6
			Sfx.play3d("horror_souffle", me + Vector3(randf_range(-10, 10), 0, randf_range(-10, 10)), 0.0)

func _run() -> void:
	var P = G.player
	match cur:
		"silhouette":
			# pendant le noir, il se met en place ; quand ça revient, il est là (coup de son), puis il s'en va
			if ghost == null and cur_t > 0.8:
				var s = _ghost_spot()
				if s == null: _end(); return
				ghost = G.director.spawn(s.x, s.y, {"kind": "walk", "speed": 1.0, "hp": 300.0, "level": 0.0, "prive": true})
				ghost.statue = 99.0
				ghost.yaw = atan2(P.x - s.x, P.z - s.y)
				if ghost_l == null:
					ghost_l = OmniLight3D.new()
					ghost_l.light_color = Color(0.6, 0.75, 1.0)
					ghost_l.light_energy = 2.2
					ghost_l.omni_range = 4.5
					ghost_l.shadow_enabled = false
					add_child(ghost_l)
				var away := Vector2(s.x - P.x, s.y - P.z).normalized()
				ghost_l.global_position = Vector3(s.x + away.x * 1.4, 2.2, s.y + away.y * 1.4)
				ghost_l.visible = true
			if cur_t > 2.7 and cur_t - get_process_delta_time() <= 2.7:
				Sfx.play("sting", -2.0)
				P.shake = maxf(P.shake, 0.05)
			if cur_t > 5.0 and cur_t - get_process_delta_time() <= 5.0:
				G.level.blackout(Relief.p(P.x, 1.6, P.z), 20.0, 1.3)
				P.torch_cut = 1.2
			if cur_t > 5.6 and ghost != null: _vanish()
			if cur_t > 6.6: _end()
		_:
			if cur_t > 5.5: _end()

## Le fantôme s'en va : la boucle des zombies de main.gd le retire (gone) à l'image suivante.
func _vanish() -> void:
	if ghost_l: ghost_l.visible = false
	if ghost and is_instance_valid(ghost) and not ghost.dead:
		ghost.gone = true
		ghost.visible = false
	ghost = null

func _end() -> void:
	cur = ""; cur_t = 0.0

# ------------------------------------------------------------------ où ?
## Au bout de ce qu'il regarde, à 6–9,5 m, sur une case libre qu'il voit : là où la silhouette apparaîtra.
func _ghost_spot() -> Variant:
	var P = G.player
	var cam: Vector3 = G.camera.global_position
	var f := Vector2(-sin(P.yaw), -cos(P.yaw))
	var best = null
	for i in 12:
		var dd := 9.5 - i * 0.5
		if dd < 6.0: break
		var p := Vector2(P.x, P.z) + f * dd
		if not Grid.walkable(Grid.cell_at(p.x, p.y)): continue
		if Grid.walk_dist(p.x, p.y) < 0.0: continue
		if not Grid.line_of_sight(cam, Relief.p(p.x, 1.2, p.y)): continue
		best = p; break
	return best

## Dans son dos, à 5–9 m, sur une case qu'on atteint à pied (il ne la voit pas).
func _behind_spot() -> Variant:
	var P = G.player
	var f := Vector2(-sin(P.yaw), -cos(P.yaw))
	for k in 12:
		var a := PI + randf_range(-0.7, 0.7)
		var dir := f.rotated(a)
		var p := Vector2(P.x, P.z) + dir * randf_range(5.0, 9.0)
		if not Grid.walkable(Grid.cell_at(p.x, p.y)): continue
		var wd := Grid.walk_dist(p.x, p.y)
		if wd < 0.0 or wd > 14.0: continue
		return p
	return null

func _door_center(d: Dictionary) -> Vector2:
	var r: Array = d.r
	return Vector2((r[0] + r[2]) * 0.5, (r[1] + r[3]) * 0.5)

## Une porte encore fermée à 3–14 m.
func _door_near() -> Variant:
	var P = G.player
	var best = null
	var bd := 14.0
	for d in G.D.DOORS:
		if d.get("open", false): continue
		var c := _door_center(d)
		var dd := c.distance_to(Vector2(P.x, P.z))
		if dd > 3.0 and dd < bd: bd = dd; best = d
	return best
