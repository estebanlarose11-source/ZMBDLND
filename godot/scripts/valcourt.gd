class_name Valcourt extends Maisons
## R2 e : la maison de la docteure Valcourt (campagne.gd, quête 1), refaite comme les maisons de la ville (R2 c) :
## murs de planches percés (embrasures sur toute l'épaisseur), plâtre sale dedans, cloison du bureau, toit d'ardoises à
## deux pans avec débords, rives, gouttières et cheminée ; fenêtres condamnées (cadre du kit, vitre cassée, planches
## clouées dehors), porte d'entrée à deux battants (l'un pend, l'autre est enfoncé par terre), passage du bureau au battant
## enfoncé ; chambranles, plinthes et moulures du kit. Mêmes cases que l'ancienne (Campagne.HOUSE) : la grille,
## les quêtes et les objets ne changent pas.

const X0 := 61.0
const X1 := 75.0
const Z0 := 59.0
const Z1 := 70.0
const H := 3.0
const DOOR := [67.0, 69.0]           # porte d'entrée (x), mur côté rue (z = 70)
const PZ := 64.3                     # cloison du bureau : de PZ à PZ + 0.4
const PDOOR := [71.0, 73.0]
## fenêtres : [mur (0 nord, 1 est, 2 sud, 3 ouest), centre le long du mur]
const WINS := [[2, 63.6], [2, 72.0], [0, 66.0], [1, 62.0], [3, 66.5]]
const WW := 1.2
const SILL := 0.98
const WH := 1.15

var siding: Material
var plaster: Material

var _beams := []

