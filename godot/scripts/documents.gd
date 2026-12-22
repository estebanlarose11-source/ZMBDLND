extends Node3D
## Étape 22 : l'histoire racontée par le décor. Les 20 documents (data/documents.json, faits par tools/documents.py) :
## notes, rapports, mails imprimés, carnets, lettre, photos, affiches punaisées, et 4 dictaphones avec la voix.
##
## Posés à la main dans le décor : « sur » = sur le meuble qui est là (on cherche le vrai dessus du meuble, triangle par
## triangle), « sol », « mur » (punaisé à hauteur d'yeux). Deux sont rangés dans un meuble qu'on fouille (fouille.gd).
## On les lit en grand sur du papier : le jeu s'arrête (G.mode « lire ») ; un dictaphone se lance et se sous-titre,
## sans arrêter le jeu. Ceux qu'on a trouvés se relisent (ou se réécoutent) depuis la pause : « Documents 7/20 ».
## Les écritures sur les murs (« ILS SONT DANS LES GAINES »…) sont aussi faites ici.

const NEAR := 1.6
const MARK := 2.5

var docs: Array = []                  # {id, kind, titre, entete, texte, at, quete, fouille?, dur?, node, mark, p (Vector3), found}
var found: Array = []                 # ids trouvés (sauvegardés)
var by_id := {}
var reading = null                    # document ouvert
var open_t := 0.0
var from_pause := false
var list_open := false
var _built := false

var layer: CanvasLayer
var dim: ColorRect
var sheet: PanelContainer
var sheet_head: Label
var sheet_body: RichTextLabel
var photo_box: VBoxContainer
var photo_tex: TextureRect
var _photos := {}
var photo_cap: Label
var foot: Label
var list_root: Control
var list_box: VBoxContainer
var list_count: Label

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func build() -> void:
	if _built: return
	_built = true
	var f := FileAccess.open("res://data/documents.json", FileAccess.READ)
	if f == null: return
	var data: Dictionary = JSON.parse_string(f.get_as_text())
	for e in data.docs:
		var d: Dictionary = e.duplicate()
		d.found = false
		d.node = null; d.mark = null
		docs.append(d)
		by_id[d.id] = d
		if d.kind == "dictaphone":
			var p := "res://assets/dicta/%s.ogg" % d.id
			G.radio.lines[d.id] = {"txt": d.texte.trim_prefix("« ").trim_suffix(" »"), "dur": float(d.get("dur", 10.0)),
				"who": "DICTA:" + String(d.entete).get_slice("· ", 1).get_slice(",", 0), "s": load(p) if ResourceLoader.exists(p) else null}
		if not d.has("fouille"): _place(d)
	for t in data.tags: _tag(t)
	_build_ui()

# ------------------------------------------------------------------ dans le décor
## E4 : l'index des meubles par cases de 2 m (avant : tous les maillages de la scène parcourus à chaque appel,
## 2 s de chargement). Refait seulement quand un maillage a été ajouté ailleurs que sous les documents.
var _tidx := {}
var _tidx_ok := false
func _added(n: Node) -> void:
	if _tidx_ok and n is MeshInstance3D and not is_ancestor_of(n): _tidx_ok = false

func _index() -> void:
	if _tidx_ok: return
	if not get_tree().node_added.is_connected(_added): get_tree().node_added.connect(_added)
	_tidx_ok = true
	_tidx.clear()
	for mi in G.main.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or m.is_ancestor_of(self) or is_ancestor_of(m): continue
		var bb: AABB = m.global_transform * m.get_aabb()
		if bb.size.x > 9.0 or bb.size.z > 9.0: continue
		for j in range(floori(bb.position.z / 2.0), floori(bb.end.z / 2.0) + 1):
			for i in range(floori(bb.position.x / 2.0), floori(bb.end.x / 2.0) + 1):
				var k := Vector2i(i, j)
				if not _tidx.has(k): _tidx[k] = []
				_tidx[k].append([m, bb])

