extends Node3D
## E1 (demande du 18 décembre 2026) : une borne d'interphone dans chaque lieu d'étape. On l'utilise : le message de
## l'étape en cours passe (la voix de Roussel, rejouable à l'infini) et, à côté, le plan de la zone de l'étape
## (la borne, le joueur, l'objectif). Plus de voix automatique ni de rappels : on n'entend le message et on ne voit le plan
## qu'aux bornes. Toutes les bornes donnent l'étape en cours ; leur voyant clignote tant que son message n'a pas été écouté.
##
## Placement automatique : pour chaque lieu (là où se trouve le joueur quand une étape commence), une case libre
## contre un mur, à 1,5–6 m, hors des portes et des couloirs étroits ; la case est bloquée (on ne traverse pas la borne).

const Qt = preload("res://scripts/quetes.gd")
const NEAR := 1.8
const SHOW_R := 3.2                     # le plan reste affiché tant qu'on reste à côté de la borne

var bornes: Array = []                  # {p: Vector3, yaw, node, led: MeshInstance3D, zone}
var heard := -1                         # étape dont le message a été écouté
var shown = null                        # borne dont le plan est affiché
var layer: CanvasLayer
var panel: ZonePlan
var led_on: StandardMaterial3D
var led_new: StandardMaterial3D
var uses := 0                           # nombre d'écoutes (journal, --check)


func _anchors() -> Array:
	var a: Array = [Vector2(G.D.START.x, G.D.START.z)]
	for id in ["d1", "d2", "s1", "l1"]:          # p3 : couloirs d'une case, la borne du labo 1 sert
		for d in G.D.DOORS:
			if d.id == id: a.append(Vector2(d.mesh.center.x, d.mesh.center.y) if d.mesh.center is Vector2 else Vector2(d.mesh.center.x, d.mesh.center.z))
	a.append(Vector2(G.D.PLAN_WALL.x, G.D.PLAN_WALL.z + 1.0))
	var v: Array = G.act2.VALVES[1]
	a.append(Vector2(v[0], v[1]))
	a += [Vector2(28.0, 23.5), Vector2(68.0, 71.0), Vector2(Qt.STAB.x, Qt.STAB.z + 0.9), Qt.DOCK,
		Vector2(Qt.MACHINE.x - 0.8, Qt.MACHINE.z), Vector2(Qt.PLAN.x + 0.3, Qt.PLAN.z - 1.0), Qt.MANHOLE,
		Vector2(-16.5, 4.9), Vector2(-65.0, -44.0), Vector2(-46.5, -59.5), Vector2(35.0, 126.5),
		G.campagne.HATCH, G.extraction.LZ]
	var out: Array = []
	for p in a:
		var dup := false
		for q in out:
			if q.distance_to(p) < 12.0: dup = true
		if not dup: out.append(p)
	return out

## La case de la borne près d'un lieu : libre, contre un mur, assez de place devant, loin des portes.
func _spot(at: Vector2, tier := 0) -> Variant:
	var zone := ""
	var bd := 1e9
	for dj in range(-3, 4):
		for di in range(-3, 4):
			var c := Grid.cell_at(at.x + di, at.y + dj)
			if c < 0 or not Grid.walkable(c) or Grid.zone_of[c] == "": continue
			var dd := Vector2(di, dj).length()
			if dd < bd: bd = dd; zone = Grid.zone_of[c]
	if zone == "": return null
	var wall := 1.2 if zone == "ville" else Grid.WALL
	var best = null
	var bs := 1e9
	for dj in range(-6, 7):
		for di in range(-6, 7):
			var x := floorf(at.x) + di + 0.5
			var z := floorf(at.y) + dj + 0.5
			var r := Vector2(x, z).distance_to(at)
			if r < 1.2 or r > (6.0 if tier == 0 else 9.0): continue
			var c := Grid.cell_at(x, z)
			if c < 0 or Grid.solid[c] > 0.0 or Grid.zone_of[c] != zone: continue
			# loin des portes
			var near_door := false
			for e in [[-2, 0], [2, 0], [0, -2], [0, 2], [-1, 0], [1, 0], [0, -1], [0, 1], [-1, -1], [1, 1], [-1, 1], [1, -1]]:
				var n := Grid.cell_at(x + e[0], z + e[1])
				if n >= 0 and Grid.door_of[n] != null: near_door = true
			if near_door: continue
			if tier == 2:
				# borne debout au milieu d'un espace libre (8 voisins libres), tournée vers le lieu
				var free := true
				for e in Grid.N8:
					var f := Grid.cell_at(x + e[0], z + e[1])
					if f < 0 or Grid.solid[f] > 0.0: free = false
				if free and absf(r - 3.0) < bs and _clear(Vector2(x, z)):
					bs = absf(r - 3.0)
					best = {"c": c, "p": Vector2(x, z), "yaw": atan2(at.x - x, at.y - z), "zone": zone}
				continue
			for e in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
				var w := Grid.cell_at(x + e[0], z + e[1])
				if w < 0 or Grid.solid[w] < wall: continue
				# devant (à l'opposé du mur) : 2 cases libres, et les côtés libres (pas un couloir d'une case)
				var ok := true
				for k in [[-e[0], -e[1]], [-2 * e[0], -2 * e[1]], [e[1], e[0]], [-e[1], -e[0]]]:
					var f := Grid.cell_at(x + k[0], z + k[1])
					if f < 0 or Grid.solid[f] > 0.0 or Grid.zone_of[f] != zone: ok = false
				if not ok: continue
				if tier == 0 and not Grid.walk_clear(x - e[0] * 0.5, z - e[1] * 0.5, at.x, at.y, 0.2) and r > 2.5: continue
				var s := absf(r - 2.5)
				if s < bs and _clear(Vector2(x + e[0] * 0.3, z + e[1] * 0.3)):
					bs = s
					best = {"c": c, "p": Vector2(x + e[0] * 0.3, z + e[1] * 0.3), "yaw": atan2(-e[0], -e[1]), "zone": zone}
	return best

