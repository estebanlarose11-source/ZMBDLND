class_name Miroir
## R4 : une animation en miroir (gauche ↔ droite), faite au chargement à partir d'une animation du modèle.
## Les zombies n'ont qu'une marche, une attaque et une mort ; leur miroir donne une deuxième façon de marcher (l'autre
## jambe traîne), de frapper (l'autre bras) et de tomber, sans nouveau fichier.
## On miroite la déformation de chaque os (pose du monde × inverse de sa pose de repos), pas son repère : les os gauches
## et droits n'ont pas forcément des axes symétriques au repos.

## Crée « dst » dans la bibliothèque de l'AnimationPlayer à partir de « src ». Renvoie false si le squelette n'a pas
## de paires gauche / droite reconnaissables.
static func make(ap: AnimationPlayer, sk: Skeleton3D, src: String, dst: String, fps := 30.0) -> bool:
	if ap.has_animation(dst): return true
	if not ap.has_animation(src): return false
	var a: Animation = ap.get_animation(src)
	var n := sk.get_bone_count()
	# paires gauche / droite : « LeftArm_035 » ↔ « RightArm_016 » (suffixes différents), « mixamorig:LeftArm » …
	var rx := RegEx.new()
	rx.compile("^(.*?)(Left|Right|left|right|L_|R_)(.*?)(_\\d+)?$")
	var key_of := {}
	var by_key := {}
	for b in n:
		var m := rx.search(sk.get_bone_name(b))
		if m == null: continue
		var side := m.get_string(2).to_lower().substr(0, 1)
		var k := m.get_string(1) + "|" + m.get_string(3)
		key_of[b] = [side, k]
		by_key[side + k] = b
	var mir := PackedInt32Array()
	mir.resize(n)
	var pairs := 0
	for b in n:
		mir[b] = b
		if key_of.has(b):
			var other: String = ("r" if key_of[b][0] == "l" else "l") + key_of[b][1]
			if by_key.has(other):
				mir[b] = by_key[other]; pairs += 1
	if pairs < 8: return false
	# poses de repos dans le repère du squelette, et l'axe gauche-droite (celui qui sépare le plus les deux hanches)
	var rest_g: Array[Transform3D] = []
	rest_g.resize(n)
	for b in n:
		var p := sk.get_bone_parent(b)
		rest_g[b] = (rest_g[p] if p >= 0 else Transform3D.IDENTITY) * sk.get_bone_rest(b)
	var axis := 0
	var best := 0.0
	for b in n:
		if mir[b] != b:
			var dd: Vector3 = rest_g[b].origin - rest_g[mir[b]].origin
			for ax in 3:
				if absf(dd[ax]) > best: best = absf(dd[ax]); axis = ax
	var R := Basis.IDENTITY
	R[axis] = -R[axis]
	var RT := Transform3D(R, Vector3.ZERO)
	# pistes d'origine : par os (rotation, position, échelle)
	var rot_t := {}
	var pos_t := {}
	var scl_t := {}
	var prefix := ""
	for t in a.get_track_count():
		var path := str(a.track_get_path(t))
		var i := path.rfind(":")
		if i < 0: continue
		var b := sk.find_bone(path.substr(i + 1))
		if b < 0: continue
		prefix = path.substr(0, i + 1)
		match a.track_get_type(t):
			Animation.TYPE_ROTATION_3D: rot_t[b] = t
			Animation.TYPE_POSITION_3D: pos_t[b] = t
			Animation.TYPE_SCALE_3D: scl_t[b] = t
	if prefix == "": return false
	var out := Animation.new()
	out.length = a.length
	out.loop_mode = a.loop_mode
	var o_rot := {}
	var o_pos := {}
	for b in n:
		if rot_t.has(b) or rot_t.has(mir[b]):
			o_rot[b] = out.add_track(Animation.TYPE_ROTATION_3D)
			out.track_set_path(o_rot[b], NodePath(prefix + sk.get_bone_name(b)))
		if pos_t.has(b) or pos_t.has(mir[b]):
			o_pos[b] = out.add_track(Animation.TYPE_POSITION_3D)
			out.track_set_path(o_pos[b], NodePath(prefix + sk.get_bone_name(b)))
	var steps := maxi(2, int(ceil(a.length * fps)) + 1)
	var g: Array[Transform3D] = []
	g.resize(n)
	var g2: Array[Transform3D] = []
	g2.resize(n)
	for s in steps:
		var t := minf(a.length, s / fps)
		# pose du monde de chaque os à l'instant t
		for b in n:
			var rest := sk.get_bone_rest(b)
			var q: Quaternion = a.rotation_track_interpolate(rot_t[b], t) if rot_t.has(b) else rest.basis.get_rotation_quaternion()
			var o: Vector3 = a.position_track_interpolate(pos_t[b], t) if pos_t.has(b) else rest.origin
			var sc: Vector3 = a.scale_track_interpolate(scl_t[b], t) if scl_t.has(b) else rest.basis.get_scale()
			var p := sk.get_bone_parent(b)
			g[b] = (g[p] if p >= 0 else Transform3D.IDENTITY) * Transform3D(Basis(q).scaled(sc), o)
		# déformation miroitée, puis retour au repère du parent
		for b in n:
			var d: Transform3D = g[mir[b]] * rest_g[mir[b]].affine_inverse()
			var dm: Transform3D = RT * d * RT
			g2[b] = dm * rest_g[b]
		for b in n:
			var p := sk.get_bone_parent(b)
			var loc: Transform3D = (g2[p].affine_inverse() if p >= 0 else Transform3D.IDENTITY) * g2[b]
			if o_rot.has(b): out.rotation_track_insert_key(o_rot[b], t, loc.basis.get_rotation_quaternion())
			if o_pos.has(b): out.position_track_insert_key(o_pos[b], t, loc.origin)
	var lib: AnimationLibrary = ap.get_animation_library("")
	if lib == null: return false
	lib.add_animation(dst, out)
	return true
