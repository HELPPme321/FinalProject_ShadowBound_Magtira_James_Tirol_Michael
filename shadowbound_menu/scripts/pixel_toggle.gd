extends Control
## Pixel on/off switch (click or Enter/Space).

signal changed(on: bool)

@export var on := false: set = _set_on

const TRACK := Color("0b1632")
const LINE := Color("375fae")
const FILL := Color("4fa8ff")
const HOT := Color("cfe6ff")


func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = Vector2(110, 30)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func _set_on(v: bool) -> void:
	on = v
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if event.is_action_pressed("ui_accept") or (mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT):
		grab_focus()
		on = not on
		changed.emit(on)
		accept_event()


func _draw() -> void:
	var cy := roundf(size.y * 0.5)
	var track := Rect2(4, cy - 11, 60, 22)
	draw_rect(track, FILL if on else TRACK)
	draw_rect(track, HOT if has_focus() else LINE, false, 1.0)
	var kx := 52.0 if on else 16.0
	var pts := PackedVector2Array([Vector2(kx, cy - 8), Vector2(kx + 8, cy), Vector2(kx, cy + 8), Vector2(kx - 8, cy)])
	draw_colored_polygon(pts, HOT)
