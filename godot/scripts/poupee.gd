class_name Poupee
extends RefCounted
## La chute des corps : une poupée par points (« Verlet ») posée sur le squelette du zombie qui vient de mourir.
## 19 points (bassin, ventre, buste, cou, tête, bras, avant-bras, mains, cuisses, jambes, pieds, orteils), un buste
## rigide, des genoux qui ne plient que vers l'avant, des coudes qui ne cassent pas à l'envers. Le sol, le dessus des
## meubles et les murs de la grille (Grid) comptent. À chaque pas, les os du modèle sont tournés pour suivre les points
## (rotations relatives à la pose au moment de la mort : les doigts, les épaules et le dos suivent leurs parents).
## Quand plus rien ne bouge, la poupée s'endort : plus aucun calcul, le corps reste posé.

# noms des os cherchés (squelette du soldat recalé sur tous les zombies, avec ou sans « mixamorig_ » devant)
const BONES := ["Hips", "Spine1", "Spine3|Spine2", "Neck", "Head",
	"LeftArm", "LeftForeArm", "LeftHand", "RightArm", "RightForeArm", "RightHand",
	"LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToeBase", "RightUpLeg", "RightLeg", "RightFoot", "RightToeBase"]
const HIP := 0
const SPN := 1
const CHS := 2
const NCK := 3
const HED := 4
const AL := 5
const FL := 6
const HL := 7
const AR := 8
const FR := 9
const HR := 10
const TL := 11
const KL := 12
const PL := 13
const OL := 14
const TR := 15
const KR := 16
const PR := 17
const OR_ := 18
const TORSO := [HIP, SPN, CHS, NCK, AL, AR, TL, TR]
# os tournés : [point de l'os, point visé, os de référence (-1 = le buste)]
const DRIVE := [[NCK, HED, -1], [AL, FL, -1], [FL, HL, AL], [AR, FR, -1], [FR, HR, AR],
	[TL, KL, -1], [KL, PL, TL], [PL, OL, KL], [TR, KR, -1], [KR, PR, TR], [PR, OR_, KR]]
const GRAV := 11.0
const STEP := 1.0 / 60.0

var zb: Node3D
var sk: Skeleton3D
var bone := PackedInt32Array()          # os du squelette de chaque point
var pos := PackedVector3Array()         # positions (monde)
var old := PackedVector3Array()         # positions au pas d'avant (la vitesse, c'est l'écart)
var rad := PackedFloat32Array()
var la := PackedInt32Array()            # liens : points a, b ; longueur mini, maxi
var lb := PackedInt32Array()
var lmin := PackedFloat32Array()
var lmax := PackedFloat32Array()
var sc := 1.0                           # taille du zombie (le Colosse : ×2,2)
var fsign := 1.0                        # sens de « devant » pour le buste
var acc := 0.0
var awake := true
var calm := 0                           # pas de suite presque immobiles
var life := 0.0
var iters := 6
var step := STEP
var ground_fn := Callable()             # la horde : hauteur du terrain hors de la grille
# pose de départ (espace du squelette)
var g0 := {}                            # os → Transform3D global au moment de la mort
var a0 := {}                            # os tourné → direction de départ (point → point visé)
var f0 := Basis()                       # repère du buste au départ
var par := {}                           # os tourné → [os parent, os tourné ancêtre ou -1 (buste), -2 = aucun]
var root_g := Transform3D()             # pose globale du parent du bassin (fixe)
# rampant (étape 11) : le buste est posé à plat et suit le zombie, les mains tirent tour à tour, le reste traîne
var crawl := false
var c_off := {}                         # point du buste → décalage dans le repère du zombie (allongé)
var c_ph := 0.0
var c_plant := [Vector3.ZERO, Vector3.ZERO]
var c_down := [false, false]
var c_neck := 0.2

