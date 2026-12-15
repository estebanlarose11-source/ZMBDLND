extends Node
## La radio du lieutenant Roussel et les objectifs, pour ne jamais être perdu :
##  - l'histoire est une suite d'étapes (STEPS) ; l'étape en cours est celle qui suit la dernière terminée ;
##  - à chaque nouvelle étape, Roussel le dit à la radio (voix en français, fichiers de tools/radio.py) et l'objectif
##    change en haut à gauche (avec un repère sur la mini-carte) ;
##  - si on reste longtemps sur une étape, il le rappelle (RAPPEL_1, puis toutes les RAPPEL_N secondes) ;
##  - la pause montre toute la liste (fait, en cours, à venir) et permet de réécouter le dernier message.

const RAPPEL_1 := 70.0
const RAPPEL_N := 110.0
const AIDE_PIECES := 150.0        # au bout de ce temps sur les pièces, la mini-carte montre la plus proche

var lines := {}                   # id → {txt, dur, s}
var steps: Array = []
var player: AudioStreamPlayer
var cur := -1                     # étape en cours
var cur_t := 0.0                  # temps passé sur l'étape
var remind_t := RAPPEL_1
var queue: Array = []             # messages en attente
var playing := ""
var play_t := 0.0
var sub_left := 0.0               # temps d'affichage restant du sous-titre
var last_id := ""
var boxes := 0                    # tirages de la caisse mystère
var hurt_cd := 0.0
var menace_said := false
var intro_t := -1.0
var from_pause := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var f := FileAccess.open("res://data/radio.json", FileAccess.READ)
	if f:
		for e in JSON.parse_string(f.get_as_text()):
			var p := "res://assets/radio/%s.ogg" % e.id
			lines[e.id] = {"txt": e.txt, "dur": e.dur, "s": load(p) if ResourceLoader.exists(p) else null}
	player = AudioStreamPlayer.new()
	player.bus = "Radio"
	add_child(player)
	player.finished.connect(_done)
	G.box_roll.connect(func(): boxes += 1)
	steps = _steps()


# ------------------------------------------------------------------ les étapes de l'histoire
func _z(k: String) -> bool:
	return G.shop.zone_open(k)

func _door(id: String) -> Variant:
	for d in G.D.DOORS:
		if d.id == id: return d.mesh.center
	return null

