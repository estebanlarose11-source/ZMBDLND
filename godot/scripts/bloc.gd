class_name Bloc
## R5 a : les pièces taillées (plateaux, montants, caissons, comptoirs, cadres) qui étaient des BoxMesh / CylinderMesh
## nus. Arêtes chanfreinées (un vrai meuble n'a pas d'arête vive : le chanfrein accroche la lumière et casse l'effet
## « blocs ») et UV en mètres, face par face, pour que les matières de la bibliothèque (champ « uv ») tombent à
## leur vraie taille. Maillages partagés par taille (cache). resource_name = "bloc" : l'audit les compte à part.

static var _cache := {}

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	# Godot : face avant dans le sens des aiguilles d'une montre, vue de devant
	if ((b - a).cross(c - a)).dot(n) > 0.0:
		var t := b; b = c; c = t
	for p in [a, b, c]:
		var v: Vector3 = p
		st.set_normal(n)
		st.set_uv(_uv(v, n))
		st.add_vertex(v)

static func _uv(p: Vector3, n: Vector3) -> Vector2:
	var a := n.abs()
	if a.y >= a.x and a.y >= a.z: return Vector2(p.x, p.z * signf(n.y))
	if a.x >= a.z: return Vector2(-p.z * signf(n.x), -p.y)
	return Vector2(p.x * signf(n.z), -p.y)

static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	_tri(st, a, b, c, n)
	_tri(st, a, c, d, n)

## Pavé de taille s, centré, aux arêtes chanfreinées de bev (réduit pour les pièces fines).
static func box(s: Vector3, bev := 0.012) -> ArrayMesh:
	s = Vector3(maxf(s.x, 0.001), maxf(s.y, 0.001), maxf(s.z, 0.001))
	var b := minf(bev, minf(s.x, minf(s.y, s.z)) * 0.22)
	if b < 0.0015: b = 0.0
	var key := "b%.3f,%.3f,%.3f,%.4f" % [s.x, s.y, s.z, b]
	if _cache.has(key): return _cache[key]
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := s / 2.0
	var i := h - Vector3.ONE * b          # le dedans des faces
	# les 6 faces
	for ax in 3:
		for sg in [-1.0, 1.0]:
			var n := Vector3.ZERO; n[ax] = sg
			var u := (ax + 1) % 3; var w := (ax + 2) % 3
			var pts := []
			for c in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				var p := Vector3.ZERO
				p[ax] = sg * h[ax]; p[u] = c[0] * i[u]; p[w] = c[1] * i[w]
				pts.append(p)
			_quad(st, pts[0], pts[1], pts[2], pts[3], n)
	if b > 0.0:
		# les 12 chanfreins
		for ax in 3:                       # arête parallèle à ax
			var u := (ax + 1) % 3; var w := (ax + 2) % 3
			for su in [-1.0, 1.0]:
				for sw in [-1.0, 1.0]:
					var n := Vector3.ZERO; n[u] = su; n[w] = sw; n = n.normalized()
					var pts := []
					for e in [-1.0, 1.0]:
						var p1 := Vector3.ZERO; p1[ax] = e * i[ax]; p1[u] = su * h[u]; p1[w] = sw * i[w]
						var p2 := Vector3.ZERO; p2[ax] = e * i[ax]; p2[u] = su * i[u]; p2[w] = sw * h[w]
						pts.append(p1); pts.append(p2)
					_quad(st, pts[0], pts[2], pts[3], pts[1], n)
		# les 8 coins
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					var n := Vector3(sx, sy, sz).normalized()
					_tri(st, Vector3(sx * h.x, sy * i.y, sz * i.z), Vector3(sx * i.x, sy * h.y, sz * i.z), Vector3(sx * i.x, sy * i.y, sz * h.z), n)
	st.generate_tangents()
	var m := st.commit()
	m.resource_name = "bloc"
	_cache[key] = m
	return m

