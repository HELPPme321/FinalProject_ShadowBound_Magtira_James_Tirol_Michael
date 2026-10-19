extends Control
## Restrained interface frame shared by the menu, pause panel and HUD.
## No full-screen particles, scan lines, or decorative noise.

@export var mode: String = "menu"
@export var accent_color: Color = Color("#88b4c1")

var _time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 0.0 or h <= 0.0:
		return

	var line := Color(accent_color.r, accent_color.g, accent_color.b, 0.13)
	var glint := Color(accent_color.r, accent_color.g, accent_color.b,
		0.12 + (sin(_time * 0.65) + 1.0) * 0.018)

	if mode == "menu":
		# One quiet divider holds the composition between the illustration and menu.
		var divider_x := w * 0.555
		draw_line(Vector2(divider_x, h * 0.23), Vector2(divider_x, h * 0.79), line, 1.0, true)
		draw_line(Vector2(divider_x - 1.0, h * 0.23), Vector2(divider_x + 12.0, h * 0.23), glint, 1.0, true)
		draw_line(Vector2(divider_x - 1.0, h * 0.79), Vector2(divider_x + 7.0, h * 0.79), line, 1.0, true)
		return

	# HUD/pause frame: just four corner registration marks; never boxes in the play area.
	var margin := 18.0
	var arm := 18.0
	var width := 1.0
	draw_line(Vector2(margin, margin), Vector2(margin + arm, margin), line, width, true)
	draw_line(Vector2(margin, margin), Vector2(margin, margin + arm), line, width, true)
	draw_line(Vector2(w - margin - arm, margin), Vector2(w - margin, margin), line, width, true)
	draw_line(Vector2(w - margin, margin), Vector2(w - margin, margin + arm), line, width, true)
	draw_line(Vector2(margin, h - margin), Vector2(margin + arm, h - margin), line, width, true)
	draw_line(Vector2(margin, h - margin - arm), Vector2(margin, h - margin), line, width, true)
	draw_line(Vector2(w - margin - arm, h - margin), Vector2(w - margin, h - margin), line, width, true)
	draw_line(Vector2(w - margin, h - margin - arm), Vector2(w - margin, h - margin), line, width, true)
