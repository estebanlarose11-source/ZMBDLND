class_name Pistes
extends Node3D
## Les huit pistes du Cosmos, jouables : on prend une boule au retour, on garde « tirer » pour l'élan, on lâche.
## Gauche / droite pendant qu'elle roule : l'effet. Quilles et boules sont de vrais corps (moteur physique de Godot),
## figées tant que rien n'arrive. La boule fauche aussi les zombies.
## La quille dorée de la piste 7 cache la clé du grenier (bowling.gd).

const QUILLES := [[0.0, 0.0], [-0.1524, -0.264], [0.1524, -0.264], [-0.3048, -0.528], [0.0, -0.528], [0.3048, -0.528], [-0.4572, -0.792], [-0.1524, -0.792], [0.1524, -0.792], [0.4572, -0.792]]
const COUCHE := 1 << 19                # le décor de ces corps ; eux : 1 << 20
const MOBILE := 1 << 20
const RB := 0.108
const OR := Vector2i(6, 4)             # la quille dorée : piste 7, au milieu

var B: Bowling
var P: Array = []                      # une par piste : {q: [corps], lancers: [], t, etat, boule, avant}
var tenue := -1                        # la boule en main (sa couleur)
var elan := 0.0
var _charge := false
var boules: Array = []                 # {n, vis, t, piste, tr0, tr1, sauf}
var cle_sortie := false
var _cle: Node3D
var _tab: Array = []                   # les écrans : Label3D
var _mat_or: StandardMaterial3D
var _forme: ConvexPolygonShape3D
var _mq: Mesh
var _tuto := 0.0

static func piste_x(i: int) -> float: return Bowling.PX + Bowling.PAS * (i + 0.5)

func _mesh(id: String) -> Array:
	var p := "res://assets/bowling/%s.glb" % id
	if not ResourceLoader.exists(p): return []
	var n: Node3D = (load(p) as PackedScene).instantiate()
	var r := []
	for g in n.find_children("*", "MeshInstance3D", true, false):
		var t := Transform3D()
		var q: Node = g
		while q != null and q != n:
			t = (q as Node3D).transform * t; q = q.get_parent()
		r.append([g.mesh, n.transform * t])
	n.free()
	return r

func build() -> void:
	var qm := _mesh("quille")
	_mat_or = StandardMaterial3D.new(); _mat_or.albedo_color = Color(0.95, 0.66, 0.2); _mat_or.metallic = 1.0; _mat_or.roughness = 0.24
	var pts := PackedVector3Array()
	for s in [[0.0, 0.0254], [0.02, 0.028], [0.114, 0.0605], [0.18, 0.052], [0.25, 0.025], [0.343, 0.0323], [0.38, 0.010]]:
		for k in 10: pts.append(Vector3(cos(TAU * k / 10.0) * s[1], s[0], sin(TAU * k / 10.0) * s[1]))
	_forme = ConvexPolygonShape3D.new(); _forme.points = pts
	var pm := PhysicsMaterial.new(); pm.friction = 0.18; pm.bounce = 0.72
	for i in 8:
		var l := {"q": [], "lancers": [], "t": -1.0, "etat": 0, "boule": null, "compte": 0, "tir": -1.0}
		for k in 10:
			var r := RigidBody3D.new()
			r.mass = 1.5; r.physics_material_override = pm
			r.collision_layer = MOBILE; r.collision_mask = COUCHE | MOBILE
			r.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC; r.freeze = true
			r.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM; r.center_of_mass = Vector3(0, 0.147, 0)
			r.angular_damp = 0.25; r.linear_damp = 0.05
			var c := CollisionShape3D.new(); c.shape = _forme; r.add_child(c)
			for m in qm:
				var mi := MeshInstance3D.new(); mi.mesh = m[0]; mi.transform = m[1]; mi.visibility_range_end = 60.0
				if i == OR.x and k == OR.y: mi.material_override = _mat_or
				r.add_child(mi)
			add_child(r)
			l.q.append(r)
		P.append(l)
		_relever(i, true)
	_decor()
	# les écrans, au-dessus des lignes de faute
	for i in 4:
		var x := Bowling.PX + Bowling.PAS * (1 + 2 * i)
		var bo := MeshInstance3D.new(); bo.mesh = Bloc.box(Vector3(3.1, 1.05, 0.1), 0.02); bo.material_override = B._mat("noir"); bo.position = Vector3(x, 4.0, 53.6); add_child(bo)
		for s in [-1.2, 1.2]:
			var t := MeshInstance3D.new(); t.mesh = Bloc.cyl(0.015, 2.5, 8); t.material_override = B._mat("chrome"); t.position = Vector3(x + s, 5.75, 53.6); add_child(t)
		for j in 2:
			var a := Label3D.new()
			a.font = Paint.font("inter_k"); a.font_size = 44; a.pixel_size = 0.0042; a.outline_size = 0; a.shaded = false; a.modulate = Color(0.45, 0.95, 1.0) if j == 0 else Color(1.0, 0.55, 0.82)
			a.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT; a.position = Vector3(x - 1.45, 4.24 - 0.48 * j, 53.66); a.visibility_range_end = 40.0
			a.offset = Vector2(0, 0)
			add_child(a); _tab.append(a)
	for i in 8: _ecran(i)
	_cle = B._objet("res://assets/bowling/quille.glb", Vector3(piste_x(7) - 1.0, 0.6, 55.0), 0.0, 0.42)
	if _cle:
		_cle.rotation = Vector3(PI / 2.0, 0.6, 0)
		for g in _cle.find_children("*", "MeshInstance3D", true, false): g.material_override = _mat_or
		_cle.visible = false