## La poupée d'un zombie mort, ou null si son squelette n'a pas les os qu'il faut (repli : l'ancienne chute).
static func make(z: Node3D, s: Skeleton3D, push: Vector3, pt: Vector3, gfn := Callable()) -> Poupee:
	var p := Poupee.new()
	return p if p._init_doll(z, s, push, pt, gfn) else null

static func _find(s: Skeleton3D, want: String) -> int:
	for w in want.split("|"):
		var rx := RegEx.create_from_string("(^|_)" + w + "(_\\d+)?$")
		for b in s.get_bone_count():
			if rx.search(s.get_bone_name(b)) != null: return b
	return -1

func _init_doll(z: Node3D, s: Skeleton3D, push: Vector3, pt: Vector3, gfn: Callable) -> bool:
	zb = z; sk = s; ground_fn = gfn
	for nm in BONES:
		var b := _find(sk, nm)
		if b < 0: return false
		bone.append(b)
	sc = z.scale.x
	var lite: bool = int(G.settings.quality) == 0
	iters = 4 if lite else 6
	step = 1.0 / 45.0 if lite else STEP
	var X := sk.global_transform
	for i in bone.size():
		g0[bone[i]] = sk.get_bone_global_pose(bone[i])
		pos.append(X * g0[bone[i]].origin)
		rad.append((0.12 if i in [HIP, CHS] else (0.11 if i == HED else (0.05 if i in [HL, HR] else (0.04 if i in [OL, OR_] else 0.08)))) * sc)
	# la pose de départ, dans l'espace du squelette
	var Xi := X.affine_inverse()
	var ps := PackedVector3Array()
	for p in pos: ps.append(Xi * p)
	f0 = _frame(ps)
	for d in DRIVE:
		a0[bone[d[0]]] = (ps[d[1]] - ps[d[0]]).normalized()
	# parent de chaque os tourné et l'os tourné le plus proche au-dessus (ses enfants non tournés le suivent tels quels)
	var driven := {bone[HIP]: -1}
	for d in DRIVE: driven[bone[d[0]]] = bone[d[0]]
	for b in driven.keys() + [bone[HIP]]:
		var pa := sk.get_bone_parent(b)
		var up := pa
		while up >= 0 and not driven.has(up): up = sk.get_bone_parent(up)
		par[b] = [pa, -2 if up < 0 else up]
		if pa >= 0 and not g0.has(pa): g0[pa] = sk.get_bone_global_pose(pa)
	var hp: int = sk.get_bone_parent(bone[HIP])
	root_g = sk.get_bone_global_pose(hp) if hp >= 0 else Transform3D()
	# liens : buste rigide (toutes les paires), membres de longueur fixe, angles bornés par des liens souples
	for i in TORSO.size():
		for j in range(i + 1, TORSO.size()):
			_link(TORSO[i], TORSO[j], 1.0, 1.0)
	_link(NCK, HED, 1.0, 1.0); _link(CHS, HED, 0.82, 1.03); _link(AL, HED, 0.8, 1.12); _link(AR, HED, 0.8, 1.12)
	for a in [[AL, FL, HL], [AR, FR, HR]]:
		_link(a[0], a[1], 1.0, 1.0); _link(a[1], a[2], 1.0, 1.0); _link(a[0], a[2], 0.35, 1.0)
	for l in [[TL, KL, PL, OL], [TR, KR, PR, OR_]]:
		_link(l[0], l[1], 1.0, 1.0); _link(l[1], l[2], 1.0, 1.0); _link(l[2], l[3], 1.0, 1.0)
		_link(l[1], l[3], 1.0, 1.0); _link(l[0], l[2], 0.42, 1.0)
	# devant : là où le zombie regarde
	var fw := Vector3(sin(z.rotation.y), 0.0, cos(z.rotation.y))
	fsign = 1.0 if _fwd_raw().dot(fw) >= 0.0 else -1.0
	# vitesse de départ : son pas, plus la poussée du coup (plus forte près de l'endroit touché), un peu au hasard
	var base := Vector3(z.get("vx"), 0.0, z.get("vz")) * 0.8
	for i in pos.size():
		var w := clampf(1.15 - pos[i].distance_to(pt) / (0.9 * sc), 0.25, 1.0) if pt != Vector3.ZERO else 0.6
		var v := base + push * w
		if i in [CHS, NCK, HED]: v += push * 0.25 + Vector3(randf_range(-0.3, 0.3), 0.0, randf_range(-0.3, 0.3))
		if i in [KL, KR]: v -= push * 0.15            # les jambes partent un peu en sens inverse : il bascule
		old.append(pos[i] - v * step)
	return true

