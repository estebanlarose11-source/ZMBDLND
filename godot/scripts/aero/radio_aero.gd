extends "res://scripts/radio.gd"
## Les objectifs du chapitre 2 (AeroHistoire les mène) et ses répliques (data/aero.json).
const ACTES := ["", "CHAPITRE 2 · LE CRASH", "CHAPITRE 2 · LA ROUTE VERTE", "CHAPITRE 2 · LE SATELLITE", "CHAPITRE 2 · LE TERMINAL 2",
	"CHAPITRE 2 · L'HÔTEL LE ZÉNITH", "CHAPITRE 2 · LE SOUS-SOL", "CHAPITRE 2 · LA TOUR", "CHAPITRE 2 · L'ASSAUT", "CHAPITRE 2 · LA PISTE NORD", "CHAPITRE 2 · LE DERNIER AVION"]
func _init() -> void: QUESTS = ACTES
func _ready() -> void:
	super()
	for L in AeroHistoire.donnees().lignes:
		var p := "res://assets/radio/%s.ogg" % L.id
		lines[L.id] = {"txt": L.txt, "dur": float(L.dur), "who": L.who, "s": load(p) if ResourceLoader.exists(p) else null}
func _steps() -> Array:
	var l := []
	for i in AeroHistoire.ETAPES.size():
		var e: Array = AeroHistoire.ETAPES[i]
		l.append({"act": e[0], "t": e[1], "obj": func(): return G.main.histoire.objectif() if G.main.histoire and G.main.histoire.etape == i else AeroHistoire.ETAPES[i][1],
			"done": func(): return G.main.histoire != null and G.main.histoire.etape > i, "say": "", "re": func(): return "",
			"at": func(): return G.main.histoire.cible() if G.main.histoire else null})
	return l
func tick(dt: float) -> void:
	sub_left = maxf(0.0, sub_left - dt)
	if playing == "" and sub_left <= 0.3: Sfx.duck = move_toward(Sfx.duck, 0.0, dt * 2.0)
	if G.mode != "play": return
	var c := _current()
	if c != cur:
		var premier := cur < 0
		cur = c; cur_t = 0.0
		if not premier: G.hud.new_objective()
	cur_t += dt
	if playing == "" and not queue.is_empty(): _start(queue.pop_front())