## Le dessus du meuble sous (x, z) : rayon vers le bas, triangle par triangle, dans les objets proches.
func top_at(x: float, z: float, ymax := 1.5) -> Dictionary:
	var fy := Rues.floor_y(x, z)
	var best := {"y": fy, "on": "sol"}
	var from := Vector3(x, fy + ymax, z)
	_index()
	for e in _tidx.get(Vector2i(floori(x / 2.0), floori(z / 2.0)), []):
		var m: MeshInstance3D = e[0]
		if not is_instance_valid(m) or not m.visible or is_ancestor_of(m): continue
		var bb: AABB = e[1]
		if x < bb.position.x or x > bb.end.x or z < bb.position.z or z > bb.end.z: continue
		if bb.position.y > from.y or bb.end.y < fy + 0.05: continue
		var inv := m.global_transform.affine_inverse()
		var tm := m.mesh.generate_triangle_mesh()
		if tm == null: continue
		var hit: Dictionary = tm.intersect_ray(inv * from, (inv.basis * Vector3.DOWN).normalized())
		if hit.is_empty(): continue
		var hy: float = (m.global_transform * hit.position).y
		if hy > best.y + 0.02 and hy < from.y:
			best = {"y": hy, "on": String(m.get_parent().name if m.name.begins_with("LOD") else m.name)}
	return best

func _paper_size(k: String) -> Vector2:
	return {"photo": Vector2(0.088, 0.107), "note": Vector2(0.21, 0.297), "carnet": Vector2(0.148, 0.21),
		"avis": Vector2(0.42, 0.594), "lettre": Vector2(0.21, 0.297), "dossier": Vector2(0.23, 0.31)}.get(k, Vector2(0.21, 0.297))

func _place(d: Dictionary) -> void:
	var at: Array = d.at
	var x := float(at[0]); var z := float(at[1]); var yaw := float(at[2]); var how := String(at[3])
	var root := Node3D.new()
	add_child(root)
	d.node = root
	if how == "mur":
		root.position = Vector3(x, Rues.floor_y(x, z) + 1.55, z)
		root.rotation.y = yaw
		d.on = "mur"
	else:
		var t := top_at(x, z) if how == "sur" else {"y": Rues.floor_y(x, z), "on": "sol"}
		if at.size() > 4 and how == "sur": t = {"y": Rues.floor_y(x, z) + float(at[4]), "on": "meuble"}      # un comptoir bâti d'un bloc : sa hauteur est écrite
		if how == "sur":
			# la feuille entière sur le meuble : si un coin dépasse le bord, on la pousse vers l'intérieur
			var hs := _paper_size(d.kind) * 0.5 + Vector2(0.02, 0.02)
			for it in 8:
				var push := Vector2.ZERO
				for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
					var o := Vector2(c.x * hs.x, c.y * hs.y).rotated(-yaw)
					var tc := top_at(x + o.x, z + o.y)
					if absf(float(tc.y) - float(t.y)) > 0.03: push -= o.normalized()
				if push == Vector2.ZERO: break
				push = push.normalized() * 0.05
				x += push.x; z += push.y
				t = top_at(x, z)
			d.at = [x, z, yaw, how]
		root.position = Vector3(x, float(t.y) + 0.002, z)
		root.rotation.y = yaw
		d.on = t.on
	if d.kind == "dictaphone":
		_dictaphone(root)
	else:
		var sz := _paper_size(d.kind)
		var m := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = sz
		m.mesh = pm
		var mat := StandardMaterial3D.new()
		var tp := "res://assets/docs/%s.png" % d.id
		mat.albedo_texture = load(tp) if ResourceLoader.exists(tp) else null
		mat.roughness = 0.92
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.material_override = mat
		m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		if how == "mur":
			m.rotation.x = PI / 2                       # debout contre le mur, face à la pièce
			m.position.z = 0.006
			# quatre punaises
			for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				var pin := MeshInstance3D.new()
				pin.mesh = Bloc.cyl(0.006, 0.006, 8, 0.0)
				pin.rotation.x = PI / 2
				pin.position = Vector3(c.x * (sz.x / 2 - 0.02), c.y * (sz.y / 2 - 0.02), 0.01)
				pin.material_override = Mat.detail(Color(0.75, 0.12, 0.1), 0.2, 0.4)
				root.add_child(pin)
		else:
			m.rotation.y = randf_range(-0.12, 0.12)
		root.add_child(m)
	d.p = root.global_position + Vector3(0, 0.05 if how != "mur" else 0.0, 0)
	d.mark = _marker(d.p + (Vector3(sin(yaw), 0, cos(yaw)) * 0.05 if how == "mur" else Vector3(0, 0.08, 0)))

