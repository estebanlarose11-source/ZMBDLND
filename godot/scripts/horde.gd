extends Node3D
## La horde (demande du propriétaire : « des graphismes comme Days Gone… une horde énorme ») : des centaines de zombies
## derrière le cordon de l'armée, dans les 9 bouts de rue qui sortent de la zone de jeu et sur la grande pelouse qui fait
## le tour de la ville. Ils errent, avancent en longues files sur la pelouse, et viennent se presser contre le grillage et
## les barrages quand le joueur approche ou tire (de plus en plus nombreux, certains en courant), puis repartent quand il
## s'éloigne. Ils ne passent jamais (le grillage arrête aussi les balles) : c'est la menace qu'on voit tout autour.
##
## Dessinés par la carte graphique en une fois par sorte de zombie (MultiMesh). Leur animation est enregistrée dans des
## textures (tools/blender/zombies/horde.py → tools/horde_res.gd → assets/horde/) et jouée par shaders/horde.gdshader.

## sorte : [poids, teinte] (mêmes modèles que les vrais zombies, allégés)
const TYPES := {"civil": [3.0, Color(0.8, 0.8, 0.8)], "femme": [2.4, Color(0.8, 0.8, 0.8)], "soldat": [2.2, Color(0.8, 0.8, 0.8)],
	"blouse": [1.3, Color(0.8, 0.8, 0.8)], "brute": [0.35, Color(0.74, 0.74, 0.72)], "costume": [1.6, Color(0.8, 0.8, 0.8)],
	"ouvrier": [2.0, Color(0.78, 0.78, 0.78)], "policier": [1.3, Color(0.8, 0.8, 0.8)], "employee": [1.8, Color(0.8, 0.8, 0.8)]}
const COUNT := [60, 140, 240, 340]        # zombies selon la qualité (Basse, Moyenne, Haute, Ultra)
const FENCE_CAP := [10, 20, 30, 40]       # contre le grillage, par rue, au plus
const MILL := [2, 4, 5, 7]                # qui traînent dans chaque bout de rue
const PLAY := [-38.0, 17.0, 94.0, 151.0]
const PELOUSE := Rect2(-145.0, -85.0, 352.0, 352.0)
## la grande pelouse autour de la ville : sud-ouest → nord-ouest → nord-est → sud-est
const RING := [Vector2(-117, 22), Vector2(-117, 233), Vector2(181, 233), Vector2(181, 22)]
const WALK_V := 0.9                       # vitesse (m/s) où la marche ne glisse pas
const RUN_V := 1.6
const LAYER_OUT := 1024
## calque à part : seul le soleil éclaire la horde. Chaque lampe à ombres dont la portée touchait la boîte de la foule
## (toute la ville) la redessinait dans son ombre : 30 millions de triangles par image au lieu de 4.
const LAYER_H := 8192

enum { RING_S, IN_S, SLOT_S, FENCE_S, OUT_S, MILL_S }

class Ag:
	var t := 0
	var i := 0
	var st := 0
	var s := 0.0
	var dir := 1.0
	var arm := -1
	var go_fence := false
	var d := 0.0
	var lat := 0.0
	var tlat := 0.0
	var td := 0.0
	var wait := 0.0
	var slot := -1
	var sx := 0.0
	var sz := 0.0
	var x := 0.0
	var z := 0.0
	var y := 0.0
	var yaw := 0.0
	var v := 1.0
	var vrun := 3.0
	var run := false
	var clip := 0
	var ph := 0.0
	var k := 1.0
	var tone := 0.5
	var front := false
	var hp := 120.0
	var gone := 0.0           # abattu : caché quelques secondes, puis il revient sur la pelouse

var q := 2
var ags: Array[Ag] = []
var arms: Array = []              # {f: Vector2, u: Vector2, p: Vector2, len, sj, lat0, lat1, heat, slots: [[x, z, front]], used: []}
var types: Array = []             # {id, mm: MultiMesh, buf, n, clips}
var ring_len := 0.0
var _seg: Array = []              # longueur cumulée des côtés de la pelouse
var _hdata: PackedByteArray
var _hw := 1
var _hc := 3
var _assign_t := 0.0
var _snd_t := 0.0
var rng := RandomNumberGenerator.new()
var _quiet := false


