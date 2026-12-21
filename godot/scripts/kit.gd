class_name Kit
extends RefCounted
## Le kit modulaire du décor (assets/kit/, fait par tools/blender/kit/kit.py, aux vraies mesures).
## Une pièce « profil » (plinthe, chambranle, corniche, appui, profilés, rail, barreau, rideau de fer, quai) fait 1 m de
## long sur +X : Kit.run l'étire entre deux points, sa face tournée vers « out ». Une pièce « objet » (porte, poignée,
## butoir, escalier) est posée à sa taille avec Kit.put.
## Chaque surface porte le nom de sa matière (peinture, metal, pierre, caoutchouc, inox, beton) : par défaut la matière
## « kit_<nom> » de la bibliothèque (data/materiaux.json), ou celle passée dans « mats » ({"peinture": M.frame…}).

static var _mesh := {}

static func _chain(root: Node, n: Node) -> Transform3D:
	var t := Transform3D()
	var cur: Node = n
	while cur and cur != root:
		if cur is Node3D: t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t

## Toutes les surfaces de la pièce réunies en un maillage (avec tangentes pour le relief des matières).
static func mesh(name: String) -> ArrayMesh:
	if _mesh.has(name): return _mesh[name]
	var am := ArrayMesh.new()
	var root := Cat.inst("kit/" + name)
	if root:
		var by := {}            # matière → SurfaceTool
		for mi in root.find_children("*", "MeshInstance3D", true, false):
			var m: Mesh = (mi as MeshInstance3D).mesh
			var xf := _chain(root, mi)
			for s in m.get_surface_count():
				var mat := m.surface_get_material(s)
				var k: String = mat.resource_name if mat else "peinture"
				if not by.has(k):
					var st := SurfaceTool.new()
					st.begin(Mesh.PRIMITIVE_TRIANGLES)
					by[k] = st
				(by[k] as SurfaceTool).append_from(m, s, xf)
		for k in by:
			var st: SurfaceTool = by[k]
			st.generate_tangents()
			st.commit(am)
			var i := am.get_surface_count() - 1
			am.surface_set_name(i, k)
			am.surface_set_material(i, Mat.of("kit_" + k))
		root.free()
	_mesh[name] = am
	return am

static func _apply(mi: MeshInstance3D, mats: Dictionary) -> void:
	if mats.is_empty(): return
	var am: ArrayMesh = mi.mesh
	for i in am.get_surface_count():
		var k := am.surface_get_name(i)
		if mats.has(k): mi.set_surface_override_material(i, mats[k])

## Une pièce posée telle quelle (repère xf).
static func put(parent: Node3D, name: String, xf: Transform3D, mats := {}) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(name)
	mi.transform = xf
	_apply(mi, mats)
	parent.add_child(mi)
	return mi

## Un profil étiré de a à b : sa hauteur (+Y de la pièce) vers « ydir », sa face (+Z) vers « zdir » ; k = échelle du
## profil (k.y sur la hauteur, k.z sur la saillie). Si ce repère retournait la pièce (miroir), on la pose depuis b.
static func place(parent: Node3D, name: String, a: Vector3, b: Vector3, ydir: Vector3, zdir: Vector3, mats := {},
		k := Vector3.ONE) -> MeshInstance3D:
	var x := b - a
	var y := ydir.normalized() * k.y
	var z := zdir.normalized() * k.z
	if x.cross(y).dot(z) < 0.0:
		a = b
		x = -x
	return put(parent, name, Transform3D(Basis(x, y, z), a), mats)

## Un profil couché (plinthe, corniche, appui…) : dessus vers le haut, face vers « out ».
static func run(parent: Node3D, name: String, a: Vector3, b: Vector3, out: Vector3, mats := {}, k := Vector3.ONE) -> MeshInstance3D:
	return place(parent, name, a, b, Vector3.UP, out, mats, k)

## Plusieurs copies d'une pièce en un seul MultiMesh (barreaux, rails…) : xf = liste de Transform3D.
static func many(parent: Node3D, name: String, xf: Array, mats := {}) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh(name)
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	if mats.size() == 1:
		mmi.material_override = mats.values()[0]
	parent.add_child(mmi)
	return mmi

