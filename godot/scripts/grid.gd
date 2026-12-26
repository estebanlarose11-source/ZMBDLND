extends Node
## La grille du complexe (1 case = 1 m) : ce qui est sol, mur, obstacle ou porte. Sert aux collisions, au trajet des
## balles et au chemin des zombies (champ de distances au joueur). Même logique que src/world/grid.js du jeu web.

const WALL := 99.0
var OX := 0
var OZ := 0
var NX := 0
var NZ := 0
var solid := PackedFloat32Array()     # hauteur de ce qui bloque (0 = sol libre)
var fence := PackedByteArray()        # 1 = grillage de l'armée (il arrête les zombies, pas les balles)
var ceil := PackedFloat32Array()      # hauteur du plafond (0 = pas une pièce)
var zone_of: Array = []               # nom de la zone de chaque case
var door_of: Array = []               # porte qui occupe la case
var mat := PackedByteArray()          # R3 : matière de ce qui bloque (impacts et sons des balles) : M_BETON, M_METAL, M_BOIS
## Les quartiers (quartiers.gd) : murs de 20 cm, meubles, clôtures. Leurs rectangles exacts sont rangés par case ; la
## case elle-même reste du sol. On s'y cogne et on tire dessus au centimètre près ; les zombies évitent les cases dont
## le centre est pris (nav_no).
var minces := {}                      # case → [[x0, z0, x1, z1, h, matière], …]
var _mc := PackedByteArray()          # 1 = la case a au moins un rectangle
## Les obstacles à leur vraie taille (data/serres.json, fait par tools/serres.gd à partir de ce qu'on voit) : une case
## pleine d'un mètre n'arrête plus que là où il y a vraiment quelque chose. Case → [hauteur, x0, z0, x1, z1] ; la hauteur
## doit être restée la même (une porte ouverte, une barricade changent la case). [hauteur] seul : rien, on passe.
var serres := {}
var _sc := PackedByteArray()
var _bandes := {}                      # rectangle → les tranches vraiment occupées
var nav_no := PackedByteArray()       # 1 = pas de passage au centre de la case
const FIN := 0.12                     # pareil, contre un encadrement de porte relevé par tools/passe_murs.gd (matière -1)
const LARGE := 0.25                   # rayon d'un corps pour le passage
const M_BETON := 0
const M_METAL := 1
const M_BOIS := 2
var dist := PackedInt32Array()        # champ de distances au joueur (×10)
var _queue := PackedInt32Array()
var _nav_cell := -2
const N8 := [[-1, 0, 10], [1, 0, 10], [0, -1, 10], [0, 1, 10], [-1, -1, 14], [1, -1, 14], [-1, 1, 14], [1, 1, 14]]

func idx(i: int, j: int) -> int:
	return -1 if (i < 0 or j < 0 or i >= NX or j >= NZ) else j * NX + i

func cell_at(x: float, z: float) -> int:
	return idx(floori(x - OX), floori(z - OZ))

## Les cases d'un rectangle [x0, z0, x1, z1] : liste de [case, x, z].
func cells(r: Array) -> Array:
	var out := []
	for z in range(int(r[1]), int(r[3])):
		for x in range(int(r[0]), int(r[2])):
			var c := cell_at(x + 0.5, z + 0.5)
			if c >= 0:
				out.append([c, x, z])
	return out

func build() -> void:
	var B: Dictionary = G.D.BOUNDS
	OX = int(B.x0); OZ = int(B.z0); NX = int(B.x1 - B.x0); NZ = int(B.z1 - B.z0)
	solid.resize(NX * NZ); solid.fill(WALL)
	post.clear()
	ceil.resize(NX * NZ); ceil.fill(0.0)
	zone_of.resize(NX * NZ); zone_of.fill("")
	door_of.resize(NX * NZ); door_of.fill(null)
	mat.resize(NX * NZ); mat.fill(M_BETON)
	dist.resize(NX * NZ); dist.fill(-1)
	minces.clear()
	_mc.resize(NX * NZ); _mc.fill(0)
	nav_no.resize(NX * NZ); nav_no.fill(0)
	_prev.clear(); _mask_ok = false
	_lire_serres()
	_queue.resize(NX * NZ * 8)
	for room in G.D.ROOMS:
		for e in cells(room.r):
			solid[e[0]] = 0.0
			ceil[e[0]] = room.ceil
			zone_of[e[0]] = room.zone
	for d in G.D.DOORS:
		# la porte prend la hauteur de plafond la plus basse de ses voisines
		var h := 9.0
		for e in cells(d.r):
			var x: int = e[1]
			var z: int = e[2]
			for n in [cell_at(x - 0.5, z + 0.5), cell_at(x + 1.5, z + 0.5), cell_at(x + 0.5, z - 0.5), cell_at(x + 0.5, z + 1.5)]:
				if n >= 0 and ceil[n] > 0.0:
					h = minf(h, ceil[n])
		d["h"] = minf(d.get("hmax", 3.0), h)
		for e in cells(d.r):
			door_of[e[0]] = d
			ceil[e[0]] = 3.4 if h == 9.0 else h
			solid[e[0]] = WALL
	for o in G.D.OBSTACLES:
		for e in cells(o.r):
			if solid[e[0]] == 0.0:
				solid[e[0]] = o.h

