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

func walkable(c: int) -> bool:
	return c >= 0 and solid[c] < 0.3

func is_wall(c: int) -> bool:
	return c < 0 or solid[c] >= WALL

func zone_at(x: float, z: float) -> String:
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

## Distance parcourue par un rayon (balle) avant de toucher un mur, un obstacle, le sol ou le plafond (DDA).
func ray_t(o: Vector3, d: Vector3, mx: float, thru_fence := false) -> float:
	var best := mx
	if d.y < -1e-6:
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
		var h := solid[c]
		if thru_fence and c < fence.size() and fence[c] == 1:
			h = 0.0
		if h >= WALL:
			return minf(best, t0)
		var y0 := o.y + d.y * t0
		var y1 := o.y + d.y * t1
		if h > 0.0:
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
		if not walkable(cell_at(x, z)) or not walkable(cell_at(x + px, z + pz)) or not walkable(cell_at(x - px, z - pz)):
			return false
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
var _building := false
var _qh := 0
var _qt := 0

func invalidate_nav() -> void:
	_nav_cell = -2
	_mask_ok = false
	_building = false

func _build_mask() -> void:
	_mask.resize(NX * NZ)
	_off.resize(8); _w.resize(8)
	for k in 8:
		_off[k] = N8[k][1] * NX + N8[k][0]
		_w[k] = N8[k][2]
	for j in NZ:
		for i in NX:
			var c := j * NX + i
			var m := 0
			if solid[c] < 0.3:
				for k in 8:
					var di: int = N8[k][0]
					var dj: int = N8[k][1]
					if not walkable(idx(i + di, j + dj)): continue
					if di != 0 and dj != 0 and (not walkable(idx(i + di, j)) or not walkable(idx(i, j + dj))): continue
					m |= 1 << k
			_mask[c] = m
	_mask_ok = true

func update_flow(px: float, pz: float, budget := BUDGET) -> void:
	var start := cell_at(px, pz)
	if start < 0:
		return
	if not _mask_ok:
		_build_mask()
	if not _building:
		if start == _nav_cell:
			return
		_nav_cell = start
		if _work.size() != NX * NZ: _work.resize(NX * NZ)
		_work.fill(-1)
		_work[start] = 0
		_qh = 0; _qt = 0
		_queue[_qt] = start; _qt += 1
		_building = true
	var ql := _queue.size()
	var n_done := 0
	while _qh < _qt and n_done < budget:
		var c := _queue[_qh]; _qh += 1
		n_done += 1
		var m := _mask[c]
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
		_building = false

## Tout le champ d'un coup (début de partie, téléportation de la démo).
func flow_now(px: float, pz: float) -> void:
	_building = false
	_nav_cell = -2
	update_flow(px, pz, 1 << 30)

## Centre de la case voisine qui rapproche le plus du joueur (null si aucune).
func next_step(x: float, z: float) -> Variant:
	var c := cell_at(x, z)
	if c < 0:
		return null
	var i := c % NX
	var j := c / NX
	var best := 1000000000 if dist[c] < 0 else dist[c]
	var bi := -1
	for e in N8:
		var di: int = e[0]
		var dj: int = e[1]
		var n := idx(i + di, j + dj)
		if n < 0 or dist[n] < 0:
			continue
		if di != 0 and dj != 0 and (not walkable(idx(i + di, j)) or not walkable(idx(i, j + dj))):
			continue
		if dist[n] < best:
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
	if n.y > 0.5:
		var cf := cell_at(p.x, p.z)
		if cf >= 0 and solid[cf] > 0.0 and absf(p.y - solid[cf]) < 0.05 and solid[cf] < WALL: return mat[cf]
		return M_BOIS if (cf >= 0 and mat[cf] == M_BOIS and zone_of[cf] == "ville" and solid[cf] == 0.0) else M_BETON
	var c := cell_at(p.x - n.x * 0.05, p.z - n.z * 0.05)
	if c < 0: return M_BETON
	if door_of[c] != null: return M_METAL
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
		var m := _mask[c]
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
	var i := c % NX
	var j := c / NX
	var best: int = f[c]
	var bi := -1
	for e in N8:
		var di: int = e[0]
		var dj: int = e[1]
		var n := idx(i + di, j + dj)
		if n < 0 or not f.has(n):
			continue
		if di != 0 and dj != 0 and (not walkable(idx(i + di, j)) or not walkable(idx(i, j + dj))):
			continue
		if f[n] < best:
			best = f[n]; bi = n
	if bi < 0:
		return null
	return Vector2(OX + (bi % NX) + 0.5, OZ + (bi / NX) + 0.5)
