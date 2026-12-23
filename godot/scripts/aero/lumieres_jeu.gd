extends "res://scripts/level.gd"
## À la place du complexe : à l'aéroport, les lampes sont dans AeroLumieres. On garde ses matières et ses décalques.
func build() -> void:
	rng.seed = 4242
	make_materials()
func update_lights(_dt: float, _c: Vector3, _t: float) -> void: pass
func blackout(_p: Vector3, _r: float, _d: float) -> void: pass
func update_doors(_dt: float) -> void: pass