func build(quality: int) -> void:
	q = clampi(quality, 0, 3)
	rng.seed = 2026
	var tex: Texture2D = load("res://assets/nature/pelouse.png")
	if tex:
		var img := tex.get_image()
		if img.is_compressed(): img.decompress()
		if img.get_format() != Image.FORMAT_RGB8: img.convert(Image.FORMAT_RGB8)
		_hdata = img.get_data(); _hw = img.get_width(); _hc = 3
	# la pelouse : longueur de chaque côté
	_seg = [0.0]
	for k in RING.size() - 1:
		ring_len += (RING[k + 1] as Vector2).distance_to(RING[k])
		_seg.append(ring_len)
	_arms()
	_types()
	_spawn()


## Les 9 bouts de rue qui sortent du cordon : 3 à l'ouest, 3 au nord, 3 à l'est (là où sont les barrages).
func _arms() -> void:
	for zs in [24.0, 84.0, 144.0]:
		_arm(Vector2(PLAY[0] + 0.5, zs), Vector2(-1, 0), zs - RING[0].y)
	for xs in [-32.0, 28.0, 88.0]:
		_arm(Vector2(xs, PLAY[3] - 0.5), Vector2(0, 1), _seg[1] + (xs - RING[1].x))
	for zs in [24.0, 84.0, 144.0]:
		_arm(Vector2(PLAY[2] - 0.5, zs), Vector2(1, 0), _seg[2] + (RING[2].y - zs))

func _arm(f: Vector2, u: Vector2, sj: float) -> void:
	var p := Vector2(-u.y, u.x)
	var A := {"f": f, "u": u, "p": p, "sj": sj, "heat": 0.0, "slots": [], "used": []}
	A.len = absf((RING[0].x - f.x) if u.x < 0 else ((RING[2].x - f.x) if u.x > 0 else (RING[1].y - f.y)))
	# largeur de la rue (pas dans le complexe au sud : z ≥ 19)
	var l0 := -8.0
	var l1 := 8.0
	for k in 2:
		var sg := -1.0 if k == 0 else 1.0
		var l := 0.0
		while l < 9.0:
			var ok := 0
			for dd in [14.0, 30.0, 50.0]:
				var w: Vector2 = f + u * dd + p * (l + 0.5) * sg
				if w.y >= 19.0 and h_at(w.x, w.y) < 0.6: ok += 1
			if ok < 2: break
			l += 0.5
		if k == 0: l0 = -l
		else: l1 = l
	A.lat0 = l0; A.lat1 = l1
	# places contre le grillage : par colonnes, du dehors vers le cordon, jusqu'au premier obstacle (barrage, épave,
	# maison, ou le grillage) ; la dernière place d'une colonne est au premier rang (il cogne dessus)
	var cand := []
	var lat := -9.0
	while lat <= 9.0:
		var jl := lat + rng.randf_range(-0.2, 0.2)
		var col := []
		var dep := 12.0
		while dep >= 0.7:
			var w: Vector2 = f + u * dep + p * jl
			if w.y < 19.0 or not _free(w) or h_at(w.x, w.y) >= 0.6:
				break
			col.append([w.x, w.y, dep, jl, false])
			dep -= 0.75
		if col.size() > 0:
			col[col.size() - 1][4] = true
			cand.append_array(col)
		lat += 0.8
	cand.sort_custom(func(a, b): return a[2] + absf(a[3]) * 0.1 < b[2] + absf(b[3]) * 0.1)
	A.slots = cand
	A.used.resize(cand.size())
	A.used.fill(false)
	arms.append(A)

