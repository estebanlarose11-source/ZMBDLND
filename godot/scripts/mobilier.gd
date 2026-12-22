class_name Mobilier extends Maisons
## R2 d bis : ce qui manquait encore aux rues de la partie jouable.
##  - panneaux aux carrefours (stop, cédez le passage, sens interdit devant les rues barrées, 30 devant l'école,
##    passage pour piétons) sur des poteaux galvanisés, quelques-uns tordus ;
##  - plaques de rue émaillées à un coin de chaque carrefour (noms inventés, tools/panneaux.py) ;
##  - abribus (vrai modèle `rue/abribus` s'il est là, sinon cadre d'acier, vitres sales ou cassées, banc ; avis d'évacuation collé) ;
##  - poubelles à roulettes (`rue/poubelle_roulettes`, `…2`) sorties devant les jardins, certaines renversées avec des sacs ;
##  - lierre qui monte sur les murs de côté et de derrière des maisons (tools/lierre.py).
## Construit après les lampadaires et les épaves (act2._lights) : ce qui est déjà posé est évité grâce à la grille.

const Batiments := preload("res://scripts/batiments.gd")
const LZ := Vector2(70.0, 142.0)
const BIN_COLS := ["#2f4a35", "#3d4246", "#45392c", "#2f4a35", "#3d4246"]
const LID_COLS := ["#2f4a35", "#3d4246", "#c9a227", "#2f4a35", "#3d4246"]

var _sign_mat: ShaderMaterial
var _ivy_mat: StandardMaterial3D
var _poster_mat: StandardMaterial3D
var _clear: StandardMaterial3D           # verre clair de l'abribus (les vitres des maisons, elles, cachent un intérieur)
var _paint := {}
var signs := 0
var bins := 0
var shelters := 0
var ivy := 0

func _painted(c: String) -> Material:
	if not _paint.has(c):
		var m: StandardMaterial3D = (Mat.of("kit_peinture") as StandardMaterial3D).duplicate()
		m.albedo_color = Color(c)
		m.roughness = 0.75
		_paint[c] = m
	return _paint[c]

## Une place libre dans la ville : partie jouable, rien dans la grille sur le rayon r, hors bâtiments et maisons.
## Hors de la partie jouable (décor vu de loin, derrière le cordon) si out : il suffit d'être dans la boîte des rues.
func _ok(p: Vector2, r: float, out := false) -> bool:
	var play: Array = preload("res://scripts/act2.gd").PLAY
	var inside: bool = p.x >= play[0] + 1.5 and p.x <= play[2] - 1.5 and p.y >= play[1] + 1.5 and p.y <= play[3] - 1.5
	if not inside and not (out and Rues.BOX.has_point(p)): return false
	if p.distance_to(LZ) < 12.0: return false
	if Batiments.covers(p.x, p.y, r) or Maisons.covers(p.x, p.y, r): return false
	for dx in [-r, 0.0, r]:
		for dz in [-r, 0.0, r]:
			var c := Grid.cell_at(p.x + dx, p.y + dz)
			if c < 0 or Grid.zone_of[c] != "ville":
				if inside: return false
			elif Grid.solid[c] >= 0.3: return false
	return true

func _block(p: Vector2, h: float) -> void:
	var c := Grid.cell_at(p.x, p.y)
	if c >= 0: Grid.solid[c] = maxf(Grid.solid[c], h)

## Un tube (poteau, montant) : 8 facettes.
func tube(m: Material, a: Vector3, b: Vector3, r: float, col: Color, seg := 8) -> void:
	var ax := (b - a).normalized()
	var u := ax.cross(Vector3.RIGHT if absf(ax.x) < 0.9 else Vector3.FORWARD).normalized()
	var v := ax.cross(u)
	var ln := a.distance_to(b)
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var o0 := (u * cos(a0) + v * sin(a0)) * r
		var o1 := (u * cos(a1) + v * sin(a1)) * r
		var n := (o0 + o1).normalized()
		quad(m, [a + o0, a + o1, b + o1, b + o0], [Vector2(0, 0), Vector2(0.1, 0), Vector2(0.1, ln), Vector2(0, ln)], n, [col, col, col, col])

