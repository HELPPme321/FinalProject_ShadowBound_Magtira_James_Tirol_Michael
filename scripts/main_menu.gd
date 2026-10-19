extends Control
## SHADOW DELIVERY premium menu. Existing settings, sound hooks and transitions are retained.

@export var background_art: Texture2D
@export_file("*.tscn") var game_scene_path: String = "res://level_1.tscn"
@export var menu_music: AudioStream
@export var hover_sound: AudioStream
@export var click_sound: AudioStream

const SETTINGS_PATH := "user://shadowman_settings.cfg"
const DEFAULT_BACKGROUND_PATH := "res://assets/menu/shadowman_menu_bg.png"
const CUTSCENE_SCENE_PATH := "res://cutscene/cutscene.tscn"
const CUTSCENE_PROGRESS_PATH := "user://settings.cfg"
const CUTSCENE_PROGRESS_SECTION := "progress"
const CUTSCENE_SEEN_KEY := "cutscene_seen"

@onready var background: TextureRect = $Background
@onready var background_fx: Control = $BackgroundEffects
@onready var title_glow: Label = $MainUI/TitleGlow
@onready var title_label: Label = $MainUI/TitleLabel
@onready var tagline: Label = $MainUI/Tagline
@onready var menu_buttons: VBoxContainer = $MainUI/MenuButtons
@onready var play_button: Button = $MainUI/MenuButtons/PlayButton
@onready var how_to_button: Button = $MainUI/MenuButtons/HowToButton
@onready var settings_button: Button = $MainUI/MenuButtons/SettingsButton
@onready var quit_button: Button = $MainUI/MenuButtons/QuitButton
@onready var how_to_panel: PanelContainer = $Panels/HowToPanel
@onready var settings_panel: PanelContainer = $Panels/SettingsPanel
@onready var how_to_body: RichTextLabel = $Panels/HowToPanel/HowToMargin/HowToContent/HowToBody
@onready var close_how_to_button: Button = $Panels/HowToPanel/HowToMargin/HowToContent/CloseButton
@onready var master_slider: HSlider = $Panels/SettingsPanel/SettingsMargin/SettingsContent/MasterRow/MasterSlider
@onready var music_slider: HSlider = $Panels/SettingsPanel/SettingsMargin/SettingsContent/MusicRow/MusicSlider
@onready var sfx_slider: HSlider = $Panels/SettingsPanel/SettingsMargin/SettingsContent/SFXRow/SFXSlider
@onready var fullscreen_toggle: CheckButton = $Panels/SettingsPanel/SettingsMargin/SettingsContent/FullscreenToggle
@onready var back_button: Button = $Panels/SettingsPanel/SettingsMargin/SettingsContent/BackButton
@onready var music_player: AudioStreamPlayer = $MusicPlayer
@onready var sfx_player: AudioStreamPlayer = $SFXPlayer
@onready var fade_overlay: ColorRect = $FadeOverlay

var _elapsed := 0.0
var _parallax := Vector2.ZERO
var _background_base_position := Vector2.ZERO
var _transitioning := false
var _cutscene_seen := false
var _skip_cutscene_toggle: CheckButton
var _replay_cutscene_button: Button
var _button_tweens: Dictionary = {}
var _button_arrows: Dictionary = {}
var _settings := {
	"master": 1.0,
	"music": 0.75,
	"sfx": 0.85,
	"fullscreen": false
}