## Porte ouverte : ses cases deviennent du sol.
func open_door_cells(d: Dictionary) -> void:
	for e in cells(d.r):
		solid[e[0]] = 0.0

func close_door_cells(d: Dictionary) -> void:
	for e in cells(d.r):
		solid[e[0]] = WALL

func _lire_serres() -> void:
	serres.clear(); _bandes.clear()
	_sc.resize(NX * NZ); _sc.fill(0)
	if "--serres" in OS.get_cmdline_user_args() or not FileAccess.file_exists("res://data/serres.json"): return
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/serres.json"))
	if not d is Dictionary: return
	_bandes = d.get("rects", {})
	for k in d.get("cases", {}):
		var x := float(k.get_slice(",", 0))
		var z := float(k.get_slice(",", 1))
		var c := cell_at(x + 0.5, z + 0.5)
		if c < 0: continue
		var e: Array = d.cases[k]
		serres[c] = PackedFloat32Array([e[0], x + e[1], z + e[2], x + e[3], z + e[4]]) if e.size() > 4 else PackedFloat32Array([e[0]])
		_sc[c] = 1

## La vraie forme de cette case pleine ; vide : la case entière.
func _forme(c: int) -> PackedFloat32Array:
	if _sc[c]:
		if solid[c] >= WALL and zone_of[c] == "": return PackedFloat32Array()      # le vrai mur entre deux pièces reste entier
		var e: PackedFloat32Array = serres[c]
		if absf(e[0] - solid[c]) < 0.03: return e
	return PackedFloat32Array()

## Un corps de rayon r tient-il là, dans cette case (pleine ou non) ?
func _tient(c: int, x: float, z: float, r: float) -> bool:
	if solid[c] < 0.3: return true
	var e := _forme(c)
	if e.is_empty(): return false
	return e.size() < 5 or x < e[1] - r or x > e[3] + r or z < e[2] - r or z > e[4] + r

func walkable(c: int) -> bool:
	return c >= 0 and solid[c] < 0.3 and nav_no[c] == 0

## Un obstacle exact (m) ; les bas (moins de 30 cm) s'enjambent. À finir par finir_minces().
func add_mince(x0: float, z0: float, x1: float, z1: float, h: float, m := 0) -> void:
	if h < 0.3: return
	if not _bandes.is_empty():
		var k := "%.3f,%.3f,%.3f,%.3f" % [x0, z0, x1, z1]
		if _bandes.has(k):
			for b in _bandes[k]: _mince(b[0], b[1], b[2], b[3], h, m)
			return
	_mince(x0, z0, x1, z1, h, m)

func _mince(x0: float, z0: float, x1: float, z1: float, h: float, m: int) -> void:
	var e := [x0, z0, x1, z1, h, m]
	for j in range(floori(z0 - LARGE), floori(z1 + LARGE) + 1):
		for i in range(floori(x0 - LARGE), floori(x1 + LARGE) + 1):
			var c := cell_at(i + 0.5, j + 0.5)
			if c < 0: continue
			if not minces.has(c): minces[c] = []
			minces[c].append(e)
			_mc[c] = 1; _touche[c] = true

## Une barricade : elle arrête les corps et (en partie) les balles, mais les morts croient pouvoir passer (ils cognent).
func barrer(x0: float, z0: float, x1: float, z1: float, h: float, m := 0) -> Array:
	var e := [x0, z0, x1, z1, h, m, true]
	for j in range(floori(z0 - LARGE), floori(z1 + LARGE) + 1):
		for i in range(floori(x0 - LARGE), floori(x1 + LARGE) + 1):
			var c := cell_at(i + 0.5, j + 0.5)
			if c < 0: continue
			if not minces.has(c): minces[c] = []
			minces[c].append(e)
			_mc[c] = 1; _touche[c] = true
	return e

