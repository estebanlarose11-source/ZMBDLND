extends CanvasLayer
## Affichage en jeu (HUD) et écrans : chargement, titre (choix du mode), pause (réglages + mode démo), fin de partie.
## Même contenu que src/ui/hud.js et src/shell.html de la version web. Tout est construit ici, en code.

const OBJ_GOLD := Color("#e0b020")
const CREAM := Color("#f3ead2")
const SAND := Color("#cfc5ae")
const RED := Color("#c0110d")
const GREEN := Color("#8cff5c")

var boss_p: Control                    # barre de vie du Colosse (en haut de l'écran)
var boss_fill: ColorRect
var boss_lag: ColorRect
var boss_name: Label
var boss_shown := 0.0
var docs_b: Button                      # étape 22 : « Documents 7/20 » dans la pause
var sub_who: Label                     # qui parle à la radio (Roussel ou le docteur Valcourt)
var root: Control
var hud: Control
var screens := {}
var cur_screen := ""

# HUD
var fx_rect: ColorRect
var mvt: Mouvement                    # le flou de mouvement
var fx_mat: ShaderMaterial
var cross: Cross
var scope_rect: ColorRect
var scope_mat: ShaderMaterial
var obj_l: Label
var obj_h: Label
var obj_flash := 0.0
var map_rect: ColorRect
var map_mat: ShaderMaterial
var map_over: Control
var map_img: Image
var map_tex: ImageTexture
var map_dirty := true
var sub_p: PanelContainer
var sub_l: Label
## Mini-carte : rectangle en bas à gauche, vue un peu couchée (mêmes nombres dans shaders/minimap.gdshader).
const MAP_PX := Vector2(330, 200)
const MAP_CY := 0.64
const MAP_TILT := 0.24
var zone_l: Label
var zone_fv: FontVariation
var zone_t := 0.0
var msg_l: Label
var msg_t := 9.0
var tip_l: Label
var prompt_p: PanelContainer
var hold_back: ColorRect           # barre de fouille (étape 21)
var hold_fill: ColorRect
var prompt_r: RichTextLabel
var prompt_last := ""
var thr_l: Label
var thr_fill: ColorRect
var thr_bar: Panel
var clock_l: Label
var kills_l: Label
var pts_l: Label
var pops: Control
var pop_list: Array = []
var wname_l: Label
var thr_box: Control
var _thr_t := 0.0
var _thr_txt := ""
var mag_l: Label
var res_l: Label
var cond_l: Label                # H5 : chargeurs, cartouches en vrac, arme enrayée, garnir
var bless_l: Label               # H6 : plaies, jambe, infection (au-dessus de la vie)
var hp_back: Panel
var hp_fill: ColorRect
var hp_lag: ColorRect             # la vie qu'on vient de perdre
var ami_box: VBoxContainer        # à deux : le nom et la vie du coéquipier
var ami_l: Label
var ami_back: Panel
var ami_fill: ColorRect
var med_l: Label                     # trousses de soin portées (TROUSSES ×2)
var bat_l: Label                     # piles de la lampe (LAMPE 64 %)
var med_hint_t := 0.0
var inv_h: Label
var inv_slots := {}
var inv_row: HBoxContainer            # les 3 pièces du plan (cachées une fois le courant revenu)
var bag_l: Label                      # étape 14 bis f : les objets de quête portés (clé, stabilisant, plan…)
var bag_shown := "-"
var perks_box: HBoxContainer
var craft_box: VBoxContainer          # pièces de craft (craft.gd) : une ligne par arme commencée
var craft_sig := "-"
var bench_grid: GridContainer         # menu de l'établi
var perks_shown := ""
var fps_l: Label
var show_fps := false
var load_l: Label
var load_bar: ProgressBar

# écrans
var mode_cards := {}
var sel_mode := "normal"
var cont_desc: Label                 # écran titre : ce que contient la sauvegarde
var key_btns := {}                    # pause : un bouton par touche à changer
var key_wait := ""                    # action dont on attend la nouvelle touche
var key_ms := 0                       # quand la touche a été prise (l'Échap ne doit pas fermer la pause en même temps)
var over_rec: Label
var pause_l: Label
var cheat_rows: Array = []            # les triches : en visite libre seulement
var pause_obj: Control               # pause : la liste des objectifs (cachée quand on vient de l'écran titre)
var pause_row: Control
var pause_ret: Control
var save_b: Button                   # pause : Sauvegarder
var set_rows := {}
var over_title: Label
var over_grid: GridContainer
var demo_row: Control
var q_btn: OptionButton
var q_note: Label
var obj_list: VBoxContainer
var over_ref: Button                 # H7 : fin de partie · reprendre au dernier refuge
var black: ColorRect                 # H7 : l'écran qui s'éteint quand on dort

class Cross extends Control:
	var s := 10.0
	var a := 1.0
	var hit_t := 0.0
	var kill := false
	var head := false
	var pop := 0.0             # petit bond de la marque (plus fort à la tête)
	func _draw() -> void:
		var w := 2.0
		var L := 10.0
		if a > 0.01:
			var c := Color(1, 1, 1, 0.92 * a)
			var sh := Color(0, 0, 0, 0.55 * a)
			for r in [Rect2(-w / 2, -s - L, w, L), Rect2(-w / 2, s, w, L), Rect2(-s - L, -w / 2, L, w), Rect2(s, -w / 2, L, w)]:
				draw_rect(Rect2(r.position + Vector2(1, 1), r.size), sh)
				draw_rect(r, c)
			draw_rect(Rect2(-1, -1, 2, 2), Color(1, 1, 1, 0.6 * a))
		if hit_t > 0.0:
			# marque de touche : blanche ; à la tête : orangée, plus grande, avec des crochets ; abattu : rouge
			var hc := Color("#ff3b2f") if kill else (Color("#ffb21e") if head else Color.WHITE)
			hc.a = clampf(hit_t / 0.1, 0.0, 1.0)
			var r0 := (10.0 if head else 9.0) + pop * 5.0
			var r1 := (26.0 if head else 20.0) + pop * 7.0
			var lw := 3.2 if head else 2.5
			for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
				var n: Vector2 = d.normalized()
				draw_line(n * r0 + Vector2(1, 1), n * r1 + Vector2(1, 1), Color(0, 0, 0, hc.a * 0.6), lw)
				draw_line(n * r0, n * r1, hc, lw)
			if head:
				# crochets autour : on sait sans regarder que c'était la tête
				var R := 31.0 + pop * 8.0
				for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
					var c: Vector2 = d * R * 0.72
					for e in [Vector2(-d.x, 0), Vector2(0, -d.y)]:
						draw_line(c + Vector2(1, 1), c + e * 9.0 + Vector2(1, 1), Color(0, 0, 0, hc.a * 0.6), 2.4)
						draw_line(c, c + e * 9.0, hc, 2.4)


