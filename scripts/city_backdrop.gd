extends Node2D
## Quiet, authored night-city backdrop for SHADOW DELIVERY.
## The player's small sprite palette leads the eye; the city stays low-contrast,
## with only a few warm windows and cool moonlit edges. Geometry remains readable.

@export var camera_path: NodePath = NodePath("../Camera2D")
@export_range(0.0, 0.3, 0.01) var far_parallax: float = 0.09
@export_range(0.0, 0.5, 0.01) var near_parallax: float = 0.22
@export var draw_weather: bool = true

var _camera: Camera2D
var _background_texture: Texture2D
var _camera_x: float = 0.0
var _time: float = 0.0
var _redraw_wait: float = 0.0


func _ready() -> void:
	_camera = get_node_or_null(camera_path) as Camera2D
	z_index = 0

	# Prefer the hand-painted background pack. Keep the procedural fallback
	# for teammates who haven't copied the art files into the project yet.
	var background_path := "res://assets/backgrounds/level_1_dark_city.jpg"
	if ResourceLoader.exists(background_path):
		_background_texture = load(background_path) as Texture2D

	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	_redraw_wait += delta

	if is_instance_valid(_camera):
		# Camera-follow plus a little drift gives the background depth without
		# letting the edges of the texture enter the viewport in this compact room.
		global_position = Vector2(_camera.global_position.x * 0.90, _camera.global_position.y * 0.95)
		_camera_x = _camera.global_position.x

	# Atmosphere moves slowly; don't rebuild every line and window every frame.
	if _redraw_wait >= 0.08:
		_redraw_wait = 0.0
		queue_redraw()


func _draw() -> void:
	if _background_texture != null:
		# The image's lower half is deliberately open paving for the actors,
		# while buildings and moon sit behind them in the upper half.
		draw_texture_rect(
			_background_texture,
			Rect2(-640.0, -470.0, 1280.0, 720.0),
			false,
			Color.WHITE
		)
		return

	# Fallback for a project checkout without the supplied image pack.
	_draw_sky()
	_draw_distant_roofs()
	_draw_alley_facades()
	_draw_street()
	_draw_lamps_and_steam()
	if draw_weather:
		_draw_weather()


func _draw_sky() -> void:
	draw_rect(Rect2(-850.0, -520.0, 1700.0, 1040.0), Color("#080b13"))

	# Restrained moon haze; there is no full-screen neon bloom.
	for strip in range(18):
		var t := float(strip) / 17.0
		var y := -500.0 + t * 440.0
		var tint := Color("#080b13").lerp(Color("#101827"), t)
		draw_rect(Rect2(-850.0, y, 1700.0, 27.0), tint)

	var moon := Vector2(-255.0 - _camera_x * 0.035, -220.0)
	draw_circle(moon, 86.0, Color(0.39, 0.52, 0.69, 0.025))
	draw_circle(moon, 55.0, Color(0.52, 0.63, 0.76, 0.035))
	draw_circle(moon, 34.0, Color("#9baec1"))
	draw_circle(moon + Vector2(8.0, -3.0), 29.0, Color("#b3becb"))
	# Two quiet moon markings keep the light from reading as a flat icon.
	draw_circle(moon + Vector2(-11.0, -8.0), 5.0, Color(0.24, 0.31, 0.42, 0.20))
	draw_circle(moon + Vector2(12.0, 9.0), 7.0, Color(0.24, 0.31, 0.42, 0.16))


