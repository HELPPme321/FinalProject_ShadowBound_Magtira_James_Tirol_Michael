extends CharacterBody2D

# The shadow moves at the same speed as the player for now.
@export var speed: float = 200.0

# The shadow starts inactive. The player is controlled first.
var is_active: bool = false

@onready var sprite: CanvasItem = $Sprite2D
@onready var glow: CanvasItem = $Glow


func _physics_process(_delta: float) -> void:
	if not is_active:
		velocity = Vector2.ZERO
		return

	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = direction * speed
	move_and_slide()


func set_active(value: bool) -> void:
	is_active = value

	var tween := create_tween()
	tween.set_parallel(true)

	if is_active:
		tween.tween_property(glow, "modulate:a", 0.6, 0.2)  # strong purple glow
		tween.tween_property(sprite, "modulate", Color("#14102a"), 0.2)  # a bit lighter so you can see it
	else:
		tween.tween_property(glow, "modulate:a", 0.1, 0.2)  # faint glow
		tween.tween_property(sprite, "modulate", Color("#05040a"), 0.2)  # nearly black
