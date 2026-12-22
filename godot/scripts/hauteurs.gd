class_name Hauteurs
extends Node3D
## Le décor en hauteur, qu'on voit de partout sans pouvoir y aller : la ville haute accrochée à la colline du complexe
## (maisons en terrasses, fenêtres encore allumées, réverbères, l'église), les immeubles derrière les quartiers, une
## grue, le château d'eau au-dessus du mini-golf, le pylône à feux rouges ; et les banderoles tendues sur les routes.

const EGLISE := Vector2(20.0, -92.0)
const CHATEAU := Vector2(-236.0, -40.0)
const PYLONE := Vector2(132.0, -140.0)
const RANGS := [[-25.0, -44.0, 102.0, 14.5], [-47.0, -36.0, 96.0, 14.0], [-70.0, -34.0, 92.0, 13.5], [-90.0, -26.0, 84.0, 14.5]]
## immeubles : x, z, largeur, profondeur, hauteur, façade (Act2.FACADES), rotation
const BARRES := [[-252.0, 62.0, 15.0, 58.0, 31.0, 2, 0.08], [-266.0, 134.0, 15.0, 46.0, 40.0, 5, -0.15], [-236.0, 180.0, 40.0, 14.0, 25.0, 1, 0.1],
	[292.0, 8.0, 15.0, 54.0, 37.0, 5, -0.06], [300.0, 82.0, 26.0, 26.0, 62.0, 2, 0.12], [286.0, 142.0, 15.0, 50.0, 28.0, 1, 0.05]]
const GRUES := [[284.0, 52.0, 46.0, 0.9], [-248.0, 98.0, 44.0, -0.6]]

static var _plan: Array = []            # maisons : [x, z, angle, modèle, teinte]
static func plan() -> Array:
	if _plan.is_empty():
		var r := RandomNumberGenerator.new(); r.seed = 1412
		for g in RANGS:
			var x: float = g[1]
			while x < g[2]:
				var p := Vector2(x + r.randf_range(-1.5, 1.5), g[0] + r.randf_range(-3.0, 3.0))
				if r.randf() < 0.86 and p.distance_to(EGLISE) > 27.0: _plan.append([p.x, p.y, r.randf_range(-0.22, 0.22), r.randi() % 36, r.randf()])
				x += g[3] * r.randf_range(0.9, 1.25)
	return _plan

## La part de forêt qu'on garde ici (nature.gd) : 0 sur les maisons et juste devant, un peu entre les rangs.
static func foret(x: float, z: float) -> float:
	if z < 4.0 and z > -115.0 and x > -80.0 and x < 136.0:
		for m in plan():
			var dx: float = absf(x - m[0]); var dz: float = z - m[1]
			if dx < 10.0 and dz > -14.0 and dz < 17.0: return 0.0
		if absf(x - EGLISE.x) < 21.0 and z - EGLISE.y > -24.0 and z - EGLISE.y < 32.0: return 0.0
		return 0.22
	for b in BARRES:
		if absf(x - b[0]) < b[2] * 0.5 + 14.0 and absf(z - b[1]) < b[3] * 0.5 + 12.0: return 0.0
	if Vector2(x, z).distance_to(CHATEAU) < 11.0 or Vector2(x, z).distance_to(PYLONE) < 8.0: return 0.0
	for g in GRUES: if Vector2(x, z).distance_to(Vector2(g[0], g[1])) < 7.0: return 0.0
	return 1.0

var Q: Quartiers
var N
var _pierre: Material
var _noir: StandardMaterial3D
var _verre: StandardMaterial3D
var _allume: StandardMaterial3D
var _fleche: Node3D                     # la grue tourne au vent
var _t := 0.0

