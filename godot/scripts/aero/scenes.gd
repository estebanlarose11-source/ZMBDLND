extends "res://scripts/cine.gd"
## Les scènes du chapitre 2.
var M: AeroMonde
var P2 := {}

func _ready() -> void:
	super()
	QUI["KERVEN"] = "kerven"; COUL["KERVEN"] = Color("#f0c890")
	COUL["SURVIVANT"] = Color("#c8d0b0"); COUL["SURVIVANTE"] = Color("#e0c0b0")

func _en(r: String, dyaw := PI) -> Dictionary:
	var q: Dictionary = M.reperes[r]
	return {"at": Vector2(q.x, q.z), "yaw": float(q.yaw) + dyaw}

func _scene(id: String) -> Dictionary:
	match id:
		"c2_ouverture":
			var S := _en("elise", 0.0)
			S.merge({"noir": true, "acteurs": {"julien": [-0.55, 0.35, 1.3, "inquiet", "accroupi"], "elise": [0.75, 0.55, -1.7, "triste", "accroupi"]}, "plans": [
				{"titre": "TROIS HEURES APRÈS BELLEVIGNE", "dur": 3.2, "noir": true}, {"ligne": "c2_vol1", "noir": true}, {"ligne": "c2_vol2", "noir": true},
				{"ligne": "c2_vol3", "noir": true, "son": "explosion", "queue": 1.6},
				{"cam": [v(9.5, 3.4, 11), v(7.5, 2.6, 9)], "vise": [v(-3, 1.6, -3), v(-2, 1.5, -2)], "fov": 50, "dur": 5.0, "titre": "AÉROPORT DU PONT AÉRIEN"},
				{"ligne": "c2_cr1", "sur": "julien", "pres": true}, {"ligne": "c2_cr2", "sur": "elise", "humeur": "peur", "pres": true},
				{"ligne": "c2_cr3", "sur": "julien", "humeur": "triste"}, {"ligne": "c2_cr4", "sur": "elise", "humeur": "triste", "pres": true},
				{"cam": [v(3.4, 1.5, 3.6), v(3.0, 1.4, 3.2)], "vise": [v(0, 0.95, 0.4), v(0, 1.0, 0.4)], "fov": 44, "ligne": "c2_cr5", "sur": "julien", "humeur": "dur"}]})
			return S
		"c2_lumiere":
			var q: Dictionary = M.reperes.vue_t2
			var lu: Vector3 = M.get_meta("lueur")
			var dx: float = lu.x - q.x; var dz: float = lu.z - q.z
			var d := sqrt(dx * dx + dz * dz)
			var y := (lu.y - float(q.y)) / d * 60.0
			return {"at": Vector2(q.x, q.z), "yaw": atan2(dx, dz), "acteurs": {"elise": [0.42, 0.2, 0.0, "inquiet"], "julien": [-0.45, -0.5, 0.0, "neutre"]}, "plans": [
				{"cam": [v(1.5, 1.75, -3.4), v(0.75, 1.7, -2.5)], "vise": [v(0, 1.5, 4), v(0, 1.62, 4)], "fov": 50, "ligne": "c2_lum1", "lum": 0.5, "queue": 0.4},
				{"sur": "julien", "ligne": "c2_lum2"},
				{"cam": [v(0.1, 1.72, 0.9), v(0.1, 1.72, 1.1)], "vise": [v(0, y, 60), v(0, y, 60)], "fov": 15, "ligne": "c2_lum3", "lum": 0.0, "queue": 0.6},
				{"sur": "julien", "ligne": "c2_lum4", "humeur": "inquiet"},
				{"sur": "elise", "ligne": "c2_lum5", "humeur": "sourire", "pres": true},
				{"cam": [v(0.0, 1.62, -2.3), v(0.0, 1.66, -1.9)], "vise": [v(0, 1.75, 6), v(0, 1.8, 6)], "fov": 34, "ligne": "c2_lum6", "lum": 0.35, "queue": 1.0}]}
		"c2_pharmacie":
			var S := _en("pharmacie2", 0.0)
			S.merge({"acteurs": {"julien": [0, -0.6, 0.0, "neutre", "accroupi"], "elise": [0.05, 0.65, PI, "triste", "accroupi"]}, "plans": [
				{"large": true, "dur": 1.6}, {"ligne": "c2_ph2", "sur": "julien"}, {"ligne": "c2_ph3", "sur": "elise", "pres": true}, {"ligne": "c2_ph4", "sur": "julien", "humeur": "neutre"}]})
			return S
		"c2_kerven":
			var S := _en("chef", 0.0)
			S.merge({"acteurs": {"julien": [-0.45, -1.35, 0.1, "neutre"], "elise": [0.65, -1.5, -0.1, "inquiet"], "kerven": [0, 1.0, PI, "dur"]}, "plans": [
				{"cam": [v(3.4, 1.8, -2.4), v(2.8, 1.7, -1.8)], "vise": [v(0, 1.25, 0), v(0, 1.3, 0)], "fov": 48, "ligne": "c2_ho1"},
				{"ligne": "c2_ho2"}, {"ligne": "c2_ho3"}, {"ligne": "c2_ho4", "humeur": "dur", "pres": true}, {"ligne": "c2_ho5", "humeur": "peur", "pres": true},
				{"ligne": "c2_ho6", "humeur": "triste", "pres": true}, {"ligne": "c2_ho7", "humeur": "dur"}, {"ligne": "c2_ho8", "humeur": "neutre"}, {"ligne": "c2_ho9"}, {"ligne": "c2_ho10", "humeur": "sourire"}]})
			return S
		"c2_dossier":
			var S := _en("labo", 0.0)
			S.merge({"acteurs": {"julien": [0.1, -0.7, 0.0, "neutre"], "elise": [0, 0.7, PI, "inquiet"]}, "plans": [
				{"large": true, "dur": 1.2}, {"ligne": "c2_do1", "sur": "elise"}, {"ligne": "c2_do2", "sur": "elise", "humeur": "peur", "pres": true}, {"ligne": "c2_do3", "sur": "julien"},
				{"ligne": "c2_do4", "sur": "elise", "humeur": "triste", "pres": true}, {"ligne": "c2_do5", "sur": "julien", "humeur": "dur", "pres": true}]})
			return S
		"c2_depart":
			var S := _en("petit_avion", 0.0)
			S.merge({"acteurs": {"julien": [-0.5, -1.2, 0.1, "neutre"], "elise": [0.6, -1.2, -0.1, "neutre"], "kerven": [0, 1.0, PI, "triste"]}, "plans": [
				{"cam": [v(4.2, 1.9, -3.0), v(3.4, 1.7, -2.2)], "vise": [v(0, 1.3, 0), v(0, 1.35, 0)], "fov": 50, "ligne": "c2_de1", "sur": "kerven"},
				{"ligne": "c2_de2", "sur": "elise"}, {"ligne": "c2_de3", "sur": "kerven", "humeur": "sourire"}, {"ligne": "c2_de4", "sur": "julien"}, {"noir": true, "dur": 0.8}], "suite": "fin"})
			return S
	return super(id)
