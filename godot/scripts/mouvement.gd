class_name Mouvement
extends CanvasLayer
## Le flou de mouvement : tourner vite la tête, courir, rouler. Rien quand on ne bouge presque pas (l'image reste nette et ça ne coûte rien),
## peu en visant, aucun à cause du recul des armes. Réglage « Flou de mouvement » des options (G.settings.flou, 0 = éteint).
## Marche pareil en jeu normal et en « PC léger » : un seul passage sur l'image finie, sous l'écran de jeu.
const POSE := 1.0 / 42.0               # durée d'ouverture de l'obturateur : la même à 30 ou à 144 images par seconde
var r: ColorRect
var m: ShaderMaterial
var _b := Basis()
var _o := Vector3.ZERO
var _pret := false
var _w := Vector3.ZERO                # vitesses lissées, dans le repère de la caméra
var _v := Vector3.ZERO
var _k := 0.0
var dernier := 0.0                     # essais : force du dernier flou (0 = rien dessiné)

func _ready() -> void:
	layer = 1; process_priority = 60
	m = ShaderMaterial.new(); m.shader = load("res://shaders/flou_mvt.gdshader")
	r = ColorRect.new(); r.set_anchors_preset(Control.PRESET_FULL_RECT); r.mouse_filter = Control.MOUSE_FILTER_IGNORE; r.material = m; r.visible = false
	add_child(r)

func couper() -> void: _pret = false; _w = Vector3.ZERO; _v = Vector3.ZERO; dernier = 0.0; r.visible = false

func _process(delta: float) -> void:
	var cam: Camera3D = G.camera
	var f := float(G.settings.get("flou", 0.6))
	if f < 0.01 or cam == null or G.mode != "play" or G.player == null or G.main._allege: couper(); return
	var P = G.player
	var v = G.main.get("voit")
	var dt: float = G.main.fixed_dt if G.main.fixed_dt > 0.0 else maxf(delta, 0.001)
	# le recul ne floute pas : on l'enlève du regard
	var b := cam.global_transform.basis.orthonormalized()
	if v == null: b = b * Basis.from_euler(Vector3(P.recoil, 0, 0)).inverse()
	var o := cam.global_position
	if not _pret: _b = b; _o = o; _pret = true; return
	var q := (_b.inverse() * b).get_rotation_quaternion()
	var pas := b.inverse() * (o - _o)
	_b = b; _o = o
	var ang := q.get_angle()
	if ang > PI: ang -= TAU
	if absf(ang) > 0.9 or pas.length() > 3.0: couper(); _pret = true; return          # une coupe, une téléportation
	var w := (q.get_axis() * ang if absf(ang) > 1e-5 else Vector3.ZERO) / dt
	_w = _w.lerp(w, 1.0 - exp(-40.0 * dt)); _v = _v.lerp(pas / dt, 1.0 - exp(-12.0 * dt))
	# tourner : rien en suivant doucement une cible, tout en se retournant ; avancer : en courant et au volant
	var kw: float = smoothstep(0.5, 1.8, _w.length()) * (1.0 - 0.6 * P.ads)
	var kv := 0.0
	if v: kv = smoothstep(2.0, 7.0, absf(v.v)) * 0.8
	elif P.sprinting: kv = smoothstep(4.6, 6.2, _v.length()) * 0.55
	var zoom: bool = G.WEAPONS[P.gun().id].get("zoom", 0) == 1 and P.ads > 0.6
	var but := 0.0 if zoom or (v == null and G.time - G.weapons.last_fire < 0.22) else 1.0
	_k = move_toward(_k, but, dt * 9.0)
	var tour: Vector3 = _w * POSE * f * kw * _k * 1.25; var av: Vector3 = _v * POSE * f * kv * _k * 1.6
	dernier = maxf(tour.length(), av.length() * 0.12)
	r.visible = dernier > 0.0016
	if not r.visible: return
	var T := get_viewport().get_visible_rect().size
	var ty := tan(deg_to_rad(cam.fov) * 0.5); var asp := T.x / maxf(1.0, T.y)
	m.set_shader_parameter("tour", tour); m.set_shader_parameter("avance", av)
	m.set_shader_parameter("demi", Vector2(ty * asp, ty)); m.set_shader_parameter("bas", b.inverse() * Vector3.DOWN)
	m.set_shader_parameter("haut", clampf(o.y - (v.position.y if v else P.y), 0.6, 8.0))
	m.set_shader_parameter("pas", [5, 7, 9, 12][clampi(int(G.settings.quality), 0, 3)])
	# ce qui bouge avec la caméra reste net
	var na := Vector2(0.5, 1.2); var nb := na; var ray := 0.0
	if v:
		if v.dedans(): na = Vector2(0.0, 1.05); nb = Vector2(1.0, 1.05); ray = 0.34
		else:
			var c: Vector3 = v.position + Vector3(0, 0.95, 0); var fw: Vector3 = Vector3(-sin(v.cap), 0, -cos(v.cap)) * v.empat * 0.45
			if not cam.is_position_behind(c + fw) and not cam.is_position_behind(c - fw):
				na = cam.unproject_position(c + fw) / T; nb = cam.unproject_position(c - fw) / T
				ray = clampf(v.gabarit / (2.0 * ty * maxf(1.0, o.distance_to(c))), 0.05, 0.6)
	elif G.weapons.vm_root.visible or G.mains.visible:
		na = Vector2(lerpf(0.74, 0.5, P.ads), 1.12); nb = Vector2(lerpf(0.6, 0.5, P.ads), lerpf(0.68, 0.56, P.ads)); ray = 0.17
		if G.weapons.vm_root.visible and not cam.is_position_behind(G.weapons.muzzle_world()): nb = nb.lerp(cam.unproject_position(G.weapons.muzzle_world()) / T, 0.75)
	m.set_shader_parameter("na", na); m.set_shader_parameter("nb", nb); m.set_shader_parameter("r", ray)