func _m(c: Color, met := 0.0, r := 0.8, e := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.metallic = met; m.roughness = r
	if e > 0.0: m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = e
	return m

func _surf(me: ArrayMesh, mat: Material, l: Array) -> void:
	if l.is_empty(): return
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for e in l: st.append_from(e[0], 0, e[1] if e[1] is Transform3D else Transform3D(Basis(), e[1]))
	st.commit(me); me.surface_set_material(me.get_surface_count() - 1, mat)

func _pose(me: Mesh, p: Vector3, yaw := 0.0, ombre := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = me; mi.position = p; mi.rotation.y = yaw; add_child(mi)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if ombre else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func _b(x: float, y: float, z: float) -> ArrayMesh: return Bloc.box(Vector3(x, y, z), 0.0)

func _tri(l: Array) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t in l:
		var n: Vector3 = (t[1] - t[0]).cross(t[2] - t[0]).normalized()
		if n.dot(t[3]) < 0.0: n = -n
		Bloc._tri(st, t[0], t[1], t[2], n)
	return st.commit()

## Le toit à deux pentes : faîtage en X, débords ; et les pignons.
func _toit(l: float, p: float, y: float, h: float, deb := 0.45) -> Array:
	var a := l * 0.5 + deb * 0.6; var b := p * 0.5 + deb; var yb := y - h * deb / (p * 0.5)
	var toit := []; var pig := []
	for s in [-1.0, 1.0]:
		var n := Vector3(0, 1, s)
		toit.append([Vector3(-a, y + h, 0), Vector3(a, y + h, 0), Vector3(a, yb, s * b), n]); toit.append([Vector3(-a, y + h, 0), Vector3(a, yb, s * b), Vector3(-a, yb, s * b), n])
		toit.append([Vector3(-a, y + h - 0.16, 0), Vector3(a, y + h - 0.16, 0), Vector3(a, yb - 0.16, s * b), -n]); toit.append([Vector3(-a, y + h - 0.16, 0), Vector3(a, yb - 0.16, s * b), Vector3(-a, yb - 0.16, s * b), -n])
		pig.append([Vector3(s * l * 0.5, y, -p * 0.5), Vector3(s * l * 0.5, y, p * 0.5), Vector3(s * l * 0.5, y + h, 0), Vector3(s, 0, 0)])
	return [_tri(toit), _tri(pig)]

func _maison(k: int, brule: bool) -> ArrayMesh:
	var l: float = [9.5, 11.5, 8.0, 12.5][k]; var p: float = [8.0, 8.5, 7.5, 9.0][k]; var et: int = [2, 2, 3, 2][k]; var H := 2.9 * et + 0.3; var h: float = [2.8, 3.0, 2.6, 3.4][k]
	var me := ArrayMesh.new(); var murs := [[_b(l, H, p), Vector3(0, H * 0.5, 0)]]
	var t := _toit(l, p, H, h); murs.append([t[1], Transform3D()])
	var vit := []; var lum := []; var cadre := []; var volet := []; var r := RandomNumberGenerator.new(); r.seed = 90 + k * 7 + int(brule)
	var nb := int(l / 2.6)
	for e in et:
		for i in nb:
			var x := (i - (nb - 1) * 0.5) * (l / nb); var y := 0.3 + 2.9 * e + 1.45
			for s in [1.0, -1.0]:
				if e == 0 and i == nb / 2 and s > 0.0:
					volet.append([_b(1.0, 2.15, 0.1), Vector3(x, 1.35, p * 0.5 + 0.02)]); cadre.append([_b(1.7, 0.1, 0.9), Vector3(x, 2.7, p * 0.5 + 0.4)]); continue
				var z: float = s * (p * 0.5 + 0.01)
				(lum if r.randf() < 0.3 and not brule else vit).append([_b(1.0, 1.35, 0.03), Vector3(x, y, z)])
				cadre.append([_b(1.2, 0.1, 0.18), Vector3(x, y - 0.74, z)]); cadre.append([_b(0.05, 1.35, 0.06), Vector3(x, y, z)])
				for c in [-1.0, 1.0]:
					if r.randf() < 0.9: volet.append([_b(0.5, 1.4, 0.06), Transform3D(Basis(Vector3.BACK, 0.12 if r.randf() < 0.08 else 0.0), Vector3(x + c * 0.78, y, z))])
	for c in [-0.32, 0.3]: murs.append([_b(0.6, 2.4, 0.8), Vector3(l * c, H + h * 0.75 + 0.5, p * 0.12)])
	var socle := [[_b(l + 0.3, 8.0, p + 0.3), Vector3(0, -3.75, 0)], [_b(l + 6.5, 5.5, 0.5), Vector3(0, -3.0, p * 0.5 + 4.2)]]
	cadre.append([_b(l + 6.5, 0.18, 0.7), Vector3(0, -0.2, p * 0.5 + 4.2)])
	_surf(me, Q._mat("maison_enduit"), murs); _surf(me, Q._mat(["maison_tuiles", "maison_ardoise", "maison_tuiles", "maison_tuiles"][k]), [[t[0], Transform3D()]])
	_surf(me, Q._mat("maison_soubassement"), socle); _surf(me, Q._mat("quartier_bois_blanc"), cadre); _surf(me, Q._mat(["quartier_bois_bleu", "quartier_bois_vert", "quartier_bois_rouge", "quartier_bois_brun"][k]), volet)
	_surf(me, _verre, vit); _surf(me, _allume, lum)
	return me

## Les vraies maisons (Sketchfab, façades photographiées dans des villes de France) : une MultiMesh par modèle, sur un
## soubassement de pierre qui rattrape la pente, un mur de terrasse et un réverbère devant.
const MAISONS := ["haut/maison1", "haut/maison2", "haut/maison3", "haut/maison4", "haut/maison5", "haut/maison6", "haut/maison7", "haut/maison8", "haut/maison9"]
func _ville_haute() -> void:
	if not Cat.has(MAISONS[0]): _ville_haute_code(); return
	var lots := {}; var socle := []; var lamp := []; var tete := []; var bois := []
	for m in plan():
		var id: String = MAISONS[int(m[3]) % MAISONS.size()]
		if not lots.has(id): lots[id] = []
		var b := Modeles.boite(id); var ba := Basis(Vector3.UP, m[2]); var y: float = N.h_at(m[0], m[1]) + 0.4
		# la façade reste alignée sur la rue, la profondeur part vers la colline
		var o := Vector3(m[0], y, m[1]) + ba * Vector3(0, 0, 4.2 - b.size.z * 0.5)
		lots[id].append(Transform3D(ba, o))
		socle.append([_b(b.size.x - 0.1, 9.0, b.size.z - 0.1), Transform3D(ba, o + Vector3(0, -4.45, 0))])
		var d := Vector3(m[0], y, m[1])
		socle.append([_b(b.size.x + 4.5, 5.5, 0.5), Transform3D(ba, d + ba * Vector3(0, -3.0, 8.2))]); bois.append([_b(b.size.x + 4.5, 0.18, 0.7), Transform3D(ba, d + ba * Vector3(0, -0.2, 8.2))])
		var q := d + ba * Vector3(b.size.x * 0.5 + 0.8, -0.2, 7.6)
		lamp.append([Bloc.cyl(0.05, 3.6, 8), q + Vector3(0, 1.8, 0)]); tete.append([Bloc.cyl(0.13, 0.32, 8, 0.02, 0.2), q + Vector3(0, 3.7, 0)])
	for id in lots: Modeles.multi(self, id, lots[id], {"lod": 4.0})
	var me := ArrayMesh.new(); _surf(me, Q._mat("maison_soubassement"), socle); _surf(me, Q._mat("ville_beton"), bois); _surf(me, _noir, lamp); _surf(me, _m(Color(1.0, 0.7, 0.36), 0.0, 0.5, 4.0), tete); _pose(me, Vector3.ZERO)

func _ville_haute_code() -> void:
	var lots := {}
	for m in plan():
		var c := (int(m[3]) % 4) * 2 + (1 if m[4] > 0.72 else 0)
		if not lots.has(c): lots[c] = []
		lots[c].append(m)
	var lamp := []; var tete := []
	for c in lots:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = _maison(c / 2, c % 2 == 1); mm.instance_count = lots[c].size()
		for i in lots[c].size():
			var m: Array = lots[c][i]; var y: float = N.h_at(m[0], m[1]) + 0.4
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, m[2]), Vector3(m[0], y, m[1])))
			mm.set_instance_color(i, [Color(1, 1, 1), Color(1.0, 0.88, 0.72), Color(0.93, 0.8, 0.72), Color(0.8, 0.86, 0.9), Color(1.0, 0.95, 0.8)][int(m[4] * 50.0) % 5])
			var f := Basis(Vector3.UP, m[2]) * Vector3(5.6, 0, 7.6); var q := Vector3(m[0], y - 0.2, m[1]) + f
			lamp.append([Bloc.cyl(0.05, 3.6, 8), q + Vector3(0, 1.8, 0)]); tete.append([Bloc.cyl(0.13, 0.32, 8, 0.02, 0.2), q + Vector3(0, 3.7, 0)])
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.lod_bias = 4.0; add_child(mi)
	var me := ArrayMesh.new(); _surf(me, _noir, lamp); _surf(me, _m(Color(1.0, 0.7, 0.36), 0.0, 0.5, 4.0), tete); _pose(me, Vector3.ZERO)

