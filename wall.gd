@tool
extends StaticBody2D

# Change this in the Inspector to make a wall any size.
@export var size: Vector2 = Vector2(64, 64):
	set(value):
		size = value
		_refresh()

@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var visual: ColorRect = $ColorRect


func _ready() -> void:
	_refresh()


# Makes the collision box and the gray rectangle match "size".
func _refresh() -> void:
	if not is_node_ready():
		return
	var rect := RectangleShape2D.new()
	rect.size = size
	collision_shape.shape = rect
	visual.size = size
	visual.position = -size / 2.0
