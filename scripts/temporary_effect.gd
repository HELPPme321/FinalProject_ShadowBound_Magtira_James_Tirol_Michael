extends Node2D
## Deliberately small fallback effects. Replace this visual layer with custom
## animations later; the health/transformation/attack code does not depend on it.

@export_enum("attack", "heal", "shadow_enter", "shadow_return", "damage") var effect_type: String = "attack"
@export_range(0.15, 1.0, 0.05) var lifetime: float = 0.38

var _elapsed: float = 0.0


func _ready() -> void:
	z_index = 30
	set_process(true)


func _process(delta: float) -> void:
	_elapsed += delta
	var ratio := clampf(_elapsed / maxf(lifetime, 0.01), 0.0, 1.0)
	scale = Vector2.ONE * lerpf(0.88, 1.12, ratio)
	modulate.a = 1.0 - ratio
	queue_redraw()
	if ratio >= 1.0:
		queue_free()


func _draw() -> void:
	var pale_cyan := Color("#91b7c2")
	var pale_violet := Color("#9c8caf")

	match effect_type:
		"attack":
			# One lean slash and a partial arc; it reads quickly and then clears.
			draw_arc(Vector2.ZERO, 21.0, -0.84, 0.82, 18, pale_cyan, 2.0, true)
			draw_line(Vector2(4.0, -21.0), Vector2(33.0, 5.0), Color("#c8d8dc"), 2.0, true)
		"heal":
			draw_arc(Vector2.ZERO, 21.0, 0.0, TAU, 28, Color("#80c4b2"), 1.5, true)
			draw_line(Vector2(-5.0, 0.0), Vector2(5.0, 0.0), Color("#c1ded4"), 2.0, true)
			draw_line(Vector2(0.0, -5.0), Vector2(0.0, 5.0), Color("#c1ded4"), 2.0, true)
		"shadow_enter":
			draw_arc(Vector2.ZERO, 27.0, -1.9, 1.5, 24, pale_violet, 2.0, true)
			draw_arc(Vector2.ZERO, 17.0, 1.1, 3.7, 20, Color(0.45, 0.62, 0.74, 0.45), 1.0, true)
		"shadow_return":
			draw_arc(Vector2.ZERO, 23.0, -1.4, 1.4, 24, pale_cyan, 2.0, true)
			draw_line(Vector2(-4.0, 0.0), Vector2(4.0, 0.0), Color("#d2e2e6"), 1.5, true)
		"damage":
			draw_arc(Vector2.ZERO, 23.0, -0.9, 0.9, 18, Color("#bc7880"), 2.0, true)
			draw_line(Vector2(-5.0, -5.0), Vector2(5.0, 5.0), Color("#d3a0a5"), 1.5, true)
