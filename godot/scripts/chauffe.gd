extends RefCounted
## La préparation de l'image, derrière l'écran de chargement : chaque matière du jeu (murs, objets, armes, infectés, effets…) est
## dessinée une fois, minuscule, devant une caméra qui ne voit rien d'autre, sous chaque sorte d'éclairage. La carte graphique la
## connaît alors pour de bon : plus de gel la première fois qu'on change d'arme, qu'on ouvre une porte ou qu'on arrive quelque part.
## Long seulement au tout premier lancement (le résultat reste sur le disque : cache du pilote et user://shader_cache).
## Mesure : tools/essai_gels.gd (« --gels »). Sans elle : ZB_SANS_CHAUFFE=1.
const COUCHE := 1 << 19
const MAX_MS := 90000            # vieux PC : la suite au prochain lancement (le début est gardé)

## Deux matières de même signature donnent le même programme à la carte : une seule suffit. Les couleurs, forces et images ne comptent
## pas (seulement : y a-t-il une image ?). La liste des réglages vient de la classe : une matière cache ceux qu'elle n'utilise pas.
static var _props: Array = []
static var _sig := {}
static func signature(m: Material) -> Variant:
	if m == null: return 0
	if _sig.has(m): return _sig[m]
	var r: Variant = m
	if m is ShaderMaterial: r = m.shader
	elif m is BaseMaterial3D:
		if _props.is_empty():
			for p in ClassDB.class_get_property_list("BaseMaterial3D", true):
				if p.type in [TYPE_BOOL, TYPE_INT, TYPE_OBJECT]: _props.append([StringName(p.name), p.type == TYPE_OBJECT])
		var t := PackedInt32Array([int(m is ORMMaterial3D)])
		for p in _props:
			var v = m.get(p[0])
			t.append(0 if v == null else (1 if p[1] else int(v)))
		r = hash(t)
	if m.next_pass: r = hash([r, signature(m.next_pass)])
	_sig[m] = r
	return r

## Une ligne par sorte de dessin différente : [maillage ou multimesh, matières posées, matière globale, matière dessus, ombre, particules]
static var faites := {}                   # celles qui ont été dessinées d'avance
static var cles_vues := {}                # pour tools/essai_gels.gd : signature → où elle sert
static func _liste(racine: Node) -> Array:
	cles_vues = {}; var grands := {}
	var vu := {}; var l := []; var file := [racine]      # signature → [points du maillage, ligne]
	while not file.is_empty():
		var n: Node = file.pop_back(); file.append_array(n.get_children())
		var g := n as GeometryInstance3D
		if g == null: continue
		var mesh: Mesh = null; var mm: MultiMesh = null; var part: GPUParticles3D = null
		if g is MeshInstance3D: mesh = g.mesh
		elif g is MultiMeshInstance3D and g.multimesh: mm = g.multimesh; mesh = mm.mesh
		elif g is GPUParticles3D: part = g; mesh = g.draw_pass_1
		elif g is Label3D or g is SpriteBase3D or g is CPUParticles3D:       # textes, images et fumées : on redessinera une copie
			var k := [g.get_class(), signature(g.material_override if g.material_override else (g.mesh.surface_get_material(0) if g is CPUParticles3D and g.mesh else null)), _reglages(g)]
			if not vu.has(k): vu[k] = [0, [null, [], null, null, g.cast_shadow, g]]
			if not cles_vues.has(k): cles_vues[k] = g
		if mesh == null: continue
		var genre := "m%d%d" % [int(mm.use_colors), int(mm.use_custom_data)] if mm else ("g" if part else "s")
		if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: genre += "n"
		var poses := []; var cles := []; var n_pts := 0
		for s in mesh.get_surface_count():
			var o: Material = g.get_surface_override_material(s) if g is MeshInstance3D else null
			poses.append(o)
			var m: Material = g.material_override if g.material_override else (o if o else mesh.surface_get_material(s))
			cles.append([signature(m), int(mesh.surface_get_format(s)) & 0x7ffffff if mesh is ArrayMesh else 0, genre])
			n_pts += mesh.surface_get_array_len(s) if mesh is ArrayMesh else 24
		if g.material_overlay: cles.append([signature(g.material_overlay), 0, genre])
		# les très grandes pièces (murs, sols, lots) : trop de néons les touchent, le moteur en oublie, parfois tous
		var grand: bool = mm != null or (g.global_transform * g.get_aabb()).size.length() > 5.0
		var e := [mm if mm else mesh, poses, g.material_override, g.material_overlay, g.cast_shadow, part]
		for k in cles:
			if grand: grands[k] = true
			if not cles_vues.has(k): cles_vues[k] = g
		for k in cles: if not vu.has(k) or vu[k][0] > n_pts: vu[k] = [n_pts, e]      # le plus petit maillage de chaque sorte
	var deja := {}
	for k in vu:
		var e: Array = vu[k][1]
		if not deja.has(e): e.append(false); deja[e] = true; l.append(e)
		if grands.has(k): e[6] = true
	return l

