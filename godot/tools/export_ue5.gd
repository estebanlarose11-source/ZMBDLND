
extends RefCounted
## Migration Unreal Engine 5, lot U1 : exporte la carte telle que le jeu la construit, pour la reposer dans Unreal
## aux mêmes coordonnées (branche ue5, unreal/MIGRATION.md).
##
##   godot --headless --path godot -- --export-ue5=../unreal/ZMBLAND/Content/Data/Carte      (ou --export-ue5-stats)
##
## Ce qui sort, dans le dossier donné :
##   - morceaux/<groupe>_<i>_<j>.glb : la géométrie faite par le code (murs, sols, plafonds, maisons, rues, pièces
##     taillées…), fusionnée par case de 64 m et par groupe, sommets en coordonnées du monde (Godot), une surface par
##     matière. Les matières n'ont pas de texture : leur nom « ZM_<matière> » renvoie à data/materiaux.json (refaites
##     en matériaux Unreal) ou à la liste « matieres » de layout_ue.json pour les autres ;
##   - modeles/<id>.glb : chaque modèle du catalogue posé dans la carte, une seule maille (avec ses textures), dans son
##     propre repère : c'est le repère que les modèles de la direction artistique doivent reprendre ;
##   - calibrage.glb : un triangle aux sommets (1,0,0), (0,2,0), (0,0,3) : l'import Unreal le mesure pour savoir
##     comment il a tourné les axes (unreal/ZMBLAND/Content/Python/zmb_import_carte.py) ;
##   - layout_ue.json : les modèles posés (id + transformation), les morceaux, les lumières, les instances multiples,
##     les matières anonymes. Tout en coordonnées Godot (mètres, Y en haut).

const CASE := 64.0
## ce qui n'est pas du décor : personnages, effets, horde, ombres de contact (Unreal les fait seul)
const SKIP_NAMES := ["Zombies", "OmbresContact", "Hud", "HUD"]
## les objets de jeu (portes, objets à ramasser…) : exportés à part, ils deviendront des acteurs aux lots U7–U9
const DYN_OWNERS := ["caches", "docs", "acces", "loot", "quest", "craft", "bruit", "shop"]

static var cat_of := {}            # chemin res:// d'un glb -> id du catalogue
static var stats := {}
static var mats := {}              # matières anonymes : clé -> description
static var placeholders := {}      # clé -> StandardMaterial3D sans texture, nommé ZM_<clé>
static var chunks := {}            # clé de morceau -> {key -> SurfaceTool}
static var chunk_mats := {}        # clé de morceau -> {key -> Material}
static var instances := []
static var used_ids := {}
static var lights := []
static var multis := []
static var skipped := {}
static var jeu_nodes := {}

