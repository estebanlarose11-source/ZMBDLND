extends "res://scripts/hud.gd"
## Le même écran de jeu, avec la carte de l'aéroport (assets/aero_tex/carte.png, 1 point par mètre : tools/aero/carte.gd).
func _init() -> void:
	chapitre = {"n": 2, "nom": "Le Pont aérien", "autre": 1, "vers": "Chapitre 1 : La Brèche",
		"chap": "Revenir au complexe et à la ville. Le jeu se relance ; ta partie du chapitre 2 reste là.",
		"normal": "L'aéroport, du crash de l'hélicoptère au décollage. La partie s'enregistre toute seule à chaque étape.",
		"duo": "Deux PC, dans la même maison ou chacun chez soi avec un code. Ouvrez tous les deux le chapitre 2, puis rejoignez-vous."}

func _focus_mode(k: String) -> void:
	super(k)
	if k == "cont": cont_desc.text = "Reprendre à la dernière étape.\n" + G.sauve.summary()

func show_screen(nm: String) -> void:
	super(nm)
	if nm == "pause": save_b.text = "Sauvegarde : à chaque étape"

func show_over() -> void:
	super()
	if G.win: over_title.text = "FIN DU CHAPITRE 2"
	over_ref.text = "Dernière étape"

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
