extends Control
## Lightweight procedural frame treatment for menus and overlays.
## Draws UI decoration only; it never intercepts input.

@export var mode: String = "menu"
@export var accent_color: Color = Color("#76e8ff")
@export var particle_count: int = 28

var _time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 0.0 or h <= 0.0:
		return

	var dim := Color(accent_color.r, accent_color.g, accent_color.b, 0.22)
	var faint := Color(accent_color.r, accent_color.g, accent_color.b, 0.07)
	var margin := 22.0
	var corner := 38.0

	# Four cut-corner frame marks.
	draw_line(Vector2(margin, margin + corner), Vector2(margin, margin), dim, 2.0, true)
	draw_line(Vector2(margin, margin), Vector2(margin + corner, margin), dim, 2.0, true)
	draw_line(Vector2(w - margin - corner, margin), Vector2(w - margin, margin), dim, 2.0, true)
	draw_line(Vector2(w - margin, margin), Vector2(w - margin, margin + corner), dim, 2.0, true)
	draw_line(Vector2(margin, h - margin - corner), Vector2(margin, h - margin), dim, 2.0, true)
	draw_line(Vector2(margin, h - margin), Vector2(margin + corner, h - margin), dim, 2.0, true)
	draw_line(Vector2(w - margin - corner, h - margin), Vector2(w - margin, h - margin), dim, 2.0, true)
	draw_line(Vector2(w - margin, h - margin - corner), Vector2(w - margin, h - margin), dim, 2.0, true)

	# Small top and bottom telemetry ticks.
	for i in range(18):
		var x := margin + 66.0 + float(i) * 13.0
		var alpha := 0.025 + 0.025 * (sin(_time * 1.4 + float(i) * 0.7) + 1.0)
		draw_line(Vector2(x, margin), Vector2(x, margin + (7.0 if i % 3 == 0 else 3.0)),
			Color(accent_color.r, accent_color.g, accent_color.b, alpha), 1.0)
		draw_line(Vector2(x, h - margin), Vector2(x, h - margin - (7.0 if i % 3 == 0 else 3.0)),
			Color(accent_color.r, accent_color.g, accent_color.b, alpha), 1.0)

	# Delicate moving scanline, not a full-screen overlay.
	var scan_y := fposmod(_time * 20.0, maxf(h - 2.0 * margin, 1.0)) + margin
	draw_line(Vector2(margin + 1.0, scan_y), Vector2(w - margin - 1.0, scan_y),
		Color(accent_color.r, accent_color.g, accent_color.b, 0.025), 1.0)

	for i in range(particle_count):
		var seed_x := fposmod(float(i * 71 + 29) * 0.6180339, 1.0)
		var seed_y := fposmod(float(i * 43 + 11) * 0.7548777, 1.0)
		var x := fposmod(seed_x * w + sin(_time * 0.32 + i) * 8.0, w)
		var y := fposmod(seed_y * h - _time * (3.0 + float(i % 4)), h)
		var alpha := 0.035 + (sin(_time * 1.1 + i * 2.0) + 1.0) * 0.025
		draw_circle(Vector2(x, y), 0.7 + float(i % 3) * 0.25,
			Color(accent_color.r, accent_color.g, accent_color.b, alpha))

	# A measured accent bracket that gives the interface a custom silhouette.
	if mode == "menu":
		var divider_x := w * 0.485
		draw_line(Vector2(divider_x, h * 0.16), Vector2(divider_x, h * 0.84), faint, 1.0, true)
		draw_line(Vector2(divider_x - 8.0, h * 0.18), Vector2(divider_x + 8.0, h * 0.18), dim, 1.5, true)
	else:
		draw_line(Vector2(w * 0.5 - 18.0, h - margin), Vector2(w * 0.5 + 18.0, h - margin), faint, 1.0, true)
