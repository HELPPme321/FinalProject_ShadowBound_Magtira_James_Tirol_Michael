extends CanvasLayer
## Pause UI. The root is set to PROCESS_MODE_WHEN_PAUSED in pause_menu.tscn.

const SETTINGS_PATH := "user://shadowman_settings.cfg"

@export var hover_sound: AudioStream
@export var click_sound: AudioStream

@onready var blur_background: ColorRect = $BlurBackground
@onready var dimmer: ColorRect = $Dimmer
@onready var pause_panel: PanelContainer = $CenterRoot/PausePanel
@onready var settings_panel: PanelContainer = $CenterRoot/SettingsPanel
@onready var confirm_panel: PanelContainer = $CenterRoot/ConfirmPanel
@onready var continue_button: Button = $CenterRoot/PausePanel/PauseMargin/PauseContent/MainButtons/ContinueButton
@onready var settings_button: Button = $CenterRoot/PausePanel/PauseMargin/PauseContent/MainButtons/SettingsButton
@onready var main_menu_button: Button = $CenterRoot/PausePanel/PauseMargin/PauseContent/MainButtons/MainMenuButton
@onready var quit_game_button: Button = $CenterRoot/PausePanel/PauseMargin/PauseContent/MainButtons/QuitGameButton
@onready var master_slider: HSlider = $CenterRoot/SettingsPanel/SettingsMargin/SettingsContent/MasterRow/MasterSlider
@onready var music_slider: HSlider = $CenterRoot/SettingsPanel/SettingsMargin/SettingsContent/MusicRow/MusicSlider
@onready var sfx_slider: HSlider = $CenterRoot/SettingsPanel/SettingsMargin/SettingsContent/SFXRow/SFXSlider
@onready var fullscreen_toggle: CheckButton = $CenterRoot/SettingsPanel/SettingsMargin/SettingsContent/FullscreenToggle
@onready var back_button: Button = $CenterRoot/SettingsPanel/SettingsMargin/SettingsContent/BackButton
@onready var confirm_title: Label = $CenterRoot/ConfirmPanel/ConfirmMargin/ConfirmContent/ConfirmTitle
@onready var confirm_message: Label = $CenterRoot/ConfirmPanel/ConfirmMargin/ConfirmContent/ConfirmMessage
@onready var confirm_yes_button: Button = $CenterRoot/ConfirmPanel/ConfirmMargin/ConfirmContent/ConfirmButtons/ConfirmYesButton
@onready var confirm_cancel_button: Button = $CenterRoot/ConfirmPanel/ConfirmMargin/ConfirmContent/ConfirmButtons/ConfirmCancelButton
@onready var music_player: AudioStreamPlayer = $MusicPlayer
@onready var sfx_player: AudioStreamPlayer = $SFXPlayer

var _settings := {
	"master": 1.0,
	"music": 0.75,
	"sfx": 0.85,
	"fullscreen": false
}
var _confirm_action := ""
var _button_tweens: Dictionary = {}
var _button_arrows: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	_ensure_audio_bus("Music")
	_ensure_audio_bus("SFX")
	music_player.bus = "Music"
	sfx_player.bus = "SFX"
	_load_settings()
	_apply_settings()
	master_slider.focus_mode = Control.FOCUS_ALL
	music_slider.focus_mode = Control.FOCUS_ALL
	sfx_slider.focus_mode = Control.FOCUS_ALL
	fullscreen_toggle.focus_mode = Control.FOCUS_ALL
	_connect_controls()
	_prepare_buttons()
	_apply_panel_style(pause_panel)
	_apply_panel_style(settings_panel)
	_apply_panel_style(confirm_panel)


