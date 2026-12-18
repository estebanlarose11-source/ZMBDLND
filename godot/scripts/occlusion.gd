class_name Occ
## Occlusion : les murs pleins cachent ce qui est derrière eux, et le moteur ne le dessine pas (aucun changement à
## l'image : seulement ce qu'on ne voit pas de toute façon). Activée dans project.godot
## (rendering/occlusion_culling/use_occlusion_culling).
##
## Règle : un occulteur n'est posé que là où la géométrie est vraiment opaque, sans ouverture, et un peu en retrait de
## sa surface (sinon il cacherait ce qui est posé contre elle).

## Un occulteur fait de pavés (AABB) sous parent ; rien si la liste est vide.
static func boxes(parent: Node3D, name: String, list: Array) -> OccluderInstance3D:
	if list.is_empty():
		return null
	var v := PackedVector3Array()
	var ix := PackedInt32Array()
	for bb: AABB in list:
		if bb.size.x <= 0.0 or bb.size.y <= 0.0 or bb.size.z <= 0.0:
			continue
		var o := v.size()
		var a := bb.position
		var b := bb.end
		for k in 8:
			v.append(Vector3(b.x if k & 1 else a.x, b.y if k & 2 else a.y, b.z if k & 4 else a.z))
		for f in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
			ix.append_array([o + f[0], o + f[1], o + f[2], o + f[0], o + f[2], o + f[3]])
	if ix.is_empty():
		return null
	var occ := ArrayOccluder3D.new()
	occ.set_arrays(v, ix)
	var oi := OccluderInstance3D.new()
	oi.name = name
	oi.occluder = occ
	parent.add_child(oi)
	return oi

## Objets lointains : un petit objet (moins de 3 m) n'est plus dessiné au-delà de la distance où il ne ferait plus
## que 4 pixels de haut en 1080p (champ de 75° : 180 m par mètre de taille, entre 25 et 250 m). Rien de visible ne
## change ; le moteur n'envoie plus des milliers d'objets d'un ou deux pixels (ni leurs ombres). Gardés : ce qui a
## déjà sa distance, ce qui brille (lampes, gyrophares, LED : leur halo se voit de loin), les matières faites par
## shader (vitres, eau), les personnages animés. La distance est aussi rangée dans la méta « vr_far ».
static func cull_small(root: Node) -> int:
	var n := 0
	for gi: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		if gi.visibility_range_end > 0.0 or not gi.visible:
			continue
		var mesh: Mesh = null
		if gi is MeshInstance3D:
			if (gi as MeshInstance3D).skeleton != NodePath(""): continue
			mesh = (gi as MeshInstance3D).mesh
		elif gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh:
			mesh = (gi as MultiMeshInstance3D).multimesh.mesh
		else:
			continue
		if mesh == null or _glows(gi, mesh):
			continue
		var sz: Vector3 = gi.get_aabb().size * gi.global_transform.basis.get_scale().abs()
		var m := maxf(sz.x, maxf(sz.y, sz.z))
		if m >= 3.0 or m <= 0.0:
			continue
		var far := clampf(m * 180.0, 25.0, 250.0)
		gi.visibility_range_end = far
		gi.visibility_range_end_margin = far * 0.08
		gi.set_meta("vr_far", far)
		n += 1
	return n

static func _glows(gi: GeometryInstance3D, mesh: Mesh) -> bool:
	var mats: Array = [gi.material_override]
	for s in mesh.get_surface_count():
		mats.append(mesh.surface_get_material(s))
		if gi is MeshInstance3D: mats.append((gi as MeshInstance3D).get_surface_override_material(s))
	for m in mats:
		if m is ShaderMaterial: return true
		if m is BaseMaterial3D and ((m as BaseMaterial3D).emission_enabled or (m as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and (m as BaseMaterial3D).shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED):
			return true
	return false
