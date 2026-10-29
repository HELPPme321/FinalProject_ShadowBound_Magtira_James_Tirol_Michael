extends Node2D
## Twinkling distant windows and red aircraft beacons (additive, world px).

@export var windows := PackedVector2Array()
@export var beacons := PackedVector2Array()
@export var window_color := Color(1.0, 0.62, 0.25)
@export var beacon_color := Color(1.0, 0.15, 0.1)

var _t := 0.0


func _ready() -> void:
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	for i in windows.size():
		var a := maxf(0.0, sin(_t * (0.6 + 0.07 * (i % 5)) + i * 1.9) - 0.55) * 2.2
		if a > 0.0:
			draw_rect(Rect2(windows[i] - Vector2(2, 2), Vector2(4, 4)), Color(window_color, minf(a * 0.8, 1.0)))
	if fmod(_t, 1.6) < 0.15:
		for b in beacons:
			draw_circle(b, 5.0, Color(beacon_color, 0.25))
			draw_rect(Rect2(b - Vector2(1.5, 1.5), Vector2(3, 3)), beacon_color)