## Le zombie se met à ramper : le buste debout est couché vers l'avant (78°), dans le repère du zombie.
func start_crawl() -> void:
	crawl = true; awake = true
	var B := Basis(Vector3.UP, float(zb.get("yaw")))
	var Bi := B.inverse()
	var hip := pos[HIP]
	var ang := deg_to_rad(78.0)
	for i in TORSO:
		var l := Bi * (pos[i] - hip)
		c_off[i] = Vector3(l.x, l.y * cos(ang) - l.z * sin(ang), l.y * sin(ang) + l.z * cos(ang))
	c_neck = pos[NCK].distance_to(pos[HED])
	_crawl_drive(step)
	for i in pos.size(): old[i] = pos[i]

func _ground(x: float, z: float) -> float:
	if ground_fn.is_valid(): return ground_fn.call(x, z)
	var h := _height(x, z)
	return h if h < 0.3 else 0.0

func _crawl_base() -> Array:
	var yaw: float = zb.get("yaw")
	var sway := sin(c_ph * TAU) * 0.09
	var B := Basis(Vector3.UP, yaw + sway)
	var x: float = zb.get("x")
	var z: float = zb.get("z")
	var fw := Vector3(sin(yaw), 0.0, cos(yaw))
	var base := Vector3(x, _ground(x, z) + 0.16 * sc + absf(sin(c_ph * TAU)) * 0.03 * sc, z) - fw * 0.3 * sc
	return [B, base, fw]

## Buste posé (cinématique) ; mains : l'une avance en arc et se pose devant l'épaule, l'autre reste plantée.
func _crawl_drive(h: float) -> void:
	var v := Vector2(float(zb.get("vx")), float(zb.get("vz"))).length()
	c_ph += h * (v + 0.15) / (0.9 * sc)
	var r := _crawl_base()
	var B: Basis = r[0]
	var base: Vector3 = r[1]
	var fw: Vector3 = r[2]
	for i in TORSO:
		pos[i] = base + B * c_off[i]
	for k in 2:
		var hi := HL if k == 0 else HR
		var sh := AL if k == 0 else AR
		var u := fposmod(c_ph + k * 0.5, 1.0)
		if u < 0.42:
			var s2 := u / 0.42
			var tgt := pos[sh] + fw * 0.46 * sc
			tgt.y = _ground(tgt.x, tgt.z) + rad[hi] + sin(PI * s2) * 0.2 * sc
			pos[hi] = pos[hi].lerp(tgt, 0.3)
			c_down[k] = false
		else:
			if not c_down[k]:
				c_down[k] = true
				c_plant[k] = Vector3(pos[hi].x, _ground(pos[hi].x, pos[hi].z) + rad[hi], pos[hi].z)
	# la tête se relève vers l'avant (il regarde où il va)
	var ht := pos[NCK] + (fw * 0.75 + Vector3.UP * 0.66).normalized() * c_neck
	pos[HED] = pos[HED].lerp(ht, 0.5)
	_crawl_pin()

func _crawl_pin() -> void:
	var r := _crawl_base()
	for i in TORSO:
		var p: Vector3 = r[1] + r[0] * c_off[i]
		pos[i] = p; old[i] = p
	for k in 2:
		if c_down[k]:
			var hi := HL if k == 0 else HR
			pos[hi] = c_plant[k]; old[hi] = c_plant[k]