## Rien de visible là où se dresse la borne (montant de portail, meuble, épave… que la grille ne connaît pas) :
## les objets dont la boîte touche le volume de la borne (sauf les très grands, murs et sols fusionnés).
func _clear(p: Vector2) -> bool:
	var y := Rues.floor_y(p.x, p.y)
	var box := AABB(Vector3(p.x - 0.14, y + 0.2, p.y - 0.14), Vector3(0.28, 1.4, 0.28))
	for id in RenderingServer.instances_cull_aabb(box, get_world_3d().scenario):
		var o = instance_from_id(id)
		if not (o is GeometryInstance3D) or not o.is_visible_in_tree(): continue
		var g: AABB = o.global_transform * o.get_aabb()
		if g.size.x > 12.0 or g.size.z > 12.0 or g.size.y > 12.0: continue
		if g.end.y < y + 0.2: continue
		if g.intersects(box): return false
	return true

func build() -> void:
	led_on = Mat.detail(Color(0.1, 0.5, 0.2), 0.0, 0.4)
	led_on.emission_enabled = true; led_on.emission = Color(0.2, 1.0, 0.35); led_on.emission_energy_multiplier = 2.0
	led_new = Mat.detail(Color(0.6, 0.35, 0.05), 0.0, 0.4)
	led_new.emission_enabled = true; led_new.emission = Color(1.0, 0.6, 0.1); led_new.emission_energy_multiplier = 3.0
	for at in _anchors():
		var s = _spot(at)
		if s == null: s = _spot(at, 1)
		if s == null: s = _spot(at, 2)
		if s == null:
			push_warning("interphone : pas de place près de %s" % at)
			continue
		Grid.solid[s.c] = maxf(Grid.solid[s.c], 1.2)
		var n := _model()
		var y := Rues.floor_y(s.p.x, s.p.y)
		n.position = Vector3(s.p.x, y, s.p.y)
		n.rotation.y = s.yaw
		add_child(n)
		bornes.append({"p": n.position, "yaw": s.yaw, "node": n, "led": n.get_node("Voyant"), "zone": s.zone, "at": at})
	Grid._mask_ok = false
	layer = CanvasLayer.new()
	layer.layer = 4
	add_child(layer)
	panel = ZonePlan.new()
	panel.visible = false
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(panel)

