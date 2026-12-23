extends SceneTree
## Met tools/*.gd dans un petit paquet (build/essais.pck) : les essais et les photos marchent alors sur le jeu exporté, lancé avec
## ZB_ESSAIS=<ce paquet>. Il n'est jamais livré.   godot --headless --path . --script tools/essais_pck.gd
func _init() -> void:
	var p := PCKPacker.new()
	p.pck_start("res://../build/essais.pck")
	for d in ["res://tools/", "res://tools/aero/"]:
		for f in DirAccess.get_files_at(d): if f.ends_with(".gd"): p.add_file(d + f, d + f)
	p.flush(); quit()