## ------------------------------------------------------------------ construction
func build(level: Node3D, quality: int) -> void:
	L = level
	rng.seed = 4242
	_sign_mat = ShaderMaterial.new()
	_sign_mat.shader = load("res://shaders/panneau.gdshader")
	_sign_mat.set_shader_parameter("atlas", load("res://assets/rues/panneaux.png"))
	_ivy_mat = StandardMaterial3D.new()
	_ivy_mat.albedo_texture = load("res://assets/rues/lierre.png")
	_ivy_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_ivy_mat.alpha_scissor_threshold = 0.3
	_ivy_mat.roughness = 0.78
	_ivy_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_poster_mat = StandardMaterial3D.new()
	_poster_mat.albedo_texture = load("res://assets/rues/papiers.png")
	_poster_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_poster_mat.alpha_scissor_threshold = 0.4
	_poster_mat.roughness = 0.9
	_clear = StandardMaterial3D.new()
	_clear.albedo_color = Color(0.6, 0.66, 0.66, 0.2)
	_clear.albedo_texture = L.NOISE
	_clear.uv1_scale = Vector3(0.6, 0.6, 1)
	_clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_clear.roughness = 0.12
	_clear.metallic_specular = 0.8
	_clear.cull_mode = BaseMaterial3D.CULL_DISABLED
	_st = {}
	kb = Kit.Batch.new()
	_crossings()
	_shelters()
	_bins()
	if quality >= 1:
		_ivy()
		_ivy_wall()
	var am := ArrayMesh.new()
	for m in _st:
		var st: SurfaceTool = _st[m]
		st.generate_tangents()
		st.commit(am)
		am.surface_set_material(am.get_surface_count() - 1, m)
	var mi := MeshInstance3D.new()
	mi.name = "Mobilier"
	mi.mesh = am
	add_child(mi)
	kb.commit(self, "Kit")
	if not _sens.is_empty(): Modeles.multi(self, "rue/panneau_sens", _sens, {"vis": 120.0})
	print("MOBILIER %d panneaux · %d abribus · %d poubelles · %d lierres" % [signs, shelters, bins, ivy])

## ------------------------------------------------------------------ carrefours : panneaux et plaques
func _crossings() -> void:
	var axs := [Rues.AX.x, Rues.AX.y, Rues.AX.z]
	var azs := [Rues.AZ.x, Rues.AZ.y, Rues.AZ.z]
	for i in 3:
		for j in 3:
			var I := Vector2(axs[i], azs[j])
			var play: Array = preload("res://scripts/act2.gd").PLAY
			if I.x < play[0] or I.x > play[2] or I.y < play[1] or I.y > play[3] or I.distance_to(LZ) < 22.0: continue
			var legs := 0
			for leg: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
				# barrée : la rue sort de la partie jouable (cordon de l'armée) ou passe la clôture du barrage (z = 116,5)
				var q := I + leg * 20.0
				var open: bool = q.x >= play[0] and q.x <= play[2] and q.y >= play[1] and q.y <= play[3] \
					and (I.y - 116.5) * (q.y - 116.5) > 0.0
				var on_x := leg.x == 0.0                 # cette branche est la rue à x constant (elle va selon z)
				if open:
					legs += 1
					var t := -leg                        # sens de la voiture qui arrive au carrefour
					var right := Vector2(-t.y, t.x)
					var nrm := Vector3(leg.x, 0, leg.y)
					var kind := -1
					if on_x: kind = 0 if azs[j] == 85.0 else 2            # les rues à z constant ont la priorité
					if kind >= 0: _post(I + leg * 9.4 + right * 6.6, nrm, kind)
					if rng.randf() < 0.55: _post(I + leg * 7.6 - right * 6.6, nrm, 4)
					if j == 0 and not on_x: _post(I + leg * 26.0 + right * 6.6, nrm, 3)   # rue des Écoles : 30
				else:
					# rue barrée par l'armée ou les épaves : sens interdit pour qui voudrait y entrer
					var p := I + leg * 9.4 + Vector2(-leg.y, leg.x) * 6.6
					_post(p, -Vector3(leg.x, 0, leg.y), 1)
			if legs >= 2:
				_plates(I, i, j)