func _draw_distant_roofs() -> void:
	var start_positions: Array[float] = [
		-1050.0, -890.0, -735.0, -580.0, -420.0, -250.0, -80.0,
		95.0, 265.0, 440.0, 610.0, 780.0, 950.0, 1110.0
	]
	var widths: Array[float] = [
		145.0, 112.0, 138.0, 151.0, 119.0, 153.0, 130.0,
		126.0, 154.0, 121.0, 142.0, 133.0, 151.0, 128.0
	]
	var heights: Array[float] = [
		145.0, 205.0, 174.0, 250.0, 186.0, 224.0, 160.0,
		198.0, 236.0, 172.0, 260.0, 188.0, 214.0, 160.0
	]
	var offset := fposmod(_camera_x * far_parallax, 165.0)

	for i in range(start_positions.size()):
		var x := start_positions[i] - offset
		var width := widths[i]
		var top := -64.0 - heights[i]
		var roof_style := i % 4
		var points := PackedVector2Array()

		match roof_style:
			0:
				points = PackedVector2Array([
					Vector2(x, 5), Vector2(x, top + 16), Vector2(x + 13, top + 16),
					Vector2(x + 13, top), Vector2(x + width - 21, top),
					Vector2(x + width - 21, top + 9), Vector2(x + width, top + 18),
					Vector2(x + width, 5)
				])
			1:
				points = PackedVector2Array([
					Vector2(x, 5), Vector2(x, top + 23), Vector2(x + 28, top + 23),
					Vector2(x + 28, top), Vector2(x + width - 10, top),
					Vector2(x + width - 10, top + 14), Vector2(x + width, top + 14),
					Vector2(x + width, 5)
				])
			2:
				points = PackedVector2Array([
					Vector2(x, 5), Vector2(x, top + 12), Vector2(x + width * 0.32, top + 12),
					Vector2(x + width * 0.32, top), Vector2(x + width * 0.72, top),
					Vector2(x + width * 0.72, top + 19), Vector2(x + width, top + 25),
					Vector2(x + width, 5)
				])
			_:
				points = PackedVector2Array([
					Vector2(x, 5), Vector2(x, top + 18), Vector2(x + width * 0.22, top + 18),
					Vector2(x + width * 0.22, top + 7), Vector2(x + width * 0.78, top + 7),
					Vector2(x + width * 0.78, top), Vector2(x + width, top),
					Vector2(x + width, 5)
				])

		var wall_tint := Color("#0b111e")
		if i % 3 == 1:
			wall_tint = Color("#0d1422")
		elif i % 4 == 2:
			wall_tint = Color("#0a101c")
		draw_colored_polygon(points, wall_tint)
		draw_line(Vector2(x + 2.0, top + 17.0), Vector2(x + width - 3.0, top + 17.0),
			Color(0.31, 0.43, 0.55, 0.18), 1.0, true)

		# Windows sit in purposeful groups, not a uniform lit grid.
		var rows := int((heights[i] - 34.0) / 43.0)
		for row in range(maxi(rows, 1)):
			for col in range(3):
				if (i * 7 + row * 5 + col * 3) % 7 == 0:
					continue
				var wx := x + 19.0 + float(col) * 33.0
				var wy := top + 32.0 + float(row) * 43.0
				if wy > -48.0:
					continue
				var window_color := Color(0.62, 0.52, 0.38, 0.20)
				if (i + row + col) % 5 == 0:
					window_color = Color(0.34, 0.54, 0.68, 0.18)
				draw_rect(Rect2(wx, wy, 7.0, 15.0), window_color)

		# Rooftop details differ from building to building.
		if i % 4 == 1:
			draw_line(Vector2(x + width * 0.65, top), Vector2(x + width * 0.65, top - 25.0),
				Color("#1b293a"), 2.0, true)
			draw_line(Vector2(x + width * 0.65 - 5.0, top - 20.0), Vector2(x + width * 0.65 + 5.0, top - 20.0),
				Color("#26384b"), 2.0, true)
		elif i % 5 == 2:
			draw_rect(Rect2(x + width * 0.52, top - 13.0, 24.0, 13.0), Color("#101929"))
			draw_line(Vector2(x + width * 0.52, top - 13.0), Vector2(x + width * 0.52 + 24.0, top - 13.0),
				Color(0.35, 0.50, 0.61, 0.24), 1.0, true)


