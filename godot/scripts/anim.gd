class_name Anim
extends RefCounted
## Contrôleur d'animation commun (zombies, Colosse, armes en main) : un AnimationTree à machine à états.
## Chaque état joue une animation entière ou un morceau [début, fin], suivie d'un réglage de vitesse (TimeScale) ;
## on passe d'un état à l'autre en fondu (durée propre à l'état d'arrivée), ou on relance l'état du début.
## Le jeu l'avance lui-même (step) : il choisit quand (les zombies lointains moins souvent en qualité BASSE, l'arme
## juste avant le recalage des mires).
## Un même modèle partage sa machine à états (ressource) ; chaque copie garde ses propres réglages (paramètres).
##
## états : nom → [animation, début, fin, boucle] (début < 0 : toute l'animation) ; fondus : nom → secondes.

var tree: AnimationTree
var pb: AnimationNodeStateMachinePlayback
var cur := ""
var lengths := {}
static var _roots := {}

static func _build(ap: AnimationPlayer, states: Dictionary, xfade: Dictionary) -> AnimationNodeStateMachine:
	var sm := AnimationNodeStateMachine.new()
	var i := 0
	for st in states:
		var cl: Array = states[st]
		var an := AnimationNodeAnimation.new()
		an.animation = cl[0]
		var a := ap.get_animation(cl[0])
		var t0: float = cl[1]
		var t1: float = cl[2] if cl[2] > 0.0 else a.length
		if t0 >= 0.0:
			an.use_custom_timeline = true
			an.start_offset = t0
			an.timeline_length = maxf(0.01, t1 - t0)
			an.stretch_time_scale = false
			an.loop_mode = Animation.LOOP_LINEAR if cl[3] else Animation.LOOP_NONE
		elif cl[3]:
			a.loop_mode = Animation.LOOP_LINEAR
		var bt := AnimationNodeBlendTree.new()
		bt.add_node("anim", an, Vector2(0, 0))
		bt.add_node("vitesse", AnimationNodeTimeScale.new(), Vector2(200, 0))
		bt.connect_node("vitesse", 0, "anim")
		bt.connect_node("output", 0, "vitesse")
		sm.add_node(st, bt, Vector2(220 * i, 0))
		i += 1
	for a in states:
		for b in states:
			if a == b: continue
			var tr := AnimationNodeStateMachineTransition.new()
			tr.xfade_time = xfade.get(b, 0.2)
			sm.add_transition(a, b, tr)
	return sm

## key : nom de la machine partagée (par modèle). L'AnimationTree est ajouté à côté de l'AnimationPlayer.
static func make(ap: AnimationPlayer, key: String, states: Dictionary, xfade := {}) -> Anim:
	var me := Anim.new()
	if not _roots.has(key): _roots[key] = _build(ap, states, xfade)
	for st in states:
		var cl: Array = states[st]
		var ln: float = ap.get_animation(cl[0]).length
		me.lengths[st] = (cl[2] if cl[2] > 0.0 else ln) - maxf(0.0, cl[1])
	ap.stop()
	ap.active = false                    # c'est l'arbre qui anime (avec les animations du lecteur)
	var t := AnimationTree.new()
	t.name = "Animations"
	t.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	ap.get_parent().add_child(t)
	t.root_node = t.get_path_to(ap.get_node(ap.root_node))
	t.anim_player = t.get_path_to(ap)
	t.tree_root = _roots[key]
	t.active = true
	me.tree = t
	me.pb = t.get("parameters/playback")
	return me

## Passe à l'état « st » (en fondu, ou relancé du début si restart), à la vitesse donnée.
func go(st: String, speed := 1.0, restart := false) -> void:
	if pb == null: pb = tree.get("parameters/playback")
	tree.set("parameters/%s/vitesse/scale" % st, speed)
	if cur == "" or (restart and st == cur):
		pb.start(st, true)              # relancé du début, sans fondu (un nouveau tir)
	elif st != cur:
		pb.travel(st)                   # fondu vers l'état d'arrivée, qui repart du début
	cur = st

func speed(st: String, s: float) -> void:
	tree.set("parameters/%s/vitesse/scale" % st, s)

func step(dt: float) -> void:
	tree.advance(dt)

func set_active(on: bool) -> void:
	tree.active = on