static func run(main: Node, dir: String, write := true) -> void:
	var t0 := Time.get_ticks_msec()
	for id in Cat.ids():
		var p := Cat.path(id)
		if p != "": cat_of[p] = id
	stats = {"maillages": 0, "sommets": 0, "instances": 0, "multi": 0, "multi_inst": 0, "lumieres": 0, "invisibles": 0}
	var dyn_nodes := {}
	for owner in DYN_OWNERS:
		var n = G.get(owner)
		if n is Node: dyn_nodes[n] = owner
	# lot U7 : portes, corps, armes des caches, documents : des acteurs d'Unreal (tools/jeu_ue5.gd), pas du décor fixe
	jeu_nodes = preload("res://tools/jeu_ue5.gd").dyn_nodes()
	for c in main.get_children():
		_walk(c, String(c.name), dyn_nodes)
	print("EXPORT UE5 relevé : %s · morceaux %d · modèles différents %d · matières anonymes %d · %d ms" % [
		stats, chunks.size(), used_ids.size(), mats.size(), Time.get_ticks_msec() - t0])
	var top := {}
	for k in skipped: top[k] = skipped[k]
	print("EXPORT UE5 écartés : ", top)
	if not write: return
	var abs_dir := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") or dir.begins_with("user://") else dir
	DirAccess.make_dir_recursive_absolute(abs_dir + "/morceaux")
	DirAccess.make_dir_recursive_absolute(abs_dir + "/modeles")
	var out_chunks := []
	for ck in chunks:
		var am := ArrayMesh.new()
		var sts: Dictionary = chunks[ck]
		var names := []
		for mk in sts:
			var st: SurfaceTool = sts[mk]
			st.commit(am)
			am.surface_set_material(am.get_surface_count() - 1, _placeholder(mk, chunk_mats[ck][mk]))
			names.append(mk)
		var f := "morceaux/%s.glb" % ck
		var err := _write_glb(am, abs_dir + "/" + f)
		var nv := 0
		for i in am.get_surface_count(): nv += am.surface_get_array_len(i)
		out_chunks.append({"fichier": f, "groupe": String(ck).split("_")[0], "matieres": names, "sommets": nv, "ok": err == OK})
	var out_models := {}
	for id in used_ids:
		var f := "modeles/%s.glb" % String(id).replace("/", "__")
		var am := _merged_model(id)
		if am == null or am.get_surface_count() == 0:
			print("EXPORT UE5 modèle sans maille fixe (squelette ou vide) : ", id)
			continue
		var err := _write_glb(am, abs_dir + "/" + f)
		out_models[id] = {"fichier": f, "ok": err == OK, "poses": used_ids[id]}
	DirAccess.make_dir_recursive_absolute(abs_dir + "/multiples")
	for key in multi_meshes:
		var e: Array = multi_meshes[key]
		var mesh: Mesh = e[1]
		var sts := {}
		var smats := {}
		for i in mesh.get_surface_count():
			if not _tri(mesh, i): continue
			var m: Material = e[2] if e[2] else mesh.surface_get_material(i)
			var mk := _mat_key(m)
			if not sts.has(mk):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				sts[mk] = st
				smats[mk] = m
			_append(sts[mk], mesh, i, Transform3D.IDENTITY, m)
		var am := ArrayMesh.new()
		for mk in sts:
			(sts[mk] as SurfaceTool).commit(am)
			am.surface_set_material(am.get_surface_count() - 1, _placeholder(mk, smats[mk]))
		if am.get_surface_count() > 0: _write_glb(am, abs_dir + "/" + String(e[0]))
	_write_calibration(abs_dir + "/calibrage.glb")
	# textures à emporter : celles de la bibliothèque des matières et celles des matières anonymes
	var texs := {}
	for mk in placeholders:
		var info := Mat.info(mk)
		for f in ["tex", "repli"]:
			if info.has(f):
				for suf in ["_diff", "_nor", "_arm"]:
					for ext in [".jpg", ".png"]:
						var tp := "res://assets/ph/tex/%s%s%s" % [info[f], suf, ext]
						if FileAccess.file_exists(tp): texs[tp] = true
	for k in mats:
		for f in ["tex", "tex_n"]:
			if mats[k].has(f) and String(mats[k][f]).begins_with("res://"): texs[mats[k][f]] = true
	var layout := {
		"version": 1, "repere": "godot (m, Y en haut)", "case": CASE,
		"morceaux": out_chunks, "modeles": out_models, "poses": instances, "lumieres": lights,
		"multiples": multis, "matieres": mats, "stats": stats, "textures": texs.keys(),
		"bibliotheque": placeholders.keys().filter(func(k): return not Mat.info(k).is_empty()),
	}
	var fa := FileAccess.open(abs_dir + "/layout_ue.json", FileAccess.WRITE)
	fa.store_string(JSON.stringify(layout, "\t"))
	fa.close()
	print("EXPORT UE5 surfaces illisibles : ", failed)
	print("EXPORT UE5 écrit : %d morceaux, %d modèles, %d poses, %d lumières → %s · %d ms" % [
		out_chunks.size(), out_models.size(), instances.size(), lights.size(), abs_dir, Time.get_ticks_msec() - t0])

