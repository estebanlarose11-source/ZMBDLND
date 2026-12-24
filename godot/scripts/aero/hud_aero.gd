extends "res://scripts/hud.gd"
## Le même écran de jeu, avec la carte de l'aéroport (assets/aero_tex/carte.png, 1 point par mètre : tools/aero/carte.gd).
func _init() -> void:
	chapitre = {"n": 2, "nom": "Le Pont aérien", "autre": 1, "vers": "Chapitre 1 : La Brèche",
		"chap": "Revenir au complexe et à la ville. Le jeu se relance ; ta partie du chapitre 2 reste là.",
		"normal": "L'aéroport, du crash de l'hélicoptère au décollage. La partie s'enregistre toute seule à chaque étape.",
		"duo": "Deux PC, dans la même maison ou chacun chez soi avec un code. Ouvrez tous les deux le chapitre 2, puis rejoignez-vous."}

func _focus_mode(k: String) -> void:
	super(k)
	if k == "cont": cont_desc.text = "Reprendre à la dernière étape.\n" + G.sauve.summary()

func show_screen(nm: String) -> void:
	super(nm)
	if nm == "pause": save_b.text = "Sauvegarde : à chaque étape"

# ------------------------------------------------------------------ le suivi des quêtes
var mis_h: Label
var mis_l: Label
var balises: Balises
var jauge: ProgressBar