## L'église et son cloître (l'abbaye de la ville haute), sur sa terrasse de pierre.
func _eglise() -> void:
	if not Cat.has("haut/eglise"): _eglise_code(); return
	var y: float = N.h_at(EGLISE.x, EGLISE.y) + 1.2; var k := 0.68; var b := Modeles.boite("haut/eglise")
	Modeles.pose(self, "haut/eglise", Vector3(EGLISE.x, y, EGLISE.y), 0.12, k)
	var me := ArrayMesh.new(); _surf(me, _pierre, [[_b(b.size.x * k + 2.0, 16.0, b.size.z * k + 2.0), Vector3(0, -8.0, 0)]])
	_pose(me, Vector3(EGLISE.x, y + 0.05, EGLISE.y), 0.12)

func _eglise_code() -> void:
	var me := ArrayMesh.new(); var t := _toit(24.0, 11.0, 9.0, 6.0); var pi := [[_b(24.0, 17.0, 11.0), Vector3(0, 0.5, 0)], [t[1], Transform3D()], [_b(7.0, 32.0, 7.0), Vector3(-14.5, 8.0, 0)]]
	for s in [-1.0, 1.0]: for i in 5: pi.append([_b(0.9, 8.0, 1.2), Vector3(-9.0 + i * 4.8, 3.5, s * 5.9)])
	var vit := []; for s in [-1.0, 1.0]: for i in 4: vit.append([_b(1.4, 4.6, 0.1), Vector3(-6.6 + i * 4.8, 5.0, s * 5.53)])
	var y := 24.0; var fl := []; var b := 3.9
	for k in 4:
		var a := PI / 2 * k + PI / 4; var c := a + PI / 2; var R := b * sqrt(2.0)
		fl.append([Vector3(cos(a) * R - 14.5, y, sin(a) * R), Vector3(cos(c) * R - 14.5, y, sin(c) * R), Vector3(-14.5, y + 13.0, 0), Vector3(cos((a + c) * 0.5), 0.3, sin((a + c) * 0.5))])
	var ab := []; for k in 4: ab.append([_b(1.5, 3.6, 0.1), Transform3D(Basis(Vector3.UP, PI / 2 * k), Vector3(-14.5, 19.5, 0) + Basis(Vector3.UP, PI / 2 * k) * Vector3(0, 0, 3.53))])
	_surf(me, _pierre, pi); _surf(me, Q._mat("maison_ardoise"), [[t[0], Transform3D()], [_tri(fl), Transform3D()]]); _surf(me, _m(Color(1.0, 0.55, 0.22), 0.0, 0.4, 1.4), vit)
	_surf(me, _noir, ab + [[_b(0.14, 2.4, 0.14), Vector3(-14.5, y + 14.0, 0)], [_b(1.2, 0.14, 0.14), Vector3(-14.5, y + 14.5, 0)]])
	var ho := []; for k in 2: ho.append([Bloc.cyl(1.3, 0.12, 28), Transform3D(Basis(Vector3.UP, PI / 2 * k * -1.0) * Basis(Vector3.RIGHT, PI / 2), Vector3(-14.5, 15.0, 0) + (Vector3(0, 0, 3.55) if k == 0 else Vector3(-3.55, 0, 0)))])
	_surf(me, _m(Color(1.0, 0.92, 0.74), 0.0, 0.5, 1.6), ho); _surf(me, _noir, [[_b(0.12, 1.0, 0.05), Transform3D(Basis(Vector3.BACK, 0.5), Vector3(-14.75, 15.4, 3.64))], [_b(0.16, 0.7, 0.05), Transform3D(Basis(Vector3.BACK, -1.2), Vector3(-14.2, 15.1, 3.64))]])
	_pose(me, Vector3(EGLISE.x, N.h_at(EGLISE.x, EGLISE.y) + 0.5, EGLISE.y), 0.12)