func debarrer(e: Array) -> void:
	for j in range(floori(e[1] - LARGE), floori(e[3] + LARGE) + 1):
		for i in range(floori(e[0] - LARGE), floori(e[2] + LARGE) + 1):
			var c := cell_at(i + 0.5, j + 0.5)
			if c < 0 or not minces.has(c): continue
			for k in range(minces[c].size() - 1, -1, -1):
				if is_same(minces[c][k], e): minces[c].remove_at(k); _touche[c] = true

func finir_minces() -> void:
	for c in minces:
		var x: float = OX + (c % NX) + 0.5
		var z: float = OZ + (c / NX) + 0.5
		for e in minces[c]:
			var r := FIN if e[5] < 0 else LARGE
			if x > e[0] - r and x < e[2] + r and z > e[1] - r and z < e[3] + r:
				nav_no[c] = 1
				break
	_prev.clear(); _mask_ok = false

## Le trajet droit a → b touche-t-il un obstacle exact des cases c et n (corps de rayon r) ?
func _coupe(c: int, ax: float, az: float, bx: float, bz: float, large := LARGE) -> bool:
	if c < 0 or _mc[c] == 0: return false
	var dx := bx - ax
	var dz := bz - az
	for e in minces[c]:
		if e.size() > 6: continue            # une barricade
		var r := minf(large, FIN) if e[5] < 0 else large
		var t0 := 0.0
		var t1 := 1.0
		if absf(dx) < 1e-6:
			if ax <= e[0] - r or ax >= e[2] + r: continue
		else:
			var a: float = (e[0] - r - ax) / dx
			var b: float = (e[2] + r - ax) / dx
			t0 = maxf(t0, minf(a, b)); t1 = minf(t1, maxf(a, b))
		if absf(dz) < 1e-6:
			if az <= e[1] - r or az >= e[3] + r: continue
		else:
			var a: float = (e[1] - r - az) / dz
			var b: float = (e[3] + r - az) / dz
			t0 = maxf(t0, minf(a, b)); t1 = minf(t1, maxf(a, b))
		if t0 < t1: return true
	return false

func is_wall(c: int) -> bool:
	return c < 0 or solid[c] >= WALL

func zone_at(x: float, z: float) -> String:
	if Relief.monde: return Relief.monde.zone(x, z)
	var c := cell_at(x, z)
	return zone_of[c] if c >= 0 else ""

## Repousse un cercle (centre p.x, p.z ; rayon r) hors des cases pleines. Renvoie la position corrigée.
## E3 : les petits objets isolés (poteau, lampadaire, bidon, borne) : la case reste bloquée pour le chemin des
## zombies, mais on s'y heurte comme à un cercle de leur taille, plus à toute la case de 1 m (mur invisible).
var post := {}                         # case → Vector3(x, z, rayon)
func add_post(x: float, z: float, r: float) -> void:
	var c := cell_at(x, z)
	if c < 0: return
	post[c] = Vector3(x, z, clampf(r, 0.06, 0.5))
	solid[c] = maxf(solid[c], 0.3)

