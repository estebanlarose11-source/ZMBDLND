extends Node
## Sons du jeu (fabriqués par tools/sfx.py, dossier assets/sfx/).
## Bus : Master (limiteur) ← SFX, Armes, Voix, Amb, Musique, UI. Sons 3D : placés dans l'espace, étouffés derrière
## les murs (ligne de vue de la grille), plusieurs versions de chaque son tirées au hasard, jamais deux fois la même.

const DIR := "res://assets/sfx/"
var groups := {}          # "shot_p38" → [AudioStream, …]
var last := {}            # dernier index joué par groupe
var p2: Array[AudioStreamPlayer] = []
var p3: Array[AudioStreamPlayer3D] = []
var shots: Array[AudioStreamPlayer] = []
var i2 := 0
var i3 := 0
var ish := 0
var queue: Array = []     # [temps, nom, dB, jeton]
var clock := 0.0
var rel_token := 0
var amb: AudioStreamPlayer
var tens: AudioStreamPlayer
var mus: AudioStreamPlayer
var tens_k := 0.0
var music_on := ""
var duck := 0.0          # 0 → 1 quand la radio parle : musique, ambiance et bruits baissent un peu
var parle := 0.0                       # une voix se fait entendre : le reste baisse


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_buses()
	_load()
	for i in 28:
		var a := AudioStreamPlayer.new()
		a.bus = "SFX"
		add_child(a)
		p2.append(a)
	for i in 14:
		var a := AudioStreamPlayer.new()
		a.bus = "Armes"
		add_child(a)
		shots.append(a)
	for i in 40:
		var a := AudioStreamPlayer3D.new()
		a.bus = "SFX"
		a.unit_size = 4.0
		a.max_distance = 60.0
		a.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		a.attenuation_filter_db = -18.0
		a.attenuation_filter_cutoff_hz = 7000.0
		a.panning_strength = 1.0
		add_child(a)
		p3.append(a)
	amb = _loop("amb_bunker", "Amb")
	tens = _loop("tension", "Amb")
	mus = _loop("title", "Musique")
	apply_volumes()


func _buses() -> void:
	# Master : un limiteur, pour que les rafales fortes ne saturent jamais
	var lim := AudioEffectHardLimiter.new()
	lim.ceiling_db = -0.5
	AudioServer.add_bus_effect(0, lim)
	for b in [["SFX", -2.0], ["Armes", 0.0], ["Voix", -1.0], ["Amb", -6.0], ["Musique", -8.0], ["UI", -6.0], ["Radio", 1.0], ["Dialogue", 3.0]]:
		var i := AudioServer.bus_count
		AudioServer.add_bus(i)
		AudioServer.set_bus_name(i, b[0])
		AudioServer.set_bus_volume_db(i, b[1])
		AudioServer.set_bus_send(i, "Master")
	# un compresseur doux sur les armes : le tir tape fort sans écraser le reste
	var c := AudioEffectCompressor.new()
	c.threshold = -14.0
	c.ratio = 3.0
	c.attack_us = 800.0
	c.release_ms = 120.0
	c.gain = 2.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Armes"), c)
	# les voix : toujours au même niveau, devant le reste
	var v := AudioEffectCompressor.new()
	v.threshold = -20.0; v.ratio = 3.5; v.attack_us = 1500.0; v.release_ms = 160.0; v.gain = 4.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Dialogue"), v)
	# ce qui est loin dans les couloirs garde un peu d'écho de béton
	var r := AudioEffectReverb.new()
	r.room_size = 0.55
	r.damping = 0.6
	r.wet = 0.12
	r.dry = 1.0
	r.spread = 0.8
	r.hipass = 0.15
	AudioServer.add_bus_effect(AudioServer.get_bus_index("SFX"), r)
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Voix"), r)


