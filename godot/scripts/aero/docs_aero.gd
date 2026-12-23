extends "res://scripts/documents.gd"
## Les documents de l'aéroport (data/aero.json), posés près de leur repère, sur le meuble qui s'y trouve.
var M: AeroMonde
func build() -> void:
	if _built: return
	_built = true
	for e in AeroHistoire.donnees().docs:
		var d: Dictionary = e.duplicate()
		d.found = false; d.node = null; d.mark = null; d.on = "sur"
		docs.append(d); by_id[d.id] = d
		_poser_doc(d)
	_build_ui()
func _poser_doc(d: Dictionary) -> void:
	if not M.reperes.has(d.at[0]): push_warning("document %s : pas de repère %s" % [d.id, d.at[0]]); return
	var r: Dictionary = M.reperes[d.at[0]]
	var f := Vector2(-sin(r.yaw), -cos(r.yaw)); var c := Vector2(cos(r.yaw), -sin(r.yaw))
	var q := Vector2(r.x, r.z) + f * (0.95 + float(d.at[2])) + c * float(d.at[1])
	# une petite table pliante de l'armée, le papier dessus
	var n := Node3D.new(); n.position = Vector3(q.x, r.n.sol(q.x, q.y), q.y); n.rotation.y = r.yaw; add_child(n)
	var alu := Mat.detail(Color(0.33, 0.36, 0.3), 0.6, 0.5, 18.0); var pied := Mat.detail(Color(0.12, 0.12, 0.12), 0.7, 0.4, 18.0)
	for b in [[Vector3(0.7, 0.03, 0.5), Vector3(0, 0.74, 0), alu], [Vector3(0.025, 0.74, 0.025), Vector3(-0.31, 0.37, -0.21), pied], [Vector3(0.025, 0.74, 0.025), Vector3(0.31, 0.37, -0.21), pied],
			[Vector3(0.025, 0.74, 0.025), Vector3(-0.31, 0.37, 0.21), pied], [Vector3(0.025, 0.74, 0.025), Vector3(0.31, 0.37, 0.21), pied]]:
		var mi := MeshInstance3D.new(); mi.mesh = Bloc.box(b[0], 0.004); mi.position = b[1]; mi.material_override = b[2]; n.add_child(mi)
	var fe := Node3D.new(); n.add_child(fe)
	var pa := MeshInstance3D.new(); var pl := PlaneMesh.new(); pl.size = _paper_size(d.kind); pa.mesh = pl
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.86, 0.82, 0.72); m.roughness = 0.95; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	pa.material_override = m; pa.position = Vector3(0, 0.758, 0); pa.rotation.y = 0.2; fe.add_child(pa)
	var t := Label3D.new(); t.text = String(d.titre).to_upper() + "\n" + String(d.texte).replace("*", "").substr(0, 330); t.font_size = 22; t.pixel_size = 0.00032; t.width = pl.size.x * 0.86 / 0.00032
	t.autowrap_mode = TextServer.AUTOWRAP_WORD; t.modulate = Color(0.12, 0.11, 0.13); t.outline_size = 0; t.shaded = true; t.rotation = Vector3(-PI / 2, 0.2, 0); t.position = Vector3(0, 0.761, 0)
	t.visibility_range_end = 8.0; fe.add_child(t)
	d.p = n.position + Vector3(0, 0.78, 0); d.node = fe; d.niv = r.n
	d.mark = _marker(d.p + Vector3(0, 0.12, 0))
func _near() -> Variant:
	var d = super()
	return d if d == null or d.niv == AeroNiveau.actuel else null
func tick(_dt: float) -> void:
	var P = G.player
	for d in docs:
		if d.mark: d.mark.visible = not d.found and d.niv == AeroNiveau.actuel and Vector2(d.p.x - P.x, d.p.z - P.z).length() < 4.0; d.mark.modulate.a = 0.6
func reset() -> void:
	found.clear()
	for d in docs:
		d.found = false
		if d.node: d.node.visible = true
func from_spot(_id: String) -> Variant: return null