func collide(p: Vector2, r: float) -> Vector2:
	var i0 := floori(p.x - r - OX)
	var i1 := floori(p.x + r - OX)
	var j0 := floori(p.y - r - OZ)
	var j1 := floori(p.y + r - OZ)
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var c := idx(i, j)
			if c >= 0 and _mc[c]:
				for e in minces[c]:
					var ex := clampf(p.x, e[0], e[2])
					var ez := clampf(p.y, e[1], e[3])
					var fx := p.x - ex
					var fz := p.y - ez
					var f2 := fx * fx + fz * fz
					if f2 >= r * r: continue
					if f2 > 1e-10:
						var fd := sqrt(f2)
						p.x = ex + fx / fd * r
						p.y = ez + fz / fd * r
					else:                             # dedans : on sort par le côté le plus proche
						var gl: float = p.x - e[0]
						var gr: float = e[2] - p.x
						var gt: float = p.y - e[1]
						var gb: float = e[3] - p.y
						var gm := minf(minf(gl, gr), minf(gt, gb))
						if gm == gl: p.x = e[0] - r
						elif gm == gr: p.x = e[2] + r
						elif gm == gt: p.y = e[1] - r
						else: p.y = e[3] + r
			if c >= 0 and solid[c] < 0.3:
				continue
			if c >= 0 and post.has(c):
				var q: Vector3 = post[c]
				var qx := p.x - q.x
				var qz := p.y - q.y
				var rr := r + q.z
				var q2 := qx * qx + qz * qz
				if q2 < rr * rr:
					if q2 < 1e-8: qx = 1.0; qz = 0.0; q2 = 1.0
					var qd := sqrt(q2)
					p.x = q.x + qx / qd * rr
					p.y = q.y + qz / qd * rr
				continue
			var x0 := float(OX + i)
			var x1 := x0 + 1.0
			var z0 := float(OZ + j)
			var z1 := z0 + 1.0
			if c >= 0 and _sc[c]:
				var fo := _forme(c)
				if fo.size() == 1: continue
				if fo.size() > 4: x0 = fo[1]; z0 = fo[2]; x1 = fo[3]; z1 = fo[4]
			var nx := clampf(p.x, x0, x1)
			var nz := clampf(p.y, z0, z1)
			var dx := p.x - nx
			var dz := p.y - nz
			var d2 := dx * dx + dz * dz
			if d2 > 1e-10:
				if d2 < r * r:
					var d := sqrt(d2)
					p.x = nx + dx / d * r
					p.y = nz + dz / d * r
			else:
				var l := p.x - x0
				var rr := x1 - p.x
				var t := p.y - z0
				var b := z1 - p.y
				var m := minf(minf(l, rr), minf(t, b))
				if m == l: p.x = x0 - r
				elif m == rr: p.x = x1 + r
				elif m == t: p.y = z0 - r
				else: p.y = z1 + r
	return p

## Un déplacement de a vers b sans jamais sauter par-dessus un mur : par pas de PAS mètres, chacun repoussé hors des
## obstacles. Si le dernier point n'est pas tenable (coincé entre deux murs), on reste où l'on était.
const PAS := 0.12
func glisse(a: Vector2, b: Vector2, r: float) -> Vector2:
	var d := b - a
	var n := clampi(ceili(d.length() / PAS), 1, 40)
	d /= n
	var p := a
	for i in n:
		var q := collide(p + d, r)
		if collide(q, r).distance_squared_to(q) > 0.0009:            # un angle : une deuxième poussée, sinon on ne bouge pas
			q = collide(q, r)
			if collide(q, r).distance_squared_to(q) > 0.0009 and collide(p, r).distance_squared_to(p) < 0.0009: return p
		p = q
	return p

## Les secteurs du complexe, portes fermées : deux cases du même secteur se rejoignent sans ouvrir de porte. Garde-fou de
## la progression (player.gd) : à pied, on ne change de secteur que par une porte ouverte.
var secteur := PackedInt32Array()      # case → numéro (0 : pas du complexe, un obstacle ou une porte)
var _joints: Array = []                # [porte, secteur, secteur]
func faire_secteurs(zones: Dictionary) -> void:
	secteur.resize(NX * NZ); secteur.fill(0); _joints.clear()
	var n := 0
	for c0 in secteur.size():
		if secteur[c0] or solid[c0] >= 0.3 or door_of[c0] != null or zone_of[c0] in ["", "ville"] or not zones.has(zone_of[c0]): continue
		n += 1; secteur[c0] = n
		var pile := PackedInt32Array([c0])
		while not pile.is_empty():
			var c := pile[-1]; pile.remove_at(pile.size() - 1)
			for v in [c - 1, c + 1, c - NX, c + NX]:
				if v < 0 or v >= secteur.size() or secteur[v] or solid[v] >= 2.5 or door_of[v] != null or zone_of[v] == "ville" or not zones.has(zone_of[v]): continue
				secteur[v] = n; pile.append(v)
	for d in G.D.DOORS:
		var s := {}
		for e in cells(d.r):
			for v in [e[0] - 1, e[0] + 1, e[0] - NX, e[0] + NX]:
				if v >= 0 and v < secteur.size() and secteur[v]: s[secteur[v]] = true
		var k := s.keys()
		for i in range(1, k.size()): _joints.append([d, k[0], k[i]])

## Peut-on aller à pied du secteur a au secteur b avec les portes ouvertes en ce moment ?
func secteurs_joints(a: int, b: int) -> bool:
	if a == b or a == 0 or b == 0: return true
	var vus := {a: true}
	var l := [a]
	while not l.is_empty():
		var s: int = l.pop_back()
		for j in _joints:
			if not j[0].open: continue
			var o: int = j[2] if j[1] == s else (j[1] if j[2] == s else 0)
			if o == b: return true
			if o and not vus.has(o): vus[o] = true; l.append(o)
	return false

