class_name Aspire
extends RefCounted
## L'Aspire Z : l'aspirateur du bowling refait par Gégé, l'homme d'entretien. Cuve d'atelier, tube chromé, gros embout
## caoutchouté à crocs, bocal en verre où tourne ce qu'il a avalé. Repère : la main droite à l'origine, +Y vers
## l'embout, +Z vers le haut, X à droite.

static func _m(c: Color, me := 0.0, r := 0.5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.metallic = me; m.roughness = r
	return m

static func _p(n: Node3D, mesh: Mesh, m: Material, p: Vector3, b := Basis(), nom := "") -> MeshInstance3D:
	var i := MeshInstance3D.new(); i.mesh = mesh; i.material_override = m; i.transform = Transform3D(b, p)
	if nom != "": i.name = nom
	n.add_child(i)
	return i

static func _cone(bas: float, haut: float, h: float, seg := 28) -> CylinderMesh:
	var c := CylinderMesh.new(); c.bottom_radius = bas; c.top_radius = haut; c.height = h; c.radial_segments = seg; c.rings = 1
	return c

static func _tore(r: float, e: float) -> TorusMesh:
	var t := TorusMesh.new(); t.inner_radius = r - e; t.outer_radius = r + e; t.rings = 28; t.ring_segments = 10
	return t

const TUYAU_HAUT := Vector3(0.15, 0.45, -0.19)          # la prise du haut dans le modèle
const TUYAU_TOUR := 0.0
static func modele() -> Node3D:
	var n := Node3D.new()
	var chrome := _m(Color(0.72, 0.74, 0.76), 1.0, 0.18); var noir := _m(Color(0.035, 0.035, 0.04), 0.0, 0.55); var rouge := _m(Color(0.46, 0.035, 0.03), 0.15, 0.32)
	var laiton := _m(Color(0.80, 0.56, 0.24), 0.95, 0.3); var gomme := _m(Color(0.05, 0.05, 0.055), 0.0, 0.85); var os := _m(Color(0.78, 0.76, 0.70), 0.9, 0.35)
	var ax := Basis(Vector3.RIGHT, PI / 2.0)                      # un cylindre debout devient vertical (Z)
	# poignée, gâchette, corps
	_p(n, Bloc.box(Vector3(0.034, 0.046, 0.13), 0.012), noir, Vector3(0, 0.0, -0.005), Basis(Vector3.RIGHT, 0.18))
	_p(n, Bloc.box(Vector3(0.012, 0.012, 0.04), 0.004), rouge, Vector3(0, 0.036, 0.022))
	var corps := Cat.has("objet/aspi_cuve")
	if corps:                                                       # le vrai aspirateur d'atelier (Sketchfab), repeint en rouge : cuve, sangles, poignée
		var peints := {}
		for m in Modeles.mailles("objet/aspi_cuve"):
			var me := MeshInstance3D.new(); me.mesh = m[0]; me.transform = Transform3D(Basis.from_scale(Vector3(0.88, 1.08, 0.88)), Vector3(-0.0725 * 0.88, -0.185, 0.135 + 0.08 * 0.88)) * m[1]
			for s in me.mesh.get_surface_count():
				var mt := me.mesh.surface_get_material(s)
				if not peints.has(mt): peints[mt] = mt.duplicate(); if mt is BaseMaterial3D: peints[mt].albedo_color = Color(0.62, 0.13, 0.12)
				me.set_surface_override_material(s, peints[mt])
			n.add_child(me)
		_p(n, _cone(0.046, 0.032, 0.07), noir, Vector3(0, 0.185, 0.115), Basis(Vector3.RIGHT, -0.45))
	else:
		_p(n, _cone(0.074, 0.080, 0.30), rouge, Vector3(0, 0.02, 0.135)); _p(n, _cone(0.05, 0.074, 0.05), noir, Vector3(0, -0.155, 0.135)); _p(n, _cone(0.080, 0.034, 0.07), noir, Vector3(0, 0.205, 0.135))
	for y in ([] if corps else [-0.12, 0.03, 0.165]): _p(n, _tore(0.079, 0.0045), chrome, Vector3(0, y, 0.135))
	for k in (0 if corps else 10): _p(n, Bloc.box(Vector3(0.006, 0.05, 0.004), 0.001), noir, Vector3(0.0785 * sin(k * TAU / 10.0), -0.075, 0.135 + 0.0785 * cos(k * TAU / 10.0)), Basis(Vector3.UP, k * TAU / 10.0))
	# la cuve d'atelier, sous le bras, et son tuyau annelé
	var cu: PackedScene = load("res://assets/bowling/cuve.glb")
	if cu:
		var c: Node3D = cu.instantiate(); c.transform = Transform3D((Basis(Vector3.RIGHT, PI / 2.0) * Basis(Vector3.UP, 0.5)).scaled(Vector3.ONE * 0.62), Vector3(0.02, -0.24, 0.02 + 0.01)); n.add_child(c)
	var vrai := Cat.has("objet/aspi_tuyau")
	if vrai:                                                        # le vrai tuyau annelé (Sketchfab), d'une prise à l'autre
		var m0 := Vector3(0.063, 0.146, 0.01); var m1 := TUYAU_HAUT; var v0 := Vector3(0.05, -0.17, 0.17); var v1 := Vector3(0.035, 0.25, 0.085)
		var q0 := Quaternion((m1 - m0).normalized(), (v1 - v0).normalized()); var e := (v1 - v0).length() / (m1 - m0).length()
		var bt := Basis(Quaternion((v1 - v0).normalized(), TUYAU_TOUR) * q0).scaled(Vector3.ONE * e)
		Modeles.place(n, "objet/aspi_tuyau", Transform3D(bt, v0 - bt * m0))
	var a := [Vector3(0.05, -0.17, 0.20), Vector3(0.17, -0.10, 0.26), Vector3(0.16, 0.16, 0.20), Vector3(0.035, 0.25, 0.085)]
	for k in (0 if vrai else 26):
		var t := k / 25.0
		var p: Vector3 = (a[0] as Vector3).bezier_interpolate(a[1], a[2], a[3], t); var q: Vector3 = (a[0] as Vector3).bezier_interpolate(a[1], a[2], a[3], minf(1.0, t + 0.02)) - (a[0] as Vector3).bezier_interpolate(a[1], a[2], a[3], minf(1.0, t + 0.02) - 0.02)
		_p(n, _tore(0.020, 0.0075), gomme, p, Basis(Quaternion(Vector3.UP, q.normalized())))
	# le tube, ses colliers, l'embout
	_p(n, _cone(0.027, 0.027, 0.40), chrome, Vector3(0, 0.40, 0.085)); _p(n, _cone(0.032, 0.032, 0.09), gomme, Vector3(0, 0.37, 0.085))
	for y in [0.26, 0.47, 0.585]: _p(n, _tore(0.029, 0.005), laiton, Vector3(0, y, 0.085))
	_p(n, _cone(0.029, 0.086, 0.14, 36), chrome, Vector3(0, 0.665, 0.085)); _p(n, _cone(0.086, 0.092, 0.03, 36), chrome, Vector3(0, 0.748, 0.085))
	_p(n, _tore(0.090, 0.011), gomme, Vector3(0, 0.765, 0.085))
	_p(n, _cone(0.080, 0.080, 0.004, 36), _m(Color(0.005, 0.005, 0.006), 0.0, 1.0), Vector3(0, 0.757, 0.085))
	for k in 9:                                                     # les crocs : des dents de râteau tournées vers dedans
		var t := k * TAU / 9.0
		_p(n, _cone(0.007, 0.0008, 0.05, 8), os, Vector3(0.080 * cos(t), 0.778, 0.085 + 0.080 * sin(t)), Basis(Quaternion(Vector3.UP, Vector3(-cos(t) * 0.75, 0.66, -sin(t) * 0.75).normalized())))
	_p(n, Bloc.box(Vector3(0.012, 0.18, 0.012), 0.004), noir, Vector3(0, 0.635, 0.140), Basis(Vector3.RIGHT, 0.29))
	# le bocal, couché sur le dessus
	var verre := _m(Color(0.75, 0.9, 0.88, 0.20), 0.1, 0.04); verre.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; verre.rim_enabled = true; verre.rim = 0.7
	var sang := _m(Color(0.23, 0.008, 0.006), 0.0, 0.12); sang.metallic_specular = 0.8
	_p(n, _cone(0.034, 0.034, 0.17), sang, Vector3(0, 0.03, 0.248), Basis(), "Jus")
	var pot := Cat.has("objet/bocal")
	if pot:                                                         # le vrai bocal (Sketchfab) : son verre et son couvercle, sans l'étiquette
		var vr := Node3D.new(); vr.name = "Verre"; n.add_child(vr)
		for m in Modeles.mailles("objet/bocal"):
			if String(m[2]).begins_with("Glass") or String(m[2]).contains("Glass") or String(m[2]).contains("Lid"):
				var mi := MeshInstance3D.new(); mi.mesh = m[0]; mi.transform = Transform3D(Basis.from_scale(Vector3(0.84, 1.0, 0.84)), Vector3(0, -0.06, 0.248)) * m[1]
				mi.material_override = noir if String(m[2]).contains("Lid") else verre
				vr.add_child(mi)
	else: _p(n, _cone(0.038, 0.038, 0.185), verre, Vector3(0, 0.03, 0.248), Basis(), "Verre")
	for y in ([-0.068] if pot else [-0.068, 0.128]): _p(n, _cone(0.042, 0.042, 0.018), noir, Vector3(0, y, 0.248)); _p(n, _tore(0.041, 0.004), laiton, Vector3(0, y, 0.248))
	for k in (0 if pot else 6): _p(n, _cone(0.004, 0.004, 0.006, 6), laiton, Vector3(0.033 * cos(k * TAU / 6.0), 0.138, 0.248 + 0.033 * sin(k * TAU / 6.0)))
	for s in [-1.0, 1.0]: _p(n, _cone(0.0028, 0.0028, 0.19, 8), chrome, Vector3(s * 0.043, 0.03, 0.248))
	# le cadran et l'étiquette de Gégé
	if Cat.has("objet/jauge"):                                      # le boîtier de laiton du vrai manomètre (Sketchfab), tourné vers l'œil
		var qj := Basis(Quaternion(Vector3(-0.366, 0.302, 0.88).normalized(), Vector3(0, -1, 0)))
		var bj := Basis.from_scale(Vector3(0.95, 0.4, 0.95)) * qj
		Modeles.place(n, "objet/jauge", Transform3D(bj, Vector3(0, -0.077, 0.248) - bj * Vector3(-0.0056, 0.0481, 0.020)))
	_p(n, _cone(0.034, 0.034, 0.003, 28), _m(Color(0.80, 0.77, 0.66)), Vector3(0, -0.078, 0.248))
	for k in 11:                                                    # les graduations, le rouge à la fin
		var t := lerpf(-1.9, 1.9, k / 10.0)
		_p(n, Bloc.box(Vector3(0.0025, 0.002, 0.008 if k % 5 == 0 else 0.005), 0.0), rouge if k > 7 else noir, Vector3(0.028 * sin(t), -0.0802, 0.248 + 0.028 * cos(t)), Basis(Vector3.UP, t))
	var ai := Node3D.new(); ai.name = "Aiguille"; ai.position = Vector3(0, -0.0815, 0.248); n.add_child(ai)
	_p(ai, Bloc.box(Vector3(0.003, 0.002, 0.027), 0.0), rouge, Vector3(0, 0, 0.010)); _p(ai, _cone(0.004, 0.004, 0.004, 12), laiton, Vector3.ZERO)
	var l := Label3D.new(); l.text = "ASPIRE Z"; l.font_size = 72; l.pixel_size = 0.00042; l.modulate = Color(0.95, 0.92, 0.82); l.outline_size = 0; l.shaded = true
	var f := "res://assets/fonts/BebasNeue.woff2"
	if ResourceLoader.exists(f): l.font = load(f)
	l.transform = Transform3D(Basis(Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0)), Vector3(0.0862 if corps else 0.0815, 0.0 if corps else 0.09, 0.135)); n.add_child(l)
	var l2 := l.duplicate(); l2.transform = Transform3D(Basis(Vector3(0, -1, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)), Vector3(-0.0862 if corps else -0.0815, 0.0 if corps else 0.09, 0.135)); n.add_child(l2)
	plein(n, 0.0)
	return n

## Le bocal se remplit (0 à 1) ; l'aiguille suit.
static func plein(n: Node3D, k: float) -> void:
	if n == null: return
	var j := n.get_node_or_null("Jus") as Node3D
	if j: j.visible = k > 0.03; j.scale = Vector3(0.98, 1.0, maxf(0.05, k * 0.98)); j.position.z = 0.248 - 0.033 * (1.0 - k)
	var a := n.get_node_or_null("Aiguille") as Node3D
	if a: a.rotation.y = lerpf(-1.9, 1.9, k)