## Une poutre en treillis de a à b (section carrée c).
func _treillis(l: Array, a: Vector3, b: Vector3, c: float, pas: float) -> void:
	var d := (b - a).normalized(); var ba := Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT); var L := a.distance_to(b)
	for s in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]: l.append([_b(0.16, 0.16, L), Transform3D(ba, (a + b) * 0.5 + ba * Vector3(s.x * c * 0.5, s.y * c * 0.5, 0))])
	var n := int(L / pas)
	for i in n:
		var o := a + d * (pas * (i + 0.5)); var an := atan2(c, pas) * (1.0 if i % 2 == 0 else -1.0); var lg := sqrt(c * c + pas * pas)
		for s in [-1.0, 1.0]:
			l.append([_b(0.08, 0.08, lg), Transform3D(ba * Basis(Vector3.UP, an), o + ba * Vector3(0, s * c * 0.5, 0))]); l.append([_b(0.08, 0.08, lg), Transform3D(ba * Basis(Vector3.RIGHT, an), o + ba * Vector3(s * c * 0.5, 0, 0))])

## Une grue à tour : le mât reste, la flèche (tout ce qui est au-dessus de la couronne) tourne autour de lui.
func _grue(p: Vector3, k: float, yaw: float) -> Node3D:
	var bas := []; var haut := []; var mat := AABB(); var un := false
	for m in Modeles.mailles("haut/grue"):
		var b: AABB = m[1] * (m[0] as Mesh).get_aabb()
		if b.position.y > 38.6: haut.append(m)
		else:
			bas.append(m)
			if b.size.y > 35.0: mat = mat.merge(b) if un else b; un = true
	var axe := Vector3(mat.get_center().x, 0.0, mat.get_center().z); var dec := Transform3D(Basis(), -axe)
	for l in [bas, haut]:
		for i in l.size(): l[i] = [l[i][0], dec * l[i][1]]
	_pose(Modeles.fondre(bas), p).scale = Vector3.ONE * k
	var n := _pose(Modeles.fondre(haut), p, yaw); n.scale = Vector3.ONE * k
	var feu := ArrayMesh.new(); _surf(feu, G.act2.M.sky_red, [[Bloc.cyl(0.35, 0.5, 10), Vector3(0, 51.8, 0)], [Bloc.cyl(0.35, 0.5, 10), Vector3(37.0, 46.6, 0)]])
	var f := MeshInstance3D.new(); f.mesh = feu; f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.add_child(f)
	return n

