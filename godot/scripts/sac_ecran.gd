extends Control
## L'écran du sac (demande du propriétaire du 19 décembre 2026, d'après son image de référence) : le jeu flouté
## derrière, des cadres sombres au bord usé, une barre d'onglets (Inventaire · Carte · Quêtes · Paramètres) et une
## croix rouge pour fermer ; à gauche la grille 6 × 4 du sac (sac.gd), à droite le détail de l'objet choisi (ou le sac
## dessiné, « Sélectionnez un objet… »), l'équipement (2 armes longues + 1 arme de poing) et la ceinture ; en bas les
## touches : E utiliser, R jeter, F équiper, souris : déplacer (glisser un objet dans la grille). En haut à gauche :
## vie, lampe, souffle. Tout est dessiné en code (icônes comprises) ; mises en page pour 1920 × 1080, centrées.
## Clavier : flèches / ZQSD pour choisir, 1 à 4 pour les onglets ; manette : croix, A utiliser, X jeter, Y équiper,
## LB / RB pour les onglets. Échap, Tab ou B ferment (main.gd).

const REF := Vector2(1920, 1080)
const CELL := 143.0
const GAP := 9.0
const GRID0 := Vector2(427, 290)
const TABS := [["inv", "INVENTAIRE", 428.0, 307.0], ["carte", "CARTE", 750.0, 270.0], ["quetes", "QUÊTES", 1030.0, 260.0],
	["params", "PARAMÈTRES", 1300.0, 330.0]]
const SAND := Color("#d8ccb0")
const PALE := Color("#c9c2b4")
const DIM := Color("#77716a")
const RED := Color("#b3261e")

var hud                                  # hud.gd (objectifs, carte)
var tab := "inv"
var sel: Variant = null                           # {"k": "item", "key", "id"} ou {"k": "gun", "i"}
var cursor := Vector2i(0, 0)             # y = 4 : la rangée des armes
var drag: Variant = null                          # {"key", "id", "w", "h", "grab" (case prise dans l'objet), "start", "on"}
var mouse := Vector2(-1, -1)
var msg := ""
var msg_t := 0.0
var panels := {}
var layer: Control
var bg: ColorRect
var map_rect: ColorRect
var map_mat: ShaderMaterial
var quest_scroll: ScrollContainer
var quest_list: VBoxContainer

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	bg = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bm := ShaderMaterial.new()
	bm.shader = load("res://shaders/ui_flou.gdshader")
	bg.material = bm
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var gr: Shader = load("res://shaders/ui_grunge.gdshader")
	var i := 0
	for nm in ["tabs", "act", "close", "main", "right", "big", "keys"]:
		var r := ColorRect.new()
		var m := ShaderMaterial.new()
		m.shader = gr
		m.set_shader_parameter("seed", float(i) * 3.7)
		r.material = m
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(r)
		panels[nm] = r
		i += 1
	_style("act", Color(0.5, 0.07, 0.06, 0.96), Color(0.86, 0.35, 0.3, 0.7))
	_style("close", Color(0.05, 0.04, 0.04, 0.9), Color(0.75, 0.13, 0.1, 0.95))
	map_rect = ColorRect.new()
	map_mat = ShaderMaterial.new()
	map_mat.shader = load("res://shaders/minimap.gdshader")
	map_rect.material = map_mat
	map_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(map_rect)
	quest_scroll = ScrollContainer.new()
	quest_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(quest_scroll)
	quest_list = VBoxContainer.new()
	quest_list.add_theme_constant_override("separation", 6)
	quest_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quest_scroll.add_child(quest_list)
	layer = Control.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.draw.connect(_draw_layer)
	add_child(layer)
	resized.connect(_place)

func _style(nm: String, b: Color, e: Color) -> void:
	var m: ShaderMaterial = panels[nm].material
	m.set_shader_parameter("bg", b)
	m.set_shader_parameter("edge", e)

## Origine de la mise en page 1920 × 1080 (centrée).
func _o() -> Vector2:
	return ((size - REF) / 2.0).floor()

func _r(x: float, y: float, w: float, h: float) -> Rect2:
	return Rect2(_o() + Vector2(x, y), Vector2(w, h))

func _pset(nm: String, r: Rect2, on := true) -> void:
	var c: ColorRect = panels[nm]
	c.visible = on
	c.position = r.position; c.size = r.size
	(c.material as ShaderMaterial).set_shader_parameter("size", r.size)

func _place() -> void:
	var inv := tab == "inv"
	_pset("tabs", _r(428, 49, 1326, 89))
	var t: Array = TABS.filter(func(e): return e[0] == tab)[0]
	_pset("act", _r(t[2], 49, t[3], 89))
	_pset("close", _r(1805, 49, 92, 89))
	_pset("main", _r(402, 177, 950, 737), inv)
	_pset("right", _r(1383, 177, 514, 737), inv)
	_pset("big", _r(402, 177, 1495, 737), not inv)
	_pset("keys", _r(505, 945, 960, 77), inv)
	var mr := _r(1150 - 340, 545 - 340, 680, 680)
	map_rect.position = mr.position; map_rect.size = mr.size
	map_rect.visible = tab == "carte"
	var qr := _r(440, 200, 1420, 690)
	quest_scroll.position = qr.position; quest_scroll.size = qr.size
	quest_scroll.visible = tab == "quetes"
	quest_list.custom_minimum_size = Vector2(qr.size.x - 30, 0)

## Ouvre l'écran (main.open_sac → hud.paint_sac).
func paint() -> void:
	if tab == "params": tab = "inv"
	drag = null
	_check_sel()
	_place()
	if tab == "quetes": _paint_quests()
	layer.queue_redraw()

func _process(dt: float) -> void:
	if not visible: return
	msg_t = maxf(0.0, msg_t - dt)
	if tab == "carte": _paint_map()
	layer.queue_redraw()

func _say(t: String) -> void:
	msg = t; msg_t = 2.6

func set_tab(t: String) -> void:
	if t == "params":
		G.main.close_sac()
		G.main.pause()
		return
	tab = t
	Sfx.play("ui_move", -8.0)
	_place()
	if t == "quetes": _paint_quests()

# ------------------------------------------------------------------ ce qui est choisi
func _cell_rect(x: int, y: int, w := 1, h := 1) -> Rect2:
	var p := _o() + GRID0 + Vector2(x, y) * (CELL + GAP)
	return Rect2(p, Vector2(w * CELL + (w - 1) * GAP, h * CELL + (h - 1) * GAP))

func _slot_rect(i: int) -> Rect2:
	return _r(1405 + i * 160, 742, 150, 104)

func _item_at(c: Vector2i) -> Variant:
	for e in G.sac.layout():
		if c.x >= e[1] and c.x < e[1] + e[3] and c.y >= e[2] and c.y < e[2] + e[4]: return e
	return null

func _cell_under(p: Vector2) -> Vector2i:
	var q := (p - _o() - GRID0) / (CELL + GAP)
	var c := Vector2i(floori(q.x), floori(q.y))
	if c.x < 0 or c.y < 0 or c.x >= G.sac.W or c.y >= G.sac.H: return Vector2i(-1, -1)
	return c