func _load() -> void:
	var names: PackedStringArray = ResourceLoader.list_directory(DIR)
	for f in names:
		var base := f
		for ext in [".wav", ".ogg"]:
			if base.ends_with(ext):
				base = base.substr(0, base.length() - ext.length())
		if base == f:
			continue
		var s = load(DIR + f)
		if s == null:
			continue
		var g := base
		var k := base.rfind("_")
		if k > 0 and base.substr(k + 1).is_valid_int():
			g = base.substr(0, k)
		if not groups.has(g):
			groups[g] = []
		groups[g].append(s)
		if base != g: groups[base] = [s]                 # un son précis de la famille : « casier_0 »


func _loop(n: String, bus: String) -> AudioStreamPlayer:
	var a := AudioStreamPlayer.new()
	a.bus = bus
	a.volume_db = -80.0
	if groups.has(n):
		var s = groups[n][0]
		if s is AudioStreamOggVorbis:
			s.loop = true
		a.stream = s
	add_child(a)
	return a


func pick(n: String) -> AudioStream:
	if not groups.has(n):
		return null
	var arr: Array = groups[n]
	if arr.size() == 1:
		return arr[0]
	var i := randi() % arr.size()
	if i == last.get(n, -1):
		i = (i + 1) % arr.size()
	last[n] = i
	return arr[i]


func apply_volumes() -> void:
	var v: float = G.settings.vol
	AudioServer.set_bus_volume_db(0, linear_to_db(max(v, 0.0001)))
	AudioServer.set_bus_mute(0, v <= 0.001)
	var m: float = G.settings.music
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Musique"), -8.0 + linear_to_db(max(m, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Amb"), -6.0 + linear_to_db(max(0.35 + m * 0.65, 0.0001)))


# ------------------------------------------------------------------ jouer
func play(n: String, db := 0.0, pitch := 1.0) -> void:
	if n == "swap":
		rel_token += 1          # changer d'arme coupe les bruits du rechargement en cours
	var s := pick(n)
	if s == null:
		return
	var a := p2[i2]
	i2 = (i2 + 1) % p2.size()
	a.stream = s
	a.bus = "UI" if n.begins_with("ui_") or n.begins_with("tick") else "SFX"
	a.volume_db = db
	a.pitch_scale = pitch * randf_range(0.97, 1.03)
	a.play()


func play3d(n: String, pos: Vector3, db := 0.0, pitch := 1.0) -> void:
	var s := pick(n)
	if s == null:
		return
	var a := p3[i3]
	i3 = (i3 + 1) % p3.size()
	a.stream = s
	a.bus = "SFX"
	a.global_position = pos
	_occlude(a, pos, db)
	a.pitch_scale = pitch * randf_range(0.95, 1.05)
	a.play()


## voix d'un zombie : un lecteur par zombie (il ne parle pas deux fois en même temps)
func play3d_on(a: AudioStreamPlayer3D, n: String) -> void:
	var s := pick(n)
	if s == null or a == null:
		return
	a.stream = s
	a.bus = "Voix"
	_occlude(a, a.global_position, 0.0)
	a.pitch_scale = randf_range(0.9, 1.08)
	a.play()


func _occlude(a: AudioStreamPlayer3D, pos: Vector3, db: float) -> void:
	var ear := _ear()
	var open := true
	if ear != Vector3.INF and ear.distance_to(pos) > 1.5:
		open = Grid.line_of_sight(ear + Vector3(0, -0.1, 0), pos + Vector3(0, 0.2, 0))
	# derrière un mur : plus bas et sourd (le son passe par les couloirs)
	a.volume_db = db + (0.0 if open else -7.0)
	a.attenuation_filter_cutoff_hz = 7000.0 if open else 900.0
	a.attenuation_filter_db = -18.0 if open else -40.0


func _ear() -> Vector3:
	if G.camera and is_instance_valid(G.camera) and G.camera.is_inside_tree():
		return G.camera.global_position
	return Vector3.INF


## tir de l'arme du joueur : lecteurs à part, pour que les rafales se chevauchent
const SHOT_DB := {"xd": -3.0, "deagle": 0.0, "kdw": -2.5, "scorpion": -3.5, "m4a1": -2.0, "ak74": -1.5,
	"m134": -4.0, "sniper": 0.0, "spas12": 0.0, "saiga": 0.0, "fulg": -2.0, "souffleur": -1.0}