func _grandes() -> void:
	var jaune := _m(Color(0.72, 0.47, 0.06), 0.3, 0.6); var gris := _m(Color(0.42, 0.43, 0.42), 0.2, 0.75); var rouge: Material = G.act2.M.sky_red
	for i in GRUES.size():
		var g: Array = GRUES[i]; var h: float = g[2]; var me := ArrayMesh.new(); var l := []
		if Cat.has("haut/grue"):
			var no := _grue(Vector3(g[0], N.h_at(g[0], g[1]) - 0.3, g[1]), h / 44.0, g[3])
			if i == 0: _fleche = no
			continue
		_treillis(l, Vector3(0, -3, 0), Vector3(0, h, 0), 1.8, 2.0); _surf(me, jaune, l); _surf(me, gris, [[_b(5, 4, 5), Vector3(0, -1.5, 0)]])
		var y: float = N.h_at(g[0], g[1]); _pose(me, Vector3(g[0], y, g[1]))
		var fl := ArrayMesh.new(); l = []
		_treillis(l, Vector3(1, 0.8, 0), Vector3(38, 0.8, 0), 1.3, 1.7); _treillis(l, Vector3(-1, 0.8, 0), Vector3(-13, 0.8, 0), 1.3, 1.7); _treillis(l, Vector3(0, 0, 0), Vector3(0, 7, 0), 1.1, 1.4)
		for q in [[Vector3(26, 1.5, 0)], [Vector3(-12, 1.5, 0)]]:
			var d: Vector3 = q[0] - Vector3(0, 7, 0); l.append([_b(0.09, 0.09, d.length()), Transform3D(Basis.looking_at(d.normalized()), Vector3(0, 7, 0) + d * 0.5)])
		_surf(fl, jaune, l); _surf(fl, gris, [[_b(3.0, 2.6, 1.6), Vector3(-11.5, -0.6, 0)], [_b(1.6, 1.9, 1.5), Vector3(1.6, -1.1, 1.3)]]); _surf(fl, _noir, [[_b(0.05, 15.0, 0.05), Vector3(24, -7, 0)], [_b(2.6, 0.25, 1.4), Vector3(24, -14.6, 0)]])
		_surf(fl, rouge, [[Bloc.cyl(0.35, 0.5, 10), Vector3(0, 7.4, 0)], [Bloc.cyl(0.35, 0.5, 10), Vector3(38, 1.8, 0)]])
		var n := _pose(fl, Vector3(g[0], y + h, g[1]), g[3])
		if i == 0: _fleche = n
	# le château d'eau : le nom de la ville peint dessus
	var y2: float = N.h_at(CHATEAU.x, CHATEAU.y); var ce := ArrayMesh.new()
	var vrai := Cat.has("haut/chateau_eau"); var yl := 33.7; var rl := 8.06
	if vrai:
		Modeles.pose(self, "haut/chateau_eau", Vector3(CHATEAU.x, y2 - 0.3, CHATEAU.y), 0.0, 1.08); yl = 32.6; rl = 8.35
		_surf(ce, gris, [[Bloc.cyl(10.0, 4.0, 40, 0.1), Vector3(0, -2.0, 0)]]); _surf(ce, rouge, [[Bloc.cyl(0.35, 0.6, 10), Vector3(0, 40.4, 0)]])
	else:
		_surf(ce, Q._mat("ville_beton"), [[Bloc.cyl(2.6, 27.0, 28, 0.02, 2.1), Vector3(0, 11.5, 0)], [Bloc.cyl(2.2, 5.0, 40, 0.02, 8.0), Vector3(0, 27.4, 0)], [Bloc.cyl(8.0, 6.2, 40, 0.1), Vector3(0, 33.0, 0)], [Bloc.cyl(8.4, 0.5, 40, 0.05), Vector3(0, 36.3, 0)], [Bloc.cyl(5.0, 1.6, 32, 0.1, 1.5), Vector3(0, 37.2, 0)]])
		_surf(ce, _m(Color(0.09, 0.2, 0.34), 0.0, 0.7), [[Bloc.cyl(8.03, 1.0, 40, 0.0), Vector3(0, 30.9, 0)]]); _surf(ce, rouge, [[Bloc.cyl(0.35, 0.6, 10), Vector3(0, 38.4, 0)]])
	_pose(ce, Vector3(CHATEAU.x, y2, CHATEAU.y), 0.0, true)
	var nom := "BELLEVIGNE"
	for k in nom.length():
		var a := (k - 4.5) * 0.17 + 1.35                # face au mini-golf
		var t := Label3D.new(); t.text = nom[k]; t.font = load("res://assets/fonts/BebasNeue.woff2"); t.font_size = 200; t.pixel_size = 0.0125; t.modulate = Color(0.10, 0.2, 0.34); t.outline_size = 0; t.shaded = true; t.double_sided = false
		t.position = Vector3(CHATEAU.x + sin(a) * rl, y2 + yl, CHATEAU.y + cos(a) * rl); t.rotation.y = a; add_child(t)
	# le pylône radio
	var y3: float = N.h_at(PYLONE.x, PYLONE.y); var py := ArrayMesh.new()
	if Cat.has("haut/pylone"): Modeles.pose(self, "haut/pylone", Vector3(PYLONE.x, y3 - 0.4, PYLONE.y), 0.3)
	else:
		var lp := []; _treillis(lp, Vector3(0, -2, 0), Vector3(0, 46, 0), 2.6, 3.0); _treillis(lp, Vector3(0, 46, 0), Vector3(0, 70, 0), 1.1, 1.8)
		_surf(py, _m(Color(0.62, 0.6, 0.57), 0.3, 0.6), lp); _surf(py, _m(Color(0.55, 0.09, 0.06), 0.2, 0.6), [[_b(2.75, 8.0, 2.75), Vector3(0, 41, 0)]]); _surf(py, gris, [[Bloc.cyl(1.4, 0.5, 20), Transform3D(Basis(Vector3.RIGHT, 1.4), Vector3(0, 52, 1.2))], [Bloc.cyl(1.1, 0.5, 20), Transform3D(Basis(Vector3.RIGHT, 1.6) , Vector3(0.6, 57, 1.1))]])
	_surf(py, rouge, [[Bloc.cyl(0.5, 0.7, 10), Vector3(0, 70.4, 0)], [Bloc.cyl(0.4, 0.6, 10), Vector3(1.5, 46.4, 0)], [Bloc.cyl(0.4, 0.6, 10), Vector3(-1.5, 46.4, 0)]]); _pose(py, Vector3(PYLONE.x, y3, PYLONE.y), 0.3)

