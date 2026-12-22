extends Node3D
## Le coéquipier à terre : vue_terre.tscn -- (photos dans /tmp/dl/ph/terre_*.png)
func _ready() -> void:
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.2, 0.22, 0.24)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.7, 0.75, 0.8); e.ambient_light_energy = 0.6
	we.environment = e; add_child(we)
	var sol := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(12, 12); sol.mesh = pm; add_child(sol)
	var c := Camera3D.new(); c.fov = 38.0; add_child(c); c.position = Vector3(3.6, 1.7, 5.4); c.look_at(Vector3(1.1, 0.7, 0)); c.current = true
	var li := DirectionalLight3D.new(); li.rotation = Vector3(-0.9, 0.6, 0); li.light_energy = 1.2; li.shadow_enabled = true; add_child(li)
	var hs := []
	for k in 3:
		var h := Humain.creer("soldat"); add_child(h); hs.append(h)
		h.jouer("assis", 0.0); h.humeur = "peur"; h.blesse = [0.5, 1.0, 1.0][k]
		var kc: float = h.blesse
		h.basis = Basis(Vector3.UP, [0.0, 0.3, 1.9][k]) * Basis(Vector3.RIGHT, -0.95 * kc)
		h.position = Vector3(k * 1.5 - 0.5, lerpf(0.0, 0.13, kc), 0) + (Vector3.UP - h.basis.y) * 0.52 - Vector3.UP * 0.52 * kc
	for t in 40: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/dl/ph/terre_2.png")
	get_tree().quit()