## Distance parcourue par un rayon (balle) avant de toucher un mur, un obstacle, le sol ou le plafond (DDA).
## Le rayon s'arrête aussi sur les sols hauts et les plafonds du bowling (bowling.gd), que la grille ne connaît pas.
func ray_t(o: Vector3, d: Vector3, mx: float, thru_fence := false) -> float:
	if Relief.monde: return _ray(o, d, Relief.monde.rayon(o, d, mx), thru_fence)
	return Bowling.rayon(o, d, _ray(o, d, Relief.rayon(o, d, mx), thru_fence))

func _ray(o: Vector3, d: Vector3, mx: float, thru_fence := false) -> float:
	var best := mx
	var _trou: bool = G.vitres != null and not G.vitres.cassees.is_empty()
	if d.y < -1e-6 and Relief.monde == null:
		best = minf(best, -o.y / d.y)
	var i := floori(o.x - OX)
	var j := floori(o.z - OZ)
	var si := 1 if d.x > 0.0 else -1
	var sj := 1 if d.z > 0.0 else -1
	var tdx := absf(1.0 / (d.x if absf(d.x) > 1e-9 else 1e-9))
	var tdz := absf(1.0 / (d.z if absf(d.z) > 1e-9 else 1e-9))
	var tx := ((OX + i + 1 - o.x) if d.x > 0.0 else (o.x - (OX + i))) * tdx
	var tz := ((OZ + j + 1 - o.z) if d.z > 0.0 else (o.z - (OZ + j))) * tdz
	var t0 := 0.0
	for _n in 400:
		if t0 >= best:
			break
		var c := idx(i, j)
		var t1 := minf(minf(tx, tz), best)
		if c < 0:
			return minf(best, t0)
		if _mc[c]:
			for e in minces[c]:
				var a0 := 0.0
				var a1 := best
				var bx0: float = (e[0] - o.x) / (d.x if absf(d.x) > 1e-9 else 1e-9)
				var bx1: float = (e[2] - o.x) / (d.x if absf(d.x) > 1e-9 else 1e-9)
				var bz0: float = (e[1] - o.z) / (d.z if absf(d.z) > 1e-9 else 1e-9)
				var bz1: float = (e[3] - o.z) / (d.z if absf(d.z) > 1e-9 else 1e-9)
				a0 = maxf(maxf(0.0, minf(bx0, bx1)), minf(bz0, bz1))
				a1 = minf(minf(a1, maxf(bx0, bx1)), maxf(bz0, bz1))
				if a0 >= a1: continue
				if _trou and e[4] > 1.9 and G.vitres.perce(o + d * a0, d): continue
				var yy := o.y + d.y * a0
				var eh: float = e[4] + Relief.h(o.x + d.x * a0, o.z + d.z * a0)
				if yy < eh: best = minf(best, a0)
				elif o.y + d.y * a1 < eh: best = minf(best, a0 + (yy - eh) / -d.y)
		var h := solid[c]
		if thru_fence and c < fence.size() and fence[c] == 1:
			h = 0.0
		if h > 0.0 and _sc[c]:
			var fo := _forme(c)
			if not fo.is_empty():
				h = 0.0
				if fo.size() > 4:
					var ix := d.x if absf(d.x) > 1e-9 else 1e-9
					var iz := d.z if absf(d.z) > 1e-9 else 1e-9
					var a0 := maxf(maxf(t0, minf((fo[1] - o.x) / ix, (fo[3] - o.x) / ix)), minf((fo[2] - o.z) / iz, (fo[4] - o.z) / iz))
					var a1 := minf(minf(best, maxf((fo[1] - o.x) / ix, (fo[3] - o.x) / ix)), maxf((fo[2] - o.z) / iz, (fo[4] - o.z) / iz))
					if a0 < a1:
						var ya := o.y + d.y * a0
						if ya < fo[0]: best = minf(best, a0)
						elif o.y + d.y * a1 < fo[0]: best = minf(best, a0 + (ya - fo[0]) / -d.y)
		if h >= WALL and not (_trou and G.vitres.perce(o + d * t0, d)):
			return minf(best, t0)
		var y0 := o.y + d.y * t0
		var y1 := o.y + d.y * t1
		if h > 0.0 and h < WALL:
			h += Relief.h(o.x + d.x * t0, o.z + d.z * t0)
			if y0 < h:
				return minf(best, t0)
			if y1 < h:
				return minf(best, t0 + (y0 - h) / (y0 - y1) * (t1 - t0))
		var cy := ceil[c]
		if cy > 0.0 and y1 > cy and d.y > 0.0:
			return minf(best, t0 + (cy - y0) / maxf(y1 - y0, 1e-9) * (t1 - t0))
		t0 = t1
		if tx < tz:
			i += si; tx += tdx
		else:
			j += sj; tz += tdz
	return best