func _ready() -> void:
	_ensure_audio_bus("Music")
	_ensure_audio_bus("SFX")
	music_player.bus = "Music"
	sfx_player.bus = "SFX"

	if background_art == null and ResourceLoader.exists(DEFAULT_BACKGROUND_PATH):
		background_art = load(DEFAULT_BACKGROUND_PATH) as Texture2D
	background.texture = background_art
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background_fx.set("has_background_art", background_art != null)
	_background_base_position = background.position

	title_label.text = "SHADOW DELIVERY"
	title_glow.text = "SHADOW DELIVERY"
	tagline.text = "DELIVER THROUGH THE DARK"
	$MainUI/VersionLabel.text = "CHAPTER 01  /  AFTER DARK"
	_build_premium_overlay()
	_load_cutscene_progress()
	_create_cutscene_controls()
	_setup_visual_style()
	_setup_how_to_text()
	_load_settings()
	_apply_settings()
	_connect_controls()
	play_button.grab_focus()

	if menu_music != null:
		music_player.stream = menu_music
		music_player.play()

	fade_overlay.color = Color(0.015, 0.02, 0.06, 1.0)
	fade_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var fade := create_tween()
	fade.tween_property(fade_overlay, "color:a", 0.0, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	fade.finished.connect(func() -> void:
		fade_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	)


func _process(delta: float) -> void:
	_elapsed += delta
	var mouse_target := (get_local_mouse_position() - size * 0.5) * 0.004
	_parallax = _parallax.lerp(mouse_target, minf(delta * 1.2, 1.0))
	background.position = _background_base_position + _parallax

	# Very slight title breathing; avoid a pulsing/neon-sign effect.
	title_glow.modulate.a = 0.055 + (sin(_elapsed * 0.55) + 1.0) * 0.012
	title_label.modulate.a = 0.985 + sin(_elapsed * 0.7) * 0.01


func _build_premium_overlay() -> void:
	if get_node_or_null("PremiumOverlay") != null:
		return
	var overlay := Control.new()
	overlay.name = "PremiumOverlay"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.set_script(load("res://scripts/premium_overlay.gd"))
	overlay.set("mode", "menu")
	overlay.set("accent_color", Color("#87aeb8"))
	add_child(overlay)
	# Keep decorative lines behind the title, buttons and panels.
	move_child(overlay, $MainUI.get_index())


func _setup_visual_style() -> void:
	title_label.add_theme_font_size_override("font_size", 43)
	title_label.add_theme_color_override("font_color", Color("#e2e9ec"))
	title_label.add_theme_color_override("font_outline_color", Color(0.11, 0.17, 0.22, 0.90))
	title_label.add_theme_constant_override("outline_size", 1)

	title_glow.add_theme_font_size_override("font_size", 45)
	title_glow.add_theme_color_override("font_color", Color(0.45, 0.67, 0.73, 0.075))
	title_glow.add_theme_color_override("font_outline_color", Color(0.19, 0.32, 0.38, 0.04))
	title_glow.add_theme_constant_override("outline_size", 4)

	tagline.add_theme_font_size_override("font_size", 13)
	tagline.add_theme_color_override("font_color", Color("#a6b4bc"))
	$MainUI/VersionLabel.add_theme_font_size_override("font_size", 10)
	$MainUI/VersionLabel.add_theme_color_override("font_color", Color(0.65, 0.75, 0.88, 0.65))
	menu_buttons.add_theme_constant_override("separation", 10)

	for button in [play_button, how_to_button, settings_button, quit_button, _replay_cutscene_button, close_how_to_button, back_button]:
		_style_button(button)

	_style_panel(how_to_panel)
	_style_panel(settings_panel)
	_style_slider(master_slider)
	_style_slider(music_slider)
	_style_slider(sfx_slider)

	for label in [
		$Panels/HowToPanel/HowToMargin/HowToContent/PanelTitle,
		$Panels/SettingsPanel/SettingsMargin/SettingsContent/PanelTitle
	]:
		label.add_theme_font_size_override("font_size", 27)
		label.add_theme_color_override("font_color", Color("#edf5ff"))

	for label in [
		$Panels/SettingsPanel/SettingsMargin/SettingsContent/MasterRow/MasterLabel,
		$Panels/SettingsPanel/SettingsMargin/SettingsContent/MusicRow/MusicLabel,
		$Panels/SettingsPanel/SettingsMargin/SettingsContent/SFXRow/SFXLabel
	]:
		label.add_theme_font_size_override("font_size", 14)
		label.add_theme_color_override("font_color", Color("#c2cee2"))

	$Panels/HowToPanel/HowToMargin/HowToContent/PanelSubtitle.add_theme_color_override("font_color", Color("#8fb6d4"))
	$Panels/HowToPanel/HowToMargin/HowToContent/PanelSubtitle.add_theme_font_size_override("font_size", 12)
	$Panels/SettingsPanel/SettingsMargin/SettingsContent/SettingsSubtitle.add_theme_color_override("font_color", Color("#8fb6d4"))
	$Panels/SettingsPanel/SettingsMargin/SettingsContent/SettingsSubtitle.add_theme_font_size_override("font_size", 12)


func _style_button(button: Button) -> void:
	button.custom_minimum_size = Vector2(0.0, 52.0 if button == play_button else 44.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.focus_mode = Control.FOCUS_ALL
	button.add_theme_font_size_override("font_size", 16 if button == play_button else 14)
	button.add_theme_color_override("font_color", Color("#d7e0e5"))
	button.add_theme_color_override("font_hover_color", Color("#f0f4f5"))
	button.add_theme_color_override("font_pressed_color", Color("#ffffff"))
	button.add_theme_color_override("font_focus_color", Color("#eef4f5"))

	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.025, 0.039, 0.060, 0.88)
	normal.border_color = Color(0.26, 0.34, 0.40, 0.68)
	normal.set_border_width_all(1)
	normal.border_width_left = 2
	normal.set_corner_radius_all(3)
	normal.content_margin_left = 26.0
	normal.content_margin_right = 18.0
	normal.content_margin_top = 10.0
	normal.content_margin_bottom = 10.0

	if button == play_button:
		normal.bg_color = Color(0.045, 0.077, 0.091, 0.95)
		normal.border_color = Color("#6f929d")
		normal.border_width_left = 3

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.055, 0.083, 0.103, 0.97)
	hover.border_color = Color("#88aab3")
	hover.set_border_width_all(1)
	hover.border_width_left = 3

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.075, 0.11, 0.13, 1.0)
	pressed.border_color = Color("#b0c6cc")
	pressed.set_border_width_all(1)
	pressed.border_width_left = 3

	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", hover)
	button.pivot_offset = button.size * 0.5
	button.resized.connect(func() -> void: button.pivot_offset = button.size * 0.5)

	# One calm accent rail anchors each button. Only the arrow animates on focus.
	var arrow := Label.new()
	arrow.name = "HoverArrow"
	arrow.text = "›"
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow.anchor_left = 0.0
	arrow.anchor_right = 0.0
	arrow.anchor_top = 0.5
	arrow.anchor_bottom = 0.5
	arrow.offset_left = 7.0
	arrow.offset_right = 29.0
	arrow.offset_top = -12.0
	arrow.offset_bottom = 12.0
	arrow.add_theme_font_size_override("font_size", 20)
	arrow.add_theme_color_override("font_color", Color("#a0bbc2"))
	arrow.modulate.a = 0.0
	button.add_child(arrow)
	_button_arrows[button] = arrow

	var rail := ColorRect.new()
	rail.name = "AccentRail"
	rail.anchor_left = 0.0
	rail.anchor_right = 0.0
	rail.anchor_top = 0.24
	rail.anchor_bottom = 0.76
	rail.offset_left = 7.0
	rail.offset_right = 9.0
	rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rail.color = Color("#668c96") if button == play_button else Color(0.40, 0.55, 0.60, 0.55)
	button.add_child(rail)

	button.mouse_entered.connect(_on_button_hover.bind(button))
	button.focus_entered.connect(_on_button_hover.bind(button))
	button.mouse_exited.connect(_on_button_exit.bind(button))
	button.focus_exited.connect(_on_button_exit.bind(button))
	button.pressed.connect(_on_any_button_pressed.bind(button))


