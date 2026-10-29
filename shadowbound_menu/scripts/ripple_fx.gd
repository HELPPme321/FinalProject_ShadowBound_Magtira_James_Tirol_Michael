extends Node2D
## Rain ripples on a wet surface. Set `zone` (world px) in the scene.

@export var zone := Rect2(0, 0, 100, 20)
@export var max_ripples := 6
@export var spawn_rate := 2.2
@export var ripple_color := Color(0.6, 0.8, 1.0)

var _ripples: Array = []   # [position, age, life]


func _process(delta: float) -> void:
	if _ripples.size() < max_ripples and randf() < delta * spawn_rate:
		var p := zone.position + Vector2(randf() * zone.size.x, randf() * zone.size.y)
		_ripples.append([p, 0.0, randf_range(0.7, 1.2)])
	for r in _ripples:
		r[1] += delta
	_ripples = _ripples.filter(func(r): return r[1] < r[2])
	queue_redraw()


func _draw() -> void:
	for r in _ripples:
		var k: float = r[1] / r[2]
		draw_set_transform(r[0], 0.0, Vector2(1.0, 0.32))
		draw_arc(Vector2.ZERO, 2.0 + k * 16.0, 0.0, TAU, 20, Color(ripple_color, (1.0 - k) * 0.55), 1.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
