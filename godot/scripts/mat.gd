class_name Mat
extends RefCounted
## La bibliothèque des matières : une matière par surface (assets/materiaux/<nom>.tres), décrite dans data/materiaux.json
## et fabriquée par tools/materiaux.gd. Les scripts demandent une matière par son nom (Mat.of("batiments_pharma_ext")),
## ils n'en créent pas. Chaque copie du jeu partage la même matière (changer une matière la change partout).

const DIR := "res://assets/materiaux/"
static var _d := {}
static var _m := {}
static var missing: Array[String] = []

static func data() -> Dictionary:
	if _d.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/materiaux.json"))
		_d = j if j is Dictionary else {}
	return _d

static func info(n: String) -> Dictionary:
	return data().get(n, {})

static func names(prefix := "") -> Array:
	return data().keys().filter(func(k): return k.begins_with(prefix))

static func file(n: String) -> String:
	return DIR + n + ".tres"

## La matière de cette surface ; une matière grise (et un message) si elle manque, pour que le jeu tourne quand même.
static func of(n: String) -> Material:
	if not _m.has(n):
		var p := file(n)
		if ResourceLoader.exists(p):
			_m[n] = load(p)
		else:
			if not missing.has(n): missing.append(n)
			push_error("matière absente « %s » : lancer tools/materiaux.gd" % n)
			_m[n] = load(DIR + "manquante.tres")
	return _m[n]
