extends Node2D
## Procedural night-city layer. The artwork is code-drawn so no external
## background pack is required. Existing level geometry draws over it.

@export var camera_path: NodePath = NodePath("../Camera2D")
@export var far_parallax: float = 0.12
@export var near_parallax: float = 0.28

var _camera: Camera2D
var _camera_x: float = 0.0
var _time: float = 0.0


func _ready() -> void:
	_camera = get_node_or_null(camera_path) as Camera2D
	z_index = -1
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	if is_instance_valid(_camera):
		global_position = _camera.global_position
		_camera_x = _camera.global_position.x
	queue_redraw()


func _draw() -> void:
	# The node follows the camera; these coordinates are screen-centred.
	draw_rect(Rect2(-1800.0, -1100.0, 3600.0, 2200.0), Color("#060914"))

	# Atmospheric sky gradient.
	for strip in range(22):
		var t := float(strip) / 21.0
		var y := -700.0 + t * 850.0
		var top := Color("#080c1c")
		var bottom := Color("#11152c")
		draw_rect(Rect2(-1800.0, y, 3600.0, 42.0), top.lerp(bottom, t))
	draw_circle(Vector2(280.0, -290.0), 230.0, Color(0.12, 0.31, 0.62, 0.07))
	draw_circle(Vector2(280.0, -290.0), 128.0, Color(0.20, 0.45, 0.76, 0.045))
	draw_circle(Vector2(280.0, -290.0), 55.0, Color(0.69, 0.83, 0.98, 0.10))

	# Far skyline: narrow buildings with scattered windows.
	var far_shift := fposmod(_camera_x * far_parallax + 4000.0, 142.0)
	for i in range(-22, 23):
		var x := float(i) * 142.0 - far_shift
		var building_h := 150.0 + float(abs(i * 37 + 13) % 190)
		var top := -125.0 - building_h
		var width := 118.0 + float(abs(i * 19 + 5) % 21)
		draw_rect(Rect2(x, top, width, building_h + 260.0), Color("#0b1226"))
		draw_rect(Rect2(x + 7.0, top + 7.0, width - 14.0, 3.0), Color(0.23, 0.55, 0.78, 0.20))
		for row in range(int(building_h / 25.0)):
			for col in range(3):
				if (i * 17 + row * 7 + col * 11) % 5 == 0:
					continue
				var wx := x + 13.0 + float(col) * 28.0
				var wy := top + 17.0 + float(row) * 24.0
				var glow := 0.12 + 0.12 * (0.5 + 0.5 * sin(_time * 0.45 + i + row * 0.8))
				var tint := Color(0.24, 0.72, 0.96, glow) if (i + col) % 3 == 0 else Color(0.97, 0.67, 0.36, glow * 0.75)
				draw_rect(Rect2(wx, wy, 8.0, 12.0), tint)

	# Mid-distance rooftop silhouettes and neon sign panels.
	var near_shift := fposmod(_camera_x * near_parallax + 3000.0, 246.0)
	for i in range(-12, 13):
		var x := float(i) * 246.0 - near_shift
		var top := -85.0 - float(abs(i * 31 + 7) % 100)
		var width := 190.0 + float(abs(i * 13) % 30)
		draw_rect(Rect2(x, top, width, 300.0), Color("#0b1020"))
		draw_rect(Rect2(x + 14.0, top + 15.0, width - 28.0, 2.0), Color(0.28, 0.45, 0.65, 0.35))
		for row in range(4):
			for col in range(5):
				if (i + row * 3 + col * 5) % 4 == 0:
					continue
				var window_color := Color(0.17, 0.68, 0.92, 0.25) if (i + col) % 2 == 0 else Color(0.86, 0.49, 0.30, 0.19)
				draw_rect(Rect2(x + 20.0 + col * 30.0, top + 31.0 + row * 25.0, 10.0, 14.0), window_color)
		if i % 3 == 0:
			draw_rect(Rect2(x + width - 20.0, top + 35.0, 4.0, 63.0), Color(0.19, 0.72, 0.96, 0.55))
			draw_rect(Rect2(x + width - 24.0, top + 42.0, 12.0, 42.0), Color(0.15, 0.57, 0.92, 0.08))

	# Wet street and reflected neon.
	draw_rect(Rect2(-1800.0, 154.0, 3600.0, 1100.0), Color("#080d19"))
	draw_rect(Rect2(-1800.0, 154.0, 3600.0, 3.0), Color(0.23, 0.65, 0.86, 0.34))
	for i in range(28):
		var x := float(i) * 138.0 - fposmod(_camera_x * 0.06, 138.0) - 1700.0
		var y := 192.0 + float((i * 23 + 9) % 170)
		var width := 28.0 + float((i * 17) % 92)
		var tint := Color(0.12, 0.63, 0.88, 0.08) if i % 2 == 0 else Color(0.57, 0.19, 0.83, 0.07)
		draw_line(Vector2(x, y), Vector2(x + width, y + 2.0), tint, 2.0, true)
	for lane in range(7):
		var lane_x := float(lane) * 285.0 - fposmod(_camera_x * 0.03, 285.0) - 900.0
		draw_line(Vector2(lane_x, 320.0), Vector2(lane_x + 72.0, 320.0), Color(0.43, 0.62, 0.73, 0.16), 2.0, true)

	# Street lamps with soft pools of light.
	for i in range(5):
		var lx := float(i) * 430.0 - fposmod(_camera_x * 0.18, 430.0) - 760.0
		draw_line(Vector2(lx, -55.0), Vector2(lx, 155.0), Color("#1a273b"), 5.0, true)
		draw_line(Vector2(lx - 22.0, -55.0), Vector2(lx + 25.0, -55.0), Color("#35455c"), 5.0, true)
		draw_circle(Vector2(lx + 18.0, -54.0), 42.0, Color(0.24, 0.76, 1.0, 0.045))
		draw_circle(Vector2(lx + 18.0, -54.0), 12.0, Color(0.48, 0.87, 1.0, 0.24))
		draw_line(Vector2(lx + 18.0, -42.0), Vector2(lx + 65.0, 145.0), Color(0.24, 0.63, 0.91, 0.025), 30.0, true)

	# Slow fog bands cross the ground but stay subtle.
	for band in range(6):
		var y := 170.0 + float(band) * 42.0 + sin(_time * 0.3 + band) * 7.0
		var drift := fposmod(_time * (9.0 + band * 2.0), 700.0)
		draw_line(Vector2(-1700.0 - drift, y), Vector2(1700.0 - drift, y + 7.0),
			Color(0.30, 0.55, 0.78, 0.028 + float(band) * 0.002), 24.0 + band * 3.0, true)

	# Rain/dust particles.
	for i in range(72):
		var seed_x := fposmod(float(i * 83 + 17) * 0.6180339, 1.0)
		var seed_y := fposmod(float(i * 47 + 31) * 0.7548777, 1.0)
		var px := seed_x * 2300.0 - 1150.0 + sin(_time * 0.6 + i) * 9.0
		var py := fposmod(seed_y * 800.0 + _time * (35.0 + float(i % 5) * 11.0), 800.0) - 400.0
		draw_line(Vector2(px, py), Vector2(px - 2.0, py + 8.0), Color(0.62, 0.83, 1.0, 0.15), 1.0, true)
