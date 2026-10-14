extends Control
## Main menu for Shadowman. All visual effects work without external art/audio.
## Assign transparent player/shadow images and audio streams in the Inspector when ready.

@export_file("*.tscn") var game_scene_path: String = "res://level_1.tscn"
@export var player_sprite_texture: Texture2D
@export var shadow_sprite_texture: Texture2D
@export var menu_music: AudioStream
@export var hover_sound: AudioStream
@export var click_sound: AudioStream

const SETTINGS_PATH := "user://shadowman_settings.cfg"

@onready var title_glow: Label = $MainUI/TitleGlow
@onready var title_label: Label = $MainUI/TitleLabel
@onready var tagline: Label = $MainUI/Tagline
@onready var menu_buttons: VBoxContainer = $MainUI/MenuButtons
@onready var play_button: Button = $MainUI/MenuButtons/PlayButton
@onready var how_to_button: Button = $MainUI/MenuButtons/HowToButton
@onready var settings_button: Button = $MainUI/MenuButtons/SettingsButton
@onready var quit_button: Button = $MainUI/MenuButtons/QuitButton
@onready var player_sprite: TextureRect = $MainUI/PlayerSprite
@onready var shadow_sprite: TextureRect = $MainUI/ShadowSprite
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
var _transitioning := false
var _button_tweens: Dictionary = {}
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

	player_sprite.texture = player_sprite_texture
	player_sprite.visible = player_sprite_texture != null
	shadow_sprite.texture = shadow_sprite_texture
	shadow_sprite.visible = shadow_sprite_texture != null
	player_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	shadow_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED

	_setup_visual_style()
	_connect_controls()
	_setup_how_to_text()
	_load_settings()
	_apply_settings()

	if menu_music != null:
		music_player.stream = menu_music
		music_player.play()

	resized.connect(_layout_art)
	_layout_art()

	fade_overlay.color = Color(0.015, 0.02, 0.06, 1.0)
	fade_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var fade := create_tween()
	fade.tween_property(fade_overlay, "color:a", 0.0, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	fade.finished.connect(func() -> void: fade_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE)


func _process(delta: float) -> void:
	_elapsed += delta
	var mouse_target := (get_local_mouse_position() - size * 0.5) * 0.012
	_parallax = _parallax.lerp(mouse_target, min(delta * 1.8, 1.0))

	if shadow_sprite.visible:
		var base_position := Vector2(size.x * 0.16, size.y * 0.73)
		shadow_sprite.position = base_position + Vector2(sin(_elapsed * 0.75) * 8.0, sin(_elapsed * 0.55) * 3.0)

	title_glow.modulate.a = 0.16 + (sin(_elapsed * 1.65) + 1.0) * 0.035
	title_label.modulate.a = 0.94 + sin(_elapsed * 1.7) * 0.035
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 0.0 or h <= 0.0:
		return

	# Deep blue night sky.
	var sky_top := Color("#050713")
	var sky_bottom := Color("#151b37")
	for strip in range(16):
		var t := float(strip) / 15.0
		draw_rect(Rect2(0.0, float(strip) * h / 16.0, w, h / 16.0 + 1.0), sky_top.lerp(sky_bottom, t))

	# Small, fixed stars; the parallax shift is subtle to keep the scene calm.
	for i in range(95):
		var star_x := fposmod(float(i * 97 + 29) * 0.754877666, 1.0) * w + _parallax.x * 0.18
		var star_y := fposmod(float(i * 31 + 17) * 0.618033989, 1.0) * h * 0.61
		var alpha := 0.18 + fposmod(float(i * 13), 7.0) * 0.045
		draw_circle(Vector2(star_x, star_y), 0.7 + fposmod(float(i), 3.0) * 0.35, Color(0.70, 0.84, 1.0, alpha))

	# Moon and layered glow.
	var moon := Vector2(w * 0.21 + _parallax.x * 0.25, h * 0.235 + _parallax.y * 0.2)
	draw_circle(moon, 82.0, Color(0.27, 0.57, 0.88, 0.035))
	draw_circle(moon, 62.0, Color(0.33, 0.64, 0.93, 0.06))
	draw_circle(moon, 44.0, Color(0.55, 0.77, 0.96, 0.12))
	draw_circle(moon, 30.0, Color("#c5e4f6"))
	draw_circle(moon + Vector2(-7.0, -5.0), 25.0, Color("#e3f1fa"))

	# Two skyline layers give a depth/parallax effect without image assets.
	_draw_city(h * 0.79, 22, Color("#10172b"), _parallax.x * 0.38, 0.20)
	_draw_city(h * 0.91, 17, Color("#080d1c"), _parallax.x * 0.72, 0.12)

	# Slow fog drifting in front of the skyline.
	for band in range(4):
		var fog_y := h * (0.76 + float(band) * 0.055) + sin(_elapsed * 0.28 + float(band)) * 8.0
		var drift := fposmod(_elapsed * (9.0 + float(band) * 3.0), w + 440.0)
		for segment in range(-1, int(w / 290.0) + 3):
			var x := float(segment) * 290.0 - drift
			var strength := 0.018 + float(band) * 0.004
			draw_line(Vector2(x, fog_y), Vector2(x + 330.0, fog_y + sin(float(segment) + _elapsed * 0.18) * 11.0),
				Color(0.52, 0.70, 0.92, strength), 37.0, true)

	# Ground and the temporary silhouettes remain until real menu sprites are assigned.
	draw_rect(Rect2(0.0, h * 0.91, w, h * 0.09), Color("#060914"))
	draw_line(Vector2(0.0, h * 0.91), Vector2(w * 0.52, h * 0.91), Color(0.28, 0.53, 0.72, 0.24), 1.0, true)
	_draw_character_placeholders(w, h)


func _draw_city(base_y: float, building_count: int, building_color: Color, drift: float, window_alpha: float) -> void:
	var step := size.x / float(building_count)
	for i in range(building_count):
		var x := float(i) * step - fposmod(drift, step)
		var building_width := step + 2.0
		var height_ratio := 0.10 + float((i * 37 + 11) % 29) / 100.0
		var building_height := size.y * height_ratio
		draw_rect(Rect2(x, base_y - building_height, building_width, building_height), building_color)

		var cols := int(building_width / 13.0)
		var rows := int(building_height / 19.0)
		for row in range(rows):
			for col in range(cols):
				if (i * 5 + row * 3 + col) % 4 == 0:
					continue
				var window_color := Color(0.29, 0.56, 0.77, window_alpha + float((i + row) % 3) * 0.025)
				draw_rect(Rect2(x + 5.0 + float(col) * 13.0, base_y - building_height + 8.0 + float(row) * 19.0, 3.0, 5.0), window_color)

		if i % 6 == 2:
			draw_line(Vector2(x + building_width * 0.5, base_y - building_height),
				Vector2(x + building_width * 0.5, base_y - building_height - size.y * 0.035),
				Color(building_color.r + 0.12, building_color.g + 0.16, building_color.b + 0.2, 0.6), 1.0, true)


func _draw_character_placeholders(w: float, h: float) -> void:
	var center_x := w * 0.19 + _parallax.x * 0.15
	var floor_y := h * 0.82
	var shadow_end := w * 0.49 + sin(_elapsed * 0.75) * 10.0

	if shadow_sprite_texture == null:
		var long_shadow := PackedVector2Array([
			Vector2(center_x + 5.0, floor_y - 3.0),
			Vector2(shadow_end, floor_y - 18.0 + sin(_elapsed * 0.75) * 3.0),
			Vector2(shadow_end + 24.0, floor_y + 4.0),
			Vector2(center_x + 15.0, floor_y + 7.0)
		])
		draw_colored_polygon(long_shadow, Color(0.12, 0.10, 0.28, 0.72))
		draw_line(Vector2(center_x + 10.0, floor_y + 2.0), Vector2(shadow_end, floor_y - 9.0), Color(0.46, 0.40, 0.94, 0.24), 2.0, true)

	if player_sprite_texture == null:
		# Minimal moon-lit figure placeholder. Replace with your transparent player sprite later.
		draw_circle(Vector2(center_x, floor_y - 124.0), 15.0, Color("#a8c2dc"))
		draw_colored_polygon(PackedVector2Array([
			Vector2(center_x - 16.0, floor_y - 104.0),
			Vector2(center_x + 16.0, floor_y - 104.0),
			Vector2(center_x + 22.0, floor_y - 50.0),
			Vector2(center_x - 20.0, floor_y - 50.0)
		]), Color("#26364e"))
		draw_line(Vector2(center_x - 12.0, floor_y - 91.0), Vector2(center_x - 28.0, floor_y - 59.0), Color("#9cb6d3"), 7.0, true)
		draw_line(Vector2(center_x + 12.0, floor_y - 91.0), Vector2(center_x + 28.0, floor_y - 65.0), Color("#9cb6d3"), 7.0, true)
		draw_line(Vector2(center_x - 9.0, floor_y - 51.0), Vector2(center_x - 13.0, floor_y - 5.0), Color("#17243a"), 10.0, true)
		draw_line(Vector2(center_x + 10.0, floor_y - 51.0), Vector2(center_x + 16.0, floor_y - 5.0), Color("#17243a"), 10.0, true)
		draw_circle(Vector2(center_x, floor_y + 1.0), 29.0, Color(0.25, 0.65, 0.91, 0.045))


func _draw_character_placeholders_unused() -> void:
	# Kept intentionally empty as an editor-friendly marker for future art hooks.
	pass


func _layout_art() -> void:
	if not is_node_ready():
		return
	var w := size.x
	var h := size.y
	player_sprite.position = Vector2(w * 0.19 - 78.0, h * 0.82 - 225.0)
	player_sprite.size = Vector2(156.0, 225.0)
	shadow_sprite.position = Vector2(w * 0.16, h * 0.73)
	shadow_sprite.size = Vector2(w * 0.32, 82.0)


func _setup_visual_style() -> void:
	title_label.add_theme_font_size_override("font_size", 64)
	title_label.add_theme_color_override("font_color", Color("#eaf5ff"))
	title_label.add_theme_color_override("font_outline_color", Color(0.28, 0.78, 1.0, 0.85))
	title_label.add_theme_constant_override("outline_size", 3)
	title_glow.add_theme_font_size_override("font_size", 68)
	title_glow.add_theme_color_override("font_color", Color(0.31, 0.79, 1.0, 0.24)
	)
	title_glow.add_theme_constant_override("outline_size", 8)
	title_glow.add_theme_color_override("font_outline_color", Color(0.20, 0.62, 1.0, 0.16))
	tagline.add_theme_font_size_override("font_size", 15)
	tagline.add_theme_color_override("font_color", Color("#9caecb"))
	tagline.text = "TWO FORMS. ONE WAY OUT."
	$MainUI/VersionLabel.add_theme_font_size_override("font_size", 11)
	$MainUI/VersionLabel.add_theme_color_override("font_color", Color(0.48, 0.57, 0.70, 0.7))
	menu_buttons.add_theme_constant_override("separation", 11)

	for button in [play_button, how_to_button, settings_button, quit_button, close_how_to_button, back_button]:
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
		label.add_theme_font_size_override("font_size", 15)
		label.add_theme_color_override("font_color", Color("#c2cee2"))

	$Panels/HowToPanel/HowToMargin/HowToContent/PanelSubtitle.add_theme_color_override("font_color", Color("#879bb9"))
	$Panels/HowToPanel/HowToMargin/HowToContent/PanelSubtitle.add_theme_font_size_override("font_size", 13)


func _style_button(button: Button) -> void:
	button.custom_minimum_size = Vector2(0.0, 48.0)
	button.add_theme_font_size_override("font_size", 17)
	button.add_theme_color_override("font_color", Color("#d7e5f5"))
	button.add_theme_color_override("font_hover_color", Color("#a9f1ff"))
	button.add_theme_color_override("font_pressed_color", Color("#ffffff"))
	button.add_theme_color_override("font_focus_color", Color("#eafaff"))

	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.025, 0.045, 0.09, 0.78)
	normal.border_color = Color(0.20, 0.31, 0.47, 0.72)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(5)
	normal.content_margin_left = 22.0
	normal.content_margin_right = 22.0
	normal.content_margin_top = 10.0
	normal.content_margin_bottom = 10.0

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.04, 0.12, 0.20, 0.95)
	hover.border_color = Color(0.32, 0.79, 0.96, 0.95)
	hover.set_border_width_all(1)

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.08, 0.18, 0.27, 1.0)
	pressed.border_color = Color("#8be9ff")

	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", hover)
	button.pivot_offset = button.size * 0.5
	button.resized.connect(func() -> void: button.pivot_offset = button.size * 0.5)
	button.mouse_entered.connect(_on_button_hover.bind(button))
	button.mouse_exited.connect(_on_button_exit.bind(button))