## Les immeubles : la façade des tours (tower.gdshader), et sur les toits : cages d'ascenseur, antennes, linge, une réclame.
func _barres() -> void:
	var vraies := Cat.has("haut/barre")
	var textes := ["DUFOUR ÉLECTROMÉNAGER\nÇA ASPIRE, ÇA DURE", "LE COSMOS\nBOWLING · 8 PISTES", "RÉSIDENCE BELLEVUE\nIL RESTE DES APPARTEMENTS"]
	for i in BARRES.size():
		var b: Array = BARRES[i]; var f: Array = G.act2.FACADES[b[5]]; var m := ShaderMaterial.new(); m.shader = load("res://shaders/tower.gdshader")
		m.set_shader_parameter("fac", G.level.tex(f[0] + "_diff")); m.set_shader_parameter("grid", Vector2(f[1], 12.0)); m.set_shader_parameter("win", f[2]); m.set_shader_parameter("seed", 4.1 + i * 2.3)
		m.set_shader_parameter("broken", 0.06); m.set_shader_parameter("fire", 1.0 if i == 1 else 0.0); m.set_shader_parameter("fire_y", 6.0); m.set_shader_parameter("allume", 0.16)
		var h: float = b[4]
		if vraies: _immeuble(i, textes); continue
		var me := ArrayMesh.new(); _surf(me, m, [[_b(b[2], h + 8.0, b[3]), Vector3.ZERO]])
		var y: float = N.h_at(b[0], b[1]); var p := Vector3(b[0], y + h * 0.5 - 4.0, b[1]); _pose(me, p, b[6])
		var to := ArrayMesh.new(); var gr := []; var no := []; var long: bool = b[3] > b[2]; var Lg: float = maxf(b[2], b[3])
		for k in 3: gr.append([_b(4.0, 2.8, 4.0), Vector3(0, 1.4, (k - 1) * Lg * 0.32) if long else Vector3((k - 1) * Lg * 0.32, 1.4, 0)])
		for s in [-1.0, 1.0]: gr.append([_b(b[2], 1.0, 0.3), Vector3(0, 0.5, s * (b[3] * 0.5 - 0.15))]); gr.append([_b(0.3, 1.0, b[3]), Vector3(s * (b[2] * 0.5 - 0.15), 0.5, 0)])
		for k in 7:
			var q: Vector3 = Vector3(sin(k * 2.4) * b[2] * 0.36, 0, cos(k * 1.7) * b[3] * 0.4); no.append([_b(0.07, 4.2, 0.07), q + Vector3(0, 2.1, 0)])
			for j in 4: no.append([_b(0.9 - j * 0.12, 0.05, 0.05), q + Vector3(0, 4.1 - j * 0.28, 0)])
		_surf(to, Q._mat("ville_beton"), gr); _surf(to, _noir, no); _pose(to, Vector3(p.x, y + h, p.z), b[6])
		if i in [0, 3, 4]: _reclame(i, b, b[2], y, h, textes)                     # la réclame regarde la ville

