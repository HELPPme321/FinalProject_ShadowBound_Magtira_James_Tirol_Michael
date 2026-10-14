extends Control
## Draws subtle foreground atmosphere over the menu background.

var has_background_art := false
var _elapsed := 0.0
var _parallax := Vector2.ZERO


func _process(delta: float) -> void:
	_elapsed += delta
	var target := (get_local_mouse_position() - size * 0.5) * 0.004
	_parallax = _parallax.lerp(target, min(delta * 1.5, 1.0))
	queue_redraw()


func _draw() -> void:
	if not has_background_art:
		_draw_fallback_background()

	var w := size.x
	var h := size.y
	var pulse := 0.75 + (sin(_elapsed * 0.55) + 1.0) * 0.18

	# The supplied artwork's moon and street lamp get a very soft pulse.
	var moon := Vector2(w * 0.61 + _parallax.x * 0.15, h * 0.105 + _parallax.y * 0.15)
	draw_circle(moon, 57.0 * pulse, Color(0.35, 0.73, 1.0, 0.025))
	draw_circle(moon, 43.0 * pulse, Color(0.35, 0.73, 1.0, 0.035))
	var lamp := Vector2(w * 0.415 + _parallax.x * 0.25, h * 0.205)
	draw_circle(lamp, 42.0 * pulse, Color(0.41, 0.91, 1.0, 0.035))
	draw_circle(lamp, 19.0 * pulse, Color(0.50, 0.91, 1.0, 0.055))

	# Gently deepen the empty right side so UI stays readable without hiding the art.
	for strip in range(16):
		var t := float(strip) / 15.0
		var x := w * (0.49 + t * 0.51)
		draw_rect(Rect2(x, 0.0, w / 16.0 + 2.0, h), Color(0.012, 0.02, 0.06, 0.015 + t * 0.075))

	# Floating dust flecks with slow, deterministic movement.
	for i in range(70):
		var seed_x := fposmod(float(i * 83 + 19) * 0.618033989, 1.0)
		var seed_y := fposmod(float(i * 47 + 7) * 0.754877666, 1.0)
		var x := fposmod(seed_x * w + sin(_elapsed * 0.16 + float(i)) * 10.0 + _elapsed * (2.5 + float(i % 4)), w)
		var y := fposmod(seed_y * h + cos(_elapsed * 0.13 + float(i) * 0.8) * 8.0, h)
		var alpha := 0.08 + (sin(_elapsed * 0.9 + float(i) * 1.7) + 1.0) * 0.06
		draw_circle(Vector2(x, y), 0.7 + float(i % 3) * 0.25, Color(0.61, 0.85, 1.0, alpha))

	# Low-contrast drifting fog near the street and a little smoke near the menu title.
	for band in range(5):
		var y := h * (0.72 + float(band) * 0.06) + sin(_elapsed * 0.22 + float(band) * 1.4) * 8.0
		var drift := fposmod(_elapsed * (7.0 + float(band) * 2.2), w + 380.0)
		for segment in range(-1, int(w / 270.0) + 3):
			var x := float(segment) * 270.0 - drift
			draw_line(
				Vector2(x, y),
				Vector2(x + 310.0, y + sin(float(segment) + _elapsed * 0.16) * 9.0),
				Color(0.56, 0.74, 0.96, 0.018 + float(band) * 0.003),
				24.0 + float(band) * 4.0,
				true
			)

	for ribbon in range(4):
		var points := PackedVector2Array()
		for point in range(17):
			var t := float(point) / 16.0
			var x := w * (0.61 + t * 0.31) + _parallax.x * 0.2
			var wave := sin(t * 7.0 + _elapsed * 0.25 + float(ribbon) * 1.5) * (9.0 + float(ribbon) * 2.0)
			var y := h * (0.235 + t * 0.09) + wave + float(ribbon) * 7.0
			points.append(Vector2(x, y))
		for point in range(points.size() - 1):
			draw_line(points[point], points[point + 1], Color(0.28, 0.39, 0.78, 0.035 - float(ribbon) * 0.004), 8.0 - float(ribbon), true)


func _draw_fallback_background() -> void:
	var w := size.x
	var h := size.y
	for strip in range(18):
		var t := float(strip) / 17.0
		draw_rect(Rect2(0.0, float(strip) * h / 18.0, w, h / 18.0 + 1.0), Color("#070a18").lerp(Color("#19213b"), t))

	var moon := Vector2(w * 0.61, h * 0.105)
	draw_circle(moon, 56.0, Color(0.33, 0.65, 0.91, 0.06))
	draw_circle(moon, 30.0, Color("#d9edf9"))
	for layer in range(2):
		var step := w / 21.0
		for i in range(22):
			var x := float(i) * step
			var height := h * (0.12 + float((i * 17 + layer * 7) % 19) / 85.0)
			draw_rect(Rect2(x, h * (0.92 - float(layer) * 0.08) - height, step + 2.0, height), Color("#0c1224") if layer == 0 else Color("#10182d"))
