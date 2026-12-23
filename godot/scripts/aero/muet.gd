extends Node3D
## Un module du chapitre 1 qui n'existe pas à l'aéroport : tout ce que le reste du jeu lui demande répond « rien » (pas de
## turbine, pas de Colosse, pas d'égouts…). Un seul fichier pour tous : chaque module y trouve ses noms.

# acte 2, campagne, bâtiments, quêtes
var city_seen := true
var turbine := 0
var outside := 0.0
var horde = null
var valves: Array = []
var alarm_cars: Array = []
var quartiers: Node = null
var boss = null
var boss_sorti := false
var boss_t := 0.0
var vaccine := 0
var house_in := false
var final := 0
var final_left := 0
var unlocked := {}
var _grp := {}
var machine := 0
var key := 0
var stab := 0
var sous := 0
var plan := false
var survivor = null
var pharmacist = null
# refuges, caches, accès, pièces du plan
var last := ""
var coffre: Array = []
var guns: Array = []
var DOORS := {}
var ITEMS := {}
var items := {}
var it := {}
var power := 2
var power_t := 0.0
var lit := 0
# extraction, barricades, cendres, interphones, récit, souterrain, esprits, bowling, club
var st := 0
var hold := 0.0
var hold_max := 1.0
var cabine = null
var portes: Array = []
var sortie := true
var DEPOT := Vector2.ZERO
var colosse := false
var bornes: Array = []
var scenes: Array = []
var root: Node3D = Node3D.new()
var under := false
var SOUS: Array = []
var chef = null
var pistes: Array = []
var bougies := false
var panel = null
var heli_t := 0.0
var hp_t := 0.0
var ghost = null
var cur := ""
var cur_t := 0.0
var cooldown := 0.0

func _init(n := "Muet") -> void: name = n
func _exit_tree() -> void:
	if is_instance_valid(root) and not root.is_inside_tree(): root.free()

func build() -> void: pass
func reset() -> void: pass
func tick(_a = 0.0, _b = 0.0) -> void: pass
func interact() -> Variant: return null
func state() -> Dictionary: return {}
func restore(_d = null) -> void: pass
func recu(_a = null, _b = null, _c = null) -> void: pass

func done_now() -> void: pass
func settings_changed() -> void: pass
func _ambience(_a = 0.0, _b = null, _c = "") -> void: pass
func _open_valve(_a = null) -> void: pass
func point_cache() -> Variant: return null
func inside() -> bool: return false
func boss_alive() -> bool: return false
func boss_rage() -> void: pass
func remettre() -> void: pass
func after_win(_dt = 0.0) -> bool: return false
func horde_wake(_a = null, _b = null, _c = null) -> void: pass
func open_lock(_a = null, _b = null) -> void: pass
func glass_up(_a = null) -> bool: return false
func give(_a = null, _b = null) -> void: pass
func bag() -> Array: return []
func fini() -> bool: return true
func _knock(_a = null) -> void: pass
func subtitle() -> String: return ""
func lull() -> void: pass
func start(_a = null, _b = null) -> void: pass
func at(_x = null) -> Variant: return null
func equiper(_a = null) -> void: pass
func deposer(_a = null) -> void: pass
func reprendre(_a = null) -> void: pass
func on_search(_a = null) -> void: pass
func has(_a = null) -> bool: return false
func from_spot(_a = null) -> String: return ""
func fill(t: String) -> String: return t
func _lit() -> void: pass
func door_it(_d = null) -> Variant: return null
func placed() -> int: return 0
func found() -> int: return 0
func power_now() -> void: pass
func give_items() -> void: pass
func open_secret_now() -> void: pass
func item_model(_id = "") -> Node3D: return Node3D.new()
func begin() -> void: pass
func skip() -> void: pass
func outro(_dt = 0.0) -> void: pass
func devant(_z = null) -> Variant: return null
func coup(_a = null, _b = null) -> void: pass
func commencer() -> void: G.main.start_game(G.settings.mode if G.MODES.has(G.settings.mode) else "normal", false)
func colosse_sorti() -> void: pass
func partage() -> Dictionary: return {}
func rattraper(_a = null) -> void: pass
func update_doors(_dt = 0.0) -> void: pass