func _steps() -> Array:
	var Q = G.quest
	var A = G.act2
	return [
		{"act": 1, "t": "Ouvrir la porte des galeries de service (750 points)",
			"obj": func(): return "Ouvrir la porte des galeries de service · 750 points",
			"done": func(): return _z("galeries"), "say": "intro", "re": func(): return "r_galeries", "at": func(): return _door("d1")},
		{"act": 1, "t": "Atteindre le laboratoire 1, au bout des galeries (1 250 points)",
			"obj": func(): return "Atteindre le laboratoire 1, au bout des galeries · 1 250 points",
			"done": func(): return _z("labo"), "say": "labo", "re": func(): return "r_labo", "at": func(): return _door("d2")},
		{"act": 1, "t": "Trouver le bon couloir parmi les 4 portes au nord du labo",
			"obj": func(): return "Trouver le bon couloir · 4 portes au nord du labo",
			"done": func(): return _z("plan"), "say": "couloirs", "re": func(): return "r_couloirs", "at": func(): return _door("p3")},
		{"act": 1, "t": "Trouver les 3 pièces cachées : le fusible haute tension, la carte de commande, la batterie de secours",
			"obj": func(): return "Trouver les 3 pièces cachées · %d/3  (fusible HT, carte, batterie)" % Q.found(),
			"done": func(): return Q.found() >= 3 or Q.power > 0, "say": "pieces",
			"re": func(): return "r_pieces%d" % clampi(3 - Q.found(), 1, 3), "at": _near_piece},
		{"act": 1, "t": "Poser les pièces dans l'armoire électrique, sur le mur du plan",
			"obj": func(): return "Poser les pièces sur le mur de la salle du plan",
			"done": func(): return Q.power > 0, "say": "poser", "re": func(): return "r_poser",
			"at": func(): return Vector2(G.D.PLAN_WALL.x, G.D.PLAN_WALL.z + 1.0)},
		{"act": 1, "t": "Passer le passage secret de la salle du plan",
			"obj": func(): return "Le courant est revenu : passer le passage secret de la salle du plan",
			"done": func(): return _z("forte"), "say": "courant", "re": func(): return "r_secret", "at": func(): return _door("s1")},
		{"act": 1, "t": "Tenter la caisse mystère de la salle forte (950 points)",
			"obj": func(): return "Tenter la caisse mystère de la salle forte · 950 points",
			"done": func(): return boxes > 0, "say": "forte", "re": func(): return "r_forte",
			"at": func(): return Vector2(G.D.BOX.x + 0.5, G.D.BOX.z + 0.5) if G.D.has("BOX") else null},
		{"act": 2, "t": "Ouvrir la porte SECTEUR TECHNIQUE, dans le sas (2 000 points)",
			"obj": func(): return "Ouvrir la porte SECTEUR TECHNIQUE, dans le sas · 2 000 points",
			"done": func(): return _z("technique"), "say": "technique", "re": func(): return "r_technique", "at": func(): return _door("l1")},
		{"act": 2, "t": "Ouvrir les 3 vannes rouges de la salle des machines",
			"obj": func(): return "Ouvrir les 3 vannes rouges de la salle des machines · %d/3" % A.valves_open(),
			"done": func(): return A.turbine > 0, "say": "vannes", "re": func(): return "r_vannes", "at": A.near_valve},
		{"act": 2, "t": "Tenir pendant que la turbine monte en pression (60 secondes)",
			"obj": func(): return "Tenir pendant que la turbine monte en pression · %d s" % ceili(A.turbine_left()),
			"done": func(): return A.turbine >= 2, "say": "tenir", "re": func(): return "", "at": A.turbine_at},
		{"act": 2, "t": "Sortir dans la ville par le grand portail",
			"obj": func(): return "Sortir dans la ville par le grand portail",
			"done": func(): return A.city_seen, "say": "portail", "re": func(): return "r_portail", "at": A.portal_at},
		{"act": 2, "t": "Trouver les 3 charges de démolition dans les véhicules du convoi",
			"obj": func(): return "Trouver les 3 charges de démolition dans les véhicules · %d/3" % A.charges_found(),
			"done": func(): return A.charges_found() >= 3, "say": "ville",
			"re": func(): return "r_charges%d" % clampi(3 - A.charges_found(), 1, 3), "at": A.near_charge},
		{"act": 2, "t": "Revenir à la salle des machines par le grand portail",
			"obj": func(): return "Revenir à la salle des machines par le grand portail",
			"done": func(): return A.back_home, "say": "retour", "re": func(): return "r_retour", "at": A.portal_at},
		{"act": 2, "t": "Descendre vers la Brèche (dans la prochaine mise à jour)",
			"obj": func(): return "Tenir la position · la descente vers la Brèche arrive dans la prochaine mise à jour",
			"done": func(): return false, "say": "suite", "re": func(): return "", "at": func(): return null},
	]

func _near_piece() -> Variant:
	if cur_t < AIDE_PIECES and not G.t_on("see"): return null
	var best = null
	var bd := 1e9
	for one in G.D.ITEMS:
		var st: Dictionary = G.quest.it[one.id]
		if st.st != "cachee": continue
		var d := Vector2(G.player.x - st.at[0], G.player.z - st.at[2]).length()
		if d < bd: bd = d; best = Vector2(st.at[0], st.at[2])
	if best == null:
		return Vector2(G.D.PLAN_WALL.x, G.D.PLAN_WALL.z + 1.0)
	return best

## L'étape en cours : celle qui suit la dernière terminée (on peut faire les choses dans le désordre).
func _current() -> int:
	var last := -1
	for i in steps.size():
		if steps[i].done.call(): last = i
	return mini(last + 1, steps.size() - 1)