## Les repères à l'écran : un losange et la distance, au-dessus du but (or : l'histoire, bleu : la quête suivie). Ils s'effacent quand on vise.
class Balises extends Control:
	var l: Array = []                  # [point du monde, couleur]
	var f: Font
	var k := 1.0
	func _draw() -> void:
		var cam: Camera3D = G.camera
		for e in l:
			if cam.is_position_behind(e[0]): continue
			var d: float = Vector2(e[0].x - G.player.x, e[0].z - G.player.z).length()
			var p := cam.unproject_position(e[0]) * size / get_viewport_rect().size
			if d < 6.0 or not Rect2(Vector2.ZERO, size).grow(-30.0).has_point(p): continue
			var c := Color(e[1], 0.85 * k * clampf((d - 6.0) / 6.0, 0.0, 1.0)); var o := Color(0, 0, 0, 0.5 * c.a)
			for w in [[11.0, o], [7.5, c]]: draw_colored_polygon(PackedVector2Array([p + Vector2(0, -w[0]), p + Vector2(w[0], 0), p + Vector2(0, w[0]), p + Vector2(-w[0], 0)]), w[1])
			var t := "%d m" % int(d); var x := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			draw_string_outline(f, p + Vector2(-x / 2.0, 30.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 5, o); draw_string(f, p + Vector2(-x / 2.0, 30.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, c)

func _suivi() -> void:
	var ob := obj_l.get_parent()
	mis_h = _label(ob, "", _ls("inter_k", 14, Color("#6fc3ff"), 2)); mis_l = _label(ob, "", _ls("inter_s", 17, Color("#dce9f2"), 2))
	mis_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; mis_l.custom_minimum_size = Vector2(540, 0)
	balises = Balises.new(); balises.f = _font("inter_k"); balises.mouse_filter = Control.MOUSE_FILTER_IGNORE; balises.set_anchors_preset(Control.PRESET_FULL_RECT)
	var pa := ob.get_parent(); pa.add_child(balises); pa.move_child(balises, 0)
	jauge = ProgressBar.new(); jauge.max_value = 1.0; jauge.show_percentage = false; jauge.mouse_filter = Control.MOUSE_FILTER_IGNORE; jauge.visible = false; pa.add_child(jauge); _at(jauge, 0.5, 0.72, -150, 0, 300, 14)
	for s in [["background", Color(0, 0, 0, 0.55)], ["fill", Color("#ffc23a")]]: var b := StyleBoxFlat.new(); b.bg_color = s[1]; b.set_corner_radius_all(5); jauge.add_theme_stylebox_override(s[0], b)

func cible_quete() -> Variant:
	var m = G.main.missions
	if m == null: return null
	var e: Array = m.ligne(); return e[2] if not e.is_empty() else null

func _process(_dt: float) -> void:
	if G.main == null or G.main.missions == null or not G.main.ready_done or obj_l == null: return
	if mis_h == null: _suivi()
	var m: AeroMissions = G.main.missions; var on: bool = G.mode == "play"
	balises.visible = on
	if not on: return
	var e: Array = m.ligne(); mis_h.visible = not e.is_empty(); mis_l.visible = mis_h.visible
	balises.l = []
	var n: AeroNiveau = AeroNiveau.actuel
	if not e.is_empty():
		mis_h.text = "QUÊTE · " + String(e[0]).to_upper(); mis_l.text = e[1]
		if e[2] != null:
			var d := Vector2(G.player.x, G.player.z).distance_to(e[2])
			if d > 5.0: mis_l.text += "  ·  %d m" % int(d)
			balises.l.append([Vector3(e[2].x, n.sol(e[2].x, e[2].y) + 2.4, e[2].y), Color("#6fc3ff")])
	var t = G.radio.target()
	if t != null: balises.l.append([Vector3(t.x, n.sol(t.x, t.y) + 2.4, t.y), Color("#ffc23a")])
	balises.k = move_toward(balises.k, 0.0 if G.inp.ads or G.cine.actif else 1.0, _dt * 5.0); balises.queue_redraw()
	jauge.visible = m.golf and m.force >= 0.0
	if jauge.visible: jauge.value = m.dose()

## Le journal : l'histoire, puis les quêtes. Un clic sur une quête la suit à l'écran.
func paint_objectives(list: VBoxContainer = null) -> void:
	super(list)
	var ol: VBoxContainer = list if list != null else obj_list
	var deja := ol.get_child_count()
	var m: AeroMissions = G.main.missions
	if m == null: return
	var fin: int = AeroMissions.LISTE.keys().filter(m.finie).size()
	_gap(ol, 12); _label(ol, "QUÊTES DE L'AÉROPORT · %d SUR %d" % [fin, AeroMissions.LISTE.size()], _ls("inter_k", 14, Color("#6fc3ff"), 1))
	for etat in [1, 2, 0]:
		for id in AeroMissions.LISTE:
			var k: int = 2 if m.finie(id) else (1 if m.a(id) else 0)
			if k != etat: continue
			var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 10); ol.add_child(row)
			var ic := TextureRect.new(); ic.texture = _step_icon(k); ic.custom_minimum_size = Vector2(20, 20); ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED; row.add_child(ic)
			var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 0); row.add_child(v)
			var on: bool = m.suivie == id
			_label(v, AeroMissions.LISTE[id][0] + ("   ◆ SUIVIE" if on else "") if k > 0 else "???", _ls("inter_b", 17, Color("#6fc3ff") if on else (Color("#8fd16f") if k == 2 else (Color("#f1ead6") if k == 1 else Color("#77725f"))), 1))
			if k < 2:
				var t := _label(v, m.etat(id)[0] if k == 1 else AeroMissions.LISTE[id][1], _ls("inter_s", 15, Color("#cfc7b6") if k == 1 else Color("#8d8778"), 1)); t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; t.custom_minimum_size = Vector2(460, 0)
			if k == 1 and list != null:
				var b := Button.new(); b.text = "Ne plus suivre" if on else "Suivre"; b.focus_mode = Control.FOCUS_NONE; b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; b.add_theme_font_size_override("font_size", 15); row.add_child(b)
				for q in ["normal", "hover", "pressed"]: var bx := StyleBoxFlat.new(); bx.bg_color = Color("#6fc3ff", 0.34 if q == "hover" else 0.16); bx.set_corner_radius_all(4); bx.set_content_margin_all(7); bx.content_margin_left = 14; bx.content_margin_right = 14; b.add_theme_stylebox_override(q, bx)
				b.pressed.connect(func(): m.changer_suivie(id); paint_objectives.call_deferred(list))
	_gap(ol, 14)
	for i in deja: ol.move_child(ol.get_child(0), -1)              # l'histoire passe dessous

func show_over() -> void:
	super()
	if G.win: over_title.text = "FIN DU CHAPITRE 2"
	over_ref.text = "Dernière étape"

func refresh_map() -> void:
	map_dirty = false
	if map_tex != null: return
	var p := "res://assets/aero_tex/carte.png"
	var t: Texture2D = load(p) if ResourceLoader.exists(p) else null
	map_img = t.get_image() if t else Image.create(64, 64, false, Image.FORMAT_RGBA8)
	if map_img.is_compressed(): map_img.decompress()
	map_tex = ImageTexture.create_from_image(map_img)
	map_mat.set_shader_parameter("map", map_tex)
	map_mat.set_shader_parameter("origin", Vector2(AeroMonde.X0, AeroMonde.Z0))
	map_mat.set_shader_parameter("size", Vector2(AeroMonde.X1 - AeroMonde.X0, AeroMonde.Z1 - AeroMonde.Z0))
