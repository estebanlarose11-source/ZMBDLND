class_name AeroNiveau
extends RefCounted
## Un niveau de l'aéroport (chapitre 2) : sa grille (murs au centimètre, passages des morts) et les hauteurs de son sol.
## La grille du jeu (Grid) ne connaît qu'un étage : quand le joueur change de niveau (escalier du sous-sol, étage de l'hôtel,
## cabine d'un avion), entrer() donne à Grid les tableaux de ce niveau et reprend ceux de l'ancien.
## Le sol : des dalles (hauteur fixe), des rampes (escaliers) et des anneaux, rangés par carrés de 8 m.

const CHAMPS := ["OX", "OZ", "NX", "NZ", "solid", "fence", "ceil", "zone_of", "door_of", "mat", "minces", "_mc", "serres", "_sc", "_bandes",
	"nav_no", "dist", "_work", "_queue", "_mask", "_off", "_w", "_prev", "_sale", "_vus", "_vus2", "post", "secteur"]
const K := 8.0

static var actuel: AeroNiveau = null

var nom := ""
var base := 0.0
var g := {}                      # les tableaux de Grid quand le niveau dort
var carres := {}                 # carré de 8 m → hauteur (toute la case) ou liste d'entrées
var zones: Array = []            # [x0, z0, x1, z1, nom, plafond (0 = dehors)]
var _zc := {}                    # carré de 8 m → zones qui le touchent
var murs: Array = []             # [x0, z0, x1, z1, h, matière] en attente de finir()

func _init(n: String, x0: int, z0: int, x1: int, z1: int, b := 0.0) -> void:
	nom = n; base = b
	g.OX = x0; g.OZ = z0; g.NX = x1 - x0; g.NZ = z1 - z0

# ------------------------------------------------------------------ hauteurs du sol
func _entree(x0: float, z0: float, x1: float, z1: float, e: Array) -> void:
	for j in range(floori(z0 / K), floori((z1 - 0.001) / K) + 1):
		for i in range(floori(x0 / K), floori((x1 - 0.001) / K) + 1):
			var k := Vector2i(i, j)
			if e[0] == 0 and x0 <= i * K and x1 >= (i + 1) * K and z0 <= j * K and z1 >= (j + 1) * K:
				carres[k] = float(e[5]); continue
			var l = carres.get(k)
			if l == null: l = []
			elif l is float: l = [[0, i * K, j * K, (i + 1) * K, (j + 1) * K, l]]
			l.append(e)
			carres[k] = l

func dalle(x0: float, z0: float, x1: float, z1: float, y: float) -> void: _entree(x0, z0, x1, z1, [0, x0, z0, x1, z1, y])
## Rampe ou escalier : hauteur ya du côté x0 (ou z0), yb du côté x1 (ou z1) ; axe 0 = le long de x, 1 = le long de z.
func rampe(x0: float, z0: float, x1: float, z1: float, axe: int, ya: float, yb: float) -> void: _entree(x0, z0, x1, z1, [1, x0, z0, x1, z1, ya, yb, axe])
func anneau(cx: float, cz: float, r0: float, r1: float, y: float) -> void: _entree(cx - r1, cz - r1, cx + r1, cz + r1, [2, cx, cz, r0 * r0, r1 * r1, y])
## Rampe orientée : bande de largeur l de a à b (hauteurs ya → yb).
func bande(a: Vector2, b: Vector2, l: float, ya: float, yb: float) -> void:
	var m := l * 0.5
	_entree(minf(a.x, b.x) - m, minf(a.y, b.y) - m, maxf(a.x, b.x) + m, maxf(a.y, b.y) + m, [3, a, (b - a).normalized(), a.distance_to(b), m, ya, yb])

