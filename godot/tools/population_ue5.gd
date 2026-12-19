extends RefCounted
## Migration Unreal, lot U4 : la population fixe des zombies (H8). Plus de vagues : les zombies sont placés une fois
## pour toutes, par zone, moins nombreux et plus coriaces. Ce script tire les places sur la grille de marche de la
## version Godot (cases libres, hors grillage et portes), toujours les mêmes (graine fixe), et écrit population.json
## pour Unreal (Content/Data). Lancement :
##     godot --headless --path godot -- --population-ue5=../unreal/ZMBLAND/Content/Data/population.json
## (sans « = » : seulement le relevé par zone, rien d'écrit).

const SEED := 2026
const MIN_GAP := 6.0                    # m entre deux zombies placés dans la rue (3 m à l'intérieur)
const NO_START := 26.0                  # rien autour du départ (le sas)
const NO_REFUGE := 16.0                 # rien autour d'un refuge (DANGER 14 m dans refuges.gd)

## Par sorte de zone : m² de sol libre par zombie (cases où l'on peut marcher, meubles retirés : à l'intérieur il en
## reste peu, d'où les petits nombres), part d'endormis, part tournés vers un mur, types (poids).
const RULES := {
	"ville": {"m2": 300.0, "dorm": 0.0, "mur": 0.12, "run": 0.06, "jog": 0.18,
		"types": {"civil": 3.0, "femme": 2.4, "costume": 1.6, "ouvrier": 2.0, "employee": 1.8, "policier": 0.6, "soldat": 0.5}},
	"complexe": {"m2": 45.0, "dorm": 0.15, "mur": 0.3, "run": 0.04, "jog": 0.14,
		"types": {"blouse": 3.0, "soldat": 2.6, "hazmat": 1.8, "civil": 0.6}},
	"batiment": {"m2": 30.0, "dorm": 0.3, "mur": 0.35, "run": 0.03, "jog": 0.12,
		"types": {"civil": 2.0, "femme": 1.6, "employee": 1.6, "costume": 1.0, "ouvrier": 1.0}},
	"hopital": {"m2": 11.0, "dorm": 0.3, "mur": 0.35, "run": 0.03, "jog": 0.12,
		"types": {"blouse": 3.0, "employee": 1.4, "civil": 1.6, "femme": 1.4, "policier": 0.4}},
	"commissariat": {"m2": 18.0, "dorm": 0.2, "mur": 0.3, "run": 0.03, "jog": 0.15,
		"types": {"policier": 3.0, "civil": 1.0, "costume": 0.6}},
	"camp": {"m2": 60.0, "dorm": 0.2, "mur": 0.2, "run": 0.04, "jog": 0.15,
		"types": {"soldat": 3.0, "blouse": 1.2, "civil": 1.0, "femme": 0.8}},
	"souterrain": {"m2": 55.0, "dorm": 0.25, "mur": 0.3, "run": 0.04, "jog": 0.15,
		"types": {"ouvrier": 2.0, "civil": 2.0, "employee": 1.0, "soldat": 0.6}},
}
const HP_BASE := 180.0                  # H8 : plus coriaces (les vagues partaient de 110)

static func _sorte(zone: String, x: float, z: float) -> String:
	if zone in ["sas", "galeries", "labo", "c1", "c2", "c3", "c4", "plan", "forte"]: return "complexe"
	if zone.contains("egout") or zone.contains("metro") or zone.contains("souterrain"): return "souterrain"
	if zone.contains("hopital"): return "hopital"
	if zone.contains("commissariat"): return "commissariat"
	if zone.contains("camp"): return "camp"
	if G.batiments:
		for id in G.batiments.BUILDINGS:
			var r: Array = G.batiments.BUILDINGS[id].rect
			if x > r[0] and x < r[2] and z > r[1] and z < r[3]:
				return "hopital" if id == "hopital" else ("commissariat" if id == "commissariat" else "batiment")
	return "ville" if zone == "ville" or zone == "" else "batiment"

static func _quartier(sorte: String, zone: String, x: float, z: float) -> String:
	if sorte == "ville":
		return "ville_%d_%d" % [floori(x / 40.0), floori(z / 40.0)]   # la ville par carrés de 40 m
	if G.batiments:
		for id in G.batiments.BUILDINGS:
			var r: Array = G.batiments.BUILDINGS[id].rect
			if x > r[0] and x < r[2] and z > r[1] and z < r[3]: return String(id)
	return zone if zone != "" else sorte