## Passage à pied en ligne droite de a à b (x, z) pour un corps de rayon r : toutes les cases du couloir sont du sol.
## (line_of_sight regarde à hauteur de tête : il passait par-dessus les tables, et les zombies fonçaient dedans.)
func walk_clear(ax: float, az: float, bx: float, bz: float, r := 0.24) -> bool:
	var dx := bx - ax
	var dz := bz - az
	var L := sqrt(dx * dx + dz * dz)
	if L < 0.05:
		return true
	var px := -dz / L * r
	var pz := dx / L * r
	var n := int(ceilf(L / 0.3))
	for k in n + 1:
		var f := float(k) / float(n)
		var x := ax + dx * f
		var z := az + dz * f
		for c in [cell_at(x, z), cell_at(x + px, z + pz), cell_at(x - px, z - pz)]:
			if c < 0 or not _tient(c, x, z, r): return false
			if _mc[c]:
				for e in minces[c]:
					if e.size() > 6: continue
					if x > e[0] - r and x < e[2] + r and z > e[1] - r and z < e[3] + r: return false
	return true

func line_of_sight(a: Vector3, b: Vector3) -> bool:
	var v := b - a
	var L := v.length()
	if L < 1e-6:
		return true
	return ray_t(a, v / L, L) >= L - 0.05

# ------------------------------------------------------------------ chemin des zombies (champ de distances)
## Avec la ville (≈ 55 000 cases), le champ est calculé petit à petit (BUDGET cases par image) jusqu'à MAXD, dans un
## 2e tableau, puis échangé quand il est fini : jamais d'à-coup. Plus loin, les zombies marchent droit vers le joueur.
const MAXD := 650                      # 65 m de marche
const BUDGET := 1400
var _work := PackedInt32Array()
var _mask := PackedByteArray()         # pas permis depuis chaque case (8 bits, ordre de N8)
var _off := PackedInt32Array()
var _w := PackedInt32Array()
var _mask_ok := false
var _prev := PackedFloat32Array()      # les cases au dernier calcul des passages : on ne refait que celles qui ont changé et leurs voisines
var _prev_nav := PackedByteArray()
var _touche := {}                      # cases où un obstacle exact est apparu ou parti
var _building := false
var _qh := 0
var _qt := 0

func invalidate_nav() -> void:
	_abandon()
	_nav_cell = -2
	_mask_ok = false

func _abandon() -> void:
	if _building and not _sale.is_empty(): _vus2.append_array(_queue.slice(0, _qt))
	_building = false

## Grande carte (chapitre 2) : _sale[c] = 1 → les passages de cette case restent à calculer, au moment où l'on en a besoin.
var _sale := PackedByteArray()
var _vus := PackedInt32Array()         # cases écrites dans « dist », pour ne vider qu'elles
var _vus2 := PackedInt32Array()        # pareil pour « _work »
func _passages(c: int) -> int:
	if _sale[c]:
		_sale[c] = 0
		_mask_case(c % NX, c / NX, c)
	return _mask[c]

func _build_mask() -> void:
	_mask_ok = true
	if not _sale.is_empty(): _touche.clear(); return
	var tout := _prev.size() != NX * NZ
	if tout:
		_mask.resize(NX * NZ)
		_off.resize(8); _w.resize(8)
		for k in 8:
			_off[k] = N8[k][1] * NX + N8[k][0]
			_w[k] = N8[k][2]
		for j in NZ: _mask_row(j)
	else:
		var l := {}
		for j in NZ:
			var a := solid.slice(j * NX, (j + 1) * NX); var b := _prev.slice(j * NX, (j + 1) * NX)
			var na := nav_no.slice(j * NX, (j + 1) * NX); var nb := _prev_nav.slice(j * NX, (j + 1) * NX)
			if a == b and na == nb: continue
			for i in NX: if a[i] != b[i] or na[i] != nb[i]: _touche[j * NX + i] = true
		for c in _touche:
			var i: int = c % NX; var j: int = c / NX
			for dj in range(maxi(0, j - 1), mini(NZ, j + 2)):
				for di in range(maxi(0, i - 1), mini(NX, i + 2)): l[dj * NX + di] = true
		for c in l: _mask_case(c % NX, c / NX, c)
	_prev = solid.duplicate(); _prev_nav = nav_no.duplicate(); _touche.clear()

