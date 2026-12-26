extends Node
## État partagé : les données du jeu (data/game.json, fabriqué par tools/prepare.mjs à partir du jeu web), la partie
## en cours, les réglages du joueur et les événements (signaux) que les modules s'envoient.

signal hit(z, head: bool, how: String)
signal kill(z, head: bool, how: String)
signal points(n: int)
signal message(text: String, color: Color)
signal spike(amount: float, reason: String)
signal zone_enter(z: String)
signal zone_opened(z: String)
signal gun_taken(id: String)
signal player_hurt(z)
signal player_dead

## Numéro de la version PC (+1 à chaque installateur mis en ligne dans telechargement/, avec version.json).
const BUILD := 23
const BUILD_DATE := "25 décembre 2026"
const UPDATE_URL := "https://raw.githubusercontent.com/estebanlarose11-source/ZMBDLND/main/telechargement/version.json"

var D: Dictionary                     # données brutes
var WEAPONS: Dictionary
var MODES: Dictionary
var THREAT: Dictionary
var POINTS: Dictionary

# ------------------------------------------------------------------ la partie
var mode := "title"                   # title | play | pause | dead | over | view
var diff := "normal"
var demo := false
var time := 0.0
var kills := 0
var heads := 0
var guns_got: Array = []
var zone := ""
var win := false
var zombies: Array = []
var shot_t := -99.0                   # dernier tir (la horde l'entend)
## mode Démo / test : invincible, sans zombies, pièces repérées
var cheat := {"god": false, "noz": false, "see": false}

# ------------------------------------------------------------------ liens entre modules (posés par main.gd)
var main: Node3D
var level: Node3D
var player: Node3D
var weapons: Node3D
var hud: CanvasLayer
var fx: Node3D
var director: Node
var shop: Node
var sac: Node3D                       # H4 : le sac de 6 × 4 cases (sac.gd)
var bless: Node                       # H6 : blessures localisées (blessures.gd)
var refuges: Node3D                   # H7 : les refuges, seuls endroits où l'on sauvegarde (refuges.gd)
var troc: Node                        # H2 : le troc, plus de Z-Dollars (troc.gd)
var acces: Node                       # H1 : badges, digicodes, pied-de-biche, pince (acces.gd)
var quest: Node
var club
var melee: Node3D                     # armes de corps à corps, démembrement (melee.gd)
var caches: Node3D                    # H3 : armes au sol, caches de l'armée (caches.gd)
var loot: Node3D                      # munitions et trousses lâchées par les zombies (loot.gd)
var peur: Node                        # apparitions préparées pendant les accalmies (peur.gd)
var speciaux: Node3D
var extraction: Node3D                  # zombies spéciaux : hurleur, gonflé, rampant (speciaux.gd)
var act2: Node3D
var batiments: Node3D                 # bâtiments où l'on entre : pharmacie, commissariat… (batiments.gd, étape 14 bis)
var souterrain: Node3D                # étape 14 bis e : égouts et métro (souterrain.gd)
var quetes: Node3D                    # étape 14 bis f : quêtes 4 à 8, objets à trouver, machine du labo (quetes.gd)
var campagne: Node3D                  # quêtes 3 à 5 : maison du docteur, vaccin, camp médical, le Colosse (campagne.gd)
var craft: Node                       # pièces de craft et établi (craft.gd)
var voix: Node                        # réactions de Julien et conversations (voix_jeu.gd)
var equipe: Node3D                    # Camille, Marc, Inès, Sami, Élise (equipe.gd)
var vitres: Node3D                    # les vitres qui se cassent (vitres.gd)
var cine: Node3D                      # cinématiques (cine.gd)
var cendres: Node                     # l'histoire : Opération Cendres (cendres.gd)
var sauve: Node                       # sauvegarde de la partie (sauvegarde.gd)
var reseau: Node                      # à deux PC en réseau local (reseau.gd)
var bricole: Node                     # les 8 armes bricolées : modèles et effets (bricole.gd)
var bruit: Node3D                     # étape 20 : objets à lancer, alarmes de voiture (bruit.gd)
var recit: Node3D                     # étape 22 : scènes figées (recit.gd)
var inter: Node3D                     # E1 : bornes d'interphone (message de l'étape et plan de zone, interphones.gd)
var docs: Node3D                      # étape 22 : documents, dictaphones, écritures (documents.gd)
var vivant: Node3D                    # étape 24 : corbeaux, papiers au vent, hélicoptère au loin, haut-parleur (vivant.gd)
var mains: Node3D                     # les mains de Julien sans arme (mains.gd)
var zmbd: CanvasLayer                 # le ZMBD MENU (zmbd.gd)
var bowling: Node3D                   # le bowling de la rue des Tilleuls (bowling.gd)
var boites: Node3D                    # les boîtes mystères (boites.gd)
var esprits: Node3D                   # la planche du grenier et ce qui en sort (esprits.gd)
var barricades: Node3D                # H12 : les portes barricadées (barricades.gd)
var fouille: Node3D                   # étape 21 : meubles et corps qu'on fouille (fouille.gd)
var radio: Node
var world_env: WorldEnvironment
var camera: Camera3D
var inp: Node
var flux: Node
var mesure := ""                     # F3 : ce qui prend du temps (main.gd, _fluidite)

