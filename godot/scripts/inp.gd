extends Node
## Entrées : clavier (touches physiques : ZQSD en AZERTY = WASD en QWERTY), souris, manette (Xbox ou autre).
## poll() est appelé au début de chaque image ; les champs en *_p sont « vient d'être appuyé ».

var dev := "kb"                   # dernier appareil utilisé : kb | pad (pour afficher les bonnes touches)
var mx := 0.0
var mz := 0.0
var pad_lx := 0.0
var pad_ly := 0.0
var mouse_x := 0.0
var mouse_y := 0.0
var fire := false
var fire_p := false
var ads := false
var jump_p := false
var use_p := false
var x_p := false
var use_h := false                # utiliser maintenu (E, F ou X) : fouiller (étape 21)
var reload_p := false
var reload_h := false             # H5 : R tenu (garnir les chargeurs)
var swap_p := false
var swap_to := -1
var knife_p := false
var melee_p := false                  # croix droite : arme de corps à corps, puis la suivante
var heal_p := false               # H ou croix bas : trousse de soin
var torch_p := false              # L ou croix haut : lampe torche
var throw_p := false              # G ou LB : lancer une bouteille, une brique (étape 20)
var ordre_p := false              # N ou croix droite : ordre aux compagnons
var journal_p := false            # J : le journal des quêtes
var sac_p := false                # Tab ou Select : le sac (H4)
var shake_p := false              # T ou gauche de la croix : secouer la lampe (étape 23)
var hold_pad := false             # clic du stick gauche maintenu : retenir son souffle à la lunette (étape 23)
var sprint_p := false
var sprint_k := false
var pause_p := false
var a_p := false
var b_p := false
var y_p := false
var left := false
var right := false
var up := false
var down := false
var one := false
var two := false
var three := false
var cont := false                     # écran titre : Continuer (C ou 4)
var any_p := false

var _mdx := 0.0
var _mdy := 0.0
var _wheel := 0
var _mouse_l_edge := false
var _clics := {}                      # boutons de la souris appuyés depuis la dernière image (un clic très court compte)
var _kprev := {}
var _pprev := {}
var _pad := -1

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.joy_connection_changed.connect(_on_joy)

func _on_joy(_id: int, on: bool) -> void:
	if on:
		dev = "pad"
		G.say("MANETTE CONNECTÉE", Color("#8cff5c"))

func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			var r: Vector2 = e.screen_relative
			_mdx += r.x; _mdy += r.y
			dev = "kb"
	elif e is InputEventMouseButton:
		dev = "kb"
		if e.pressed:
			if e.button_index == MOUSE_BUTTON_LEFT: _mouse_l_edge = true
			elif e.button_index == MOUSE_BUTTON_WHEEL_UP: _wheel -= 1
			elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN: _wheel += 1
			else: _clics[G.SOURIS + e.button_index] = true
	elif e is InputEventKey and e.pressed:
		dev = "kb"
	elif e is InputEventJoypadButton and e.pressed:
		dev = "pad"

func _k(code: Key) -> bool:
	return G.touche(code)

var _edge := {}                       # fronts de cette image (une touche peut servir à deux actions)
func _ke(code: Key) -> bool:
	if _edge.has(code): return _edge[code]
	var r := _ke_raw(code)
	_edge[code] = r
	return r

## On tape dans une case (nom, code) : les lettres ne sont pas des commandes.
func _ecrit() -> bool:
	return get_viewport().gui_get_focus_owner() is LineEdit

func _ke_raw(code: Key) -> bool:
	var now: bool = (G.touche(code) or _clics.has(code)) and not _ecrit()
	var was: bool = _kprev.get(code, false)
	_kprev[code] = now
	return now and not was

func _b(i: JoyButton) -> bool:
	return _pad >= 0 and Input.is_joy_button_pressed(_pad, i)

func _be(i: int) -> bool:
	var now := _pad >= 0 and Input.is_joy_button_pressed(_pad, i)
	var was: bool = _pprev.get(i, false)
	_pprev[i] = now
	return now and not was

func _ax(i: JoyAxis) -> float:
	return Input.get_joy_axis(_pad, i) if _pad >= 0 else 0.0

static func _dz(v: float, d := 0.14) -> float:
	return 0.0 if absf(v) < d else signf(v) * (absf(v) - d) / (1.0 - d)

