extends "res://scripts/melee.gd"
## Les armes de corps à corps de l'aéroport : hache des pompiers, club, batte, pied-de-biche… posées aux repères (AeroHistoire).
func build() -> void:
	var ga: Array = G.fouille.spots
	G.fouille.spots = []
	super()
	for e in ramasses: e.node.queue_free()
	ramasses.clear()
	G.fouille.spots = ga
	_liste()
func poser_aero(id: String, a: String, p: Vector3, ry := 0.0) -> void:
	_poser(id, a, p, ry, false); _liste()