func open_menu() -> void:
	dimmer.color.a = 0.0
	pause_panel.visible = true
	pause_panel.modulate.a = 0.0
	pause_panel.scale = Vector2(0.96, 0.96)
	settings_panel.visible = false
	confirm_panel.visible = false

	var tween := create_tween().set_parallel(true)
	tween.tween_property(dimmer, "color:a", 0.62, 0.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(pause_panel, "modulate:a", 1.0, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(pause_panel, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tween.finished
	continue_button.grab_focus()


func handle_escape() -> void:
	if confirm_panel.visible:
		_hide_panel(confirm_panel)
	elif settings_panel.visible:
		_back_from_settings()
	else:
		_on_continue_pressed()


func _connect_controls() -> void:
	continue_button.pressed.connect(_on_continue_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	main_menu_button.pressed.connect(_on_main_menu_pressed)
	quit_game_button.pressed.connect(_on_quit_game_pressed)
	back_button.pressed.connect(_back_from_settings)
	confirm_yes_button.pressed.connect(_on_confirm_yes_pressed)
	confirm_cancel_button.pressed.connect(_on_confirm_cancel_pressed)

	master_slider.value_changed.connect(_on_volume_changed)
	music_slider.value_changed.connect(_on_volume_changed)
	sfx_slider.value_changed.connect(_on_volume_changed)
	fullscreen_toggle.toggled.connect(_on_fullscreen_toggled)


func _prepare_buttons() -> void:
	for button in [
		continue_button, settings_button, main_menu_button, quit_game_button,
		back_button, confirm_yes_button, confirm_cancel_button
	]:
		button.focus_mode = Control.FOCUS_ALL
		button.add_theme_font_size_override("font_size", 16)
		button.pivot_offset = button.size * 0.5
		button.resized.connect(func() -> void: button.pivot_offset = button.size * 0.5)

		var arrow := Label.new()
		arrow.name = "HoverArrow"
		arrow.text = "›"
		arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		arrow.anchor_left = 0.0
		arrow.anchor_right = 0.0
		arrow.anchor_top = 0.5
		arrow.anchor_bottom = 0.5
		arrow.offset_left = 8.0
		arrow.offset_right = 34.0
		arrow.offset_top = -13.0
		arrow.offset_bottom = 13.0
		arrow.add_theme_font_size_override("font_size", 24)
		arrow.add_theme_color_override("font_color", Color("#8be9ff"))
		arrow.modulate.a = 0.0
		button.add_child(arrow)
		_button_arrows[button] = arrow

		button.mouse_entered.connect(_on_button_hover.bind(button))
		button.focus_entered.connect(_on_button_hover.bind(button))
		button.mouse_exited.connect(_on_button_exit.bind(button))
		button.focus_exited.connect(_on_button_exit.bind(button))
		button.pressed.connect(_on_any_button_pressed.bind(button))


func _apply_panel_style(panel: PanelContainer) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.015, 0.022, 0.055, 0.96)
	style.border_color = Color("#4c94b8")
	style.set_border_width_all(1)
	style.set_corner_radius_all(7)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.65)
	style.shadow_size = 22
	style.shadow_offset = Vector2(0, 7)
	panel.add_theme_stylebox_override("panel", style)


func _on_continue_pressed() -> void:
	_play_sfx(click_sound)
	_disable_all_buttons()
	var tween := create_tween().set_parallel(true)
	tween.tween_property(dimmer, "color:a", 0.0, 0.18)
	tween.tween_property(pause_panel, "modulate:a", 0.0, 0.18)
	tween.tween_property(pause_panel, "scale", Vector2(0.97, 0.97), 0.18)
	await tween.finished
	get_tree().paused = false
	PauseManager.close_pause_menu()


func _on_settings_pressed() -> void:
	_play_sfx(click_sound)
	pause_panel.visible = false
	_show_panel(settings_panel)
	master_slider.grab_focus()


func _back_from_settings() -> void:
	if not settings_panel.visible:
		return
	_play_sfx(click_sound)
	_save_settings()
	await _hide_panel(settings_panel)
	pause_panel.visible = true
	pause_panel.modulate.a = 0.0
	pause_panel.scale = Vector2(0.97, 0.97)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(pause_panel, "modulate:a", 1.0, 0.18)
	tween.tween_property(pause_panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tween.finished
	continue_button.grab_focus()


func _on_main_menu_pressed() -> void:
	_play_sfx(click_sound)
	confirm_title.text = "RETURN TO MAIN MENU?"
	confirm_message.text = "Your current progress may be lost."
	_confirm_action = "main_menu"
	_show_panel(confirm_panel)
	confirm_cancel_button.grab_focus()


func _on_quit_game_pressed() -> void:
	_play_sfx(click_sound)
	confirm_title.text = "QUIT GAME?"
	confirm_message.text = "Are you sure you want to exit Shadow Delivery?"
	_confirm_action = "quit"
	_show_panel(confirm_panel)
	confirm_cancel_button.grab_focus()


func _on_confirm_yes_pressed() -> void:
	_play_sfx(click_sound)
	_disable_all_buttons()
	if _confirm_action == "main_menu":
		SceneTransition.transition_to_scene("res://main_menu.tscn")
	elif _confirm_action == "quit":
		var tween := create_tween().set_parallel(true)
		tween.tween_property(dimmer, "color:a", 0.0, 0.24)
		tween.tween_property(confirm_panel, "modulate:a", 0.0, 0.24)
		await tween.finished
		get_tree().quit()


func _on_confirm_cancel_pressed() -> void:
	_play_sfx(click_sound)
	_confirm_action = ""
	await _hide_panel(confirm_panel)
	main_menu_button.grab_focus()


func _show_panel(panel: Control) -> void:
	panel.visible = true
	panel.modulate.a = 0.0
	panel.scale = Vector2(0.97, 0.97)
	panel.pivot_offset = panel.size * 0.5
	var tween := create_tween().set_parallel(true)
	tween.tween_property(panel, "modulate:a", 1.0, 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(panel, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _hide_panel(panel: Control) -> void:
	var tween := create_tween().set_parallel(true)
	tween.tween_property(panel, "modulate:a", 0.0, 0.15)
	tween.tween_property(panel, "scale", Vector2(0.97, 0.97), 0.15)
	await tween.finished
	panel.visible = false
	panel.scale = Vector2.ONE


func _on_button_hover(button: Button) -> void:
	_tween_button(button, Vector2(1.025, 1.025), 0.13)
	_animate_arrow(button, true)
	_play_sfx(hover_sound)


func _on_button_exit(button: Button) -> void:
	_tween_button(button, Vector2.ONE, 0.13)
	_animate_arrow(button, false)


func _animate_arrow(button: Button, visible_arrow: bool) -> void:
	if not _button_arrows.has(button):
		return
	var arrow: Label = _button_arrows[button]
	var tween := create_tween().set_parallel(true)
	tween.tween_property(arrow, "modulate:a", 1.0 if visible_arrow else 0.0, 0.12)
	tween.tween_property(arrow, "offset_left", 15.0 if visible_arrow else 8.0, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _tween_button(button: Control, target_scale: Vector2, duration: float) -> void:
	if _button_tweens.has(button):
		var previous: Tween = _button_tweens[button]
		if is_instance_valid(previous) and previous.is_running():
			previous.kill()
	var tween := create_tween()
	_button_tweens[button] = tween
	tween.tween_property(button, "scale", target_scale, duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_any_button_pressed(button: Button) -> void:
	# Individual button handlers play the click sound; this handler only animates.
	_tween_button(button, Vector2(0.97, 0.97), 0.06)
	await get_tree().create_timer(0.06, true).timeout
	if is_instance_valid(button):
		_tween_button(button, Vector2.ONE, 0.12)


func _disable_all_buttons() -> void:
	for item in _button_arrows.keys():
		if is_instance_valid(item) and item is Button:
			(item as Button).disabled = true


func _play_sfx(stream: AudioStream) -> void:
	if stream == null:
		return
	sfx_player.stream = stream
	sfx_player.play()


func _on_volume_changed(_value: float) -> void:
	_settings["master"] = master_slider.value
	_settings["music"] = music_slider.value
	_settings["sfx"] = sfx_slider.value
	_apply_settings()
	_save_settings()


func _on_fullscreen_toggled(value: bool) -> void:
	_settings["fullscreen"] = value
	_apply_settings()
	_save_settings()


func _load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) == OK:
		_settings["master"] = float(config.get_value("audio", "master", 1.0))
		_settings["music"] = float(config.get_value("audio", "music", 0.75))
		_settings["sfx"] = float(config.get_value("audio", "sfx", 0.85))
		_settings["fullscreen"] = bool(config.get_value("display", "fullscreen", false))

	master_slider.value = float(_settings["master"])
	music_slider.value = float(_settings["music"])
	sfx_slider.value = float(_settings["sfx"])
	fullscreen_toggle.button_pressed = bool(_settings["fullscreen"])


func _save_settings() -> void:
	_settings["master"] = master_slider.value
	_settings["music"] = music_slider.value
	_settings["sfx"] = sfx_slider.value
	_settings["fullscreen"] = fullscreen_toggle.button_pressed

	var config := ConfigFile.new()
	config.set_value("audio", "master", _settings["master"])
	config.set_value("audio", "music", _settings["music"])
	config.set_value("audio", "sfx", _settings["sfx"])
	config.set_value("display", "fullscreen", _settings["fullscreen"])
	var error := config.save(SETTINGS_PATH)
	if error != OK:
		push_warning("Could not save Shadowman settings. Error code: %s" % error)


func _apply_settings() -> void:
	_set_bus_volume("Master", float(_settings["master"]))
	_set_bus_volume("Music", float(_settings["music"]))
	_set_bus_volume("SFX", float(_settings["sfx"]))
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_FULLSCREEN if bool(_settings["fullscreen"])
		else DisplayServer.WINDOW_MODE_WINDOWED
	)


func _set_bus_volume(bus_name: String, linear_volume: float) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index < 0:
		return
	AudioServer.set_bus_volume_db(index, -80.0 if linear_volume <= 0.001 else linear_to_db(linear_volume))


func _ensure_audio_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) >= 0:
		return
	AudioServer.add_bus(AudioServer.bus_count)
	var index := AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, bus_name)
	AudioServer.set_bus_send(index, "Master")
