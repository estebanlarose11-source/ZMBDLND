extends "res://scripts/caches.gd"
## Les armes qu'on trouve à l'aéroport : posées en vue (Satellite, fret, poste de sûreté, hôtel), jamais enfermées.
var M: AeroMonde
func build() -> void: pass
## Une arme posée en (x, y, z) sur le sol ou un meuble.
func poser(cle: String, arme: String, p: Vector3, yaw := 0.0, n: AeroNiveau = null) -> void:
	var e := _add(cle, arme, p, yaw, true)
	e.niv = n if n else M.dehors
func reset() -> void:
	for i in range(guns.size() - 1, -1, -1):
		var e: Dictionary = guns[i]
		if e.key == "pose": e.node.queue_free(); guns.remove_at(i); continue
		e.taken = false; e.node.visible = true; _fresh(e)
func interact() -> Variant:
	var P = G.player
	var best = null
	var bd := 1.5
	for e in guns:
		if e.taken or not e.shown or e.get("niv", AeroNiveau.actuel) != AeroNiveau.actuel: continue
		var d := Vector2(P.x, P.z).distance_to(Vector2(e.p.x, e.p.z))
		if d < bd: bd = d; best = e
	if best == null: return null
	var w: Dictionary = G.WEAPONS[best.id]
	var at: int = G.weapons.replaced(best.id)
	var plein: bool = at >= 0 and P.guns[at].id != best.id
	var k: String = G.shop.key()
	var cur: String = G.WEAPONS[P.guns[at].id].name if plein else ""
	return {"text": func(): return k + "  Prendre · " + w.name + ((" [color=#a8a090]· pose le %s[/color]" % cur) if plein else ""), "use": take.bind(best)}