## Ce qui se dessine par-dessus la mini-carte : le joueur, les zombies proches, le repère de l'objectif, le nord.
class MapOver extends Control:
	var obj = null              # position (pixels) du repère, ou null
	var obj2 = null             # la quête suivie (chapitre 2) : point bleu
	var obj2_out := false
	var obj_out := false        # repère hors de la carte : flèche sur le bord
	var amis: Array = []        # à deux : [position, hors carte, cap à l'écran, à terre]
	var north := Vector2.ZERO
	var me := Vector2.ZERO
	var t := 0.0
	var font: Font

	func _fleche(p: Vector2, d: Vector2, col: Color, k := 1.0) -> void:
		var q := Vector2(-d.y, d.x)
		var pts := PackedVector2Array([p + d * 11.0 * k, p - d * 8.0 * k + q * 7.5 * k, p - d * 4.0 * k, p - d * 8.0 * k - q * 7.5 * k])
		var om := PackedVector2Array()
		for v in pts: om.append(v + (v - p) * 0.28 + Vector2(0, 1))
		draw_colored_polygon(om, Color(0, 0, 0, 0.55))
		draw_colored_polygon(pts, col)

	func _bord(p: Vector2, col: Color) -> void:
		var d := (p - me).normalized()
		var q := Vector2(-d.y, d.x)
		draw_circle(p, 10.0, Color(0, 0, 0, 0.6))
		draw_colored_polygon(PackedVector2Array([p + d * 8.0, p - d * 4.0 + q * 6.0, p - d * 4.0 - q * 6.0]), col)

	func _draw() -> void:
		if obj2 != null:
			var b := Color("#6fc3ff")
			if obj2_out: _bord(obj2, b)
			else: draw_circle(obj2, 7.0, Color(0, 0, 0, 0.6)); draw_circle(obj2, 5.0, b)
		if obj != null:
			var p: Vector2 = obj
			var k := 0.5 + 0.5 * sin(t * 5.0)
			var gold := Color("#ffc23a")
			if obj_out: _bord(p, gold)
			else:
				draw_arc(p, 9.0 + k * 6.0, 0, TAU, 28, Color(gold, 0.7 * (1.0 - k)), 2.0, true)
				draw_circle(p, 7.0, Color(0, 0, 0, 0.6))
				draw_circle(p, 5.0, gold)
		for a in amis:
			var col := Color("#ff5a40") if a[3] else Color("#58c8ff")
			if a[1]: _bord(a[0], col)
			else: _fleche(a[0], a[2], col, 0.85)
		_fleche(me, Vector2.UP, Color.WHITE)
		if font:
			draw_circle(north, 10.0, Color(0.04, 0.05, 0.06, 0.8))
			draw_string(font, north + Vector2(-5.0, 5.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#f2efe6"))


# ------------------------------------------------------------------ outils
func _font(n: String) -> Font:
	return Paint.font(n)

func _ls(font: String, size: int, col: Color, shadow := 2, outline := 0) -> LabelSettings:
	var s := LabelSettings.new()
	s.font = _font(font)
	s.font_size = size
	s.font_color = col
	if shadow > 0:
		s.shadow_color = Color(0, 0, 0, 0.85)
		s.shadow_offset = Vector2(shadow, shadow)
		s.shadow_size = 1
	if outline > 0:
		s.outline_size = outline
		s.outline_color = Color(0, 0, 0, 0.6)
	return s

func _label(parent: Node, text: String, ls: LabelSettings, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.label_settings = ls
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

## place un contrôle par rapport à un point d'ancrage (fractions de l'écran) avec un décalage en pixels
func _at(c: Control, ax: float, ay: float, x: float, y: float, w := 0.0, h := 0.0, gx := Control.GROW_DIRECTION_END, gy := Control.GROW_DIRECTION_END) -> void:
	c.anchor_left = ax; c.anchor_right = ax; c.anchor_top = ay; c.anchor_bottom = ay
	c.offset_left = x; c.offset_top = y; c.offset_right = x + w; c.offset_bottom = y + h
	c.grow_horizontal = gx; c.grow_vertical = gy

func _box(bg: Color, border := Color(0, 0, 0, 0), bw := 0, radius := 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.anti_aliasing = true
	return s

func _full(c: Control) -> void:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.offset_left = 0; c.offset_top = 0; c.offset_right = 0; c.offset_bottom = 0


# ------------------------------------------------------------------ construction
func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	_full(root)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var th := Theme.new()
	th.default_font = _font("inter")
	th.default_font_size = 18
	root.theme = th
	add_child(root)
	_build_hud()
	_build_title()
	_build_credits()
	_build_duo()
	_build_pause()
	_build_over()
	black = ColorRect.new()
	black.color = Color(0, 0, 0, 0)
	_full(black)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(black)
	_build_bench()
	_build_troc()
	_build_sac()
	_build_load()
	G.message.connect(_on_message)
	G.hit.connect(_on_hit)
	G.kill.connect(_on_kill)
	G.spike.connect(_on_spike)
	G.zone_enter.connect(_on_zone)
	G.gun_taken.connect(_on_gun)
	G.zone_opened.connect(func(_z): map_dirty = true)
	show_fps = "--fps" in OS.get_cmdline_user_args()


## Une barre de vie : fond sombre aux bords ronds, 4 quarts (la vie ne remonte seule que jusqu'au haut du sien).
func _vie(parent: Node, w: float, h: float) -> Panel:
	var p := Panel.new()
	p.custom_minimum_size = Vector2(w, h)
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.add_theme_stylebox_override("panel", _box(Color(0.02, 0.025, 0.03, 0.72), Color(1, 1, 1, 0.22), 1, 4))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	for k in ["lag", "fill"]:
		var f := ColorRect.new()
		f.position = Vector2(2, 2)
		f.size = Vector2(w - 4.0, h - 4.0)
		f.color = Color("#e9e6de") if k == "fill" else Color("#d8361c")
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(f)
		p.set_meta(k, f)
	for q in [1, 2, 3]:
		var tk := ColorRect.new()
		tk.color = Color(0.02, 0.025, 0.03, 0.9)
		tk.position = Vector2(w * 0.25 * q - 1.0, 1)
		tk.size = Vector2(2, h - 2.0)
		p.add_child(tk)
	return p


func _build_hud() -> void:
	hud = Control.new()
	_full(hud)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hud)
	# voile plein écran : vignette, blessure, alarme, direction du coup
	fx_rect = ColorRect.new()
	_full(fx_rect)
	fx_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx_mat = ShaderMaterial.new()
	fx_mat.shader = load("res://shaders/hud_fx.gdshader")
	fx_rect.material = fx_mat
	hud.add_child(fx_rect)
	mvt = Mouvement.new(); mvt.name = "Mouvement"; add_child(mvt)
	# lunette du fusil de précision (par-dessus l'image, sous le reste de l'écran)
	scope_rect = ColorRect.new()
	_full(scope_rect)
	scope_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scope_mat = ShaderMaterial.new()
	scope_mat.shader = load("res://shaders/scope.gdshader")
	scope_rect.material = scope_mat
	scope_rect.visible = false
	hud.add_child(scope_rect)
	cross = Cross.new()
	_at(cross, 0.5, 0.5, 0, 0)
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(cross)
	# mini-carte : un rectangle en bas à gauche
	map_rect = ColorRect.new()
	_at(map_rect, 0, 1, 34, -34 - MAP_PX.y, MAP_PX.x, MAP_PX.y)
	map_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_mat = ShaderMaterial.new()
	map_mat.shader = load("res://shaders/minimap.gdshader")
	map_mat.set_shader_parameter("px", MAP_PX)
	map_mat.set_shader_parameter("cy", MAP_CY)
	map_mat.set_shader_parameter("tilt", MAP_TILT)
	map_rect.material = map_mat
	hud.add_child(map_rect)
	map_over = MapOver.new()
	map_over.clip_contents = true
	_at(map_over, 0, 1, 34, -34 - MAP_PX.y, MAP_PX.x, MAP_PX.y)
	map_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(map_over)
	# en haut à gauche : la vie, celle du coéquipier (à deux), puis l'objectif
	var ob := VBoxContainer.new()
	_at(ob, 0, 0, 34, 30, 560, 90)
	ob.add_theme_constant_override("separation", 3)
	ob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(ob)
	hp_back = _vie(ob, 320.0, 14.0)
	hp_fill = hp_back.get_meta("fill")
	hp_lag = hp_back.get_meta("lag")
	bless_l = _label(ob, "", _ls("inter_k", 14, Color("#ff7a5a"), 2))
	ami_box = VBoxContainer.new()
	ami_box.add_theme_constant_override("separation", 2)
	ami_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ob.add_child(ami_box)
	ami_l = _label(ami_box, "", _ls("inter_s", 14, Color("#58c8ff"), 2))
	ami_back = _vie(ami_box, 200.0, 7.0)
	ami_fill = ami_back.get_meta("fill")
	ami_fill.color = Color("#58c8ff")
	ami_box.visible = false
	var sp := Control.new(); sp.custom_minimum_size = Vector2(0, 8); ob.add_child(sp)
	obj_h = _label(ob, "OBJECTIF", _ls("inter_k", 15, Color("#f0a020"), 2))
	obj_l = _label(ob, "", _ls("inter_s", 20, Color("#f1ead6"), 2))
	obj_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	obj_l.custom_minimum_size = Vector2(540, 0)
	# sous-titres de la radio (en bas, au milieu)
	sub_p = PanelContainer.new()
	var ss := _box(Color(0, 0, 0, 0.62), Color(0.95, 0.75, 0.3, 0.35), 1, 8)
	ss.content_margin_left = 22; ss.content_margin_right = 22; ss.content_margin_top = 10; ss.content_margin_bottom = 12
	sub_p.add_theme_stylebox_override("panel", ss)
	_at(sub_p, 0.5, 1, -500, -300, 1000, 0)
	sub_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(sub_p)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 4)
	sub_p.add_child(sv)
	sub_who = _label(sv, "ROUSSEL · RADIO", _ls("inter_k", 14, Color("#f0b040"), 1))
	sub_l = _label(sv, "", _ls("inter_s", 21, Color("#f3ead2"), 2))
	sub_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_l.custom_minimum_size = Vector2(956, 0)
	sub_p.modulate.a = 0.0
	# barre de vie du Colosse (quête 5), en haut au milieu
	boss_p = Control.new()
	_at(boss_p, 0.5, 0, -360, 92, 720, 46)
	boss_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(boss_p)
	var bl := _label(boss_p, "LE COLOSSE", _ls("bebas", 30, Color("#ff5a40"), 3), HORIZONTAL_ALIGNMENT_CENTER)
	boss_name = bl
	_at(bl, 0, 0, 0, -6, 720, 30)
	var bg := ColorRect.new(); bg.color = Color(0, 0, 0, 0.6)
	_at(bg, 0, 0, 0, 28, 720, 14)
	boss_p.add_child(bg)
	boss_lag = ColorRect.new(); boss_lag.color = Color("#f0d0a0")
	_at(boss_lag, 0, 0, 2, 30, 716, 10)
	boss_p.add_child(boss_lag)
	boss_fill = ColorRect.new(); boss_fill.color = Color("#c81e14")
	_at(boss_fill, 0, 0, 2, 30, 716, 10)
	boss_p.add_child(boss_fill)
	var mid := ColorRect.new(); mid.color = Color(1, 1, 1, 0.55)      # 50 % : la phase enragée commence là
	_at(mid, 0, 0, 359, 27, 2, 16)
	boss_p.add_child(mid)
	boss_p.modulate.a = 0.0
	# inventaire (en haut à droite)
	var inv := VBoxContainer.new()
	_at(inv, 1, 0, -420, 22, 396, 200, Control.GROW_DIRECTION_BEGIN)
	inv.alignment = BoxContainer.ALIGNMENT_BEGIN
	inv.add_theme_constant_override("separation", 8)
	inv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(inv)
	inv_h = _label(inv, "PIÈCES DU PLAN · 0/3", _ls("inter_k", 15, Color("#e0d6bc")), HORIZONTAL_ALIGNMENT_RIGHT)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 10)
	inv.add_child(row)
	inv_row = row
	bag_l = _label(inv, "", _ls("inter_s", 14, SAND, 1), HORIZONTAL_ALIGNMENT_RIGHT)
	bag_l.visible = false
	for one in G.D.ITEMS:
		var p := PanelContainer.new()
		p.custom_minimum_size = Vector2(84, 96)
		p.add_theme_stylebox_override("panel", _box(Color(0, 0, 0, 0.45), Color(1, 1, 1, 0.15), 2, 9))
		row.add_child(p)
		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 2)
		p.add_child(v)
		var tr := TextureRect.new()
		tr.custom_minimum_size = Vector2(62, 62)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		v.add_child(tr)
		var nm: String = one.name
		var short: String = one.get("short", nm.replace("Le ", "").replace("La ", "").replace("la ", ""))
		var l := _label(v, short, _ls("inter_s", 12, SAND, 1), HORIZONTAL_ALIGNMENT_CENTER)
		l.clip_text = true
		l.custom_minimum_size = Vector2(78, 0)
		inv_slots[one.id] = {"p": p, "tex": tr, "l": l, "st": ""}
	perks_box = HBoxContainer.new()
	perks_box.alignment = BoxContainer.ALIGNMENT_END
	perks_box.add_theme_constant_override("separation", 6)
	inv.add_child(perks_box)
	craft_box = VBoxContainer.new()
	craft_box.add_theme_constant_override("separation", 2)
	craft_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inv.add_child(craft_box)
	# menace (au-dessus de la mini-carte)
	var thr := VBoxContainer.new()
	_at(thr, 0, 1, 36, -34 - MAP_PX.y - 46, 340, 40)      # juste au-dessus de la carte
	thr.add_theme_constant_override("separation", 7)
	thr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(thr)
	thr_l = _label(thr, "MENACE · FAIBLE", _ls("inter_k", 17, Color("#7fd36a")))
	thr_bar = Panel.new()
	thr_bar.custom_minimum_size = Vector2(330, 10)
	thr_bar.add_theme_stylebox_override("panel", _box(Color(0, 0, 0, 0.55), Color(1, 1, 1, 0.12), 1, 5))
	thr.add_child(thr_bar)
	thr_fill = ColorRect.new()
	thr_fill.position = Vector2(1, 1)
	thr_fill.size = Vector2(6, 8)
	thr_bar.add_child(thr_fill)
	var sub := HBoxContainer.new()
	sub.add_theme_constant_override("separation", 18)
	thr.add_child(sub)
	clock_l = _label(sub, "00:00", _ls("inter_b", 17, Color("#e8e2d0")))
	kills_l = _label(sub, "0 éliminés", _ls("inter", 17, Color("#c9c2b0")))
	sub.visible = false                 # le temps et les éliminés : dans l'écran de fin seulement, ce n'est pas une borne d'arcade
	thr_box = thr
	# biens à troquer (H2 : à la place des Z-Dollars, en bas à droite) et arme
	pts_l = _label(hud, "", _ls("inter_k", 17, SAND, 2), HORIZONTAL_ALIGNMENT_RIGHT)
	_at(pts_l, 1, 1, -460, -246, 420, 30, Control.GROW_DIRECTION_BEGIN)
	pops = Control.new()
	_at(pops, 1, 1, -44, -270, 0, 0)
	pops.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(pops)
	wname_l = _label(hud, "", _ls("inter_b", 17, SAND, 1), HORIZONTAL_ALIGNMENT_RIGHT)
	_at(wname_l, 1, 1, -560, -150, 520, 24, Control.GROW_DIRECTION_BEGIN)
	var am := HBoxContainer.new()
	_at(am, 1, 1, -560, -130, 520, 80, Control.GROW_DIRECTION_BEGIN)
	am.alignment = BoxContainer.ALIGNMENT_END
	am.add_theme_constant_override("separation", 10)
	am.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(am)
	mag_l = _label(am, "8", _ls("bebas", 74, Color.WHITE, 3))
	res_l = _label(am, "/ 64", _ls("bebas", 36, SAND, 2))
	res_l.size_flags_vertical = Control.SIZE_SHRINK_END
	res_l.custom_minimum_size = Vector2(0, 62)
	res_l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	cond_l = _label(hud, "", _ls("inter_k", 15, SAND, 2), HORIZONTAL_ALIGNMENT_RIGHT)
	_at(cond_l, 1, 1, -560, -34, 520, 20, Control.GROW_DIRECTION_BEGIN)
	med_l = _label(hud, "", _ls("inter_b", 16, Color("#cfd8c4"), 2), HORIZONTAL_ALIGNMENT_RIGHT)
	_at(med_l, 1, 1, -700, -216, 660, 24, Control.GROW_DIRECTION_BEGIN)
	bat_l = _label(hud, "", _ls("inter_b", 16, Color("#b9c6cf"), 2), HORIZONTAL_ALIGNMENT_RIGHT)
	_at(bat_l, 1, 1, -700, -190, 660, 24, Control.GROW_DIRECTION_BEGIN)
	# texte d'action (porte, achat…)
	prompt_p = PanelContainer.new()
	var ps := _box(Color(0, 0, 0, 0.58), Color(1, 1, 1, 0.07), 1, 8)
	ps.content_margin_left = 20; ps.content_margin_right = 20; ps.content_margin_top = 9; ps.content_margin_bottom = 9
	prompt_p.add_theme_stylebox_override("panel", ps)
	_at(prompt_p, 0.5, 0.645, 0, 0, 0, 0, Control.GROW_DIRECTION_BOTH)
	prompt_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(prompt_p)
	prompt_r = RichTextLabel.new()
	prompt_r.bbcode_enabled = true
	prompt_r.fit_content = true
	prompt_r.autowrap_mode = TextServer.AUTOWRAP_OFF
	prompt_r.scroll_active = false
	prompt_r.add_theme_font_override("normal_font", _font("inter_s"))
	prompt_r.add_theme_font_override("bold_font", _font("inter_k"))
	prompt_r.add_theme_font_size_override("normal_font_size", 22)
	prompt_r.add_theme_font_size_override("bold_font_size", 20)
	prompt_r.add_theme_color_override("default_color", Color("#f1ead6"))
	prompt_r.add_theme_constant_override("shadow_offset_x", 1)
	prompt_r.add_theme_constant_override("shadow_offset_y", 1)
	prompt_r.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	prompt_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_p.add_child(prompt_r)
	prompt_p.visible = false
	# barre de fouille : fine, sous le texte d'action, se remplit pendant qu'on maintient utiliser
	hold_back = ColorRect.new()
	hold_back.color = Color(0, 0, 0, 0.55)
	_at(hold_back, 0.5, 0.645, -110, 30, 220, 5)
	hold_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(hold_back)
	hold_fill = ColorRect.new()
	hold_fill.color = Color("#e8d8a8")
	hold_fill.position = Vector2(1, 1)
	hold_fill.size = Vector2(0, 3)
	hold_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hold_back.add_child(hold_fill)
	hold_back.visible = false
	# message en grand, bannière de zone, conseil
	msg_l = _label(hud, "", _ls("bebas", 40, CREAM, 2), HORIZONTAL_ALIGNMENT_CENTER)
	_at(msg_l, 0, 0.205, 0, -50, 0, 100)
	msg_l.anchor_right = 1.0
	msg_l.modulate.a = 0.0
	zone_fv = FontVariation.new()
	zone_fv.base_font = _font("bebas")
	var zs := _ls("bebas", 42, Color("#d9e2ea"), 2)
	zs.font = zone_fv
	zone_l = _label(hud, "", zs, HORIZONTAL_ALIGNMENT_CENTER)
	_at(zone_l, 0, 0.115, 0, -25, 0, 50)
	zone_l.anchor_right = 1.0
	zone_l.modulate.a = 0.0
	tip_l = _label(hud, "", _ls("inter", 17, SAND, 1), HORIZONTAL_ALIGNMENT_CENTER)
	_at(tip_l, 0, 1, 0, -142, 0, 24)
	tip_l.anchor_right = 1.0
	fps_l = _label(hud, "", _ls("inter_b", 14, Color("#88ff88"), 1))
	_at(fps_l, 0, 0, 10, 4, 900, 20)


func _cover_bg(parent: Control, dark: float) -> void:
	var bg := ColorRect.new()
	_full(bg)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/menu_bg.gdshader")
	m.set_shader_parameter("dark", dark)
	bg.material = m
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(bg)


func _screen(nm: String, dark: float) -> VBoxContainer:
	var s := Control.new()
	_full(s)
	s.mouse_filter = Control.MOUSE_FILTER_STOP
	s.visible = false
	root.add_child(s)
	_cover_bg(s, dark)
	var v := VBoxContainer.new()
	_full(v)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	s.add_child(v)
	screens[nm] = s
	return v


func _logo(parent: Control, text: String, size: int) -> void:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, size * 0.92)
	parent.add_child(c)
	var ls := LabelSettings.new()
	ls.font = _font("bebas")
	ls.font_size = size
	ls.font_color = Color("#ece6d8")
	ls.shadow_color = Color(0, 0, 0, 0.7)
	ls.shadow_offset = Vector2(0, 3)
	ls.shadow_size = 14
	var l := _label(c, text, ls, HORIZONTAL_ALIGNMENT_CENTER)
	_full(l)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func _gap(parent: Control, h: float) -> void:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)


func _center(parent: Control) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	parent.add_child(h)
	return h


func _btn(parent: Control, text: String, cb: Callable, green := false) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_override("font", _font("inter_k"))
	b.add_theme_font_size_override("font_size", 19 if not green else 16)
	var n := _box(Color(0.05, 0.055, 0.06, 0.72), Color(1, 1, 1, 0.16), 1, 3)
	n.content_margin_left = 26 if not green else 14; n.content_margin_right = n.content_margin_left
	n.content_margin_top = 12 if not green else 8; n.content_margin_bottom = n.content_margin_top
	var h: StyleBoxFlat = n.duplicate()
	h.bg_color = Color(0.2, 0.19, 0.17, 0.85)
	var f: StyleBoxFlat = h.duplicate()
	f.border_color = Color("#d8b46a")
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_stylebox_override("focus", f)
	b.add_theme_stylebox_override("hover_pressed", h)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_focus_color", Color.WHITE)
	b.pressed.connect(cb)
	b.pressed.connect(_click)
	b.focus_entered.connect(_hover)
	parent.add_child(b)
	return b

