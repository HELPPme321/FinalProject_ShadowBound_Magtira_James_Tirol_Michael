class_name ShadowStyle
extends RefCounted
## Shared look for the Shadowbound menu: colors, panel style, procedural textures.
const CYAN := Color(0.35, 0.92, 1.0)
const BLUE := Color(0.16, 0.42, 0.78)
const INK := Color(0.03, 0.06, 0.11)
const TEXT := Color(0.72, 0.86, 0.97)

static func panel() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(INK.r, INK.g, INK.b, 0.9)
	sb.border_color = Color(BLUE.r, BLUE.g, BLUE.b, 0.95)
	sb.set_border_width_all(2)
	sb.corner_radius_top_left = 18
	sb.corner_radius_bottom_right = 18
	sb.corner_detail = 1
	sb.shadow_color = Color(CYAN.r, CYAN.g, CYAN.b, 0.22)
	sb.shadow_size = 22
	sb.set_content_margin_all(28)
	return sb

static func radial(px: int, col: Color) -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	g.colors = PackedColorArray([col, Color(col.r, col.g, col.b, col.a * 0.35), Color(col.r, col.g, col.b, 0.0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = px
	t.height = px
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	return t

static func dot_texture(radius: int, col: Color) -> ImageTexture:
	var d := radius * 2
	var img := Image.create(d, d, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := Vector2(radius - 0.5, radius - 0.5)
	for y in d:
		for x in d:
			var dist := Vector2(x, y).distance_to(c)
			if dist <= radius - 1.0:
				img.set_pixel(x, y, col)
			elif dist <= radius:
				img.set_pixel(x, y, Color(col.r, col.g, col.b, col.a * (radius - dist)))
	return ImageTexture.create_from_image(img)

static func streak_texture(w: int, h: int) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		var along := sin(PI * (float(y) + 0.5) / float(h))
		for x in w:
			var across := 1.0 - absf((float(x) + 0.5) / float(w) * 2.0 - 1.0)
			img.set_pixel(x, y, Color(0.8, 0.92, 1.0, pow(along, 1.6) * across))
	return ImageTexture.create_from_image(img)
