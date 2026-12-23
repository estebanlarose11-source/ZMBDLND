class_name AeroEnvol
extends "res://scripts/aero/muet.gd"
## La fin du chapitre : le petit avion roule sur la piste nord au lever du soleil, décolle, passe au-dessus des avions morts, puis le noir.
## (Prend la place du module « extraction » du chapitre 1 : le mode « fin » du jeu l'appelle.)
var M: AeroMonde
var t := -1.0
var avion: Node3D
var ui: CanvasLayer
var noir: ColorRect
var titre: Label
var son: AudioStreamPlayer
var _l := 0
const D := 26.0                        # secondes jusqu'au noir

func batir() -> void:
	ui = CanvasLayer.new(); ui.layer = 20; add_child(ui); ui.visible = false
	noir = ColorRect.new(); noir.color = Color.BLACK; noir.set_anchors_preset(Control.PRESET_FULL_RECT); noir.modulate.a = 0.0; ui.add_child(noir)
	titre = Label.new(); titre.set_anchors_preset(Control.PRESET_FULL_RECT); titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; titre.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var s := LabelSettings.new(); s.font_size = 46; s.font_color = Color("#e8e0c8"); s.outline_size = 6; s.outline_color = Color(0, 0, 0, 0.7); titre.label_settings = s
	ui.add_child(titre)
	son = AudioStreamPlayer.new(); son.bus = "SFX"; add_child(son)

func commencer() -> void:
	t = 0.0; _l = 0; G.mode = "fin"
	G.main.histoire.heure = 30.0; G.main.histoire.heure_but = 30.0; G.main.ciel_force()
	G.main.changer(M.dehors, false)
	avion = Cat.inst("aero/petit"); add_child(avion); _en_vol()
	ui.visible = true; noir.modulate.a = 1.0; titre.text = ""
	G.hud.visible = false; G.weapons.vm_root.visible = false; G.player.torch.visible = false
	if ResourceLoader.exists("res://assets/sfx/bimoteur.ogg"):
		son.stream = load("res://assets/sfx/bimoteur.ogg"); son.stream.loop = true; son.volume_db = -4.0; son.play()

## Prêt à voler : sans les sangles ni les plots qui l'attachaient au sol, et l'hélice tourne (pales floues, disque léger).
var _pales: Array = []
func _en_vol() -> void:
	_pales = []
	for n in ["Object_72", "Object_116"]:
		var a = avion.find_child(n, true, false)
		if a: a.visible = false
	var h = avion.find_child("Object_39", true, false)
	if h == null or not h is MeshInstance3D: return
	_floue(h, 0.42); _pales.append(h)
	for i in 2:
		var g: MeshInstance3D = h.duplicate(); h.get_parent().add_child(g); _floue(g, 0.2 - 0.08 * i); g.rotate_object_local(Vector3.BACK, -0.3 * (i + 1)); _pales.append(g)
	var d := MeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = 0.36; c.bottom_radius = 0.36; c.height = 0.002; c.radial_segments = 40; d.mesh = c
	var m := StandardMaterial3D.new(); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_color = Color(0.2, 0.2, 0.22, 0.16); m.roughness = 0.4; m.cull_mode = BaseMaterial3D.CULL_DISABLED; d.material_override = m
	d.position = h.position; d.rotation.x = PI / 2; h.get_parent().add_child(d)

func _floue(h: MeshInstance3D, a: float) -> void:
	var m = h.get_active_material(0)
	m = m.duplicate() if m is BaseMaterial3D else StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_color.a = a; h.material_override = m; h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## La place de l'avion à l'instant s (vers +z du modèle = vers l'avant ; la piste nord file vers l'est).
func place(s: float) -> Transform3D:
	var x := -640.0 + 3.2 * s * s if s < 9.0 else -640.0 + 259.2 + (s - 9.0) * 57.6
	var y := 0.0 if s < 9.5 else 0.55 * pow(s - 9.5, 1.72)
	var p := 0.0 if s < 9.0 else -0.16 * clampf((s - 9.0) / 2.0, 0.0, 1.0)
	return Transform3D(Basis(Vector3.UP, PI / 2.0) * Basis(Vector3.RIGHT, p) * Basis(Vector3.BACK, 0.12 * smoothstep(15.0, 21.0, s)), Vector3(x, y, -770.0 + 6.0 * smoothstep(15.0, 24.0, s) * (s - 15.0)))

func outro(dt := 0.0) -> void:
	if t < 0.0: return
	t += dt
	var a := place(t)
	avion.global_transform = a
	for p in _pales: p.rotate_object_local(Vector3.BACK, dt * 41.0)
	var cam: Camera3D = G.camera
	var o: Vector3; var v: Vector3; var f := 50.0
	if t < 6.0: o = a * Vector3(-7.0, 2.6, 15.0 - t); v = a * Vector3(0, 1.4, 1.0); f = 46.0
	elif t < 13.0: o = Vector3(-250.0, 2.0, -742.0); v = a.origin + Vector3(0, 1.5, 0); f = clampf(rad_to_deg(2.0 * atan(8.0 / o.distance_to(v))), 5.0, 46.0)
	elif t < 20.0: o = a * Vector3(9.0, 3.2, -15.0); v = a * Vector3(0, 1.0, 8.0); f = 58.0
	else: o = a * Vector3(-10.0, 1.2, 12.0); v = a * Vector3(0, 1.3, 0); f = 48.0
	cam.global_transform = Transform3D(Basis.looking_at(v - o, Vector3.UP), o); cam.fov = f
	if _l == 0 and t > 1.0: _l = 1; G.radio.say("c2_de5"); G.hud.visible = false
	if _l == 1 and t > 14.5: _l = 2; G.radio.say("c2_de6"); G.radio.say("c2_de7")
	if G.radio.playing == "" and not G.radio.queue.is_empty(): G.radio._start(G.radio.queue.pop_front())
	G.radio.sub_left = maxf(0.0, G.radio.sub_left - dt)
	titre.label_settings.font_size = 26 if t < D else 46
	titre.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM if t < D else VERTICAL_ALIGNMENT_CENTER
	titre.text = G.radio.subtitle() if t < D else ("FIN DU CHAPITRE 2" if t < D + 5.0 else "À SUIVRE")
	noir.modulate.a = 1.0 - clampf(t / 1.5, 0.0, 1.0) if t < 5.0 else clampf((t - D + 2.5) / 2.5, 0.0, 1.0)
	if son.playing: son.volume_db = -4.0 - 30.0 * clampf((t - D) / 3.0, 0.0, 1.0)
	if t > D + 10.0: skip()

func skip() -> void:
	if t < 2.0: return
	t = -1.0; ui.visible = false; son.stop()
	if avion: avion.queue_free(); avion = null
	if not G.reseau.invite: G.sauve.erase()
	G.win = true; G.mode = "over"; G.hud.visible = true; G.hud.show_over(); G.main._capture(false)