## Un vrai immeuble (Sketchfab) à la hauteur voulue, sa couleur de façade, et ses antennes.
func _immeuble(i: int, textes: Array) -> void:
	var b: Array = BARRES[i]; var h: float = minf(b[4], 46.0); var k := h / 34.0; var y: float = N.h_at(b[0], b[1])
	var couche: bool = b[2] > b[3]
	var n := Modeles.pose(self, "haut/barre", Vector3(b[0], y - 0.6, b[1]), b[6] + (PI / 2.0 if couche else 0.0), k)
	var t: Color = [Color(0.72, 0.70, 0.66), Color(0.66, 0.58, 0.50), Color(0.74, 0.70, 0.58), Color(0.60, 0.63, 0.66), Color(0.70, 0.66, 0.62), Color(0.66, 0.54, 0.48)][i]
	for g in n.find_children("*", "MeshInstance3D", true, false):
		for s in g.mesh.get_surface_count():
			var m = g.mesh.surface_get_material(s)
			if m is BaseMaterial3D: m = m.duplicate(); m.albedo_color = t; g.set_surface_override_material(s, m)
	var bo := Modeles.boite("haut/barre"); var socle := ArrayMesh.new()
	_surf(socle, Q._mat("ville_beton"), [[_b(bo.size.x * k + 1.0, 8.0, bo.size.z * k + 1.0), Vector3(0, -4.0, 0)]]); _pose(socle, Vector3(b[0], y - 0.4, b[1]), b[6] + (PI / 2.0 if couche else 0.0))
	if i in [0, 3, 4]: _reclame(i, b, bo.size.x * k, y, h - 1.0, textes)

func _reclame(i: int, b: Array, l: float, y: float, h: float, textes: Array) -> void:
	var cote := -signf(b[0] - 28.0); var n := Node3D.new(); n.position = Vector3(b[0] + cote * (l * 0.5 - 1.6), y + h + 1.0, b[1]); n.rotation.y = cote * PI / 2.0; add_child(n)
	var pa := ArrayMesh.new(); var cad := [[_b(18.4, 0.25, 0.3), Vector3(0, 2.0, 0)], [_b(18.4, 0.25, 0.3), Vector3(0, 8.0, 0)]]
	for k in 6: cad.append([_b(0.2, 8.2, 0.2), Vector3(-9.0 + k * 3.6, 4.0, -0.25)])
	_surf(pa, _noir, cad); _surf(pa, _m([Color(0.55, 0.08, 0.06), Color(0.07, 0.09, 0.26), Color(0.82, 0.78, 0.66)][[0, 3, 4].find(i)], 0.0, 0.6), [[_b(18.0, 5.8, 0.12), Vector3(0, 5.0, 0)]])
	var mi := MeshInstance3D.new(); mi.mesh = pa; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.add_child(mi)
	var t := Label3D.new(); t.text = textes[[0, 3, 4].find(i)]; t.font = load("res://assets/fonts/BebasNeue.woff2"); t.font_size = 170; t.pixel_size = 0.0118; t.outline_size = 0; t.position = Vector3(0, 5.0, 0.08); t.shaded = false; t.double_sided = false
	t.modulate = [Color(0.95, 0.9, 0.78), Color(1.0, 0.82, 0.35), Color(0.12, 0.2, 0.3)][[0, 3, 4].find(i)]; n.add_child(t)