## Les murs et les sols de ces corps-là.
func _decor() -> void:
	var s := StaticBody3D.new(); s.collision_layer = COUCHE; s.collision_mask = 0
	var pm := PhysicsMaterial.new(); pm.friction = 0.12; pm.bounce = 0.15; s.physics_material_override = pm
	add_child(s)
	var bo := func(a: Vector3, b: Vector3) -> void:
		var c := CollisionShape3D.new(); var f := BoxShape3D.new(); f.size = b - a; c.shape = f; c.position = (a + b) * 0.5; s.add_child(c)
	var W := Bowling
	bo.call(Vector3(W.X0 - 1, -1, W.ZFAUTE), Vector3(W.X1 + 1, W.H, W.Z1)); bo.call(Vector3(W.XA, -1, W.Z0), Vector3(W.X1 + 1, W.H, W.ZFAUTE)); bo.call(Vector3(W.X0 - 1, -1, W.Z0 - 1), Vector3(W.XA, 0.0, W.ZFAUTE))
	for i in 8: bo.call(Vector3(piste_x(i) - W.LARG * 0.5, -0.5, 33.55), Vector3(piste_x(i) + W.LARG * 0.5, W.HPISTE, W.ZFAUTE))
	for i in 9:
		var x := W.PX + W.PAS * i
		bo.call(Vector3(x - 0.24, -0.5, 32.4), Vector3(x + 0.24, 0.13, W.ZFAUTE)); bo.call(Vector3(x - 0.17, 0.0, 32.4), Vector3(x + 0.17, 1.2, 35.2))
	bo.call(Vector3(W.X0, -0.5, 32.0), Vector3(W.XA, 3.0, 32.6)); bo.call(Vector3(W.X0, 0.82, 33.0), Vector3(W.XA, 3.4, 35.3))
	bo.call(Vector3(W.X0 - 0.5, 0, W.Z0), Vector3(W.X0 + 0.12, 7, W.Z1)); bo.call(Vector3(W.XA - 0.12, 0, W.Z0), Vector3(W.XA + 0.12, 7, W.ZA)); bo.call(Vector3(W.X1 - 0.12, 0, W.Z0), Vector3(W.X1 + 0.5, 7, W.Z1)); bo.call(Vector3(W.X0, 0, 62.4), Vector3(W.XM, 1.2, 64.2)); bo.call(Vector3(W.XM, 0, 62.4), Vector3(W.X1, 7, 63.0))
	for i in 4:
		var x := W.PX + W.PAS * (1 + 2 * i)
		bo.call(Vector3(x - 0.34, 0, W.ZFAUTE), Vector3(x + 0.34, 0.6, 55.9)); bo.call(Vector3(x - 1.05, 0, 59.4), Vector3(x + 1.05, 0.8, 60.4))

func _place(i: int, k: int) -> Transform3D:
	return Transform3D(Basis(), Vector3(piste_x(i) + QUILLES[k][0], Bowling.HPISTE + 0.001, Bowling.ZQ + QUILLES[k][1]))