## Petit dictaphone à cassette : boîtier noir, grille du haut-parleur, fenêtre de la cassette, voyant rouge.
func _dictaphone(r: Node3D) -> void:
	if Cat.has("recit/dictaphone"):              # le vrai dictaphone (Sketchfab)
		var dm := Cat.inst("recit/dictaphone"); r.add_child(dm)
		for m in dm.find_children("*", "MeshInstance3D", true, false): (m as MeshInstance3D).gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		return
	var body := Mat.detail(Color(0.08, 0.08, 0.09), 0.2, 0.45, 24.0)
	var grey := Mat.detail(Color(0.3, 0.31, 0.32), 0.6, 0.35, 24.0)
	var b := MeshInstance3D.new(); b.mesh = Bloc.box(Vector3(0.056, 0.022, 0.118), 0.004); b.material_override = body
	b.position.y = 0.011; r.add_child(b)
	for k in 5:
		var g := MeshInstance3D.new(); g.mesh = Bloc.box(Vector3(0.036, 0.002, 0.003), 0.0); g.material_override = grey
		g.position = Vector3(0, 0.0225, -0.04 + k * 0.007); r.add_child(g)
	var w := MeshInstance3D.new(); w.mesh = Bloc.box(Vector3(0.04, 0.002, 0.03), 0.0)
	w.material_override = Mat.detail(Color(0.25, 0.2, 0.16), 0.0, 0.2, 24.0)
	w.position = Vector3(0, 0.0225, 0.022); r.add_child(w)
	for k in 4:
		var bt := MeshInstance3D.new(); bt.mesh = Bloc.box(Vector3(0.009, 0.004, 0.006), 0.001); bt.material_override = grey
		bt.position = Vector3(-0.018 + k * 0.012, 0.012, 0.061); r.add_child(bt)
	var led := MeshInstance3D.new(); led.mesh = Bloc.box(Vector3(0.004, 0.002, 0.004), 0.0)
	var lm := StandardMaterial3D.new(); lm.albedo_color = Color(0.6, 0.05, 0.03); lm.emission_enabled = true
	lm.emission = Color(1.0, 0.1, 0.05); lm.emission_energy_multiplier = 0.6
	led.material_override = lm; led.position = Vector3(0.02, 0.0225, 0.05); r.add_child(led)
	for m in r.find_children("*", "MeshInstance3D", true, false): (m as MeshInstance3D).gi_mode = GeometryInstance3D.GI_MODE_DISABLED

func _marker(p: Vector3) -> Label3D:
	var l := Label3D.new()
	l.text = "•"
	l.font_size = 64
	l.pixel_size = 0.0016
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.modulate = Color(1.0, 0.95, 0.82, 0.0)
	l.shaded = false
	l.position = p
	add_child(l)
	return l

## Une écriture sur un mur : bombe de peinture (texture faite par tools/documents.py), un plan collé au mur.
func _tag(t: Dictionary) -> void:
	var at: Array = t.at
	var x := float(at[0]); var z := float(at[1]); var yaw := float(at[2])
	var w := float(at[4])
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(w, w * 384.0 / 1024.0)
	m.mesh = q
	var mat := StandardMaterial3D.new()
	var tp := "res://assets/docs/%s.png" % t.id
	mat.albedo_texture = load(tp) if ResourceLoader.exists(tp) else null
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	mat.roughness = 0.75
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var n := Vector3(sin(yaw), 0, cos(yaw))
	m.position = Vector3(x, Rues.floor_y(x, z) + float(at[3]), z) + n * 0.012
	m.rotation.y = yaw
	m.name = "Ecrit_" + String(t.id)
	add_child(m)

# ------------------------------------------------------------------ trouver, lire, écouter
func _near() -> Variant:
	var P = G.player
	var me := Vector3(P.x, P.y + 1.0, P.z)
	var look := Vector3(-sin(P.yaw), 0, -cos(P.yaw))
	var best = null
	var bs := 1e9
	for d in docs:
		if d.node == null or d.found and d.kind != "dictaphone": continue
		var to: Vector3 = d.p - me
		var flat := Vector2(to.x, to.z).length()
		if flat > NEAR or absf(to.y) > 1.6: continue
		var face := look.dot(Vector3(to.x, 0, to.z).normalized()) if flat > 0.1 else 1.0
		if face < 0.2: continue
		var s := flat - face
		if s < bs: bs = s; best = d
	return best

func interact() -> Variant:
	if docs.is_empty(): return null
	var d = _near()
	if d == null: return null
	var k := "X" if G.inp.dev == "pad" else G.key_name("utiliser")
	if d.kind == "dictaphone":
		return {"text": func(): return "[b]%s[/b]  Écouter le dictaphone" % k, "use": listen.bind(d)}
	var verb := "Regarder la photo" if d.kind == "photo" else ("Lire l'affiche" if d.on == "mur" else "Lire : " + String(d.titre))
	return {"text": func(): return "[b]%s[/b]  %s" % [k, verb], "use": read.bind(d)}