func build_house(level: Node3D, g: Node3D) -> void:
	L = level
	rng.seed = 1414
	siding = Mat.of("campagne_siding")
	plaster = Mat.of("campagne_plaster")
	glass_mat = ShaderMaterial.new()
	glass_mat.shader = load("res://shaders/vitre.gdshader")
	glass_mat.set_shader_parameter("noise_tex", L.NOISE)
	_st = {}
	kb = Kit.Batch.new()
	_gutter = []
	_pipe = []
	_beams = []
	var o0 := Vector2(X0 + 0.25, Z0 + 0.25)          # faces du dehors
	var o1 := Vector2(X1 - 0.25, Z1 - 0.25)
	var i0 := Vector2(X0 + 0.76, Z0 + 0.76)          # faces du dedans
	var i1 := Vector2(X1 - 0.76, Z1 - 0.76)
	var thick := 0.51
	var white := Color.WHITE
	# les quatre murs : [a, b, normale] dehors, et les mêmes dedans
	var outs := [[Vector2(o1.x, o0.y), Vector2(o0.x, o0.y), Vector3(0, 0, -1)], [Vector2(o1.x, o1.y), Vector2(o1.x, o0.y), Vector3(1, 0, 0)],
		[Vector2(o0.x, o1.y), Vector2(o1.x, o1.y), Vector3(0, 0, 1)], [Vector2(o0.x, o0.y), Vector2(o0.x, o1.y), Vector3(-1, 0, 0)]]
	var ins := [[Vector2(i0.x, i0.y), Vector2(i1.x, i0.y), Vector3(0, 0, 1)], [Vector2(i1.x, i0.y), Vector2(i1.x, i1.y), Vector3(-1, 0, 0)],
		[Vector2(i1.x, i1.y), Vector2(i0.x, i1.y), Vector3(0, 0, -1)], [Vector2(i0.x, i1.y), Vector2(i0.x, i0.y), Vector3(1, 0, 0)]]
	for side in 4:
		var hw := _holes(side)           # [[x ou z du monde, demi-largeur, bas, haut, porte ?], …]
		var oa: Vector2 = outs[side][0]
		var ob: Vector2 = outs[side][1]
		var on: Vector3 = outs[side][2]
		reveal_d = thick
		wall(siding, oa, ob, 0.0, H, on, _to_u(hw, oa, ob), white, siding)
		var ia: Vector2 = ins[side][0]
		var ib: Vector2 = ins[side][1]
		var inn: Vector3 = ins[side][2]
		reveal_d = 0.0
		wall(plaster, ia, ib, 0.0, H - 0.05, inn, _to_u(hw, ia, ib), white)
		_trim(ia, ib, inn, _to_u(hw, ia, ib), H - 0.05)
		for h in hw:
			if h[4]:
				_jambs(oa, ob, on, _to_u([h], oa, ob)[0])
				continue
			_win(oa, ob, on, h)
	# la cloison du bureau (deux faces, passage de 2 m)
	var ph := [[(PDOOR[0] + PDOOR[1]) * 0.5, (PDOOR[1] - PDOOR[0]) * 0.5, 0.0, 2.2, true]]
	var pa := Vector2(i0.x, PZ + 0.4)
	var pb := Vector2(i1.x, PZ + 0.4)
	reveal_d = 0.4
	wall(plaster, pa, pb, 0.0, H - 0.05, Vector3(0, 0, 1), _to_u(ph, pa, pb), white)
	_trim(pa, pb, Vector3(0, 0, 1), _to_u(ph, pa, pb), H - 0.05)
	var qa := Vector2(i1.x, PZ)
	var qb := Vector2(i0.x, PZ)
	reveal_d = 0.0
	wall(plaster, qa, qb, 0.0, H - 0.05, Vector3(0, 0, -1), _to_u(ph, qa, qb), white)
	_trim(qa, qb, Vector3(0, 0, -1), _to_u(ph, qa, qb), H - 0.05)
	# un battant du passage, ouvert vers le séjour ; l'entrée : un battant qui pend de travers sur un gond, l'autre
	# enfoncé à plat dans l'entrée
	# étape 22 : le battant du passage a été enfoncé depuis le bureau, il est couché à plat dans le séjour (recit.gd met
	# les échardes et le sang autour)
	var pdir := Vector3(0.12, 0, 1).normalized()
	var pflat := Basis(pdir.cross(Vector3.DOWN).normalized(), pdir, Vector3.UP)
	if pflat.determinant() < 0.0: pflat = Basis(-pflat.x, pflat.y, pflat.z)
	kb.add("porte", Transform3D(pflat.scaled(Vector3(0.98 / 0.9, 2.15 / 2.1, 1)), Vector3(PDOOR[0] + 0.85, 0.05, PZ + 0.5)), {"peinture": Mat.of("kit_peinture_sale")})
	_leaf(Vector3(DOOR[0] + 0.08, 0.03, Z1 - 0.78), Vector3(-0.12, 0, -0.99), 1.0, 2.2, -0.1, siding)
	var dir := Vector3(0.35, 0, -1).normalized()
	var flat := Basis(dir.cross(Vector3.DOWN).normalized(), dir, Vector3.UP)
	if flat.determinant() < 0.0: flat = Basis(-flat.x, flat.y, flat.z)
	kb.add("porte", Transform3D(flat.scaled(Vector3(1.0 / 0.9, 2.2 / 2.1, 1)), Vector3(67.25, 0.05, 68.75)), {"peinture": siding})
	# sol, plafond
	var fm := Mat.of("campagne_floor")
	quad(fm, [Vector3(i0.x, 0.0, i1.y), Vector3(i1.x, 0.0, i1.y), Vector3(i1.x, 0.0, i0.y), Vector3(i0.x, 0.0, i0.y)],
		[Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], Vector3.UP, [white, white, white, white])
	quad(plaster, [Vector3(o0.x, H - 0.05, o0.y), Vector3(o1.x, H - 0.05, o0.y), Vector3(o1.x, H - 0.05, o1.y), Vector3(o0.x, H - 0.05, o1.y)],
		[Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], Vector3.DOWN, [white, white, white, white])
	# toit d'ardoises (deux pans le long de x, pignons à l'est et à l'ouest), gouttières, cheminée
	_roof([o0.x, o0.y, o1.x, o1.y], H, Mat.of("maison_ardoise"), Color(0.82, 0.82, 0.82), white, siding, true)
	# planches d'angle et soubassement de béton
	var bm := Mat.of("maison_soubassement")
	for c: Vector2 in [o0, Vector2(o1.x, o0.y), o1, Vector2(o0.x, o1.y)]:
		slab(siding, Vector3(c.x, H * 0.5, c.y), Vector3(0.09, H * 0.5, 0.09), Basis(), white)
	for side in 4:
		var oa: Vector2 = outs[side][0]
		var ob: Vector2 = outs[side][1]
		var on: Vector3 = outs[side][2]
		for seg in _runs(_to_u(_holes(side), oa, ob), oa.distance_to(ob), 0.3):
			var d := (ob - oa).normalized()
			var p0: Vector2 = oa + d * float(seg[0])
			var p1: Vector2 = oa + d * float(seg[1])
			var mid: Vector2 = (p0 + p1) * 0.5
			slab(bm, Vector3(mid.x, 0.12, mid.y) + on * 0.03, Vector3((seg[1] - seg[0]) * 0.5, 0.14, 0.03), Basis(Vector3(d.x, 0, d.y), Vector3.UP, on), white)
	# seuil de béton devant l'entrée
	slab(Mat.of("maison_perron"), Vector3((DOOR[0] + DOOR[1]) * 0.5, 0.05, Z1 - 0.05), Vector3(1.25, 0.05, 0.35), Basis(), white)
	# tout en un maillage par matière
	var am := ArrayMesh.new()
	for m in _st:
		var st: SurfaceTool = _st[m]
		st.generate_tangents()
		st.commit(am)
		am.surface_set_material(am.get_surface_count() - 1, m)
	var mi := MeshInstance3D.new()
	mi.name = "Murs"
	mi.mesh = am
	g.add_child(mi)
	kb.commit(g, "Kit")
	_pieces(g)
	for b in _beams:
		Rayons.beam(g, b[0], b[1], b[2], 0.07, 3.6, Color(0.96, 0.9, 0.8), 0.45)