func _draw_alley_facades() -> void:
	var offset := fposmod(_camera_x * near_parallax, 300.0)

	# The left wall has a stepped cornice and recessed service doorway.
	var left_points := PackedVector2Array([
		Vector2(-710.0 - offset, -170.0), Vector2(-530.0 - offset, -208.0),
		Vector2(-500.0 - offset, -145.0), Vector2(-385.0 - offset, -95.0),
		Vector2(-385.0 - offset, 80.0), Vector2(-710.0 - offset, 135.0)
	])
	draw_colored_polygon(left_points, Color("#0b111c"))
	draw_line(Vector2(-530.0 - offset, -208.0), Vector2(-500.0 - offset, -145.0),
		Color(0.31, 0.43, 0.53, 0.28), 2.0, true)
	draw_line(Vector2(-500.0 - offset, -145.0), Vector2(-385.0 - offset, -95.0),
		Color(0.31, 0.43, 0.53, 0.20), 1.0, true)

	# Stone courses and a few chipped seams, barely brighter than the wall.
	for row in range(6):
		var y := -145.0 + float(row) * 40.0
		draw_line(Vector2(-710.0 - offset, y), Vector2(-390.0 - offset, y - 20.0),
			Color(0.28, 0.36, 0.46, 0.095), 1.0, true)
		for col in range(4):
			var x := -660.0 + float(col) * 72.0 + (18.0 if row % 2 == 0 else 0.0)
			draw_line(Vector2(x - offset, y - 4.0), Vector2(x + 9.0 - offset, y - 7.0),
				Color(0.30, 0.37, 0.46, 0.10), 1.0, true)

	# Right facade is taller and less regular, with a narrow lit service window.
	var right_points := PackedVector2Array([
		Vector2(395.0 - offset, -104.0), Vector2(465.0 - offset, -159.0),
		Vector2(465.0 - offset, -207.0), Vector2(710.0 - offset, -252.0),
		Vector2(710.0 - offset, 143.0), Vector2(395.0 - offset, 86.0)
	])
	draw_colored_polygon(right_points, Color("#0c111b"))
	draw_line(Vector2(465.0 - offset, -207.0), Vector2(710.0 - offset, -252.0),
		Color(0.34, 0.43, 0.53, 0.22), 2.0, true)
	draw_line(Vector2(395.0 - offset, -104.0), Vector2(395.0 - offset, 86.0),
		Color(0.29, 0.39, 0.50, 0.22), 2.0, true)

	# Recessed shutter and one warm service light add a little story to the alley.
	draw_rect(Rect2(480.0 - offset, -111.0, 84.0, 82.0), Color("#080d15"))
	draw_rect(Rect2(490.0 - offset, -102.0, 64.0, 64.0), Color("#101723"))
	for line_index in range(5):
		var y := -92.0 + float(line_index) * 10.0
		draw_line(Vector2(493.0 - offset, y), Vector2(550.0 - offset, y),
			Color(0.31, 0.39, 0.48, 0.20), 1.0, true)
	draw_rect(Rect2(621.0 - offset, -142.0, 14.0, 26.0), Color(0.57, 0.47, 0.31, 0.45))
	draw_rect(Rect2(619.0 - offset, -145.0, 18.0, 3.0), Color(0.44, 0.49, 0.51, 0.25))


func _draw_street() -> void:
	# Broad dark pavement keeps the characters and interactive geometry readable.
	draw_rect(Rect2(-820.0, -26.0, 1640.0, 680.0), Color("#0a0f18"))
	draw_rect(Rect2(-820.0, -28.0, 1640.0, 3.0), Color(0.33, 0.43, 0.52, 0.28))
	draw_rect(Rect2(-820.0, -21.0, 1640.0, 11.0), Color(0.035, 0.055, 0.078, 0.88))

	# Perspective seams taper towards the end of the alley, but remain understated.
	for row in range(9):
		var t := float(row) / 8.0
		var y := 12.0 + t * 520.0
		var half_width := 130.0 + t * 600.0
		draw_line(Vector2(-half_width, y), Vector2(half_width, y),
			Color(0.29, 0.37, 0.46, 0.10 + t * 0.025), 1.0, true)

	for seam in range(16):
		var base_x := float(seam) * 91.0 - 685.0
		var start_y := 18.0 + float(seam % 3) * 6.0
		draw_line(Vector2(base_x, start_y), Vector2(base_x + 38.0, 520.0),
			Color(0.25, 0.34, 0.43, 0.065), 1.0, true)

	# Three shallow puddles pick up the moonlight; they are not emissive neon strips.
	_draw_puddle(Vector2(-238.0, 178.0), 67.0, 11.0, Color(0.32, 0.48, 0.60, 0.12))
	_draw_puddle(Vector2(172.0, 284.0), 94.0, 13.0, Color(0.29, 0.38, 0.54, 0.11))
	_draw_puddle(Vector2(330.0, 103.0), 42.0, 8.0, Color(0.37, 0.46, 0.56, 0.10))

	# Drain, slightly off-centre, so foreground details feel placed rather than tiled.
	draw_circle(Vector2(-52.0, 351.0), 24.0, Color("#070b12"))
	draw_arc(Vector2(-52.0, 351.0), 24.0, 0.0, TAU, 40, Color(0.31, 0.39, 0.47, 0.24), 1.5, true)
	for slot in range(5):
		var y := 339.0 + float(slot) * 6.0
		draw_line(Vector2(-66.0, y), Vector2(-38.0, y), Color(0.29, 0.38, 0.47, 0.21), 1.0, true)