## Cylindre (ou tronc de cône : r_top) de rayon r et de hauteur hgt (axe y), bord chanfreiné quand il est droit ;
## UV en mètres (tour × hauteur, dessus à plat).
static func cyl(r: float, hgt: float, seg := 14, bev := 0.008, r_top := -1.0) -> ArrayMesh:
	var rt := r if r_top < 0.0 else r_top
	var rb := r
	var b := minf(bev, minf(minf(rb, rt), hgt) * 0.2)
	if b < 0.0015 or absf(rt - rb) > 0.0005: b = 0.0
	var key := "c%.4f,%.4f,%.3f,%d,%.4f" % [rb, rt, hgt, seg, b]
	if _cache.has(key): return _cache[key]
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y := hgt / 2.0
	var slope := (rb - rt) / maxf(hgt, 0.0001)
	for k in seg:
		var a0 := TAU * k / seg; var a1 := TAU * (k + 1) / seg
		var d0 := Vector3(cos(a0), 0, sin(a0)); var d1 := Vector3(cos(a1), 0, sin(a1))
		var nm := (((d0 + d1) / 2.0).normalized() + Vector3.UP * slope).normalized()
		var pts := [d0 * rt + Vector3.UP * (y - b), d1 * rt + Vector3.UP * (y - b), d1 * rb - Vector3.UP * (y - b), d0 * rb - Vector3.UP * (y - b)]
		var rm := (rb + rt) / 2.0
		var uvs := [Vector2(a0 * rm, -pts[0].y), Vector2(a1 * rm, -pts[1].y), Vector2(a1 * rm, -pts[2].y), Vector2(a0 * rm, -pts[3].y)]
		for t in [[0, 1, 2], [0, 2, 3]]:
			var tri := [pts[t[0]], pts[t[1]], pts[t[2]]]
			var tu := [uvs[t[0]], uvs[t[1]], uvs[t[2]]]
			if ((tri[1] - tri[0]).cross(tri[2] - tri[0])).dot(nm) > 0.0:
				tri = [tri[0], tri[2], tri[1]]; tu = [tu[0], tu[2], tu[1]]
			for j in 3:
				st.set_normal(nm); st.set_uv(tu[j]); st.add_vertex(tri[j])
		for sg in [-1.0, 1.0]:
			var up: Vector3 = Vector3.UP * sg
			var rr := rt if sg > 0.0 else rb
			if rr <= 0.0005: continue
			if b > 0.0:                       # chanfrein du bord
				var nb := (((d0 + d1) / 2.0).normalized() + up).normalized()
				_quad(st, d0 * rr + up * (y - b), d1 * rr + up * (y - b), d1 * (rr - b) + up * y, d0 * (rr - b) + up * y, nb)
			_tri(st, up * y, d0 * (rr - b) + up * y, d1 * (rr - b) + up * y, up)
	st.generate_tangents()
	var m := st.commit()
	m.resource_name = "bloc"
	_cache[key] = m
	return m

## Anneau (tore) autour de l'axe y : rayons intérieur et extérieur, comme TorusMesh ; UV en mètres.
static func torus(inner: float, outer: float, rings := 24, segs := 10) -> ArrayMesh:
	var key := "t%.4f,%.4f,%d,%d" % [inner, outer, rings, segs]
	if _cache.has(key): return _cache[key]
	var R := (inner + outer) / 2.0; var rr := (outer - inner) / 2.0
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var P := func(i: int, j: int) -> Array:
		var a := TAU * i / rings; var t := TAU * j / segs
		var c := Vector3(cos(a), 0, sin(a))
		var n := c * cos(t) + Vector3.UP * sin(t)
		return [c * R + n * rr, n, Vector2(a * R, t * rr)]
	for i in rings:
		for j in segs:
			var q := [P.call(i, j), P.call(i + 1, j), P.call(i + 1, j + 1), P.call(i, j + 1)]
			for t in [[0, 1, 2], [0, 2, 3]]:
				var tri := [q[t[0]], q[t[1]], q[t[2]]]
				var nn: Vector3 = (tri[0][1] + tri[1][1] + tri[2][1]) / 3.0
				if ((tri[1][0] - tri[0][0]).cross(tri[2][0] - tri[0][0])).dot(nn) > 0.0:
					tri = [tri[0], tri[2], tri[1]]
				for v in tri:
					st.set_normal(v[1]); st.set_uv(v[2]); st.add_vertex(v[0])
	st.generate_tangents()
	var m := st.commit()
	m.resource_name = "bloc"
	_cache[key] = m
	return m