## case libre pour un zombie (rayon 0,3 m) : pas de mur, de maison, d'épave ni de barrage
func _free(w: Vector2) -> bool:
	for o: Vector2 in [Vector2(-0.3, -0.3), Vector2(0.3, -0.3), Vector2(-0.3, 0.3), Vector2(0.3, 0.3)]:
		var px := w.x + o.x
		var pz := w.y + o.y
		var c := Grid.cell_at(px, pz)
		if c < 0: continue
		# les cases du grillage lui-même ne comptent pas (on se colle contre lui)
		var cx := floori(px)
		var cz := floori(pz)
		if cx == int(PLAY[0]) or cx == int(PLAY[2]) - 1 or cz == int(PLAY[3]) - 1:
			continue
		if Grid.solid[c] >= 0.3: return false
	return true

func h_at(x: float, z: float) -> float:
	if _hdata.is_empty(): return 0.0
	var ix := clampi(int((x - PELOUSE.position.x) / PELOUSE.size.x * _hw), 0, _hw - 1)
	var iz := clampi(int((z - PELOUSE.position.y) / PELOUSE.size.y * _hw), 0, _hw - 1)
	return _hdata[(iz * _hw + ix) * _hc + 1] / 50.0 - 1.0

func _types() -> void:
	var sh: Shader = load("res://shaders/horde.gdshader")
	for id in TYPES:
		var J = JSON.parse_string(FileAccess.get_file_as_string("res://assets/horde/%s.json" % id))
		if J == null or not ResourceLoader.exists("res://assets/horde/%s.glb" % id):
			continue
		var root: Node = (load("res://assets/horde/%s.glb" % id) as PackedScene).instantiate()
		var src: MeshInstance3D = root.find_children("*", "MeshInstance3D", true, false)[0]
		var mesh: Mesh = src.mesh
		var pos: Texture2D = load("res://assets/horde/%s_pos.res" % id)
		var nrm: Texture2D = load("res://assets/horde/%s_nrm.res" % id)
		var am := ArrayMesh.new()
		for s in mesh.get_surface_count():
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(s))
			var m0 := mesh.surface_get_material(s) as BaseMaterial3D
			if m0 == null: m0 = src.get_active_material(s) as BaseMaterial3D
			var m := ShaderMaterial.new()
			m.shader = sh
			m.set_shader_parameter("vat_pos", pos)
			m.set_shader_parameter("vat_nrm", nrm)
			m.set_shader_parameter("vat_w", float(J.w))
			var tint: Color = TYPES[id][1]
			if m0:
				m.set_shader_parameter("albedo_tex", m0.albedo_texture)
				tint *= m0.albedo_color
				if m0.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
					m.set_shader_parameter("alpha_cut", 0.4)
			m.set_shader_parameter("tint", tint)
			m.set_shader_parameter("dust", 1.0)
			am.surface_set_material(s, m)
		root.free()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = am
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.layers = LAYER_H
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if q >= 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-150, -3, -10), Vector3(360, 12, 270))
		add_child(mi)
		var clips := []
		for c in ["walk", "run", "idle", "attack"]:
			var cl: Dictionary = J.clips[c]
			clips.append([float(cl.row), float(cl.n), float(cl.fps)])
		var hz: float = G.D.ZTYPES[id].h if G.D.ZTYPES.has(id) else 1.8
		types.append({"id": id, "mm": mm, "mi": mi, "n": 0, "h": hz, "hp": 120.0 * float(G.D.ZTYPES[id].hp if G.D.ZTYPES.has(id) else 1.0), "clips": clips, "w": float(TYPES[id][0]), "buf": PackedFloat32Array(), "ags": []})

