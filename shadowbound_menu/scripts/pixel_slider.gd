extends Control
## Segmented pixel slider (mouse drag, arrow keys). value is 0..1.

signal value_changed(v: float)
signal released

@export var value := 0.8: set = _set_value
@export var steps := 20

const TRACK := Color("0b1632")
const LINE := Color("375fae")
const FILL := Color("4fa8ff")
const HOT := Color("cfe6ff")

var _drag := false


func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = Vector2(300, 30)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func _set_value(v: float) -> void:
	value = clampf(v, 0.0, 1.0)
	queue_redraw()


func _set_from_x(x: float) -> void:
	var v := clampf((x - 8.0) / maxf(size.x - 16.0, 1.0), 0.0, 1.0)
	v = roundf(v * steps) / steps
	if not is_equal_approx(v, value):
		value = v
		value_changed.emit(value)


func _nudge(dir: int) -> void:
	var v := clampf(value + dir / float(steps), 0.0, 1.0)
	if not is_equal_approx(v, value):
		value = v
		value_changed.emit(value)
		released.emit()


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	var mm := event as InputEventMouseMotion
	if mb and mb.button_index == MOUSE_BUTTON_LEFT:
		_drag = mb.pressed
		if mb.pressed:
			grab_focus()
			_set_from_x(mb.position.x)
		else:
			released.emit()
		accept_event()
	elif mm and _drag:
		_set_from_x(mm.position.x)
		accept_event()
	elif event.is_action_pressed("ui_left"):
		_nudge(-1)
		accept_event()
	elif event.is_action_pressed("ui_right"):
		_nudge(1)
		accept_event()


func _draw() -> void:
	var cy := roundf(size.y * 0.5)
	var track := Rect2(8, cy - 5, size.x - 16, 10)
	draw_rect(track, TRACK)
	draw_rect(track, HOT if has_focus() else LINE, false, 1.0)
	var seg := floorf((size.x - 20.0) / steps)
	for i in steps:
		if (i + 0.5) / steps <= value:
			draw_rect(Rect2(10 + i * seg, cy - 3, seg - 2, 6), FILL)
	var gx := 8.0 + (size.x - 16.0) * value
	var r := 9.0 if has_focus() else 7.0
	var pts := PackedVector2Array([Vector2(gx, cy - r), Vector2(gx + r, cy), Vector2(gx, cy + r), Vector2(gx - r, cy)])
	draw_colored_polygon(pts, HOT if has_focus() else FILL)
