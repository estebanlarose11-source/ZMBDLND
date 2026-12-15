class_name Paint
## Dessiner une image (panneaux, plan du complexe, distributeurs…) avec les outils 2D du moteur, puis en faire une
## texture avec mipmaps (nette de près, sans scintillement de loin).

class Canvas extends Node2D:
	var fn: Callable
	func _draw() -> void:
		fn.call(self)

static var fonts := {}

static func font(name: String) -> Font:
	if not fonts.has(name):
		var p = {"bebas": "BebasNeue.woff2", "inter": "Inter-Regular.otf", "inter_b": "Inter-Bold.otf", "inter_k": "Inter-Black.otf",
			"inter_s": "Inter-SemiBold.otf", "serif_b": "LiberationSerif-Bold.ttf", "serif_i": "LiberationSerif-Italic.ttf"}[name]
		fonts[name] = load("res://assets/fonts/" + p)
		if name == "bebas":
			# le signe du Z-Dollar (Ƶ) et les lettres absentes de Bebas : pris dans Inter Black
			(fonts[name] as Font).fallbacks = [font("inter_k")]
	return fonts[name]

## Renvoie tout de suite une texture (vide), remplie dès que l'image est dessinée (une image plus tard).
static func make(w: int, h: int, fn: Callable) -> ImageTexture:
	var vp := SubViewport.new()
	vp.size = Vector2i(w, h)
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.msaa_2d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var c := Canvas.new()
	c.fn = fn
	vp.add_child(c)
	G.main.add_child(vp)
	var img := Image.create(w, h, true, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var tex := ImageTexture.create_from_image(img)
	_finish(vp, tex)
	return tex

static func _finish(vp: SubViewport, tex: ImageTexture) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.generate_mipmaps()
	tex.set_image(img)
	vp.queue_free()

## Texte centré sur x.
static func text(c: CanvasItem, f: String, s: int, x: float, y: float, t: String, col: Color, w := 0.0) -> void:
	var fo := font(f)
	if w <= 0.0:
		var sz := fo.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, s)
		c.draw_string(fo, Vector2(x - sz.x / 2.0, y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, s, col)
	else:
		c.draw_string(fo, Vector2(x - w / 2.0, y), t, HORIZONTAL_ALIGNMENT_CENTER, w, s, col)

static func text_l(c: CanvasItem, f: String, s: int, x: float, y: float, t: String, col: Color) -> void:
	c.draw_string(font(f), Vector2(x, y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, s, col)

static func blot(c: CanvasItem, x: float, y: float, r: float, col: Color) -> void:
	for k in 6:
		var a := 1.0 - k / 6.0
		c.draw_circle(Vector2(x, y), r * (1.0 - k / 7.0), Color(col.r, col.g, col.b, col.a * 0.25 * a))