func _select_cursor() -> void:
	if cursor.y >= 4:
		cursor.x = clampi(cursor.x, 0, 2)
		var i := _slot_gun(cursor.x)
		sel = {"k": "gun", "i": i} if i >= 0 else null
		return
	var e = _item_at(cursor)
	sel = {"k": "item", "key": e[5], "id": e[0]} if e != null else null

## Les 3 cases d'arme : 0 et 1 armes longues, 2 arme de poing → indice dans P.guns (-1 : vide).
func _slot_gun(s: int) -> int:
	var P = G.player
	var longs: Array = []
	var pist := -1
	for i in P.guns.size():
		if int(G.WEAPONS[P.guns[i].id].get("pistol", 0)) == 1: pist = i
		else: longs.append(i)
	if s == 2: return pist
	return longs[s] if s < longs.size() else -1

func _check_sel() -> void:
	if sel == null: return
	if sel.k == "gun":
		if int(sel.i) >= G.player.guns.size(): sel = null
		return
	for e in G.sac.layout():
		if e[5] == sel.key: return
	# l'objet n'existe plus (utilisé, jeté) : un autre de la même sorte, sinon rien
	for e in G.sac.layout():
		if e[0] == sel.id: sel = {"k": "item", "key": e[5], "id": e[0]}; return
	sel = null

# ------------------------------------------------------------------ actions
func can_use() -> bool:
	if sel == null: return false
	if sel.k == "gun": return G.troc.count("entretien") > 0 and float(G.player.guns[sel.i].get("wear", 0.0)) >= 0.05
	return sel.id in ["trousse", "entretien", "bandage", "attelle", "dose"]

func can_drop() -> bool:
	if sel == null: return false
	return sel.k == "item" or G.player.guns.size() > 1

func can_equip() -> bool:
	if sel == null: return false
	if sel.k == "gun": return int(sel.i) != G.player.cur
	return sel.id in ["bouteille", "brique"]

func use() -> void:
	if sel == null: return
	var P = G.player
	if sel.k == "gun":
		if G.weapons.maintain(int(sel.i)): _say("ARME ENTRETENUE")
		else: _say("IL FAUT UN KIT D'ENTRETIEN")
	else:
		match String(sel.id):
			"trousse":
				if P.use_med(): _say("SOINS EN COURS")
				else: _say("PAS BESOIN DE SOINS")
			"bandage", "attelle", "dose":
				if G.bless.use(String(sel.id)): _say(String(G.bless.ITEMS[sel.id]).to_upper() + " UTILISÉ" + ("E" if sel.id != "bandage" else ""))
				else: _say({"bandage": "AUCUNE PLAIE À BANDER", "attelle": "TA JAMBE N'EN A PAS BESOIN", "dose": "PAS DE MORSURE"}[sel.id])
			"entretien":
				var best := -1
				for i in P.guns.size():
					if best < 0 or float(P.guns[i].get("wear", 0.0)) > float(P.guns[best].get("wear", 0.0)): best = i
				if best >= 0 and G.weapons.maintain(best): _say("%s ENTRETENU" % String(G.WEAPONS[P.guns[best].id].name).to_upper())
				else: _say("AUCUNE ARME À ENTRETENIR")
			"bouteille", "brique": _say("À LANCER EN JEU · %s" % G.key_name("lancer") if G.KEYS.has("lancer") else "À LANCER EN JEU")
			_:
				if String(sel.id).begins_with("mun_"): _say("EN JEU : R TENU POUR GARNIR LES CHARGEURS")
				else: _say("À TROQUER AVEC LES SURVIVANTS")
	_check_sel()

func drop() -> void:
	if not can_drop(): return
	if sel.k == "gun":
		_drop_gun(int(sel.i))
	else:
		G.sac.drop(String(sel.id))
		_say("JETÉ")
	_check_sel()

func equip() -> void:
	if sel == null: return
	var P = G.player
	if sel.k == "gun":
		if int(sel.i) != P.cur:
			G.weapons.swap_to_idx(int(sel.i))
			_say("EN MAIN : %s" % String(G.WEAPONS[P.guns[sel.i].id].name).to_upper())
	elif sel.id in ["bouteille", "brique"]:
		P.jets.erase(sel.id); P.jets.append(sel.id)      # la prochaine lancée
		_say("PRÊTE À LANCER")

## Poser une arme par terre (on peut la reprendre : caches.gd).
func _drop_gun(i: int) -> void:
	var P = G.player
	var g: Dictionary = P.guns[i]
	var d: Dictionary = G.caches._add("pose", g.id, Vector3(P.x, Rues.floor_y(P.x, P.z) + 0.03, P.z) + Vector3(-sin(P.yaw), 0, -cos(P.yaw)) * 0.5, P.yaw, true)
	d.mag = g.mag; d.mags = Array(g.get("mags", [])).duplicate(); d.wear = float(g.get("wear", 0.0))
	P.guns.remove_at(i)
	P.cur = clampi(P.cur - (1 if i < P.cur else 0), 0, P.guns.size() - 1)
	P.swap_to = -1; P.reload = 0.0
	Sfx.play("swap", -6.0)
	_say("ARME POSÉE")
	sel = null

# ------------------------------------------------------------------ souris, clavier, manette
func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion:
		mouse = ev.position
		if drag != null and not drag.on and mouse.distance_to(drag.start) > 8.0: drag.on = true
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		mouse = ev.position
		if ev.pressed: _press(ev.position)
		else: _release(ev.position)
		accept_event()

func _press(p: Vector2) -> void:
	for t in TABS:
		if _r(t[2], 49, t[3], 89).has_point(p): set_tab(t[0]); return
	if _r(1805, 49, 92, 89).has_point(p): G.main.close_sac(); return
	if tab != "inv": return
	for k in _key_rects():
		if k[0].has_point(p):
			call(k[1])
			return
	for s in 3:
		if _slot_rect(s).has_point(p):
			cursor = Vector2i(s, 4); _select_cursor(); Sfx.play("ui_move", -10.0); return
	var c := _cell_under(p)
	if c.x < 0: return
	cursor = c
	_select_cursor()
	var e = _item_at(c)
	if e != null:
		Sfx.play("ui_move", -10.0)
		drag = {"key": e[5], "id": e[0], "w": e[3], "h": e[4], "grab": c - Vector2i(e[1], e[2]), "start": p, "on": false}

func _release(p: Vector2) -> void:
	if drag == null: return
	var d = drag
	drag = null
	if not d.on: return
	var c := _cell_under(p)
	if c.x < 0: return
	var at: Vector2i = c - d.grab
	if G.sac.move(d.key, at.x, at.y):
		Sfx.play("pickup", -12.0, 1.2)
		cursor = at
		sel = {"k": "item", "key": d.key, "id": d.id}
	else:
		Sfx.play("deny", -8.0)