func _debout(r: RigidBody3D, i: int, k: int) -> bool:
	var a := _place(i, k).origin
	return r.visible and r.transform.basis.y.y > 0.85 and r.position.y > 0.05 and Vector2(r.position.x - a.x, r.position.z - a.z).length() < 0.16

## La machine : tout relever (neuf), ou seulement retirer celles qui sont tombées.
func _relever(i: int, neuf: bool) -> void:
	var l: Dictionary = P[i]
	for k in 10:
		var r: RigidBody3D = l.q[k]
		var ok := neuf or _debout(r, i, k)
		r.freeze = true
		r.linear_velocity = Vector3.ZERO; r.angular_velocity = Vector3.ZERO
		if ok: r.transform = _place(i, k)
		else: r.transform = _place(i, k).translated(Vector3(0, -3.0, 0))
		r.visible = ok
		r.collision_layer = MOBILE if ok else 0
	l.etat = 0; l.t = -1.0; l.compte = 0

func _liberer(i: int) -> void:
	for r in P[i].q:
		if r.visible and r.freeze: r.freeze = false; r.sleeping = false

func tombees(i: int) -> int:
	var n := 0
	for k in 10: if P[i].q[k].visible and not _debout(P[i].q[k], i, k): n += 1
	return n

# ------------------------------------------------------------------ les points (les vraies règles)
static func total(L: Array) -> int:
	var s := 0; var j := 0
	for f in 10:
		if j >= L.size(): break
		if L[j] == 10: s += 10 + (L[j + 1] if j + 1 < L.size() else 0) + (L[j + 2] if j + 2 < L.size() else 0); j += 1
		else:
			var b: int = L[j + 1] if j + 1 < L.size() else 0
			s += L[j] + b
			if L[j] + b == 10 and j + 2 < L.size(): s += L[j + 2]
			j += 2
	return s

## [carreau (0 à 9), quilles déjà tombées dans ce carreau, partie finie]
static func ou(L: Array) -> Array:
	var j := 0
	for f in 9:
		if j >= L.size(): return [f, 0, false]
		if L[j] == 10: j += 1; continue
		if j + 1 >= L.size(): return [f, L[j], false]
		j += 2
	var r := L.size() - j                                  # le dixième : trois lancers s'il est plein
	if r == 0: return [9, 0, false]
	var a: int = L[j]
	if r == 1: return [9, 0 if a == 10 else a, false]
	var b: int = L[j + 1]
	if r == 2 and (a == 10 or a + b == 10): return [9, b if a == 10 and b < 10 else 0, false]
	return [9, 0, true]

static func ecrit(L: Array) -> String:
	var s := ""; var j := 0
	for f in 10:
		if j >= L.size(): break
		if f == 9:
			var pl := 0
			while j < L.size():
				if L[j] + pl == 10 and pl > 0: s += "/"; pl = 0
				elif L[j] == 10: s += "X"
				else: s += "-" if L[j] == 0 else str(L[j]); pl += L[j]
				j += 1
			break
		if L[j] == 10: s += "X  "; j += 1; continue
		s += "-" if L[j] == 0 else str(L[j])
		if j + 1 < L.size(): s += "/" if L[j] + L[j + 1] == 10 else ("-" if L[j + 1] == 0 else str(L[j + 1]))
		s += "  "; j += 2
	return s

func _ecran(i: int) -> void:
	var L: Array = P[i].lancers
	_tab[i].text = "PISTE %d   %s" % [i + 1, "LIBRE" if L.is_empty() else "%s = %d" % [ecrit(L), total(L)]]
	if i == OR.x and L.is_empty(): _tab[i].text = "PISTE 7   EN PANNE (DEMANDER GÉGÉ)"

# ------------------------------------------------------------------ la boule
func prendre() -> void:
	tenue = randi() % 5; elan = 0.0; _charge = false
	Sfx.play("bow_prend", -4.0)
	B._dire("bow_boule")
	if _tuto <= 0.0: G.say("GARDEZ TIR POUR L'ÉLAN, LÂCHEZ POUR LANCER · GAUCHE / DROITE : L'EFFET", Color("#7fe8ff"))
	_tuto = 60.0

func reposer() -> void:
	tenue = -1; elan = 0.0; _charge = false

