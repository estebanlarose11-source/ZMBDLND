extends "res://scripts/craft.gd"
## Pas d'établi à l'aéroport : aucune pièce à trouver.
func _candidates() -> void: pass
func _build_bench() -> void: pass
func interact() -> Variant: return null
func tick(_dt: float, _t: float) -> void: pass
func reset() -> void:
	made.clear()
	for p in it: it[p].st = "cachee"; it[p].m.visible = false; it[p].at = Vector3(0, -90, 0)