func _style_panel(panel: PanelContainer) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.014, 0.022, 0.035, 0.985)
	style.border_color = Color(0.22, 0.30, 0.36, 0.82)
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.32)
	style.shadow_size = 10
	style.shadow_offset = Vector2(0.0, 4.0)
	panel.add_theme_stylebox_override("panel", style)


func _style_slider(slider: HSlider) -> void:
	slider.custom_minimum_size = Vector2(250.0, 28.0)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.modulate = Color("#9bb5bd")


func _setup_how_to_text() -> void:
	how_to_body.bbcode_enabled = true
	how_to_body.scroll_active = false
	how_to_body.text = "[color=#8bb5bf][b]MOVE[/b][/color]\nUse [b]W A S D[/b] or the [b]ARROW KEYS[/b] to move.\n\n[color=#8bb5bf][b]SHADOW FORM  /  TAB[/b][/color]\nSeparate into shadow form for a limited time. Control the shadow freely; control returns automatically when the link expires. The link then needs time to recharge.\n\n[color=#8bb5bf][b]SHADOW ATTACK  /  SPACE[/b][/color]\nAttack while in shadow form. Future enemy scenes can join the [b]enemy[/b] group and implement [b]take_damage(amount)[/b].\n\n[color=#8bb5bf][b]HEAL  /  H[/b][/color]\nRestore integrity when it is below maximum. Healing has a cooldown.\n\n[color=#8bb5bf][b]PUZZLES[/b][/color]\nUse doors, switches and the environment to find your route through the city."


