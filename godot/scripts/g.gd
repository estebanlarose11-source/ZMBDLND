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
signal box_roll

## Numéro de la version PC (+1 à chaque installateur mis en ligne dans telechargement/, avec version.json).
const BUILD := 6
const BUILD_DATE := "15 décembre 2026"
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
## mode Démo / test : Z-Dollars illimités, invincible, sans zombies, pièces repérées
var cheat := {"pts": false, "god": false, "noz": false, "see": false}

# ------------------------------------------------------------------ liens entre modules (posés par main.gd)
var main: Node3D
var level: Node3D
var player: Node3D
var weapons: Node3D
var hud: CanvasLayer
var fx: Node3D
var director: Node
var shop: Node
var quest: Node
var box: Node
var loot: Node3D                      # munitions et trousses lâchées par les zombies (loot.gd)
var peur: Node                        # apparitions préparées pendant les accalmies (peur.gd)
var speciaux: Node3D                  # zombies spéciaux : hurleur, gonflé, rampant (speciaux.gd)
var act2: Node3D
var campagne: Node3D                  # quêtes 3 à 5 : maison du docteur, vaccin, camp médical, le Colosse (campagne.gd)
var craft: Node                       # pièces de craft et établi (craft.gd)
var sauve: Node                       # sauvegarde de la partie (sauvegarde.gd)
var bricole: Node                     # les 8 armes bricolées : modèles et effets (bricole.gd)
var radio: Node
var world_env: WorldEnvironment
var camera: Camera3D
var inp: Node

# ------------------------------------------------------------------ réglages (user://reglages.cfg)
var settings := {
	"sens_mouse": 1.0, "sens_pad": 1.0, "invert": false, "vol": 0.85, "music": 0.6, "bright": 1.0,
	"quality": 2, "fullscreen": true, "fov": 75.0, "mode": "normal",
}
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
	D.BOX_POOL = a.BOX_POOL
	for s in D.STATIONS:
		s.gun = a.STATIONS.get(s.gun, s.gun)
	# les 3 pièces du secteur C en 2026 (le jeu web garde ses pièces de 1944) : nom, nom court du HUD
	for it in D.ITEMS:
		if ITEMS_2026.has(it.id):
			it.name = ITEMS_2026[it.id][0]
			it["short"] = ITEMS_2026[it.id][1]
	WEAPONS = D.WEAPONS
	MODES = D.MODES
	THREAT = D.THREAT
	POINTS = D.POINTS
	load_settings()

func load_settings() -> void:
	var c := ConfigFile.new()
	if c.load("user://reglages.cfg") == OK:
		for k in settings:
			settings[k] = c.get_value("reglages", k, settings[k])

func save_settings() -> void:
	var c := ConfigFile.new()
	for k in settings:
		c.set_value("reglages", k, settings[k])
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