## Un lot de pièces fixes fusionnées en un seul maillage par matière (peu d'appels de dessin) :
##   var kb := Kit.Batch.new() ; kb.run(...) ; kb.place(...) ; kb.add(...) ; kb.commit(parent)
class Batch:
	var _st := {}                 # matière → SurfaceTool
	var count := 0

	func add(name: String, xf: Transform3D, mats := {}) -> void:
		var am := Kit.mesh(name)
		for i in am.get_surface_count():
			var mat: Material = mats.get(am.surface_get_name(i), am.surface_get_material(i))
			if not _st.has(mat):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				_st[mat] = st
			(_st[mat] as SurfaceTool).append_from(am, i, xf)
		count += 1

	func place(name: String, a: Vector3, b: Vector3, ydir: Vector3, zdir: Vector3, mats := {}, k := Vector3.ONE) -> void:
		var x := b - a
		var y := ydir.normalized() * k.y
		var z := zdir.normalized() * k.z
		if x.cross(y).dot(z) < 0.0:
			a = b
			x = -x
		add(name, Transform3D(Basis(x, y, z), a), mats)

	func run(name: String, a: Vector3, b: Vector3, out: Vector3, mats := {}, k := Vector3.ONE) -> void:
		place(name, a, b, Vector3.UP, out, mats, k)

	func commit(parent: Node3D, node_name := "Kit") -> MeshInstance3D:
		if _st.is_empty(): return null
		var am := ArrayMesh.new()
		for mat in _st:
			var st: SurfaceTool = _st[mat]
			st.commit(am)
			am.surface_set_material(am.get_surface_count() - 1, mat)
		var mi := MeshInstance3D.new()
		mi.name = node_name
		mi.mesh = am
		parent.add_child(mi)
		_st = {}
		return mi

## Une ou plusieurs pièces d'un modèle du catalogue (celles dont le nom commence par « prefix »), fusionnées en un
## maillage (une surface par matière) et ramenées à l'origine : « anchor » = le point de leur boîte (0..1 sur chaque axe)
## mis en (0, 0, 0). Pour les MultiMesh (gouttières, grillages, haies, poteaux, herbes…).
static func part(model: String, prefix: String, anchor := Vector3(0.5, 0.0, 0.5), exact := false) -> ArrayMesh:
	var key := model + "|" + prefix + "|" + str(anchor) + str(exact)
	if _mesh.has(key): return _mesh[key]
	var root := Cat.inst(model)
	var found: ArrayMesh = null
	if root:
		var items := []
		var box := AABB()
		for mi in root.find_children("*", "MeshInstance3D", true, false):
			var nm := String(mi.name)
			if (exact and nm != prefix) or (not exact and not nm.begins_with(prefix)): continue
			var m: Mesh = (mi as MeshInstance3D).mesh
			var xf := _chain(root, mi)
			var bb: AABB = xf * m.get_aabb()
			box = bb if items.is_empty() else box.merge(bb)
			items.append([mi, m, xf])
		if not items.is_empty():
			var shift := Transform3D(Basis(), -(box.position + box.size * anchor))
			var by := {}
			for it in items:
				var m: Mesh = it[1]
				for si in m.get_surface_count():
					var mat: Material = (it[0] as MeshInstance3D).get_surface_override_material(si)
					if mat == null: mat = m.surface_get_material(si)
					if not by.has(mat):
						var st := SurfaceTool.new()
						st.begin(Mesh.PRIMITIVE_TRIANGLES)
						by[mat] = st
					(by[mat] as SurfaceTool).append_from(m, si, shift * (it[2] as Transform3D))
			found = ArrayMesh.new()
			for mat in by:
				(by[mat] as SurfaceTool).commit(found)
				found.surface_set_material(found.get_surface_count() - 1, mat)
		root.free()
	_mesh[key] = found
	return found

## Un MultiMesh d'une pièce (transforms : liste de Transform3D) ; distance d'affichage (0 = toujours).
static func multi(parent: Node3D, mesh: Mesh, xf: Array, vis := 0.0, shadow := true) -> MultiMeshInstance3D:
	if mesh == null or xf.is_empty(): return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	if vis > 0.0:
		mmi.visibility_range_end = vis
		mmi.visibility_range_end_margin = vis * 0.1
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	if not shadow:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	return mmi