## Les ouvertures d'un mur (0 nord, 1 est, 2 sud, 3 ouest) : [coordonnée du centre le long du mur, demi-largeur, bas, haut, porte].
func _holes(side: int) -> Array:
	var out := []
	for w in WINS:
		if w[0] == side: out.append([float(w[1]), WW * 0.5, SILL, SILL + WH, false])
	if side == 2:
		out.append([(DOOR[0] + DOOR[1]) * 0.5, (DOOR[1] - DOOR[0]) * 0.5, 0.0, 2.25, true])
	return out

## Les mêmes en coordonnées du mur (u depuis a) : [u0, u1, v0, v1].
func _to_u(hs: Array, a: Vector2, b: Vector2) -> Array:
	var d := (b - a).normalized()
	var out := []
	for h in hs:
		var c: float = h[0]
		var p := Vector2(c, a.y) if absf(d.x) > 0.5 else Vector2(a.x, c)
		var u := (p - a).dot(d)
		out.append([u - h[1], u + h[1], h[2], h[3]])
	return out

## Les morceaux d'un mur de longueur Lw sans les ouvertures qui descendent sous « below ».
func _runs(holes: Array, Lw: float, below: float) -> Array:
	var runs := [[0.0, Lw]]
	for h in holes:
		if h[2] > below: continue
		var nxt := []
		for r in runs:
			if h[1] <= r[0] or h[0] >= r[1]: nxt.append(r); continue
			if h[0] - r[0] > 0.05: nxt.append([r[0], h[0]])
			if r[1] - h[1] > 0.05: nxt.append([h[1], r[1]])
		runs = nxt
	return runs

## Plinthe au pied, moulure en haut d'un mur du dedans ; chambranles autour des portes.
func _trim(a: Vector2, b: Vector2, n: Vector3, holes: Array, top: float) -> void:
	var d := (b - a).normalized()
	var A := Vector3(a.x, 0, a.y)
	var t3 := Vector3(d.x, 0, d.y)
	var pk := {"peinture": Mat.of("kit_peinture_sale")}
	for r in _runs(holes, a.distance_to(b), 0.1):
		kb.run("plinthe", A + t3 * r[0], A + t3 * r[1], n, pk)
	kb.run("moulure", A + t3 * 0.0 + Vector3(0, top - 0.07, 0), A + t3 * a.distance_to(b) + Vector3(0, top - 0.07, 0), n, pk)
	for h in holes:
		if h[2] < 0.1:
			_jambs(a, b, n, h)

