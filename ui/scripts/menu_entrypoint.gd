extends Control
## Keeps the established root menu scene path while routing into the existing game flow.
const CUTSCENE_SCENE := "res://cutscene/cutscene.tscn"
const GAME_SCENE := "res://level_1.tscn"

@onready var menu: Control = $MenuUI

func _ready() -> void:
	menu.play_pressed.connect(_start_new_game)
	menu.continue_pressed.connect(_continue_game)

func _start_new_game() -> void:
	_transition_to(CUTSCENE_SCENE)

func _continue_game() -> void:
	_transition_to(GAME_SCENE)

func _transition_to(scene_path: String) -> void:
	if SceneTransition.is_transitioning:
		return
	if not ResourceLoader.exists(scene_path):
		push_error("Main menu cannot find target scene: " + scene_path)
		return
	SceneTransition.transition_to_scene(scene_path, null, menu)