## Appelé par weapons.gd avant le tir : vrai tant qu'on a une boule dans les mains.
func tient(dt: float, I) -> bool:
	if tenue < 0: return false
	var J = G.player
	if J.reload > 0.0: J.reload = 0.0
	if not Bowling.dans(J.x, J.z, 6.0): reposer(); return false
	if I.fire_p: _charge = true
	if _charge:
		elan = minf(1.0, elan + dt / 1.0)
		if not I.fire: _lancer()
	return true

func _lancer() -> void:
	var J = G.player
	var fw := Vector3(-sin(J.yaw), 0, -cos(J.yaw))
	var v := lerpf(4.5, 11.5, G.smooth(elan))
	var p := Vector3(J.x, J.y, J.z) + fw * 0.75
	p.y = Rues.floor_y(p.x, p.z) + RB + 0.05
	# la main guide un peu : presque droit dans l'axe d'une piste, la boule prend l'axe
	var i := clampi(int((J.x - Bowling.PX) / Bowling.PAS), 0, 7)
	if J.z > 40.0 and J.z < 59.0 and fw.z < -0.985 and J.y < 1.0 and absf(J.x - piste_x(i)) < 0.62:
		p.x = lerpf(p.x, piste_x(i), 0.45); fw = Vector3(fw.x * 0.55, 0, fw.z).normalized()
	var vit := fw * v + Vector3(0, clampf(J.pitch, -0.2, 0.7) * v * 0.6, 0)
	lancer(p, vit, tenue, true)
	if G.reseau: G.reseau.bowling("boule", [p, vit, tenue])
	G.noise(p, 16.0, "pas")
	J.rumble(0.4, 0.3, 0.12)
	reposer()

func lancer(p: Vector3, v: Vector3, coul: int, a_moi := true) -> void:
	var r := RigidBody3D.new()
	r.mass = 6.4; r.continuous_cd = true; r.can_sleep = false
	r.collision_layer = MOBILE; r.collision_mask = COUCHE | MOBILE
	var pm := PhysicsMaterial.new(); pm.friction = 0.10; pm.bounce = 0.05; r.physics_material_override = pm
	r.linear_damp = 0.03; r.angular_damp = 0.05
	var c := CollisionShape3D.new(); var s := SphereShape3D.new(); s.radius = RB; c.shape = s; r.add_child(c)
	add_child(r)
	r.global_position = p; r.linear_velocity = v; r.angular_velocity = Vector3(v.z, 0, -v.x) / RB * 0.6
	var vis := Node3D.new(); add_child(vis)
	for m in _mesh("boule%d" % (coul + 1)):
		var mi := MeshInstance3D.new(); mi.mesh = m[0]; mi.transform = Transform3D(Basis(), Vector3(0, -RB, 0)) * m[1]; mi.layers = 1 | Quartiers.LAYER_OUT; vis.add_child(mi)
	vis.global_position = p
	var son := AudioStreamPlayer3D.new(); son.stream = Sfx.pick("bow_roule"); son.bus = "SFX"; son.unit_size = 5.0; son.max_distance = 45.0; vis.add_child(son); son.play()
	Sfx.play3d("bow_pose", p, -2.0)
	boules.append({"r": r, "vis": vis, "son": son, "t": 0.0, "piste": -1, "a": r.transform, "b": r.transform, "moi": a_moi, "n0": 0, "touche": {}, "choc": false, "rig": false, "v": v})

func _physics_process(_dt: float) -> void:
	for b in boules: b.a = b.b; b.b = b.r.transform

func tick(dt: float) -> void:
	if G.mode in ["pause", "title"]: return
	_tuto = maxf(0.0, _tuto - dt)
	for b in boules.duplicate(): _suivre(b, dt)
	for i in 8:
		var l: Dictionary = P[i]
		if l.t >= 0.0:
			l.t -= dt
			if l.t < 0.0: _finir(i)
		if l.tir >= 0.0:
			l.tir -= dt
			if l.tir < 0.0 and l.etat == 0 and l.boule == null: _relever(i, true); Sfx.play3d("bow_machine", Vector3(piste_x(i), 1.0, 35.0), -4.0)
	if not cle_sortie and not B.cle:
		var o: RigidBody3D = P[OR.x].q[OR.y]
		if o.visible and not o.freeze and not _debout(o, OR.x, OR.y): _sortir_cle()
	if _cle: _cle.visible = cle_sortie and not B.cle; _cle.rotation.y += dt * 0.0

