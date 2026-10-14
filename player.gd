extends CharacterBody2D

# How fast the player moves, in pixels per second.
@export var speed: float = 200.0

# True when the player is the one we are controlling right now.
var is_active: bool = true

@onready var sprite: CanvasItem = $Sprite2D
@onready var glow: CanvasItem = $Glow

func _physics_process(_delta: float) -> void:
	# If we are not controlling the player, stand still.
	if not is_active:
		velocity = Vector2.ZERO
		return

	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = direction * speed
	move_and_slide()


# The level calls this to turn control on or off.
func set_active(value: bool) -> void:
	is_active = value

	var tween := create_tween()
	tween.set_parallel(true)  # run both changes at the same time

	if is_active:
		tween.tween_property(glow, "modulate:a", 0.25, 0.2)  # glow fades in
		tween.tween_property(sprite, "modulate", Color("#d9dce6"), 0.2)  # bright
	else:
		tween.tween_property(glow, "modulate:a", 0.0, 0.2)  # glow fades out
		tween.tween_property(sprite, "modulate", Color("#6b6e7a"), 0.2)  # dimmer
