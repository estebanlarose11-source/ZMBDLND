class_name Emballage
## R5 a : les produits des rayons (boîtes de médicaments, épicerie, conserves, cartons, archives) en vrais emballages
## imprimés au lieu de pavés de couleur. Un maillage de boîte et un de conserve, aux UV dépliés sur une case de
## l'atlas (voir tools/emballages.py) ; la case est choisie par la couleur de l'instance du MultiMesh.
## Taille de référence : 0,12 × 0,18 × 0,10 m (comme l'ancien pavé), redimensionnée par la transformation.

const SX := 0.12
const SY := 0.18
const SZ := 0.10
const FX := 0.22            # début de la face avant dans la case
const TOP := 0.17           # le dessus : en haut de la bande du flanc

static var _box: ArrayMesh
static var _can: ArrayMesh
static var _mat: ShaderMaterial

## La couleur d'instance qui choisit la case (col 0..7, row 0..4) et la teinte.
static func cell(col: int, row: int, shade := 1.0) -> Color:
	return Color((col + 0.5) / 8.0, (row + 0.5) / 5.0, shade, 1.0)

static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/emballage.gdshader")
		_mat.set_shader_parameter("atlas", load("res://assets/ville/emballages.png"))
	return _mat

static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, u0: float, v0: float, u1: float, v1: float) -> void:
	# a b c d : haut-gauche, haut-droite, bas-droite, bas-gauche vus de face
	var pts := [a, b, c, a, c, d]
	var uvs := [Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v0), Vector2(u1, v1), Vector2(u0, v1)]
	for i in 6:
		st.set_normal(n); st.set_color(Color.WHITE); st.set_uv(uvs[i]); st.add_vertex(pts[i])

static func box() -> ArrayMesh:
	if _box: return _box
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x := SX / 2.0; var y := SY / 2.0; var z := SZ / 2.0
	# face avant (+z) et arrière (-z) : l'étiquette
	_quad(st, Vector3(-x, y, z), Vector3(x, y, z), Vector3(x, -y, z), Vector3(-x, -y, z), Vector3.BACK, FX, 0.0, 1.0, 1.0)
	_quad(st, Vector3(x, y, -z), Vector3(-x, y, -z), Vector3(-x, -y, -z), Vector3(x, -y, -z), Vector3.FORWARD, FX, 0.0, 1.0, 1.0)
	# flancs
	_quad(st, Vector3(x, y, z), Vector3(x, y, -z), Vector3(x, -y, -z), Vector3(x, -y, z), Vector3.RIGHT, 0.0, TOP, 0.2, 1.0)
	_quad(st, Vector3(-x, y, -z), Vector3(-x, y, z), Vector3(-x, -y, z), Vector3(-x, -y, -z), Vector3.LEFT, 0.0, TOP, 0.2, 1.0)
	# dessus, dessous
	_quad(st, Vector3(-x, y, -z), Vector3(x, y, -z), Vector3(x, y, z), Vector3(-x, y, z), Vector3.UP, 0.0, 0.0, 0.2, TOP)
	_quad(st, Vector3(-x, -y, z), Vector3(x, -y, z), Vector3(x, -y, -z), Vector3(-x, -y, -z), Vector3.DOWN, 0.0, 0.0, 0.2, TOP)
	st.generate_tangents()
	_box = st.commit()
	return _box

## Conserve ou flacon : cylindre de 12 pans dans la même boîte de référence, l'étiquette fait le tour.
static func can() -> ArrayMesh:
	if _can: return _can
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := SX / 2.0 * 0.85; var y := SY / 2.0
	var n := 12
	for i in n:
		var a0 := TAU * i / n; var a1 := TAU * (i + 1) / n
		var p0 := Vector3(sin(a0) * r, 0, cos(a0) * r); var p1 := Vector3(sin(a1) * r, 0, cos(a1) * r)
		var u0 := FX + (1.0 - FX) * i / n; var u1 := FX + (1.0 - FX) * (i + 1) / n
		var n0 := p0.normalized(); var n1 := p1.normalized()
		var pts := [p0 + Vector3.UP * y, p1 + Vector3.UP * y, p1 - Vector3.UP * y, p0 + Vector3.UP * y, p1 - Vector3.UP * y, p0 - Vector3.UP * y]
		var nrm := [n0, n1, n1, n0, n1, n0]
		var uvs := [Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, 1), Vector2(u0, 0), Vector2(u1, 1), Vector2(u0, 1)]
		for k in 6:
			st.set_normal(nrm[k]); st.set_color(Color.WHITE); st.set_uv(uvs[k]); st.add_vertex(pts[k])
		for s in [1.0, -1.0]:          # couvercle et fond (dans la bande du flanc)
			var c: Vector3 = Vector3.UP * y * s
			var tri := [c, c + p1, c + p0] if s > 0 else [c, c + p0, c + p1]
			for q in tri:
				var qv: Vector3 = q
				st.set_normal(Vector3.UP * s); st.set_color(Color.WHITE)
				st.set_uv(Vector2(0.1 + qv.x / r * 0.09, TOP / 2.0 + qv.z / r * 0.08)); st.add_vertex(qv)
	st.generate_tangents()
	_can = st.commit()
	return _can