func _find(d: Dictionary) -> void:
	if d.found: return
	d.found = true
	found.append(d.id)
	if d.mark: d.mark.visible = false
	if d.node and d.kind != "dictaphone" and d.on != "mur": d.node.visible = false     # on l'a ramassé
	G.say("DOCUMENT %d / %d · %s" % [found.size(), docs.size(), ("ÉCHAP" if G.inp.dev != "pad" else "START") + " POUR LES RELIRE"], Color("#d8c8a0"))

## À deux : l'autre joueur l'a trouvé, on peut le relire dans la pause.
func partager(id) -> void:
	for d in docs:
		if String(d.id) != String(id) or d.found: continue
		d.found = true
		found.append(d.id)
		if d.mark: d.mark.visible = false
		if d.node and d.kind != "dictaphone" and d.on != "mur": d.node.visible = false

func listen(d: Dictionary) -> void:
	_find(d)
	var R = G.radio
	R.player.stop(); R.playing = ""
	R.queue.erase(d.id)
	R._start(d.id)
	Sfx.play3d("casier_0", d.p, -16.0, 2.2)          # le clic de la touche

## Le document en grand ; le jeu s'arrête pendant qu'on lit (sauf depuis la pause, où il l'est déjà).
func read(d: Dictionary, pause_list := false) -> void:
	_find(d)
	reading = d
	from_pause = pause_list
	open_t = 0.0
	Sfx.play("pickup", -14.0, 0.7)
	_fill(d)
	layer.visible = true
	list_root.visible = false
	if not pause_list:
		G.mode = "lire"
		G.hud.show_screen("lire")

func close() -> void:
	if reading == null: return
	reading = null
	sheet.visible = false; photo_box.visible = false; dim.visible = false
	Sfx.play("pickup", -16.0, 0.6)
	if from_pause:
		list_root.visible = true
		return
	layer.visible = false
	if G.mode == "lire":
		G.mode = "play"
		G.hud.show_screen("")

## Touches pendant la lecture (main.gd appelle ceci en mode « lire » et dans la pause).
func tick_ui(raw: float, I) -> void:
	open_t += raw
	if reading != null and open_t > 0.25 and (I.pause_p or I.b_p or I.use_p or I.x_p or I.a_p):
		close()

func busy() -> bool:
	return reading != null or list_open

## Dans la pause : Échap ferme d'abord le document, puis la liste.
func back() -> void:
	if reading != null: close()
	elif list_open: close_list()

func from_spot(spot_id: String) -> Variant:
	for d in docs:
		if String(d.get("fouille", "")) == spot_id and not d.found: return d
	return null

func tick(_dt: float) -> void:
	if docs.is_empty() or G.player == null: return
	var P = G.player
	var me := Vector3(P.x, P.y, P.z)
	for d in docs:
		if d.mark == null or d.found: continue
		var dd: float = Vector2(d.p.x - me.x, d.p.z - me.z).length()
		var a := clampf((MARK - dd) / 1.0, 0.0, 1.0) * 0.55
		d.mark.modulate.a = a
		d.mark.visible = a > 0.01

func reset() -> void:
	restore([])

func restore(ids: Array) -> void:
	found.clear()
	for d in docs:
		d.found = String(d.id) in ids
		if d.found: found.append(d.id)
		if d.node: d.node.visible = not d.found or d.kind == "dictaphone" or d.on == "mur"
		if d.mark: d.mark.visible = not d.found and d.mark.modulate.a > 0.01
	if reading != null:
		reading = null
		layer.visible = false

