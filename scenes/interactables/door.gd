@tool
extends StaticBody2D

# Door size. Change it in the Inspector.
@export var size: Vector2 = Vector2(64, 64):
	set(value):
		size = value
		_refresh()

# The switch that opens this door. Assign it in the Inspector.
@export var switch_node: Node2D

@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var visual: ColorRect = $ColorRect

var is_open: bool = false


func _ready() -> void:
	_refresh()

	# Don't connect anything while editing, only when the game runs.
	if Engine.is_editor_hint():
		return

	# When the switch says "activated", run our open() function.
	if switch_node:
		switch_node.activated.connect(open)


func open() -> void:
	if is_open:
		return
	is_open = true

	# Stop blocking right away.
	collision_shape.set_deferred("disabled", true)

	# Animation: the door shrinks upward over 0.5 seconds.
	var tween := create_tween()
	tween.tween_property(visual, "size:y", 0.0, 0.5)


func _refresh() -> void:
	if not is_node_ready():
		return
	var rect := RectangleShape2D.new()
	rect.size = size
	collision_shape.shape = rect
	visual.size = size
	visual.position = -size / 2.0