## Les réglages (oui / non, choix) d'un texte ou d'une image en 3D : ils changent son programme.
static func _reglages(g: Object) -> int:
	if g is CPUParticles3D: return 0
	var t := []
	for p in ["shaded", "double_sided", "no_depth_test", "fixed_size", "billboard", "alpha_cut", "texture_filter", "transparent"]: t.append(g.get(p))
	return hash(t)

static func _objet(e: Array) -> GeometryInstance3D:
	var g: GeometryInstance3D
	if e[0] == null:
		g = e[5].duplicate(0); g.visible = true; g.layers = COUCHE; g.visibility_range_end = 0.0; g.set_script(null)
		if g is CPUParticles3D: g.emitting = true; g.one_shot = false; g.amount = mini(g.amount, 4); g.preprocess = g.lifetime * 0.5; g.custom_aabb = AABB(-Vector3.ONE * 3.0, Vector3.ONE * 6.0)
		return g
	if e[5]:
		var p := GPUParticles3D.new(); g = p
		p.process_material = e[5].process_material; p.draw_pass_1 = e[0]; p.amount = 4; p.lifetime = 1.0; p.preprocess = 0.3
		p.custom_aabb = AABB(-Vector3.ONE, Vector3.ONE * 2.0)
	elif e[0] is MultiMesh:                       # un seul exemplaire suffit (et les lots encore vides comptent aussi)
		var a := MultiMesh.new(); a.transform_format = e[0].transform_format; a.use_colors = e[0].use_colors; a.use_custom_data = e[0].use_custom_data
		a.mesh = e[0].mesh; a.instance_count = 1; a.set_instance_transform(0, Transform3D()) if a.transform_format == MultiMesh.TRANSFORM_3D else a.set_instance_transform_2d(0, Transform2D())
		if a.use_colors: a.set_instance_color(0, Color.WHITE)
		if a.use_custom_data: a.set_instance_custom_data(0, Color(0.5, 0.5, 0.5, 0.5))
		g = MultiMeshInstance3D.new(); g.multimesh = a
	else:
		var mi := MeshInstance3D.new(); g = mi; mi.mesh = e[0]
		for s in e[1].size(): if e[1][s]: mi.set_surface_override_material(s, e[1][s])
	g.material_override = e[2]; g.material_overlay = e[3]; g.cast_shadow = e[4]; g.layers = COUCHE
	return g

## « PC léger » : une lampe et un projecteur éteints qui couvrent toute la carte. Chaque objet a alors toujours « néon + torche » dans son
## calcul de lumière : une seule version de chaque programme au lieu de quatre, donc plus de gel quand la torche ou un néon l'atteint.
##
## Jeu normal (Vulkan) : chaque objet a une version de son programme selon qu'une lampe à image (la torche) ou à ombre douce le touche, et
## la torche bouge tout le temps. Un pinceau de lumière éteint traverse le ciel en biais, loin de tout : sa boîte couvre la carte (donc
## chaque objet garde toujours la même version), mais il n'éclaire aucun pixel (donc il ne coûte rien).
static func _veilleuse_loin(racine: Node3D, ou: Vector3) -> void:
	var s := SpotLight3D.new(); s.name = "Veilleuses"; s.light_energy = 0.0; s.light_specular = 0.0; s.light_volumetric_fog_energy = 0.0
	s.light_size = 0.1; s.light_projector = G.player.torch.light_projector; s.spot_angle = 1.0; s.layers |= COUCHE
	racine.add_child(s)
	var a := ou + Vector3(-4000, 6000, -4000); var b := ou + Vector3(4000, -700, 4000)
	s.spot_range = a.distance_to(b); s.look_at_from_position(a, b)
