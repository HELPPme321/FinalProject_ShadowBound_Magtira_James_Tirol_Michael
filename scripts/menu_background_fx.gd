extends Control
## Small amount of atmospheric motion over the existing menu illustration.
## The source artwork already contains its own smoke, rain and lamp bloom, so
## this layer adds only restrained parallax haze and a handful of lit dust flecks.

var has_background_art: bool = false
var _elapsed: float = 0.0
var _parallax := Vector2.ZERO
var _redraw_timer: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_elapsed += delta
	_redraw_timer += delta
	var target := (get_local_mouse_position() - size * 0.5) * 0.0025
	_parallax = _parallax.lerp(target, minf(delta * 1.1, 1.0))
	if _redraw_timer >= 0.08:
		_redraw_timer = 0.0
		queue_redraw()


func _draw() -> void:
	if not has_background_art:
		_draw_fallback_background()

	var w := size.x
	var h := size.y
	if w <= 0.0 or h <= 0.0:
		return

	# The art already paints its moon and lamp; these halos are barely visible.
	var pulse := 0.94 + sin(_elapsed * 0.42) * 0.025
	var moon := Vector2(w * 0.61 + _parallax.x * 0.10, h * 0.105 + _parallax.y * 0.10)
	draw_circle(moon, 48.0 * pulse, Color(0.40, 0.58, 0.76, 0.012))
	var lamp := Vector2(w * 0.415 + _parallax.x * 0.16, h * 0.205)
	draw_circle(lamp, 25.0 * pulse, Color(0.43, 0.71, 0.82, 0.018))

	# A soft dark veil only where the menu copy sits, not across the artwork.
	for strip in range(10):
		var t := float(strip) / 9.0
		var x := w * (0.56 + t * 0.44)
		draw_rect(Rect2(x, 0.0, w / 10.0 + 1.0, h),
			Color(0.008, 0.012, 0.025, 0.008 + t * 0.032))

	# A few slow dust flecks remain close to the lamp's light pool.
	for i in range(12):
		var seed_x := fposmod(float(i * 83 + 19) * 0.618033989, 1.0)
		var seed_y := fposmod(float(i * 47 + 7) * 0.754877666, 1.0)
		var x := lamp.x - w * 0.045 + seed_x * w * 0.11 + sin(_elapsed * 0.13 + float(i)) * 3.0
		var y := lamp.y + seed_y * h * 0.36 + cos(_elapsed * 0.15 + float(i) * 0.8) * 2.0
		var alpha := 0.022 + (sin(_elapsed * 0.65 + float(i) * 1.7) + 1.0) * 0.016
		draw_circle(Vector2(x, y), 0.65 + float(i % 2) * 0.25,
			Color(0.66, 0.79, 0.84, alpha))

	# Two low, broad traces suggest mist at street level without adding clutter.
	for band in range(2):
		var y := h * (0.82 + float(band) * 0.055) + sin(_elapsed * 0.18 + float(band)) * 5.0
		var drift := fposmod(_elapsed * (3.0 + float(band)), w + 240.0)
		draw_line(Vector2(-240.0 - drift, y), Vector2(w * 0.65 - drift, y + 4.0),
			Color(0.42, 0.52, 0.67, 0.010), 14.0, true)


func _draw_fallback_background() -> void:
	var w := size.x
	var h := size.y
	for strip in range(20):
		var t := float(strip) / 19.0
		var y := float(strip) * h / 20.0
		draw_rect(Rect2(0.0, y, w, h / 20.0 + 1.0),
			Color("#080b14").lerp(Color("#172132"), t))
	# Uneven skyline silhouettes, only used when the menu artwork is absent.
	var positions: Array[float] = [-0.08, 0.06, 0.18, 0.31, 0.45, 0.60, 0.74, 0.87]
	var heights: Array[float] = [0.22, 0.29, 0.17, 0.35, 0.25, 0.31, 0.20, 0.28]
	for i in range(positions.size()):
		var x := positions[i] * w
		var building_h := heights[i] * h
		draw_rect(Rect2(x, h * 0.72 - building_h, w * 0.115, building_h + h * 0.30),
			Color("#0b111d"))
		for row in range(3):
			if (i + row) % 3 != 0:
				draw_rect(Rect2(x + 12.0, h * 0.72 - building_h + 22.0 + float(row) * 34.0, 6.0, 11.0),
					Color(0.50, 0.44, 0.34, 0.22))
