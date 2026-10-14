extends Area2D

# A signal is a message other nodes can listen for.
signal activated

# Who is allowed to press this switch? (Phase 4 uses this more.)
enum Who { SHADOW, PLAYER, ANY }
@export var who_can_activate: Who = Who.SHADOW

var is_active: bool = false

@onready var visual: ColorRect = $ColorRect


func _ready() -> void:
	# Run _on_body_entered whenever something walks into this switch.
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	print("Touched by: ", body.name, " | groups: ", body.get_groups())
	if is_active:
		return
	# ...rest stays the same

	is_active = true
	visual.color = Color("#3ddc84")  # turn green
	activated.emit()  # shout the message


# Checks the group tag of whatever touched us.
func _is_allowed(body: Node2D) -> bool:
	match who_can_activate:
		Who.SHADOW:
			return body.is_in_group("shadow")
		Who.PLAYER:
			return body.is_in_group("player")
	return true  # ANY
