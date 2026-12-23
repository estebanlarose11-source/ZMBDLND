extends Node
## La radio du lieutenant Roussel et les objectifs, pour ne jamais être perdu :
##  - l'histoire est une suite d'étapes (STEPS) ; l'étape en cours est celle qui suit la dernière terminée ;
##  - à chaque nouvelle étape, l'objectif change en haut à gauche (avec un repère sur la mini-carte) ; le message de
##    Roussel (voix en français, fichiers de tools/radio.py) ne s'écoute qu'aux bornes d'interphone (interphones.gd,
##    E1 du 18 décembre 2026 : plus de voix automatique ni de rappels) ;
##  - la pause montre toute la liste (fait, en cours, à venir).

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
			lines[e.id] = {"txt": e.txt, "dur": e.dur, "who": e.get("who", "ROUSSEL"), "s": load(p) if ResourceLoader.exists(p) else null}
	player = AudioStreamPlayer.new()
	player.bus = "Radio"
	add_child(player)
	player.finished.connect(_done)
	steps = _steps()


# ------------------------------------------------------------------ les étapes de l'histoire
func _z(k: String) -> bool:
	return G.shop.zone_open(k)

func _door(id: String) -> Variant:
	for d in G.D.DOORS:
		if d.id == id: return d.mesh.center
	return null

## Les 8 quêtes (carte agrandie, étape 14 bis f ; HISTOIRE.md). « act » = numéro de la quête (titres dans QUESTS).
## Une étape n'est faite que si celles dont elle dépend le sont (on peut faire les choses dans le désordre, mais
## l'objectif montre toujours ce qui manque vraiment : le plan des égouts ne sert à rien sans le vaccin fini).
static var QUESTS := ["", "QUÊTE 1 · SORTIR DU CONFINEMENT", "QUÊTE 2 · LA PURGE DU RÉACTEUR", "QUÊTE 3 · LA MAISON DU DOCTEUR",
	"QUÊTE 4 · LA PHARMACIE", "QUÊTE 5 · L'HÔPITAL", "QUÊTE 6 · LE COMMISSARIAT", "QUÊTE 7 · LE SOUTERRAIN",
	"QUÊTE 8 · OPÉRATION CENDRES"]
const LAST_ACT := 8