func sol(x: float, z: float) -> float:
	var l = carres.get(Vector2i(floori(x / K), floori(z / K)))
	if l == null: return base
	if l is float: return l
	for n in range(l.size() - 1, -1, -1):
		var e: Array = l[n]
		match e[0]:
			0:
				if x >= e[1] and x < e[3] and z >= e[2] and z < e[4]: return e[5]
			1:
				if x >= e[1] and x < e[3] and z >= e[2] and z < e[4]:
					var t: float = (x - e[1]) / (e[3] - e[1]) if e[7] == 0 else (z - e[2]) / (e[4] - e[2])
					return lerpf(e[5], e[6], t)
			2:
				var d2: float = (x - e[1]) * (x - e[1]) + (z - e[2]) * (z - e[2])
				if d2 >= e[3] and d2 < e[4]: return e[5]
			3:
				var p: Vector2 = Vector2(x, z) - e[1]
				var u: float = p.dot(e[2])
				if u >= 0.0 and u <= e[3] and absf(p.cross(e[2])) <= e[4]: return lerpf(e[5], e[6], u / e[3])
	return base

## Où un rayon touche le sol de ce niveau.
func rayon(o: Vector3, d: Vector3, mx: float) -> float:
	var hl := Vector2(d.x, d.z).length()
	var plat := carres.is_empty()
	if plat or hl * mx < 0.6:
		if d.y < -1e-6:
			var t := (sol(o.x, o.z) - o.y) / d.y
			return clampf(t, 0.0, mx)
		return mx
	if d.y > 0.02 and o.y > sol(o.x, o.z) + 0.2 and mx > 30.0: mx = minf(mx, 160.0)
	var n := clampi(int(mx * hl / 1.0) + 1, 1, 160)
	var a := 0.0
	for k in n:
		var b := mx * (k + 1) / n
		var q := o + d * b
		if q.y < sol(q.x, q.z) - 0.01:
			for i in 8:
				var m := (a + b) * 0.5
				q = o + d * m
				if q.y < sol(q.x, q.z): b = m
				else: a = m
			return a
		a = b
	return mx

# ------------------------------------------------------------------ zones
func zone_rect(x0: float, z0: float, x1: float, z1: float, n: String, plafond := 0.0) -> void:
	var e := [x0, z0, x1, z1, n, plafond]
	zones.append(e)
	for j in range(floori(z0 / K), floori((z1 - 0.001) / K) + 1):
		for i in range(floori(x0 / K), floori((x1 - 0.001) / K) + 1):
			var k := Vector2i(i, j)
			if not _zc.has(k): _zc[k] = []
			_zc[k].append(e)

func zone_de(x: float, z: float) -> Array:
	var l = _zc.get(Vector2i(floori(x / K), floori(z / K)))
	if l != null:
		for n in range(l.size() - 1, -1, -1):
			var e: Array = l[n]
			if x >= e[0] and x < e[2] and z >= e[1] and z < e[3]: return e
	return []

func zone(x: float, z: float) -> String:
	var e := zone_de(x, z)
	return e[4] if not e.is_empty() else nom

# ------------------------------------------------------------------ obstacles
func mur(x0: float, z0: float, x1: float, z1: float, h := 9.0, m := 0) -> void:
	murs.append([minf(x0, x1), minf(z0, z1), maxf(x0, x1), maxf(z0, z1), h, m])

## Un mur en biais : de petits carrés le long de la ligne (la grille n'a que des rectangles droits).
func mur_biais(a: Vector2, b: Vector2, e := 0.3, h := 9.0, m := 0) -> void:
	var n := maxi(1, ceili(a.distance_to(b) / 0.8))
	for i in n:
		var p := a.lerp(b, float(i) / n)
		var q := a.lerp(b, float(i + 1) / n)
		mur(minf(p.x, q.x) - e * 0.5, minf(p.y, q.y) - e * 0.5, maxf(p.x, q.x) + e * 0.5, maxf(p.y, q.y) + e * 0.5, h, m)

## Un rectangle tourné (voiture, caisse) : tranches droites. s = largeur (x), profondeur (z) avant rotation.
func boite(c: Vector2, s: Vector2, ry: float, h: float, m := 0) -> void:
	var a := absf(fposmod(ry + PI / 4, PI / 2) - PI / 4)
	if a < 0.05:
		if absf(sin(ry)) > 0.7: s = Vector2(s.y, s.x)
		mur(c.x - s.x / 2, c.y - s.y / 2, c.x + s.x / 2, c.y + s.y / 2, h, m); return
	var long := s.y >= s.x
	var L := s.y if long else s.x
	var l := s.x if long else s.y
	var n := clampi(roundi(L / l), 2, 14)
	var u := (Vector2(sin(ry), cos(ry)) if long else Vector2(cos(ry), -sin(ry)))
	var r := l * 0.5
	for i in n:
		var p := c + u * ((i + 0.5) / n - 0.5) * (L - l * 0.35)
		mur(p.x - r, p.y - r, p.x + r, p.y + r, h, m)

