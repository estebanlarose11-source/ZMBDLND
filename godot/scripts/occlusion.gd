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

## Modèles très détaillés (glissières de béton à 60 000 triangles, lampadaires à 30 000…) : ils prennent plus tôt leur
## version simplifiée, faite à l'import, à l'écran comme dans les ombres. Pas les personnages.
## Les versions simplifiées des maillages assemblés par le jeu se calculent sur d'autres fils (jusqu'à 0,2 s chacune : sur le fil du
## jeu, c'était un arrêt de l'image quand on quittait vite le menu) ; ici on ne fait que lire et poser, un peu par image.
static func alleger(root: Node, doux := false) -> int:
	var n := 0
	var faits := {}                      # maillage du jeu → [tâche, ImporterMesh, objets qui s'en servent]
	var t0 := Time.get_ticks_usec(); var arbre := root.get_tree()
	for gi in root.find_children("*", "GeometryInstance3D", true, false):
		if doux and Time.get_ticks_usec() - t0 > 2500:          # pendant le menu : un peu par image, rien n'attend
			await arbre.process_frame
			t0 = Time.get_ticks_usec()
		if not is_instance_valid(gi): continue
		var mesh: Mesh = null
		if gi is MeshInstance3D:
			if (gi as MeshInstance3D).skeleton != NodePath("") and (gi as MeshInstance3D).skin != null: continue
			mesh = (gi as MeshInstance3D).mesh
		elif gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh:
			mesh = (gi as MultiMeshInstance3D).multimesh.mesh
		if not mesh is ArrayMesh or gi.has_meta("detail"): continue
		var t := 0
		for s in mesh.get_surface_count(): t += (mesh as ArrayMesh).surface_get_array_index_len(s) / 3
		if t < 600: continue
		# les maillages assemblés par le jeu (jardins, façades, poteaux) n'avaient aucune version simplifiée
		if not mesh.resource_path.begins_with("res://"):
			if not faits.has(mesh):
				var im := _a_simplifier(mesh)
				faits[mesh] = [WorkerThreadPool.add_task(im.generate_lods.bind(60.0, 25.0, []), false, "versions simplifiées"), im, []] if im else null
			if faits[mesh] != null: faits[mesh][2].append(gi)
		# feuillages : la simplification enlève des feuilles, on ne la prend qu'au loin
		var m0 = mesh.surface_get_material(0)
		if m0 is ShaderMaterial or m0 is BaseMaterial3D and (m0 as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			gi.lod_bias = maxf(gi.lod_bias, 3.0)
			continue
		if t < 5000: continue
		gi.lod_bias = minf(gi.lod_bias, clampf(5000.0 / t, 0.1, 1.0))
		n += 1
	for m in faits:
		if faits[m] == null: continue
		while doux and not WorkerThreadPool.is_task_completed(faits[m][0]): await arbre.process_frame; t0 = Time.get_ticks_usec()
		WorkerThreadPool.wait_for_task_completion(faits[m][0])
		if doux and Time.get_ticks_usec() - t0 > 2500: await arbre.process_frame; t0 = Time.get_ticks_usec()
		_poser(m, faits[m][1].get_mesh(), faits[m][2])
	return n

static func _poser(m: ArrayMesh, r: ArrayMesh, objets: Array) -> void:
	if r == null: return
	r.resource_name = m.resource_name
	for k in m.get_meta_list(): r.set_meta(k, m.get_meta(k))
	for gi in objets:
		if not is_instance_valid(gi): continue
		if gi is MeshInstance3D:
			if (gi as MeshInstance3D).mesh != m: continue
			var mats := []
			for s in m.get_surface_count(): mats.append((gi as MeshInstance3D).get_surface_override_material(s))
			(gi as MeshInstance3D).mesh = r
			for s in mats.size(): (gi as MeshInstance3D).set_surface_override_material(s, mats[s])
		elif (gi as MultiMeshInstance3D).multimesh and (gi as MultiMeshInstance3D).multimesh.mesh == m: (gi as MultiMeshInstance3D).multimesh.mesh = r

static func _a_simplifier(m: ArrayMesh) -> ImporterMesh:
	if m.get_blend_shape_count() > 0 or m.get_surface_count() == 0: return null
	for s in m.get_surface_count():
		if m.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES: return null
		if m.surface_get_format(s) & (Mesh.ARRAY_FORMAT_CUSTOM0 | Mesh.ARRAY_FORMAT_CUSTOM1 | Mesh.ARRAY_FORMAT_BONES): return null
		if m.surface_get_array_index_len(s) == 0: return null
		if not RenderingServer.mesh_get_surface(m.get_rid(), s).get("lods", []).is_empty(): return null
	var im := ImporterMesh.new()
	for s in m.get_surface_count():
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, m.surface_get_arrays(s), [], {}, m.surface_get_material(s), m.surface_get_name(s))
	return im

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
