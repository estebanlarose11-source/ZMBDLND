class_name Feux
extends Node3D
## Les feux de circulation (français) aux grands carrefours : le courant revient par à-coups, ils sont tous passés à
## l'orange clignotant. Certains grésillent, d'autres sont morts. Aux deux carrefours du centre, des guirlandes de
## fête tendues entre les potences. Un poteau = un petit obstacle rond (Grid.add_mince).

## carrefour : x, z, demi-chaussée en x, en z, nombre de poteaux (2 ou 4), guirlande
const CARREFOURS := [[29.0, 25.0, 6.0, 6.0, 4, true], [29.0, 85.0, 6.0, 6.0, 4, true], [89.0, 25.0, 6.0, 6.0, 2, false], [89.0, 85.0, 6.0, 6.0, 2, false],
	[-31.0, 25.0, 6.0, 6.0, 2, false], [-31.0, 85.0, 6.0, 6.0, 2, false], [29.0, 145.0, 6.0, 6.0, 2, false],
	[-111.0, 25.0, 3.0, 3.5, 4, false], [-111.0, 85.0, 3.0, 3.5, 2, false], [171.0, 25.0, 3.0, 3.5, 2, false], [171.0, 85.0, 3.0, 3.5, 4, true], [171.0, 157.0, 3.0, 3.5, 2, false]]
const MAT_H := 5.6

static var _poteaux: Array = []         # [x, z, quart de tour, carrefour, largeur de la chaussée]

## Le poteau k d'un carrefour : à droite de la voie qui arrive. S'il y a déjà quelque chose là, on se décale.
static func poteaux() -> Array:
	return _poteaux

static func stamp() -> void:
	_poteaux.clear()
	for i in CARREFOURS.size():
		var c: Array = CARREFOURS[i]
		for k in ([0, 1, 2, 3] if c[4] == 4 else [0, 2]):
			var s: Vector2 = [Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1)][k]
			for e in [[0.55, 0.55], [0.55, 1.4], [1.4, 0.55], [1.3, 1.3], [0.55, 2.4], [2.4, 0.55]]:
				var x: float = c[0] + s.x * (c[2] + e[0]); var z: float = c[1] + s.y * (c[3] + e[1])
				var libre := true
				for d in [Vector2(0, 0), Vector2(0.45, 0), Vector2(-0.45, 0), Vector2(0, 0.45), Vector2(0, -0.45)]:
					if not Grid.walkable(Grid.cell_at(x + d.x, z + d.y)): libre = false
				if not libre: continue
				_poteaux.append([x, z, k, i, c[2] if k % 2 == 0 else c[3]])
				Grid.add_mince(x - 0.09, z - 0.09, x + 0.09, z + 0.09, MAT_H, Grid.M_METAL)
				break

var _oranges: Array = []               # un orange par phase : allumé, éteint
var _malade: StandardMaterial3D        # celui qui grésille
var _lum: Array = []                   # [lumière, phase]
var _t := 0.0