## La borne : poteau d'acier peint, tête en inox brossé, grille du haut-parleur, bouton d'appel, voyant, plaque.
func _model() -> Node3D:
	var root := Node3D.new()
	root.name = "Interphone"
	var paint := Mat.detail(Color(0.16, 0.19, 0.18), 0.55, 0.6)
	var inox := Mat.detail(Color(0.4, 0.41, 0.4), 0.9, 0.42)
	var dark := Mat.detail(Color(0.03, 0.03, 0.035), 0.3, 0.7)
	var red := Mat.detail(Color(0.5, 0.06, 0.04), 0.1, 0.45)
	var box := func(sz: Vector3, p: Vector3, m: Material, nm := "") -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = sz
		mi.mesh = bm; mi.material_override = m; mi.position = p
		if nm != "": mi.name = nm
		root.add_child(mi)
		return mi
	box.call(Vector3(0.3, 0.02, 0.24), Vector3(0, 0.01, 0), dark)                 # platine au sol
	box.call(Vector3(0.14, 1.12, 0.1), Vector3(0, 0.58, 0), paint)                # poteau
	box.call(Vector3(0.28, 0.42, 0.16), Vector3(0, 1.34, 0), paint)               # tête
	box.call(Vector3(0.24, 0.36, 0.012), Vector3(0, 1.34, 0.086), inox)           # façade inox
	var vrai := Modeles.pose(root, "rue/interphone", Vector3(0, 1.19, 0.095), 0.0, 1.0) if Cat.has("rue/interphone") else null
	if vrai:                                                       # la vraie platine (Sketchfab, scannée), debout sur la tête
		vrai.scale = Vector3(0.47, 1.0, 0.5)
	# la grille du haut-parleur : 5 fentes
	for k in (0 if vrai else 5):
		box.call(Vector3(0.13, 0.008, 0.006), Vector3(0, 1.45 + k * 0.016, 0.094), dark)
	var btn := MeshInstance3D.new()
	var cy := CylinderMesh.new(); cy.top_radius = 0.028; cy.bottom_radius = 0.03; cy.height = 0.014
	btn.mesh = cy; btn.material_override = red
	btn.rotation.x = PI / 2; btn.position = Vector3(0, 1.3, 0.097)
	root.add_child(btn)
	btn.visible = vrai == null
	var led: MeshInstance3D = box.call(Vector3(0.018, 0.018, 0.008), Vector3(0.075, 1.3, 0.095), led_new, "Voyant")
	led.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lab := Label3D.new()
	lab.text = "INTERPHONE"
	lab.font_size = 22; lab.pixel_size = 0.0011; lab.outline_size = 0
	lab.modulate = Color(0.12, 0.12, 0.12)
	lab.position = Vector3(0, 1.16 if vrai else 1.2, 0.0935)
	root.add_child(lab)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.75, 0.4); glow.light_energy = 0.25; glow.omni_range = 1.4
	glow.shadow_enabled = false; glow.position = Vector3(0, 1.32, 0.25)
	glow.distance_fade_enabled = true; glow.distance_fade_begin = 22.0; glow.distance_fade_length = 6.0
	root.add_child(glow)
	return root

func reset() -> void:
	heard = -1
	shown = null
	if panel: panel.visible = false

func _near() -> Variant:
	var P = G.player
	var look := Vector2(-sin(P.yaw), -cos(P.yaw))
	var best = null
	var bs := 1e9
	for b in bornes:
		var to := Vector2(b.p.x - P.x, b.p.z - P.z)
		var d := to.length()
		if d > NEAR: continue
		if d > 0.3 and look.dot(to / d) < 0.2: continue
		if d < bs: bs = d; best = b
	return best

func interact() -> Variant:
	var b = _near()
	if b == null: return null
	var k := "X" if G.inp.dev == "pad" else G.key_name("utiliser")
	return {"text": func(): return "[b]%s[/b]  Interphone · écouter le message et voir le plan de la zone" % k, "use": listen.bind(b)}

## Le message de l'étape en cours, et son plan (rejouable à l'infini).
func message_id() -> String:
	var R = G.radio
	var c: int = R.cur if R.cur >= 0 else R._current()
	var id: String = R.steps[c].say
	if id == "" or not R.lines.has(id): id = R.steps[c].re.call()
	return id if R.lines.has(id) else ""

func listen(b: Dictionary) -> void:
	var R = G.radio
	if G.hud.map_tex == null: G.hud.refresh_map()
	uses += 1
	Sfx.play3d("casier_0", b.p + Vector3(0, 1.3, 0), -14.0, 2.6)
	var id := message_id()
	R.player.stop(); R.playing = ""; R.queue.clear()
	if id != "":
		R._start(id)
	heard = R.cur
	shown = b
	panel.open(b)

func _process(dt: float) -> void:
	if bornes.is_empty() or G.radio == null: return
	var fresh: bool = G.radio.cur != heard
	var blink := fresh and fmod(G.time, 1.0) < 0.5
	for b in bornes:
		var m: Material = led_new if blink else led_on
		if b.led.material_override != m: b.led.material_override = m
	if shown != null:
		var P = G.player
		var far := Vector2(P.x - shown.p.x, P.z - shown.p.z).length() > SHOW_R
		if far or G.mode == "title":
			shown = null
			panel.visible = false
		else:
			panel.visible = G.mode == "play"
			panel.queue_redraw()


