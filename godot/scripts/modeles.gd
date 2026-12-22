class_name Modeles
extends RefCounted
## Les modèles Sketchfab répétés ou assemblés par les scripts (hauteurs, feux, mini-golf…) : leurs maillages à plat,
## en MultiMesh (un seul appel de dessin par matière), ou fondus en un seul.

static var _mailles := {}

## [[maillage, sa place dans le modèle], …]
static func mailles(id: String) -> Array:
	if _mailles.has(id): return _mailles[id]
	var r := []
	var n := Cat.inst(id)
	if n:
		for g in n.find_children("*", "MeshInstance3D", true, false):
			if not g.visible or g.mesh == null: continue
			var t := Transform3D.IDENTITY; var q: Node = g
			while q != null:
				if q is Node3D: t = q.transform * t
				if q == n: break
				q = q.get_parent()
			r.append([g.mesh, t, String(g.name)])
		n.free()
	_mailles[id] = r
	return r

static func boite(id: String) -> AABB:
	var b := AABB(); var un := false
	for m in mailles(id):
		var c: AABB = m[1] * (m[0] as Mesh).get_aabb(); b = b.merge(c) if un else c; un = true
	return b

## Plusieurs exemplaires d'un modèle. o : vis (distance), ombre, teintes (une couleur par exemplaire), lod
static func multi(parent: Node3D, id: String, xf: Array, o := {}) -> Array:
	var r := []
	if xf.is_empty(): return r
	for m in mailles(id):
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = m[0]
		mm.instance_count = xf.size()
		for i in xf.size(): mm.set_instance_transform(i, xf[i] * m[1])
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.lod_bias = o.get("lod", 1.0)
		mi.visibility_range_end = o.get("vis", 0.0)
		if o.has("mat"): mi.material_override = o.mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if o.get("ombre", true) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi); r.append(mi)
	return r

## Des morceaux [maillage, place] fondus en un seul maillage, une surface par matière.
static func fondre(l: Array) -> ArrayMesh:
	var par := {}
	for m in l:
		for s in (m[0] as Mesh).get_surface_count():
			var mat: Material = m[0].surface_get_material(s)
			if not par.has(mat): par[mat] = SurfaceTool.new(); par[mat].begin(Mesh.PRIMITIVE_TRIANGLES)
			par[mat].append_from(m[0], s, m[1])
	var me := ArrayMesh.new()
	for mat in par:
		par[mat].commit(me); me.surface_set_material(me.get_surface_count() - 1, mat)
	return me

## Un modèle posé, à la taille voulue : au sol en « p », tourné, agrandi. Renvoie le nœud (null si le modèle manque).
static func pose(parent: Node3D, id: String, p: Vector3, yaw := 0.0, ech := 1.0, vis := 0.0, ombre := true) -> Node3D:
	if not Cat.has(id): return null
	var n := Cat.inst(id)
	if n == null: return null
	var r := Node3D.new(); r.position = p; r.rotation.y = yaw; r.scale = Vector3.ONE * ech; r.add_child(n); parent.add_child(r)
	for g in n.find_children("*", "GeometryInstance3D", true, false):
		g.visibility_range_end = vis
		if not ombre: g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return r

## Les poses accumulées ({id : [transformations]}), posées en lots par carré de 24 m (chacun se cache de loin).
static func lots(parent: Node3D, poses: Dictionary, vis := 60.0) -> void:
	for id in poses:
		var par := {}
		for t in poses[id]:
			var k := Vector2i(floori(t.origin.x / 24.0), floori(t.origin.z / 24.0))
			if not par.has(k): par[k] = []
			par[k].append(t)
		for k in par: multi(parent, id, par[k], {"vis": vis})
	poses.clear()

static func tourne(yaw: float, ech := 1.0) -> Basis:
	return Basis(Vector3.UP, yaw).scaled(Vector3.ONE * ech)

## Un exemplaire dans un repère quelconque (étiré si besoin).
static func place(parent: Node3D, id: String, xf: Transform3D, vis := 0.0) -> bool:
	var l := mailles(id) if Cat.has(id) else []
	for m in l:
		var mi := MeshInstance3D.new(); mi.mesh = m[0]; mi.transform = xf * m[1]; mi.visibility_range_end = vis; parent.add_child(mi)
	return not l.is_empty()

## Une vraie porte (Sketchfab) aux mesures de la porte du kit : gonds à l'origine, 0,9 m vers +X, 2,1 m de haut, poignée au bout.
static func porte(id: String) -> Transform3D:
	var s := boite(id).size
	return Transform3D(Basis(Vector3.UP, PI) * Basis.from_scale(Vector3(0.9 / s.x, 2.1 / s.y, 0.55)), Vector3(0.45, 0, 0))