func _input(ev: InputEvent) -> void:
	if not visible or G.mode != "sac": return
	var mv := Vector2i.ZERO
	var act := ""
	if ev is InputEventKey and ev.pressed and not ev.echo:
		match ev.keycode:
			KEY_LEFT, KEY_A, KEY_Q: mv.x = -1
			KEY_RIGHT, KEY_D: mv.x = 1
			KEY_UP, KEY_W, KEY_Z: mv.y = -1
			KEY_DOWN, KEY_S: mv.y = 1
			KEY_1: act = "t_inv"
			KEY_2: act = "t_carte"
			KEY_3: act = "t_quetes"
			KEY_4: act = "t_params"
			KEY_F: act = "equip"
			_:
				if ev.keycode == G.key_of("utiliser"): act = "use"
				elif ev.keycode == G.key_of("recharger"): act = "drop"
	elif ev is InputEventJoypadButton and ev.pressed:
		match ev.button_index:
			JOY_BUTTON_DPAD_LEFT: mv.x = -1
			JOY_BUTTON_DPAD_RIGHT: mv.x = 1
			JOY_BUTTON_DPAD_UP: mv.y = -1
			JOY_BUTTON_DPAD_DOWN: mv.y = 1
			JOY_BUTTON_A: act = "use"
			JOY_BUTTON_X: act = "drop"
			JOY_BUTTON_Y: act = "equip"
			JOY_BUTTON_LEFT_SHOULDER: act = "t_prev"
			JOY_BUTTON_RIGHT_SHOULDER: act = "t_next"
	if mv == Vector2i.ZERO and act == "": return
	get_viewport().set_input_as_handled()
	var ids: Array = TABS.map(func(t): return t[0])
	match act:
		"use": if tab == "inv": use()
		"drop": if tab == "inv": drop()
		"equip": if tab == "inv": equip()
		"t_prev": set_tab(ids[(ids.find(tab) + 3) % 4])
		"t_next": set_tab(ids[(ids.find(tab) + 1) % 4])
		_:
			if act.begins_with("t_"): set_tab(act.substr(2))
	if mv != Vector2i.ZERO and tab == "inv":
		if cursor.y >= 4:
			if mv.y < 0: cursor = Vector2i(mini(cursor.x * 2, G.sac.W - 1), G.sac.H - 1)
			else: cursor.x = clampi(cursor.x + mv.x, 0, 2)
		else:
			var e = _item_at(cursor)
			# sauter par-dessus l'objet sous le curseur
			if e != null and mv.x > 0: cursor.x = e[1] + e[3] - 1
			if e != null and mv.y > 0: cursor.y = e[2] + e[4] - 1
			if e != null and mv.x < 0: cursor.x = e[1]
			if e != null and mv.y < 0: cursor.y = e[2]
			cursor += mv
			if cursor.y >= G.sac.H: cursor = Vector2i(clampi(cursor.x / 2, 0, 2), 4)
			cursor.x = clampi(cursor.x, 0, G.sac.W - 1); cursor.y = clampi(cursor.y, 0, 4)
		_select_cursor()
		Sfx.play("ui_move", -12.0)

func _key_rects() -> Array:
	return [[_r(525, 955, 200, 57), "use"], [_r(760, 955, 170, 57), "drop"], [_r(965, 955, 200, 57), "equip"]]

# ------------------------------------------------------------------ onglets Carte et Quêtes
func _paint_map() -> void:
	if hud == null: return
	hud.map_fini()
	if hud.map_tex == null or hud.map_dirty: hud.refresh_map()
	var P = G.player
	map_mat.set_shader_parameter("map", hud.map_tex)
	map_mat.set_shader_parameter("origin", Quartiers.ZONE.position)
	map_mat.set_shader_parameter("size", Quartiers.ZONE.size)
	map_mat.set_shader_parameter("radius_m", 95.0 if G.zone == "ville" else 60.0)
	map_mat.set_shader_parameter("player", Vector2(P.x, P.z))
	map_mat.set_shader_parameter("yaw", P.yaw)

func _paint_quests() -> void:
	if hud != null: hud.paint_objectives(quest_list)