static func _pick(rng: RandomNumberGenerator, w: Dictionary) -> String:
	var tot := 0.0
	for k in w: tot += float(w[k])
	var u := rng.randf() * tot
	for k in w:
		u -= float(w[k])
		if u < 0.0: return k
	return w.keys()[0]

static func run(file: String) -> void:
	var t0 := Time.get_ticks_msec()
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var start := Vector2(G.D.START.x, G.D.START.z)
	var refs := []
	if G.refuges:
		for e in G.refuges.LIST: refs.append(Vector2(e[3], e[4]))
	# les cases libres, par quartier
	var cells := {}
	var sortes := {}
	for j in Grid.NZ:
		for i in Grid.NX:
			var c := Grid.idx(i, j)
			if not Grid.walkable(c) or Grid.fence[c] != 0 or Grid.door_of[c] != null: continue
			var x := Grid.OX + i + 0.5
			var z := Grid.OZ + j + 0.5
			var q := Vector2(x, z)
			if q.distance_to(start) < NO_START: continue
			var near_ref := false
			for r in refs:
				if q.distance_to(r) < NO_REFUGE: near_ref = true
			if near_ref: continue
			# assez de place autour (le zombie fait 0,3 m de rayon, on veut qu'il puisse marcher)
			var ok := true
			for o in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
				if not Grid.walkable(Grid.idx(i + o[0], j + o[1])): ok = false
			if not ok: continue
			var zone := String(Grid.zone_of[c])
			var s := _sorte(zone, x, z)
			var k := _quartier(s, zone, x, z)
			if not cells.has(k): cells[k] = []
			cells[k].append(q)
			sortes[k] = s
	var out := []
	var par_q := {}
	var placed: Array[Vector2] = []
	var keys := cells.keys()
	keys.sort()
	for k in keys:
		var s: String = sortes[k]
		var R: Dictionary = RULES[s]
		var free: Array = cells[k]
		var n := int(round(free.size() / float(R.m2)))
		if n <= 0 and free.size() > R.m2 * 0.55: n = 1
		var got := 0
		var tries := 0
		while got < n and tries < n * 40:
			tries += 1
			var q: Vector2 = free[rng.randi() % free.size()]
			var close := false
			for p in placed:
				if p.distance_to(q) < (MIN_GAP if s == "ville" else 3.0): close = true; break
			if close: continue
			placed.append(q)
			got += 1
			var type := _pick(rng, R.types)
			# une brute par quartier bien peuplé, de temps en temps
			if n >= 4 and got == 1 and rng.randf() < 0.5: type = "brute"
			var u := rng.randf()
			var kind := "run" if u < R.run else ("jog" if u < R.run + R.jog else "walk")
			var b := rng.randf_range(3.3, 4.0) if kind == "run" else (rng.randf_range(2.1, 2.6) if kind == "jog" else rng.randf_range(1.05, 1.5))
			var Z: Dictionary = G.D.ZTYPES[type]
			if Z.get("brute", false) and kind == "run": kind = "jog"
			var pose := ""
			var v := rng.randf()
			if v < R.dorm: pose = "endormi"
			elif v < R.dorm + R.mur: pose = "mur"
			var px := snappedf(q.x + rng.randf_range(-0.3, 0.3), 0.01)
			var pz := snappedf(q.y + rng.randf_range(-0.3, 0.3), 0.01)
			out.append({"x": px, "z": pz, "y": snappedf(Rues.floor_y(px, pz), 0.01),
				"yaw": snappedf(rng.randf() * TAU, 0.001), "type": type, "kind": kind,
				"speed": snappedf(b * float(Z.speed), 0.01), "hp": roundf(HP_BASE * float(Z.hp) * rng.randf_range(0.88, 1.12)),
				"dmg": float(Z.dmg), "pose": pose, "quartier": k, "sorte": s})
		par_q[k] = got
	var par_s := {}
	for e in out: par_s[e.sorte] = int(par_s.get(e.sorte, 0)) + 1
	var zc := {}
	for k in cells: zc[k] = cells[k].size()
	print("POPULATION UE5 cases libres par quartier : ", zc)
	print("POPULATION UE5 : %d zombies · %d quartiers · par sorte %s · %d ms" % [out.size(), par_q.size(), par_s, Time.get_ticks_msec() - t0])
	if file == "": return
	var f := FileAccess.open(file, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "graine": SEED, "hp_base": HP_BASE, "degats": float(G.D.MODES.normal.damage),
		"zombies": out, "par_quartier": par_q}, "\t"))
	f.close()
	print("POPULATION UE5 écrite : ", file)
