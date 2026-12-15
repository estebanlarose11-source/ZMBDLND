extends SceneTree
## Range les zombies de la horde fabriqués par tools/blender/zombies/horde.py dans assets/horde/ :
## <id>.glb (maillage fixe) et <id>.json recopiés, <id>.pos / <id>.nrm (données brutes) changés en textures Godot
## (<id>_pos.res en demi-flottants, <id>_nrm.res en octets).
##   godot --headless --path . --script tools/horde_res.gd -- <dossier de horde.py>
## Puis : godot --headless --import --path . && python3 tools/imports.py && godot --headless --import --path .

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var src: String = args[0] if args.size() > 0 else "/tmp/horde"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/horde"))
	for f in DirAccess.get_files_at(src):
		if not f.ends_with(".json"):
			continue
		var id := f.get_basename()
		var J: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(src.path_join(f)))
		var w := int(J.w)
		var h := int(J.h)
		var pos := FileAccess.get_file_as_bytes(src.path_join(id + ".pos"))
		var nrm := FileAccess.get_file_as_bytes(src.path_join(id + ".nrm"))
		var ip := Image.create_from_data(w, h, false, Image.FORMAT_RGBAH, pos)
		var inn := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, nrm)
		ResourceSaver.save(ImageTexture.create_from_image(ip), "res://assets/horde/%s_pos.res" % id, ResourceSaver.FLAG_COMPRESS)
		ResourceSaver.save(ImageTexture.create_from_image(inn), "res://assets/horde/%s_nrm.res" % id, ResourceSaver.FLAG_COMPRESS)
		for ext in [".glb", ".json"]:
			DirAccess.copy_absolute(src.path_join(id + ext), ProjectSettings.globalize_path("res://assets/horde/" + id + ext))
		print("horde : ", id, " ", w, " sommets × ", h, " images")
	quit()
