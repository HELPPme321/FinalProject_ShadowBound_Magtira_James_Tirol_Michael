extends Node2D
## Temporary procedural replacements for future custom attack/heal/transform
## animations. Swap this visual out later without changing gameplay logic.

@export_enum("attack", "heal", "shadow_enter", "shadow_return", "damage") var effect_type: String = "attack"
@export var lifetime: float = 0.62

var _elapsed: float = 0.0


func _ready() -> void:
	z_index = 30
	set_process(true)


func _process(delta: float) -> void:
	_elapsed += delta
	var ratio := clampf(_elapsed / maxf(lifetime, 0.01), 0.0, 1.0)
	scale = Vector2.ONE * lerpf(0.72, 1.42, ratio)
	modulate.a = 1.0 - ratio
	queue_redraw()
	if ratio >= 1.0:
		queue_free()


func _draw() -> void:
	match effect_type:
		"attack":
			draw_arc(Vector2.ZERO, 29.0, -1.05, 1.12, 24, Color("#75eaff"), 4.0, true)
			draw_arc(Vector2.ZERO, 38.0, -0.82, 0.82, 24, Color(0.39, 0.57, 1.0, 0.42), 2.0, true)
			draw_line(Vector2(8, -27), Vector2(48, 8), Color("#d6fbff"), 3.0, true)
			draw_line(Vector2(15, -32), Vector2(53, 3), Color(0.37, 0.75, 1.0, 0.55), 1.5, true)
		"heal":
			draw_circle(Vector2.ZERO, 28.0, Color(0.22, 0.91, 0.76, 0.08))
			draw_arc(Vector2.ZERO, 28.0, 0.0, TAU, 40, Color("#65ffd9"), 3.0, true)
			draw_line(Vector2(-12, 0), Vector2(12, 0), Color("#c3fff0"), 3.0, true)
			draw_line(Vector2(0, -12), Vector2(0, 12), Color("#c3fff0"), 3.0, true)
			for i in range(8):
				var angle := TAU * float(i) / 8.0
				var point := Vector2(cos(angle), sin(angle)) * (36.0 + sin(_elapsed * 9.0 + i) * 5.0)
				draw_circle(point, 2.0, Color(0.33, 1.0, 0.80, 0.8))
		"shadow_enter":
			draw_circle(Vector2.ZERO, 38.0, Color(0.37, 0.16, 0.86, 0.08))
			draw_arc(Vector2.ZERO, 34.0, _elapsed * 1.2, _elapsed * 1.2 + 4.5, 32, Color("#bd9cff"), 3.0, true)
			draw_arc(Vector2.ZERO, 46.0, -_elapsed * 0.8, -_elapsed * 0.8 + 3.6, 32, Color(0.29, 0.77, 1.0, 0.55), 2.0, true)
		"shadow_return":
			draw_arc(Vector2.ZERO, 39.0, _elapsed * 0.8, _elapsed * 0.8 + 4.8, 32, Color("#72eaff"), 3.0, true)
			draw_circle(Vector2.ZERO, 18.0, Color(0.32, 0.76, 1.0, 0.09))
		"damage":
			draw_arc(Vector2.ZERO, 30.0, 0.0, TAU, 32, Color("#ff637f"), 3.0, true)
			draw_line(Vector2(-10, -10), Vector2(10, 10), Color("#ff9caa"), 3.0, true)
			draw_line(Vector2(10, -10), Vector2(-10, 10), Color("#ff9caa"), 3.0, true)