func _spawn() -> void:
	if types.is_empty(): return
	var tot := 0.0
	for T in types: tot += T.w
	var n: int = COUNT[q]
	for k in n:
		var a := Ag.new()
		var u := rng.randf() * tot
		for ti in types.size():
			u -= types[ti].w
			if u <= 0.0 or ti == types.size() - 1:
				a.t = ti; break
		a.i = types[a.t].n
		types[a.t].n += 1
		types[a.t].ags.append(a)
		a.v = rng.randf_range(0.75, 1.3) * (0.85 if types[a.t].id == "brute" else 1.0)
		a.vrun = rng.randf_range(2.6, 3.6)
		a.k = rng.randf_range(0.93, 1.06)
		a.tone = rng.randf()
		a.ph = rng.randf() * 40.0
		a.lat = rng.randf_range(-8.0, 8.0)
		a.hp = types[a.t].hp
		ags.append(a)
	# un peu plus de la moitié en longues files sur la pelouse, le reste qui traîne dans les rues
	var k2 := 0
	for a in ags:
		var A: Dictionary = arms[k2 % arms.size()]
		if k2 < arms.size() * MILL[q] * 1.5:
			a.st = MILL_S; a.arm = k2 % arms.size()
			a.d = rng.randf_range(12.0, A.len - 4.0); a.td = a.d
			a.lat = rng.randf_range(A.lat0, A.lat1); a.tlat = a.lat
			a.wait = rng.randf_range(0.0, 8.0)
		else:
			a.st = RING_S
			# en groupes : quelques files de 10 à 25 zombies, serrés
			var grp := int(k2 / 14)
			a.s = fposmod(grp * 97.3 + rng.randf_range(-12.0, 12.0), ring_len)
			a.dir = 1.0 if (grp % 2) == 0 else -1.0
			a.lat = rng.randf_range(-9.0, 9.0)
			a.wait = rng.randf_range(0.0, 3.0) if rng.randf() < 0.2 else 0.0
		k2 += 1
	for T in types:
		T.mm.instance_count = T.n
		T.buf.resize(T.n * 16)


## Captures et films : la horde a déjà eu le temps de venir au grillage (sec secondes simulées d'un coup).
func warm(sec: float) -> void:
	_quiet = true
	for i in int(sec / 0.1):
		tick(0.1)
	_quiet = false
	if OS.get_cmdline_user_args().has("--debug-horde"):
		var st := {}
		for a in ags: st[a.st] = st.get(a.st, 0) + 1
		print("HORDE états ", st, " visible ", is_visible_in_tree(), " types ", types.size())
		for A in arms: print("HORDE rue ", A.f, " chaleur ", snappedf(A.heat, 0.01), " places ", A.slots.size(), " largeur ", A.lat0, " ", A.lat1,
			" premières ", A.slots.slice(0, 6).map(func(c): return [snappedf(c[2], 0.1), snappedf(c[3], 0.1), c[4]]))
		for a in ags.slice(0, 6): print("HORDE z ", a.st, " ", Vector3(a.x, a.y, a.z), " clip ", a.clip, " ph ", a.ph)

# ------------------------------------------------------------------ chaque image
func tick(dt: float) -> void:
	if ags.is_empty(): return
	dt = minf(dt, 0.1)
	var P = G.player
	var pp := Vector2(P.x, P.z)
	_heat(dt, pp)
	_assign_t -= dt
	if _assign_t <= 0.0:
		_assign_t = 0.4
		_assign()
	for a in ags:
		_move(a, dt)
	_draw(dt)
	_sounds(dt, pp)

## Bruit et présence du joueur : chaque bout de rue « s'échauffe » (vite) puis se calme (lentement).
func _heat(dt: float, pp: Vector2) -> void:
	var shot: bool = G.time - G.shot_t < 2.0
	for A in arms:
		var dist := pp.distance_to(A.f)
		var want := clampf(1.0 - (dist - 12.0) / 45.0, 0.0, 1.0)
		if shot:
			want = maxf(want, clampf(1.0 - dist / 95.0, 0.0, 1.0) * 0.95)
		if not _quiet and not G.act2.city_seen and G.act2.outside < 0.5:
			want = 0.0
		A.heat = want if want > A.heat else G.damp(A.heat, want, 0.07, dt)

