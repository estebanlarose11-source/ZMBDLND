class_name Encombre
extends Node3D
## La rue après la fuite (version 18) : bennes, tas de briques, gravats, cartons, palettes, valises abandonnées, cageots contre les
## murs ; un kiosque, une fontaine de village et un monument sur les terrains libres (modèles Sketchfab, tools/sketchfab/objets.mjs).
## Tout est tiré de la même graine : deux joueurs voient la même ville. Un tas se pose seulement contre un mur plein, loin des
## portes, quand il reste de quoi passer devant à plusieurs ; ce qui est haut bloque vraiment (grille), le reste s'enjambe.

const Act2 := preload("res://scripts/act2.gd")
const Batiments := preload("res://scripts/batiments.gd")
const PAS := 5.5                       # un essai tous les 5,5 m
const LIBRE := 4.2                     # passage gardé devant (m)
# id, largeur, profondeur, hauteur bloquée (0 : on marche dessus), poids
const TAS := [
	["benne", 1.95, 1.3, 1.25, 7], ["benne_bleue", 1.5, 1.5, 1.2, 4], ["briques", 2.2, 1.9, 0.5, 7], ["gravats", 3.0, 2.2, 0.6, 5],
	["debris", 2.2, 1.9, 0.45, 8], ["cartons", 1.7, 1.5, 0.7, 10], ["palettes", 1.3, 1.3, 0.7, 9], ["valises", 1.6, 1.0, 0.45, 7],
	["cageots", 1.5, 0.9, 0.5, 6], ["poubelles", 1.5, 0.8, 0.7, 7]]

var _lots := {}
var _pris: Array[Vector2] = []
var n := 0

static func _y(p: Vector2) -> float:
	return Rues.floor_y(p.x, p.y) if Rues.BOX.has_point(p) else Relief.h(p.x, p.y)

func _libre(p: Vector2, d: Vector2, mx: float, y := 1.0) -> float:
	return Grid._ray(Vector3(p.x, Relief.h(p.x, p.y) + y, p.y), Vector3(d.x, 0.0, d.y), mx)

func _dehors(p: Vector2) -> bool:
	var loin := 0
	for k in 8:
		if _libre(p, Vector2.from_angle(k * TAU / 8.0), 18.0, 1.9) > 16.0: loin += 1
	return loin >= 2

func _add(id: String, p: Vector2, yaw: float, dy := 0.0, ech := 1.0, pli := Basis()) -> void:
	if not _lots.has("rue/" + id): _lots["rue/" + id] = []
	_lots["rue/" + id].append(Transform3D(Basis(Vector3.UP, yaw) * pli * Basis.from_scale(Vector3.ONE * ech), Vector3(p.x, _y(p) + dy, p.y)))

func build(eviter: Array) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 180718
	var total := 0
	for t in TAS: total += t[4]
	var reg := float(G.reg("ville", "encombre"))
	_grands(rng, eviter)
	var Z := Quartiers.ZONE
	var iz := int(Z.size.y / PAS); var ix := int(Z.size.x / PAS)
	for j in iz:
		for i in ix:
			var p := Z.position + Vector2(i + rng.randf(), j + rng.randf()) * PAS
			var tir := rng.randf(); var sorte := rng.randi() % total; var g := rng.randi()
			if tir > reg: continue
			_essai(p, sorte, g, eviter)
	Modeles.lots(self, _lots, 75.0)
	print("ENCOMBRE %d tas" % n)

func _essai(p: Vector2, sorte: int, graine: int, eviter: Array) -> void:
	if p.y < 18.0 and p.x > -76.0 and p.x < 132.0: return                 # le complexe
	if not Quartiers.ZONE.grow(-11.0).has_point(p): return                 # les falaises du bord
	var c := Grid.cell_at(p.x, p.y)
	if c < 0 or Grid.zone_of[c] != "ville" or Grid.solid[c] > 0.0: return
	if p.distance_to(Mobilier.LZ) < 14.0 or Club.dedans(p.x, p.y) or Bowling.dans(p.x, p.y): return
	if Batiments.covers(p.x, p.y, 0.5) or Maisons.covers(p.x, p.y, 0.3): return
	var t: Array
	for q in TAS:
		sorte -= q[4]
		if sorte < 0: t = q; break
	# le mur le plus proche
	var bd := 3.6; var dir := Vector2.ZERO
	for d: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		var l := _libre(p, d, 3.8, 1.9)
		if l < bd: bd = l; dir = d
	if dir == Vector2.ZERO or not _dehors(p): return
	var mur := p + dir * bd
	var cote := Vector2(-dir.y, dir.x)
	var larg: float = t[1]; var prof: float = t[2]
	# un mur plein et droit derrière le tas (ni porte, ni angle), et rien devant
	var base := mur - dir * (prof * 0.5 + 0.08)
	for k: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
		var o := mur - dir * 2.0 + cote * k * (larg * 0.5 + 1.1)
		for y: float in [0.35, 1.9]:
			if absf(_libre(o, dir, 4.0, y) - 2.0) > 0.12: return
		if _libre(mur - dir * 0.6 + cote * k * (larg * 0.5 + 0.2), -dir, prof + LIBRE + 1.0, 0.35) < prof + LIBRE - 0.6: return
	for e in _pris:
		if e.distance_to(base) < 6.5: return
	for e: Vector2 in eviter:
		if e.distance_to(base) < larg * 0.5 + 2.4: return
	_pris.append(base); n += 1
	if "--tas" in OS.get_cmdline_user_args(): print("TAS %s %.1f,%.1f,%d" % [t[0], base.x - dir.x * 4.5, base.y - dir.y * 4.5, roundi(rad_to_deg(atan2(-dir.x, -dir.y)))])
	_tas(t, base, dir, cote, graine)