func shot(id: String) -> void:
	var s := pick("shot_" + id)
	if s == null:
		return
	rel_token += 1
	var a := shots[ish]
	ish = (ish + 1) % shots.size()
	a.stream = s
	a.volume_db = SHOT_DB.get(id, -2.0) + randf_range(-0.8, 0.4)
	a.pitch_scale = randf_range(0.965, 1.03)
	a.play()


## bruits du rechargement, placés dans la durée de l'animation
func reload(id: String, dur: float) -> void:
	rel_token += 1
	var ev: Array = []
	match id:
		"xd", "deagle":
			ev = [[0.12, "mag_out"], [0.52, "mag_in"], [0.78, "slide"]]
		"sniper":
			ev = [[0.1, "bolt"], [0.3, "mag_out"], [0.6, "mag_in"], [0.85, "bolt"]]
		"spas12":
			# 2 cartouches glissées dans le tube, comme l'animation
			ev = [[0.41, "shell"], [0.73, "shell"], [0.9, "charge"]]
		"m134":
			ev = [[0.05, "belt"]]
		"fulg":
			ev = [[0.1, "zap_charge"]]
		"souffleur":
			ev = [[0.08, "wind_charge"]]
		_:
			ev = [[0.12, "mag_out"], [0.55, "mag_in"], [0.8, "charge"]]
	for e in ev:
		queue.append([clock + e[0] * dur, e[1], -6.0, rel_token])


func _process(dt: float) -> void:
	clock += dt
	if not queue.is_empty():
		var keep: Array = []
		for q in queue:
			if q[3] != rel_token:
				continue
			if clock >= q[0]:
				var s := pick(q[1])
				if s:
					var a := p2[i2]
					i2 = (i2 + 1) % p2.size()
					a.stream = s
					a.bus = "SFX"
					a.volume_db = q[2]
					a.pitch_scale = randf_range(0.97, 1.03)
					a.play()
			else:
				keep.append(q)
		queue = keep
	# ambiance : fond du bunker + battement de la menace
	var playing: bool = G.mode == "play" or G.mode == "pause" or G.mode == "dead" or G.mode == "etabli"
	var amb_t := (-12.0 - maxf(duck, parle) * 5.0) if playing else -80.0
	var t_t := -80.0
	if playing:
		t_t = lerp(-34.0, -6.0, clamp(tens_k, 0.0, 1.0))
	var mus_t := (-4.0 - maxf(duck, parle) * 10.0) if music_on != "" else -80.0
	amb.volume_db = move_toward(amb.volume_db, amb_t, dt * 30.0)
	tens.volume_db = move_toward(tens.volume_db, t_t, dt * 12.0)
	mus.volume_db = move_toward(mus.volume_db, mus_t, dt * 25.0)
	_run(amb)
	_run(tens)
	_run(mus)
	# quand Julien ou un survivant parle, les armes, les morts et les bruits passent derrière sa voix
	var on: bool = G.voix != null and G.voix.cours != null and G.mode == "play"
	parle = move_toward(parle, 1.0 if on else 0.0, dt * (9.0 if on else 2.5))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), -12.0 if G.mode == "pause" else -2.0 - maxf(duck * 3.0, parle * 5.0))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Armes"), -parle * 6.0)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Voix"), -1.0 - parle * 6.0)


func _run(a: AudioStreamPlayer) -> void:
	if a.stream == null:
		return
	if a.volume_db > -79.0 and not a.playing:
		a.play()
	elif a.volume_db <= -79.0 and a.playing:
		a.stop()


func tension(k: float) -> void:
	tens_k = k


func music(n: String) -> void:
	music_on = n


func stop_all() -> void:
	rel_token += 1
	queue.clear()
	for a in p2:
		a.stop()
	for a in p3:
		a.stop()
	for a in shots:
		a.stop()
