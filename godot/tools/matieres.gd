extends Node
## Les matières faites par le code (StandardMaterial3D.new()…) : l'export ne compile d'avance que les shaders des fichiers. Lancé
## avec ZB_MATIERES=1 pendant un essai sans écran (--histoire, --quartiers…), ceci note chaque réglage différent dans
## data/matieres/ (sans textures : elles ne changent pas le shader) ; l'export les compile alors avec le reste.
const DIR := "res://data/matieres/"
var vus := {}
var t := 0.0
func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(DIR)
	for f in DirAccess.get_files_at(DIR): vus[f.get_basename()] = true
func _process(dt: float) -> void:
	t -= dt
	if t <= 0.0: t = 1.5; passe()
func passe() -> void:
	var l := [get_tree().root]
	while not l.is_empty():
		var n = l.pop_back(); l.append_array(n.get_children())
		for p in n.get_property_list():
			if p.type == TYPE_OBJECT and p.usage & PROPERTY_USAGE_STORAGE: _obj(n.get(p.name))
		if n is MeshInstance3D:
			for i in n.get_surface_override_material_count(): _obj(n.get_surface_override_material(i))
var faits := {}
func _obj(o) -> void:
	if o == null: return
	if o is MultiMesh: o = o.mesh
	if o == null: return
	if o is Mesh:
		if faits.has(o): return
		faits[o] = true
		for i in o.get_surface_count(): _obj(o.surface_get_material(i))
	elif o is Material:
		_mat(o)
		if o.next_pass: _obj(o.next_pass)
func _mat(m: Material) -> void:
	if faits.has(m): return
	faits[m] = true
	if m.resource_path.begins_with("res://") and not m.resource_path.contains("::"): return
	if m is ShaderMaterial:
		if m.shader and m.shader.resource_path == "":
			var h: String = m.shader.code.md5_text().left(12)
			if not vus.has(h):
				vus[h] = true
				FileAccess.open(DIR + h + ".gdshader", FileAccess.WRITE).store_string(m.shader.code)
		return
	# le shader ne dépend que des cases à cocher et des listes de choix, et de la présence de certaines textures
	var r: Material = ClassDB.instantiate(m.get_class())
	var cle := m.get_class()
	for p in m.get_property_list():
		if not (p.usage & PROPERTY_USAGE_STORAGE) or p.name.begins_with("resource_") or p.name in ["script", "render_priority", "next_pass"]: continue
		var v = m.get(p.name)
		if p.type in [TYPE_BOOL, TYPE_INT]:
			r.set(p.name, v)
			if v != ClassDB.class_get_property_default_value(m.get_class(), p.name): cle += "|%s=%s" % [p.name, v]
		elif p.type == TYPE_FLOAT and v != ClassDB.class_get_property_default_value(m.get_class(), p.name) and (p.name in ["grow_amount", "proximity_fade_distance"] or m is ParticleProcessMaterial):
			r.set(p.name, v)
		elif p.type == TYPE_OBJECT and v and m is ParticleProcessMaterial:
			r.set(p.name, v.duplicate(true)); cle += "|" + p.name
	var id := cle.md5_text().left(12)
	if vus.has(id): return
	vus[id] = true
	ResourceSaver.save(r, DIR + id + ".tres")
	print("MATIÈRE ", id, " ", cle.left(150))