func _steps() -> Array:
	var Q = G.quest
	var A = G.act2
	var C = G.campagne
	var X = G.quetes
	var K = G.acces
	return [
		# ---- Q1 · Sortir du confinement
		{"act": 1, "t": "Ouvrir la porte des galeries de service (lecteur de badge)",
			"obj": func(): return "Passer le badge sur la porte des galeries de service" if K.has("badge_service") else "Trouver un badge de service · le technicien mort dans le sas",
			"done": func(): return _z("galeries"), "say": "intro", "re": func(): return "r_galeries",
			"at": func(): return _door("d1") if K.has("badge_service") else K.spot_at("sas_technicien")},
		{"act": 1, "t": "Entrer dans le laboratoire 1, au bout des galeries (digicode)",
			"obj": func(): return ("Taper le code %s sur le digicode du laboratoire 1" % K.code("labo")) if K.knows("labo") else "Trouver le code du laboratoire 1 · fouiller les galeries",
			"done": func(): return _z("labo"), "say": "labo", "re": func(): return "r_labo",
			"at": func(): return _door("d2") if K.knows("labo") else K.spot_at("gal_casier")},
		# ---- Q2 · La purge du réacteur
		{"act": 2, "t": "Forcer les portes des couloirs au nord du labo et trouver le bon",
			"obj": func(): return "Trouver le bon couloir · forcer les 4 portes au pied-de-biche" if K.has("pied_de_biche") else "Trouver un pied-de-biche · une caisse dans les galeries, à l'ouest",
			"done": func(): return _z("plan"), "say": "couloirs", "re": func(): return "r_couloirs",
			"at": func(): return _door("p3") if K.has("pied_de_biche") else K.spot_at("gal_caisse")},
		{"act": 2, "t": "Trouver les 3 pièces cachées : le fusible haute tension, la carte de commande, la batterie de secours",
			"obj": func(): return "Trouver les 3 pièces cachées · %d/3  (fusible HT, carte, batterie)" % Q.found(),
			"done": func(): return Q.found() >= 3 or Q.power > 0, "say": "pieces",
			"re": func(): return "r_pieces%d" % clampi(3 - Q.found(), 1, 3), "at": _near_piece},
		{"act": 2, "t": "Poser les pièces dans l'armoire électrique, sur le mur du plan",
			"obj": func(): return "Poser les pièces sur le mur de la salle du plan",
			"done": func(): return Q.power > 0, "say": "poser", "re": func(): return "r_poser",
			"at": func(): return Vector2(G.D.PLAN_WALL.x, G.D.PLAN_WALL.z + 1.0)},
		{"act": 2, "t": "Passer le passage secret jusqu'à la salle forte (l'établi)",
			"obj": func(): return "Le courant est revenu : passer le passage secret de la salle du plan",
			"done": func(): return _z("forte"), "say": "courant", "re": func(): return "r_secret", "at": func(): return _door("s1")},
		{"act": 2, "t": "Ouvrir la porte SECTEUR TECHNIQUE, dans le sas (badge du chef technicien)",
			"obj": func(): return "Passer le badge du chef technicien sur la porte SECTEUR TECHNIQUE, dans le sas" if K.has("badge_tech") else "Prendre le badge du chef technicien · son corps est dans la salle forte",
			"done": func(): return _z("technique"), "say": "forte", "re": func(): return "r_technique",
			"at": func(): return _door("l1") if K.has("badge_tech") else K.spot_at("forte_technicien")},
		{"act": 2, "t": "Ouvrir les 3 vannes de purge rouges de la salle des machines",
			"obj": func(): return "Ouvrir les 3 vannes de purge rouges · %d/3" % A.valves_open(),
			"done": func(): return A.turbine > 0, "say": "vannes", "re": func(): return "r_vannes", "at": A.near_valve},
		{"act": 2, "t": "Tenir 60 secondes pendant la purge du réacteur",
			"obj": func(): return "Tenir pendant la purge du réacteur · %d s" % ceili(A.turbine_left()),
			"done": func(): return A.turbine >= 2, "say": "tenir", "re": func(): return "", "at": A.turbine_at},
		# ---- Q3 · La maison du docteur
		{"act": 3, "t": "Sortir dans la ville par le grand portail",
			"obj": func(): return "Sortir dans la ville par le grand portail",
			"done": func(): return A.city_seen, "say": "portail", "re": func(): return "r_portail", "at": A.portal_at},
		{"act": 3, "t": "Entrer dans la maison du docteur Valcourt",
			"obj": func(): return "Entrer dans la maison du docteur Valcourt (repère sur la carte)",
			"done": func(): return C.house_in or C.vaccine > 0, "say": "ville", "re": func(): return "r_maison", "at": C.house_at},
		{"act": 3, "t": "Prendre le vaccin dans la glacière médicale du bureau",
			"obj": func(): return "Prendre le vaccin dans la glacière médicale du bureau",
			"done": func(): return C.vaccine > 0, "say": "maison", "re": func(): return "r_glaciere", "at": C.cooler_at},
		# ---- Q4 · La pharmacie
		{"act": 4, "t": "Trouver le pharmacien (blouse blanche) : il a la clé de la réserve",
			"obj": func(): return "Ramasser la clé de la réserve" if X.key == 2 else "Trouver le pharmacien en blouse blanche · il a la clé de la réserve",
			"done": func(): return X.key >= 3 or X.stab >= 1, "say": "pharmacie", "re": func(): return "r_pharmacien", "at": X.pharmacist_at},
		{"act": 4, "t": "Ouvrir la réserve de la pharmacie et prendre le stabilisant",
			"obj": func(): return "Ouvrir la réserve de la pharmacie · prendre le stabilisant",
			"done": func(): return X.stab >= 1, "say": "cle", "re": func(): return "r_reserve", "at": X.reserve_at},
		# ---- Q5 · L'hôpital
		{"act": 5, "t": "Entrer dans l'hôpital par le quai de livraison et rejoindre le labo de recherche",
			"obj": func(): return "Rejoindre le labo de recherche de l'hôpital · par le quai de livraison",
			"done": func(): return X.stab >= 1 and (X.lab_seen or X.machine >= 1), "say": "hopital", "re": func(): return "r_hopital", "at": X.hospital_at},
		{"act": 5, "t": "Mettre la dose et le stabilisant dans la machine de synthèse",
			"obj": func(): return "Lancer la machine de synthèse · la dose et le stabilisant",
			"done": func(): return X.machine >= 1, "say": "machine", "re": func(): return "r_machine", "at": X.machine_at},
		{"act": 5, "t": "Tenir 90 secondes pendant que la machine finit le vaccin",
			"obj": X.machine_obj,
			"done": func(): return X.machine >= 2, "say": "tenir_machine", "re": func(): return "", "at": X.machine_at},
		{"act": 5, "t": "Prendre le vaccin fini dans la machine",
			"obj": func(): return "Prendre le vaccin fini dans la machine",
			"done": func(): return X.machine >= 3, "say": "machine_finie", "re": func(): return "r_machine_finie", "at": X.machine_at},
		# ---- Q6 · Le commissariat
		{"act": 6, "t": "Prendre le plan des égouts et la clé de la plaque au commissariat",
			"obj": func(): return "Commissariat · prendre le plan des égouts et la clé de la plaque",
			"done": func(): return X.plan and X.fini(), "say": "commissariat", "re": func(): return "r_commissariat", "at": X.plan_at},
		# ---- Q7 · Le souterrain
		{"act": 7, "t": "Descendre dans les égouts par la plaque devant le commissariat",
			"obj": func(): return "Descendre dans les égouts · plaque devant le commissariat",
			"done": func(): return X.sous >= 1 and X.plan and X.fini(), "say": "egouts", "re": func(): return "r_egouts", "at": X.manhole_at},
		{"act": 7, "t": "Suivre le collecteur jusqu'au mur effondré de la station de métro",
			"obj": func(): return "Suivre le collecteur jusqu'à la station de métro",
			"done": func(): return X.sous >= 2 and X.plan and X.fini(), "say": "sous", "re": func(): return "r_sous", "at": X.metro_at},
		{"act": 7, "t": "Traverser le métro et remonter derrière le barrage",
			"obj": func(): return "Traverser la station · le seul escalier ouvert remonte derrière le barrage",
			"done": func(): return X.sous >= 3 and X.fini(), "say": "metro", "re": func(): return "r_metro", "at": X.stairs_at},
		# ---- Q8 · Le camp et le Colosse
		{"act": 8, "t": "Libérer Élise, enfermée à l'infirmerie du camp",
			"obj": func(): return "Libérer Élise · la radio du camp médical déverrouille l'infirmerie",
			"done": func(): return G.equipe.elise > 0, "say": "camp", "re": func(): return "camp",
			"at": func(): return Vector2(G.refuges.at("camp").p.x, G.refuges.at("camp").p.z)},
		{"act": 8, "t": "Remettre la mallette dans le sas de dépôt",
			"obj": func(): return "Remettre la mallette dans le sas de dépôt du camp",
			"done": func(): return C.vaccine >= 2, "say": "r_depot", "re": func(): return "r_depot", "at": C.depot_at},
		{"act": 8, "t": "Sortir du piège de Roussel",
			"obj": func(): return "Roussel t'a piégé · trouver l'issue de secours du sas",
			"done": func(): return C.vaccine >= 2 and G.cendres.sortie, "say": "", "re": func(): return "", "at": func(): return G.cendres.DEPOT},
		{"act": 8, "t": "Abattre le Colosse et les derniers zombies",
			"obj": _final_obj,
			"done": func(): return C.final >= 2, "say": "colosse", "re": func(): return "r_colosse", "at": C.boss_at},
		# ---- la vraie fin : l'extraction (étape 13, extraction.gd)
		{"act": 8, "t": "Rejoindre la zone d'atterrissage (fumée verte)",
			"obj": func(): return "Rejoindre la zone d'atterrissage · fumée verte, après les tentes du camp",
			"done": func(): return G.extraction.st >= 2, "say": "victoire", "re": func(): return "r_lz", "at": func(): return G.extraction.lz_at()},
		{"act": 8, "t": "Tenir la zone jusqu'à ce que l'hélicoptère se pose",
			"obj": func(): return G.extraction.hold_obj(),
			"done": func(): return G.extraction.st >= 3, "say": "lz", "re": func(): return "", "at": func(): return G.extraction.lz_at()},
		{"act": 8, "t": "Monter dans l'hélicoptère",
			"obj": func(): return "Monter dans l'hélicoptère · porte de côté",
			"done": func(): return G.extraction.st >= 4, "say": "helico_pose", "re": func(): return "helico_pose", "at": func(): return G.extraction.door_at()},
		{"act": 8, "t": "Zone libérée",
			"obj": func(): return "ZONE LIBÉRÉE · VICTOIRE",
			"done": func(): return false, "say": "", "re": func(): return "", "at": func(): return null},
	]

