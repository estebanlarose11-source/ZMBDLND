extends "res://scripts/zmbd.gd"
## Le menu ZMBD du mode démo, et juste après lui la voiturette : elle lit les commandes avant le joueur.
func commandes(I, dt: float) -> void:
	super(I, dt)
	G.main.commandes_aero(I, dt)
func _ville() -> void: pass