func _m(c: Color, met := 0.0, r := 0.5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.metallic = met; m.roughness = r
	return m

func _orange() -> StandardMaterial3D:
	var m := _m(Color(0.55, 0.24, 0.02), 0.0, 0.3); m.emission_enabled = true; m.emission = Color(1.0, 0.46, 0.04); m.emission_energy_multiplier = 0.0
	return m

func _surf(me: ArrayMesh, mat: Material, l: Array) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for e in l: st.append_from(e[0], 0, e[1])
	st.commit(me); me.surface_set_material(me.get_surface_count() - 1, mat)

## Un feu complet : le mât, la potence au-dessus de la route, une grosse tête en haut, une petite à hauteur de voiture.
## Pied à l'origine, la potence vers −X, les feux regardent +Z.
func _modele(portee: float, ora: Material) -> ArrayMesh:
	var me := ArrayMesh.new()
	var T := func(p: Vector3, r := Vector3.ZERO) -> Transform3D: return Transform3D(Basis.from_euler(r), p)
	if Cat.has("rue/feu_tete") and Cat.has("rue/feu_mat"):              # de vrais feux (Sketchfab) : le mât, la potence, deux têtes
		var mat: Array = Modeles.mailles("rue/feu_mat")[0]; var tete: Array = Modeles.mailles("rue/feu_tete")[0]; var o := []; var l := []; var et := []
		l.append([mat[0], mat[1]])
		l.append([mat[0], Transform3D(Basis(Vector3.BACK, PI / 2.0).scaled_local(Vector3(0.62, portee / MAT_H, 0.62)), Vector3(0, MAT_H - 0.22, 0)) * mat[1]])
		for q in [[Vector3(-portee + 0.25, MAT_H - 1.02, 0.21), 1.32], [Vector3(0.0, 2.2, 0.21), 0.9]]:
			var k: float = q[1]; et.append([tete[0], Transform3D(Basis().scaled(Vector3.ONE * k), q[0]) * tete[1]])
			o.append([Bloc.cyl(0.092 * k, 0.012 * k, 20, 0.003), T.call(q[0] + Vector3(0, 0.383, 0.082) * k, Vector3(PI / 2, 0, 0))])
		var acier: Material = mat[0].surface_get_material(0)
		if _mfeu == null:
			_mfeu = acier.duplicate(); (_mfeu as BaseMaterial3D).albedo_color = Color(0.5, 0.5, 0.5)      # rouge et vert éteints
			(_mfeu as BaseMaterial3D).emission_enabled = false
		_surf(me, acier, l); _surf(me, _mfeu, et); _surf(me, ora, o)
		return me
	var fer := [[Bloc.cyl(0.075, MAT_H, 14, 0.004, 0.055), T.call(Vector3(0, MAT_H * 0.5, 0))], [Bloc.cyl(0.15, 0.05, 16), T.call(Vector3(0, 0.025, 0))], [Bloc.box(Vector3(0.17, 0.5, 0.13), 0.01), T.call(Vector3(0, 0.85, -0.02))],
		[Bloc.cyl(0.045, portee, 12, 0.004, 0.035), T.call(Vector3(-portee * 0.5, MAT_H - 0.12, 0), Vector3(0, 0, PI / 2))], [Bloc.cyl(0.018, 1.25, 8), T.call(Vector3(-0.45, MAT_H - 0.52, 0), Vector3(0, 0, -PI / 4))]]
	var noir := []; var rouge := []; var vert := []; var orange := []; var blanc := []
	for q in [[Vector3(-portee + 0.15, MAT_H - 0.42, 0.10), 1.0], [Vector3(0.0, 2.55, 0.17), 0.62]]:
		var k: float = q[1]; var o: Vector3 = q[0]
		noir.append([Bloc.box(Vector3(0.34, 0.98, 0.17) * k, 0.03 * k), T.call(o)])
		blanc.append([Bloc.box(Vector3(0.52, 1.18, 0.012) * k, 0.004), T.call(o - Vector3(0, 0, 0.088 * k))])
		noir.append([Bloc.box(Vector3(0.485, 1.145, 0.013) * k, 0.004), T.call(o - Vector3(0, 0, 0.084 * k))])
		noir.append([Bloc.box(Vector3(0.523, 1.183, 0.02) * k, 0.004), T.call(o - Vector3(0, 0, 0.1 * k))])
		for j in 3:
			var p := o + Vector3(0, (0.3 - 0.3 * j) * k, 0.086 * k)
			[rouge, orange, vert][j].append([Bloc.cyl(0.105 * k, 0.02 * k, 18, 0.004), T.call(p, Vector3(PI / 2, 0, 0))])
			for a in 7:                    # la visière
				var an := -0.15 + (PI + 0.3) * a / 6.0
				noir.append([Bloc.box(Vector3(0.068, 0.006, 0.17) * k, 0.0), T.call(p + Vector3(cos(an) * 0.122, sin(an) * 0.122, 0.08) * k, Vector3(0, 0, an + PI / 2))])
	_surf(me, _fer, fer); _surf(me, _noir, noir); _surf(me, _blanc, blanc); _surf(me, _rouge, rouge); _surf(me, _vert, vert); _surf(me, ora, orange)
	return me

var _mfeu: Material
var _fer: StandardMaterial3D
var _noir: StandardMaterial3D
var _blanc: StandardMaterial3D
var _rouge: StandardMaterial3D
var _vert: StandardMaterial3D

func build() -> void:
	_fer = _m(Color(0.23, 0.26, 0.25), 0.6, 0.5); _noir = _m(Color(0.03, 0.03, 0.032), 0.0, 0.55); _blanc = _m(Color(0.75, 0.75, 0.72), 0.0, 0.5)
	_rouge = _m(Color(0.16, 0.015, 0.012), 0.0, 0.18); _vert = _m(Color(0.012, 0.09, 0.05), 0.0, 0.18)
	_oranges = [_orange(), _orange(), _orange()]; _malade = _orange()
	var lots := {}
	for n in _poteaux.size():
		var e: Array = _poteaux[n]
		var ph: int = 3 if n % 7 == 4 else int(e[3]) % 3
		var cle := Vector2(e[4], ph)
		if not lots.has(cle): lots[cle] = []
		lots[cle].append(Transform3D(Basis(Vector3.UP, PI / 2 * int(e[2])), Vector3(e[0], Rues.floor_y(e[0], e[1]), e[1])))
	for cle in lots:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _modele(clampf(cle.x * 0.75, 2.4, 4.4), _malade if cle.y == 3 else _oranges[cle.y])
		mm.instance_count = lots[cle].size()
		for i in lots[cle].size(): mm.set_instance_transform(i, lots[cle][i])
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.lod_bias = 3.0; add_child(mi)
	for i in CARREFOURS.size():
		var c: Array = CARREFOURS[i]
		var o := OmniLight3D.new(); o.light_color = Color(1.0, 0.5, 0.1); o.omni_range = 10.0; o.light_energy = 0.0; o.omni_attenuation = 1.3
		o.position = Vector3(c[0], 4.6, c[1]); o.distance_fade_enabled = true; o.distance_fade_begin = 55.0; o.distance_fade_length = 20.0; add_child(o)
		_lum.append([o, i % 3])
		if c[5]: _guirlande(i)

## Une guirlande d'ampoules et de fanions entre les mâts d'un carrefour : la fête du bourg n'a jamais eu lieu.
func _guirlande(i: int) -> void:
	var p: Array = _poteaux.filter(func(e): return e[3] == i)
	if p.size() < 4: return
	var cable := []; var amp := [[], []]; var fan := [[], [], []]
	for k in 4:
		for q in [(k + 1) % 4] + ([k + 2] if k < 2 else []):
			var a := Vector3(p[k][0], MAT_H + 0.02, p[k][1]); var b := Vector3(p[q][0], MAT_H + 0.02, p[q][1])
			var L := a.distance_to(b); var n := int(L / 0.6); var av := a
			for j in range(1, n + 1):
				var t := float(j) / n; var c := a.lerp(b, t) - Vector3(0, 0.055 * L * 4.0 * t * (1.0 - t), 0)
				var d := (c - av); var ba := Basis.looking_at(d.normalized())
				cable.append([Bloc.box(Vector3(0.012, 0.012, d.length()), 0.0), Transform3D(ba, (c + av) * 0.5)])
				if j < n:
					if j % 2 == 0: amp[0 if (j * 7 + k) % 5 < 3 else 1].append([Bloc.cyl(0.035, 0.07, 8), Transform3D(Basis(), c - Vector3(0, 0.05, 0))])
					else:
						var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
						Bloc._tri(st, Vector3(0, 0, -0.12), Vector3(0, 0, 0.12), Vector3(0, -0.3, 0), Vector3(1, 0, 0)); fan[j % 3].append([st.commit(), Transform3D(ba, c)])
				av = c
	var me := ArrayMesh.new(); var ma := _m(Color(0.9, 0.7, 0.4)); ma.emission_enabled = true; ma.emission = Color(1.0, 0.72, 0.36); ma.emission_energy_multiplier = 3.0
	_surf(me, _noir, cable); _surf(me, ma, amp[0]); _surf(me, _m(Color(0.25, 0.23, 0.2), 0.0, 0.2), amp[1])
	for k in 3:
		var mf := _m([Color(0.12, 0.2, 0.42), Color(0.72, 0.7, 0.64), Color(0.5, 0.07, 0.06)][k], 0.0, 0.9); mf.cull_mode = BaseMaterial3D.CULL_DISABLED; _surf(me, mf, fan[k])
	var mi := MeshInstance3D.new(); mi.mesh = me; mi.visibility_range_end = 130.0; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)

func tick(dt: float) -> void:
	_t += dt
	var on := [0.0, 0.0, 0.0]
	for k in 3:
		on[k] = 1.0 if fposmod(_t * 0.95 + k * 0.37, 1.0) < 0.5 else 0.0
		_oranges[k].emission_energy_multiplier = 7.0 * on[k]
	_malade.emission_energy_multiplier = 7.0 * (1.0 if sin(_t * 31.0) * sin(_t * 7.3) * sin(_t * 1.7) > 0.12 else 0.0)
	for e in _lum: e[0].light_energy = 1.5 * on[e[1]]
