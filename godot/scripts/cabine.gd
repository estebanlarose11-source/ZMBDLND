class_name Cabine
extends Node3D
## L'intérieur de l'hélicoptère, pour la scène finale : z vers le nez, x vers la porte ouverte (à droite), sol à y = 0.
## Deux banquettes de toile face à face, arceaux, capitons, soute, deux sièges de pilotage devant le tableau de bord.

var t := 0.0
var cap := Vector3(3.0, 0.35, 15.0)     # il file au-dessus de la ville
var _voy: StandardMaterial3D

func _m(c: Color, r := 0.7, me := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c; m.roughness = r; m.metallic = me
	return m

func _p(mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh; n.material_override = mat
	n.position = pos; n.rotation = rot; n.scale = scl
	n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(n)
	return n

func _b(x: float, y: float, z: float) -> Mesh: return Bloc.box(Vector3(x, y, z), minf(0.02, minf(x, minf(y, z)) * 0.3))
func _c(r: float, h: float) -> Mesh:
	var c := CylinderMesh.new(); c.top_radius = r; c.bottom_radius = r; c.height = h; c.radial_segments = 12
	return c

func _init() -> void:
	var tole := _m(Color(0.17, 0.185, 0.16), 0.62, 0.25)
	var arceau := _m(Color(0.12, 0.13, 0.115), 0.5, 0.35)
	var noir := _m(Color(0.035, 0.037, 0.04), 0.75)
	var alu := _m(Color(0.42, 0.43, 0.43), 0.38, 0.8)
	var toile := _m(Color(0.30, 0.10, 0.06), 0.95)
	var capiton := _m(Color(0.20, 0.215, 0.19), 0.96)
	var sangle := _m(Color(0.09, 0.09, 0.08), 0.9)
	# plancher strié, plafond, cloison du fond
	_p(_b(2.7, 0.08, 5.0), _m(Color(0.10, 0.105, 0.10), 0.55, 0.4), Vector3(0, -0.04, 0.6))
	for i in 24: _p(_b(2.5, 0.012, 0.03), alu, Vector3(0, 0.006, -1.7 + i * 0.13))
	_p(_b(2.7, 0.08, 5.0), tole, Vector3(0, 1.92, 0.6))
	_p(_b(2.7, 1.95, 0.08), tole, Vector3(0, 0.96, -1.86))
	# côté gauche : bas plein, bandeau de hublots, haut plein
	for a in [[0.45, 0.95], [1.72, 0.42]]: _p(_b(0.08, a[1], 5.0), tole, Vector3(-1.34, a[0], 0.6))
	for z in [-1.72, -0.55, 0.62, 1.75, 3.0]: _p(_b(0.1, 0.65, 0.34), tole, Vector3(-1.34, 1.22, z))
	var vitre := _m(Color(0.25, 0.32, 0.36, 0.16), 0.05)
	vitre.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_p(_b(0.02, 0.65, 4.8), vitre, Vector3(-1.36, 1.22, 0.6))
	# côté droit : la porte grande ouverte entre deux montants
	for zz in [[-1.45, 0.75], [2.35, 1.5]]: _p(_b(0.08, 1.95, zz[1]), tole, Vector3(1.34, 0.96, zz[0]))
	_p(_b(0.1, 0.2, 2.7), tole, Vector3(1.34, 1.84, 0.25))
	_p(_c(0.022, 2.6), alu, Vector3(1.26, 1.70, 0.25), Vector3(PI / 2, 0, 0))       # rail
	_p(_c(0.02, 0.9), alu, Vector3(1.28, 1.15, -1.0))                               # poignée de porte
	for i in 6: _p(_b(0.03, 0.01, 0.2), _m(Color(0.75, 0.6, 0.08), 0.7), Vector3(1.27, 0.008, -0.9 + i * 0.45))
	# arceaux et capitons du plafond et des côtés
	for z in [-1.55, -0.75, 0.05, 0.85, 1.65]:
		_p(_b(2.6, 0.07, 0.06), arceau, Vector3(0, 1.85, z))
		_p(_b(0.07, 1.9, 0.06), arceau, Vector3(-1.28, 0.95, z))
	for i in 4:
		for k in 3: _p(_b(0.78, 0.05, 0.68), capiton, Vector3(-0.85 + k * 0.85, 1.87, -1.15 + i * 0.8))
	for k in 3: _p(_b(0.8, 0.7, 0.05), capiton, Vector3(-0.85 + k * 0.85, 1.35, -1.8))
	# faisceaux et tuyaux
	for k in 4: _p(_c(0.012 + 0.004 * (k % 2), 4.6), [noir, alu, noir, toile][k], Vector3(-1.16 + 0.05 * k, 1.80, 0.6), Vector3(PI / 2, 0, 0))
	# banquettes : tubes, assise et dossier de toile, sangles
	for s in [[-1.42, 1.0], [0.98, -1.0]]:
		var z0: float = s[0]; var f: float = s[1]
		_p(_b(2.1, 0.05, 0.46), toile, Vector3(0, 0.43, z0))
		_p(_b(2.1, 0.62, 0.035), toile, Vector3(0, 0.83, z0 - f * 0.26), Vector3(f * -0.09, 0, 0))
		for y in [[0.43, 0.23], [1.14, -0.29], [0.43, -0.23]]:
			_p(_c(0.018, 2.16), alu, Vector3(0, y[0], z0 + f * y[1]), Vector3(0, 0, PI / 2))
		for x in [-1.0, -0.33, 0.33, 1.0]:
			_p(_c(0.016, 0.43), alu, Vector3(x, 0.215, z0 + f * 0.2))
			_p(_c(0.016, 0.43), alu, Vector3(x, 0.215, z0 - f * 0.2))
			_p(_b(0.045, 0.66, 0.012), sangle, Vector3(x * 0.98, 0.84, z0 - f * 0.235), Vector3(f * -0.09, 0, 0))
	# la mallette du vaccin au milieu, sanglée ; une caisse de secours
	_p(_b(0.46, 0.17, 0.32), _m(Color(0.62, 0.64, 0.65), 0.35, 0.7), Vector3(-0.72, 0.09, -0.2), Vector3(0, 0.3, 0))
	_p(_b(0.05, 0.19, 0.34), sangle, Vector3(-0.72, 0.095, -0.2), Vector3(0, 0.3, 0))
	_p(_b(0.5, 0.34, 0.34), _m(Color(0.55, 0.09, 0.07), 0.6), Vector3(-1.02, 1.1, -1.6))
	for q in [_b(0.16, 0.045, 0.01), _b(0.045, 0.16, 0.01)]: _p(q, _m(Color(0.9, 0.9, 0.88), 0.7), Vector3(-1.02, 1.1, -1.425))
	# poste de pilotage : sièges, tableau de bord allumé, pare-brise
	for x in [-0.55, 0.55]:
		_p(_b(0.52, 0.12, 0.5), noir, Vector3(x, 0.42, 2.15))
		_p(_b(0.52, 0.72, 0.12), noir, Vector3(x, 0.82, 1.88), Vector3(-0.1, 0, 0))
		_p(_b(0.3, 0.2, 0.1), noir, Vector3(x, 1.28, 1.84), Vector3(-0.1, 0, 0))
		_p(_c(0.022, 0.55), noir, Vector3(x, 0.42, 2.62), Vector3(-0.25, 0, 0))
	_p(_b(2.2, 0.42, 0.3), noir, Vector3(0, 0.86, 3.0), Vector3(0.3, 0, 0))
	_p(_b(0.34, 0.5, 0.9), noir, Vector3(0, 0.38, 2.55))
	for i in 10:
		var e := _m(Color(0.02, 0.05, 0.04), 0.3); e.emission_enabled = true
		e.emission = [Color(0.2, 0.9, 0.55), Color(0.35, 0.7, 1.0), Color(1.0, 0.6, 0.15)][i % 3]; e.emission_energy_multiplier = 0.5
		_p(_b(0.15, 0.13, 0.01), e, Vector3(-0.92 + (i % 5) * 0.2 + (1.04 if i % 5 > 2 else 0.0) * 0.6, 0.96 - 0.17 * (i / 5), 2.86 + 0.05 * (i / 5) * -1.0), Vector3(0.3, 0, 0))
	for x in [-1.3, 0.0, 1.3]: _p(_b(0.07, 1.15, 0.07), arceau, Vector3(x, 1.4, 2.95), Vector3(-0.35, 0, 0))
	# lumières : rouge de nuit au plafond, lueur froide de la porte, tableau de bord
	for d in [[Vector3(0, 1.72, -0.2), Color(1.0, 0.36, 0.24), 0.9, 3.4], [Vector3(1.9, 1.3, 0.2), Color(0.62, 0.76, 1.0), 1.1, 4.0], [Vector3(0, 1.2, 2.6), Color(0.45, 1.0, 0.8), 0.35, 1.6]]:
		var o := OmniLight3D.new()
		o.position = d[0]; o.light_color = d[1]; o.light_energy = d[2]; o.omni_range = d[3]; o.shadow_enabled = false
		add_child(o)
	_voy = _m(Color(0.3, 0.02, 0.01), 0.4); _voy.emission_enabled = true; _voy.emission = Color(1.0, 0.25, 0.12); _voy.emission_energy_multiplier = 2.0
	_p(_b(0.3, 0.03, 0.12), _voy, Vector3(0, 1.80, -0.2))

func avance(dt: float) -> void:
	t += dt
	position += cap * dt
	rotation = Vector3(0.035 + sin(t * 0.5) * 0.008, rotation.y, sin(t * 0.37) * 0.022)       # il porte, sans jamais secouer l'image