## Quête 8 : le Colosse d'abord, puis le compte des derniers zombies.
func _final_obj() -> String:
	var C = G.campagne
	var n: int = C.final_left + G.director.alive_count() - (1 if C.boss_alive() else 0)
	if C.boss_alive() or C.boss_t > 0.0:
		return "Abattre le Colosse" + (" · encore %d zombies ensuite" % n if n > 0 else "")
	return "Abattre les derniers zombies · %d" % n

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
	hurt_cd = 0.0; menace_said = false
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

func speaker() -> String:
	if last_id == "": return "ROUSSEL"
	return lines[last_id].who

func subtitle() -> String:
	if sub_left <= 0.0 or last_id == "": return ""
	return lines[last_id].txt

func _process(delta: float) -> void:
	if G.main and G.main.ready_done:
		tick(G.main.fixed_dt if G.main.fixed_dt > 0.0 else minf(delta, 0.05))

func tick(dt: float) -> void:
	var paused: bool = G.mode == "pause" and not from_pause
	player.stream_paused = paused
	if G.mode != "play" and G.mode != "pause" and G.mode != "etabli":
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
		if not first and steps[c].act > steps[cur].act and G.director:
			G.director.calm(45.0)          # quête finie : un moment de calme
		cur = c; cur_t = 0.0; remind_t = RAPPEL_1
		if not first:
			G.hud.new_objective()
			G.say("NOUVEAU MESSAGE À L'INTERPHONE", Color("#8f8670"))     # H7 : plus de sauvegarde ici (refuges.gd)
	cur_t += dt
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

## Un petit mot quand on ramasse une pièce (pas la dernière : la nouvelle étape le dit déjà).
func event(id: String) -> void:
	if playing == "" and queue.is_empty():
		say(id)