func _style_panel(panel: PanelContainer) -> void:
	panel.custom_minimum_size = Vector2(600.0, 420.0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.035, 0.075, 0.97)
	style.border_color = Color(0.23, 0.42, 0.62, 0.85)
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	style.shadow_size = 22
	style.shadow_offset = Vector2(0.0, 7.0)
	panel.add_theme_stylebox_override("panel", style)


func _style_slider(slider: HSlider) -> void:
	slider.custom_minimum_size = Vector2(260.0, 28.0)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.modulate = Color("#9aeaff")


func _connect_controls() -> void:
	play_button.pressed.connect(_on_play_pressed)
	how_to_button.pressed.connect(_on_how_to_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	close_how_to_button.pressed.connect(_on_close_how_to_pressed)
	back_button.pressed.connect(_on_back_pressed)
	master_slider.value_changed.connect(_on_volume_changed)
	music_slider.value_changed.connect(_on_volume_changed)
	sfx_slider.value_changed.connect(_on_volume_changed)
	fullscreen_toggle.toggled.connect(_on_fullscreen_toggled)


func _setup_how_to_text() -> void:
	how_to_body.bbcode_enabled = true
	how_to_body.scroll_active = false
	how_to_body.text = "[color=#8be9ff][b]MOVE[/b][/color]\nUse [b]W A S D[/b] or the [b]ARROW KEYS[/b] to move.\n\n[color=#8be9ff][b]SWITCH FORMS[/b][/color]\nPress [b]TAB[/b] to switch control between your body and your shadow.\n\n[color=#8be9ff][b]THE SHADOW[/b][/color]\nThe shadow can pass through certain walls and guards cannot see it.\n\n[color=#8be9ff][b]LIGHT IS DANGEROUS[/b][/color]\nLight disables the shadow. Stay out of illuminated areas when possible.\n\n[color=#8be9ff][b]SHADOW SWITCHES[/b][/color]\nSome switches can only be activated by the shadow. Switch forms to solve puzzles and open the way."


func _on_play_pressed() -> void:
	if _transitioning:
		return
	_play_sfx(click_sound)
	_animate_click(play_button)
	_transitioning = true
	fade_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var tween := create_tween()
	tween.tween_property(fade_overlay, "color:a", 1.0, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await tween.finished
	var result := get_tree().change_scene_to_file(game_scene_path)
	if result != OK:
		push_error("Shadowman menu could not open game scene: " + game_scene_path)
		_transitioning = false
		fade_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var fade_back := create_tween()
		fade_back.tween_property(fade_overlay, "color:a", 0.0, 0.35)


func _on_how_to_pressed() -> void:
	_play_sfx(click_sound)
	_animate_click(how_to_button)
	_show_panel(how_to_panel)


func _on_settings_pressed() -> void:
	_play_sfx(click_sound)
	_animate_click(settings_button)
	_show_panel(settings_panel)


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


func _on_back_pressed() -> void:
	_play_sfx(click_sound)
	_save_settings()
	_hide_panel(settings_panel)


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
	_tween_button(button, Vector2(1.025, 1.025), 0.14)
	_play_sfx(hover_sound)


func _on_button_exit(button: Button) -> void:
	_tween_button(button, Vector2.ONE, 0.14)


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
	var db := -80.0 if linear_volume <= 0.001 else linear_to_db(linear_volume)
	AudioServer.set_bus_volume_db(bus_index, db)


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