func _click() -> void:
	Sfx.play("ui_ok", -4.0)

func _hover() -> void:
	Sfx.play("ui_move", -10.0)


## Écran titre : le nom du jeu et une colonne de choix à gauche, le lieu qui vit derrière. Rien d'autre.
const MENU := [["cont", "Continuer"], ["normal", "Nouvelle partie"], ["hard", "Nouvelle partie, difficile"], ["chap", ""], ["duo", "Jouer à deux"], ["demo", "Visite libre"],
	["options", "Options et touches"], ["credits", "Crédits"], ["quit", "Quitter"]]
const MENU_TXT := {"normal": "Le chapitre 1, de l'arrivée au complexe à l'Opération Cendres. On sauvegarde aux refuges.",
	"hard": "Moins de munitions pour se tromper : les infectés sont plus nombreux, plus rapides et frappent plus fort.",
	"duo": "Deux PC, dans la même maison ou chacun chez soi avec un code. Toute l'histoire à deux.",
	"demo": "Se promener sans danger : invincible, sans infectés. L'histoire n'est pas jouée.",
	"options": "Image, son, sensibilité, sous-titres et touches du clavier.", "credits": "Les auteurs des modèles, des sons et des décors.",
	"quit": "Revenir à Windows."}

## Le chapitre de cet écran titre (aero/hud_aero.gd : le chapitre 2) et celui où mène la ligne « chap » du menu.
var chapitre := {"n": 1, "nom": "La Brèche", "autre": 2, "vers": "Chapitre 2 : Le Pont aérien",
	"chap": "Commencer directement à l'aéroport, après l'accident de l'hélicoptère. Le jeu se relance ; tes parties du chapitre 1 restent là."}

func _build_title() -> void:
	var v := _screen("title", 0.34)
	# une ombre qui part de la gauche : le texte se lit, le décor reste visible à droite
	var gr := Gradient.new()
	gr.colors = PackedColorArray([Color(0, 0, 0, 0.82), Color(0, 0, 0, 0.0)])
	var gt := GradientTexture2D.new()
	gt.gradient = gr; gt.width = 256; gt.height = 4
	var om := TextureRect.new()
	om.texture = gt
	om.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	om.set_anchors_preset(Control.PRESET_FULL_RECT)
	om.anchor_right = 0.62
	om.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screens.title.add_child(om)
	screens.title.move_child(om, v.get_index())
	v.offset_left = 130; v.offset_right = -130; v.offset_top = 40; v.offset_bottom = -70
	_label(v, "CHAPITRE %d" % chapitre.n, _ls("inter_s", 19, Color("#d8b46a"), 1))
	var lg := _ls("bebas", 168, Color("#ece6d8"), 3)
	lg.shadow_size = 12
	lg.line_spacing = 0
	var tt := _label(v, "THE LAST BREATH", lg)
	tt.material = _souffle()
	_label(v, chapitre.nom, _ls("inter", 34, Color("#b9b2a2"), 1))
	_gap(v, 58)
	for m in MENU:
		var b := Button.new()
		b.text = m[1] if m[0] != "chap" else chapitre.vers
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_ALL
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.custom_minimum_size = Vector2(470, 54)
		b.add_theme_font_override("font", _font("inter_s"))
		b.add_theme_font_size_override("font_size", 25)
		var n := StyleBoxFlat.new()
		n.bg_color = Color(1, 1, 1, 0.0)
		n.content_margin_left = 20
		var h: StyleBoxFlat = n.duplicate()
		h.bg_color = Color(1, 1, 1, 0.08)
		h.border_color = Color("#d8b46a")
		h.border_width_left = 3
		for st in ["normal", "disabled"]: b.add_theme_stylebox_override(st, n)
		for st in ["hover", "focus", "pressed", "hover_pressed"]: b.add_theme_stylebox_override(st, h)
		b.add_theme_color_override("font_color", Color("#a9a497"))
		for st in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(st, Color("#f4efe2"))
		b.pressed.connect(_pick_mode.bind(m[0]))
		b.focus_entered.connect(_focus_mode.bind(m[0]))
		b.mouse_entered.connect(b.grab_focus)
		v.add_child(b)
		mode_cards[m[0]] = b
	_gap(v, 26)
	cont_desc = _label(v, "", _ls("inter", 19, Color("#b9b2a2"), 1))
	cont_desc.custom_minimum_size = Vector2(620, 58)
	cont_desc.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	cont_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_check_update(v)
	var ver := _label(screens.title, "Version %d · %s" % [G.BUILD, G.BUILD_DATE], _ls("inter", 14, Color(0.85, 0.82, 0.75, 0.5), 0), HORIZONTAL_ALIGNMENT_RIGHT)
	ver.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.offset_left = -500; ver.offset_right = -40; ver.offset_top = -50; ver.offset_bottom = -24


## Les crédits complets (data/generique.txt), depuis l'écran titre.
var cred_sc: ScrollContainer
func _build_credits() -> void:
	var v := _screen("credits", 0.95)
	_gap(v, 40)
	cred_sc = ScrollContainer.new()
	cred_sc.custom_minimum_size = Vector2(1100, 840)
	cred_sc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cred_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(cred_sc)
	var l := VBoxContainer.new()
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_constant_override("separation", 5)
	cred_sc.add_child(l)
	var f := FileAccess.open("res://data/generique.txt", FileAccess.READ)
	if f != null:
		for line in f.get_as_text().split("\n"):
			var t := line; var st := _ls("inter", 18, Color("#c9c3b4"), 0)
			if line.begins_with("= "): t = line.substr(2); st = _ls("bebas", 52, Color("#ece6d8"), 0)
			elif line.begins_with("# "): t = line.substr(2); st = _ls("inter_s", 22, Color("#d8b46a"), 0)
			elif line.contains("\t"): t = line.replace("\t", "  ·  ")
			var lb := _label(l, t, st)
			lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gap(v, 24)
	_btn(_center(v), "Retour", _retour_titre)

## Options et crédits ouverts depuis l'écran titre : le retour (bouton, Échap, B) y ramène.
func _retour_titre() -> void:
	show_screen("title")

# ------------------------------------------------------------------ nouvelle version en ligne ?
var _upd_req: HTTPRequest
var _upd_box: Control
var _upd_url := ""

## Lit telechargement/version.json sur GitHub ; si un installateur plus récent existe, un bouton apparaît sur
## l'écran titre et ouvre son téléchargement dans le navigateur. Sans Internet : rien ne s'affiche.
func _check_update(parent: Control) -> void:
	_gap(parent, 8)
	var row := _center(parent)
	row.visible = false
	_upd_box = row
	_upd_req = HTTPRequest.new()
	_upd_req.timeout = 15.0
	_upd_req.use_threads = true
	add_child(_upd_req)
	_upd_req.request_completed.connect(_update_answer)
	_ask_update.call_deferred()

func _ask_update() -> void:
	var err := _upd_req.request(G.UPDATE_URL + "?t=%d" % int(Time.get_unix_time_from_system()))
	if err != OK:
		_upd_req.queue_free()

