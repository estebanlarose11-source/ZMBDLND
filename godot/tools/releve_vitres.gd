extends Node
## Relève la place de toutes les vitres du monde construit : `-- --vitres` (avec le rendu) → data/vitres.json.
func lancer() -> void:
	var tout := {}
	var par := {}
	for mi in G.main.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null: continue
		if mi.get_parent().name == "porte_mobile": continue
		for s in mi.mesh.get_surface_count():
			var m: Material = mi.material_override if mi.material_override else (mi.get_surface_override_material(s) if mi.get_surface_override_material(s) else mi.mesh.surface_get_material(s))
			if not Vitres.est_verre(m): continue
			for b in _vitres(mi.mesh.surface_get_arrays(s), mi.global_transform):
				var k := "%.2f %.2f %.2f %.2f" % [(b[0] + b[3]) * 0.5, (b[1] + b[4]) * 0.5, (b[2] + b[5]) * 0.5, b[3] - b[0] + b[5] - b[2]]
				tout[k] = b
				var q: String = m.shader.resource_path.get_file() + " " + str(mi.get_path()).get_slice("/", 3)
				par[q] = par.get(q, 0) + 1
	var l := tout.values()
	l.sort_custom(func(a, b): return [a[0], a[2], a[1]] < [b[0], b[2], b[1]] if a[0] != b[0] or a[2] != b[2] else a[1] < b[1])
	var f := FileAccess.open("res://data/vitres.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(l)); f.close()
	print("VITRES ", l.size(), " ", par)
	get_tree().quit()

## Les morceaux d'un maillage qui se touchent ; on garde ceux qui sont une plaque droite et pleine.
func _vitres(a: Array, tr: Transform3D) -> Array:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	if ix.is_empty(): ix = PackedInt32Array(range(v.size()))
	var id := {}
	var num := PackedInt32Array(); num.resize(v.size())
	var pere := PackedInt32Array()
	var pts := PackedVector3Array()
	for i in v.size():
		var w := tr * v[i]
		var k := Vector3i((w * 500.0).round())
		if not id.has(k): id[k] = pere.size(); pere.append(pere.size()); pts.append(w)
		num[i] = id[k]
	var racine := func(i: int) -> int:
		while pere[i] != i: pere[i] = pere[pere[i]]; i = pere[i]
		return i
	for t in range(0, ix.size(), 3):
		var r0: int = racine.call(num[ix[t]])
		for j in [1, 2]:
			var r: int = racine.call(num[ix[t + j]])
			if r != r0: pere[r] = r0
	var g := {}
	for t in range(0, ix.size(), 3):
		var r: int = racine.call(num[ix[t]])
		if not g.has(r): g[r] = [Vector3.INF, -Vector3.INF, 0.0]
		var p0 := pts[num[ix[t]]]; var p1 := pts[num[ix[t + 1]]]; var p2 := pts[num[ix[t + 2]]]
		for p in [p0, p1, p2]: g[r][0] = g[r][0].min(p); g[r][1] = g[r][1].max(p)
		g[r][2] += (p1 - p0).cross(p2 - p0).length() * 0.5
	var out := []
	for r in g:
		var t: Vector3 = g[r][1] - g[r][0]
		var l := maxf(t.x, t.z)
		if minf(t.x, t.z) > 0.09 or l < 0.22 or t.y < 0.22 or g[r][2] < l * t.y * 0.9: continue
		var b := [g[r][0].x, g[r][0].y, g[r][0].z, g[r][1].x, g[r][1].y, g[r][1].z]
		out.append(b.map(func(q): return snappedf(q, 0.001)))
	return out