func _mask_row(j: int) -> void:
	for i in NX: _mask_case(i, j, j * NX + i)

func _mask_case(i: int, j: int, c: int) -> void:
	var m := 0
	if solid[c] < 0.3 and nav_no[c] == 0:
		var x := OX + i + 0.5
		var z := OZ + j + 0.5
		for k in 8:
			var di: int = N8[k][0]
			var dj: int = N8[k][1]
			var n := idx(i + di, j + dj)
			if not walkable(n): continue
			if di != 0 and dj != 0:
				var a := idx(i + di, j)
				var b := idx(i, j + dj)
				if solid[a] >= 0.3 or solid[b] >= 0.3: continue
				if _mc[a] and _coupe(a, x, z, x + di, z + dj) or _mc[b] and _coupe(b, x, z, x + di, z + dj): continue
			if _mc[c] and _coupe(c, x, z, x + di, z + dj) or _mc[n] and _coupe(n, x, z, x + di, z + dj): continue
			m |= 1 << k
	_mask[c] = m

## Les cases où l'on peut aller depuis un point dont la case n'a pas de passage (contre un mur, un poteau).
func _sorties(x: float, z: float) -> Array:
	var c := cell_at(x, z)
	var out := []
	if c < 0: return out
	for r in [1, 2]:
		for dj in range(-r, r + 1):
			for di in range(-r, r + 1):
				var n := idx(c % NX + di, c / NX + dj)
				if n >= 0 and n != c and walkable(n) and walk_clear(x, z, OX + (n % NX) + 0.5, OZ + (n / NX) + 0.5, 0.15): out.append(n)
		if not out.is_empty(): break
	return out

func update_flow(px: float, pz: float, budget := BUDGET) -> void:
	var start := cell_at(px, pz)
	if start < 0:
		return
	if not _mask_ok:
		_build_mask()
	var grande := not _sale.is_empty()
	if not _building:
		if start == _nav_cell:
			return
		_nav_cell = start
		if grande:
			for v in _vus2: _work[v] = -1
			_vus2.clear()
		else:
			if _work.size() != NX * NZ: _work.resize(NX * NZ)
			_work.fill(-1)
		_work[start] = 0
		_qh = 0; _qt = 0
		_queue[_qt] = start; _qt += 1
		if (_passages(start) if grande else _mask[start]) == 0:
			for n in _sorties(px, pz):
				_work[n] = 10
				_queue[_qt] = n; _qt += 1
		_building = true
	var ql := _queue.size()
	var n_done := 0
	var t_fin := Time.get_ticks_usec() + 1200             # jamais plus de 1,2 ms par image, même sur un petit processeur
	while _qh < _qt and n_done < budget:
		if budget == BUDGET and n_done & 63 == 63 and n_done > 200 and Time.get_ticks_usec() > t_fin: break
		var c := _queue[_qh]; _qh += 1
		n_done += 1
		var m := _passages(c) if grande else _mask[c]
		if m == 0: continue
		var dc := _work[c]
		for k in 8:
			if m & (1 << k) == 0: continue
			var nd := dc + _w[k]
			if nd > MAXD: continue
			var n := c + _off[k]
			var o := _work[n]
			if (o < 0 or nd < o) and _qt < ql:
				_work[n] = nd
				_queue[_qt] = n; _qt += 1
	if _qh >= _qt:
		var t := dist
		dist = _work
		_work = t
		if grande:
			_vus2 = _vus
			_vus = _queue.slice(0, _qt)
		_building = false

## Tout le champ d'un coup (début de partie, téléportation de la démo).
func flow_now(px: float, pz: float) -> void:
	_abandon()
	_nav_cell = -2
	update_flow(px, pz, 1 << 30)

## Centre de la case voisine qui rapproche le plus du joueur (null si aucune).
func next_step(x: float, z: float) -> Variant:
	var c := cell_at(x, z)
	if c < 0:
		return null
	var best := 1000000000 if dist[c] < 0 else dist[c]
	var bi := -1
	if not _mask_ok: _build_mask()
	var m := _mask[c] if _sale.is_empty() else _passages(c)
	if m == 0:
		for n in _sorties(x, z):
			if dist[n] >= 0 and dist[n] < best:
				best = dist[n]; bi = n
	for k in 8:
		if m & (1 << k) == 0: continue
		var n := c + _off[k]
		if dist[n] >= 0 and dist[n] < best:
			best = dist[n]; bi = n
	if bi < 0:
		return null
	return Vector2(OX + (bi % NX) + 0.5, OZ + (bi / NX) + 0.5)