## Qui va au grillage, qui repart : on garde, par rue, autant de zombies au cordon que la chaleur le demande.
func _assign() -> void:
	for ai in arms.size():
		var A: Dictionary = arms[ai]
		var cap := mini(FENCE_CAP[q], A.slots.size())
		var want := int(round(A.heat * cap))
		var fence := []
		var mill := []
		for a in ags:
			if a.arm != ai or a.gone > 0.0: continue
			if a.st == MILL_S: mill.append(a)
			elif a.go_fence and a.st != OUT_S: fence.append(a)
		if fence.size() < want:
			var need := want - fence.size()
			mill.sort_custom(func(a, b): return a.d < b.d)
			for a in mill:
				if need <= 0: break
				_send(a, A); need -= 1
			if need > 0:
				# appel de la pelouse : les plus proches de l'entrée de la rue
				var ring := []
				for a in ags:
					if a.st == RING_S and a.arm < 0 and a.gone <= 0.0:
						ring.append([absf(a.s - A.sj), a])
				ring.sort_custom(func(a, b): return a[0] < b[0])
				for r in ring:
					if need <= 0 or r[0] > 240.0: break
					var a: Ag = r[1]
					a.arm = ai; a.go_fence = true; a.run = A.heat > 0.55 and rng.randf() < 0.4
					need -= 1
		elif fence.size() > want + 2:
			# trop : les plus loin du grillage retournent traîner dans la rue
			fence.sort_custom(func(a, b): return a.d > b.d)
			for k in fence.size() - want - 1:
				var a: Ag = fence[k]
				_release(a, A)
				a.st = MILL_S; a.run = false
				a.td = rng.randf_range(12.0, A.len - 4.0); a.wait = rng.randf_range(0.0, 2.0)
		# ceux qui traînent : quelques-uns par rue, plus quand c'est chaud ; le surplus repart sur la pelouse
		var mw: int = MILL[q] + int(A.heat * 4.0)
		if mill.size() > mw + 3:
			var a: Ag = mill[rng.randi() % mill.size()]
			a.st = OUT_S; a.go_fence = false
		elif mill.size() < mw and rng.randf() < 0.3:
			for a in ags:
				if a.st == RING_S and a.arm < 0 and absf(a.s - A.sj) < 60.0:
					a.arm = ai; a.go_fence = false; a.td = rng.randf_range(12.0, A.len - 4.0)
					break

func _send(a: Ag, A: Dictionary) -> void:
	a.go_fence = true
	a.st = IN_S
	a.run = A.heat > 0.55 and rng.randf() < 0.35

func _release(a: Ag, A: Dictionary) -> void:
	if a.slot >= 0:
		A.used[a.slot] = false
		a.slot = -1
	a.go_fence = false
	a.front = false

