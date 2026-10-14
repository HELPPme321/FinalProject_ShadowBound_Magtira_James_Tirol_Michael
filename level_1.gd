extends Node2D

# How quickly the camera glides to the active character.
@export var camera_speed: float = 5.0

# true = we control the player, false = we control the shadow.
var controlling_player: bool = true

# These find the child nodes by name. The names must match exactly.
@onready var player = $Player
@onready var shadow = $shadow
@onready var camera = $Camera2D


func _ready() -> void:
	camera.global_position = player.global_position
	_update_control()


# _unhandled_input runs whenever a key is pressed.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("switch_control"):
		controlling_player = not controlling_player  # flip true <-> false
		_update_control()


# Tells each character whether it is the active one.
func _update_control() -> void:
	player.set_active(controlling_player)
	shadow.set_active(not controlling_player)


# Every frame, slide the camera toward whoever is active.
func _process(delta: float) -> void:
	var target = player if controlling_player else shadow
	camera.global_position = camera.global_position.lerp(target.global_position, camera_speed * delta)