func _jambs(a: Vector2, b: Vector2, n: Vector3, h: Array) -> void:
	var d := (b - a).normalized()
	var A := Vector3(a.x, 0, a.y)
	var t3 := Vector3(d.x, 0, d.y)
	var ch := {"peinture": Mat.of("kit_peinture_sale")}
	var u0: float = h[0]
	var u1: float = h[1]
	var top: float = h[3]
	kb.place("chambranle", A + t3 * (u0 - 0.06), A + t3 * (u0 - 0.06) + Vector3(0, top + 0.06, 0), t3, n, ch)
	kb.place("chambranle", A + t3 * (u1 + 0.06), A + t3 * (u1 + 0.06) + Vector3(0, top + 0.06, 0), -t3, n, ch)
	kb.place("chambranle", A + t3 * (u0 - 0.12) + Vector3(0, top + 0.06, 0), A + t3 * (u1 + 0.12) + Vector3(0, top + 0.06, 0), Vector3.DOWN, n, ch)

## Une fenêtre condamnée : appui, cadre du kit au milieu du mur, vitre cassée, planches clouées dehors (avec des jours).
func _win(oa: Vector2, ob: Vector2, out: Vector3, h: Array) -> void:
	var d := (ob - oa).normalized()
	var A := Vector3(oa.x, 0, oa.y)
	var t3 := Vector3(d.x, 0, d.y)
	var u: Array = _to_u([h], oa, ob)[0]
	var u0: float = u[0]
	var u1: float = u[1]
	var cu := (u0 + u1) * 0.5
	kb.run("appui", _P(A, t3, u0 - 0.05, SILL), _P(A, t3, u1 + 0.05, SILL), out, {"pierre": Mat.of("maison_perron")})
	var dd := 0.25
	var frame := {"metal": Mat.of("kit_peinture_sale")}
	kb.place("profil_fenetre", _P(A, t3, u0, SILL, dd, out), _P(A, t3, u1, SILL, dd, out), Vector3.UP, out, frame)
	kb.place("profil_fenetre", _P(A, t3, u0, SILL + WH, dd, out), _P(A, t3, u1, SILL + WH, dd, out), Vector3.DOWN, out, frame)
	kb.place("profil_fenetre", _P(A, t3, u0, SILL, dd, out), _P(A, t3, u0, SILL + WH, dd, out), t3, out, frame)
	kb.place("profil_fenetre", _P(A, t3, u1, SILL, dd, out), _P(A, t3, u1, SILL + WH, dd, out), -t3, out, frame)
	kb.place("profil_fenetre", _P(A, t3, cu - 0.03, SILL, dd, out), _P(A, t3, cu - 0.03, SILL + WH, dd, out), t3, out, frame, Vector3(1, 1, 0.8))
	var gc := Color(rng.randf(), 1.0, 0.0)
	var p := [_P(A, t3, u0, SILL, dd + 0.02, out), _P(A, t3, u1, SILL, dd + 0.02, out), _P(A, t3, u1, SILL + WH, dd + 0.02, out), _P(A, t3, u0, SILL + WH, dd + 0.02, out)]
	quad(glass_mat, p, [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], out, [gc, gc, gc, gc])
	quad(glass_mat, [p[1], p[0], p[3], p[2]], [Vector2(1, 1), Vector2(0, 1), Vector2(0, 0), Vector2(1, 0)], -out, [gc, gc, gc, gc])
	var nb := 4
	for k in nb:
		var v := SILL + WH * (k + 0.5) / nb + rng.randf_range(-0.04, 0.04)
		var c := _P(A, t3, cu, v, -0.03, out)
		var tilt := rng.randf_range(-0.22, 0.22)
		slab(siding, c, Vector3((WW + 0.35) * 0.5, 0.09, 0.015), Basis(out, tilt) * Basis(t3, Vector3.UP, out), Color.WHITE)
	# R2 f : le jour passe entre les planches et dessine des rayons dans la poussière de la pièce
	for k in range(1, nb):
		var v := SILL + WH * float(k) / nb
		_beams.append([_P(A, t3, cu, v, 0.05, out), -out + Vector3(0, -0.32, 0) + t3 * rng.randf_range(-0.12, 0.12), WW * 0.9])

## Un battant de porte (kit) : gond en « hinge », le battant part vers « dir » ; « tilt » : penché sur son gond.
func _leaf(hinge: Vector3, dir: Vector3, w: float, h: float, tilt: float, m: Material) -> void:
	dir = dir.normalized()
	var b := Basis(dir, Vector3.UP, dir.cross(Vector3.UP).normalized())
	if tilt != 0.0: b = Basis(b.z, tilt) * b
	kb.add("porte", Transform3D(b.scaled(Vector3(w / 0.9, h / 2.1, 1)), hinge), {"peinture": m})