func _move(a: Ag, dt: float) -> void:
	if a.gone > 0.0:
		a.gone -= dt
		if a.gone <= 0.0:
			_back(a)
		return
	var sp := a.vrun if a.run else a.v
	var moving := true
	match a.st:
		RING_S:
			if a.arm >= 0:
				var A: Dictionary = arms[a.arm]
				var ds: float = A.sj - a.s
				if absf(ds) < 1.0:
					a.st = IN_S; a.d = A.len; a.td = rng.randf_range(12.0, A.len - 4.0)
					a.tlat = rng.randf_range(A.lat0, A.lat1)
				else:
					a.dir = signf(ds)
					a.s += a.dir * minf(sp * dt, absf(ds))
			elif a.wait > 0.0:
				a.wait -= dt; moving = false
			else:
				a.s += a.dir * sp * dt
				if a.s < 0.0 or a.s > ring_len:
					a.s = clampf(a.s, 0.0, ring_len); a.dir = -a.dir
				if rng.randf() < dt * 0.02:
					a.wait = rng.randf_range(1.0, 5.0)
			if a.st == RING_S:
				var r := _ring_at(a.s)
				var tan: Vector2 = r[1]
				var nrm := Vector2(-tan.y, tan.x)
				var w: Vector2 = r[0] + nrm * a.lat
				_face(a, w, dt)
				a.x = w.x; a.z = w.y
				_anim(a, dt, moving, sp)
				return
		IN_S:
			var A: Dictionary = arms[a.arm]
			if a.go_fence and a.d <= 11.5:
				var si := _slot(A)
				if si >= 0:
					a.slot = si; A.used[si] = true
					a.front = A.slots[si][4]
					a.st = SLOT_S
				else:
					_release(a, A); a.st = MILL_S; a.td = rng.randf_range(12.0, 20.0)
			elif not a.go_fence and a.d <= a.td:
				a.st = MILL_S; a.wait = rng.randf_range(1.0, 6.0)
			else:
				a.d -= sp * dt
				a.lat = G.damp(a.lat, a.tlat, 0.5, dt)
		SLOT_S:
			# d'abord sur le côté (loin du barrage), puis tout droit vers le cordon dans sa colonne
			var A: Dictionary = arms[a.arm]
			var sl: Array = A.slots[a.slot]
			var sd: float = sl[2]
			var slat: float = sl[3]
			var sp2 := sp * 0.8
			if absf(a.lat - slat) > 0.05:
				a.lat = move_toward(a.lat, slat, sp2 * dt)
				a.d = maxf(a.d, minf(12.0, sd + 1.0))
			elif a.d - sd > 0.03:
				a.d = move_toward(a.d, sd, sp2 * dt)
			else:
				a.st = FENCE_S
				a.d = sd; a.lat = slat
				a.x = sl[0]; a.z = sl[1]; a.y = h_at(a.x, a.z)
				a.yaw = atan2(-A.u.x, -A.u.y) + rng.randf_range(-0.5, 0.5)
				_anim(a, dt, false, 0.0)
				return
			var w3: Vector2 = A.f + A.u * a.d + A.p * a.lat
			_face(a, w3, dt)
			a.x = w3.x; a.z = w3.y
			a.y = h_at(a.x, a.z)
			_anim(a, dt, true, sp2)
			return
		FENCE_S:
			moving = false
			_anim(a, dt, false, 0.0)
			return
		OUT_S:
			var A: Dictionary = arms[a.arm]
			a.d += sp * dt
			if a.d >= A.len:
				a.st = RING_S; a.s = A.sj; a.arm = -1; a.dir = 1.0 if rng.randf() < 0.5 else -1.0
				a.lat = rng.randf_range(-8.0, 8.0)
		MILL_S:
			var A: Dictionary = arms[a.arm]
			if a.wait > 0.0:
				a.wait -= dt; moving = false
			else:
				var dd: float = a.td - a.d
				if absf(dd) < 0.3 and absf(a.tlat - a.lat) < 0.4:
					a.wait = rng.randf_range(2.0, 9.0)
					a.td = clampf(a.d + rng.randf_range(-10.0, 10.0), 12.0, A.len - 4.0)
					a.tlat = rng.randf_range(A.lat0, A.lat1)
					moving = false
				else:
					a.d += clampf(dd, -sp * dt, sp * dt)
					if a.d > 11.5:          # près du cordon : on sort d'abord de sa colonne
						a.lat = move_toward(a.lat, a.tlat, sp * dt * 0.5)
	# dans une rue : position depuis (distance au grillage, côté)
	var Aa: Dictionary = arms[a.arm]
	var w2: Vector2 = Aa.f + Aa.u * a.d + Aa.p * clampf(a.lat, Aa.lat0, Aa.lat1)
	_face(a, w2, dt)
	a.x = w2.x; a.z = w2.y
	a.y = h_at(a.x, a.z)
	_anim(a, dt, moving, sp)

func _slot(A: Dictionary) -> int:
	for k in A.slots.size():
		if not A.used[k]: return k
	return -1

func _face(a: Ag, w: Vector2, dt: float) -> void:
	var dx := w.x - a.x
	var dz := w.y - a.z
	if dx * dx + dz * dz > 1e-6:
		var want := atan2(dx, dz)
		a.yaw += wrapf(want - a.yaw, -PI, PI) * minf(1.0, dt * 4.0)

