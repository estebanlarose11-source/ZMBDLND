class_name Rayons
## R2 f : rayons de lumière dans la poussière, là où le jour passe par une fente (planches, porte condamnée).
## Le coût est presque nul (une boîte ajoutée à l'image, pas de vraie lumière) : gardés en PC léger.

static var _shader: Shader
static var _noise: Texture2D

## Un rayon qui part de « from » vers « dir » : largeur w, épaisseur e, longueur len, couleur col, force k.
static func beam(parent: Node3D, from: Vector3, dir: Vector3, w: float, e: float, len: float, col := Color(0.82, 0.86, 0.95), k := 0.12) -> MeshInstance3D:
	if _shader == null:
		_shader = load("res://shaders/rayon.gdshader")
		var n := FastNoiseLite.new()
		n.frequency = 0.04
		n.fractal_octaves = 3
		var t := NoiseTexture2D.new()
		t.width = 128; t.height = 128; t.seamless = true
		t.noise = n
		_noise = t
	dir = dir.normalized()
	var box := BoxMesh.new()
	box.size = Vector3(w, e, len)
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("col", col)
	m.set_shader_parameter("energy", k)
	m.set_shader_parameter("size", box.size)
	m.set_shader_parameter("noise", _noise)
	var mi := MeshInstance3D.new()
	mi.mesh = box
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var up := Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT
	mi.transform = Transform3D(Basis.looking_at(dir, up), from + dir * len * 0.5)
	mi.name = "Rayon"
	parent.add_child(mi)
	return mi