static func veilleuses(racine: Node3D, ou: Vector3) -> void:
	if racine.has_node("Veilleuses"): return
	if RenderingServer.get_current_rendering_method() != "gl_compatibility": _veilleuse_loin(racine, ou); return
	var n := Node3D.new(); n.name = "Veilleuses"; racine.add_child(n); n.global_position = ou
	var o := OmniLight3D.new(); o.omni_range = 4000.0; o.light_energy = 0.0; o.light_specular = 0.0; o.layers |= COUCHE; n.add_child(o)
	var s := SpotLight3D.new(); s.spot_range = 8000.0; s.spot_angle = 89.0; s.light_energy = 0.0; s.light_specular = 0.0; s.layers |= COUCHE; n.add_child(s)
	s.position = Vector3(0, 3000, 0); s.rotation.x = -PI / 2.0
	if int(G.settings.quality) == 0:             # BASSE : aucune lampe à ombres (chacune redessinait tout ce qu'elle touche)
		for l in racine.find_children("*", "Light3D", true, false):
			if not l is DirectionalLight3D: l.shadow_enabled = false

## Dessine tout, par paquets, dans chaque ambiance (dedans, dehors…). dire(part 0 → 1) : la barre du chargement.
static func tout(racine: Node, ambiances: Array, dire: Callable, partout := false) -> void:
	if DisplayServer.get_name() == "headless" or OS.has_environment("ZB_SANS_3D") or OS.has_environment("ZB_SANS_CHAUFFE"): return
	var t0 := Time.get_ticks_msec()
	var gl := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var arbre := racine.get_tree(); var vue := racine.get_viewport(); var cam: Camera3D = vue.get_camera_3d()
	var l := _liste(racine); var max_ms := int(OS.get_environment("ZB_CHAUFFE_MAX")) if OS.has_environment("ZB_CHAUFFE_MAX") else MAX_MS
	faites = cles_vues
	var sync := DisplayServer.window_get_vsync_mode()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)      # aussi vite que la carte le peut
	var fps := Engine.max_fps; Engine.max_fps = 0
	var av := [vue.disable_3d, cam.cull_mask, cam.global_transform, vue.use_occlusion_culling]
	vue.disable_3d = false; vue.use_occlusion_culling = false; cam.cull_mask = COUCHE
	var haut := Vector3(cam.global_position.x, 400.0, cam.global_position.z)      # loin au-dessus de tout : aucune autre lampe
	cam.global_transform = Transform3D(Basis(), haut)
	var scene := Node3D.new(); racine.add_child(scene)
	# les lampes du jeu : la torche, un néon avec ombre, un néon sans
	var sp: SpotLight3D = G.player.torch.duplicate(0)
	sp.visible = true; sp.light_energy = 3.0; scene.add_child(sp); sp.global_transform = Transform3D(Basis(), haut + Vector3(0.2, 0.1, 0.3))
	var om := OmniLight3D.new(); om.omni_range = 10.0; om.light_size = 0.12; om.shadow_enabled = true; scene.add_child(om); om.global_position = haut + Vector3(-0.6, 0.8, -0.6)
	var om2: OmniLight3D = om.duplicate(); scene.add_child(om2); om2.global_position = haut + Vector3(-0.6, -0.8, -0.6)
	var o2 := OmniLight3D.new(); o2.omni_range = 10.0; scene.add_child(o2); o2.global_position = haut + Vector3(0.6, -0.8, -0.6)
	# les taches au mur et au sol
	var ta := Decal.new(); ta.size = Vector3(4, 4, 4); ta.texture_albedo = load("res://assets/decals/dirt_0.png")
	scene.add_child(ta); ta.global_position = haut + Vector3(0, 0, -1.2)
	# en OpenGL (« PC léger »), chaque mélange est un programme à part (veilleuses() réduit leur nombre) :
	# [torche, son ombre, néon avec ombre, un deuxième, néon sans, taches]
	var tous := [1, 1, 1, 1, 1, 1]
	var melanges := [tous]
	var veille := racine.get_node_or_null("Veilleuses") if gl else null
	if gl and int(G.settings.quality) == 0: tous = [1, 0, 0, 0, 1, 1]; melanges = [[1, 0, 0, 0, 1, 0], tous]
	elif gl: melanges = [[1, 0, 0, 0, 1, 0], [1, 0, 0, 0, 1, 1], [1, 1, 0, 0, 1, 0], [1, 1, 0, 0, 1, 1], [1, 1, 1, 1, 1, 0], tous]
	for n in [sp, om, om2, o2, ta]: n.layers = COUCHE           # la caméra ne voit que les lampes de son calque
	for so in racine.find_children("*", "DirectionalLight3D", true, false): so.layers |= COUCHE
	var faits := 0
	l.sort_custom(func(x, y): return x[6] and not y[6])
	# les dessins de l'écran (carte, lunette, flous, blessures) : un petit carré de chaque
	var ecran := CanvasLayer.new(); ecran.layer = -100; scene.add_child(ecran)
	var vus := {}
	for c in racine.find_children("*", "CanvasItem", true, false):
		if c.material is ShaderMaterial and c.material.shader and not vus.has(c.material.shader):
			vus[c.material.shader] = true
			var r := ColorRect.new(); r.size = Vector2(4, 4); r.position = Vector2(vus.size() * 5, 0); r.material = c.material; r.mouse_filter = Control.MOUSE_FILTER_IGNORE; ecran.add_child(r)
	var bas := gl and int(G.settings.quality) == 0 and not partout        # BASSE : l'ambiance ne change que le ciel, quelques objets suffisent
	for a in ambiances.size():
		(ambiances[a] as Callable).call()
		var i := 0; var paquet := 24
		while i < (l.size() if a == 0 or not bas else mini(4, l.size())) and Time.get_ticks_msec() - t0 < max_ms:
			var ici := []; var t := Time.get_ticks_usec()
			for k in mini(paquet, l.size() - i):
				var g := _objet(l[i + k])
				var bb: AABB = g.get_aabb(); var ech := 0.09 / maxf(0.001, bb.size.length())
				var p := haut + Vector3((k % 10 - 4.5) * 0.12, (k / 10 % 8 - 3.5) * 0.12, -1.2)
				g.transform = Transform3D(Basis().scaled(Vector3.ONE * ech), p - bb.get_center() * ech)
				g.custom_aabb = AABB(bb.get_center() - Vector3.ONE * 2.0 / ech, Vector3.ONE * 4.0 / ech)      # jamais jugé hors de vue
				scene.add_child(g); ici.append(g)
			i += ici.size()
			var mel := melanges if a == 0 or partout else [tous]
			if a == 0 and gl and l.slice(i - ici.size(), i).any(func(e): return e[6]): mel = mel + [[1, 0, 0, 0, 0, 0], [1, 0, 0, 0, 0, 1]]
			for q in mel:
				if veille: veille.get_child(0).visible = q[4] == 1
				sp.visible = q[0] == 1; sp.shadow_enabled = q[1] == 1; om.visible = q[2] == 1; om2.visible = q[3] == 1; o2.visible = q[4] == 1; ta.visible = q[5] == 1
				await arbre.process_frame
				await RenderingServer.frame_post_draw
			for g in ici: g.free()
			paquet = clampi(int(paquet * clampf(120.0 / maxf(1.0, (Time.get_ticks_usec() - t) / 1000.0), 0.5, 1.6)), 8, 80)
			dire.call((float(i) / l.size() + a) / ambiances.size())
		faits += i
		# Vulkan : les versions définitives se fabriquent à côté, on leur laisse le temps
		var n := -1
		for _k in 200:
			var m := int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION))
			if gl or Time.get_ticks_msec() - t0 > max_ms: break
			if m == n: break
			n = m
			for _j in 3: await arbre.process_frame
	if veille: veille.get_child(0).visible = true
	scene.free()
	vue.disable_3d = av[0]; cam.cull_mask = av[1]; cam.global_transform = av[2]; vue.use_occlusion_culling = av[3]
	DisplayServer.window_set_vsync_mode(sync); Engine.max_fps = fps
	print("CHARGEMENT matières dessinées d'avance : %d sortes, %d / %d, %d ms" % [l.size(), faits, l.size() * ambiances.size(), Time.get_ticks_msec() - t0])