func _tas(t: Array, b: Vector2, dir: Vector2, cote: Vector2, graine: int) -> void:
	var r := RandomNumberGenerator.new(); r.seed = graine
	var yaw := atan2(-dir.x, -dir.y)                    # la face vers la rue
	match t[0]:
		"benne", "benne_bleue":
			_add(t[0], b, yaw + r.randf_range(-0.06, 0.06))
			if r.randf() < 0.6: _add("valise_cuir" if r.randf() < 0.3 else "cartons", b + cote * 1.6, yaw + r.randf() * 0.5, 0.0, 0.7)
		"palettes":
			var k := r.randi_range(3, 6)
			for i in k: _add("palette" if r.randf() < 0.6 else "palette_usee", b + cote * r.randf_range(-0.04, 0.04), yaw + r.randf_range(-0.09, 0.09), i * Modeles.boite("rue/palette").size.y * 0.98)
			if r.randf() < 0.5: _add("palette_usee", b + cote * 1.15 + dir * 0.45, yaw, 0.02, 1.0, Basis(Vector3.RIGHT, -1.3))
		"valises":
			_add("valises", b, yaw + r.randf_range(-0.4, 0.4))
			_add("valise", b + cote * 0.65, yaw + r.randf() * TAU)
			_add("valise_cuir", b - cote * 0.7 - dir * 0.15, yaw + r.randf() * TAU)
		"cageots":
			_add("cageots", b, yaw, 0.0, 0.62)
			_add("cageots", b + cote * 0.05, yaw, 0.17, 0.62)
			if r.randf() < 0.5: _add("cartons", b - cote * 1.2, yaw + r.randf(), 0.0, 0.55)
		"poubelles":
			_add("poubelle_fer", b - cote * 0.42, r.randf() * TAU)
			_add("poubelle_fer", b + cote * 0.42, r.randf() * TAU)
			_add("debris", b + cote * 0.9 - dir * 0.1, r.randf() * TAU, 0.0, 0.35)
		_:
			_add(t[0], b, r.randf() * TAU if t[0] in ["debris", "briques", "gravats"] else yaw + r.randf_range(-0.3, 0.3), -0.02)
	if t[3] > 0.0: _bloque(b, dir, t[1], t[2], t[3])

func _bloque(b: Vector2, dir: Vector2, larg: float, prof: float, h: float) -> void:
	var dx: float = (larg if absf(dir.y) > 0.5 else prof) * 0.44
	var dz: float = (prof if absf(dir.y) > 0.5 else larg) * 0.44
	Grid.add_mince(b.x - dx, b.y - dz, b.x + dx, b.y + dz, h)

## Kiosque, fontaine, monument, urnes : au milieu d'un terrain libre du bourg, loin de la chaussée.
func _grands(rng: RandomNumberGenerator, eviter: Array) -> void:
	var play: Array = Act2.PLAY
	for g in [["fontaine", 1.75, 1.0], ["monument", 1.45, 4.5], ["kiosque", 2.0, 2.3], ["kiosque", 2.0, 2.3], ["fontaine", 1.75, 1.0]]:
		var mieux := Vector2.ZERO; var ms := 0.0
		for k in 260:
			var p := Vector2(rng.randf_range(play[0] + 3.0, play[2] - 3.0), rng.randf_range(play[1] + 6.0, play[3] - 3.0))
			var y := _y(p)
			if y < 0.08 or p.distance_to(Mobilier.LZ) < 24.0 or Batiments.covers(p.x, p.y, 3.0) or Maisons.covers(p.x, p.y, 3.0): continue
			var ok := true
			for e in _pris: ok = ok and e.distance_to(p) > 26.0
			for e: Vector2 in eviter: ok = ok and e.distance_to(p) > 5.0
			if not ok: continue
			var m := 99.0
			for q in 12:
				var d := Vector2.from_angle(q * TAU / 12.0)
				m = minf(m, _libre(p, d, 9.0, 0.35))
				if _y(p + d * (g[1] + 0.6)) < 0.08: m = 0.0
			if m >= g[1] + 2.6 and m + rng.randf() > ms: ms = m + 0.5; mieux = p
		if mieux == Vector2.ZERO: continue
		_pris.append(mieux)
		var yaw := rng.randi_range(0, 3) * PI * 0.5
		_add(g[0], mieux, yaw)
		var r: float = g[1] * 0.92
		if g[0] == "kiosque": Grid.add_mince(mieux.x - (1.75 if int(yaw / PI * 2.0) % 2 == 0 else 1.15), mieux.y - (1.15 if int(yaw / PI * 2.0) % 2 == 0 else 1.75), mieux.x + (1.75 if int(yaw / PI * 2.0) % 2 == 0 else 1.15), mieux.y + (1.15 if int(yaw / PI * 2.0) % 2 == 0 else 1.75), g[2])
		else:                                     # un rond : deux rectangles croisés
			Grid.add_mince(mieux.x - r, mieux.y - r * 0.45, mieux.x + r, mieux.y + r * 0.45, g[2])
			Grid.add_mince(mieux.x - r * 0.45, mieux.y - r, mieux.x + r * 0.45, mieux.y + r, g[2])
			Grid.add_mince(mieux.x - r * 0.74, mieux.y - r * 0.74, mieux.x + r * 0.74, mieux.y + r * 0.74, g[2])
		if g[0] == "monument":
			for k in 4:
				var u := mieux + Vector2.from_angle(PI * 0.25 + k * PI * 0.5) * 2.6
				_add("urne", u, rng.randf() * TAU, 0.0, 0.7); Grid.add_mince(u.x - 0.25, u.y - 0.25, u.x + 0.25, u.y + 0.25, 1.0)
		print("ENCOMBRE %s %s" % [g[0], mieux])
