class_name ShadowBirds
extends Control
## Silhouette bird flocks cross the moonlit sky now and then, plus moths circle the lamp.

@export var lamp_pos := Vector2(0.438, 0.170)
@export var moth_count := 7
@export var birds_enabled := true
var _flocks: Array = []
var _moths: Array = []
var _next_flock := 3.0
var _time := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in moth_count:
		_moths.append({
			"phase": randf() * TAU, "rx": randf_range(0.012, 0.035),
			"ry": randf_range(0.015, 0.045), "sx": randf_range(0.7, 1.6),
			"sy": randf_range(0.9, 2.1),
			"off": Vector2(randf_range(-0.01, 0.01), randf_range(-0.01, 0.03)),
		})

func _process(delta: float) -> void:
	_time += delta
	if birds_enabled:
		_next_flock -= delta
		if _next_flock <= 0.0:
			_spawn_flock()
			_next_flock = randf_range(16.0, 32.0)
	for f in _flocks:
		f["x"] += f["speed"] * delta
	_flocks = _flocks.filter(func(f: Dictionary) -> bool: return f["x"] < 1.25)
	queue_redraw()

func _spawn_flock() -> void:
	var birds: Array = []
	for i in randi_range(3, 6):
		birds.append({
			"dx": -i * randf_range(0.012, 0.022),
			"dy": randf_range(-0.02, 0.02) + i * 0.004,
			"scale": randf_range(0.8, 1.25), "phase": randf() * TAU,
		})
	_flocks.append({"x": -0.08, "y": randf_range(0.05, 0.20),
		"speed": randf_range(0.035, 0.055), "bob": randf() * TAU, "birds": birds})

func _draw() -> void:
	var s := size
	var unit := s.y * 0.016
	var ink := Color(0.015, 0.025, 0.05, 0.92)
	for f in _flocks:
		var by: float = f["y"] + sin(_time * 0.5 + f["bob"]) * 0.01
		for b in f["birds"]:
			var pos := Vector2((f["x"] + b["dx"]) * s.x, (by + b["dy"]) * s.y)
			var flap := sin(_time * 7.5 + b["phase"])
			_draw_bird(pos, unit * b["scale"], flap, ink)
	for m in _moths:
		var tt: float = _time * m["sx"] + m["phase"]
		var off: Vector2 = m["off"]
		var mp := Vector2((lamp_pos.x + off.x + cos(tt) * m["rx"]) * s.x,
			(lamp_pos.y + off.y + sin(tt * m["sy"] / m["sx"]) * m["ry"]) * s.y)
		var tw := 0.55 + 0.45 * sin(_time * 9.0 + m["phase"] * 3.0)
		draw_circle(mp, unit * 0.55, Color(0.7, 0.95, 1.0, 0.18 * tw))
		draw_circle(mp, unit * 0.22, Color(1.0, 0.95, 0.8, 0.9 * tw))
		var wing := unit * 0.35 * (0.5 + 0.5 * absf(sin(_time * 22.0 + m["phase"])))
		draw_line(mp + Vector2(-wing, 0.0), mp + Vector2(wing, 0.0), Color(1, 1, 1, 0.5 * tw), 1.5)

func _draw_bird(c: Vector2, u: float, flap: float, col: Color) -> void:
	var lift := flap * u * 0.9
	for side in [-1.0, 1.0]:
		var p0 := c
		var p1 := c + Vector2(side * u * 0.55, -u * 0.45 - lift * 0.55)
		var p2 := c + Vector2(side * u * 1.15, u * 0.08 - lift)
		var pts := PackedVector2Array()
		for i in 9:
			var t := i / 8.0
			pts.append(p0.lerp(p1, t).lerp(p1.lerp(p2, t), t))
		draw_polyline(pts, col, maxf(1.6, u * 0.16), true)
	draw_circle(c, maxf(1.2, u * 0.13), col)