# ------------------------------------------------------------------ la feuille en grand, la liste dans la pause
func _build_ui() -> void:
	layer = CanvasLayer.new()
	layer.layer = 30
	layer.visible = false
	add_child(layer)
	var full := Control.new()
	full.set_anchors_preset(Control.PRESET_FULL_RECT)
	full.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(full)
	dim = ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.02, 0.82)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	full.add_child(dim)
	# la feuille
	sheet = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#ece6d6")
	sb.shadow_color = Color(0, 0, 0, 0.6); sb.shadow_size = 18
	sb.content_margin_left = 54; sb.content_margin_right = 54; sb.content_margin_top = 46; sb.content_margin_bottom = 40
	sheet.add_theme_stylebox_override("panel", sb)
	# centrée par un CenterContainer, comme la photo (le texte ne connaît sa hauteur qu'une fois sa largeur posée)
	var sc := CenterContainer.new()
	sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	sc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	full.add_child(sc)
	sc.add_child(sheet)
	sheet.resized.connect(func(): sheet.pivot_offset = sheet.size / 2.0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	sheet.add_child(v)
	sheet_head = Label.new()
	sheet_head.add_theme_font_override("font", Paint.font("inter_b"))
	sheet_head.add_theme_font_size_override("font_size", 17)
	sheet_head.add_theme_color_override("font_color", Color("#1c1c20"))
	sheet_head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(sheet_head)
	var sep := ColorRect.new(); sep.color = Color(0.2, 0.2, 0.2, 0.7); sep.custom_minimum_size = Vector2(0, 2)
	v.add_child(sep)
	sheet_body = RichTextLabel.new()
	sheet_body.bbcode_enabled = true
	sheet_body.fit_content = true
	sheet_body.scroll_active = false
	sheet_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(sheet_body)
	# la photo
	# centrée par un CenterContainer : la légende (retour à la ligne) ne connaît sa hauteur qu'une fois sa largeur posée
	var pc := CenterContainer.new()
	pc.set_anchors_preset(Control.PRESET_FULL_RECT)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	full.add_child(pc)
	photo_box = VBoxContainer.new()
	photo_box.add_theme_constant_override("separation", 18)
	pc.add_child(photo_box)
	var frame := PanelContainer.new()
	var fb := StyleBoxFlat.new()
	fb.bg_color = Color("#eeebe2"); fb.shadow_color = Color(0, 0, 0, 0.6); fb.shadow_size = 18
	fb.content_margin_left = 22; fb.content_margin_right = 22; fb.content_margin_top = 22; fb.content_margin_bottom = 70
	frame.add_theme_stylebox_override("panel", fb)
	photo_box.add_child(frame)
	photo_tex = TextureRect.new()
	photo_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.add_child(photo_tex)
	photo_cap = Label.new()
	photo_cap.add_theme_font_override("font", Paint.font("serif_i"))
	photo_cap.add_theme_font_size_override("font_size", 24)
	photo_cap.add_theme_color_override("font_color", Color("#e8e0cc"))
	photo_cap.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	photo_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	photo_box.add_child(photo_cap)
	foot = Label.new()
	foot.add_theme_font_override("font", Paint.font("inter_s"))
	foot.add_theme_font_size_override("font_size", 16)
	foot.add_theme_color_override("font_color", Color(0.85, 0.82, 0.75, 0.8))
	foot.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	foot.grow_horizontal = Control.GROW_DIRECTION_BOTH
	foot.position.y = -46
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	full.add_child(foot)
	# la liste (pause)
	list_root = Control.new()
	list_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	list_root.visible = false
	full.add_child(list_root)
	var lbg := ColorRect.new(); lbg.color = Color(0.03, 0.03, 0.03, 0.93); lbg.set_anchors_preset(Control.PRESET_FULL_RECT)
	list_root.add_child(lbg)
	var lv := VBoxContainer.new()
	lv.set_anchors_preset(Control.PRESET_CENTER)
	lv.grow_horizontal = Control.GROW_DIRECTION_BOTH; lv.grow_vertical = Control.GROW_DIRECTION_BOTH
	lv.add_theme_constant_override("separation", 10)
	list_root.add_child(lv)
	list_count = Label.new()
	list_count.add_theme_font_override("font", Paint.font("bebas"))
	list_count.add_theme_font_size_override("font_size", 56)
	list_count.add_theme_color_override("font_color", Color("#e8dcc0"))
	list_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lv.add_child(list_count)
	list_box = VBoxContainer.new()
	list_box.add_theme_constant_override("separation", 4)
	lv.add_child(list_box)
	var close_b := Button.new()
	close_b.text = "Retour"
	close_b.custom_minimum_size = Vector2(180, 40)
	close_b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_b.pressed.connect(close_list)
	lv.add_child(close_b)

func _fill(d: Dictionary) -> void:
	var vs := get_viewport().get_visible_rect().size
	var k := 1.0 if vs.y < 1 else vs.y / 1080.0
	dim.visible = true
	foot.text = ("B / START" if G.inp.dev == "pad" else "%s / ÉCHAP" % G.key_name("utiliser")) + " : reposer" + (" · retour à la liste" if from_pause else "")
	if d.kind == "photo":
		sheet.visible = false
		photo_box.visible = true
		var tp := "res://assets/docs/%s_photo.png" % d.id
		if not _photos.has(tp) and ResourceLoader.exists(tp):
			_photos[tp] = ImageTexture.create_from_image((load(tp) as Texture2D).get_image())   # une copie à part pour l'interface
		photo_tex.texture = _photos.get(tp)
		photo_tex.custom_minimum_size = Vector2(640, 500) * k
		photo_cap.custom_minimum_size = Vector2(720 * k, 0)
		photo_cap.text = String(d.texte)
		photo_cap.add_theme_font_size_override("font_size", int(26 * k))
		return
	photo_box.visible = false
	sheet.visible = true
	var hand: bool = d.kind in ["note", "carnet", "lettre"]
	var col := {"note": Color("#efe5b8"), "carnet": Color("#ebe7da"), "dossier": Color("#e3ecef"), "avis": Color("#f1efe6")}.get(d.kind, Color("#ece8dc")) as Color
	(sheet.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = col
	sheet_head.visible = not hand
	sheet_head.text = String(d.entete)
	sheet_head.add_theme_font_size_override("font_size", int(17 * k))
	var fnt: Font = Paint.font("serif_i") if hand else Paint.font("inter")
	sheet_body.add_theme_font_override("normal_font", fnt)
	sheet_body.add_theme_font_override("bold_font", Paint.font("serif_b") if hand else Paint.font("inter_b"))
	sheet_body.add_theme_font_size_override("normal_font_size", int((25 if hand else 19) * k))
	sheet_body.add_theme_font_size_override("bold_font_size", int((25 if hand else 19) * k))
	sheet_body.add_theme_color_override("default_color", Color("#1f2650") if hand else Color("#1b1b1e"))
	sheet_body.add_theme_constant_override("line_separation", int(6 * k))
	var txt: String = G.acces.fill(String(d.texte)) if G.acces else String(d.texte)
	var parts := txt.split("**")
	var bb := ""
	for i in parts.size(): bb += ("[b]%s[/b]" % parts[i]) if i % 2 == 1 else parts[i]
	sheet_body.text = bb
	sheet.custom_minimum_size = Vector2(700 * k, 0)
	sheet_body.custom_minimum_size = Vector2(700 * k - 108, 0)
	sheet.rotation = deg_to_rad(randf_range(-1.2, 1.2))
	sheet.size = Vector2.ZERO                    # le CenterContainer la remet à sa taille et au centre

func open_list() -> void:
	list_open = true
	layer.visible = true
	list_root.visible = true
	dim.visible = false; sheet.visible = false; photo_box.visible = false
	for c in list_box.get_children(): c.queue_free()
	list_count.text = "DOCUMENTS  %d / %d" % [found.size(), docs.size()]
	var first: Button = null
	var q := 0
	for d in docs:
		if int(d.quete) != q:
			q = int(d.quete)
			var h := Label.new()
			h.text = ["", "SORTIR DU CONFINEMENT", "LE RÉACTEUR", "LA MAISON VALCOURT", "LA PHARMACIE", "L'HÔPITAL", "LE COMMISSARIAT", "LES ÉGOUTS ET LE MÉTRO", "LE CAMP DE L'ARMÉE"][q]
			h.add_theme_font_override("font", Paint.font("inter_k"))
			h.add_theme_font_size_override("font_size", 14)
			h.add_theme_color_override("font_color", Color("#a89a78"))
			list_box.add_child(h)
		var b := Button.new()
		b.flat = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_override("font", Paint.font("inter_s"))
		b.add_theme_font_size_override("font_size", 17)
		if d.found:
			b.text = ("▶  " if d.kind == "dictaphone" else "   ") + String(d.titre)
			b.pressed.connect(_list_pick.bind(d))
			if first == null: first = b
		else:
			b.text = "   — pas encore trouvé —"
			b.disabled = true
			b.add_theme_color_override("font_disabled_color", Color(0.45, 0.43, 0.4))
		list_box.add_child(b)
	if first: first.grab_focus.call_deferred()

func _list_pick(d: Dictionary) -> void:
	if d.kind == "dictaphone":
		var R = G.radio
		R.player.stop(); R.playing = ""
		R._start(d.id)
		R.from_pause = true
	else:
		read(d, true)

func close_list() -> void:
	list_open = false
	list_root.visible = false
	if reading == null: layer.visible = false
	G.hud.show_screen("pause")