func _sortir_cle() -> void:
	cle_sortie = true
	G.say("LA QUILLE DORÉE EST CREUSE · QUELQUE CHOSE ROULE AU RETOUR DE BOULES", Color("#ffd84a"))
	Sfx.play3d("bow_cle", Vector3(piste_x(OR.x), 0.6, 45.0), 0.0)
	B._dire("bow_cle")
	if G.reseau: G.reseau.bowling("doree", 0)

func _suivre(b: Dictionary, dt: float) -> void:
	var r: RigidBody3D = b.r
	b.t += dt
	b.vis.global_transform = (b.a as Transform3D).interpolate_with(b.b, Engine.get_physics_interpolation_fraction())
	var p := r.position; var v := r.linear_velocity; var vit := v.length()
	b.son.volume_db = linear_to_db(clampf(vit / 9.0, 0.001, 1.0)) if p.y < 0.5 and p.z > 34.5 else -60.0
	b.son.pitch_scale = clampf(0.7 + vit * 0.045, 0.6, 1.4)
	var i := clampi(int((p.x - Bowling.PX) / Bowling.PAS), 0, 7)
	var sur: bool = p.z < Bowling.ZFAUTE and p.x < Bowling.XA and p.y < 1.0
	if sur and b.piste < 0 and p.z < 51.0:
		b.piste = i
		var l: Dictionary = P[i]
		if l.boule == null and l.etat == 0: l.boule = b; l.etat = 1; b.n0 = tombees(i)
	# l'effet : la boule tourne un peu avec gauche / droite
	if sur and b.moi and absf(p.x - piste_x(i)) < Bowling.LARG * 0.5 and G.mode == "play": r.apply_central_force(Vector3(G.inp.mx * 9.5, 0, 0))
	if sur and not b.rig and absf(p.x - piste_x(i)) > Bowling.LARG * 0.5 + 0.02 and p.z > 36.0 and p.y < Bowling.HPISTE + RB:
		b.rig = true; Sfx.play3d("bow_rigole", p, -2.0)
	if sur and p.z < 37.6: _liberer(i)
	if not b.choc and b.piste >= 0 and p.z < Bowling.ZQ + 0.3 and tombees(b.piste) > b.n0:
		b.choc = true
		Sfx.play3d("bow_strike" if vit > 5.0 else "bow_quilles", Vector3(p.x, 0.6, 35.6), 3.0)
		G.noise(p, 26.0, "tir")
	if b.moi and vit > 2.4: _zombies(b, p, v)
	b.v = v
	var fini: bool = b.t > 12.0 or (b.t > 1.5 and vit < 0.12) or p.z < 33.4 or p.y < -0.6
	if fini:
		if b.piste >= 0 and P[b.piste].boule == b:
			P[b.piste].boule = null
			P[b.piste].t = 2.2 if p.z < 34.5 or tombees(b.piste) > 0 else 0.6
		r.queue_free(); b.vis.queue_free(); boules.erase(b)

func _zombies(b: Dictionary, p: Vector3, v: Vector3) -> void:
	for zb in G.zombies:
		if zb.dead or zb.state == "rise" or b.touche.has(zb): continue
		if Vector2(zb.x - p.x, zb.z - p.z).length() > 0.42 or absf(zb.position.y - p.y) > 0.8: continue
		b.touche[zb] = true
		var d := v.normalized()
		Sfx.play3d("bow_os", p, 4.0); G.fx.blood_burst(Vector3(zb.x, zb.position.y + 0.5, zb.z), 30, 1.3)
		zb.push_v = d * 5.0 + Vector3(0, 2.6, 0); zb.push_pt = Vector3(zb.x, zb.position.y + 0.4, zb.z)
		G.weapons.damage_zombie(zb, 420.0 + 60.0 * v.length(), false, "boule", Vector3(zb.x, zb.position.y + 0.5, zb.z))
		if zb.dead: zb.fling(d.x * 6.0, 4.0, d.z * 6.0)
		b.r.linear_velocity = v * 0.86
		if b.touche.size() == 1: B._dire("bow_zombie")
		if b.touche.size() == 3: G.say("SPLIT DE ZOMBIES !", Color("#ff5ad0"))