func _draw_puddle(center: Vector2, radius_x: float, radius_y: float, tint: Color) -> void:
	var points := PackedVector2Array()
	for i in range(22):
		var angle := TAU * float(i) / 22.0
		var wobble := 0.88 + 0.12 * sin(float(i) * 2.7 + center.x)
		points.append(center + Vector2(cos(angle) * radius_x * wobble, sin(angle) * radius_y * wobble))
	draw_colored_polygon(points, tint)
	draw_polyline(points, Color(tint.r + 0.08, tint.g + 0.09, tint.b + 0.10, tint.a * 0.75), 1.0, true)
	draw_line(center + Vector2(-radius_x * 0.35, -1.0), center + Vector2(radius_x * 0.20, -2.0),
		Color(0.60, 0.73, 0.81, tint.a * 0.60), 1.0, true)


func _draw_lamps_and_steam() -> void:
	# Only two fixtures light the alley; their placement creates the perspective.
	for lamp_index in range(2):
		var x := (-326.0 if lamp_index == 0 else 348.0) - fposmod(_camera_x * near_parallax, 300.0)
		var top_y := -151.0 if lamp_index == 0 else -128.0
		var base_y := 25.0 if lamp_index == 0 else 12.0
		draw_line(Vector2(x, top_y), Vector2(x, base_y), Color("#202b38"), 4.0, true)
		draw_line(Vector2(x - 3.0, top_y + 7.0), Vector2(x + 19.0, top_y + 7.0),
			Color("#263647"), 3.0, true)
		draw_circle(Vector2(x + 17.0, top_y + 7.0), 25.0, Color(0.40, 0.60, 0.73, 0.035))
		draw_circle(Vector2(x + 17.0, top_y + 7.0), 7.0, Color(0.57, 0.70, 0.75, 0.27))
		draw_line(Vector2(x + 17.0, top_y + 12.0), Vector2(x + 33.0, base_y),
			Color(0.35, 0.49, 0.59, 0.035), 18.0, true)

	# Steam leaks from a street grate in one slow, low ribbon.
	for strand in range(3):
		var offset := fposmod(_time * (5.5 + float(strand) * 1.3), 60.0)
		var start := Vector2(215.0 + float(strand) * 9.0, 226.0 - offset)
		draw_line(start, start + Vector2(36.0, -18.0), Color(0.45, 0.56, 0.64, 0.045), 5.0, true)


func _draw_weather() -> void:
	for i in range(17):
		var seed_x := fposmod(float(i * 83 + 19) * 0.618033989, 1.0)
		var seed_y := fposmod(float(i * 47 + 7) * 0.754877666, 1.0)
		var x := seed_x * 1000.0 - 500.0 + sin(_time * 0.22 + float(i)) * 4.0
		var y := fposmod(seed_y * 560.0 + _time * (17.0 + float(i % 4) * 5.0), 560.0) - 280.0
		draw_line(Vector2(x, y), Vector2(x - 1.5, y + 6.0),
			Color(0.65, 0.76, 0.85, 0.075), 1.0, true)