func _update_answer(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	_upd_req.queue_free()
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		return
	var d: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not d is Dictionary or int(d.get("build", 0)) <= G.BUILD or str(d.get("url", "")) == "":
		return
	_upd_url = str(d.url)
	var b := Button.new()
	b.text = "  NOUVELLE VERSION DISPONIBLE (%s) · CLIQUE POUR LA TÉLÉCHARGER  " % str(d.get("date", ""))
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_color_override("font_color", Color("#101408"))
	b.add_theme_color_override("font_hover_color", Color("#101408"))
	var n := _box(Color("#8cff5c"), Color("#d8ffc0"), 2, 8)
	var h: StyleBoxFlat = n.duplicate()
	h.bg_color = Color("#b4ff8c")
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("focus", h)
	b.add_theme_stylebox_override("pressed", h)
	b.pressed.connect(func(): OS.shell_open(_upd_url))
	_upd_box.add_child(b)
	_upd_box.visible = true


static func _thousands(n: int) -> String:
	var t := str(n)
	var out := ""
	while t.length() > 3:
		out = "\u202f" + t.substr(t.length() - 3) + out
		t = t.substr(0, t.length() - 3)
	return t + out

func _pick_mode(k: String) -> void:
	Sfx.play("ui_ok", -4.0)
	if k == "cont":
		if not G.sauve.load_game(): show_screen("title")
	elif k == "demo":
		G.main.start_game("normal", true)
	elif k == "options":
		show_screen("pause")
	elif k == "chap":
		G.ouvrir_chapitre(chapitre.autre)
	elif k == "duo":
		show_screen("duo")
	elif k == "credits":
		show_screen("credits")
		cred_sc.scroll_vertical = 0
	elif k == "quit":
		_quit()
	else:
		sel_mode = k
		G.main.start_game(k, false)
		G.cendres.commencer()

# ------------------------------------------------------------------ jouer à deux (reseau.gd)
var duo_liste: VBoxContainer
var duo_etat: Label
var duo_ip: LineEdit
var duo_nom: LineEdit
var duo_cont: Button
var duo_vus := ""

func _duo_champ(parent: Control, texte: String, vide: String, maxi_c: int) -> LineEdit:
	var e := LineEdit.new()
	e.text = texte; e.placeholder_text = vide; e.max_length = maxi_c
	e.custom_minimum_size = Vector2(300, 46)
	e.add_theme_font_override("font", _font("inter_s"))
	e.add_theme_font_size_override("font_size", 19)
	var n := _box(Color(0, 0, 0, 0.55), Color(1, 1, 1, 0.16), 1, 3)
	n.content_margin_left = 14; n.content_margin_right = 14
	var f: StyleBoxFlat = n.duplicate(); f.border_color = Color("#d8b46a")
	e.add_theme_stylebox_override("normal", n)
	e.add_theme_stylebox_override("focus", f)
	parent.add_child(e)
	return e

func _duo_carte(parent: Control, titre: String, aide: String) -> VBoxContainer:
	var p := PanelContainer.new()
	var b := _box(Color(0, 0, 0, 0.5), Color(1, 1, 1, 0.1), 1, 4)
	for m in ["left", "right", "top", "bottom"]: b.set("content_margin_" + m, 26)
	p.add_theme_stylebox_override("panel", b)
	p.custom_minimum_size = Vector2(560, 0)
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	_label(v, titre, _ls("bebas", 46, Color("#ece6d8"), 0))
	var l := _label(v, aide, _ls("inter", 17, Color("#b9b2a2"), 0))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(500, 50)
	return v

## Depuis la pause d'une partie seul : l'autre peut nous rejoindre.
var pause_rec: Button
var pause_duo: Button
func _duo_ouvrir() -> void:
	if G.reseau.hote or G.reseau.heberger(): show_screen("duo")
	else: pause_duo.text = "Impossible"

func _peindre_pause_duo() -> void:
	var R = G.reseau
	pause_rec.visible = not R.invite
	pause_duo.visible = not R.invite and not G.demo
	pause_duo.text = "Ouvrir à un ami" if not R.hote else ("Avec " + R.ami.nom if R.ami_la() else ("Code " + R.net.code if R.net.code != "" else "Ouverte · " + _duo_adresse().to_lower()))

func _build_duo() -> void:
	var v := _screen("duo", 1.25)
	_label(v, "Jouer à deux", _ls("bebas", 72, Color("#ece6d8"), 2), HORIZONTAL_ALIGNMENT_CENTER)
	_gap(v, 6)
	var cols := _center(v)
	duo_cartes = cols
	cols.add_theme_constant_override("separation", 30)
	var h := _duo_carte(cols, "Même maison · Héberger", "La partie est sur ce PC et s'y sauvegarde. L'autre joueur peut arriver quand il veut.")
	duo_cont = _btn(h, "Héberger : continuer la partie", _duo_heberge.bind("cont"))
	_btn(h, "Héberger : nouvelle partie", _duo_heberge.bind("normal"))
	_btn(h, "Héberger : nouvelle partie, difficile", _duo_heberge.bind("hard"))
	_gap(h, 6)
	_label(h, "Ton nom (facultatif)", _ls("inter", 15, Color("#a89e88"), 0))
	duo_nom = _duo_champ(h, String(G.settings.pseudo), "Équipier", 14)
	duo_nom.text_changed.connect(func(t: String): G.settings.pseudo = t; G.save_settings())
	var r := _duo_carte(cols, "Même maison · Rejoindre", "Les parties ouvertes sur ton réseau s'affichent ici toutes seules.")
	duo_liste = VBoxContainer.new()
	duo_liste.add_theme_constant_override("separation", 8)
	duo_liste.custom_minimum_size = Vector2(500, 110)
	r.add_child(duo_liste)
	_label(r, "Rien ne s'affiche ? Tape l'adresse montrée sur l'autre PC", _ls("inter", 15, Color("#a89e88"), 0))
	var li := HBoxContainer.new()
	li.add_theme_constant_override("separation", 10)
	r.add_child(li)
	duo_ip = _duo_champ(li, String(G.settings.duo_ip), "192.168.1.12", 15)
	duo_ip.text_submitted.connect(func(_t): _duo_rejoint(duo_ip.text))
	_btn(li, "Rejoindre", func(): _duo_rejoint(duo_ip.text))
	_gap(v, 14)
	_build_duo_net(v)
	_gap(v, 8)
	duo_etat = _label(v, "", _ls("inter_s", 21, Color("#58c8ff"), 1), HORIZONTAL_ALIGNMENT_CENTER)
	duo_etat.custom_minimum_size = Vector2(0, 32)
	_gap(v, 12)
	_btn(_center(v), "Retour", _duo_retour)
	var tm := Timer.new()
	tm.wait_time = 0.3; tm.autostart = true
	tm.timeout.connect(_paint_duo)
	add_child(tm)

## Chacun chez soi : un code à donner, un code à taper. Le même cadre sert aux deux joueurs.
var duo_cartes: Control
var duo_code: Label
var duo_net: Label
var duo_prend: Button
var duo_copie: Button
var duo_tape: LineEdit
func _build_duo_net(v: Control) -> void:
	var p := PanelContainer.new()
	var b := _box(Color(0.02, 0.05, 0.07, 0.62), Color("#58c8ff", 0.35), 1, 4)
	for m in ["left", "right"]: b.set("content_margin_" + m, 26)
	for m in ["top", "bottom"]: b.set("content_margin_" + m, 16)
	p.add_theme_stylebox_override("panel", b)
	p.custom_minimum_size = Vector2(1150, 0)
	_center(v).add_child(p)
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", 8)
	p.add_child(c)
	_label(c, "Chacun chez soi, par Internet", _ls("bebas", 42, Color("#ece6d8"), 0))
	var l := HBoxContainer.new()
	l.add_theme_constant_override("separation", 14)
	c.add_child(l)
	duo_prend = _btn(l, "Héberger : obtenir un code", func(): G.reseau.net.ouvrir(); _paint_duo())
	duo_code = _label(l, "", _ls("bebas", 50, Color("#ffd84a"), 1))
	duo_copie = _btn(l, "Copier", func(): DisplayServer.clipboard_set(G.reseau.net.code); duo_copie.text = "Copié")
	var e := Control.new(); e.size_flags_horizontal = Control.SIZE_EXPAND_FILL; l.add_child(e)
	_label(l, "Le code de ton ami", _ls("inter", 16, Color("#a89e88"), 0))
	duo_tape = _duo_champ(l, "", "ABCD-1234-XYZ", 16)
	duo_tape.custom_minimum_size = Vector2(210, 46)
	var va := func(): G.reseau.net.valider(duo_tape.text); _paint_duo()
	duo_tape.text_submitted.connect(func(_t): va.call())
	_btn(l, "Valider", va)
	duo_net = _label(c, "", _ls("inter_s", 18, Color("#58c8ff"), 0))
	duo_net.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	duo_net.custom_minimum_size = Vector2(1090, 48)

func _paint_duo_net() -> void:
	var N = G.reseau.net
	duo_cartes.visible = G.mode == "title"
	duo_prend.visible = N.code == "" and not G.reseau.invite
	duo_prend.disabled = N.occupe or G.reseau.id_ami != 0
	if duo_code.text != N.code: duo_copie.text = "Copier"
	duo_code.text = N.code
	duo_code.visible = N.code != ""; duo_copie.visible = N.code != ""
	var t: String = N.texte
	if t == "": t = "Celui qui héberge prend un code et l'envoie à son ami. L'ami le tape à droite, et c'est parti. Le PC qui héberge garde la sauvegarde."
	if G.reseau.hote and G.reseau.id_ami != 0: t = "%s est connecté. %s" % [G.reseau.ami.nom, "Lance la partie." if G.mode == "title" else "Reprends la partie."]
	duo_net.text = t

func _duo_retour() -> void:
	if G.mode == "title": G.reseau.quitter(); show_screen("title")
	else: show_screen("pause")

func _duo_heberge(k: String) -> void:
	if not G.reseau.hote and not G.reseau.heberger():
		_paint_duo()
		return
	_pick_mode(k)
	G.say("PARTIE OUVERTE · " + ("CODE " + G.reseau.net.code if G.reseau.net.code != "" else _duo_adresse()), Color("#58c8ff"))

func _duo_adresse() -> String:
	var a: Array = G.reseau.adresses()
	return "ADRESSE " + String(a[0]) if not a.is_empty() else "PAS DE RÉSEAU"

func _duo_rejoint(ip: String) -> void:
	if G.reseau.rejoindre(ip):
		G.settings.duo_ip = ip.strip_edges()
		G.save_settings()
	_paint_duo()

func _paint_duo() -> void:
	if cur_screen != "duo" or G.reseau == null: return
	G.reseau.chercher()
	duo_cont.visible = G.sauve.exists()
	duo_etat.text = G.reseau.etat
	_paint_duo_net()
	var vus := ""
	for j in G.reseau.jeux: vus += "%s|%s|%s|%s;" % [j.ip, j.nom, j.quoi, j.plein]
	if vus == duo_vus and duo_liste.get_child_count() > 0: return
	duo_vus = vus
	var garde := get_viewport().gui_get_focus_owner()
	var sur: bool = garde != null and duo_liste.is_ancestor_of(garde)
	for c in duo_liste.get_children(): duo_liste.remove_child(c); c.queue_free()
	if G.reseau.jeux.is_empty():
		_label(duo_liste, "Recherche en cours…", _ls("inter_s", 18, Color("#8f897b"), 0))
	for j in G.reseau.jeux:
		var t: String = "Partie de %s · %s" % [j.nom, j.quoi]
		if j.build != G.reseau.version(): t += " · autre chapitre : ouvre-le depuis le menu" if absi(j.build - G.reseau.version()) == 20000 else " · autre version du jeu"
		elif j.plein: t += " · complète"
		var b := _btn(duo_liste, t, _duo_rejoint.bind(j.ip), true)
		b.disabled = j.plein or j.build != G.reseau.version()
		if sur or duo_liste.get_child_count() == 1 and garde == null: b.grab_focus.call_deferred(); sur = false

func _focus_mode(k: String) -> void:
	sel_mode = k
	cont_desc.text = ("Reprendre au dernier refuge.\n" + G.sauve.summary()) if k == "cont" else str(chapitre.get(k, MENU_TXT.get(k, "")))
	_hover()


# ------------------------------------------------------------------ pause
func _build_pause() -> void:
	var v0 := _screen("pause", 1.25)
	pause_l = _label(v0, "Pause", _ls("bebas", 84, Color("#ece6d8"), 2), HORIZONTAL_ALIGNMENT_CENTER)
	_gap(v0, 10)
	# à gauche : la liste des objectifs ; à droite : réglages et boutons
	var cols := _center(v0)
	cols.add_theme_constant_override("separation", 46)
	cols.alignment = BoxContainer.ALIGNMENT_CENTER
	var op := PanelContainer.new()
	var ob := _box(Color(0, 0, 0, 0.45), Color(1, 1, 1, 0.1), 1, 3)
	ob.content_margin_left = 22; ob.content_margin_right = 22; ob.content_margin_top = 16; ob.content_margin_bottom = 16
	op.add_theme_stylebox_override("panel", ob)
	op.custom_minimum_size = Vector2(560, 0)
	op.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	cols.add_child(op)
	pause_obj = op
	var ov := VBoxContainer.new()
	ov.add_theme_constant_override("separation", 6)
	op.add_child(ov)
	_label(ov, "Objectifs", _ls("bebas", 40, Color("#ece6d8"), 1))
	obj_list = VBoxContainer.new()
	obj_list.add_theme_constant_override("separation", 5)
	ov.add_child(obj_list)
	_gap(ov, 8)
	_label(ov, "Le message de l'étape et le plan de la zone : aux bornes d'interphone.", _ls("inter_s", 15, Color("#a8a090"), 1))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	cols.add_child(v)
	# mode démo : raccourcis
	demo_row = VBoxContainer.new()
	v.add_child(demo_row)
	_label(demo_row, "MODE DÉMO · RACCOURCIS", _ls("inter_k", 15, GREEN, 1), HORIZONTAL_ALIGNMENT_CENTER)
	_gap(demo_row, 8)
	var r1 := _center(demo_row)
	r1.add_theme_constant_override("separation", 8)
	var r2 := _center(demo_row)
	r2.add_theme_constant_override("separation", 8)
	var r3 := _center(demo_row)
	r3.add_theme_constant_override("separation", 8)
	var r4 := _center(demo_row)
	r4.add_theme_constant_override("separation", 8)
	var r5 := _center(demo_row)
	r5.add_theme_constant_override("separation", 8)
	var r6 := _center(demo_row)
	r6.add_theme_constant_override("separation", 8)
	_gap(demo_row, 4)
	for d in [["doors", "Ouvrir les portes", r1], ["items", "Donner les 3 pièces", r1], ["power", "Rétablir le courant", r1], ["wind", "Le Souffleur en main", r1],
			["labo", "Aller : labo", r2], ["plan", "Aller : salle du plan", r2], ["forte", "Aller : salle forte", r2], ["zed", "Un zombie devant moi", r2],
			["machines", "Acte 2 : salle des machines", r3], ["turbine", "Lancer la turbine", r3], ["ville", "Aller : la ville", r3],
			["maison", "Aller : maison du docteur", r4], ["vaccin", "Donner le vaccin", r4], ["camp", "Q8 : camp médical", r4], ["colosse", "Livrer : le Colosse", r4],
			["pharmacie", "Q4 : la pharmacie", r5], ["hopital", "Q5 : l'hôpital", r5], ["commissariat", "Q6 : le commissariat", r5], ["egouts", "Q7 : les égouts", r5],
			["pieces", "Donner les 25 pièces de craft", r6], ["etabli", "Aller : l'établi", r6]]:
		_btn(d[2], d[1], _demo.bind(d[0]), true)
	_gap(v, 14)
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 18)
	g.add_theme_constant_override("v_separation", 8)
	var gc := _center(v)
	gc.add_child(g)
	_slider(g, "sens_mouse", "Sensibilité souris", 0.2, 3.0, 0.05, "x")
	_slider(g, "sens_pad", "Sensibilité manette", 0.3, 2.5, 0.05, "x")
	_slider(g, "fov", "Champ de vision", 60.0, 100.0, 1.0, "°")
	_slider(g, "bright", "Luminosité", 0.6, 1.8, 0.05, "%")
	_slider(g, "vol", "Volume", 0.0, 1.0, 0.05, "%")
	_slider(g, "music", "Musique et ambiance", 0.0, 1.0, 0.05, "%")
	_slider(g, "flou", "Flou de mouvement", 0.0, 1.0, 0.05, "%")
	_slider(g, "bouge", "Mouvement de l'arme en visant", 0.0, 1.5, 0.05, "%")
	_slider(g, "subs", "Taille des sous-titres", 0.8, 1.6, 0.05, "x")
	_label(g, "Qualité graphique", _ls("inter_s", 17, Color("#dddddd"), 1))
	# une liste (demande du propriétaire : avant, chaque clic passait au cran suivant et rechargeait tout)
	q_btn = _quality_list(g)
	q_note = _label(g, "", _ls("inter", 14, SAND))
	# cases à cocher deux par ligne (le menu tient en hauteur à l'écran, même en démo)
	var cg := GridContainer.new()
	cg.columns = 6
	cg.add_theme_constant_override("h_separation", 14)
	cg.add_theme_constant_override("v_separation", 6)
	_gap(v, 6)
	_center(v).add_child(cg)
	_check(cg, "invert", "Inverser l'axe vertical", G.settings)
	_check(cg, "fullscreen", "Plein écran", G.settings)
	_check(cg, "auto", "Fluidité automatique", G.settings)
	var nc := cg.get_child_count()
	for c in [["god", "Invincible"], ["noz", "Sans infectés"], ["see", "Repérer les 3 pièces"]]:
		_check(cg, c[0], c[1], G.cheat, true)
	for i in range(nc, cg.get_child_count()): cheat_rows.append(cg.get_child(i))
	# les touches du clavier (étape 14) : clic sur une touche, puis appuyer sur la nouvelle (Échap : annuler)
	_gap(v, 12)
	_label(v, "Touches du clavier : clique, puis appuie sur la nouvelle", _ls("inter_k", 15, SAND, 1), HORIZONTAL_ALIGNMENT_CENTER)
	var kg := GridContainer.new()
	kg.columns = 6
	kg.add_theme_constant_override("h_separation", 12)
	kg.add_theme_constant_override("v_separation", 6)
	_center(v).add_child(kg)
	for a in G.KEYS:
		_label(kg, G.KEYS[a][0], _ls("inter_s", 15, Color("#dddddd"), 1))
		var kb := Button.new()
		kb.custom_minimum_size = Vector2(110, 30)
		kb.focus_mode = Control.FOCUS_ALL
		kb.pressed.connect(_key_ask.bind(a))
		kg.add_child(kb)
		key_btns[a] = kb
	_label(kg, "", _ls("inter_s", 15, SAND, 1))
	var kd_b := Button.new()
	kd_b.text = "Par défaut"
	kd_b.custom_minimum_size = Vector2(110, 30)
	kd_b.pressed.connect(func():
		G.settings.keys = {}
		G.save_settings()
		_paint_keys())
	kg.add_child(kd_b)
	_paint_keys()
	_gap(v, 18)
	pause_ret = _center(v)
	_btn(pause_ret, "Retour", _retour_titre)
	var b := _center(v)
	pause_row = b
	b.add_theme_constant_override("separation", 14)
	_btn(b, "Reprendre", _resume)
	docs_b = _btn(b, "Documents", _open_docs)
	save_b = _btn(b, "Sauvegarder", _save_now)
	pause_rec = _btn(b, "Recommencer", _restart)
	pause_duo = _btn(b, "Ouvrir à un ami", _duo_ouvrir)
	_btn(b, "Menu", _to_title)
	_btn(b, "Quitter le jeu", _quit)
	_gap(v, 10)
	var zm := _label(v, "ZMBD MENU  ·  %s au clavier  ·  viser + clic du stick droit à la manette" % G.key_name("menu"), _ls("inter_s", 15, Color("#b9ae93"), 1), HORIZONTAL_ALIGNMENT_CENTER)
	zm.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _open_docs() -> void:
	G.docs.open_list()
	show_screen("docs")

func _slider(g: GridContainer, key: String, text: String, lo: float, hi: float, step: float, unit: String) -> void:
	_label(g, text, _ls("inter_s", 17, Color("#dddddd"), 1))
	var s := HSlider.new()
	s.min_value = lo; s.max_value = hi; s.step = step
	s.custom_minimum_size = Vector2(240, 24)
	s.focus_mode = Control.FOCUS_ALL
	s.value = float(G.settings[key])
	g.add_child(s)
	var l := _label(g, "", _ls("inter_b", 16, SAND, 1))
	l.custom_minimum_size = Vector2(60, 0)
	s.value_changed.connect(_on_slide.bind(key))
	set_rows[key] = {"s": s, "l": l, "unit": unit}

func _paint_keys() -> void:
	for a in key_btns:
		key_btns[a].text = "…" if a == key_wait else G.key_name(a)

func _key_ask(a: String) -> void:
	key_wait = a
	_paint_keys()

