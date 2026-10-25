extends CharacterBody2D

# Walk: 12 frames at 12 FPS, ~4.4 px foot travel per frame -> ~52 px/s, no foot slide.
const SPEED := 52.0
const JUMP_VELOCITY := -260.0
const GRAVITY := 900.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y += GRAVITY * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = JUMP_VELOCITY

	var dir := Input.get_axis("move_left", "move_right")
	velocity.x = dir * SPEED
	if dir != 0.0:
		sprite.flip_h = dir > 0.0
	move_and_slide()

	if dir != 0.0 and is_on_floor():
		sprite.play("walk")
	else:
		sprite.play("idle")