func _anim(a: Ag, dt: float, moving: bool, sp: float) -> void:
	var c := 0
	var rate := 1.0
	if moving:
		c = 1 if a.run else 0
		rate = clampf(sp / (RUN_V if a.run else WALK_V), 0.55, 2.2)
	else:
		c = 3 if (a.st == FENCE_S and a.front) else 2
		rate = 1.0
	if c != a.clip:
		a.clip = c
		a.ph = rng.randf() * 20.0
	var cl: Array = types[a.t].clips[c]
	a.ph = fposmod(a.ph + dt * cl[2] * rate, cl[1])

func _ring_at(s: float) -> Array:
	s = clampf(s, 0.0, ring_len)
	for k in RING.size() - 1:
		if s <= _seg[k + 1] or k == RING.size() - 2:
			var a: Vector2 = RING[k]
			var b: Vector2 = RING[k + 1]
			var t: float = (s - _seg[k]) / maxf(0.001, _seg[k + 1] - _seg[k])
			return [a.lerp(b, t), (b - a).normalized()]
	return [RING[0], Vector2.UP]

## Tirs du joueur (à travers le grillage) : le cylindre du corps et la sphère de la tête, comme les vrais zombies.
func ray_hit(o: Vector3, d: Vector3, max_t: float) -> Variant:
	var best := max_t
	var res = null
	var a2 := d.x * d.x + d.z * d.z
	if a2 < 1e-9: return null
	for a in ags:
		if a.gone > 0.0: continue
		var px := o.x - a.x
		var pz := o.z - a.z
		# trop loin de la ligne de tir : on passe
		var along := -(px * d.x + pz * d.z) / a2
		if along <= 0.0 or along > best + 1.0: continue
		var cx := px + d.x * along
		var cz := pz + d.z * along
		if cx * cx + cz * cz > 1.0: continue
		var H: float = types[a.t].h * a.k
		var r := 0.27 * H / 1.8
		# tête
		var hx := a.x + sin(a.yaw) * 0.06 * H
		var hz := a.z + cos(a.yaw) * 0.06 * H
		var hv := o - Vector3(hx, a.y + H * 0.88, hz)
		var b2 := hv.dot(d)
		var c2 := hv.dot(hv) - (0.17 * H / 1.8) ** 2
		var disc2 := b2 * b2 - c2
		if disc2 >= 0.0:
			var th := -b2 - sqrt(disc2)
			if th > 0.0 and th < best:
				best = th; res = {"a": a, "t": th, "head": true}
		# corps
		var b := 2.0 * (px * d.x + pz * d.z)
		var c := px * px + pz * pz - r * r
		var disc := b * b - 4.0 * a2 * c
		if disc >= 0.0:
			var tt := (-b - sqrt(disc)) / (2.0 * a2)
			if tt > 0.0 and tt < best:
				var y := o.y + d.y * tt - a.y
				if y > 0.0 and y < H * 0.8:
					best = tt; res = {"a": a, "t": tt, "head": false}
	return res

## Touché : du sang ; abattu : un vrai zombie prend sa place et tombe (animation de mort du jeu), sans points
## (ils sont derrière le cordon), et la horde se reforme plus loin.
func damage(a: Ag, dmg: float, head: bool, pt: Vector3, dir: Vector3) -> void:
	if a.gone > 0.0: return
	a.hp -= dmg
	G.fx.blood_burst(pt, 16 if head else 8, 1.0)
	Sfx.play3d("flesh_head" if head else "flesh", pt, -2.0)
	if a.hp > 0.0:
		if G.hud: G.hud._on_hit(null, head, "gun")
		return
	if G.hud: G.hud._on_kill(null, head, "gun")
	var zb := Zombie.new()
	G.main.zroot.add_child(zb)
	zb.setup(a.x, a.z, {"type": types[a.t].id, "kind": "walk", "speed": 1.0, "hp": 1.0, "level": 0.0, "corpse": true, "y": a.y})
	zb.yaw = a.yaw
	# il tombe en arrière s'il est touché de face
	zb.fall_dir = -1.0 if (sin(a.yaw) * dir.x + cos(a.yaw) * dir.z) < 0.0 else 1.0
	G.zombies.append(zb)
	zb.push_v = dir * 2.5; zb.push_pt = pt
	zb.ground_fn = h_at
	zb.die(head)
	if a.arm >= 0: _release(a, arms[a.arm])
	a.gone = rng.randf_range(6.0, 14.0)
	a.k = 0.0
	a.hp = types[a.t].hp