static func _walk(n: Node, group: String, dyn_nodes: Dictionary) -> void:
	if n is CanvasItem or n is CanvasLayer or n is Camera3D or n is WorldEnvironment: return
	if String(n.name) in SKIP_NAMES or String(n.name).begins_with("Icone") or n == G.player or n == G.fx or n == G.weapons or (G.act2 and n == G.act2.get("horde")):
		skipped[String(n.name)] = skipped.get(String(n.name), 0) + 1
		return
	if jeu_nodes.has(n):
		var k := "jeu-" + String(jeu_nodes[n])
		skipped[k] = skipped.get(k, 0) + 1
		return
	if dyn_nodes.has(n): group = "dyn-" + String(dyn_nodes[n])
	if n is Node3D and not (n as Node3D).visible:
		stats.invisibles += 1
		return
	if n is Node3D and n.scene_file_path != "" and cat_of.has(n.scene_file_path):
		var id: String = cat_of[n.scene_file_path]
		instances.append({"id": id, "t": _xf((n as Node3D).global_transform), "groupe": group})
		used_ids[id] = int(used_ids.get(id, 0)) + 1
		stats.instances += 1
		return
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		_add_mesh(n, group)
	elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh != null:
		_add_multi(n, group)
	elif n is Light3D:
		_add_light(n, group)
	for c in n.get_children():
		_walk(c, group, dyn_nodes)

static func _tri(mesh: Mesh, i: int) -> bool:
	return not (mesh is ArrayMesh) or (mesh as ArrayMesh).surface_get_primitive_type(i) == Mesh.PRIMITIVE_TRIANGLES

## Ajoute une surface à un SurfaceTool, en coordonnées du monde. Toujours par les tableaux décompressés (les maillages
## importés ont des sommets compressés que SurfaceTool ne lit pas), sans tangentes (Unreal les recalcule), os ni canaux
## libres. Les coordonnées de texture sont « cuites » : répétitions par mètre (uv1_scale), plaquage dans le repère du
## monde ou de l'objet (projection sur la face la plus en face) et facteur des coques (uv_mul). Les matières Unreal
## n'ont plus qu'à lire les UV telles quelles.
static var failed := 0
static func _append(st: SurfaceTool, mesh: Mesh, i: int, xf: Transform3D, m: Material) -> void:
	var a := mesh.surface_get_arrays(i)
	if a.size() != Mesh.ARRAY_MAX or a[Mesh.ARRAY_VERTEX] == null:
		failed += 1
		return
	for k in [Mesh.ARRAY_TANGENT, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS, Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3]:
		a[k] = null
	_bake_uv(a, xf, m)
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	if am.get_surface_count() == 0:
		failed += 1
		return
	st.append_from(am, 0, xf)

static func _bake_uv(a: Array, xf: Transform3D, m: Material) -> void:
	var mode := ""
	var sc := Vector3.ONE
	var off := Vector3.ZERO
	if m is BaseMaterial3D:
		var b := m as BaseMaterial3D
		sc = b.uv1_scale; off = b.uv1_offset
		mode = ("monde" if b.uv1_world_triplanar else "objet") if b.uv1_triplanar else "uv"
	elif m is ShaderMaterial:
		var k = (m as ShaderMaterial).get_shader_parameter("uv_mul")
		if k is float or k is int:
			mode = "uv"; sc = Vector3.ONE * float(k)
	if mode == "" or (mode == "uv" and sc == Vector3.ONE and off == Vector3.ZERO): return
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var uv := PackedVector2Array()
	uv.resize(v.size())
	if mode == "uv":
		if a[Mesh.ARRAY_TEX_UV] == null: return
		var src: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		for j in v.size(): uv[j] = Vector2(src[j].x * sc.x + off.x, src[j].y * sc.y + off.y)
	else:
		var nn = a[Mesh.ARRAY_NORMAL]
		for j in v.size():
			var p := v[j]
			var n: Vector3 = nn[j] if nn != null else Vector3.UP
			if mode == "monde":
				p = xf * p
				n = (xf.basis * n)
			var an := n.abs()
			var q: Vector2
			if an.y >= an.x and an.y >= an.z: q = Vector2(p.x, p.z)
			elif an.x >= an.z: q = Vector2(p.z, -p.y)
			else: q = Vector2(p.x, -p.y)
			uv[j] = Vector2(q.x * sc.x + off.x, q.y * sc.y + off.y)
	a[Mesh.ARRAY_TEX_UV] = uv