func finir(grande := false) -> void:
	var av := actuel
	var N: int = g.NX * g.NZ
	var s := PackedFloat32Array(); s.resize(N); g.solid = s
	var c := PackedFloat32Array(); c.resize(N); g.ceil = c
	var zeros := PackedByteArray(); zeros.resize(N)
	g.mat = zeros; g._mc = zeros.duplicate(); g._sc = zeros.duplicate(); g.nav_no = zeros.duplicate(); g._mask = zeros.duplicate()
	var un := zeros.duplicate(); un.fill(1); g._sale = un
	var di := PackedInt32Array(); di.resize(N); di.fill(-1); g.dist = di; g._work = di.duplicate()
	var q := PackedInt32Array(); q.resize(mini(N * 8, 600000)); g._queue = q
	g.fence = PackedByteArray(); g.zone_of = []; g.door_of = []; g.minces = {}; g.serres = {}; g._bandes = {}; g.post = {}
	g._prev = PackedFloat32Array(); g._vus = PackedInt32Array(); g._vus2 = PackedInt32Array(); g.secteur = PackedInt32Array()
	var off := PackedInt32Array(); var w := PackedInt32Array()
	for k in 8: off.append(Grid.N8[k][1] * int(g.NX) + Grid.N8[k][0]); w.append(Grid.N8[k][2])
	g._off = off; g._w = w
	entrer()
	# le bord de la carte
	for i in Grid.NX: Grid.solid[i] = 99.0; Grid.solid[(Grid.NZ - 1) * Grid.NX + i] = 99.0
	for j in Grid.NZ: Grid.solid[j * Grid.NX] = 99.0; Grid.solid[j * Grid.NX + Grid.NX - 1] = 99.0
	for z in zones:
		if z[5] != 0.0:
			for j in range(maxi(0, floori(z[1]) - Grid.OZ), mini(Grid.NZ, ceili(z[3]) - Grid.OZ)):
				for i in range(maxi(0, floori(z[0]) - Grid.OX), mini(Grid.NX, ceili(z[2]) - Grid.OX)): Grid.ceil[j * Grid.NX + i] = z[5]
	for m in murs: Grid.add_mince(m[0], m[1], m[2], m[3], m[4], m[5])
	murs.clear()
	Grid.finir_minces()
	Grid._mask_ok = true
	if av: av.entrer()

## Ce niveau devient celui de Grid.
func entrer() -> void:
	if actuel == self: return
	if actuel: actuel._sortir()
	Grid._abandon()
	for k in CHAMPS: Grid.set(k, g[k])
	g.clear()
	Grid._mask_ok = true; Grid._nav_cell = -2
	actuel = self
	Relief.monde = self

func _sortir() -> void:
	Grid._abandon()
	for k in CHAMPS:
		g[k] = Grid.get(k)
		var v = g[k]
		if v is Dictionary: Grid.set(k, {})
		elif v is Array: Grid.set(k, [])
		elif v is PackedByteArray: Grid.set(k, PackedByteArray())
		elif v is PackedInt32Array: Grid.set(k, PackedInt32Array())
		elif v is PackedFloat32Array: Grid.set(k, PackedFloat32Array())

## Une porte qui s'ouvre ou se ferme : ses passages sont à recalculer.
func salir(x0: float, z0: float, x1: float, z1: float) -> void:
	if actuel != self: return
	for j in range(floori(z0) - 1, ceili(z1) + 1):
		for i in range(floori(x0) - 1, ceili(x1) + 1):
			var c := Grid.cell_at(i + 0.5, j + 0.5)
			if c >= 0: Grid._sale[c] = 1
	Grid._abandon(); Grid._nav_cell = -2
