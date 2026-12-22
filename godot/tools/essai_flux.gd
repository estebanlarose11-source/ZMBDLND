extends SceneTree
## Arrivée des grandes textures, seule (sans la ville : une machine sans carte graphique manque de mémoire). Sur le jeu exporté :
## xvfb-run godot --main-pack build/windows/TheLastBreath.pck --rendering-driver vulkan --script $PWD/tools/essai_flux.gd -- --hd=<dossier>
var F; var n := 0; var t: Array = []; var garde: Array = []; var g
func _initialize() -> void: pass
func _process(_d: float) -> bool:
	n += 1
	if n < 3: return false
	if n == 3:
		g = root.get_node("G")
		var p: Node3D = load("res://scripts/player.gd").new(); g.player = p; g.mode = "play"; g.settings.quality = 0
		var K = load("res://scripts/flux.gd"); K.lire_index()
		var i := 0
		for k in K.index:
			if int(K.index[k][3]) < 1024: continue
			var tx = load(k); garde.append(tx); i += 1
			var m := MeshInstance3D.new(); m.mesh = BoxMesh.new(); var mt := StandardMaterial3D.new(); mt.albedo_texture = tx; mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.material_override = mt
			root.add_child(m); m.position = Vector3(i % 20 - 10, i / 20 - 5, -12)
			if i >= 260: break
		var c := Camera3D.new(); root.add_child(c); c.make_current()
		F = K.new(); root.add_child(F); F.set_process(false)
		for e in F.T: e.d = 5.0
		return false
	var a := Time.get_ticks_usec(); F._process(1.0 / 60.0); t.append(Time.get_ticks_usec() - a)
	if n == 700:
		var s := t.duplicate(); s.sort()
		print("FLUX SEUL médiane %.2f ms · 99%% %.2f · pire %.2f · envois %d · %s" % [s[s.size() / 2] / 1000.0, s[int(s.size() * 0.99)] / 1000.0, s[-1] / 1000.0, F.envois, F.bilan(9000)])
		root.get_texture().get_image().save_png("/tmp/dl/ph/flux.png")
		g.settings.quality = 3
	if n == 1300:
		print("FLUX SEUL après passage en ULTRA : ", F.bilan(9000), " · envois ", F.envois); quit()
	return false
