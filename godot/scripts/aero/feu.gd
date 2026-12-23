class_name AeroFeu
extends Node3D
## Un feu qui brûle encore (épave, brasero, carlingue) : flammes et fumée du jeu quand on est près, colonne de fumée visible de loin.
var t := 0.0
var taille := 1.0
var lum: OmniLight3D
var fumee: CPUParticles3D
func _init(p: Vector3, s: float) -> void:
	position = p; taille = s
	lum = OmniLight3D.new(); lum.light_color = Color(1.0, 0.5, 0.16); lum.omni_range = 6.0 + s * 5.0; lum.position.y = 0.8 + s * 0.4; lum.light_energy = 0.0; lum.shadow_enabled = false
	lum.distance_fade_enabled = true; lum.distance_fade_begin = 120.0; lum.distance_fade_length = 40.0; add_child(lum)
func prepare() -> void:
	if taille < 2.2: return
	fumee = CPUParticles3D.new(); fumee.amount = 34; fumee.lifetime = 15.0; fumee.preprocess = 15.0; fumee.local_coords = false
	var q := QuadMesh.new(); q.size = Vector2(1, 1)
	var m := StandardMaterial3D.new(); m.albedo_texture = G.fx._smoke_tex(128); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true; m.roughness = 1.0; m.metallic_specular = 0.0; m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	q.material = m; fumee.mesh = q
	fumee.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; fumee.emission_sphere_radius = taille * 0.35; fumee.position.y = taille * 0.9
	fumee.direction = Vector3(0.3, 1, 0.1); fumee.spread = 7.0; fumee.gravity = Vector3(0.35, 0.12, 0.05)
	fumee.initial_velocity_min = 1.8 * sqrt(taille); fumee.initial_velocity_max = 2.6 * sqrt(taille)
	fumee.scale_amount_min = taille * 2.4; fumee.scale_amount_max = taille * 3.6
	var c := Curve.new(); c.add_point(Vector2(0, 0.25)); c.add_point(Vector2(1, 1)); fumee.scale_amount_curve = c
	fumee.angular_velocity_min = -8.0; fumee.angular_velocity_max = 8.0; fumee.angle_max = 360.0
	var g := Gradient.new(); g.set_color(0, Color(0.05, 0.045, 0.04, 0.0)); g.set_color(1, Color(0.2, 0.19, 0.19, 0.0)); g.add_point(0.08, Color(0.05, 0.045, 0.042, 0.75)); g.add_point(0.5, Color(0.12, 0.115, 0.115, 0.42))
	fumee.color_ramp = g; fumee.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(fumee)
func tick(dt: float, o: Vector3) -> void:
	var d := o.distance_to(global_position)
	t += dt
	lum.light_energy = (1.6 + taille * 0.7) * (0.8 + 0.14 * sin(t * 11.0) + 0.1 * sin(t * 23.7)) if d < 160.0 else 0.0
	if d > 90.0: return
	var n := 1.0 + taille * 0.8
	if randf() < dt * 26.0 * minf(n, 3.0):
		var p := global_position + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * taille * 0.36
		G.fx.flame(p, Vector3(randf_range(-0.2, 0.2), randf_range(1.0, 1.9) * sqrt(taille), randf_range(-0.2, 0.2)), randf_range(0.5, 0.95), 0.32 * taille, 0.1 * taille)
	if fumee == null and randf() < dt * 5.0: G.fx.smoke(global_position + Vector3(0, taille, 0), Vector3(0.1, 0.9, 0), 2.6, 0.3 * taille, 1.1 * taille, Color(0.12, 0.11, 0.11, 0.35))