# ------------------------------------------------------------------ réglages (user://reglages.cfg)
var settings := {
	"sens_mouse": 1.0, "sens_pad": 1.0, "invert": false, "vol": 0.85, "music": 0.6, "bright": 1.0,
	"quality": 2, "fullscreen": true, "fov": 75.0, "mode": "normal",
	"flou": 0.6, "bouge": 1.0, "vue_voit": 1,      # flou de mouvement, arme qui vit en visant, voiturette vue de derrière (1) ou du siège (0)
	"cran": {},                                   # taille de calcul trouvée par la fluidité automatique (main.gd)
	"auto": true, "reglage_v": 0,                 # fluidité automatique ; qualité choisie d'après la carte graphique
	"subs": 1.0,                                  # taille des sous-titres (étape 14)
	"pseudo": "", "duo_ip": "",                   # à deux : son nom, la dernière adresse tapée
	"keys": {},                                   # touches changées par le joueur (action → touche physique)
}
## Touches du clavier qu'on peut changer (étape 14) : action → [nom affiché, touche physique par défaut]. Ce sont des
## touches physiques : la place de la touche compte, pas la lettre (ZQSD en AZERTY = WASD en QWERTY).
const KEYS := {
	"avancer": ["Avancer", KEY_W], "reculer": ["Reculer", KEY_S], "gauche": ["Aller à gauche", KEY_A],
	"droite": ["Aller à droite", KEY_D], "sauter": ["Sauter", KEY_SPACE], "courir": ["Courir", KEY_SHIFT],
	"utiliser": ["Utiliser, acheter", KEY_E], "recharger": ["Recharger", KEY_R], "couteau": ["Couteau", KEY_V],
	"soin": ["Trousse de soin", KEY_H], "lampe": ["Lampe torche", KEY_L],
	"lancer": ["Lancer (bouteille, brique)", KEY_G], "secouer": ["Secouer la lampe", KEY_T],
	"inventaire": ["Sac (inventaire)", KEY_TAB], "ordre": ["Ordre aux compagnons", KEY_N], "journal": ["Journal des quêtes", KEY_J], "menu": ["ZMBD menu", KEY_F1],
}
## Records par mode (user://records.cfg) : meilleur score, meilleur temps de victoire (0 = pas encore gagné).
var records := {}
var cheated := false                          # une triche a servi pendant la partie : pas de record

## Les boutons de la souris aussi peuvent servir de touche (les deux du côté, la molette) : SOURIS + leur numéro.
const SOURIS := 1 << 28
func touche(k: int) -> bool:
	if k >= SOURIS: return Input.is_mouse_button_pressed((k - SOURIS) as MouseButton)
	return Input.is_physical_key_pressed(k as Key)

func key_of(action: String) -> Key:
	return int(settings.keys.get(action, KEYS[action][1])) as Key

## Le nom de la touche tel qu'il est écrit dessus (selon la disposition du clavier : Z en AZERTY pour W).
func key_name(action: String) -> String:
	var k := key_of(action)
	if k >= SOURIS:
		var b := int(k) - SOURIS
		return "CLIC MOLETTE" if b == MOUSE_BUTTON_MIDDLE else "SOURIS CÔTÉ %d" % (b - MOUSE_BUTTON_XBUTTON1 + 1)
	var lab := KEY_NONE
	if DisplayServer.get_name() != "headless":   # le mode sans écran ne connaît pas la disposition du clavier
		lab = DisplayServer.keyboard_get_label_from_physical(k)
	var n := OS.get_keycode_string(lab if lab != KEY_NONE else k)
	match n:
		"Space": return "Espace"
		"Shift": return "Maj"
		"Ctrl": return "Ctrl"
		"Alt": return "Alt"
		"Tab": return "Tab"
	return n.to_upper()