## La touche attendue : elle remplace l'ancienne ; si une autre action l'avait, elles échangent leurs touches.
func _input(e: InputEvent) -> void:
	if key_wait == "": return
	var k: int = KEY_NONE
	if e is InputEventMouseButton:                 # les boutons du côté de la souris, le clic de la molette
		if not e.pressed or e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT] or e.button_index in range(MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_RIGHT + 1): return
		k = G.SOURIS + int(e.button_index)
	elif e is InputEventKey and e.pressed and not e.echo: k = e.physical_keycode
	else: return
	get_viewport().set_input_as_handled()
	key_ms = Time.get_ticks_msec()
	if k == KEY_ESCAPE or k == KEY_NONE:
		key_wait = ""
		_paint_keys()
		return
	var old := G.key_of(key_wait)
	var keys: Dictionary = G.settings.keys.duplicate()
	for a in G.KEYS:
		if a != key_wait and G.key_of(a) == k: keys[a] = int(old)
	keys[key_wait] = k
	G.settings.keys = keys
	G.save_settings()
	key_wait = ""
	_paint_keys()

## Une touche vient d'être prise (ou on l'attend) : la pause ne se ferme pas sur cet Échap-là.
func key_busy() -> bool:
	return key_wait != "" or Time.get_ticks_msec() - key_ms < 400

## Taille des sous-titres (options).
func apply_subs() -> void:
	var k: float = float(G.settings.get("subs", 1.0))
	if sub_l: sub_l.label_settings.font_size = int(round(21 * k))
	if sub_who: sub_who.label_settings.font_size = int(round(14 * k))
	if sub_l: sub_l.text = ""          # la boîte se recalcule au prochain sous-titre

func _on_slide(val: float, key: String) -> void:
	G.settings[key] = val
	_paint_value(key)
	G.save_settings()
	G.main.apply_settings()

func _paint_value(key: String) -> void:
	var r: Dictionary = set_rows[key]
	var val: float = G.settings[key]
	if r.unit == "%":
		r.l.text = "%d %%" % int(round(val * 100.0))
	elif r.unit == "°":
		r.l.text = "%d°" % int(val)
	else:
		r.l.text = "%.2f" % val

func _check(g: GridContainer, key: String, text: String, target: Dictionary, green := false) -> void:
	_label(g, text, _ls("inter_s", 17, GREEN if green else Color("#dddddd"), 1))
	var c := CheckBox.new()
	c.focus_mode = Control.FOCUS_ALL
	c.add_theme_icon_override("checked", _cb_icon(true))
	c.add_theme_icon_override("unchecked", _cb_icon(false))
	c.button_pressed = bool(target[key])
	c.toggled.connect(_on_check.bind(key, green))
	g.add_child(c)
	_label(g, "", _ls("inter", 14, SAND))
	set_rows[key] = {"c": c, "green": green}

var _cb_tex := {}
func _cb_icon(on: bool) -> ImageTexture:
	if _cb_tex.has(on):
		return _cb_tex[on]
	var n := 26
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0.45))
	var edge := Color("#e0d6bc")
	for i in n:
		for k in 2:
			img.set_pixel(i, k, edge); img.set_pixel(i, n - 1 - k, edge)
			img.set_pixel(k, i, edge); img.set_pixel(n - 1 - k, i, edge)
	if on:
		img.fill_rect(Rect2i(6, 6, n - 12, n - 12), Color("#d8b46a"))
	_cb_tex[on] = ImageTexture.create_from_image(img)
	return _cb_tex[on]

func _on_check(on: bool, key: String, cheat: bool) -> void:
	if cheat:
		G.main.set_cheat(key, on)
	else:
		G.settings[key] = on
		G.save_settings()
		G.main.apply_settings()

const QUALITY_HINTS := ["BASSE", "MOYENNE · GTX 960, 1050 Ti, 1650", "HAUTE · RTX 2070 et plus", "ULTRA · RTX 3080 et plus"]

func _quality_list(g: GridContainer) -> OptionButton:
	var o := OptionButton.new()
	for i in QUALITY_HINTS.size():
		o.add_item(QUALITY_HINTS[i], i)
	o.select(int(G.settings.quality))
	o.focus_mode = Control.FOCUS_ALL
	o.fit_to_longest_item = true
	o.custom_minimum_size = Vector2(300, 0)
	o.add_theme_font_override("font", _font("inter_k"))
	o.add_theme_font_size_override("font_size", 16)
	var n := _box(Color(0.05, 0.055, 0.06, 0.8), Color(1, 1, 1, 0.16), 1, 3)
	n.content_margin_left = 14; n.content_margin_right = 14; n.content_margin_top = 8; n.content_margin_bottom = 8
	var h: StyleBoxFlat = n.duplicate()
	h.bg_color = Color(0.2, 0.19, 0.17, 0.9)
	var f: StyleBoxFlat = h.duplicate()
	f.border_color = Color("#d8b46a")
	for st in ["normal", "pressed"]: o.add_theme_stylebox_override(st, n)
	for st in ["hover", "hover_pressed"]: o.add_theme_stylebox_override(st, h)
	o.add_theme_stylebox_override("focus", f)
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		o.add_theme_color_override(c, Color.WHITE)
	var pm := o.get_popup()
	pm.add_theme_font_override("font", _font("inter_k"))
	pm.add_theme_font_size_override("font_size", 18)
	pm.add_theme_stylebox_override("panel", _box(Color(0.05, 0.055, 0.06, 0.98), Color(1, 1, 1, 0.16), 1, 3))
	pm.add_theme_stylebox_override("hover", _box(Color(0.24, 0.22, 0.18), Color("#d8b46a"), 1, 2))
	pm.add_theme_color_override("font_color", Color("#dddddd"))
	pm.add_theme_color_override("font_hover_color", Color.WHITE)
	pm.add_theme_constant_override("v_separation", 12)
	o.item_selected.connect(_pick_quality)
	o.pressed.connect(_click)
	o.focus_entered.connect(_hover)
	g.add_child(o)
	return o

## Un seul réglage : celui qu'on a choisi dans la liste (le petit temps de chargement n'arrive qu'une fois).
func _pick_quality(i: int) -> void:
	_click()
	if i == int(G.settings.quality):
		return
	G.settings.quality = i; G.q_imposee = -1
	G.save_settings()
	q_note.text = "Réglage en cours…"
	await get_tree().process_frame
	await get_tree().process_frame
	G.main.apply_settings()
	q_note.text = ""
	paint_settings()

func paint_settings() -> void:
	for k in set_rows:
		var r: Dictionary = set_rows[k]
		if r.has("s"):
			r.s.set_value_no_signal(float(G.settings[k]))
			_paint_value(k)
		elif r.has("c"):
			r.c.set_pressed_no_signal(bool(G.cheat[k] if r.green else G.settings[k]))
	q_btn.select(int(G.settings.quality))
	demo_row.visible = G.demo

## Les étapes de l'histoire déjà faites (vert) et celle en cours (doré).
func paint_objectives(list: VBoxContainer = null) -> void:
	var ol: VBoxContainer = list if list != null else obj_list
	for c in ol.get_children():
		c.queue_free()
	var act := 0
	for i in G.radio.steps.size():
		var st: Dictionary = G.radio.steps[i]
		if G.radio.step_state(i) == 0: continue            # la suite de l'histoire ne se dévoile pas d'avance
		if st.act != act:
			act = st.act
			if act > 1: _gap(ol, 6)
			_label(ol, G.radio.QUESTS[act], _ls("inter_k", 14, Color("#bfb49a"), 1))
		var k: int = G.radio.step_state(i)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		ol.add_child(row)
		var ic := TextureRect.new()
		ic.texture = _step_icon(k)
		ic.custom_minimum_size = Vector2(20, 20)
		ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		row.add_child(ic)
		var col := Color("#8fd16f") if k == 2 else (Color("#ffd84a") if k == 1 else Color("#a29c8c"))
		var txt: String = (st.obj.call() if k == 1 else st.t)
		var l := _label(row, txt, _ls("inter_b" if k == 1 else "inter_s", 17 if k == 1 else 16, col, 1))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(480, 0)

var _step_tex := {}
func _step_icon(k: int) -> ImageTexture:
	if _step_tex.has(k):
		return _step_tex[k]
	var n := 18
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := Color("#8fd16f") if k == 2 else (Color("#ffd84a") if k == 1 else Color("#77725f"))
	for y in n:
		for x in n:
			var dx := x - n / 2.0 + 0.5
			var dy := y - n / 2.0 + 0.5
			var r := sqrt(dx * dx + dy * dy)
			if k == 0:
				if r < 7.5 and r > 5.5: img.set_pixel(x, y, c)
			elif r < 7.5:
				img.set_pixel(x, y, c)
	if k == 2:          # coche sombre dans le rond vert
		for p in [[5, 9], [6, 10], [7, 11], [8, 10], [9, 9], [10, 8], [11, 7], [12, 6]]:
			img.set_pixel(p[0], p[1], Color(0.05, 0.12, 0.04)); img.set_pixel(p[0], p[1] - 1, Color(0.05, 0.12, 0.04))
	elif k == 1:        # petit triangle sombre
		for y in range(5, 13):
			for x in range(6, 6 + (4 - absi(y - 9)) * 2):
				img.set_pixel(x, y, Color(0.2, 0.14, 0.0))
	_step_tex[k] = ImageTexture.create_from_image(img)
	return _step_tex[k]

func _demo(id: String) -> void:
	G.main.demo_do(id)

func _resume() -> void:
	G.main.resume()

## H7 : dormir à un refuge, l'écran s'éteint puis revient.
func flash_black(dur: float) -> void:
	var t := create_tween()
	t.tween_property(black, "color:a", 1.0, dur * 0.35)
	t.tween_interval(dur * 0.3)
	t.tween_property(black, "color:a", 0.0, dur * 0.35)

func _save_now() -> void:
	if G.sauve.write("pause"):
		save_b.text = "Sauvegardé ✓"
		Sfx.play("ui_ok", -4.0)
	else:
		Sfx.play("deny", -6.0)

func _restart() -> void:
	G.main.start_game(G.diff, G.demo)

func _to_title() -> void:
	G.main.to_title()

func _quit() -> void:
	get_tree().quit()


# ------------------------------------------------------------------ fin de partie
var over_rej: Button
var over_suite: Button                # le chapitre 1 est fini : on passe au 2
var over_duo: Label
func _build_over() -> void:
	var v := _screen("over", 0.78)
	over_title = _label(v, "TU ES MORT", _ls("bebas", 120, Color("#b10d0a"), 6), HORIZONTAL_ALIGNMENT_CENTER)
	_gap(v, 18)
	over_grid = GridContainer.new()
	over_grid.columns = 2
	over_grid.add_theme_constant_override("h_separation", 40)
	over_grid.add_theme_constant_override("v_separation", 10)
	_center(v).add_child(over_grid)
	_gap(v, 30)
	var b := _center(v)
	b.add_theme_constant_override("separation", 14)
	over_ref = _btn(b, "Dernier refuge", func(): G.sauve.load_game())
	over_suite = _btn(b, "Continuer : chapitre 2", func(): G.ouvrir_chapitre(2))
	over_rej = _btn(b, "Rejouer", _restart)
	_btn(b, "Changer de mode", _to_title)
	over_duo = _label(v, "", _ls("inter_s", 20, Color("#58c8ff"), 1), HORIZONTAL_ALIGNMENT_CENTER)


# ------------------------------------------------------------------ l'établi (craft.gd) : une carte par arme
func _build_bench() -> void:
	var v := _screen("etabli", 0.86)
	_logo(v, "ÉTABLI", 88)
	_label(v, "Assemblez une arme quand vous avez toutes ses pièces. Les pièces sont consommées.",
		_ls("inter_s", 18, Color("#d8ccb0"), 1), HORIZONTAL_ALIGNMENT_CENTER)
	_gap(v, 16)
	bench_grid = GridContainer.new()
	bench_grid.columns = 4
	bench_grid.add_theme_constant_override("h_separation", 14)
	bench_grid.add_theme_constant_override("v_separation", 14)
	_center(v).add_child(bench_grid)
	_gap(v, 20)
	_btn(_center(v), "Fermer", func(): G.main.close_bench())

func paint_bench() -> void:
	for c in bench_grid.get_children():
		c.queue_free()
	var first: Button = null
	for a in G.craft.ARMS:
		var done: bool = a.id in G.craft.made
		var have: int = a.parts.filter(func(p): return G.craft.held(p)).size()
		var ok: bool = not done and have == a.parts.size()
		var p := PanelContainer.new()
		var sb := _box(Color(0, 0, 0, 0.62), Color("#ffd84a") if ok else (GREEN if done else Color(1, 1, 1, 0.14)), 2, 10)
		sb.content_margin_left = 16; sb.content_margin_right = 16; sb.content_margin_top = 12; sb.content_margin_bottom = 12
		p.add_theme_stylebox_override("panel", sb)
		p.custom_minimum_size = Vector2(330, 236)
		bench_grid.add_child(p)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 4)
		p.add_child(cv)
		_label(cv, String(a.name).to_upper(), _ls("bebas", 34, Color("#ffd84a") if ok else (Color("#9be36a") if done else Color("#e8dcc0")), 2))
		var w := _label(cv, a.what, _ls("inter", 14, Color("#a89e88"), 1))
		w.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		w.custom_minimum_size = Vector2(296, 0)
		_gap(cv, 4)
		for pid in a.parts:
			var st: String = G.craft.it[pid].st
			var col := Color("#9be36a") if st != "cachee" else Color(0.75, 0.72, 0.65, 0.55)
			_label(cv, ("●  " if st != "cachee" else "○  ") + G.craft.PARTS[pid], _ls("inter_s", 16, col, 1))
		var fill := Control.new(); fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cv.add_child(fill)
		if done:
			_label(cv, "FABRIQUÉE", _ls("inter_k", 16, GREEN, 1))
		elif ok:
			var b := _btn(cv, "Fabriquer", func():
				G.craft.make(a.id)
				G.main.close_bench(), true)
			if first == null: first = b
		else:
			var miss: int = a.parts.size() - have
			_label(cv, "IL MANQUE %d PIÈCE%s" % [miss, "S" if miss > 1 else ""], _ls("inter_k", 15, Color("#ff7060"), 1))
	if first: first.grab_focus.call_deferred()
	else: _grab(screens.etabli, "Fermer")


# ------------------------------------------------------------------ le troc (H2, troc.gd) : une carte par offre
var troc_who: Label
var troc_say: Label
var troc_have: Label
var troc_grid: GridContainer

