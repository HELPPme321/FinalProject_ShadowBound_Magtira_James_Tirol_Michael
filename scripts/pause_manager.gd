extends Node
## Listens for ui_pause even while the game tree is paused.

const PAUSE_ACTION := "ui_pause"
const PAUSE_SCENE_PATH := "res://pause_menu.tscn"

var _pause_menu: Node


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_pause_action()
	SceneTransition.transition_started.connect(_on_transition_started)


func _input(event: InputEvent) -> void:
	if not InputMap.has_action(PAUSE_ACTION):
		return
	if not event.is_action_pressed(PAUSE_ACTION):
		return
	if event is InputEventKey and (event as InputEventKey).echo:
		return
	if SceneTransition.is_transitioning or not _is_gameplay_scene():
		return

	get_viewport().set_input_as_handled()
	if is_instance_valid(_pause_menu):
		_pause_menu.call("handle_escape")
	else:
		_open_pause_menu()


func _is_gameplay_scene() -> bool:
	var current := get_tree().current_scene
	if current == null:
		return false
	return current.scene_file_path != "res://main_menu.tscn"


func _open_pause_menu() -> void:
	if SceneTransition.is_transitioning or is_instance_valid(_pause_menu):
		return
	var packed := load(PAUSE_SCENE_PATH) as PackedScene
	if packed == null:
		push_error("PauseManager could not load " + PAUSE_SCENE_PATH)
		return
	_pause_menu = packed.instantiate()
	get_tree().root.add_child(_pause_menu)
	get_tree().paused = true
	_pause_menu.call("open_menu")


func close_pause_menu() -> void:
	if is_instance_valid(_pause_menu):
		_pause_menu.queue_free()
	_pause_menu = null


func _on_transition_started() -> void:
	get_tree().paused = false
	close_pause_menu()


func _ensure_pause_action() -> void:
	if InputMap.has_action(PAUSE_ACTION):
		return
	InputMap.add_action(PAUSE_ACTION)
	var escape_key := InputEventKey.new()
	escape_key.physical_keycode = KEY_ESCAPE
	InputMap.action_add_event(PAUSE_ACTION, escape_key)
	push_warning("Input action 'ui_pause' was missing; ESC was added for this session.")