## Score de la partie : zombies, têtes, et à la victoire un bonus (plus fort en Compliqué) et un bonus de rapidité.
func score() -> int:
	var s := kills * 10 + heads * 15
	if win:
		var hard := diff != "normal"
		s += int(5000 * (1.6 if hard else 1.0)) + maxi(0, int((5400.0 - time) * 2.0))
	return s

func load_records() -> void:
	var c := ConfigFile.new()
	if c.load("user://records.cfg") == OK:
		for k in c.get_sections():
			records[k] = {"score": int(c.get_value(k, "score", 0)), "time": float(c.get_value(k, "time", 0.0))}

## Fin de partie : met à jour le record du mode. Renvoie {score, new_score, new_time, ok} (ok = record possible).
## Change de chapitre : le jeu se ferme et se rouvre aussitôt sur l'autre. Repartir de zéro rend toute la mémoire (celle de la
## carte graphique surtout : 4 Go, un chapitre y tient, pas deux).
func ouvrir_chapitre(n: int) -> void:
	if reseau: reseau.quitter()
	save_settings()
	if hud: hud.show_screen("load")
	var f := FileAccess.open("user://chapitre.txt", FileAccess.WRITE)          # la prochaine fois, le jeu s'ouvre là
	if f: f.store_string(str(n)); f.close()
	OS.set_restart_on_exit(true, args_chapitre(n))
	get_tree().quit()

## Le chapitre à ouvrir : celui demandé (menu, raccourci « chapitre 2 »), sinon le dernier joué. Les essais : toujours le 1.
func chapitre_voulu() -> int:
	var a := OS.get_cmdline_user_args()
	for u in a: if u.begins_with("--chapitre="): return int(u.substr(11))
	for u in a: if not u.begins_with("--quality="): return 1
	if FileAccess.file_exists("user://chapitre2_en_cours.txt"): return 1          # la dernière fois, il ne s'est pas ouvert jusqu'au bout
	return 2 if FileAccess.get_file_as_string("user://chapitre.txt").strip_edges() == "2" else 1

## Pendant que le chapitre 2 se charge, un petit fichier le dit : si le jeu s'arrête là, il se rouvre ensuite sur le chapitre 1.
func chapitre2_en_cours(oui: bool) -> void:
	if not oui: DirAccess.remove_absolute("user://chapitre2_en_cours.txt"); return
	var f := FileAccess.open("user://chapitre2_en_cours.txt", FileAccess.WRITE)
	if f: f.store_string("1")

func args_chapitre(n: int) -> PackedStringArray:
	var a := PackedStringArray()
	if RenderingServer.get_current_rendering_method() == "gl_compatibility": a.append_array(["--rendering-method", "gl_compatibility"])
	if not OS.has_feature("template"): a.append_array(["--path", ProjectSettings.globalize_path("res://")])
	a.append("--")
	for u in OS.get_cmdline_user_args(): if not u.begins_with("--chapitre="): a.append(u)
	a.append("--chapitre=%d" % n)
	return a

## Les records du chapitre 2 ne se mélangent pas à ceux du chapitre 1.
func cle_record() -> String: return diff if hud == null or hud.chapitre.n == 1 else "%s_c%d" % [diff, hud.chapitre.n]

func end_records() -> Dictionary:
	var sc := score()
	var any_cheat := cheated
	for k in cheat:
		if cheat[k]: any_cheat = true
	var out := {"score": sc, "new_score": false, "new_time": false, "ok": not demo and not any_cheat}
	if not out.ok: return out
	var r: Dictionary = records.get(cle_record(), {"score": 0, "time": 0.0})
	if sc > int(r.score): r.score = sc; out.new_score = true
	if win and (float(r.time) <= 0.0 or time < float(r.time)): r.time = time; out.new_time = true
	records[cle_record()] = r
	var c := ConfigFile.new()
	for k in records:
		c.set_value(k, "score", records[k].score); c.set_value(k, "time", records[k].time)
	c.save("user://records.cfg")
	return out