## Le plan de la zone de l'étape, à droite de l'écran, nord en haut : la grille vue de dessus (celle de la mini-carte),
## la borne, le joueur (flèche) et l'objectif (losange doré).
class ZonePlan extends Control:
	var b = null
	var rg := Rect2()                   # la région du monde montrée (m)
	func open(borne: Dictionary) -> void:
		b = borne
		var tg = G.radio.target()
		var a := Vector2(borne.p.x, borne.p.z)
		var lo := a
		var hi := a
		if tg != null:
			lo = Vector2(minf(a.x, tg.x), minf(a.y, tg.y)); hi = Vector2(maxf(a.x, tg.x), maxf(a.y, tg.y))
		var side := clampf(maxf(hi.x - lo.x, hi.y - lo.y) + 28.0, 56.0, 240.0)
		var c := (lo + hi) / 2.0
		rg = Rect2(c - Vector2(side, side) / 2.0, Vector2(side, side))
		visible = true
		queue_redraw()
	func _draw() -> void:
		var vs := get_viewport_rect().size
		var S := minf(vs.y * 0.56, 460.0)
		var o := Vector2(vs.x - S - 40.0, (vs.y - S) * 0.45)
		var font: Font = G.hud._font("inter_k")
		draw_rect(Rect2(o - Vector2(14, 58), Vector2(S + 28, S + 100)), Color(0.02, 0.022, 0.025, 0.86))
		draw_rect(Rect2(o - Vector2(14, 58), Vector2(S + 28, S + 100)), Color(0.82, 0.78, 0.66, 0.5), false, 1.5)
		draw_string(font, o + Vector2(0, -32), "PLAN DE LA ZONE", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("#f0a020"))
		draw_string(font, o + Vector2(0, -10), G.radio.objective(), HORIZONTAL_ALIGNMENT_LEFT, S, 15, Color("#f1ead6"))
		draw_rect(Rect2(o, Vector2(S, S)), Color(0.025, 0.03, 0.035))
		var tex: Texture2D = G.hud.map_tex
		if tex != null:
			var src := Rect2(rg.position - Quartiers.ZONE.position, rg.size)
			# la partie de la région hors de la grille reste sombre
			var clip := src.intersection(Rect2(Vector2.ZERO, Quartiers.ZONE.size))
			if clip.size.x > 0 and clip.size.y > 0:
				var k := S / rg.size.x
				draw_texture_rect_region(tex, Rect2(o + (clip.position - src.position) * k, clip.size * k), Rect2(clip.position * G.hud.MAP_K, clip.size * G.hud.MAP_K))
		var to_px := func(w: Vector2) -> Vector2:
			return o + (w - rg.position) / rg.size * S
		# la borne
		if b != null:
			var q: Vector2 = to_px.call(Vector2(b.p.x, b.p.z))
			draw_rect(Rect2(q - Vector2(5, 5), Vector2(10, 10)), Color(0.25, 0.9, 0.4))
			draw_string(font, q + Vector2(9, 5), "INTERPHONE", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.6, 1.0, 0.7))
		# l'objectif
		var tg = G.radio.target()
		if tg != null:
			var q: Vector2 = to_px.call(tg)
			q = q.clamp(o + Vector2(8, 8), o + Vector2(S - 8, S - 8))
			var r := 8.0 + 2.0 * sin(G.time * 5.0)
			draw_colored_polygon(PackedVector2Array([q + Vector2(0, -r), q + Vector2(r, 0), q + Vector2(0, r), q + Vector2(-r, 0)]), Color("#ffc23a"))
			draw_string(font, q + Vector2(12, 5), "OBJECTIF", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#ffc23a"))
		# le joueur
		var P = G.player
		var pp: Vector2 = to_px.call(Vector2(P.x, P.z))
		var f := Vector2(-sin(P.yaw), -cos(P.yaw))
		var sd := Vector2(-f.y, f.x)
		draw_colored_polygon(PackedVector2Array([pp + f * 10.0, pp - f * 6.0 + sd * 6.0, pp - f * 6.0 - sd * 6.0]), Color.WHITE)
		draw_string(font, o + Vector2(S - 22, 20), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.85, 0.82, 0.7))
		draw_string(font, o + Vector2(0, S + 26), "Échelle : %d m de côté · le message se réécoute à la borne" % int(rg.size.x), HORIZONTAL_ALIGNMENT_LEFT, S, 13, Color(0.7, 0.68, 0.6))