func step_state(i: int) -> int:          # 0 à venir, 1 en cours, 2 fait
	var c := cur if cur >= 0 else _current()
	return 2 if i < c else (1 if i == c else 0)

func objective() -> String:
	if G.mode == "title": return ""
	return steps[cur if cur >= 0 else _current()].obj.call()

func target() -> Variant:
	if G.mode == "title": return null
	return steps[cur if cur >= 0 else _current()].at.call()


# ------------------------------------------------------------------ la voix
func reset() -> void:
	player.stop()
	queue.clear()
	playing = ""; last_id = ""; sub_left = 0.0
	boxes = 0; hurt_cd = 0.0; menace_said = false
	cur = -1; cur_t = 0.0; remind_t = RAPPEL_1
	intro_t = 2.2

## Un message : « main » (nouvelle étape) passe avant les rappels et remplace ceux en attente.
func say(id: String, main := false) -> void:
	if not lines.has(id): return
	if main:
		queue = queue.filter(func(q): return not String(q).begins_with("r_"))
	if id in queue or id == playing: return
	queue.append(id)

## Raccourci du mode démo : on coupe ce qui reste à dire (la nouvelle étape sera annoncée tout de suite).
func skip() -> void:
	player.stop()
	queue.clear()
	playing = ""; sub_left = 0.0; from_pause = false

func replay() -> void:
	if last_id == "": return
	player.stop(); playing = ""
	from_pause = G.mode == "pause"
	_start(last_id)

func _start(id: String) -> void:
	var L: Dictionary = lines[id]
	playing = id; last_id = id
	play_t = 0.0
	sub_left = float(L.dur) + 0.8
	if L.s != null:
		player.stream = L.s
		player.play()
	Sfx.duck = 1.0

func _done() -> void:
	playing = ""
	from_pause = false

func subtitle() -> String:
	if sub_left <= 0.0 or last_id == "": return ""
	return lines[last_id].txt

func _process(delta: float) -> void:
	if G.main and G.main.ready_done:
		tick(G.main.fixed_dt if G.main.fixed_dt > 0.0 else minf(delta, 0.05))

func tick(dt: float) -> void:
	var paused: bool = G.mode == "pause" and not from_pause
	player.stream_paused = paused
	if G.mode != "play" and G.mode != "pause":
		Sfx.duck = 0.0
		return
	if paused: return
	sub_left = maxf(0.0, sub_left - dt)
	if playing == "" and sub_left <= 0.3:
		Sfx.duck = move_toward(Sfx.duck, 0.0, dt * 2.0)
	if G.mode != "play": return
	if intro_t > 0.0:
		intro_t -= dt
		return
	# étape en cours
	var c := _current()
	if c != cur:
		var first := cur < 0
		cur = c; cur_t = 0.0; remind_t = RAPPEL_1
		say(steps[c].say, true)
		if not first: G.hud.new_objective()
	cur_t += dt
	# rappel si on reste longtemps sur la même étape
	if playing == "" and queue.is_empty():
		remind_t -= dt
		if remind_t <= 0.0:
			remind_t = RAPPEL_N
			var r: String = steps[cur].re.call()
			if r != "": say(r)
	# quelques messages au fil de la partie
	hurt_cd = maxf(0.0, hurt_cd - dt)
	var P = G.player
	if P.alive and P.hp < P.hp_max * 0.33 and hurt_cd <= 0.0 and not G.t_on("god"):
		hurt_cd = 150.0
		say("blesse")
	if not menace_said and G.director.level >= 5.0:
		menace_said = true
		say("menace")
	# lecture de la file
	if playing == "" and not queue.is_empty():
		_start(queue.pop_front())

## Un petit mot quand on ramasse une pièce ou une charge (pas la dernière : la nouvelle étape le dit déjà).
func event(id: String) -> void:
	if playing == "" and queue.is_empty():
		say(id)