func _link(a: int, b: int, kmin: float, kmax: float) -> void:
	var L := pos[a].distance_to(pos[b])
	la.append(a); lb.append(b); lmin.append(L * kmin); lmax.append(L * kmax)

## Repère du buste : y = bassin → buste, x = de l'épaule droite à la gauche (et de la hanche droite à la gauche).
func _frame(p: PackedVector3Array) -> Basis:
	var y := (p[CHS] - p[HIP]).normalized()
	var s := (p[AL] - p[AR]) + (p[TL] - p[TR])
	var x := (s - y * s.dot(y)).normalized()
	return Basis(x, y, x.cross(y))

func _fwd_raw() -> Vector3:
	var y := pos[CHS] - pos[HIP]
	var s := (pos[AL] - pos[AR]) + (pos[TL] - pos[TR])
	return s.cross(y).normalized()

## Souffle, impulsion : on lance le corps (vitesse ajoutée à tous les points).
func impulse(v: Vector3) -> void:
	for i in pos.size():
		old[i] -= v * step * randf_range(0.85, 1.1)
	awake = true; calm = 0; life = minf(life, 2.0)

func sleep() -> void:
	if awake:
		awake = false
		_pose()

static var cost_us := 0                 # temps de calcul cumulé (essais)

func tick(dt: float) -> void:
	if not awake: return
	var t0 := Time.get_ticks_usec()
	life += dt
	acc += minf(dt, 0.1)
	var n := 0
	while acc >= step and n < 3:
		acc -= step; n += 1
		_step(step)
	if n == 0:
		cost_us += Time.get_ticks_usec() - t0
		return
	if crawl:
		_pose()
		cost_us += Time.get_ticks_usec() - t0
		return
	# le nœud du zombie suit le bassin (boîte de visibilité, position pour le reste du jeu)
	zb.set("x", pos[HIP].x); zb.set("z", pos[HIP].z)
	zb.position = Vector3(pos[HIP].x, zb.position.y, pos[HIP].z)
	_pose()
	if calm > 40 or life > 8.0: awake = false
	cost_us += Time.get_ticks_usec() - t0

func _step(h: float) -> void:
	var g := Vector3(0.0, -GRAV * h * h, 0.0)
	var mv := 0.0
	for i in pos.size():
		var p := pos[i]
		var v := (p - old[i]) * 0.992
		old[i] = p
		pos[i] = p + v + g
		mv = maxf(mv, v.length_squared())
	if crawl: _crawl_drive(h)
	var fwd := _fwd_raw() * fsign
	var half := int(iters / 2.0)
	for it in iters:
		for k in la.size():
			var a := la[k]
			var b := lb[k]
			var d := pos[b] - pos[a]
			var L := d.length()
			if L < 1e-6: continue
			var want := clampf(L, lmin[k], lmax[k])
			if want == L: continue
			var c := d * ((L - want) / L * 0.5)
			pos[a] += c; pos[b] -= c
		_hinge(TL, KL, PL, fwd, 0.04 * sc)
		_hinge(TR, KR, PR, fwd, 0.04 * sc)
		_hinge(AL, FL, HL, -fwd, -0.03 * sc)
		_hinge(AR, FR, HR, -fwd, -0.03 * sc)
		if it == half or it == iters - 1:
			for i in pos.size(): _collide(i)
		if crawl: _crawl_pin()
	calm = calm + 1 if mv < pow(0.0016 * sc, 2) else 0

## Genou (ou coude) : le point du milieu reste du bon côté de la droite haut → bas (côté « dir »).
func _hinge(a: int, m: int, b: int, dir: Vector3, want: float) -> void:
	var ax := pos[b] - pos[a]
	var L := ax.length()
	if L < 1e-5: return
	ax /= L
	var f := dir - ax * dir.dot(ax)
	if f.length_squared() < 1e-6: return
	f = f.normalized()
	var d := (pos[m] - (pos[a] + pos[b]) * 0.5).dot(f)
	if d >= want: return
	var c := f * (want - d)
	pos[m] += c * 0.7; pos[a] -= c * 0.15; pos[b] -= c * 0.15

