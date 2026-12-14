extends Node
## La grille du complexe (1 case = 1 m) : ce qui est sol, mur, obstacle ou porte. Sert aux collisions, au trajet des
## balles et au chemin des zombies (champ de distances au joueur). Même logique que src/world/grid.js du jeu web.

const WALL := 99.0
var OX := 0
var OZ := 0
var NX := 0
var NZ := 0
var solid := PackedFloat32Array()     # hauteur de ce qui bloque (0 = sol libre)
var ceil := PackedFloat32Array()      # hauteur du plafond (0 = pas une pièce)
var zone_of: Array = []               # nom de la zone de chaque case
var door_of: Array = []               # porte qui occupe la case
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
	ceil.resize(NX * NZ); ceil.fill(0.0)
	zone_of.resize(NX * NZ); zone_of.fill("")
	door_of.resize(NX * NZ); door_of.fill(null)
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
		d["h"] = minf(3.0, h)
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
func ray_t(o: Vector3, d: Vector3, mx: float) -> float:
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

func line_of_sight(a: Vector3, b: Vector3) -> bool:
	var v := b - a
	var L := v.length()
	if L < 1e-6:
		return true
	return ray_t(a, v / L, L) >= L - 0.05

# ------------------------------------------------------------------ chemin des zombies (champ de distances)
func invalidate_nav() -> void:
	_nav_cell = -2

func update_flow(px: float, pz: float) -> void:
	var start := cell_at(px, pz)
	if start == _nav_cell or start < 0:
		return
	_nav_cell = start
	dist.fill(-1)
	dist[start] = 0
	var qh := 0
	var qt := 0
	_queue[qt] = start; qt += 1
	var ql := _queue.size()
	while qh < qt:
		var c := _queue[qh]; qh += 1
		var i := c % NX
		var j := c / NX
		var dc := dist[c]
		for e in N8:
			var di: int = e[0]
			var dj: int = e[1]
			var n := idx(i + di, j + dj)
			if n < 0 or not walkable(n):
				continue
			if di != 0 and dj != 0 and (not walkable(idx(i + di, j)) or not walkable(idx(i, j + dj))):
				continue
			var nd: int = dc + e[2]
			if (dist[n] < 0 or nd < dist[n]) and qt < ql:
				dist[n] = nd
				_queue[qt] = n; qt += 1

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