const QUALITY_NAMES := ["BASSE", "MOYENNE", "HAUTE", "ULTRA"]
const ITEMS_2026 := {"fusible": ["Le fusible haute tension", "fusible HT"], "lampe": ["La carte de commande", "carte"],
	"bobine": ["La batterie de secours", "batterie"]}

func _ready() -> void:
	var f := FileAccess.open("res://data/game.json", FileAccess.READ)
	D = JSON.parse_string(f.get_as_text())
	# armes de 2026 (data/armes.json) à la place de celles de 1944
	var a = JSON.parse_string(FileAccess.get_file_as_string("res://data/armes.json"))
	D.WEAPONS = a.WEAPONS
	D.START_WEAPON = a.START_WEAPON
	# refonte H1 : plus de postes d'achat d'armes ni de distributeurs de sérums (data/game.json vient du jeu web)
	D.STATIONS = []
	D.SERUMS = []
	D.OBSTACLES = D.OBSTACLES.filter(func(o): return o.kind != "serum" and o.kind != "box")   # H3 : plus de caisse mystère
	D.OBSTACLES.append({"r": [38, -68, 40, -67], "h": 0.6, "kind": "cache"})   # à sa place, la cache de l'armée (caches.gd)
	# les 3 pièces du secteur C en 2026 (le jeu web garde ses pièces de 1944) : nom, nom court du HUD
	for it in D.ITEMS:
		if ITEMS_2026.has(it.id):
			it.name = ITEMS_2026[it.id][0]
			it["short"] = ITEMS_2026[it.id][1]
	WEAPONS = D.WEAPONS
	MODES = D.MODES
	THREAT = D.THREAT
	POINTS = D.POINTS
	_lire_reglages()
	load_settings()
	load_records()

## Les réglages du chapitre (data/reglages.json) ; un reglages.json posé à côté du jeu passe devant, nombre par nombre.
var R := {}
func _lire_reglages() -> void:
	R = JSON.parse_string(FileAccess.get_file_as_string("res://data/reglages.json"))
	var p := OS.get_executable_path().get_base_dir().path_join("reglages.json")
	if not OS.has_feature("editor") and FileAccess.file_exists(p):
		var d = JSON.parse_string(FileAccess.get_file_as_string(p))
		if d is Dictionary: _fondre(R, d)

func _fondre(a: Dictionary, b: Dictionary) -> void:
	for k in b:
		if not a.has(k): continue
		if a[k] is Dictionary and b[k] is Dictionary: _fondre(a[k], b[k])
		elif typeof(a[k]) == typeof(b[k]) and (not a[k] is Array or a[k].size() == b[k].size()): a[k] = b[k]

## Un réglage : reg("lampe", "force") ; s'il dépend de la difficulté, celui de la partie en cours.
func reg(f: String, k: String) -> Variant:
	var v = R[f][k]
	return v.get(diff, v.normal) if v is Dictionary else v

## Les moments où il faut tenir : la turbine, la machine de synthèse, la zone d'évacuation, la dernière bataille.
func on_tient() -> bool:
	return act2 != null and act2.turbine == 1 or quetes != null and quetes.machine == 1 or extraction != null and extraction.st == 2 or director != null and director.final

func load_settings() -> void:
	var c := ConfigFile.new()
	if c.load("user://reglages.cfg") == OK:
		for k in settings:
			settings[k] = c.get_value("reglages", k, settings[k])

	if int(settings.reglage_v) < 2:                       # une fois : la qualité qui va avec la carte graphique
		settings.reglage_v = 2
		settings.quality = qualite_conseillee(RenderingServer.get_video_adapter_name())

## BASSE : puce graphique du processeur ; MOYENNE : GTX 9xx, 10xx, 16xx, RX 4xx / 5xx… ; HAUTE : au-dessus.
static func qualite_conseillee(nom: String) -> int:
	var n := nom.to_upper()
	for k in ["RTX 30", "RTX 40", "RTX 50", "RTX 2070", "RTX 2080", "GTX 1080", "RX 67", "RX 68", "RX 69", "RX 77", "RX 78", "RX 79", "RX 90"]:
		if n.contains(k) and not n.contains("3050"): return 2
	for k in ["UHD", "IRIS", "HD GRAPHICS", "RADEON(TM) GRAPHICS", "VEGA", "GT 7", "GT 10", "LLVMPIPE"]:
		if n.contains(k) and not n.contains("RX VEGA"): return 0
	return 1

