extends ColorRect
## Rare, brief additive flash. Emits `strike(delay)` so the menu can play thunder.

signal strike(delay: float)

@export var min_interval := 16.0
@export var max_interval := 38.0
@export var first_strike := 7.0

var _timer := 0.0


func _ready() -> void:
	color = Color(0.45, 0.58, 0.9, 0.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat
	_timer = first_strike


func _process(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_timer = randf_range(min_interval, max_interval)
		_flash()


func _flash() -> void:
	var tw := create_tween()
	tw.tween_property(self, "color:a", 0.34, 0.04)
	tw.tween_property(self, "color:a", 0.06, 0.08)
	tw.tween_property(self, "color:a", 0.26, 0.05)
	tw.tween_property(self, "color:a", 0.0, 0.55).set_trans(Tween.TRANS_QUAD)
	strike.emit(randf_range(0.8, 2.2))