func _build_troc() -> void:
	var v := _screen("troc", 0.86)
	_logo(v, "TROC", 88)
	troc_who = _label(v, "", _ls("bebas", 34, Color("#ffd84a"), 2), HORIZONTAL_ALIGNMENT_CENTER)
	troc_say = _label(v, "", _ls("inter_s", 18, Color("#d8ccb0"), 1), HORIZONTAL_ALIGNMENT_CENTER)
	_gap(v, 10)
	troc_have = _label(v, "", _ls("inter_k", 16, SAND, 1), HORIZONTAL_ALIGNMENT_CENTER)
	_gap(v, 14)
	troc_grid = GridContainer.new()
	troc_grid.columns = 3
	troc_grid.add_theme_constant_override("h_separation", 14)
	troc_grid.add_theme_constant_override("v_separation", 14)
	_center(v).add_child(troc_grid)
	_gap(v, 20)
	_btn(_center(v), "Fermer", func(): G.main.close_troc())

## Le coffre partagé des refuges : à gauche ce qu'on a sur soi, à droite ce qui attend dans le coffre.
func _paint_coffre() -> void:
	troc_who.text = "LE COFFRE DES REFUGES"
	troc_say.text = "Le même coffre t'attend dans chaque refuge. Choisis un objet pour le déposer ou le reprendre."
	var R = G.refuges
	var sac: Array = G.sac.contents()
	troc_have.text = "SUR TOI : %d OBJETS · DANS LE COFFRE : %d SUR %d" % [sac.size(), R.coffre.size(), R.COFFRE_MAX]
	for c in troc_grid.get_children(): c.queue_free()
	var first: Button = null
	for cote in 2:
		var p := PanelContainer.new()
		var sb := _box(Color(0, 0, 0, 0.62), Color(1, 1, 1, 0.14), 2, 10)
		sb.content_margin_left = 16; sb.content_margin_right = 16; sb.content_margin_top = 12; sb.content_margin_bottom = 12
		p.add_theme_stylebox_override("panel", sb)
		p.custom_minimum_size = Vector2(480, 420)
		troc_grid.add_child(p)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 4)
		p.add_child(cv)
		_label(cv, ["DÉPOSER", "REPRENDRE"][cote], _ls("bebas", 28, Color("#ffd84a"), 2))
		var sc := ScrollContainer.new()
		sc.custom_minimum_size = Vector2(448, 350); sc.follow_focus = true
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		cv.add_child(sc)
		var li := VBoxContainer.new()
		li.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_child(li)
		if cote == 0:
			var vus := {}
			for id in sac: vus[id] = int(vus.get(id, 0)) + 1
			for id in vus:
				var b := _btn(li, "%s  × %d" % [G.sac.info(id)[2], vus[id]], func():
					if G.refuges.deposer(id): _paint_coffre()
					else: Sfx.play("deny", -8.0), true)
				if first == null: first = b
		else:
			for i in R.coffre.size():
				var e: Array = R.coffre[i]
				var b := _btn(li, "%s%s" % [G.sac.info(e[0])[2], ("  (%d)" % int(e[1])) if int(e[1]) > 1 else ""], func():
					if G.refuges.reprendre(i): _paint_coffre()
					else: Sfx.play("deny", -8.0), true)
				if first == null: first = b
	if first: first.grab_focus.call_deferred()
	else: _grab(screens.troc, "Fermer")

func paint_troc() -> void:
	var T = G.troc
	troc_grid.columns = 2 if T.marchand == "coffre" else 3
	if T.marchand == "coffre":
		_paint_coffre()
		return
	var M: Dictionary = T.D.MARCHANDS.get(T.marchand, {})
	if M.is_empty(): return
	troc_who.text = String(M.nom)
	troc_say.text = String(M.dit)
	var have: PackedStringArray = []
	for id in T.D.BIENS:
		if T.count(id) > 0: have.append("%d %s" % [T.count(id), T.name_of(id, T.count(id))])
	troc_have.text = "VOUS AVEZ : " + (" · ".join(have) if not have.is_empty() else "rien à troquer (fouillez les meubles et les corps)").to_upper()
	for c in troc_grid.get_children():
		c.queue_free()
	var first: Button = null
	for i in M.offres.size():
		var o: Dictionary = M.offres[i]
		var ok: bool = T.can(o)
		var p := PanelContainer.new()
		var sb := _box(Color(0, 0, 0, 0.62), Color("#ffd84a") if ok else Color(1, 1, 1, 0.14), 2, 10)
		sb.content_margin_left = 16; sb.content_margin_right = 16; sb.content_margin_top = 12; sb.content_margin_bottom = 12
		p.add_theme_stylebox_override("panel", sb)
		p.custom_minimum_size = Vector2(330, 150)
		troc_grid.add_child(p)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 4)
		p.add_child(cv)
		_label(cv, String(T.RECOIT[o.recoit]).to_upper(), _ls("bebas", 30, Color("#ffd84a") if ok else Color("#e8dcc0"), 2))
		var w := _label(cv, "contre " + T.price(o), _ls("inter_s", 16, Color("#c8bea8"), 1))
		w.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		w.custom_minimum_size = Vector2(296, 0)
		var fill := Control.new(); fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cv.add_child(fill)
		if ok:
			var b := _btn(cv, "Échanger", func():
				if T.trade(T.marchand, i): paint_troc(), true)
			if first == null: first = b
		else:
			_label(cv, "IL VOUS MANQUE DE QUOI ÉCHANGER", _ls("inter_k", 14, Color("#ff7060"), 1))
	if first: first.grab_focus.call_deferred()
	else: _grab(screens.troc, "Fermer")


# ------------------------------------------------------------------ le sac (H4, sac.gd) : la grille, la ceinture, les armes
var sac_scr                          # l'écran du sac (sac_ecran.gd)

func _build_sac() -> void:
	# écran du sac dans le style de l'image de référence du propriétaire (sac_ecran.gd)
	sac_scr = preload("res://scripts/sac_ecran.gd").new()
	sac_scr.hud = self
	_full(sac_scr)
	sac_scr.visible = false
	root.add_child(sac_scr)
	screens["sac"] = sac_scr

func paint_sac() -> void:
	sac_scr.paint()


func show_over() -> void:
	over_ref.visible = not G.win and not G.demo and G.sauve != null and G.sauve.exists() and not G.reseau.invite
	over_rej.visible = not G.reseau.invite
	over_suite.visible = G.win and chapitre.n == 1
	over_duo.text = "L'hôte relance la partie quand il veut : tu repartiras avec lui." if G.reseau.invite else ("%s repart avec toi." % G.reseau.ami.nom if G.reseau.ami_la() else "")
	over_title.text = "ZONE LIBÉRÉE · VICTOIRE" if G.win else ("VOUS ÊTES TOMBÉS" if G.reseau.ami_la() else "TU ES MORT")
	over_title.label_settings.font_color = Color("#7fd36a") if G.win else Color("#b10d0a")
	for c in over_grid.get_children():
		c.queue_free()
	var P = G.player
	var guns: Array = []
	for id in G.guns_got:
		guns.append(G.WEAPONS[id].name)
	var lv: float = G.director.level
	var rows := [
		["Mode", "DÉMO" if G.demo else G.MODES[G.diff].name],
		["Temps survécu", G.fmt_time(G.time)],
		["Zombies éliminés", "%d  (%d à la tête)" % [G.kills, G.heads]],
		["Menace atteinte", "%s  (%.1f)" % [G.director.label_of(lv)[1], lv]],
		["Armes obtenues", " · ".join(guns)],
		["Trocs faits", str(G.troc.trades)],
	]
	# score et records du mode (étape 14)
	var R: Dictionary = G.end_records()
	var rec: Dictionary = G.records.get(G.cle_record(), {})
	rows.append(["Score", _thousands(int(R.score)) + ("   NOUVEAU RECORD !" if R.new_score else "")])
	if R.ok:
		rows.append(["Record du mode", _thousands(int(rec.get("score", 0)))])
		if float(rec.get("time", 0.0)) > 0.0:
			rows.append(["Meilleur temps (victoire)", G.fmt_time(float(rec.time)) + ("   NOUVEAU RECORD !" if R.new_time else "")])
	else:
		rows.append(["Record", "pas de record en démo ou avec une triche"])
	for r in rows:
		_label(over_grid, r[0], _ls("inter", 21, Color("#a89e88"), 1))
		_label(over_grid, r[1], _ls("inter_b", 21, Color("#e8dcc0"), 1))
	show_screen("over")