var q_imposee := -1            # « PC léger » impose sa qualité sans changer celle qu'on a choisie
func save_settings() -> void:
	var c := ConfigFile.new()
	for k in settings:
		c.set_value("reglages", k, q_imposee if k == "quality" and q_imposee >= 0 else settings[k])
	c.save("user://reglages.cfg")

## Le Z-Dollar (demande du propriétaire du 15 décembre 2026, à la place des points) : un Z barré, écrit après le
## montant comme en français (« 1 250 Ƶ »). Bebas Neue n'a pas ce signe : il vient d'Inter (repli de Paint.font).
const ZD := "\u01b5"

static func num(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "\u202f" + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out

static func money(n: int) -> String:
	return num(n) + "\u202f" + ZD

func md() -> Dictionary:
	return MODES[diff]

func t_on(k: String) -> bool:
	return cheat.get(k, false)

## Le ZMBD MENU : un interrupteur, un nombre (1 = normal).
func za(k: String) -> bool: return zmbd != null and zmbd.a(k)
func zn(k: String) -> float: return zmbd.n(k) if zmbd != null else 1.0

func say(text: String, color := Color("#e8e0c0")) -> void:
	message.emit(text, color)

# ------------------------------------------------------------------ petits outils
static func damp(a: float, b: float, k: float, dt: float) -> float:
	return lerpf(a, b, 1.0 - exp(-k * dt))

static func rnd(a: float, b: float) -> float:
	return randf_range(a, b)

static func smooth(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

static func ang_diff(a: float, b: float) -> float:
	return wrapf(b - a, -PI, PI)

static func fmt_time(s: float) -> String:
	var m := int(s / 60.0)
	return "%d:%02d" % [m, int(s) % 60]

func arr3(a) -> Vector3:
	return Vector3(a[0], a[1], a[2])

# ------------------------------------------------------------------ étape 20 : le bruit compte
## Un bruit en pos, entendu jusqu'à rng mètres de marche (les murs et les portes fermées l'arrêtent, les couloirs le
## portent : Grid.sound_field). kind :
##   « tir »    : coup de feu, explosion (la horde derrière le grillage et les endormis l'entendent aussi) ;
##   « pas »    : les pas du joueur ;
##   « leurre » : bouteille, brique, alarme de voiture (même ceux qui chassent sans voir le joueur vont voir) ;
##   « cri »    : un zombie qui a vu le joueur, le hurleur (les voisins viennent voir).
var noises: Array = []                # les derniers bruits (essai --only=bruit)
var _nz := {}                         # dernier champ calculé par sorte : pas de recalcul à chaque balle d'une rafale
var _nz_spike := -99.0
func noise(pos: Vector3, rng: float, kind := "tir", recu := false) -> void:
	if rng <= 0.0: return
	if reseau and not recu: reseau.bruit(pos, rng, kind)        # à deux : l'autre PC l'entend aussi
	if kind == "tir" and (not recu or Vector2(pos.x - player.x, pos.z - player.z).length() < 45.0): shot_t = time
	var cle := kind + ("@" if recu else "")
	var last = _nz.get(cle)
	var f: Dictionary
	if last != null and time - last.t < 0.5 and last.r >= rng and Vector2(last.p.x - pos.x, last.p.z - pos.z).length() < 1.5:
		f = last.f
	else:
		f = Grid.sound_field(pos.x, pos.z, rng)
		_nz[cle] = {"t": time, "p": pos, "r": rng, "f": f}
	noises.append({"t": time, "p": pos, "r": rng, "k": kind})
	if noises.size() > 24: noises.pop_front()
	# un gros bruit fait un peu monter la menace (pas plus d'une fois toutes les 4 s)
	if rng >= 25.0 and not recu and director and mode == "play" and time - _nz_spike > 4.0:
		_nz_spike = time
		director.bump(0.3 if kind == "tir" else 0.7)
	var r10 := int(rng * 10.0)
	for zb in zombies:
		if zb.dead or zb.state == "rise": continue
		var c: int = Grid.cell_at(zb.x, zb.z)
		var d: int = f.get(c, -1)
		if d < 0:
			# collé contre un obstacle (sa case n'est pas du sol) : la case libre voisine
			for o in [1, -1, Grid.NX, -Grid.NX]:
				var dn: int = f.get(c + o, -1)
				if dn >= 0 and (d < 0 or dn + 10 < d): d = dn + 10
		if d < 0 or d > r10: continue
		zb.hear(pos, d / 10.0, rng, kind, f)
