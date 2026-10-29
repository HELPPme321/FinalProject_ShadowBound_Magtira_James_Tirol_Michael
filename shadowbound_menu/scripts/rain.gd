extends Node2D
## Screen-space rain: thin far streaks, longer near streaks, slow lens droplets.
## Lines are drawn 1 px wide with no anti-aliasing to stay crisp.

@export var view_size := Vector2(1280, 720)
@export var wind := Vector2(0.34, 1.0)
@export var far_count := 190
@export var near_count := 60
@export var lens_count := 7

const FAR := [380.0, 560.0, 10.0, 20.0]     # speed min/max, length min/max
const NEAR := [640.0, 900.0, 26.0, 42.0]
const FAR_COLOR := Color(0.55, 0.72, 0.95, 0.22)
const NEAR_COLOR := Color(0.72, 0.86, 1.0, 0.45)

var _far: Array = []
var _near: Array = []
var _lens: Array = []


func _ready() -> void:
	for i in far_count:
		_far.append(_spawn(FAR, true))
	for i in near_count:
		_near.append(_spawn(NEAR, true))
	for i in lens_count:
		_lens.append(Vector4(randf_range(40.0, view_size.x - 40.0), randf_range(0.0, view_size.y),
				randf_range(2.0, 4.0), randf_range(18.0, 40.0)))


func _spawn(params: Array, anywhere: bool) -> Vector4:
	var y := randf_range(-60.0, view_size.y) if anywhere else randf_range(-120.0, -10.0)
	return Vector4(randf_range(-220.0, view_size.x), y,
			randf_range(params[0], params[1]), randf_range(params[2], params[3]))


func _advance(arr: Array, params: Array, delta: float) -> void:
	for i in arr.size():
		var p: Vector4 = arr[i]
		p.x += p.z * wind.x * delta
		p.y += p.z * delta
		if p.y > view_size.y + 40.0 or p.x > view_size.x + 60.0:
			p = _spawn(params, false)
		arr[i] = p


func _process(delta: float) -> void:
	_advance(_far, FAR, delta)
	_advance(_near, NEAR, delta)
	for i in _lens.size():
		var l: Vector4 = _lens[i]
		l.y += l.w * delta
		l.x += sin(l.y * 0.05) * 6.0 * delta
		if l.y > view_size.y + 20.0:
			l = Vector4(randf_range(40.0, view_size.x - 40.0), -20.0, randf_range(2.0, 4.0), randf_range(18.0, 40.0))
		_lens[i] = l
	queue_redraw()


func _draw() -> void:
	var dir := wind.normalized()
	for p in _far:
		draw_line(Vector2(p.x, p.y), Vector2(p.x, p.y) - dir * p.w, FAR_COLOR, 1.0)
	for p in _near:
		draw_line(Vector2(p.x, p.y), Vector2(p.x, p.y) - dir * p.w, NEAR_COLOR, 1.0)
	for l in _lens:
		var c := Vector2(l.x, l.y)
		draw_circle(c, l.z, Color(0.6, 0.8, 1.0, 0.10))
		draw_arc(c, l.z, 0.3, 2.7, 10, Color(0.85, 0.93, 1.0, 0.35), 1.0)
