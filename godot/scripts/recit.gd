extends Node3D
## Étape 22 : les scènes figées. Rien à faire, rien d'écrit à l'écran : on regarde et on comprend ce qui s'est passé.
## Chaque scène est composée à la main, à un endroit choisi (plans des cases : `--only=carte`) :
##   - le campement du sas : les quarante du personnel ont dormi là après le confinement (lits de camp, couvertures,
##     bidons d'eau, sacs-poubelle, la radio) — avec « 40 PERSONNES ICI » sur le mur (documents.gd) ;
##   - la barricade abandonnée des galeries : bureau métallique renversé, caisses, chaise, douilles derrière, un soldat
##     tombé devant, le carnet du technicien à côté ;
##   - le bureau évacué en vitesse du labo : chaise renversée, classeur et papiers par terre ;
##   - la traînée de sang du labo : de la porte des galeries jusqu'au médecin couché dans le coin ;
##   - le dernier carré du métro : trois soldats tombés autour des caisses, douilles, boîtes de munitions vides, le
##     dictaphone du sergent ;
##   - la porte défoncée de l'intérieur, chez la docteure Valcourt : la porte du bureau du fond couchée dans le séjour,
##     échardes, traces de sang.

var bodies: Array = []
var _fix_n := 15
var _built := false
var scenes := {}                       # nom → position (pour l'essai et les captures)

func build() -> void:
	if _built: return
	_built = true
	_camp_sas()
	_barricade()
	_bureau_evacue()
	_trainee()
	_dernier_carre()
	_porte()
	Grid.invalidate_nav()
	for m in find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).gi_mode = GeometryInstance3D.GI_MODE_DISABLED

func tick(_dt: float) -> void:
	if _fix_n > 0:
		_fix_n -= 1
		for b in bodies:
			if is_instance_valid(b): Zombie.fix_corpse(b)

# ------------------------------------------------------------------ outils
func _put(id: String, x: float, z: float, yaw := 0.0, y := -1.0, tilt := Vector3.ZERO) -> Node3D:
	var n := Cat.inst(id)
	if n == null: return null
	add_child(n)
	n.position = Vector3(x, Rues.floor_y(x, z) if y < 0.0 else y, z)
	n.rotation = Vector3(tilt.x, yaw, tilt.z)
	return n

func _solid(x: float, z: float, h: float) -> void:
	var c := Grid.cell_at(x, z)
	if c >= 0: Grid.solid[c] = maxf(Grid.solid[c], h)