## Les banderoles au-dessus des routes, entre deux mâts (posés dans stamp).
const BANDEROLES := [[-111.0, 14.6, 4.6, "MINI-GOLF DES PINS   ·   TOUT DROIT, ÇA GRIMPE", Color(0.10, 0.30, 0.16), 0.0], [-111.0, 58.0, 4.6, "FÊTE DU BOURG   ·   SAMEDI 13 JUIN   ·   ANNULÉE", Color(0.62, 0.10, 0.08), 0.0], [171.0, 40.0, 4.6, "CENTRE-VILLE   ·   VOS COMMERÇANTS VOUS ATTENDENT", Color(0.10, 0.18, 0.42), 0.0]]
static func stamp() -> void:
	for b in BANDEROLES:
		for s in [-1.0, 1.0]: Grid.add_mince(b[0] + s * b[2] - 0.08, b[1] - 0.08, b[0] + s * b[2] + 0.08, b[1] + 0.08, 6.4, Grid.M_METAL)

func _banderoles() -> void:
	for b in BANDEROLES:
		var y := minf(Rues.floor_y(b[0] - b[2], b[1]), Rues.floor_y(b[0] + b[2], b[1])); var me := ArrayMesh.new(); var fer := []
		for s in [-1.0, 1.0]: fer.append([Bloc.cyl(0.07, 6.6, 12), Vector3(s * b[2], 3.3, 0)])
		for h in [5.05, 6.35]: fer.append([_b(b[2] * 2.0, 0.015, 0.015), Vector3(0, h, 0)])
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var n := 24; var w: float = b[2] * 2.0 - 0.7
		var P := func(i: int, h: float) -> Vector3: var u := float(i) / n; return Vector3((u - 0.5) * w, h - 0.10 * 4.0 * u * (1.0 - u), 0.05 * sin(u * 19.0))
		for i in n: Bloc._quad(st, P.call(i, 5.12), P.call(i + 1, 5.12), P.call(i + 1, 6.3), P.call(i, 6.3), Vector3(0, 0, 1))
		var toile := _m(b[4], 0.0, 0.9); toile.cull_mode = BaseMaterial3D.CULL_DISABLED
		_surf(me, _noir, fer); _surf(me, toile, [[st.commit(), Transform3D()]]); _pose(me, Vector3(b[0], y, b[1]), 0.0, true)
		for s in [1.0, -1.0]:
			var t := Label3D.new(); t.text = b[3]; t.font = load("res://assets/fonts/BebasNeue.woff2"); t.font_size = 120; t.outline_size = 0; t.shaded = true; t.double_sided = false; t.modulate = Color(0.93, 0.9, 0.82)
			t.pixel_size = minf(0.0052, (w - 0.7) / (t.font.get_string_size(b[3], HORIZONTAL_ALIGNMENT_LEFT, -1, 120).x)); t.position = Vector3(b[0], y + 5.65, b[1] + s * 0.075); t.rotation.y = 0.0 if s > 0.0 else PI; add_child(t)

func build(quartiers: Quartiers, nature) -> void:
	Q = quartiers; N = nature
	_noir = _m(Color(0.05, 0.05, 0.055), 0.4, 0.6); _verre = _m(Color(0.04, 0.05, 0.06), 0.0, 0.12); _allume = _m(Color(1.0, 0.68, 0.34), 0.0, 0.5, 2.2); _pierre = Q._mat("maison_soubassement")
	_pierre = _pierre.duplicate()
	if _pierre is ShaderMaterial: _pierre.set_shader_parameter("teinte", Color(0.62, 0.58, 0.5))
	else: _pierre.albedo_color = Color(0.62, 0.58, 0.5)
	_ville_haute(); _eglise(); _grandes(); _barres(); _banderoles()

func tick(dt: float) -> void:
	_t += dt
	if _fleche: _fleche.rotation.y = 0.9 + 0.10 * sin(_t * 0.11) + 0.02 * sin(_t * 0.53)