## Fin du lancer : on compte, la machine passe.
func _finir(i: int) -> void:
	var l: Dictionary = P[i]
	var n := tombees(i)
	var ou_ := ou(l.lancers)
	if ou_[2]: l.lancers.clear(); ou_ = [0, 0, false]
	var deja: int = ou_[1]
	n = mini(n, 10 - deja)
	l.lancers.append(n)
	var pres: bool = Bowling.dans(G.player.x, G.player.z)
	var plein: bool = deja + n == 10
	if pres:
		if n == 10: G.say("STRIKE !", Color("#ffd84a")); Sfx.play("bow_fete", -2.0); G.voix.dire("bow_strike"); B.danse = maxf(B.danse, 4.0)
		elif plein: G.say("SPARE !", Color("#7fe8ff")); Sfx.play("bow_fete", -6.0); G.voix.dire("bow_spare")
		elif n == 0: G.say("GOUTTIÈRE", Color("#ff8a5a")); G.voix.dire("bow_rigole")
		else: G.say("%d QUILLE%s" % [n, "S" if n > 1 else ""], Color.WHITE)
	var fin: bool = ou(l.lancers)[2]
	if fin and pres: G.say("PARTIE FINIE · PISTE %d · %d POINTS" % [i + 1, total(l.lancers)], Color("#ffd84a"))
	Sfx.play3d("bow_machine", Vector3(piste_x(i), 1.0, 35.0), -4.0)
	_relever(i, plein or ou(l.lancers)[1] == 0)
	_ecran(i)

## Une balle dans les quilles (weapons.gd) : o + d·t.
func balle(o: Vector3, d: Vector3, mx: float) -> void:
	if d.z >= 0.0 or not Bowling.dans(o.x, o.z) or o.y > 7.0: return
	for i in 8:
		var c := Vector3(piste_x(i), 0.3, 34.6)
		if (c - o).cross(d).length() > 1.0: continue
		for r in P[i].q:
			if not r.visible: continue
			var m: Vector3 = r.global_transform * Vector3(0, 0.17, 0)
			var t := (m - o).dot(d)
			if t < 0.0 or t > mx + 0.6: continue
			var q := o + d * t
			if Vector2(q.x - m.x, q.z - m.z).length() > 0.07 or absf(q.y - m.y) > 0.2: continue
			_liberer(i)
			r.apply_impulse(d * 2.6, q - r.global_position)
			Sfx.play3d("bow_quilles", m, -4.0)
			if P[i].etat == 0: P[i].tir = 4.0
			B._dire("bow_triche")
			return

func interact(p: Vector2, k: String) -> Variant:
	if G.player.y > 1.0: return null
	if cle_sortie and not B.cle and p.distance_to(Vector2(piste_x(7) - 1.0, 55.0)) < 1.6:
		return {"text": func(): return k + "  Prendre la petite clé dans la quille dorée", "use": prendre_cle}
	var i := clampi(int((p.x - Bowling.PX) / (2.0 * Bowling.PAS)), 0, 3)
	var x := Bowling.PX + Bowling.PAS * (1 + 2 * i)
	if p.distance_to(Vector2(x, clampf(p.y, 54.3, 55.8))) > 1.15: return null
	if tenue >= 0: return {"text": func(): return k + "  Reposer la boule", "use": reposer}
	return {"text": func(): return k + "  Prendre une boule", "use": prendre}

func prendre_cle(partage := true) -> void:
	B.cle = true; cle_sortie = true
	Sfx.play("bow_cle", -2.0)
	G.say("PETITE CLÉ DE BIBLIOTHÈQUE · « BUREAU, DERRIÈRE LES LIVRES »", Color("#ffd84a"))
	if partage and G.reseau: G.reseau.bowling("cle", 0)

func reset() -> void:
	reposer(); cle_sortie = false
	for b in boules: b.r.queue_free(); b.vis.queue_free()
	boules.clear()
	for i in 8: P[i].lancers.clear(); P[i].boule = null; P[i].tir = -1.0; _relever(i, true); _ecran(i)

func state() -> Dictionary: return {"cle_sortie": cle_sortie, "scores": P.map(func(l): return l.lancers.duplicate())}
func restore(d: Dictionary) -> void:
	cle_sortie = d.get("cle_sortie", false)
	var s: Array = d.get("scores", [])
	for i in s.size(): P[i].lancers = s[i].map(func(v): return int(v)); _ecran(i)