func _height(x: float, z: float) -> float:
	var c := Grid.cell_at(x, z)
	return Grid.WALL if c < 0 else Grid.solid[c]

## Sol, dessus des meubles, murs (cases de 1 m de la grille). Au sol, le point frotte.
func _collide(i: int) -> void:
	var p := pos[i]
	var o := old[i]
	var r := rad[i]
	var fl := 0.0
	if ground_fn.is_valid():
		fl = ground_fn.call(p.x, p.z)
	else:
		var bs := Relief.h(p.x, p.z)
		var h := _height(p.x, p.z)
		if h < 0.3: fl = h
		elif h < Grid.WALL and o.y - r >= bs + h - 0.25: fl = h          # sur le meuble
		elif _height(o.x, o.z) < h:
			p.x = o.x; p.z = o.z                                   # dans un mur ou contre un meuble : il revient
			var h2 := _height(p.x, p.z)
			fl = h2 if h2 < 0.3 else 0.0
		fl += bs
		# les côtés : le point (avec son rayon) ne rentre pas dans une case plus haute que lui
		for k in 4:
			var dx := r if k == 0 else (-r if k == 1 else 0.0)
			var dz := r if k == 2 else (-r if k == 3 else 0.0)
			var hh := _height(p.x + dx, p.z + dz)
			if hh < 0.3 or hh + bs <= p.y - r * 0.7: continue
			if k == 0: p.x = floorf(p.x + r - Grid.OX) + Grid.OX - r - 0.001
			elif k == 1: p.x = floorf(p.x - r - Grid.OX) + Grid.OX + 1.0 + r + 0.001
			elif k == 2: p.z = floorf(p.z + r - Grid.OZ) + Grid.OZ - r - 0.001
			else: p.z = floorf(p.z - r - Grid.OZ) + Grid.OZ + 1.0 + r + 0.001
	if p.y < fl + r:
		p.y = fl + r
		o.x += (p.x - o.x) * 0.3
		o.z += (p.z - o.z) * 0.3
		if o.y < p.y - 0.25: o.y = p.y          # pas de rebond fou
	pos[i] = p
	old[i] = o

## Les os suivent les points : rotations relatives à la pose de départ (espace du squelette).
func _pose() -> void:
	var Xi := sk.global_transform.affine_inverse()
	var ps := PackedVector3Array()
	for p in pos: ps.append(Xi * p)
	var D := {}                     # os tourné → rotation depuis la mort
	var Dt := Quaternion((_frame(ps) * f0.transposed()).orthonormalized())
	D[-1] = Dt
	var hb := bone[HIP]
	D[hb] = Dt
	# le bassin : position et rotation
	var hg := Transform3D(Basis(Dt) * g0[hb].basis, ps[HIP])
	var hl := root_g.affine_inverse() * hg
	sk.set_bone_pose_position(hb, hl.origin)
	sk.set_bone_pose_rotation(hb, hl.basis.get_rotation_quaternion())
	for d in DRIVE:
		var b: int = bone[d[0]]
		var ref: Quaternion = D[-1 if d[2] < 0 else bone[d[2]]]
		var a := (ps[d[1]] - ps[d[0]]).normalized()
		var from: Vector3 = ref * a0[b]
		var q := Quaternion(from, a) * ref if from.dot(a) > -0.999 else ref
		D[b] = q
		# rotation locale = (pose actuelle du parent)⁻¹ × pose voulue
		var pa: Array = par[b]
		var pq: Quaternion = D[pa[1]] if D.has(pa[1]) else (Dt if pa[1] == -1 else Quaternion())
		var pgb: Basis = Basis(pq) * g0[pa[0]].basis
		var want: Basis = Basis(q) * g0[b].basis
		sk.set_bone_pose_rotation(b, (pgb.inverse() * want).get_rotation_quaternion())
