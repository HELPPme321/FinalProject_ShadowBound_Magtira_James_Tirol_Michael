extends Node2D
## Gentle alpha pulse (moon light).

@export var base_alpha := 0.6
@export var amplitude := 0.2
@export var speed := 1.1

var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	modulate.a = base_alpha + amplitude * sin(_t * speed)