var _trig_prev := false
func poll() -> void:
	_edge.clear()
	var pads := Input.get_connected_joypads()
	_pad = pads[0] if pads.size() > 0 else -1
	# clavier (front montant calculé ici : marche même si la fenêtre perd une image)
	# touches qu'on peut changer (options, étape 14) : G.key_of(action)
	var KW := G.key_of("avancer"); var KS := G.key_of("reculer"); var KA := G.key_of("gauche"); var KD := G.key_of("droite")
	var kw := _ke(KW); var ks := _ke(KS); var ka := _ke(KA); var kd := _ke(KD)
	var kup := _ke(KEY_UP); var kdn := _ke(KEY_DOWN); var klt := _ke(KEY_LEFT); var krt := _ke(KEY_RIGHT)
	var kspace := _ke(KEY_SPACE); var kjump := _ke(G.key_of("sauter")) if G.key_of("sauter") != KEY_SPACE else kspace
	var ke := _ke(G.key_of("utiliser")); var kf := _ke(KEY_F) if G.key_of("utiliser") == KEY_E else false
	var kr := _ke(G.key_of("recharger"))
	var k1 := _ke(KEY_1); var k2 := _ke(KEY_2); var k3 := _ke(KEY_3); var kv := _ke(G.key_of("couteau"))
	var kc := _ke(KEY_C) or _ke(KEY_4)
	var kp := _ke(KEY_P); var kesc := _ke(KEY_ESCAPE); var kent := _ke(KEY_ENTER) or _ke(KEY_KP_ENTER)
	var kshift := _ke(G.key_of("courir"))
	var kq := _ke(KEY_Q)
	var kh := _ke(G.key_of("soin"))
	var kl := _ke(G.key_of("lampe"))
	var kg := _ke(G.key_of("lancer"))
	var kt := _ke(G.key_of("secouer"))
	mx = (1.0 if _k(KD) or _k(KEY_RIGHT) else 0.0) - (1.0 if _k(KA) or _k(KEY_LEFT) else 0.0)
	mz = (1.0 if _k(KW) or _k(KEY_UP) else 0.0) - (1.0 if _k(KS) or _k(KEY_DOWN) else 0.0)
	pad_lx = 0.0; pad_ly = 0.0
	var pa := _be(JOY_BUTTON_A); var pb := _be(JOY_BUTTON_B); var px := _be(JOY_BUTTON_X); var py := _be(JOY_BUTTON_Y)
	var pstart := _be(JOY_BUTTON_START); var pback := _be(JOY_BUTTON_BACK)
	var pls := _be(JOY_BUTTON_LEFT_STICK); var prs := _be(JOY_BUTTON_RIGHT_STICK); var prb := _be(JOY_BUTTON_RIGHT_SHOULDER)
	var pdu := _be(JOY_BUTTON_DPAD_UP); var pdd := _be(JOY_BUTTON_DPAD_DOWN); var pdl := _be(JOY_BUTTON_DPAD_LEFT); var pdr := _be(JOY_BUTTON_DPAD_RIGHT)
	var rt := 0.0; var lt := 0.0
	if _pad >= 0:
		var sx := _dz(_ax(JOY_AXIS_LEFT_X)); var sy := _dz(_ax(JOY_AXIS_LEFT_Y))
		if sx != 0.0 or sy != 0.0:
			mx = sx; mz = -sy
		var rx := _dz(_ax(JOY_AXIS_RIGHT_X), 0.12); var ry := _dz(_ax(JOY_AXIS_RIGHT_Y), 0.12)
		pad_lx = signf(rx) * rx * rx; pad_ly = signf(ry) * ry * ry    # courbe : précis au centre, rapide au bord
		rt = _ax(JOY_AXIS_TRIGGER_RIGHT); lt = _ax(JOY_AXIS_TRIGGER_LEFT)
		if sx != 0.0 or sy != 0.0 or rx != 0.0 or ry != 0.0 or rt > 0.3 or lt > 0.3 or pa or pb or px or py:
			dev = "pad"
	var l := mx
	var ml := sqrt(mx * mx + mz * mz)
	if ml > 1.0:
		mx /= ml; mz /= ml
	mouse_x = _mdx; mouse_y = _mdy; _mdx = 0.0; _mdy = 0.0
	var mouse_l := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var trig := rt > 0.35
	fire = mouse_l or trig
	fire_p = (_mouse_l_edge and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED) or (trig and not _trig_prev)
	_trig_prev = trig
	_mouse_l_edge = false
	ads = (Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED) or lt > 0.35
	jump_p = kjump or pa
	use_p = ke or kf
	x_p = px
	use_h = _k(G.key_of("utiliser")) or (G.key_of("utiliser") == KEY_E and _k(KEY_F)) or _b(JOY_BUTTON_X)
	reload_p = kr
	reload_h = _k(G.key_of("recharger"))
	swap_to = -1
	swap_p = py or _wheel != 0 or k1 or k2 or k3
	sac_p = _ke(G.key_of("inventaire")) or pback
	journal_p = _ke(G.key_of("journal"))
	if k1: swap_to = 0
	elif k2: swap_to = 1
	elif k3: swap_to = 2
	_wheel = 0
	knife_p = kv or pb or prb or prs
	melee_p = pdr
	heal_p = kh or pdd
	torch_p = kl or pdu
	ordre_p = _ke(G.key_of("ordre"))
	throw_p = kg or _be(JOY_BUTTON_LEFT_SHOULDER)
	shake_p = kt or pdl
	hold_pad = _b(JOY_BUTTON_LEFT_STICK)
	sprint_p = pls
	sprint_k = _k(G.key_of("courir"))
	pause_p = kp or kesc or pstart              # Select ouvre le sac (H4)
	a_p = kent or kspace or pa
	b_p = kesc or pb
	y_p = py
	left = klt or ka or pdl
	right = krt or kd or pdr
	up = kup or kw or pdu
	down = kdn or ks or pdd
	one = k1; two = k2; three = k3; cont = kc
	_clics.clear()
	any_p = a_p or b_p or px or py or kspace or ke or kshift or kq or l != 0.0