# ------------------------------------------------------------------ dessin
func _txt(s: String, p: Vector2, font: String, sz: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	var f: Font = Paint.font(font)
	layer.draw_string(f, p + Vector2(2, 2), s, align, w, sz, Color(0, 0, 0, 0.7 * col.a))
	layer.draw_string(f, p, s, align, w, sz, col)

func _wrap(s: String, p: Vector2, font: String, sz: int, col: Color, w: float, align := HORIZONTAL_ALIGNMENT_LEFT) -> float:
	var f: Font = Paint.font(font)
	layer.draw_multiline_string(f, p, s, align, w, sz, -1, col)
	var lines := f.get_multiline_string_size(s, align, w, sz).y
	return lines

func _sb(col: Color, edge: Color, bw := 2, rad := 9) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col; s.border_color = edge
	s.set_border_width_all(bw); s.set_corner_radius_all(rad)
	s.anti_aliasing = true
	return s

func _draw_layer() -> void:
	var o := _o()
	_draw_bars(o)
	_draw_body(o)
	# onglets
	var ic := {"inv": "sac", "carte": "repere", "quetes": "alerte", "params": "rouage"}
	for i in TABS.size():
		var t: Array = TABS[i]
		var on: bool = t[0] == tab
		var hov: bool = _r(t[2], 49, t[3], 89).has_point(mouse)
		var col := Color.WHITE if on else (Color("#efe6d4") if hov else PALE)
		var f: Font = Paint.font("bebas")
		var tw: float = f.get_string_size(t[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
		var x0: float = o.x + t[2] + (t[3] - tw - 62.0) / 2.0
		Ico.draw(layer, ic[t[0]], Rect2(x0, o.y + 70, 44, 44), col)
		_txt(t[1], Vector2(x0 + 62, o.y + 109), "bebas", 40, col)
		if i < TABS.size() - 1 and TABS[i + 1][0] != tab and not on:
			var sx: float = o.x + t[2] + t[3] + (TABS[i + 1][2] - t[2] - t[3]) / 2.0
			layer.draw_line(Vector2(sx, o.y + 66), Vector2(sx, o.y + 122), Color(0.6, 0.57, 0.52, 0.55), 2.0)
	# la croix
	var cr := _r(1805, 49, 92, 89)
	var cc := cr.get_center()
	var xc := Color("#e0332a") if cr.has_point(mouse) else Color("#c42a22")
	layer.draw_line(cc + Vector2(-22, -22), cc + Vector2(22, 22), xc, 8.0, true)
	layer.draw_line(cc + Vector2(22, -22), cc + Vector2(-22, 22), xc, 8.0, true)
	match tab:
		"inv": _draw_inv(o)
		"carte": _draw_map(o)
		"quetes": pass

## H6 : la silhouette (sous les jauges) : plaies, jambe, morsure.
func _draw_body(o: Vector2) -> void:
	var B = G.bless
	var x: float = maxf(0.0, o.x) + 70.0
	var y: float = o.y + 300.0
	var base := Color(0.62, 0.6, 0.56, 0.55)
	var hurt := Color("#d0342a")
	var leg_c := base if B.leg == 0 else (Color("#e08a2a") if B.leg == 1 else Color("#d6c040"))
	layer.draw_circle(Vector2(x + 100, y + 22), 20.0, base)                      # tête
	layer.draw_style_box(_sb(base, Color(0, 0, 0, 0), 0, 14), Rect2(x + 70, y + 48, 60, 104))      # torse
	layer.draw_style_box(_sb(base, Color(0, 0, 0, 0), 0, 9), Rect2(x + 46, y + 52, 20, 92))         # bras
	layer.draw_style_box(_sb(base, Color(0, 0, 0, 0), 0, 9), Rect2(x + 134, y + 52, 20, 92))
	layer.draw_style_box(_sb(base, Color(0, 0, 0, 0), 0, 9), Rect2(x + 72, y + 156, 25, 118))        # jambes
	layer.draw_style_box(_sb(leg_c, Color(0, 0, 0, 0), 0, 9), Rect2(x + 103, y + 156, 25, 118))
	if B.leg == 2:
		for k in 3: layer.draw_line(Vector2(x + 100, y + 180 + k * 30), Vector2(x + 131, y + 180 + k * 30), Color("#3a3a3a"), 3.0)
	for k in B.bleed:
		var p: Vector2 = [Vector2(x + 56, y + 96), Vector2(x + 92, y + 90), Vector2(x + 144, y + 110)][k]
		layer.draw_circle(p, 9.0, hurt)
		layer.draw_colored_polygon(PackedVector2Array([p + Vector2(-6, -3), p + Vector2(6, -3), p + Vector2(0, -16)]), hurt)
	if B.bite:
		var bp := Vector2(x + 144, y + 70)
		layer.draw_arc(bp, 11.0, PI * 0.1, PI * 0.9, 10, Color("#a8d84a"), 3.0)
		layer.draw_arc(bp, 11.0, PI * 1.1, PI * 1.9, 10, Color("#a8d84a"), 3.0)
	var lines: PackedStringArray = []
	if B.bleed > 0: lines.append("Saigne · %d plaie%s · bandage" % [B.bleed, "s" if B.bleed > 1 else ""])
	if B.leg == 1: lines.append("Jambe touchée · attelle")
	elif B.leg == 2: lines.append("Attelle · encore %d min" % ceili(B.leg_t / 60.0))
	if B.bite: lines.append("Morsure · infection %d %%%s" % [roundi(B.infect), " (retenue)" if B.dose_t > 0.0 else ""])
	if lines.is_empty(): lines.append("Aucune blessure")
	for i in lines.size():
		_txt(lines[i], Vector2(x - 20, y + 310 + i * 24), "inter_b", 15, Color("#e0d6c4") if lines[0] != "Aucune blessure" else Color("#9c968a"))

func _draw_bars(o: Vector2) -> void:
	var P = G.player
	var rows := [["coeur", P.hp / P.hp_max, Color("#c42a24")], ["pile", P.battery / 100.0, Color("#d6a12c")],
		["souffle", P.stamina, Color("#2c8fd0")]]
	for i in rows.size():
		var y: float = o.y + 98 + i * 60
		var x: float = maxf(0.0, o.x) + 40.0
		Ico.draw(layer, rows[i][0], Rect2(x, y - 4, 44, 44), Color("#e8e2d6"))
		var br := Rect2(x + 58, y + 6, 232, 24)
		layer.draw_rect(br, Color(0, 0, 0, 0.6))
		layer.draw_rect(Rect2(br.position + Vector2(3, 3), Vector2((br.size.x - 6) * clampf(rows[i][1], 0.0, 1.0), br.size.y - 6)), rows[i][2])
		layer.draw_rect(br, Color(0.5, 0.47, 0.42, 0.5), false, 1.5)

func _draw_inv(o: Vector2) -> void:
	var S = G.sac
	var P = G.player
	# en-tête du sac
	Ico.draw(layer, "sac", Rect2(o.x + 428, o.y + 190, 60, 66), Color("#e8e2d6"))
	_txt("INVENTAIRE", o + Vector2(512, 247), "bebas", 54, Color("#f3ece0"))
	Ico.draw(layer, "poids", Rect2(o.x + 1000, o.y + 204, 40, 40), Color("#e8e2d6"))
	_txt("%s KG · %d / 24 CASES" % [String.num(S.weight(), 1).replace(".", ","), S.cells_used()], o + Vector2(1050, 240), "bebas", 34, Color("#f3ece0"))
	layer.draw_line(o + Vector2(404, 272), o + Vector2(1350, 272), Color(0.6, 0.57, 0.52, 0.35), 2.0)
	# les cases
	var hover := _cell_under(mouse)
	for y in S.H:
		for x in S.W:
			var r := _cell_rect(x, y)
			var e := Color(0.33, 0.32, 0.3, 0.85)
			if Vector2i(x, y) == hover and drag == null: e = Color(0.6, 0.58, 0.54, 0.9)
			layer.draw_style_box(_sb(Color(0.035, 0.033, 0.03, 0.72), e, 2, 9), r)
			# petites marques aux coins, comme des rivets
			for k in [Vector2(6, 6), Vector2(r.size.x - 6, 6), Vector2(6, r.size.y - 6), Vector2(r.size.x - 6, r.size.y - 6)]:
				layer.draw_circle(r.position + k, 1.6, Color(0.55, 0.53, 0.5, 0.6))
	# les objets
	for it in S.layout():
		var r := _cell_rect(it[1], it[2], it[3], it[4]).grow(-5)
		var is_sel: bool = sel != null and sel.k == "item" and sel.key == it[5]
		var dragging: bool = drag != null and drag.on and drag.key == it[5]
		var info: Array = S.info(it[0])
		var base: Color = info[3]
		var fill := Color(0.05, 0.048, 0.044).lerp(base, 0.32)
		fill.a = 0.95 if not dragging else 0.35
		layer.draw_style_box(_sb(fill, Color(base.r * 1.4, base.g * 1.4, base.b * 1.4, 0.55), 1, 7), r)
		if not dragging:
			Ico.draw(layer, it[0], _icon_box(r), Color("#ddd6c8"))
		var nm := String(info[2]).to_upper()
		if String(it[0]).begins_with("mun_"): nm = G.weapons.cal_name(String(it[0]).substr(4)).to_upper()
		_txt(nm, r.position + Vector2(10, r.size.y - 12), "inter_b", 13, Color("#efe8da"), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 20)
		if String(it[0]).begins_with("mun_"):
			var c := String(it[0]).substr(4)
			var n: int = _box_count(c, it[5])
			_txt(str(n), r.position + Vector2(0, 28), "bebas", 28, Color("#ffd84a"), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 10)
		if is_sel:
			layer.draw_style_box(_sb(Color(0, 0, 0, 0), Color("#e8c46a"), 3, 9), r.grow(3))
	# curseur clavier / manette
	if cursor.y < 4 and (sel == null or sel.k != "item"):
		layer.draw_style_box(_sb(Color(0, 0, 0, 0), Color(0.9, 0.85, 0.7, 0.5), 2, 9), _cell_rect(cursor.x, cursor.y).grow(2))
	# l'objet qu'on glisse
	if drag != null and drag.on:
		var at: Vector2i = _cell_under(mouse) - drag.grab
		var ok := false
		if _cell_under(mouse).x >= 0:
			var tr := _cell_rect(at.x, at.y, drag.w, drag.h)
			ok = _fits_drag(at)
			layer.draw_style_box(_sb(Color(0.4, 0.7, 0.3, 0.12) if ok else Color(0.8, 0.2, 0.15, 0.15), Color("#9be36a") if ok else Color("#e0332a"), 2, 9), tr)
		var gr := Rect2(mouse - (Vector2(drag.grab) + Vector2(0.5, 0.5)) * (CELL + GAP), Vector2(drag.w * CELL + (drag.w - 1) * GAP, drag.h * CELL + (drag.h - 1) * GAP)).grow(-5)
		layer.draw_style_box(_sb(Color(0.12, 0.11, 0.1, 0.8), Color(0.85, 0.8, 0.7, 0.8), 2, 7), gr)
		Ico.draw(layer, drag.id, _icon_box(gr), Color("#f0ead8"))
	_draw_right(o)
	_draw_keys(o)

func _icon_box(r: Rect2) -> Rect2:
	var s := minf(r.size.x, r.size.y - 26) * 0.78
	return Rect2(r.position + Vector2((r.size.x - s) / 2.0, (r.size.y - 26 - s) / 2.0 + 4), Vector2(s, s))

## Cartouches dans cette boîte (la dernière boîte est l'entamée).
func _box_count(c: String, key: String) -> int:
	var b: int = G.weapons.box(c)
	var have: int = G.weapons.loose(c)
	var n_boxes := ceili(float(have) / float(b))
	var k := int(key.get_slice("#", 1))
	if k < n_boxes - 1: return b
	return have - b * (n_boxes - 1)

func _fits_drag(at: Vector2i) -> bool:
	var used := PackedByteArray(); used.resize(G.sac.W * G.sac.H)
	for e in G.sac.layout():
		if e[5] == drag.key: continue
		G.sac._put(used, G.sac.info(e[0]), Vector2i(e[1], e[2]))
	return G.sac._put(used, G.sac.info(drag.id), at)

func _draw_right(o: Vector2) -> void:
	var P = G.player
	var cx: float = o.x + 1383 + 257
	if sel == null:
		Ico.draw(layer, "sac", Rect2(cx - 150, o.y + 230, 300, 330), Color(0.42, 0.41, 0.39, 0.9))
		_txt("SÉLECTIONNEZ UN OBJET", Vector2(o.x + 1383, o.y + 612), "bebas", 32, Color("#9c968a"), HORIZONTAL_ALIGNMENT_CENTER, 514)
		_txt("POUR AFFICHER SES DÉTAILS", Vector2(o.x + 1383, o.y + 648), "bebas", 32, Color("#9c968a"), HORIZONTAL_ALIGNMENT_CENTER, 514)
	elif sel.k == "item":
		var info: Array = G.sac.info(sel.id)
		var box := _r(1423, 205, 434, 220)
		layer.draw_style_box(_sb(Color(0.035, 0.033, 0.03, 0.72), Color(0.33, 0.32, 0.3, 0.85), 2, 9), box)
		Ico.draw(layer, sel.id, Rect2(box.get_center() - Vector2(95, 95), Vector2(190, 190)), Color("#e4ddcf"))
		_txt(String(info[2]).to_upper(), o + Vector2(1423, 482), "bebas", 46, Color("#f3ece0"), HORIZONTAL_ALIGNMENT_LEFT, 434)
		var n: int = G.sac.contents().count(sel.id)
		var line := ""
		if String(sel.id).begins_with("mun_"):
			var c := String(sel.id).substr(4)
			line = "MUNITIONS · %d CARTOUCHES · %s KG" % [G.weapons.loose(c), String.num(float(G.sac.KG_CAL.get(c, 0.015)) * G.weapons.loose(c), 2).replace(".", ",")]
		else:
			line = "%s · %d DANS LE SAC · %s KG L'UNE" % [_cat(sel.id), n, String.num(float(G.sac.KG.get(sel.id, 0.2)), 2).replace(".", ",")]
		_txt(line, o + Vector2(1423, 514), "inter_k", 14, Color("#c9a56a"), HORIZONTAL_ALIGNMENT_LEFT, 434)
		_wrap(G.sac.describe(sel.id), o + Vector2(1423, 552), "inter_s", 18, Color("#ddd5c4"), 434)
	else:
		var g: Dictionary = P.guns[sel.i]
		var w: Dictionary = G.WEAPONS[g.id]
		var Wp = G.weapons
		var box := _r(1423, 205, 434, 220)
		layer.draw_style_box(_sb(Color(0.035, 0.033, 0.03, 0.72), Color(0.33, 0.32, 0.3, 0.85), 2, 9), box)
		Ico.draw(layer, "pistolet" if int(w.get("pistol", 0)) == 1 else "fusil", Rect2(box.position + Vector2(40, 30), box.size - Vector2(80, 60)), Color("#e4ddcf"))
		_txt(String(w.name).to_upper(), o + Vector2(1423, 482), "bebas", 46, Color("#f3ece0"), HORIZONTAL_ALIGNMENT_LEFT, 434)
		var cat := "ARME DE POING" if int(w.get("pistol", 0)) == 1 else "ARME LONGUE"
		if int(sel.i) == P.cur: cat += " · EN MAIN"
		_txt(cat + " · %s KG" % String.num(float(G.sac.KG_GUN.get(g.id, 3.0)), 1).replace(".", ","), o + Vector2(1423, 514), "inter_k", 14, Color("#c9a56a"))
		var t := ""
		match Wp.feed(g.id):
			"mag":
				t = "Calibre %s. Dans l'arme : %d. Chargeurs de rechange : %s. En vrac dans le sac : %d." % [Wp.cal_name(Wp.cal(g.id)), g.mag,
					", ".join(g.mags.map(func(m): return str(int(m)))) if not g.mags.is_empty() else "aucun", Wp.loose(Wp.cal(g.id))]
			"tube": t = "%s. Dans l'arme : %d. Dans le sac : %d (chargées une à une)." % [Wp.cal_name(Wp.cal(g.id)).capitalize(), g.mag, Wp.loose(Wp.cal(g.id))]
			"energy": t = "%d charges sur %d. Se recharge sur la batterie de l'établi." % [g.mag, Wp.cap(g)]
			_: t = "Arme de corps à corps."
		var hy: float = _wrap(t, o + Vector2(1423, 552), "inter_s", 18, Color("#ddd5c4"), 434)
		if Wp.feed(g.id) != "melee":
			var k: float = 1.0 - float(g.get("wear", 0.0))
			var y: float = o.y + 560 + hy
			_txt("ÉTAT%s" % (" · ENRAYÉE" if g.get("jam", false) else ""), Vector2(o.x + 1423, y + 14), "inter_k", 14, Color("#ff7a50") if g.get("jam", false) else Color("#c9a56a"))
			var br := Rect2(o.x + 1530, y, 327, 18)
			layer.draw_rect(br, Color(0, 0, 0, 0.6))
			layer.draw_rect(Rect2(br.position + Vector2(2, 2), Vector2((br.size.x - 4) * k, 14)), Color("#7fae5a") if k > 0.6 else (Color("#d6a12c") if k > 0.3 else Color("#c42a24")))
	# l'équipement : 3 armes, la ceinture
	layer.draw_line(o + Vector2(1395, 700), o + Vector2(1885, 700), Color(0.6, 0.57, 0.52, 0.35), 2.0)
	_txt("ÉQUIPEMENT", o + Vector2(1405, 732), "bebas", 26, SAND)
	for s in 3:
		var r := _slot_rect(s)
		var i := _slot_gun(s)
		var on: bool = sel != null and sel.k == "gun" and i >= 0 and int(sel.i) == i
		var cur: bool = cursor == Vector2i(s, 4)
		layer.draw_style_box(_sb(Color(0.035, 0.033, 0.03, 0.72), Color("#e8c46a") if on else (Color(0.9, 0.85, 0.7, 0.6) if cur or r.has_point(mouse) else Color(0.33, 0.32, 0.3, 0.85)), 3 if on else 2, 9), r)
		if i < 0:
			_txt("ARME DE POING" if s == 2 else "ARME LONGUE", r.position + Vector2(0, 60), "inter_b", 12, DIM, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
			continue
		var g: Dictionary = P.guns[i]
		Ico.draw(layer, "pistolet" if s == 2 else "fusil", Rect2(r.position + Vector2(18, 10), Vector2(r.size.x - 36, 56)), Color("#ddd6c8"))
		_txt(String(G.WEAPONS[g.id].name).to_upper(), r.position + Vector2(0, 84), "inter_b", 12, Color("#efe8da"), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		var k: float = 1.0 - float(g.get("wear", 0.0))
		layer.draw_rect(Rect2(r.position + Vector2(14, 92), Vector2((r.size.x - 28) * k, 4)), Color("#7fae5a") if k > 0.6 else (Color("#d6a12c") if k > 0.3 else Color("#c42a24")))
		if i == P.cur: _txt("EN MAIN", r.position + Vector2(0, 18), "inter_k", 10, Color("#ffd84a"), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 8)
	var bl: PackedStringArray = []
	for id in G.acces.items: bl.append(String(G.acces.ITEMS[id][0]).to_lower())
	_txt("CEINTURE : " + (", ".join(bl) if not bl.is_empty() else "rien"), o + Vector2(1405, 880), "inter_s", 14, Color("#bdb5a5"), HORIZONTAL_ALIGNMENT_LEFT, 480)
	if msg_t > 0.0:
		_txt(msg, o + Vector2(402, 940 - 6), "inter_k", 16, Color(1.0, 0.85, 0.42, minf(1.0, msg_t)), HORIZONTAL_ALIGNMENT_CENTER, 950)

func _cat(id: String) -> String:
	match id:
		"trousse", "antibio", "bandage", "attelle", "dose": return "SOINS"
		"bouteille", "brique": return "À LANCER"
		"entretien": return "ENTRETIEN DES ARMES"
	return "TROC"

func _draw_keys(o: Vector2) -> void:
	var pad: bool = G.inp.dev == "pad"
	var ks := [["A" if pad else G.key_name("utiliser"), "UTILISER", can_use()], ["X" if pad else G.key_name("recharger"), "JETER", can_drop()],
		["Y" if pad else "F", "ÉQUIPER", can_equip()]]
	var x: float = o.x + 528
	for k in ks:
		var col: Color = Color("#e8e2d6") if k[2] else Color(0.5, 0.48, 0.45, 0.8)
		var cap := Rect2(x, o.y + 962, 42, 44)
		layer.draw_style_box(_sb(Color(0.1, 0.1, 0.09, 0.9), col, 2, 6), cap)
		_txt(String(k[0]).to_upper().left(3), cap.position + Vector2(0, 33), "bebas", 30, col, HORIZONTAL_ALIGNMENT_CENTER, cap.size.x)
		_txt(k[1], Vector2(x + 58, o.y + 998), "bebas", 32, col)
		x += 235
	Ico.draw(layer, "souris", Rect2(x + 4, o.y + 958, 34, 52), Color("#e8e2d6"))
	_txt("DÉPLACER", Vector2(x + 58, o.y + 998), "bebas", 32, Color("#e8e2d6"))

func _draw_map(o: Vector2) -> void:
	var c: Vector2 = o + Vector2(1150, 545)
	var a := PackedVector2Array([c + Vector2(0, -14), c + Vector2(10, 10), c + Vector2(0, 4), c + Vector2(-10, 10)])
	layer.draw_colored_polygon(a, Color.WHITE)
	var P = G.player
	var R: float = 95.0 if G.zone == "ville" else 60.0
	for cb in [[hud.cible_quete() if hud else null, Color("#6fc3ff")], [G.radio.target() if G.radio else null, Color("#ffd84a")]]:
		var tg = cb[0]
		if tg == null: continue
		var fwd := Vector2(-sin(P.yaw), -cos(P.yaw))
		var right := Vector2(cos(P.yaw), -sin(P.yaw))
		var d: Vector2 = tg - Vector2(P.x, P.z)
		var q := Vector2(d.dot(right), -d.dot(fwd)) / R * 340.0
		if q.length() > 320.0: q = q.normalized() * 320.0
		var p := c + q
		layer.draw_circle(p, 12.0, Color(0, 0, 0, 0.7))
		layer.draw_circle(p, 8.0, cb[1])
	_txt("CARTE", o + Vector2(440, 230), "bebas", 54, Color("#f3ece0"))
	_wrap("Ce que tu as vu autour de toi, l'avant en haut. Le point jaune : l'objectif de la radio.\nLe plan complet de chaque zone est affiché aux bornes d'interphone.", o + Vector2(440, 280), "inter_s", 18, Color("#cfc7b6"), 340)
	if G.radio:
		_txt("OBJECTIF", o + Vector2(1530, 230), "bebas", 34, Color("#f0a020"))
		var st = G.radio.steps[G.radio._current()]
		_wrap(String(st.obj.call()), o + Vector2(1530, 270), "inter_s", 18, Color("#efe6d4"), 340)


## Icônes dessinées en code (gris clair, comme le sac de l'image de référence).
class Ico:
	static func _poly(ci: CanvasItem, pts: Array, r: Rect2, col: Color) -> void:
		var p := PackedVector2Array()
		for v in pts: p.append(r.position + Vector2(v.x, v.y) * r.size)
		ci.draw_colored_polygon(p, col)

	static func _line(ci: CanvasItem, pts: Array, r: Rect2, col: Color, w: float) -> void:
		var p := PackedVector2Array()
		for v in pts: p.append(r.position + Vector2(v.x, v.y) * r.size)
		ci.draw_polyline(p, col, w, true)

	static func _rr(ci: CanvasItem, x: float, y: float, w: float, h: float, r: Rect2, col: Color, rad := 0.08, filled := true, bw := 2.0) -> void:
		var s := StyleBoxFlat.new()
		if filled: s.bg_color = col
		else:
			s.bg_color = Color(0, 0, 0, 0); s.border_color = col; s.set_border_width_all(int(bw))
		s.set_corner_radius_all(int(rad * r.size.x))
		s.anti_aliasing = true
		ci.draw_style_box(s, Rect2(r.position + Vector2(x, y) * r.size, Vector2(w, h) * r.size))

	static func _c(ci: CanvasItem, x: float, y: float, rad: float, r: Rect2, col: Color) -> void:
		ci.draw_circle(r.position + Vector2(x, y) * r.size, rad * r.size.x, col)

	static func draw(ci: CanvasItem, id: String, r: Rect2, col: Color) -> void:
		var dk := Color(col.r * 0.45, col.g * 0.45, col.b * 0.45, col.a)
		var sh := Color(col.r * 0.72, col.g * 0.72, col.b * 0.72, col.a)
		var lw: float = maxf(1.5, r.size.x * 0.035)
		if id.begins_with("mun_"): id = "munitions"
		match id:
			"sac":
				_rr(ci, 0.3, 0.02, 0.4, 0.16, r, col, 0.08, false, lw * 1.4)        # poignée
				_rr(ci, 0.14, 0.12, 0.72, 0.84, r, col, 0.2)                     # corps
				_rr(ci, 0.25, 0.5, 0.5, 0.36, r, sh, 0.08)                       # poche
				_rr(ci, 0.25, 0.5, 0.5, 0.36, r, dk, 0.08, false, lw)
				ci.draw_line(r.position + Vector2(0.25, 0.62) * r.size, r.position + Vector2(0.75, 0.62) * r.size, dk, lw)
				ci.draw_line(r.position + Vector2(0.2, 0.32) * r.size, r.position + Vector2(0.8, 0.32) * r.size, dk, lw)
				_rr(ci, 0.03, 0.3, 0.13, 0.5, r, sh, 0.05)                       # sangles
				_rr(ci, 0.84, 0.3, 0.13, 0.5, r, sh, 0.05)
				_c(ci, 0.5, 0.56, 0.025, r, dk)
			"repere":
				_c(ci, 0.5, 0.36, 0.3, r, col)
				_poly(ci, [Vector2(0.24, 0.48), Vector2(0.76, 0.48), Vector2(0.5, 0.96)], r, col)
				_c(ci, 0.5, 0.36, 0.12, r, Color(0.1, 0.1, 0.1, col.a))
			"alerte":
				_c(ci, 0.5, 0.5, 0.46, r, col)
				_rr(ci, 0.44, 0.2, 0.12, 0.4, r, Color(0.1, 0.1, 0.1, col.a), 0.04)
				_c(ci, 0.5, 0.74, 0.07, r, Color(0.1, 0.1, 0.1, col.a))
			"rouage":
				for k in 8:
					var a := k * TAU / 8.0
					var d := Vector2(cos(a), sin(a))
					var t := Vector2(-d.y, d.x)
					var c0 := Vector2(0.5, 0.5)
					_poly(ci, [c0 + d * 0.3 - t * 0.09, c0 + d * 0.48 - t * 0.07, c0 + d * 0.48 + t * 0.07, c0 + d * 0.3 + t * 0.09], r, col)
				_c(ci, 0.5, 0.5, 0.34, r, col)
				_c(ci, 0.5, 0.5, 0.14, r, Color(0.1, 0.1, 0.1, col.a))
			"coeur":
				_c(ci, 0.32, 0.36, 0.22, r, col)
				_c(ci, 0.68, 0.36, 0.22, r, col)
				_poly(ci, [Vector2(0.11, 0.44), Vector2(0.89, 0.44), Vector2(0.5, 0.9)], r, col)
			"pile":
				_rr(ci, 0.12, 0.28, 0.7, 0.44, r, col, 0.06, false, lw * 1.3)
				_rr(ci, 0.84, 0.4, 0.08, 0.2, r, col, 0.02)
				_rr(ci, 0.2, 0.36, 0.38, 0.28, r, col, 0.02)
			"souffle":
				for k in 3:
					var y := 0.28 + k * 0.22
					_line(ci, [Vector2(0.08, y), Vector2(0.55, y), Vector2(0.72, y - 0.1), Vector2(0.62, y - 0.18)], r, col, lw * 1.4)
			"poids":
				_c(ci, 0.5, 0.2, 0.1, r, col)
				_c(ci, 0.5, 0.2, 0.05, r, Color(0.1, 0.1, 0.1, col.a))
				_poly(ci, [Vector2(0.28, 0.32), Vector2(0.72, 0.32), Vector2(0.9, 0.92), Vector2(0.1, 0.92)], r, col)
			"souris":
				_rr(ci, 0.1, 0.05, 0.8, 0.9, r, col, 0.4, false, lw * 1.2)
				ci.draw_line(r.position + Vector2(0.5, 0.05) * r.size, r.position + Vector2(0.5, 0.42) * r.size, col, lw)
				_rr(ci, 0.12, 0.07, 0.36, 0.33, r, col, 0.25)
			"trousse":
				_rr(ci, 0.32, 0.12, 0.36, 0.16, r, col, 0.06, false, lw * 1.4)
				_rr(ci, 0.06, 0.24, 0.88, 0.62, r, col, 0.1)
				_rr(ci, 0.43, 0.36, 0.14, 0.38, r, Color("#a8322a"), 0.02)
				_rr(ci, 0.31, 0.48, 0.38, 0.14, r, Color("#a8322a"), 0.02)
			"bouteille":
				_rr(ci, 0.43, 0.04, 0.14, 0.08, r, sh, 0.02)
				_rr(ci, 0.44, 0.1, 0.12, 0.22, r, col, 0.03)
				_poly(ci, [Vector2(0.44, 0.3), Vector2(0.56, 0.3), Vector2(0.68, 0.42), Vector2(0.32, 0.42)], r, col)
				_rr(ci, 0.32, 0.4, 0.36, 0.56, r, col, 0.06)
				_rr(ci, 0.36, 0.48, 0.06, 0.4, r, Color(1, 1, 1, 0.25 * col.a), 0.02)
			"alcool":
				_rr(ci, 0.44, 0.04, 0.12, 0.1, r, dk, 0.02)
				_rr(ci, 0.45, 0.12, 0.1, 0.2, r, col, 0.02)
				_poly(ci, [Vector2(0.45, 0.3), Vector2(0.55, 0.3), Vector2(0.7, 0.44), Vector2(0.3, 0.44)], r, col)
				_rr(ci, 0.3, 0.42, 0.4, 0.54, r, col, 0.05)
				_rr(ci, 0.33, 0.55, 0.34, 0.22, r, sh, 0.02)
			"brique":
				_poly(ci, [Vector2(0.08, 0.42), Vector2(0.3, 0.28), Vector2(0.92, 0.28), Vector2(0.7, 0.42)], r, col)
				_poly(ci, [Vector2(0.7, 0.42), Vector2(0.92, 0.28), Vector2(0.92, 0.58), Vector2(0.7, 0.74)], r, dk)
				_poly(ci, [Vector2(0.08, 0.42), Vector2(0.7, 0.42), Vector2(0.7, 0.74), Vector2(0.08, 0.74)], r, sh)
				for k in 3: _c(ci, 0.3 + k * 0.18, 0.35, 0.04, r, dk)
			"conserve":
				_rr(ci, 0.2, 0.22, 0.6, 0.62, r, col, 0.04)
				_rr(ci, 0.2, 0.14, 0.6, 0.16, r, sh, 0.3)
				_rr(ci, 0.2, 0.42, 0.6, 0.22, r, sh, 0.01)
				for k in 4: ci.draw_line(r.position + Vector2(0.2, 0.3 + k * 0.15) * r.size, r.position + Vector2(0.8, 0.3 + k * 0.15) * r.size, dk, lw * 0.6)
			"cigarettes":
				for k in 3: _rr(ci, 0.3 + k * 0.13, 0.06 + (k % 2) * 0.06, 0.1, 0.3, r, Color(0.95, 0.93, 0.88, col.a), 0.02)
				_rr(ci, 0.22, 0.24, 0.56, 0.7, r, col, 0.04)
				_rr(ci, 0.22, 0.24, 0.56, 0.16, r, sh, 0.02)
				_rr(ci, 0.32, 0.55, 0.36, 0.16, r, dk, 0.02)
			"cafe":
				_poly(ci, [Vector2(0.28, 0.12), Vector2(0.72, 0.12), Vector2(0.8, 0.92), Vector2(0.2, 0.92)], r, col)
				_rr(ci, 0.26, 0.08, 0.48, 0.1, r, sh, 0.02)
				ci.draw_set_transform(r.position + Vector2(0.5, 0.55) * r.size, 0.5, Vector2(1.0, 1.4))
				ci.draw_circle(Vector2.ZERO, r.size.x * 0.1, dk)
				ci.draw_line(Vector2(0, -r.size.x * 0.1), Vector2(0, r.size.x * 0.1), col, lw * 0.7)
				ci.draw_set_transform(Vector2.ZERO)
			"antibio":
				_rr(ci, 0.12, 0.3, 0.76, 0.5, r, col, 0.06)
				_rr(ci, 0.12, 0.3, 0.76, 0.14, r, sh, 0.02)
				ci.draw_set_transform(r.position + Vector2(0.5, 0.62) * r.size, -0.5)
				var cw := r.size.x * 0.34; var chh := r.size.x * 0.12
				var s := StyleBoxFlat.new(); s.bg_color = Color("#c9c2b4"); s.set_corner_radius_all(int(chh / 2.0)); s.anti_aliasing = true
				ci.draw_style_box(s, Rect2(-cw / 2.0, -chh / 2.0, cw, chh))
				var s2 := StyleBoxFlat.new(); s2.bg_color = Color("#8a3a30"); s2.set_corner_radius_all(int(chh / 2.0)); s2.anti_aliasing = true
				ci.draw_style_box(s2, Rect2(0, -chh / 2.0, cw / 2.0, chh))
				ci.draw_set_transform(Vector2.ZERO)
			"entretien":
				_rr(ci, 0.1, 0.36, 0.8, 0.5, r, col, 0.06)
				_rr(ci, 0.36, 0.24, 0.28, 0.16, r, col, 0.04, false, lw * 1.3)
				_line(ci, [Vector2(0.25, 0.76), Vector2(0.55, 0.46)], r, dk, lw * 1.6)
				_c(ci, 0.6, 0.42, 0.07, r, dk)
				_c(ci, 0.6, 0.42, 0.03, r, col)
				_rr(ci, 0.62, 0.56, 0.18, 0.2, r, sh, 0.03)
			"bandage":
				_c(ci, 0.42, 0.5, 0.3, r, col)
				_c(ci, 0.42, 0.5, 0.12, r, sh)
				_poly(ci, [Vector2(0.42, 0.8), Vector2(0.92, 0.8), Vector2(0.9, 0.66), Vector2(0.5, 0.66)], r, col)
				_rr(ci, 0.6, 0.66, 0.06, 0.14, r, sh, 0.01)
			"attelle":
				_rr(ci, 0.3, 0.04, 0.14, 0.92, r, col, 0.03)
				_rr(ci, 0.56, 0.04, 0.14, 0.92, r, col, 0.03)
				for k in 3: _rr(ci, 0.22, 0.18 + k * 0.3, 0.56, 0.07, r, Color("#3c4a52"), 0.01)
			"dose":
				ci.draw_set_transform(r.position + r.size * 0.5, -0.7)
				var L := r.size.x; var ss := StyleBoxFlat.new(); ss.bg_color = col; ss.set_corner_radius_all(int(L * 0.04)); ss.anti_aliasing = true
				ci.draw_style_box(ss, Rect2(-L * 0.28, -L * 0.09, L * 0.5, L * 0.18))
				var s3 := StyleBoxFlat.new(); s3.bg_color = Color("#6ea65a"); s3.anti_aliasing = true
				ci.draw_style_box(s3, Rect2(-L * 0.24, -L * 0.06, L * 0.3, L * 0.12))
				ci.draw_rect(Rect2(L * 0.22, -L * 0.02, L * 0.24, L * 0.04), col)
				ci.draw_rect(Rect2(-L * 0.4, -L * 0.03, L * 0.12, L * 0.06), sh)
				ci.draw_rect(Rect2(-L * 0.44, -L * 0.1, L * 0.04, L * 0.2), sh)
				ci.draw_set_transform(Vector2.ZERO)
			"munitions":
				_rr(ci, 0.08, 0.48, 0.84, 0.44, r, sh, 0.04)
				for k in 4:
					var x := 0.17 + k * 0.18
					_rr(ci, x, 0.22, 0.12, 0.34, r, Color("#c8a24e"), 0.01)
					_poly(ci, [Vector2(x, 0.22), Vector2(x + 0.12, 0.22), Vector2(x + 0.06, 0.08)], r, Color("#9a6e3a"))
				_rr(ci, 0.08, 0.52, 0.84, 0.4, r, col, 0.04)
				_rr(ci, 0.2, 0.62, 0.6, 0.14, r, dk, 0.02)
			"fusil":
				_poly(ci, [Vector2(0.0, 0.42), Vector2(0.18, 0.36), Vector2(0.26, 0.36), Vector2(0.26, 0.62), Vector2(0.05, 0.7)], r, col)   # crosse
				_rr(ci, 0.24, 0.34, 0.46, 0.16, r, col, 0.01)          # boîtier
				_rr(ci, 0.68, 0.38, 0.32, 0.06, r, col, 0.01)          # canon
				_poly(ci, [Vector2(0.44, 0.5), Vector2(0.54, 0.5), Vector2(0.5, 0.8), Vector2(0.42, 0.78)], r, col)    # chargeur
				_poly(ci, [Vector2(0.32, 0.5), Vector2(0.38, 0.5), Vector2(0.34, 0.68), Vector2(0.28, 0.66)], r, col)  # poignée
				_rr(ci, 0.34, 0.26, 0.22, 0.06, r, sh, 0.01)           # rail
			"pistolet":
				_rr(ci, 0.18, 0.24, 0.64, 0.18, r, col, 0.02)
				_poly(ci, [Vector2(0.22, 0.42), Vector2(0.44, 0.42), Vector2(0.38, 0.86), Vector2(0.14, 0.82)], r, col)
				_line(ci, [Vector2(0.44, 0.42), Vector2(0.5, 0.56), Vector2(0.4, 0.56)], r, col, lw)
				_rr(ci, 0.2, 0.28, 0.6, 0.04, r, dk, 0.01)
			_:
				_rr(ci, 0.2, 0.2, 0.6, 0.6, r, col, 0.1)