## Le titre s'en va en buée : le bas des lettres se défait et repart, comme une respiration.
func _souffle() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
varying vec2 p;
float h(vec2 v){ return fract(sin(dot(v, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 v){ vec2 i = floor(v), f = fract(v); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
float b(vec2 v){ return n(v) * .5 + n(v * 2.1 + 3.) * .3 + n(v * 4.3 + 9.) * .2; }
void vertex(){ p = VERTEX; }
void fragment(){
	float r = .5 + .5 * sin(TIME * 1.15);
	float m = b(p * vec2(.012, .02) + vec2(-TIME * .10, TIME * .05));
	float bas = smoothstep(.0, 1., m + .22 * r);
	COLOR.a *= mix(1., smoothstep(.34, .62, bas), .72);
	COLOR.rgb *= .9 + .16 * n(p * .35);
}"""
	var m := ShaderMaterial.new(); m.shader = sh
	return m

func _build_load() -> void:
	var s := Control.new()
	_full(s)
	root.add_child(s)
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	_full(bg)
	s.add_child(bg)
	var v := VBoxContainer.new()
	_full(v)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	s.add_child(v)
	_label(v, "THE LAST BREATH", _ls("bebas", 96, Color("#a10b0b"), 0), HORIZONTAL_ALIGNMENT_CENTER).material = _souffle()
	load_l = _label(v, "CHARGEMENT", _ls("inter_s", 16, Color("#7a6a5a"), 0), HORIZONTAL_ALIGNMENT_CENTER)
	# E4 : la vraie barre de progression (main.gd : _ml, une étape après l'autre)
	var bw := CenterContainer.new()
	v.add_child(bw)
	load_bar = ProgressBar.new()
	load_bar.custom_minimum_size = Vector2(520, 6)
	load_bar.show_percentage = false
	load_bar.max_value = 1.0; load_bar.step = 0.0
	var sb_bg := StyleBoxFlat.new(); sb_bg.bg_color = Color(0.12, 0.1, 0.09)
	var sb_fg := StyleBoxFlat.new(); sb_fg.bg_color = Color("#a10b0b")
	load_bar.add_theme_stylebox_override("background", sb_bg)
	load_bar.add_theme_stylebox_override("fill", sb_fg)
	bw.add_child(load_bar)
	screens["load"] = s

func load_progress(f: float, what: String) -> void:
	if load_bar == null: return
	load_bar.value = f
	load_l.text = "CHARGEMENT · %d %%" % int(f * 100.0) + ("  ·  " + what if what != "" else "")


func show_screen(nm: String) -> void:
	if cur_screen == "duo" and nm != "duo" and G.reseau:
		G.reseau.arreter_recherche()
		if nm == "title" and G.reseau.invite: G.reseau.quitter()
		G.reseau.etat = ""
	cur_screen = nm
	for k in screens:
		screens[k].visible = k == nm
	hud.visible = nm == ""
	if nm == "pause":
		save_b.text = "Sauvegarde : aux refuges"
		if G.docs: docs_b.text = "Documents %d/%d" % [G.docs.found.size(), G.docs.docs.size()]
		save_b.disabled = true                 # H7 : on ne sauvegarde qu'aux refuges (lits, radio du camp)
		paint_settings()
		paint_objectives()
		var opt: bool = G.mode == "title"
		pause_l.text = "Options" if opt else ("Pause · le jeu continue" if G.reseau.ami_la() else "Pause")
		_peindre_pause_duo()
		pause_obj.visible = not opt
		pause_row.visible = not opt
		pause_ret.visible = opt
		for c in cheat_rows: c.visible = G.demo and not opt
		_grab(screens.pause, "Retour" if opt else "Reprendre")
	elif nm == "title":
		var has: bool = G.sauve != null and G.sauve.exists()
		mode_cards.cont.visible = has
		if has and sel_mode in ["normal", "demo"]: sel_mode = "cont"
		if sel_mode == "cont" and not has: sel_mode = "normal"
		mode_cards[sel_mode].grab_focus.call_deferred()
	elif nm == "duo":
		duo_vus = "?"
		_paint_duo()
		(duo_cont if duo_cont.visible else duo_cont.get_parent().get_child(3)).grab_focus.call_deferred()
	elif nm == "over":
		_grab(screens.over, over_suite.text if over_suite.visible else ("Changer de mode" if G.reseau.invite else "Rejouer"))
	elif nm == "etabli":
		paint_bench()
	elif nm == "troc":
		paint_troc()
	elif nm == "sac":
		paint_sac()

func _grab(s: Control, text: String) -> void:
	for b in s.find_children("*", "Button", true, false):
		if b.text == text:
			b.grab_focus.call_deferred()
			return


# ------------------------------------------------------------------ icônes des pièces (rendu 3D une fois)
func make_icons() -> void:
	for one in G.D.ITEMS:
		var vp := SubViewport.new()
		vp.size = Vector2i(192, 192)
		vp.own_world_3d = true
		vp.transparent_bg = true
		vp.msaa_3d = Viewport.MSAA_4X
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		vp.name = "Icone_" + String(one.id)
		G.main.add_child(vp)
		var env := Environment.new()
		env.background_mode = Environment.BG_CLEAR_COLOR
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.5, 0.48, 0.45)
		env.ambient_light_energy = 0.6
		env.tonemap_mode = Environment.TONE_MAPPER_AGX
		var we := WorldEnvironment.new()
		we.environment = env
		vp.add_child(we)
		var m: Node3D = G.quest.item_model(one.id)
		vp.add_child(m)
		var cam := Camera3D.new()
		cam.fov = 30
		var c := Vector3(0, 0.065, 0)
		cam.position = c + Vector3(0.22, 0.2, 0.34)
		vp.add_child(cam)
		cam.look_at_from_position(cam.position, c)
		var l := DirectionalLight3D.new()
		l.light_energy = 2.4
		l.rotation = Vector3(-0.7, 0.6, 0)
		vp.add_child(l)
		var l2 := OmniLight3D.new()
		l2.position = c + Vector3(-0.3, 0.1, -0.2)
		l2.light_color = Color(1.0, 0.75, 0.45)
		l2.light_energy = 1.5
		l2.omni_range = 2.0
		vp.add_child(l2)
		_grab_icon.call_deferred(vp, one.id)

func _grab_icon(vp: SubViewport, id: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	inv_slots[id].tex.texture = ImageTexture.create_from_image(img)
	vp.queue_free()


static func num(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "\u202f" + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out

# ------------------------------------------------------------------ événements
func _on_message(text: String, col: Color) -> void:
	msg_l.text = text
	msg_l.label_settings.font_color = col.lerp(Color("#e9e4d8"), 0.45)
	msg_t = 0.0

func _on_hit(_z, h, _how) -> void:
	cross.hit_t = 0.2 if h else 0.14
	cross.kill = false
	cross.head = h
	cross.pop = 1.0 if h else 0.5
	Sfx.play("tick_head" if h else "tick", -9.0 if h else -12.0)

func _on_kill(_z, h, _how) -> void:
	cross.hit_t = 0.3 if h else 0.2
	cross.kill = true
	cross.head = h
	cross.pop = 1.0
	Sfx.play("tick_headkill" if h else "tick_kill", -6.0 if h else -8.0)

func _on_spike(_a: float, reason: String) -> void:
	_on_message("ALERTE · CONFINEMENT ROMPU" if reason == "porte" else ("ALERTE · LE COURANT ATTIRE LES MORTS" if reason == "courant" else "ALERTE"), Color("#ff5a40"))

func _on_zone(z: String) -> void:
	zone_l.text = G.D.ZONES[z].name
	zone_t = 0.0

## Le nom d'un quartier ou d'un lieu, comme une zone.
func lieu(n: String) -> void:
	zone_l.text = n.to_upper()
	zone_t = 0.0

## Une arme de corps à corps prise en main : son nom et la touche pour changer.
func toast_melee(a: String) -> void:
	_on_message("%s · %s : ARME SUIVANTE" % [String(G.melee.ARMES[a].nom).to_upper(), "CROIX DROITE" if G.inp.dev == "pad" else "3"], Color("#e8e0c0"))

func _on_gun(id: String) -> void:
	_on_message(String(G.WEAPONS[id].name).to_upper(), Color("#e8e0c0"))


# ------------------------------------------------------------------ chaque image
func _boss_bar(dt: float) -> void:
	var C = G.campagne
	var chef = G.esprits.chef if G.esprits else null
	if chef != null and (not is_instance_valid(chef) or chef.dead): chef = null
	var on: bool = (C != null and C.boss_alive()) or chef != null
	boss_p.modulate.a = move_toward(boss_p.modulate.a, 1.0 if on else 0.0, dt * 3.0)
	if not on: return
	if chef != null:
		var ke: float = clampf(chef.hp / chef.max_hp, 0.0, 1.0)
		boss_shown = move_toward(boss_shown, ke, dt * 0.25) if boss_shown > ke else ke
		boss_fill.size.x = 716.0 * ke; boss_lag.size.x = 716.0 * boss_shown; boss_fill.color = Color("#48c86a"); boss_name.text = "RAYMOND « LA FOUDRE »"
		return
	var k: float = clampf(C.boss.hp / C.boss.max_hp, 0.0, 1.0)
	boss_shown = move_toward(boss_shown, k, dt * 0.25) if boss_shown > k else k
	boss_fill.size.x = 716.0 * k
	boss_lag.size.x = 716.0 * boss_shown
	boss_fill.color = Color("#ffd84a") if C.boss.stun > 0.0 else Color("#c81e14")
	boss_name.text = "LE COLOSSE · ENRAGÉ" if C.boss.rage else "LE COLOSSE"

func tick(dt: float, prompt) -> void:
	var P = G.player
	var g: Dictionary = P.gun()
	var w: Dictionary = G.WEAPONS[g.id]
	var nt: int = G.troc.total() if G.troc else 0
	pts_l.text = ("%d OBJET%s DE TROC" % [nt, "S" if nt > 1 else ""]) if nt > 0 else ""
	var me: bool = G.melee != null and G.melee.en_main
	wname_l.text = String(G.melee.ARMES[G.melee.arme].nom if me else w.name).to_upper()
	var scie: bool = me and G.melee.arme == "tronco"
	var asp: bool = me and G.melee.arme == "aspire"
	mag_l.text = str(int(ceilf(G.melee.essence))) if scie else str(int(ceilf(G.melee.sac))) if asp else ("—" if me or w.get("melee", 0) else str(int(g.mag)))
	mag_l.label_settings.font_color = Color("#ff4030") if ((G.melee.essence < 20.0) if scie else (g.mag <= ceili(w.mag * 0.25) and not me and not w.get("melee", 0))) else (Color("#7fe8ff") if w.has("energy") else Color.WHITE)
	res_l.text = ("/ " + str(G.weapons.cap(g)) + " ϟ") if w.has("energy") else ("" if w.get("melee", 0) else "/ " + str(G.weapons.spare(g)))
	if me: res_l.text = "% ESSENCE" if scie else ("/ %d DANS LE BOCAL" % int(G.melee.SAC) if asp else "")
	cond_l.text = "" if me else G.weapons.status(g)
	bless_l.text = G.bless.status()
	if G.bless.bleed > 0: bless_l.modulate.a = 0.65 + 0.35 * sin(G.time * 5.0)
	else: bless_l.modulate.a = 1.0
	cond_l.label_settings.font_color = Color("#ff7a50") if g.get("jam", false) else SAND
	var spread: float = G.weapons.spread_now(w, G.time - G.weapons.last_fire)
	cross.s = 4.0 + spread * 650.0
	var hide_x: bool = P.ads > 0.5 or P.sprinting or P.reload > 0.0 or G.mode != "play" or G.main.get("voit") != null
	cross.a = move_toward(cross.a, 0.0 if hide_x else 1.0, dt * 8.0)
	cross.hit_t = maxf(0.0, cross.hit_t - dt)
	cross.pop = maxf(0.0, cross.pop - dt * 9.0)
	cross.queue_redraw()
	var sk := 0.0
	if w.get("zoom", 0) and P.reload <= 0.0 and G.mode == "play": sk = smoothstep(0.82, 0.96, P.ads)
	scope_rect.visible = sk > 0.01
	if scope_rect.visible: scope_mat.set_shader_parameter("a", sk); scope_mat.set_shader_parameter("dec", Vector2(-G.weapons.tenue.x, -G.weapons.tenue.y) * 1.6)
	# vie
	var hpk: float = P.hp / P.hp_max
	hp_back.modulate.a = move_toward(hp_back.modulate.a, 1.0 if P.hp < P.hp_max - 1.0 else 0.72, dt * 2.5)
	hp_fill.size.x = 316.0 * clampf(hpk, 0.0, 1.0)
	hp_lag.size.x = maxf(hp_fill.size.x, move_toward(hp_lag.size.x, hp_fill.size.x, dt * 90.0))      # la vie perdue s'efface en rouge
	hp_fill.color = Color("#e9e6de") if hpk > 0.5 else (Color("#f0b040") if hpk > 0.25 else Color("#ff4a2c").lerp(Color("#ffb0a0"), 0.5 + 0.5 * sin(G.time * 7.0)))
	bless_l.visible = bless_l.text != ""
	var hk := "croix bas" if G.inp.dev == "pad" else G.key_name("soin")
	med_l.text = ("TROUSSE" if P.meds < 2 else "TROUSSES") + " \u00d7%d" % P.meds + ("   ·   %s : se soigner" % hk if P.meds > 0 and hpk < 0.5 and G.mode == "play" else "")
	if not P.jets.is_empty():
		var nb: int = P.jets.count("bouteille")
		var nr: int = P.jets.count("brique")
		var jt: PackedStringArray = []
		if nb > 0: jt.append(("BOUTEILLE" if nb < 2 else "BOUTEILLES") + " \u00d7%d" % nb)
		if nr > 0: jt.append(("BRIQUE" if nr < 2 else "BRIQUES") + " \u00d7%d" % nr)
		med_l.text += "   ·   " + "  ".join(jt) + " (%s)" % ("LB" if G.inp.dev == "pad" else G.key_name("lancer"))
	med_l.label_settings.font_color = Color("#cfd8c4") if P.meds > 0 else Color(0.6, 0.6, 0.6, 0.7)
	med_l.modulate.a = move_toward(med_l.modulate.a, 1.0 if (P.hp < P.hp_max - 1.0 or P.heal_left > 0.0 or P.meds > 0) else 0.35, dt * 2.5)
	# lampe : bleu, orange sous 25 %, rouge vide ; éteinte = gris
	var bk := "CROIX HAUT" if G.inp.dev == "pad" else G.key_name("lampe")
	bat_l.text = ("LAMPE %d %%" % ceili(P.battery)) + ("" if P.torch_on else "   ·   ÉTEINTE (%s)" % bk) + (("   ·   PILES VIDES" if P.battery <= 0.0 else "   ·   PILES FAIBLES") + "   ·   %s : SECOUER" % ("CROIX GAUCHE" if G.inp.dev == "pad" else G.key_name("secouer")) if P.battery <= 25.0 and P.torch_on else "")
	bat_l.label_settings.font_color = Color(0.6, 0.6, 0.6, 0.8) if not P.torch_on else (Color("#b9c6cf") if P.battery > 25.0 else (Color("#ffb040") if P.battery > 0.0 else Color("#ff5a40")))
	bat_l.modulate.a = move_toward(bat_l.modulate.a, 1.0 if (P.battery < 60.0 or not P.torch_on) else 0.45, dt * 2.5)
	# voile
	var hurt := clampf((1.0 - hpk) / 0.75, 0.0, 1.0) * (1.4 if G.mode == "dead" else 1.0)
	fx_mat.set_shader_parameter("hurt", hurt)
	fx_mat.set_shader_parameter("vig", 1.0 + P.ads * 0.35)
	# étape 23 : essoufflé, le voile des bords bat avec le souffle
	fx_mat.set_shader_parameter("puff", clampf((P.puff - 0.25) / 0.75, 0.0, 1.0) * (0.6 + 0.15 * sin(G.time * TAU / lerpf(1.5, 0.78, P.puff))))
	var alarm := 0.0
	if G.director.alarm_t > 0.0:
		alarm = (sin(G.time * 6.3) * 0.5 + 0.5) * minf(1.0, G.director.alarm_t / 2.0)
	fx_mat.set_shader_parameter("alarm", alarm)
	fx_mat.set_shader_parameter("hit_a", P.hit_dir_t)
	fx_mat.set_shader_parameter("hit_ang", -(P.hit_dir - P.yaw + PI))
	var vs := root.get_viewport_rect().size
	fx_mat.set_shader_parameter("aspect", vs.x / vs.y)
	# menace
	var lv: float = G.director.level
	var lab: Array = G.director.label_of(lv)
	var col := Color(lab[2])
	thr_l.text = "MENACE · " + lab[1]
	thr_l.label_settings.font_color = col
	thr_fill.color = col
	thr_fill.size.x = lerpf(thr_fill.size.x, 328.0 * clampf(lv / 10.0, 0.02, 1.0), minf(1.0, dt * 4.0))
	var al = G.director.alarm_t > 0.0
	thr_bar.modulate = Color(1.6, 0.7, 0.6) if al and fmod(G.time, 0.6) < 0.3 else Color.WHITE
	# la menace ne s'affiche que quand elle change, ou pendant une alarme
	_thr_t = 6.0 if thr_l.text != _thr_txt or al else maxf(0.0, _thr_t - dt)
	_thr_txt = thr_l.text
	thr_box.modulate.a = move_toward(thr_box.modulate.a, 1.0 if _thr_t > 0.0 else 0.0, dt * 1.5)
	clock_l.text = G.fmt_time(G.time)
	kills_l.text = "%d éliminés" % G.kills
	# texte d'action
	var ptxt := ""
	if prompt != null and G.mode == "play":
		ptxt = prompt.text.call()
	if ptxt != prompt_last:
		prompt_last = ptxt
		prompt_r.text = ptxt
		prompt_p.visible = ptxt != ""
		prompt_p.reset_size()
	var hok: float = G.player.hold_k if G.mode == "play" else 0.0
	hold_back.visible = hok > 0.0 and ptxt != ""
	if hold_back.visible:
		hold_fill.size.x = 218.0 * hok
		hold_back.position = prompt_p.position + Vector2((prompt_p.size.x - 220.0) * 0.5, prompt_p.size.y + 6.0)
	# objectif
	var ot := _objective()
	var tg = G.radio.target()
	if tg != null:
		var dist := Vector2(G.player.x, G.player.z).distance_to(tg)
		if dist > 5.0: ot += "  ·  %d m" % int(dist)
	obj_l.text = ot
	obj_flash = maxf(0.0, obj_flash - dt)
	if obj_flash > 0.0:
		obj_h.text = "NOUVEL OBJECTIF"
		obj_h.label_settings.font_color = Color("#ffd84a").lerp(Color("#f0a020"), 0.5 + 0.5 * sin(G.time * 9.0))
	else:
		obj_h.text = "OBJECTIF"
		obj_h.label_settings.font_color = Color("#f0a020")
	# à deux : le coéquipier
	ami_box.visible = G.reseau.ami_la()
	if ami_box.visible:
		var am = G.reseau.ami
		var am_d := Vector2(am.x - P.x, am.z - P.z).length()
		ami_l.text = am.nom.to_upper() + (" · À TERRE" if am.terre else "") + (" · %d m" % int(am_d) if am_d > 4.0 else "")
		var am_c := Color("#ff5a40") if am.terre else Color("#58c8ff")
		ami_l.label_settings.font_color = am_c
		ami_fill.color = am_c
		ami_fill.size.x = lerpf(ami_fill.size.x, 196.0 * clampf(am.vie, 0.0, 1.0), minf(1.0, dt * 8.0))
	_paint_map(dt)
	_boss_bar(dt)
	var st: String = G.radio.subtitle()
	var hp := false
	if st == "" and G.vivant:                  # étape 24 : le haut-parleur de l'armée
		st = G.vivant.subtitle(); hp = st != ""
	var vj: String = G.voix.sous_titre() if st == "" or hp else ""      # Julien et ses compagnons
	if vj != "": st = vj; hp = false
	if st != "":
		if sub_l.text != st:
			sub_l.text = st
			var who: String = G.voix.parleur() if vj != "" else ("HP" if hp else G.radio.speaker())
			sub_who.text = {"VALCOURT": "DR VALCOURT · RADIO", "ROUSSEL": "LIEUTENANT ROUSSEL · RADIO", "PILOTE": "PILOTE · RADIO"}.get(who, who)
			sub_who.label_settings.font_color = G.cine.COUL.get(who, Color("#f0b040"))
			if who.begins_with("DICTA:"):          # étape 22 : un dictaphone trouvé
				sub_who.text = "DICTAPHONE · " + who.trim_prefix("DICTA:").to_upper()
				sub_who.label_settings.font_color = Color("#b8c0a0")
			if hp:
				sub_who.text = "HAUT-PARLEUR · ARMÉE"
				sub_who.label_settings.font_color = Color("#a9b89a")
			sub_p.reset_size()
			sub_p.position.x = (root.size.x - sub_p.size.x) / 2.0
			# le bas de la boîte reste au même endroit, au-dessus de « TROUSSE · LAMPE », quelle que soit la taille
			sub_p.position.y = root.size.y - 120.0 - sub_p.size.y
		sub_p.modulate.a = move_toward(sub_p.modulate.a, 1.0, dt * 6.0)
	else:
		sub_p.modulate.a = move_toward(sub_p.modulate.a, 0.0, dt * 3.0)
	tip_l.text = "Fouille les meubles et les corps : ce qu'on trouve se troque  ·  l'objectif est en haut à gauche, sous la vie" if G.time < 16.0 and not G.demo and st == "" else ""
	_paint_inv()
	# animations : message, zone, points
	msg_t += dt
	var mk := msg_t / 2.6
	msg_l.modulate.a = 0.0 if mk >= 1.0 else (mk / 0.1 if mk < 0.1 else (1.0 if mk < 0.75 else 1.0 - (mk - 0.75) / 0.25))
	msg_l.pivot_offset = msg_l.size / 2.0

	zone_t += dt
	var zk := zone_t / 4.0
	zone_l.modulate.a = 0.0 if zk >= 1.0 else (zk / 0.12 if zk < 0.12 else (1.0 if zk < 0.8 else 1.0 - (zk - 0.8) / 0.2))
	zone_fv.spacing_glyph = int(lerpf(26.0, 12.0, clampf(zk / 0.12, 0.0, 1.0)))
	var keep: Array = []
	for p in pop_list:
		p.t += dt
		var k: float = p.t / 0.9
		if k >= 1.0:
			p.l.queue_free()
			continue
		p.l.position = Vector2(p.x - 30.0 * k, -40.0 - 70.0 * k)
		p.l.modulate.a = 1.0 - k
		keep.append(p)
	pop_list = keep
	if show_fps:
		fps_l.text = "%d i/s · %d zombies · menace %.2f · %s\n%s" % [Engine.get_frames_per_second(), G.zombies.size(), lv, G.QUALITY_NAMES[int(G.settings.quality)], G.mesure]
	else:
		fps_l.text = ""


func _objective() -> String:
	return G.radio.objective()


## Nouvel objectif : le titre « NOUVEL OBJECTIF » clignote quelques secondes.
func new_objective() -> void:
	obj_flash = 4.5
	Sfx.play("ui_ok", -8.0)


## La grille vue de dessus (1 pixel = 1 case) : sol des zones ouvertes, sol encore fermé (plus sombre), obstacles,
## portes fermées (orange), maisons de la ville. Refaite quand une porte s'ouvre.
## Le fond (rues, trottoirs, pelouses, bâtiments des quartiers) est dessiné d'avance par tools/quartiers.py à 3 points
## par mètre ; par-dessus, ce qui change : les pièces ouvertes, les portes, les maisons. Plus de quadrillage.
const MAP_K := 3
var map_fond: Image

var _map_tache := -1
var _map_neuve: Image

## Refaite dans un fil à part (0,03 à 0,1 s de calcul : c'était un gel à chaque porte ouverte) ; tout de suite la première fois.
func refresh_map() -> void:
	map_fini()
	if _map_tache >= 0: return                      # une carte se dessine déjà : la suivante juste après
	map_dirty = false
	var Z := Quartiers.ZONE
	if map_fond == null:
		var t: Texture2D = load("res://assets/quartiers_carte.png")
		map_fond = t.get_image() if t else Image.create(int(Z.size.x) * MAP_K, int(Z.size.y) * MAP_K, false, Image.FORMAT_RGBA8)
		if map_fond.is_compressed(): map_fond.decompress()
		if map_fond.has_mipmaps(): map_fond.clear_mipmaps()
		map_fond.convert(Image.FORMAT_RGBA8)
		Club.dessine(map_fond, MAP_K)
		Bowling.dessine(map_fond, MAP_K)
	var ouvert := {}
	for z in G.D.ZONES: ouvert[z] = G.shop.zone_open(z)
	if map_tex == null:
		map_img = _dessine_carte(ouvert, Grid.solid.duplicate())
		map_tex = ImageTexture.create_from_image(map_img)
		map_mat.set_shader_parameter("map", map_tex)
		map_mat.set_shader_parameter("origin", Z.position)
		map_mat.set_shader_parameter("size", Z.size)
	else:
		var sol = Grid.solid.duplicate()
		_map_tache = WorkerThreadPool.add_task(func(): _map_neuve = _dessine_carte(ouvert, sol))

## La carte dessinée à côté est-elle prête ?
func map_fini(attendre := false) -> void:
	if _map_tache < 0 or not (attendre or WorkerThreadPool.is_task_completed(_map_tache)): return
	WorkerThreadPool.wait_for_task_completion(_map_tache); _map_tache = -1
	map_img = _map_neuve; _map_neuve = null
	map_tex.update(map_img)

func _exit_tree() -> void: map_fini(true)

func _dessine_carte(ouvert: Dictionary, sol) -> Image:
	var Z := Quartiers.ZONE
	var img: Image = map_fond.duplicate()
	var open_floor := Color(0.5, 0.51, 0.52, 0.97)
	var shut_floor := Color(0.24, 0.25, 0.27, 0.75)
	var house := Color(0.77, 0.74, 0.66, 1.0)
	var obst := Color(0.36, 0.36, 0.36, 0.97)
	var door := Color(0.95, 0.55, 0.12, 1.0)
	var none := Color(0, 0, 0, 0)
	for j in Grid.NZ:
		var z0 := Grid.OZ + j
		if z0 < -85 or z0 >= 192: continue
		var run := -1
		var rc := none
		for x in range(-76, 133):
			var col := none
			if x < 132:
				var c := Grid.idx(x - Grid.OX, j)
				var z: String = Grid.zone_of[c]
				var h: float = sol[c]
				if Grid.door_of[c] != null and h >= Grid.WALL: col = door
				elif z == "": pass
				elif z == "ville":
					if h >= 1.2: col = house
					elif h >= 0.5 and not Grid.post.has(c): col = obst
				elif h >= Grid.WALL: pass
				elif h >= 0.3: col = obst
				else:
					col = open_floor if ouvert.get(z, false) else shut_floor
			if col != rc:
				if rc.a > 0.0:
					img.fill_rect(Rect2i((run - int(Z.position.x)) * MAP_K, (z0 - int(Z.position.y)) * MAP_K, (x - run) * MAP_K, MAP_K), rc)
				run = x; rc = col
	return img


## Une deuxième cible sur la carte (la quête suivie au chapitre 2 : hud_aero.gd).
func cible_quete() -> Variant: return null

func _paint_map(dt: float) -> void:
	map_fini()
	if map_dirty: refresh_map()
	var P = G.player
	var outside: bool = G.zone == "ville"
	var R := 46.0 if outside else 28.0
	var cur_r: float = map_mat.get_shader_parameter("radius_m") if map_mat.get_shader_parameter("radius_m") != null else R
	R = lerpf(cur_r, R, minf(1.0, dt * 2.0))
	map_mat.set_shader_parameter("radius_m", R)
	map_mat.set_shader_parameter("player", Vector2(P.x, P.z))
	map_mat.set_shader_parameter("yaw", P.yaw)
	var fwd := Vector2(-sin(P.yaw), -cos(P.yaw))
	var right := Vector2(cos(P.yaw), -sin(P.yaw))
	map_mat.set_shader_parameter("hurt", clampf((0.4 - P.hp / P.hp_max) * 3.0, 0.0, 1.0))
	# même calcul que le shader, à l'envers : du monde vers le rectangle
	var me := Vector2(MAP_PX.x * 0.5, MAP_PX.y * MAP_CY)
	var half := MAP_PX.y * 0.5
	var to_px := func(w: Vector2) -> Vector2:
		var d := (w - Vector2(P.x, P.z)) / R
		var b := maxf(d.dot(fwd), -2.0)
		var k := 1.0 / (1.0 + MAP_TILT * b)
		return me + Vector2(d.dot(right) * k, -b * k) * half
	var cadre := Rect2(Vector2.ZERO, MAP_PX).grow(-13.0)
	# ramène un point hors du cadre sur le bord, dans sa direction
	var bord := func(q: Vector2) -> Vector2:
		var v: Vector2 = q - me
		var k := 1.0
		if v.x > 0.0: k = minf(k, (cadre.end.x - me.x) / v.x)
		elif v.x < 0.0: k = minf(k, (cadre.position.x - me.x) / v.x)
		if v.y > 0.0: k = minf(k, (cadre.end.y - me.y) / v.y)
		elif v.y < 0.0: k = minf(k, (cadre.position.y - me.y) / v.y)
		return me + v * k
	# E2 : plus de points rouges des zombies sur la mini-carte (on les entend, on ne les voit pas venir)
	var tg = G.radio.target()
	if tg != null:
		var q: Vector2 = to_px.call(tg)
		map_over.obj_out = not cadre.has_point(q)
		map_over.obj = bord.call(q) if map_over.obj_out else q
	else:
		map_over.obj = null
	var t2 = cible_quete()
	map_over.obj2 = null
	if t2 != null:
		var q: Vector2 = to_px.call(t2)
		map_over.obj2_out = not cadre.has_point(q)
		map_over.obj2 = bord.call(q) if map_over.obj2_out else q
	map_over.amis = []
	if G.reseau and G.reseau.ami_la():
		var A = G.reseau.ami
		var q: Vector2 = to_px.call(Vector2(A.x, A.z))
		var out: bool = not cadre.has_point(q)
		var h := Vector2(-sin(A.yaw), -cos(A.yaw))
		map_over.amis.append([bord.call(q) if out else q, out, Vector2(h.dot(right), -h.dot(fwd)).normalized(), A.terre])
	# le nord (−z dans le monde), sur le bord
	var nd := Vector2(Vector2(0, -1).dot(right), -Vector2(0, -1).dot(fwd))
	map_over.north = bord.call(me + nd * 1000.0)
	map_over.me = me
	map_over.t = G.time
	map_over.font = _font("inter_k")
	map_over.queue_redraw()


func _paint_inv() -> void:
	var n := 0
	for one in G.D.ITEMS:
		var st: String = G.quest.it[one.id].st
		var s: Dictionary = inv_slots[one.id]
		if st != "cachee":
			n += 1
		if st == s.st:
			continue
		s.st = st
		var sb: StyleBoxFlat = s.p.get_theme_stylebox("panel")
		if st == "cachee":
			sb.border_color = Color(1, 1, 1, 0.15); sb.bg_color = Color(0, 0, 0, 0.45)
			s.tex.modulate = Color(0.25, 0.25, 0.25, 0.8); s.l.modulate.a = 0.6
		elif st == "portee":
			sb.border_color = Color("#ffd84a"); sb.bg_color = Color(0.24, 0.18, 0.02, 0.6)
			s.tex.modulate = Color.WHITE; s.l.modulate.a = 1.0
		else:
			sb.border_color = GREEN; sb.bg_color = Color(0.08, 0.24, 0.04, 0.6)
			s.tex.modulate = Color.WHITE; s.l.modulate.a = 1.0
	var placed: int = G.quest.placed()
	inv_h.text = ("PLAN · %d/3 POSÉES" % placed) if placed > 0 else ("PIÈCES DU PLAN · %d/3" % n)
	# le courant est revenu : les pièces du plan ne servent plus, on montre les objets de quête portés
	var after: bool = G.act2.turbine >= 2 or G.act2.city_seen
	inv_row.visible = not after
	var bag: Array = G.quetes.bag() if after and G.quetes else []
	var txt := "\n".join(bag)
	if txt != bag_shown:
		bag_shown = txt
		bag_l.text = txt
	bag_l.visible = after and not bag.is_empty()
	if after: inv_h.text = "OBJETS PORTÉS" if not bag.is_empty() else ""
	_paint_craft()
	var pk := ",".join(G.player.perks)
	if pk != perks_shown:
		perks_shown = pk
		for c in perks_box.get_children():
			c.queue_free()
		for s in G.D.SERUMS:
			if s.id in G.player.perks:
				var p := PanelContainer.new()
				var sb := _box(Color(0, 0, 0, 0.55), Color(s.color), 2, 11)
				sb.content_margin_left = 9; sb.content_margin_right = 9; sb.content_margin_top = 3; sb.content_margin_bottom = 3
				sb.shadow_color = Color(s.color, 0.5)
				sb.shadow_size = 6
				p.add_theme_stylebox_override("panel", sb)
				perks_box.add_child(p)
				_label(p, String(s.name).replace("Sérum ", "").to_upper(), _ls("inter_k", 12, Color.WHITE, 1))


## Pièces de craft : une ligne par arme dont on a au moins une pièce (« RIVETEUSE ●●○ »), jaune quand elle est
## complète (à fabriquer à l'établi).
func _paint_craft() -> void:
	if G.craft == null: return
	var sig := ""
	for pid in G.craft.PARTS: sig += G.craft.it[pid].st.substr(0, 1)
	sig += ",".join(G.craft.made)
	if sig == craft_sig: return
	craft_sig = sig
	for c in craft_box.get_children():
		c.queue_free()
	var n: int = G.craft.found()
	if n == 0: return
	_label(craft_box, "PIÈCES DE CRAFT · %d/25" % n, _ls("inter_k", 14, Color("#9be36a"), 1), HORIZONTAL_ALIGNMENT_RIGHT)
	for a in G.craft.ARMS:
		if a.id in G.craft.made:
			continue
		var c: int = G.craft.count(a)
		if c == 0: continue
		var held: int = a.parts.filter(func(p): return G.craft.held(p)).size()
		var full: bool = held == a.parts.size()
		var dots := ""
		for pid in a.parts: dots += "●" if G.craft.it[pid].st != "cachee" else "○"
		var t := String(a.name).to_upper() + "  " + dots + ("  · ÉTABLI" if full else "")
		_label(craft_box, t, _ls("inter_s", 14, Color("#ffd84a") if full else Color("#e0d6bc"), 1), HORIZONTAL_ALIGNMENT_RIGHT)


func set_loading(text: String) -> void:
	load_l.text = text