func _connect_controls() -> void:
	play_button.pressed.connect(_on_play_pressed)
	how_to_button.pressed.connect(_on_how_to_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	_replay_cutscene_button.pressed.connect(_on_replay_cutscene_pressed)
	close_how_to_button.pressed.connect(_on_close_how_to_pressed)
	back_button.pressed.connect(_on_back_pressed)
	master_slider.value_changed.connect(_on_volume_changed)
	music_slider.value_changed.connect(_on_volume_changed)
	sfx_slider.value_changed.connect(_on_volume_changed)
	fullscreen_toggle.toggled.connect(_on_fullscreen_toggled)


func _on_play_pressed() -> void:
	if _transitioning or SceneTransition.is_transitioning:
		return

	var target_scene := CUTSCENE_SCENE_PATH
	if _cutscene_seen and _skip_cutscene_toggle.button_pressed:
		target_scene = game_scene_path

	await _transition_from_menu(target_scene)


func _on_replay_cutscene_pressed() -> void:
	if _transitioning or SceneTransition.is_transitioning:
		return
	# Replay always launches the intro, even if Skip cutscene is checked.
	await _transition_from_menu(CUTSCENE_SCENE_PATH)


func _transition_from_menu(scene_path: String) -> void:
	if _transitioning or SceneTransition.is_transitioning:
		return

	_transitioning = true
	for child in menu_buttons.get_children():
		if child is BaseButton:
			child.disabled = true

	await SceneTransition.transition_to_scene(
		scene_path,
		background,
		$MainUI,
		Vector2(0.24, 0.66),
		1.24
	)


func _load_cutscene_progress() -> void:
	var config := ConfigFile.new()
	var error: Error = config.load(CUTSCENE_PROGRESS_PATH)
	if error == OK:
		_cutscene_seen = bool(config.get_value(
			CUTSCENE_PROGRESS_SECTION,
			CUTSCENE_SEEN_KEY,
			false
		))
	elif error != ERR_FILE_NOT_FOUND:
		push_warning("Could not read cutscene progress; the intro will play by default.")


func _create_cutscene_controls() -> void:
	_replay_cutscene_button = Button.new()
	_replay_cutscene_button.name = "ReplayCutsceneButton"
	_replay_cutscene_button.text = "REPLAY INTRO"
	_replay_cutscene_button.tooltip_text = "Replay the opening cutscene"
	menu_buttons.add_child(_replay_cutscene_button)

	_skip_cutscene_toggle = CheckButton.new()
	_skip_cutscene_toggle.name = "SkipCutsceneToggle"
	_skip_cutscene_toggle.text = "Skip cutscene"
	_skip_cutscene_toggle.tooltip_text = "Available after you have viewed or skipped the intro once."
	_skip_cutscene_toggle.custom_minimum_size = Vector2(0.0, 28.0)
	_skip_cutscene_toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_skip_cutscene_toggle.add_theme_font_size_override("font_size", 12)
	_skip_cutscene_toggle.disabled = not _cutscene_seen
	_skip_cutscene_toggle.button_pressed = false
	menu_buttons.add_child(_skip_cutscene_toggle)

func _on_how_to_pressed() -> void:
	_play_sfx(click_sound)
	_animate_click(how_to_button)
	_show_panel(how_to_panel)
	close_how_to_button.grab_focus()


func _on_settings_pressed() -> void:
	_play_sfx(click_sound)
	_animate_click(settings_button)
	_show_panel(settings_panel)
	master_slider.focus_mode = Control.FOCUS_ALL
	master_slider.grab_focus()


func _on_quit_pressed() -> void:
	if _transitioning:
		return
	_play_sfx(click_sound)
	_transitioning = true
	fade_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var tween := create_tween()
	tween.tween_property(fade_overlay, "color:a", 1.0, 0.32)
	await tween.finished
	get_tree().quit()


func _on_close_how_to_pressed() -> void:
	_play_sfx(click_sound)
	_hide_panel(how_to_panel)
	how_to_button.grab_focus()


func _on_back_pressed() -> void:
	_play_sfx(click_sound)
	_save_settings()
	_hide_panel(settings_panel)
	settings_button.grab_focus()


func _show_panel(panel: Control) -> void:
	if panel.visible:
		return
	panel.visible = true
	panel.modulate.a = 0.0
	panel.scale = Vector2(0.97, 0.97)
	panel.pivot_offset = panel.size * 0.5
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(panel, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(panel, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _hide_panel(panel: Control) -> void:
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(panel, "modulate:a", 0.0, 0.16)
	tween.tween_property(panel, "scale", Vector2(0.97, 0.97), 0.16)
	tween.set_parallel(false)
	tween.tween_callback(func() -> void:
		panel.visible = false
		panel.scale = Vector2.ONE
	)


func _on_button_hover(button: Button) -> void:
	_tween_button(button, Vector2(1.012, 1.012), 0.12)
	_animate_arrow(button, true)
	_play_sfx(hover_sound)


func _on_button_exit(button: Button) -> void:
	_tween_button(button, Vector2.ONE, 0.14)
	_animate_arrow(button, false)


func _animate_arrow(button: Button, show_arrow: bool) -> void:
	if not _button_arrows.has(button):
		return
	var arrow: Label = _button_arrows[button]
	var tween := create_tween().set_parallel(true)
	tween.tween_property(arrow, "modulate:a", 0.8 if show_arrow else 0.0, 0.12)
	tween.tween_property(arrow, "offset_left", 15.0 if show_arrow else 8.0, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _animate_click(button: Button) -> void:
	_tween_button(button, Vector2(0.97, 0.97), 0.07)
	await get_tree().create_timer(0.07).timeout
	if is_instance_valid(button):
		_tween_button(button, Vector2.ONE, 0.12)


func _tween_button(button: Control, target_scale: Vector2, duration: float) -> void:
	if _button_tweens.has(button):
		var previous: Tween = _button_tweens[button]
		if is_instance_valid(previous) and previous.is_running():
			previous.kill()
	var tween := create_tween()
	_button_tweens[button] = tween
	tween.tween_property(button, "scale", target_scale, duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_any_button_pressed(button: Button) -> void:
	_tween_button(button, Vector2(0.96, 0.96), 0.06)
	await get_tree().create_timer(0.06).timeout
	if is_instance_valid(button):
		_tween_button(button, Vector2.ONE, 0.12)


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
	var bus_index := AudioServer.get_bus_index(bus_name)
	if bus_index < 0:
		return
	var decibels := -80.0 if linear_volume <= 0.001 else linear_to_db(linear_volume)
	AudioServer.set_bus_volume_db(bus_index, decibels)


func _ensure_audio_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) >= 0:
		return
	AudioServer.add_bus(AudioServer.bus_count)
	var new_index := AudioServer.bus_count - 1
	AudioServer.set_bus_name(new_index, bus_name)
	AudioServer.set_bus_send(new_index, "Master")


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if how_to_panel.visible:
		_hide_panel(how_to_panel)
	elif settings_panel.visible:
		_save_settings()
		_hide_panel(settings_panel)
	elif not _transitioning:
		return
	get_viewport().set_input_as_handled()
