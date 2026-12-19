extends Node
## Les portes du complexe et leurs zones (G.shop : le nom vient de l'ancienne boutique, gardé parce que toute la carte
## lit zone_open). Refonte H1 et H2 : plus d'argent ni de postes d'achat ; acces.gd dit comment chaque porte s'ouvre.
## Même comportement que src/game/shop.js.

var zones := {}
var P

func _ready() -> void:
	P = G.player

func zone_open(z: String) -> bool:
	return zones.get(z, false)

static func key() -> String:
	if G.inp.dev == "pad":
		return "[bgcolor=#2f7fd6][color=#ffffff][b] X [/b][/color][/bgcolor]"
	return "[bgcolor=#e8e0c8][color=#101010][b] %s [/b][/color][/bgcolor]" % G.key_name("utiliser")

const NO := "[color=#ff7060]"
const EM := "[color=#ffd84a]"

# ------------------------------------------------------------------ portes
func open_door(d: Dictionary) -> void:
	d.open = true; d.anim = 0.0
	Grid.open_door_cells(d); Grid.invalidate_nav()
	if d.get("zones") != null:
		for z in d.zones:
			if not zones.get(z, false):
				zones[z] = true
				G.zone_opened.emit(z)
	for s in [1, -1]:
		d["led%d" % s].material_override = G.level.tube_mat(Color("#30ff60"), 4.0)
	Sfx.play3d("door", Vector3(d.mesh.center.x, 1.5, d.mesh.center.y), 2.0)
	G.director.spike(1.2, "porte")

func reset() -> void:
	zones = {}
	for k in G.D.ZONES:
		zones[k] = k == "sas"
	for d in G.D.DOORS:
		if not d.open: continue
		d.open = false; d.anim = 0.0; Grid.close_door_cells(d)
		d.mesh.slab.visible = true; d.mesh.slab.position.y = d.h / 2.0
		for s in [1, -1]:
			d["led%d" % s].material_override = G.level.tube_mat(Color("#ffb020"), 4.0)
	Grid.invalidate_nav()

## Ce qu'on peut utiliser devant soi : {text: Callable → BBCode, use: Callable} ou null.
func near_interact() -> Variant:
	for d in G.D.DOORS:
		if d.open or (d.get("secret", false) and not d.shown): continue
		var c: Vector2 = d.mesh.center
		var half: float = d.mesh.width / 2.0 + 0.6
		var along: float = absf(P.x - c.x) if d.mesh.along_x else absf(P.z - c.y)
		var across: float = absf(P.z - c.y) if d.mesh.along_x else absf(P.x - c.x)
		if along > half or across > 1.9: continue
		if d.get("locked", false):
			if d.get("portal", false):
				return {"text": func(): return NO + "Le portail s'ouvrira quand la turbine tournera[/color] · " + d.label,
					"use": func(): Sfx.play("deny", -6.0)}
			return {"text": func(): return NO + ("Sortie condamnée" if d.get("sealed", false) else "Accès verrouillé") + "[/color] · " + d.label,
				"use": func(): Sfx.play("deny", -6.0)}
		if d.get("needs_power", false) and G.quest.power < 2:
			return {"text": func(): return NO + "Pas de courant[/color] · " + d.label + " · rétablissez le courant d'abord",
				"use": func(): Sfx.play("deny", -6.0)}
		if G.acces.DOORS.has(d.id): return G.acces.door_it(d)
		return {"text": func(): return key() + "  Ouvrir · " + d.label, "use": open_door.bind(d)}
	return null