## Revenu : sur la pelouse, du côté le plus loin du joueur.
func _back(a: Ag) -> void:
	var P = G.player
	var best := 0.0
	var bs := 0.0
	for i in 12:
		var s := rng.randf() * ring_len
		var w: Vector2 = _ring_at(s)[0]
		var dd := w.distance_squared_to(Vector2(P.x, P.z))
		if dd > best: best = dd; bs = s
	a.st = RING_S; a.s = bs; a.arm = -1; a.go_fence = false; a.run = false
	a.k = rng.randf_range(0.93, 1.06)
	a.dir = 1.0 if rng.randf() < 0.5 else -1.0

func _draw(_dt: float) -> void:
	for T in types:
		# le tableau est sorti du dictionnaire le temps du remplissage (sinon il serait recopié à chaque écriture)
		var buf: PackedFloat32Array = T.buf
		T.buf = PackedFloat32Array()
		var clips: Array = T.clips
		for a: Ag in T.ags:
			var cl: Array = clips[a.clip]
			var f0 := floorf(a.ph)
			var f1 := fposmod(f0 + 1.0, cl[1])
			var b := a.i * 16
			var cs := cos(a.yaw) * a.k
			var sn := sin(a.yaw) * a.k
			buf[b] = cs; buf[b + 1] = 0.0; buf[b + 2] = sn; buf[b + 3] = a.x
			buf[b + 4] = 0.0; buf[b + 5] = a.k; buf[b + 6] = 0.0; buf[b + 7] = a.y
			buf[b + 8] = -sn; buf[b + 9] = 0.0; buf[b + 10] = cs; buf[b + 11] = a.z
			buf[b + 12] = cl[0] + f0; buf[b + 13] = cl[0] + f1; buf[b + 14] = a.ph - f0; buf[b + 15] = a.tone
		T.buf = buf
		T.mm.buffer = buf

## Grognements de la foule (les plus proches), et le grillage qui tremble sous les coups.
func _sounds(dt: float, pp: Vector2) -> void:
	_snd_t -= dt
	if _snd_t > 0.0 or _quiet: return
	var near := []
	for a in ags:
		var dx := a.x - pp.x
		var dz := a.z - pp.y
		if dx * dx + dz * dz < 55.0 * 55.0: near.append(a)
	if near.is_empty():
		_snd_t = 1.0; return
	var a: Ag = near[rng.randi() % near.size()]
	var p := Vector3(a.x, a.y + 1.5, a.z)
	if a.st == FENCE_S and a.front and rng.randf() < 0.45:
		Sfx.play3d("gate", p, -14.0)
	else:
		Sfx.play3d("zrun" if a.run else "groan", p, -6.0)
	_snd_t = clampf(2.2 / sqrt(float(near.size())), 0.12, 1.2) * rng.randf_range(0.6, 1.4)

## Les lampes (lampadaires, feux, lampe torche…) n'éclairent pas la horde : elle est loin derrière le grillage.
func shield_lights(root: Node) -> void:
	for l: Light3D in root.find_children("*", "Light3D", true, false):
		if not l is DirectionalLight3D:
			l.light_cull_mask &= ~LAYER_H
			l.shadow_caster_mask &= ~LAYER_H      # et surtout pas dans leurs ombres (6 rendus de la foule par lampe)