## Distance à pied jusqu'au joueur, en mètres (-1 si inaccessible).
func walk_dist(x: float, z: float) -> float:
	var c := cell_at(x, z)
	return -1.0 if (c < 0 or dist[c] < 0) else dist[c] / 10.0

## R3 : pose la matière m sur les cases du rectangle (x0, z0) – (x1, z1).
func set_mat(x0: float, z0: float, x1: float, z1: float, m: int) -> void:
	for j in range(floori(z0), ceili(z1)):
		for i in range(floori(x0), ceili(x1)):
			var c := cell_at(i + 0.5, j + 0.5)
			if c >= 0: mat[c] = m

## R3 : matière touchée par une balle au point p (normale n) : la case derrière le point. Sol : béton (bois dans
## la maison Valcourt) ; portes blindées : métal.
func mat_at(p: Vector3, n: Vector3) -> int:
	for q in [cell_at(p.x, p.z), cell_at(p.x - n.x * 0.05, p.z - n.z * 0.05)]:
		if q >= 0 and _mc[q]:
			for e in minces[q]:
				if p.x > e[0] - 0.06 and p.x < e[2] + 0.06 and p.z > e[1] - 0.06 and p.z < e[3] + 0.06 and p.y - Relief.h(p.x, p.z) < e[4] + 0.06 and p.y - Relief.h(p.x, p.z) > 0.05:
					return int(e[5])
	if n.y > 0.5:
		var cf := cell_at(p.x, p.z)
		if cf >= 0 and solid[cf] > 0.0 and absf(p.y - solid[cf]) < 0.05 and solid[cf] < WALL: return mat[cf]
		return M_BOIS if (cf >= 0 and cf < zone_of.size() and mat[cf] == M_BOIS and zone_of[cf] == "ville" and solid[cf] == 0.0) else M_BETON
	var c := cell_at(p.x - n.x * 0.05, p.z - n.z * 0.05)
	if c < 0: return M_BETON
	if c < door_of.size() and door_of[c] != null: return M_METAL
	return mat[c]

# ------------------------------------------------------------------ étape 20 : le bruit
## Le son suit les couloirs : distances à pied (×10) depuis (x, z), jusqu'à R mètres. Les murs et les portes fermées
## l'arrêtent. Renvoie {case: distance ×10} (vide hors de la grille). Un point dans un obstacle (une voiture, une
## étagère) part de la case libre la plus proche.
func sound_field(x: float, z: float, R: float) -> Dictionary:
	if not _mask_ok:
		_build_mask()
	var start := cell_at(x, z)
	if start < 0:
		return {}
	if not walkable(start):
		var i0 := start % NX
		var j0 := start / NX
		var bc := -1
		var bd := 99
		for dj in range(-2, 3):
			for di in range(-2, 3):
				var n := idx(i0 + di, j0 + dj)
				if n >= 0 and walkable(n) and di * di + dj * dj < bd:
					bd = di * di + dj * dj; bc = n
		if bc < 0:
			return {}
		start = bc
	var maxd := int(R * 10.0)
	var out := {start: 0}
	var q := PackedInt32Array([start])
	var h := 0
	while h < q.size():
		var c := q[h]
		h += 1
		var m := _mask[c] if _sale.is_empty() else _passages(c)
		if m == 0:
			continue
		var dc: int = out[c]
		for k in 8:
			if m & (1 << k) == 0:
				continue
			var nd := dc + _w[k]
			if nd > maxd:
				continue
			var n := c + _off[k]
			var o: int = out.get(n, -1)
			if o < 0 or nd < o:
				out[n] = nd
				q.append(n)
	return out

## Centre de la case voisine qui rapproche le plus de la source d'un champ de sound_field (null si aucune).
func field_step(f: Dictionary, x: float, z: float) -> Variant:
	var c := cell_at(x, z)
	if c < 0 or not f.has(c):
		return null
	var best: int = f[c]
	var bi := -1
	if not _mask_ok: _build_mask()
	var m := _mask[c] if _sale.is_empty() else _passages(c)
	for k in 8:
		if m & (1 << k) == 0: continue
		var n := c + _off[k]
		if f.has(n) and f[n] < best:
			best = f[n]; bi = n
	if bi < 0:
		return null
	return Vector2(OX + (bi % NX) + 0.5, OZ + (bi / NX) + 0.5)