var _sens := []
## Un poteau galvanisé avec un panneau (case k de l'atlas) tourné vers nrm ; un sur dix tordu par un choc.
func _post(p: Vector2, nrm: Vector3, k: int) -> void:
	if not _ok(p, 0.3): return
	var y0 := Rues.floor_y(p.x, p.y)
	var base := Vector3(p.x, y0, p.y)
	var lean := Basis.IDENTITY
	if rng.randf() < 0.1:
		lean = Basis(Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.1, 0.3))
	nrm = (Basis(Vector3.UP, rng.randf_range(-0.12, 0.12)) * nrm).normalized()
	var hs := 0.35 if k != 5 else 0.4
	var top := 2.05 + hs + 0.05
	var metal := _mat("kit_metal")
	tube(metal, base, base + lean * Vector3(0, top, 0), 0.03, Color(0.75, 0.76, 0.76))
	var c := base + lean * Vector3(0, 2.05, 0) + nrm * 0.035
	var rt := Vector3.UP.cross(nrm).normalized()
	var up := lean * Vector3.UP
	rt = lean * rt
	if k == 1 and Cat.has("rue/panneau_sens"):             # sens interdit : le vrai panneau rouillé (Sketchfab)
		_sens.append(Transform3D(Basis(rt, up, nrm) * Basis.from_scale(Vector3.ONE * 0.94), c - up * 0.355 + nrm * 0.02)); signs += 1
		return
	var u0 := (k % 4) * 0.25
	var v0 := (k / 4) * 0.5
	quad(_sign_mat, [c - rt * hs - up * hs, c + rt * hs - up * hs, c + rt * hs + up * hs, c - rt * hs + up * hs],
		[Vector2(u0, v0 + 0.5), Vector2(u0 + 0.25, v0 + 0.5), Vector2(u0 + 0.25, v0), Vector2(u0, v0)], nrm,
		[Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
	# les deux colliers qui tiennent le panneau
	for dy: float in [-hs * 0.6, hs * 0.6]:
		slab(metal, c - nrm * 0.02 + up * dy, Vector3(0.045, 0.02, 0.02), Basis(rt, up, nrm), Color(0.6, 0.6, 0.6))
	signs += 1

## Les plaques des deux rues, en haut d'un poteau à un coin du carrefour (une de chaque côté).
func _plates(I: Vector2, i: int, j: int) -> void:
	for corner: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var p := I + corner * 7.3
		if not _ok(p, 0.3): continue
		var y0 := Rues.floor_y(p.x, p.y)
		var base := Vector3(p.x, y0, p.y)
		tube(_mat("kit_metal"), base, base + Vector3(0, 2.75, 0), 0.03, Color(0.75, 0.76, 0.76))
		# plaque de la rue à x constant (i) : à plat le long de z ; de la rue à z constant (j) : le long de x
		_plate(base + Vector3(0, 2.62, 0), Vector3(1, 0, 0), i)
		_plate(base + Vector3(0, 2.38, 0), Vector3(0, 0, 1), 3 + j)
		signs += 1
		return

func _plate(c: Vector3, nrm: Vector3, n: int) -> void:
	var cell := 6 + n / 3
	var band := n % 3
	var u0 := (cell % 4) * 0.25
	var v0 := 0.5 + (band * 85.0 + 6.0) / 512.0
	var v1 := 0.5 + (band * 85.0 + 80.0) / 512.0
	var hw := 0.33
	var hh := hw * (74.0 / 248.0)
	var rt0 := Vector3.UP.cross(nrm).normalized()
	for s: float in [1.0, -1.0]:                       # plaque émaillée des deux côtés, dos à dos
		var nn := nrm * s
		var rt := Vector3.UP.cross(nn).normalized()
		var cc := c + rt0 * (hw + 0.03) + nn * 0.006
		quad(_sign_mat, [cc - rt * hw - Vector3.UP * hh, cc + rt * hw - Vector3.UP * hh, cc + rt * hw + Vector3.UP * hh, cc - rt * hw + Vector3.UP * hh],
			[Vector2(u0, v1), Vector2(u0 + 0.25, v1), Vector2(u0 + 0.25, v0), Vector2(u0, v0)], nn,
			[Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])

## ------------------------------------------------------------------ abribus
func _shelters() -> void:
	var cands := []
	for ax: float in [Rues.AX.x, Rues.AX.y, Rues.AX.z]:
		for z: float in [55.0, 63.0, 47.0, 115.0, 108.0]:
			for s: float in [1.0, -1.0]:
				cands.append([Vector2(ax + s * 7.9, z), Vector3(-s, 0, 0)])
	for az: float in [Rues.AZ.x, Rues.AZ.y, Rues.AZ.z]:
		for x: float in [-1.0, 7.0, 59.0, 51.0, 67.0]:
			for s: float in [1.0, -1.0]:
				cands.append([Vector2(x, az + s * 7.9), Vector3(0, 0, -s)])
	var used := []
	for cd in cands:
		if shelters >= 4: break
		var p: Vector2 = cd[0]
		var road: Vector3 = cd[1]                   # du dos de l'abribus vers la chaussée
		var along := Vector3.UP.cross(road)
		var fits := true
		for a: float in [-1.9, 0.0, 1.9]:
			if not _ok(p + Vector2(along.x, along.z) * a, 0.7): fits = false
		for q: Vector2 in used:
			if q.distance_to(p) < 45.0: fits = false
		if not fits: continue
		used.append(p)
		_shelter(Vector3(p.x, Rues.floor_y(p.x, p.y), p.y), along, road)
		shelters += 1
		# boîte aux lettres jaune (Sketchfab, logo effacé) à côté de l'abribus, face à la chaussée
		var bq := p + Vector2(along.x, along.z) * 2.7 + Vector2(road.x, road.z) * 0.2
		if Cat.has("rue/boite_lettres") and _ok(bq, 0.4):
			var bl: Node3D = Cat.inst("rue/boite_lettres")
			bl.transform = Transform3D(Basis(along, Vector3.UP, road), Vector3(bq.x, Rues.floor_y(bq.x, bq.y), bq.y))
			L.add_child(bl)
			_block(bq, 1.3)

func _shelter(o: Vector3, along: Vector3, road: Vector3) -> void:
	var b := Basis(along, Vector3.UP, road)
	if Cat.has("rue/abribus"):
		# vrai abribus (Sketchfab, horaires et affiche effacés) : ouvert vers la chaussée, un peu réduit pour tenir à sa place
		var m: Node3D = Cat.inst("rue/abribus")
		m.transform = Transform3D(b.scaled(Vector3.ONE * 0.93), o)
		L.add_child(m)
		# avis d'évacuation scotché à l'intérieur de la vitre du fond
		var w := Color.WHITE
		var P2 := func(x: float, y: float, z: float) -> Vector3: return o + b * Vector3(x, y, z)
		quad(_poster_mat, [P2.call(0.7, 1.05, -0.5), P2.call(1.25, 1.05, -0.5), P2.call(1.25, 1.62, -0.5), P2.call(0.7, 1.62, -0.5)],
			[Vector2(0, 0.5), Vector2(0.25, 0.5), Vector2(0.25, 0), Vector2(0, 0)], b.z, [w, w, w, w])
		for x: float in [-1.6, -0.8, 0.0, 0.8, 1.6]:
			var q: Vector3 = P2.call(x, 0, -0.62)
			_block(Vector2(q.x, q.z), 2.4)
		return
	var metal := _mat("kit_metal")
	var steel := Color(0.34, 0.36, 0.37)
	var P := func(x: float, y: float, z: float) -> Vector3: return o + b * Vector3(x, y, z)
	# montants et traverses
	for x: float in [-1.8, 0.0, 1.8]:
		slab(metal, P.call(x, 1.25, -0.62), Vector3(0.04, 1.25, 0.04), b, steel)
	for x: float in [-1.8, 1.8]:
		slab(metal, P.call(x, 1.2, 0.62), Vector3(0.04, 1.2, 0.04), b, steel)
		slab(metal, P.call(x, 2.4, 0.0), Vector3(0.035, 0.035, 0.64), b, steel)
	slab(metal, P.call(0, 2.42, -0.62), Vector3(1.84, 0.04, 0.04), b, steel)
	slab(metal, P.call(0, 0.12, -0.62), Vector3(1.84, 0.03, 0.03), b, steel)
	# toit en tôle, un peu penché vers l'arrière
	slab(metal, P.call(0, 2.52, 0.0), Vector3(1.95, 0.03, 0.82), Basis(b.x, 0.05) * b, Color(0.42, 0.43, 0.44))
	# vitres : fond et un côté ; sales, une ou deux cassées
	var panes := [[Vector3(-1.78, 0.16, -0.62), Vector3(-0.02, 2.38, -0.62)], [Vector3(0.02, 0.16, -0.62), Vector3(1.78, 2.38, -0.62)],
		[Vector3(-1.8, 0.16, -0.58), Vector3(-1.8, 2.38, 0.3)]]
	for k in panes.size():
		var a: Vector3 = panes[k][0]
		var c: Vector3 = panes[k][1]
		var broken := 1.0 if rng.randf() < 0.4 else 0.0
		var gc := Color.WHITE
		var n := b * (Vector3(0, 0, 1) if a.z == c.z else Vector3(1, 0, 0))
		var p0: Vector3 = P.call(a.x, a.y, a.z)
		var p2: Vector3 = P.call(c.x, c.y, c.z)
		var p1: Vector3 = P.call(c.x, a.y, c.z)
		var p3: Vector3 = P.call(a.x, c.y, a.z)
		if broken == 0.0:
			quad(_clear, [p0, p1, p2, p3], [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], n, [gc, gc, gc, gc])
		else:
			# vitre cassée : il reste des éclats pris dans le cadre, en bas et en haut
			for e in 7:
				var top := e >= 4
				var u := rng.randf_range(0.0, 0.85)
				var du := rng.randf_range(0.06, 0.18)
				var hh := rng.randf_range(0.08, 0.45) * (0.5 if top else 1.0)
				var ya := p0.y if not top else p2.y
				var pa := p0.lerp(p1, u)
				var pb := p0.lerp(p1, minf(1.0, u + du))
				var pc := p0.lerp(p1, u + du * rng.randf())
				pa.y = ya
				pb.y = ya
				pc.y = ya + (hh if not top else -hh)
				tri(_clear, [pa, pb, pc], [Vector2(0, 0), Vector2(1, 0), Vector2(0.5, 1)], n, gc)
		if k == 1 and broken == 0.0:
			# avis d'évacuation scotché à l'intérieur de la vitre (case 0 de l'atlas des papiers)
			var w := Color.WHITE
			var q0: Vector3 = P.call(0.7, 1.05, -0.6)
			var q1: Vector3 = P.call(1.25, 1.05, -0.6)
			var q2: Vector3 = P.call(1.25, 1.62, -0.6)
			var q3: Vector3 = P.call(0.7, 1.62, -0.6)
			quad(_poster_mat, [q0, q1, q2, q3], [Vector2(0, 0.5), Vector2(0.25, 0.5), Vector2(0.25, 0), Vector2(0, 0)], b.z, [w, w, w, w])
	# banc
	var bois := _mat("maison_bois")
	slab(bois, P.call(0, 0.46, -0.42), Vector3(1.2, 0.025, 0.16), b, Color(0.55, 0.5, 0.45))
	for x: float in [-1.0, 1.0]:
		slab(metal, P.call(x, 0.23, -0.45), Vector3(0.03, 0.23, 0.12), b, steel)
	# plan du réseau : cadre plein sur le côté droit (pas de vitre)
	slab(metal, P.call(1.8, 1.3, -0.2), Vector3(0.03, 0.55, 0.36), b, Color(0.22, 0.24, 0.26))
	# la grille : le fond et le côté vitré bloquent, l'avant reste ouvert
	for x: float in [-1.6, -0.8, 0.0, 0.8, 1.6]:
		var q: Vector3 = P.call(x, 0, -0.62)
		_block(Vector2(q.x, q.z), 2.4)
	for z: float in [-0.4, 0.2]:
		var q: Vector3 = P.call(-1.8, 0, z)
		_block(Vector2(q.x, q.z), 2.4)

## ------------------------------------------------------------------ poubelles sorties devant les jardins
func _bins() -> void:
	for y in Jardins.yards():
		var r := RandomNumberGenerator.new()
		r.seed = int(y.graine) + 31
		if r.randf() > 0.5: continue
		var n := 1 if r.randf() < 0.7 else 2
		for k in n:
			var along: float = y.door + (1.5 + k * 0.75) * (1.0 if r.randf() < 0.5 else -1.0)
			if is_finite(y.drive) and absf(along - y.drive) < 2.0: along = y.door - (along - y.door)
			if along < y.lo + 0.5 or along > y.hi - 0.5: continue
			var p := Jardins._pt(y, along, -1.0)
			if not _ok(p, 0.0, true): continue
			var toward := Vector3(0, 0, -y.sgn) if y.horiz else Vector3(-y.sgn, 0, 0)   # vers la chaussée
			var tipped := r.randf() < 0.22
			_bin(Vector3(p.x, Rues.floor_y(p.x, p.y), p.y), toward, r, tipped)
			if not tipped: _block(p, 1.1)
			bins += 1

func _bin(o: Vector3, front: Vector3, r: RandomNumberGenerator, tipped: bool) -> void:
	var ci := r.randi() % BIN_COLS.size()
	if Cat.has("rue/poubelle_roulettes"):
		# vraie poubelle (Sketchfab) : brune ou verte ; roues et charnière à l'arrière (+x du modèle)
		var mb := Basis(Vector3.UP.cross(front).normalized(), Vector3.UP, front)
		mb = Basis(Vector3.UP, r.randf_range(-0.35, 0.35)) * mb
		var oo := o
		if tipped:
			mb = Basis(mb.x, mb.z, -mb.y)
			mb = Basis(Vector3.UP, r.randf_range(-0.8, 0.8)) * mb
			oo += Vector3.UP * 0.35
		var m: Node3D = Cat.inst("rue/poubelle_roulettes" if ci % 2 == 0 else "rue/poubelle_roulettes2")
		m.transform = Transform3D(mb * Basis(Vector3.UP, PI / 2), oo)
		L.add_child(m)
		if tipped:
			for k in r.randi_range(1, 3):
				var q: Vector3 = o + front * r.randf_range(0.8, 1.8) + Vector3.UP.cross(front) * r.randf_range(-0.8, 0.8)
				G.act2.put("trashbag", r.randf_range(0.5, 0.7), q.x, q.z, r.randf() * TAU)
		return
	var body := _painted(BIN_COLS[ci])
	var lid := _painted(LID_COLS[ci])
	var b := Basis(Vector3.UP.cross(front).normalized(), Vector3.UP, front)
	b = Basis(Vector3.UP, r.randf_range(-0.35, 0.35)) * b
	if tipped:
		# couchée sur le flanc, le couvercle ouvert vers la rue
		b = Basis(b.x, b.z, -b.y)
		b = Basis(Vector3.UP, r.randf_range(-0.8, 0.8)) * b
		o += Vector3.UP * 0.35
	var P := func(x: float, y: float, z: float) -> Vector3: return o + b * Vector3(x, y, z)
	var col := Color(1, 1, 1) * r.randf_range(0.75, 1.0)
	# cuve évasée : 0,50 × 0,60 au pied, 0,58 × 0,70 en haut, 0,95 m de haut
	var lo_ := [Vector3(-0.25, 0.06, -0.3), Vector3(0.25, 0.06, -0.3), Vector3(0.25, 0.06, 0.3), Vector3(-0.25, 0.06, 0.3)]
	var hi_ := [Vector3(-0.29, 0.98, -0.35), Vector3(0.29, 0.98, -0.35), Vector3(0.29, 0.98, 0.35), Vector3(-0.29, 0.98, 0.35)]
	for f in 4:
		var a0: Vector3 = P.call(lo_[f].x, lo_[f].y, lo_[f].z)
		var a1: Vector3 = P.call(lo_[(f + 1) % 4].x, lo_[(f + 1) % 4].y, lo_[(f + 1) % 4].z)
		var a2: Vector3 = P.call(hi_[(f + 1) % 4].x, hi_[(f + 1) % 4].y, hi_[(f + 1) % 4].z)
		var a3: Vector3 = P.call(hi_[f].x, hi_[f].y, hi_[f].z)
		var n := (a1 - a0).cross(a3 - a0).normalized()
		var c3 := (a0 + a1 + a2 + a3) * 0.25
		if n.dot(c3 - (o + b * Vector3(0, 0.5, 0))) < 0.0: n = -n
		quad(body, [a0, a1, a2, a3], [Vector2(0, 0), Vector2(0.6, 0), Vector2(0.6, 0.95), Vector2(0, 0.95)], n, [col * 0.6, col * 0.6, col, col])
	var bt0: Vector3 = P.call(-0.25, 0.06, -0.3)
	var bt1: Vector3 = P.call(0.25, 0.06, -0.3)
	var bt2: Vector3 = P.call(0.25, 0.06, 0.3)
	var bt3: Vector3 = P.call(-0.25, 0.06, 0.3)
	quad(body, [bt0, bt1, bt2, bt3], [Vector2(0, 0), Vector2(0.5, 0), Vector2(0.5, 0.6), Vector2(0, 0.6)], -(b.y), [col, col, col, col])
	# couvercle sur charnière à l'arrière (-z) : fermé, entrouvert ou grand ouvert
	var open_a := 0.0 if r.randf() < 0.6 else r.randf_range(0.3, 1.9)
	if tipped: open_a = r.randf_range(1.2, 2.2)
	var hinge: Vector3 = P.call(0, 1.0, -0.37)
	var lb := Basis(b.x, -open_a) * b
	slab(lid, hinge + lb * Vector3(0, 0.02, 0.38), Vector3(0.31, 0.02, 0.38), lb, col)
	slab(lid, hinge + lb * Vector3(0, -0.02, 0.75), Vector3(0.3, 0.04, 0.015), lb, col)
	# poignée et roues à l'arrière
	tube(body, P.call(-0.24, 0.93, -0.4), P.call(0.24, 0.93, -0.4), 0.018, col)
	var rub := _mat("kit_caoutchouc")
	for s: float in [-1.0, 1.0]:
		tube(rub, P.call(s * 0.31, 0.1, -0.3), P.call(s * 0.25, 0.1, -0.3), 0.1, Color(0.2, 0.2, 0.2), 10)
	if tipped:
		# sacs répandus devant
		for k in r.randi_range(1, 3):
			var q: Vector3 = o + b * Vector3(r.randf_range(-0.4, 0.4), 0, 0) + front * r.randf_range(0.8, 1.8) + Vector3.UP.cross(front) * r.randf_range(-0.8, 0.8)
			G.act2.put("trashbag", r.randf_range(0.5, 0.7), q.x, q.z, r.randf() * TAU)

## ------------------------------------------------------------------ lierre
func _ivy() -> void:
	for h in plan():
		var r := RandomNumberGenerator.new()
		r.seed = int(h.graine) + 77
		if r.randf() > 0.42: continue
		var rue: int = h.rue
		var faces := []
		for bi in h.b.size():
			var b: Array = h.b[bi]
			var et: int = int(h.et) if bi == 0 else 1
			var top := FL + et * ETAGE + 0.15
			var all := [[Vector2(b[2], b[1]), Vector2(b[0], b[1]), Vector3(0, 0, -1), 0],
				[Vector2(b[2], b[3]), Vector2(b[2], b[1]), Vector3(1, 0, 0), 1],
				[Vector2(b[0], b[3]), Vector2(b[2], b[3]), Vector3(0, 0, 1), 2],
				[Vector2(b[0], b[1]), Vector2(b[0], b[3]), Vector3(-1, 0, 0), 3]]
			for f in all:
				if f[3] == rue and bi == 0: continue          # pas sur la façade
				# face libre : rien d'une autre partie de la maison juste devant
				var a2: Vector2 = f[0]
				var b2: Vector2 = f[1]
				var out: Vector3 = f[2]
				var mid := (a2 + b2) * 0.5 + Vector2(out.x, out.z) * 0.6
				var stuck := false
				for o: Array in h.b:
					if mid.x > o[0] and mid.x < o[2] and mid.y > o[1] and mid.y < o[3]: stuck = true
				if not stuck and a2.distance_to(b2) > 2.2: faces.append([a2, b2, out, top])
		if faces.is_empty(): continue
		for k in (1 if r.randf() < 0.6 else 2):
			var f: Array = faces[r.randi() % faces.size()]
			var a2: Vector2 = f[0]
			var b2: Vector2 = f[1]
			var out: Vector3 = f[2]
			var top: float = f[3]
			var Lf := a2.distance_to(b2)
			var w := minf(r.randf_range(1.5, 2.6), Lf - 0.4)
			var hgt := minf(w * 2.0, top - 0.25)
			var t := r.randf_range(w * 0.5 + 0.2, Lf - w * 0.5 - 0.2)
			var dir := (b2 - a2).normalized()
			var c2 := a2 + dir * t
			var c := Vector3(c2.x, 0, c2.y) + out * (0.05 + 0.02 * k)
			var d3 := Vector3(dir.x, 0, dir.y)
			var u0 := 0.0 if r.randf() < 0.5 else 0.5
			var vt := 1.0 - hgt / (w * 2.0)                 # plaque coupée en haut si le mur est bas
			var y0 := G0 - 0.02
			var wc := Color.WHITE
			quad(_ivy_mat, [c - d3 * w * 0.5 + Vector3(0, y0, 0), c + d3 * w * 0.5 + Vector3(0, y0, 0),
				c + d3 * w * 0.5 + Vector3(0, y0 + hgt, 0), c - d3 * w * 0.5 + Vector3(0, y0 + hgt, 0)],
				[Vector2(u0, 1.0), Vector2(u0 + 0.5, 1.0), Vector2(u0 + 0.5, vt), Vector2(u0, vt)], out, [wc, wc, wc, wc])
			ivy += 1

## Le lierre sur le grand mur du complexe, côté ville (z = 17), entre les contreforts (tous les 12 m) et loin du portail.
func _ivy_wall() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 9017
	var x := -104.0
	while x < 164.0:
		if absf(x + 6.0 - 28.0) > 12.0 and r.randf() < 0.55:
			for k in (1 if r.randf() < 0.75 else 2):
				var w := r.randf_range(2.0, 3.4)
				var hgt := minf(w * 2.0, r.randf_range(3.5, 7.5))
				var cx := x + r.randf_range(0.9 + w * 0.5, 11.1 - w * 0.5)
				var c := Vector3(cx, 0, 17.0 + 0.04 + 0.02 * k)
				var u0 := 0.0 if r.randf() < 0.5 else 0.5
				var vt := 1.0 - hgt / (w * 2.0)
				var wc := Color.WHITE
				var y0 := Rues.floor_y(cx, 17.6) - 0.02
				quad(_ivy_mat, [c + Vector3(-w * 0.5, y0, 0), c + Vector3(w * 0.5, y0, 0), c + Vector3(w * 0.5, y0 + hgt, 0), c + Vector3(-w * 0.5, y0 + hgt, 0)],
					[Vector2(u0, 1.0), Vector2(u0 + 0.5, 1.0), Vector2(u0 + 0.5, vt), Vector2(u0, vt)], Vector3(0, 0, 1), [wc, wc, wc, wc])
				ivy += 1
		x += 12.0