static func _nv(mesh: Mesh, i: int) -> int:
	if mesh is ArrayMesh: return (mesh as ArrayMesh).surface_get_array_len(i)
	var a := mesh.surface_get_arrays(i)
	return (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() if a.size() > 0 and a[Mesh.ARRAY_VERTEX] != null else 0

static func _xf(t: Transform3D) -> Array:
	# base en colonnes (x, y, z) puis origine : 12 nombres, repère Godot
	var b := t.basis
	return [b.x.x, b.x.y, b.x.z, b.y.x, b.y.y, b.y.z, b.z.x, b.z.y, b.z.z, t.origin.x, t.origin.y, t.origin.z]

static func _surface_mat(mi: GeometryInstance3D, mesh: Mesh, i: int) -> Material:
	if mi.material_override: return mi.material_override
	if mi is MeshInstance3D and (mi as MeshInstance3D).get_surface_override_material(i):
		return (mi as MeshInstance3D).get_surface_override_material(i)
	return mesh.surface_get_material(i)

static func _mat_key(m: Material) -> String:
	if m == null: return "defaut"
	var p := m.resource_path
	if p.begins_with(Mat.DIR): return p.get_file().get_basename()
	var d := _describe(m)
	var k := "anon_%08x" % (hash(JSON.stringify(d)) & 0x7fffffff)
	if not mats.has(k): mats[k] = d
	return k

static func _describe(m: Material) -> Dictionary:
	var d := {"type": m.get_class()}
	if m is BaseMaterial3D:
		var s := m as BaseMaterial3D
		var c := s.albedo_color
		d["couleur"] = [snappedf(c.r, 0.001), snappedf(c.g, 0.001), snappedf(c.b, 0.001), snappedf(c.a, 0.001)]
		d["metal"] = snappedf(s.metallic, 0.01)
		d["rugosite"] = snappedf(s.roughness, 0.01)
		if s.albedo_texture: d["tex"] = s.albedo_texture.resource_path
		if s.normal_enabled and s.normal_texture: d["tex_n"] = s.normal_texture.resource_path
		if s.emission_enabled:
			var e := s.emission
			d["emission"] = [snappedf(e.r, 0.001), snappedf(e.g, 0.001), snappedf(e.b, 0.001), snappedf(s.emission_energy_multiplier, 0.01)]
		if s.uv1_triplanar:
			d["triplanaire"] = "monde" if s.uv1_world_triplanar else "objet"
			d["echelle"] = snappedf(s.uv1_scale.x, 0.001)
		if s.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: d["transparent"] = true
		if s.cull_mode == BaseMaterial3D.CULL_DISABLED: d["double_face"] = true
		if s.vertex_color_use_as_albedo: d["teinte_sommets"] = true
	elif m is ShaderMaterial:
		var sm := m as ShaderMaterial
		d["shader"] = sm.shader.resource_path if sm.shader else ""
		for key in ["tint", "albedo", "color", "couleur"]:
			var v = sm.get_shader_parameter(key)
			if v is Color: d["couleur"] = [snappedf(v.r, 0.001), snappedf(v.g, 0.001), snappedf(v.b, 0.001), 1.0]
	return d

static func _placeholder(key: String, src: Material) -> Material:
	if placeholders.has(key): return placeholders[key]
	var m := StandardMaterial3D.new()
	m.resource_name = "ZM_" + key
	if src is BaseMaterial3D:
		m.albedo_color = (src as BaseMaterial3D).albedo_color
		m.metallic = (src as BaseMaterial3D).metallic
		m.roughness = (src as BaseMaterial3D).roughness
	placeholders[key] = m
	return m

static func _add_mesh(mi: MeshInstance3D, group: String) -> void:
	var mesh := mi.mesh
	var xf := mi.global_transform
	var c := xf * mesh.get_aabb().get_center()
	var ck := "%s_%d_%d" % [group.to_lower().replace(" ", "-").replace("_", "-"), floori(c.x / CASE), floori(c.z / CASE)]
	if not chunks.has(ck):
		chunks[ck] = {}
		chunk_mats[ck] = {}
	stats.maillages += 1
	for i in mesh.get_surface_count():
		if not _tri(mesh, i): continue
		var m := _surface_mat(mi, mesh, i)
		var mk := _mat_key(m)
		if not chunks[ck].has(mk):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			chunks[ck][mk] = st
			chunk_mats[ck][mk] = m
		_append(chunks[ck][mk], mesh, i, xf, m)
		stats.sommets += _nv(mesh, i)

static var multi_meshes := {}      # instance de maille -> [fichier, maille, matière]
static func _add_multi(mmi: MultiMeshInstance3D, group: String) -> void:
	var mm := mmi.multimesh
	if mm.mesh == null or mm.instance_count == 0: return
	var visible_n := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
	var xs := []
	var base := mmi.global_transform
	for i in visible_n:
		xs.append(_xf(base * mm.get_instance_transform(i)))
	var key := mm.mesh.get_instance_id() * 31 + (mmi.material_override.get_instance_id() if mmi.material_override else 0)
	if not multi_meshes.has(key):
		multi_meshes[key] = ["multiples/m%03d.glb" % multi_meshes.size(), mm.mesh, mmi.material_override]
	multis.append({"nom": String(mmi.name), "groupe": group, "fichier": multi_meshes[key][0], "poses": xs})
	stats.multi += 1
	stats.multi_inst += visible_n

static func _add_light(l: Light3D, group: String) -> void:
	var d := {"groupe": group, "nom": String(l.name), "t": _xf(l.global_transform), "couleur": [l.light_color.r, l.light_color.g, l.light_color.b],
		"energie": l.light_energy, "ombres": l.shadow_enabled}
	if l is SpotLight3D:
		d["type"] = "spot"; d["portee"] = (l as SpotLight3D).spot_range; d["angle"] = (l as SpotLight3D).spot_angle
	elif l is OmniLight3D:
		d["type"] = "omni"; d["portee"] = (l as OmniLight3D).omni_range
	else:
		d["type"] = "soleil"
	lights.append(d)
	stats.lumieres += 1

## Un modèle du catalogue en une seule maille, dans son propre repère (matières et textures d'origine).
static func _merged_model(id: String) -> ArrayMesh:
	var root := Cat.inst(id)
	if root == null: return null
	var sts := {}
	var smats := {}
	var stack := [[root, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var e = stack.pop_back()
		var n: Node = e[0]
		var xf: Transform3D = e[1]
		if n is Node3D and n != root: xf = xf * (n as Node3D).transform
		if n is MeshInstance3D and (n as MeshInstance3D).mesh and (n as MeshInstance3D).skin == null:
			var mesh := (n as MeshInstance3D).mesh
			for i in mesh.get_surface_count():
				if not _tri(mesh, i): continue
				var m := _surface_mat(n, mesh, i)
				var k := m.get_instance_id() if m else 0
				if not sts.has(k):
					var st := SurfaceTool.new()
					st.begin(Mesh.PRIMITIVE_TRIANGLES)
					sts[k] = st
					smats[k] = m
				_append(sts[k], mesh, i, xf, m)
		for c in n.get_children():
			stack.append([c, xf])
	var am := ArrayMesh.new()
	for k in sts:
		(sts[k] as SurfaceTool).commit(am)
		am.surface_set_material(am.get_surface_count() - 1, smats[k])
	root.free()
	return am

static func _write_glb(am: ArrayMesh, path: String) -> Error:
	var root := Node3D.new()
	root.name = path.get_file().get_basename()
	var mi := MeshInstance3D.new()
	mi.name = root.name
	mi.mesh = am
	root.add_child(mi)
	mi.owner = root
	var doc := GLTFDocument.new()
	doc.image_format = "JPEG"            # textures des modèles : JPEG (5 à 10 fois plus léger que PNG)
	doc.lossy_quality = 0.85
	var state := GLTFState.new()
	var err := doc.append_from_scene(root, state)
	if err == OK: err = doc.write_to_filesystem(state, path)
	root.free()
	if err != OK: push_error("export UE5 : %s → erreur %d" % [path, err])
	return err

static func _write_calibration(path: String) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3(1, 1, 1).normalized())
	for v in [Vector3(1, 0, 0), Vector3(0, 2, 0), Vector3(0, 0, 3)]:
		st.set_uv(Vector2(v.x, v.y))
		st.add_vertex(v)
	var am := st.commit()
	var m := StandardMaterial3D.new()
	m.resource_name = "ZM_calibrage"
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	am.surface_set_material(0, m)
	_write_glb(am, path)
