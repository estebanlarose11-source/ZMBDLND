extends "res://scripts/hud.gd"
## Le même écran de jeu, avec la carte de l'aéroport (assets/aero_tex/carte.png, 1 point par mètre : tools/aero/carte.gd).
func refresh_map() -> void:
	map_dirty = false
	if map_tex != null: return
	var p := "res://assets/aero_tex/carte.png"
	var t: Texture2D = load(p) if ResourceLoader.exists(p) else null
	map_img = t.get_image() if t else Image.create(64, 64, false, Image.FORMAT_RGBA8)
	if map_img.is_compressed(): map_img.decompress()
	map_tex = ImageTexture.create_from_image(map_img)
	map_mat.set_shader_parameter("map", map_tex)
	map_mat.set_shader_parameter("origin", Vector2(AeroMonde.X0, AeroMonde.Z0))
	map_mat.set_shader_parameter("size", Vector2(AeroMonde.X1 - AeroMonde.X0, AeroMonde.Z1 - AeroMonde.Z0))