func _box(s: Vector3, p: Vector3, mat: Material, rot := Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = Bloc.box(s, 0.006)
	m.material_override = mat
	m.position = p
	m.rotation = rot
	(parent if parent else self).add_child(m)
	return m

## Une tache au sol (sang, traînée) : plan transparent posé à plat, quelques millimètres au-dessus du sol.
func _floor(tex: String, x: float, z: float, w: float, h: float, rot := 0.0, a := 1.0) -> void:
	var t: Texture2D = G.level.dtex(tex) if G.level else null
	if t == null: return
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(w, h)
	m.mesh = q
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = t
	mat.albedo_color = Color(1, 1, 1, a)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	mat.roughness = 0.35                       # le sang séché brille encore un peu
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.rotation = Vector3(-PI / 2, rot, 0)
	m.position = Vector3(x, Rues.floor_y(x, z) + 0.004 + randf() * 0.002, z)
	add_child(m)

func _body(id: String, x: float, z: float, yaw: float) -> Node3D:
	var b := Zombie.corpse(self, id, Vector3(x, 0.0, z), yaw)
	bodies.append(b)
	return b

## Des douilles : petits cylindres de laiton, en un seul MultiMesh.
func _douilles(cx: float, cz: float, r: float, n: int) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Bloc.cyl(0.0048, 0.045, 8, 0.0)
	mm.instance_count = n
	for i in n:
		var a := randf() * TAU
		var d := sqrt(randf()) * r
		var x := cx + cos(a) * d
		var z := cz + sin(a) * d
		var b := Basis(Vector3.UP, randf() * TAU) * Basis(Vector3.RIGHT, PI / 2)
		mm.set_instance_transform(i, Transform3D(b, Vector3(x, Rues.floor_y(x, z) + 0.005, z)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = Mat.detail(Color(0.72, 0.55, 0.25), 0.9, 0.35, 30.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

## Feuilles éparpillées par terre (atlas des papiers de la rue : 4 × 2 feuilles).
func _papiers(cx: float, cz: float, r: float, n: int, kinds := [4, 7, 6]) -> void:
	var tex := load("res://assets/rues/papiers.png") as Texture2D
	if tex == null: return
	for i in n:
		var k: int = kinds[i % kinds.size()]
		var m := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.21, 0.29)
		m.mesh = q
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = tex
		mat.uv1_scale = Vector3(0.25, 0.5, 1)
		mat.uv1_offset = Vector3((k % 4) * 0.25, (k / 4) * 0.5, 0)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.alpha_scissor_threshold = 0.4
		mat.roughness = 0.9
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.material_override = mat
		var a := randf() * TAU
		var d := sqrt(randf()) * r
		var x := cx + cos(a) * d
		var z := cz + sin(a) * d
		m.rotation = Vector3(-PI / 2 + randf_range(-0.05, 0.05), randf() * TAU, 0)
		m.position = Vector3(x, Rues.floor_y(x, z) + 0.006 + i * 0.0015, z)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)

# ------------------------------------------------------------------ les scènes
## Le campement du sas : trois lits de camp contre le mur ouest, couvertures froissées, bidons, sacs, la radio.
func _camp_sas() -> void:
	scenes.camp = Vector3(1.4, 0, 7.2)
	var toile := Mat.of("campagne_canvas")                                   # toile kaki caoutchoutée
	var alu := Mat.detail(Color(0.6, 0.6, 0.58), 0.9, 0.35, 20.0)
	var couv := [Mat.of("batiments_rideau"), Mat.of("batiments_drap"), Mat.of("batiments_drap_vert")]   # couvertures en lin
	for i in 3:
		var x := 0.5 + i * 0.92
		var lit := Node3D.new()
		lit.position = Vector3(x, 0, 7.2)
		lit.rotation.y = randf_range(-0.06, 0.06)
		add_child(lit)
		var top := 0.4
		if Cat.has("camp/lit_camp"):
			lit.add_child(Cat.inst("camp/lit_camp"))           # le vrai lit de camp (Sketchfab), toile à 0,52 m
			top = 0.52
		else:
			_box(Vector3(0.66, 0.02, 1.86), Vector3(0, 0.4, 0), toile, Vector3.ZERO, lit)
			for sx in [-0.34, 0.34]: _box(Vector3(0.025, 0.025, 1.92), Vector3(sx, 0.4, 0), alu, Vector3.ZERO, lit)
			for sz in [-0.85, 0.0, 0.85]:
				for sx in [-1.0, 1.0]:
					_box(Vector3(0.02, 0.42, 0.02), Vector3(sx * 0.3, 0.2, sz), alu, Vector3(0, 0, sx * 0.35), lit)
		var up := top - 0.4
		# couverture froissée (deux plis), oreiller
		_box(Vector3(0.62, 0.05, 0.9), Vector3(0.02, 0.44 + up, 0.3), couv[i], Vector3(0.04, 0.1, 0.03), lit)
		_box(Vector3(0.6, 0.07, 0.35), Vector3(-0.03, 0.46 + up, -0.1), couv[i], Vector3(-0.2, -0.15, 0.05), lit)
		_box(Vector3(0.45, 0.1, 0.28), Vector3(0, 0.46 + up, -0.72), couv[1], Vector3(0.1, 0.2, 0), lit)
		# le bord de la couverture qui pend sur le côté, jusqu'au sol pour le dernier lit
		var sd: float = 1.0 if i != 1 else -1.0
		_box(Vector3(0.02, (0.3 if i != 2 else 0.4) + up, 0.8), Vector3(sd * 0.37, (0.31 if i != 2 else 0.24) + up / 2.0, 0.32), couv[i], Vector3(0.0, 0.05, sd * 0.12), lit)
		for sz in [6.5, 7.5]: _solid(x, sz, 0.45)
	_put("ph/plastic_bottle_gallon", 3.1, 6.3, 0.4)
	_put("ph/plastic_bottle_gallon", 3.3, 6.45, 1.9, 0.08, Vector3(0, 0, PI / 2))     # un bidon renversé, vide
	_put("ph/trashbag", 0.45, 5.7, 0.8)
	_put("ph/trashbag", 1.0, 5.55, 2.6)
	_put("ph/vintage_radio_transceiver", 2.95, 8.45, -0.6)
	_put("ph/cardboard_box_01", 2.4, 8.6, 0.3)
	_papiers(2.0, 8.9, 0.6, 3, [5, 6])
	_put("recit/papier3", 2.7, 8.2, 1.4)

## La barricade abandonnée des galeries : on a tenu ici face au sas, puis lâché.
func _barricade() -> void:
	scenes.barricade = Vector3(24.5, 0, -23.0)
	_put("ph/metal_office_desk", 24.4, -22.9, PI / 2 + 0.12, 0.47, Vector3(-PI / 2, 0, 0))   # renversé sur le flanc, plateau vers l'ouest (d'où ils venaient)
	_put("ph/wooden_crate_01", 24.9, -23.95, 0.3)
	_put("ph/wooden_crate_01", 24.85, -23.9, 0.5, 0.35)
	_put("ph/plastic_monobloc_chair_01", 23.7, -24.6, 2.0, 0.32, Vector3(0, 0, PI / 2))   # chaise couchée
	_put("ph/ammo_box", 25.6, -23.2, 0.7)
	_put("ph/ammo_box", 25.9, -22.7, 2.1, 0.05, Vector3(0, 0, PI / 2))
	for z in [-22.5, -23.5]: _solid(24.5, z, 1.0)
	_douilles(25.8, -23.1, 0.9, 60)
	_floor("blood_floor_0", 22.2, -23.4, 1.6, 1.6, 0.6, 0.9)
	_floor("blood_drag", 23.2, -23.3, 0.7, 1.8, PI / 2 + 0.2, 0.8)

## Le bureau évacué en vitesse : entre les paillasses du labo, chaise renversée, papiers par terre.
func _bureau_evacue() -> void:
	scenes.bureau = Vector3(44.5, 0, -30.5)
	_put("labo/chaise_bureau", 44.2, -31.6, 1.2, 0.36, Vector3(0, 0, PI / 2))
	_put("ph/binder_notebook", 45.6, -30.2, 0.4)
	_put("ph/clipboard", 43.1, -30.9, 2.3)
	_papiers(44.6, -30.6, 1.5, 14, [4, 6, 7, 5])
	# des feuilles froissées et une liasse tombée du bureau (vrais modèles, Sketchfab)
	_put("recit/pile_papiers", 45.3, -31.1, 0.7)
	for f in [["recit/papier1", 43.6, -30.1, 0.4], ["recit/papier3", 45.9, -29.9, 2.2], ["recit/papier1", 44.9, -31.9, 4.0], ["recit/papier2", 46.3, -31.0, 1.1]]:
		_put(f[0], f[1], f[2], f[3])
	_put("ph/cardboard_box_01", 46.8, -31.5, 0.6, 0.19, Vector3(0, 0, PI / 2 * 0.98))     # carton renversé

## La traînée de sang du labo : de la porte des galeries (mur ouest) jusqu'au médecin couché dans le coin nord.
func _trainee() -> void:
	var a := Vector2(35.6, -23.0)
	var med: Dictionary = {}
	for sp in G.fouille.spots:
		if sp.id == "labo_medecin": med = sp
	var b := Vector2(med.p.x, med.p.z) if not med.is_empty() else Vector2(38.5, -14.5)
	scenes.trainee = Vector3(a.x, 0, a.y)
	var n := maxi(8, int(a.distance_to(b) / 0.8))        # des traînées qui se chevauchent : une seule traînée continue
	for i in n:
		var t := (i + 0.5) / n
		var p := a.lerp(b, t) + Vector2(sin(t * 7.0) * 0.25, 0)
		var dir := (b - a).normalized()
		_floor("blood_drag", p.x, p.y, 0.55, 1.4, atan2(dir.x, dir.y) + randf_range(-0.2, 0.2), 0.55 + 0.4 * t)
	_floor("blood_floor_1", b.x, b.y, 1.5, 1.5, 0.3, 0.95)
	_floor("blood_floor_0", a.x + 0.3, a.y, 0.9, 0.9, 1.0, 0.7)

## Le dernier carré du métro : trois soldats tombés autour des caisses où se trouve le dictaphone du sergent.
func _dernier_carre() -> void:
	var c := Vector2(-67.4, -47.0)
	scenes.carre = Vector3(c.x, 0, c.y)
	var placed := 0
	for k in 12:
		if placed >= 3: break
		var p := c + Vector2.from_angle(k * TAU / 12.0 + 0.4) * (1.6 + 0.3 * (k % 3))
		var ok := true
		for o in [Vector2.ZERO, Vector2(0.6, 0), Vector2(-0.6, 0), Vector2(0, 0.6), Vector2(0, -0.6)]:
			if not Grid.walkable(Grid.cell_at(p.x + o.x, p.y + o.y)): ok = false
		if not ok: continue
		_body("soldat", p.x, p.y, k * 1.7)
		_floor("blood_floor_%d" % (placed % 2), p.x, p.y, 1.3, 1.3, k * 0.9, 0.9)
		placed += 1
	scenes.carre_corps = placed
	_douilles(c.x + 0.8, c.y - 0.9, 1.4, 90)
	_put("ph/ammo_box", c.x + 1.2, c.y - 0.5, 0.4, 0.05, Vector3(0, 0, PI / 2))
	_put("ph/ammo_box", c.x - 0.9, c.y - 1.1, 2.2)
	_put("ph/old_gas_mask", c.x + 0.4, c.y - 1.6, 1.0, 0.1, Vector3(PI / 2, 0, 0))

## La porte défoncée de l'intérieur : la porte du bureau du fond de la docteure Valcourt, couchée dans le séjour.
func _porte() -> void:
	var x := 72.1; var z := 65.2                   # le battant lui-même est couché par valcourt.gd (passage du bureau)
	scenes.porte = Vector3(x, 0, z)
	var bois := Mat.detail(Color(0.62, 0.5, 0.36), 0.0, 0.8, 12.0)
	for i in 9:                                  # échardes du chambranle
		var a := randf() * TAU
		_box(Vector3(0.02, 0.012, randf_range(0.08, 0.3)), Vector3(x + cos(a) * randf_range(0.2, 0.9), 0.01, z - 0.35 + sin(a) * 0.4),
			bois, Vector3(0, randf() * TAU, 0))
	_floor("blood_drag", x - 0.4, z + 0.3, 0.5, 1.2, 2.6, 0.7)
	_floor("blood_floor_1", x + 0.5, z + 1.6, 0.8, 0.8, 0.0, 0.6)
