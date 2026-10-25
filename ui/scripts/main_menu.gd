extends Control
## Updated pixel-art menu with animated logo, 5-button navigation, modal options/credits, and cinematic fades.

signal play_pressed
signal continue_pressed
signal settings_pressed
signal credits_pressed
signal quit_pressed

const DESIGN_SIZE := Vector2(384.0, 216.0)
const SETTINGS_PATH := "user://shadowman_ui_settings.cfg"
const PROGRESS_PATH := "user://settings.cfg"
const PROGRESS_SECTION := "progress"
const CUTSCENE_SEEN_KEY := "cutscene_seen"
const VERSION_TEXT := "ALPHA 0.2.0"
const ART_ROOT := "res://ui/textures/menu/"

@onready var background: ParallaxBackground = $Background
@onready var animation_player: AnimationPlayer = $AnimationPlayer

var _canvas: Control
var _logo: TextureRect
var _logo_glow: TextureRect
var _buttons_box: VBoxContainer
var _buttons: Array[BaseButton] = []
var _button_tweens: Dictionary = {}
var _fade: ColorRect
var _modal_root: Control
var _dimmer: ColorRect
var _options_panel: PanelContainer
var _credits_panel: PanelContainer
var _active_panel: PanelContainer
var _options_back: Button
var _credits_back: Button
var _notice: Label
var _settings := ConfigFile.new()
var _busy := true
var _modal_open := false
var _settings_opened := false
var _elapsed := 0.0
var _pixel_font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ensure_audio_buses()
	_settings.load(SETTINGS_PATH)
	if ResourceLoader.exists("res://ui/fonts/pixel_font.fnt"):
		_pixel_font = load("res://ui/fonts/pixel_font.fnt") as Font
	_build_design_canvas()
	_build_logo_and_divider()
	_build_buttons()
	_build_ambient_particles()
	_build_modals()
	_build_version_label()
	_build_fade_overlay()
	_fit_layout()
	get_viewport().size_changed.connect(_fit_layout)
	_configure_intro_animation()
	_play_intro()


func _ensure_audio_buses() -> void:
	for bus_name in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) < 0:
			AudioServer.add_bus()
			var bus_index := AudioServer.bus_count - 1
			AudioServer.set_bus_name(bus_index, bus_name)
			AudioServer.set_bus_send(bus_index, "Master")


func _build_design_canvas() -> void:
	_canvas = Control.new()
	_canvas.name = "DesignCanvas"
	_canvas.position = Vector2.ZERO
	_canvas.size = DESIGN_SIZE
	_canvas.pivot_offset = DESIGN_SIZE * 0.5
	_canvas.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_canvas)


func _build_logo_and_divider() -> void:
	var logo_texture := load(ART_ROOT + "logo_shadowman.png") as Texture2D
	_logo_glow = TextureRect.new()
	_logo_glow.name = "LogoCyanGlow"
	_logo_glow.texture = logo_texture
	_logo_glow.position = Vector2(73.0, 3.0)
	_logo_glow.size = Vector2(238.0, 66.0)
	_logo_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo_glow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo_glow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_logo_glow.modulate = Color(0.20, 0.82, 1.0, 0.16)
	_logo_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(_logo_glow)

	_logo = TextureRect.new()
	_logo.name = "Logo"
	_logo.texture = logo_texture
	_logo.position = Vector2(76.0, 2.0)
	_logo.size = Vector2(232.0, 64.0)
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_logo.pivot_offset = _logo.size * 0.5
	_canvas.add_child(_logo)

	var tagline := _make_label("TWO FORMS. ONE WAY OUT.", 7, Color("#88bdcf"), true)
	tagline.position = Vector2(63.0, 65.0)
	tagline.size = Vector2(258.0, 10.0)
	_canvas.add_child(tagline)

	var divider := TextureRect.new()
	divider.name = "Divider"
	divider.texture = load(ART_ROOT + "divider.png") as Texture2D
	divider.position = Vector2(130.0, 76.0)
	divider.size = Vector2(124.0, 9.0)
	divider.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	divider.stretch_mode = TextureRect.STRETCH_SCALE
	divider.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(divider)


func _build_buttons() -> void:
	_buttons_box = VBoxContainer.new()
	_buttons_box.name = "Buttons"
	_buttons_box.position = Vector2(137.0, 86.0)
	_buttons_box.size = Vector2(110.0, 114.0)
	_buttons_box.add_theme_constant_override("separation", 1)
	_canvas.add_child(_buttons_box)

	var play_button := _make_texture_button("Play", "play")
	play_button.tooltip_text = "Start a new game"
	play_button.pressed.connect(func() -> void: play_pressed.emit())
	_buttons_box.add_child(play_button)

	var continue_button := _make_text_button("CONTINUE")
	continue_button.name = "Continue"
	continue_button.pressed.connect(_on_continue_pressed)
	_buttons_box.add_child(continue_button)

	var settings_button := _make_texture_button("Options", "settings")
	settings_button.tooltip_text = "Audio and display options"
	settings_button.pressed.connect(_on_settings_pressed)
	_buttons_box.add_child(settings_button)

	var credits_button := _make_text_button("CREDITS")
	credits_button.name = "Credits"
	credits_button.pressed.connect(_on_credits_pressed)
	_buttons_box.add_child(credits_button)

	var quit_button := _make_texture_button("Quit", "quit")
	quit_button.tooltip_text = "Quit the game"
	quit_button.pressed.connect(_on_quit_pressed)
	_buttons_box.add_child(quit_button)

	for child in _buttons_box.get_children():
		var button := child as BaseButton
		if button == null:
			continue
		button.custom_minimum_size = Vector2(110.0, 22.0)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.focus_mode = Control.FOCUS_ALL
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.modulate.a = 0.0
		button.scale = Vector2(0.94, 0.94)
		button.pivot_offset = Vector2(55.0, 11.0)
		button.mouse_entered.connect(_on_button_hover.bind(button, true))
		button.focus_entered.connect(_on_button_hover.bind(button, true))
		button.focus_exited.connect(_on_button_hover.bind(button, false))
		button.button_down.connect(_on_button_press.bind(button, true))
		button.button_up.connect(_on_button_press.bind(button, false))
		button.disabled = true
		_buttons.append(button)

	for index in _buttons.size():
		if index > 0:
			_buttons[index].focus_neighbor_top = _buttons[index].get_path_to(_buttons[index - 1])
		if index + 1 < _buttons.size():
			_buttons[index].focus_neighbor_bottom = _buttons[index].get_path_to(_buttons[index + 1])


func _make_texture_button(node_name: String, texture_name: String) -> TextureButton:
	var button := TextureButton.new()
	button.name = node_name
	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_SCALE
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	button.texture_normal = load(ART_ROOT + "btn_" + texture_name + "_normal.png") as Texture2D
	button.texture_hover = load(ART_ROOT + "btn_" + texture_name + "_hover.png") as Texture2D
	button.texture_pressed = load(ART_ROOT + "btn_" + texture_name + "_pressed.png") as Texture2D
	button.texture_focused = button.texture_hover
	return button


func _make_text_button(title: String) -> Button:
	var button := Button.new()
	button.text = title
	button.add_theme_font_size_override("font_size", 7)
	if _pixel_font != null:
		button.add_theme_font_override("font", _pixel_font)
	button.add_theme_color_override("font_color", Color("#accbd9"))
	button.add_theme_color_override("font_hover_color", Color("#f0fcff"))
	button.add_theme_color_override("font_pressed_color", Color("#8beaff"))
	button.add_theme_color_override("font_focus_color", Color("#f0fcff"))
	button.add_theme_stylebox_override("normal", _button_style(Color(0.012, 0.03, 0.065, 0.92), Color(0.12, 0.38, 0.65, 0.9), 1))
	button.add_theme_stylebox_override("hover", _button_style(Color(0.02, 0.11, 0.19, 0.98), Color(0.28, 0.83, 1.0, 1.0), 1))
	button.add_theme_stylebox_override("focus", _button_style(Color(0.02, 0.11, 0.19, 0.98), Color(0.28, 0.83, 1.0, 1.0), 1))
	button.add_theme_stylebox_override("pressed", _button_style(Color(0.03, 0.17, 0.25, 1.0), Color(0.53, 0.94, 1.0, 1.0), 2))
	button.add_theme_stylebox_override("hover_pressed", _button_style(Color(0.03, 0.17, 0.25, 1.0), Color(0.53, 0.94, 1.0, 1.0), 2))
	return button


func _button_style(fill: Color, border: Color, thickness: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(thickness)
	style.corner_radius_top_left = 3
	style.corner_radius_top_right = 0
	style.corner_radius_bottom_right = 3
	style.corner_radius_bottom_left = 0
	style.content_margin_left = 5.0
	style.content_margin_right = 5.0
	style.content_margin_top = 1.0
	style.content_margin_bottom = 1.0
	style.shadow_color = Color(0.0, 0.52, 0.95, 0.28)
	style.shadow_size = 4 if thickness == 1 else 7
	return style


func _on_button_hover(button: BaseButton, active: bool) -> void:
	if not is_instance_valid(button):
		return
	if active and not button.disabled and not button.has_focus():
		button.grab_focus()
	var key := button.get_instance_id()
	if _button_tweens.has(key):
		var previous: Tween = _button_tweens[key]
		if is_instance_valid(previous):
			previous.kill()
	var tween := create_tween()
	_button_tweens[key] = tween
	tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(button, "scale", Vector2(1.045, 1.045) if active else Vector2.ONE, 0.15)


func _on_button_press(button: BaseButton, down: bool) -> void:
	var tween := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if down:
		tween.tween_property(button, "scale", Vector2(0.965, 0.94), 0.06)
	else:
		tween.tween_property(button, "scale", Vector2(1.045, 1.045) if button.has_focus() else Vector2.ONE, 0.14)


func _build_ambient_particles() -> void:
	var dust := GPUParticles2D.new()
	dust.name = "CyanDust"
	dust.position = DESIGN_SIZE * 0.5
	dust.amount = 42
	dust.lifetime = 8.0
	dust.preprocess = 4.0
	dust.emitting = true
	dust.local_coords = true
	dust.visibility_rect = Rect2(-240.0, -130.0, 480.0, 260.0)
	var image := Image.create(5, 5, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.0, 0.0, 0.0, 0.0))
	for y in range(1, 4):
		for x in range(1, 4):
			image.set_pixel(x, y, Color(0.35, 0.86, 1.0, 0.9 if x == 2 and y == 2 else 0.38))
	dust.texture = ImageTexture.create_from_image(image)
	var particle_material := ParticleProcessMaterial.new()
	particle_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	particle_material.emission_box_extents = Vector3(190.0, 106.0, 0.0)
	particle_material.direction = Vector3(-0.12, -0.25, 0.0)
	particle_material.spread = 35.0
	particle_material.initial_velocity_min = 1.0
	particle_material.initial_velocity_max = 5.5
	particle_material.gravity = Vector3.ZERO
	particle_material.scale_min = 0.45
	particle_material.scale_max = 1.2
	particle_material.color = Color(0.36, 0.83, 1.0, 0.58)
	dust.process_material = particle_material
	dust.z_index = 0
	_canvas.add_child(dust)
	_canvas.move_child(dust, 0)


func _build_modals() -> void:
	_modal_root = Control.new()
	_modal_root.name = "ModalRoot"
	_modal_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal_root.z_index = 30
	_modal_root.visible = false
	_canvas.add_child(_modal_root)

	_dimmer = ColorRect.new()
	_dimmer.name = "Dimmer"
	_dimmer.color = Color(0.002, 0.008, 0.025, 0.90)
	_dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	_dimmer.modulate.a = 0.0
	_modal_root.add_child(_dimmer)

	_options_panel = _make_panel("OptionsPanel", Vector2(42.0, 23.0), Vector2(300.0, 170.0))
	_modal_root.add_child(_options_panel)
	_build_options(_options_panel)

	_credits_panel = _make_panel("CreditsPanel", Vector2(48.0, 39.0), Vector2(288.0, 138.0))
	_modal_root.add_child(_credits_panel)
	_build_credits(_credits_panel)


func _make_panel(node_name: String, at: Vector2, panel_size: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = node_name
	panel.position = at
	panel.size = panel_size
	panel.custom_minimum_size = panel_size
	panel.pivot_offset = panel_size * 0.5
	panel.add_theme_stylebox_override("panel", _panel_style())
	panel.visible = false
	panel.modulate.a = 0.0
	return panel


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.006, 0.021, 0.045, 0.98)
	style.border_color = Color(0.18, 0.68, 0.92, 0.96)
	style.set_border_width_all(1)
	style.corner_radius_top_left = 5
	style.corner_radius_top_right = 1
	style.corner_radius_bottom_right = 5
	style.corner_radius_bottom_left = 1
	style.shadow_color = Color(0.0, 0.36, 0.8, 0.28)
	style.shadow_size = 8
	style.content_margin_left = 8.0
	style.content_margin_top = 8.0
	style.content_margin_right = 8.0
	style.content_margin_bottom = 8.0
	return style


func _make_label(text_value: String, font_size: int, tint: Color, centered := false) -> Label:
	var result := Label.new()
	result.text = text_value
	result.add_theme_font_size_override("font_size", font_size)
	if _pixel_font != null:
		result.add_theme_font_override("font", _pixel_font)
	result.add_theme_color_override("font_color", tint)
	if centered:
		result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		result.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return result


func _build_options(panel: PanelContainer) -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	panel.add_child(column)
	column.add_child(_make_label("OPTIONS", 11, Color("#8eeaff"), true))
	_add_volume_row(column, "MASTER", "Master", "master", 1.0)
	_add_volume_row(column, "MUSIC", "Music", "music", 0.75)
	_add_volume_row(column, "EFFECTS", "SFX", "effects", 0.85)

	var fullscreen := CheckButton.new()
	fullscreen.name = "FullscreenToggle"
	fullscreen.text = "FULLSCREEN"
	fullscreen.add_theme_font_size_override("font_size", 8)
	if _pixel_font != null:
		fullscreen.add_theme_font_override("font", _pixel_font)
	fullscreen.custom_minimum_size = Vector2(0.0, 15.0)
	fullscreen.add_theme_color_override("font_color", Color("#bfefff"))
	fullscreen.add_theme_color_override("font_hover_color", Color.WHITE)
	var saved_fullscreen := bool(_settings.get_value("video", "fullscreen", false))
	fullscreen.button_pressed = saved_fullscreen
	if saved_fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	fullscreen.toggled.connect(_on_fullscreen_toggled)
	column.add_child(fullscreen)

	_options_back = _make_dialog_button("BACK")
	_options_back.name = "OptionsBack"
	_options_back.pressed.connect(_close_modal)
	column.add_child(_options_back)


func _add_volume_row(parent: VBoxContainer, caption: String, bus_name: String, key: String, default_value: float) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	row.custom_minimum_size = Vector2(0.0, 18.0)
	parent.add_child(row)

	var name_label := _make_label(caption, 7, Color("#a8c8d8"))
	name_label.custom_minimum_size = Vector2(54.0, 0.0)
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(name_label)

	var slider := HSlider.new()
	slider.name = bus_name + "Slider"
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.01
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size = Vector2(82.0, 14.0)
	slider.value = float(_settings.get_value("audio", key, default_value))
	var track := StyleBoxFlat.new()
	track.bg_color = Color("#142b42")
	track.border_color = Color("#285571")
	track.set_border_width_all(1)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#4bd3ef")
	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill)
	row.add_child(slider)

	var value_label := _make_label("", 7, Color("#73e2f6"))
	value_label.custom_minimum_size = Vector2(26.0, 0.0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(value_label)

	var apply_value := func(value: float) -> void:
		_apply_volume(bus_name, value)
		value_label.text = "%d%%" % roundi(value * 100.0)
	_apply_volume(bus_name, slider.value)
	value_label.text = "%d%%" % roundi(slider.value * 100.0)
	slider.value_changed.connect(func(value: float) -> void:
		apply_value.call(value)
		_settings.set_value("audio", key, value)
		_settings.save(SETTINGS_PATH)
	)


func _apply_volume(bus_name: String, value: float) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index < 0:
		return
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(value, 0.0001)))
	AudioServer.set_bus_mute(index, value <= 0.001)


func _on_fullscreen_toggled(enabled: bool) -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if enabled else DisplayServer.WINDOW_MODE_WINDOWED)
	_settings.set_value("video", "fullscreen", enabled)
	_settings.save(SETTINGS_PATH)


func _build_credits(panel: PanelContainer) -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 7)
	panel.add_child(column)
	column.add_child(_make_label("CREDITS", 11, Color("#8eeaff"), true))
	column.add_child(_make_label("SHADOWBOUND / GAME UI", 7, Color("#7196ac"), true))
	column.add_child(_make_label("James G. Magtira", 9, Color("#e1f6ff"), true))
	column.add_child(_make_label("Micael Nicholaide Tirol", 9, Color("#e1f6ff"), true))
	_credits_back = _make_dialog_button("BACK")
	_credits_back.name = "CreditsBack"
	_credits_back.pressed.connect(_close_modal)
	column.add_child(_credits_back)


func _make_dialog_button(title: String) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size = Vector2(110.0, 22.0)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.focus_mode = Control.FOCUS_ALL
	button.add_theme_font_size_override("font_size", 7)
	if _pixel_font != null:
		button.add_theme_font_override("font", _pixel_font)
	button.add_theme_color_override("font_color", Color("#bfefff"))
	button.add_theme_stylebox_override("normal", _button_style(Color(0.012, 0.03, 0.065, 0.92), Color(0.12, 0.38, 0.65, 0.9), 1))
	button.add_theme_stylebox_override("hover", _button_style(Color(0.02, 0.11, 0.19, 0.98), Color(0.28, 0.83, 1.0, 1.0), 1))
	button.add_theme_stylebox_override("focus", _button_style(Color(0.02, 0.11, 0.19, 0.98), Color(0.28, 0.83, 1.0, 1.0), 1))
	return button


func _build_version_label() -> void:
	var version := _make_label("ALPHA 0.2.0", 5, Color(0.52, 0.72, 0.83, 0.8))
	version.position = Vector2(5.0, 205.0)
	version.size = Vector2(100.0, 8.0)
	_canvas.add_child(version)


func _build_fade_overlay() -> void:
	_fade = ColorRect.new()
	_fade.name = "FadeOverlay"
	_fade.color = Color(0.003, 0.008, 0.022, 1.0)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	_fade.z_index = 100
	add_child(_fade)


func _configure_intro_animation() -> void:
	var intro := Animation.new()
	intro.resource_name = "intro"
	intro.length = 0.95
	var track := intro.add_track(Animation.TYPE_VALUE)
	intro.track_set_path(track, NodePath("FadeOverlay:color"))
	intro.track_insert_key(track, 0.0, Color(0.003, 0.008, 0.022, 1.0))
	intro.track_insert_key(track, 0.95, Color(0.003, 0.008, 0.022, 0.0))
	var library := AnimationLibrary.new()
	library.add_animation("intro", intro)
	animation_player.add_animation_library("", library)
	animation_player.animation_finished.connect(_on_animation_finished)


func _play_intro() -> void:
	_logo.modulate.a = 0.0
	_logo.scale = Vector2(0.94, 0.94)
	_logo_glow.modulate.a = 0.0
	var logo_tween := create_tween().set_parallel(true)
	logo_tween.tween_property(_logo, "modulate:a", 1.0, 0.72).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	logo_tween.tween_property(_logo, "scale", Vector2.ONE, 0.78).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var glow_tween := create_tween()
	glow_tween.tween_property(_logo_glow, "modulate:a", 0.32, 0.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	glow_tween.tween_callback(_start_logo_idle)

	for index in _buttons.size():
		var button := _buttons[index]
		var entrance := create_tween()
		entrance.tween_interval(0.20 + float(index) * 0.115)
		entrance.tween_property(button, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		entrance.parallel().tween_property(button, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	animation_player.play("intro")


func _on_animation_finished(animation_name: StringName) -> void:
	if animation_name != "intro":
		return
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy = false
	for button in _buttons:
		button.disabled = false
	if not _buttons.is_empty():
		_buttons[0].grab_focus()


func _start_logo_idle() -> void:
	var pulse := create_tween().set_loops()
	pulse.tween_property(_logo_glow, "modulate:a", 0.42, 1.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	pulse.tween_property(_logo_glow, "modulate:a", 0.16, 1.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var float_tween := create_tween().set_loops()
	float_tween.tween_property(_logo, "position:y", 0.0, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	float_tween.tween_property(_logo, "position:y", 2.0, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _fit_layout() -> void:
	if not is_instance_valid(_canvas):
		return
	# Scale the complete 384x216 menu as one unit. Using the smaller axis ratio
	# preserves the design aspect ratio and guarantees every control stays inside
	# the viewport; any extra area becomes intentional letterboxing, never clipping.
	var visible_rect := get_viewport().get_visible_rect()
	var viewport_size := visible_rect.size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	var factor := minf(viewport_size.x / DESIGN_SIZE.x, viewport_size.y / DESIGN_SIZE.y)
	factor = maxf(factor, 0.01)
	var scaled_size := DESIGN_SIZE * factor
	_canvas.position = visible_rect.position + (viewport_size - scaled_size) * 0.5
	_canvas.size = DESIGN_SIZE
	_canvas.pivot_offset = Vector2.ZERO
	_canvas.scale = Vector2.ONE * factor


func _unhandled_input(event: InputEvent) -> void:
	if _modal_open and event.is_action_pressed("ui_cancel"):
		_close_modal()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_elapsed += delta
	if is_instance_valid(_logo_glow):
		_logo_glow.position.x = 73.0 + sin(_elapsed * 0.35) * 1.0


func _on_continue_pressed() -> void:
	if _busy or _modal_open:
		return
	var progress := ConfigFile.new()
	if progress.load(PROGRESS_PATH) == OK and bool(progress.get_value(PROGRESS_SECTION, CUTSCENE_SEEN_KEY, false)):
		continue_pressed.emit()
	else:
		_show_notice("NO SAVE DATA FOUND")


func _on_settings_pressed() -> void:
	settings_pressed.emit()
	_settings_opened = true
	_open_modal(_options_panel)
	var slider := _options_panel.find_child("MasterSlider", true, false) as HSlider
	if slider:
		slider.grab_focus()


func _on_credits_pressed() -> void:
	credits_pressed.emit()
	_open_modal(_credits_panel)
	if _credits_back:
		_credits_back.grab_focus()


func _open_modal(panel: PanelContainer) -> void:
	if _busy or _modal_open:
		return
	_modal_open = true
	_active_panel = panel
	_modal_root.visible = true
	panel.visible = true
	panel.modulate.a = 0.0
	panel.scale = Vector2(0.94, 0.94)
	_dimmer.modulate.a = 0.0
	for button in _buttons:
		button.disabled = true
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_dimmer, "modulate:a", 1.0, 0.20).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(panel, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(panel, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _close_modal() -> void:
	if not _modal_open or not is_instance_valid(_active_panel):
		return
	var closing := _active_panel
	var return_focus: BaseButton = _buttons[2] if closing == _options_panel else _buttons[0]
	_modal_open = false
	var tween := create_tween().set_parallel(true)
	tween.tween_property(closing, "modulate:a", 0.0, 0.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_property(closing, "scale", Vector2(0.96, 0.96), 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(_dimmer, "modulate:a", 0.0, 0.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(func() -> void:
		closing.visible = false
		_modal_root.visible = false
		_active_panel = null
		for button in _buttons:
			button.disabled = false
		return_focus.grab_focus()
	)


func _show_notice(message: String) -> void:
	if is_instance_valid(_notice):
		_notice.queue_free()
	var notice := _make_label(message, 6, Color("#8eeaff"), true)
	notice.name = "Notice"
	notice.position = Vector2(110.0, 199.0)
	notice.size = Vector2(164.0, 10.0)
	notice.modulate.a = 0.0
	notice.z_index = 15
	_canvas.add_child(notice)
	_notice = notice
	var tween := create_tween()
	tween.tween_property(notice, "modulate:a", 1.0, 0.15)
	tween.tween_interval(1.6)
	tween.tween_property(notice, "modulate:a", 0.0, 0.3)
	tween.tween_callback(notice.queue_free)


func _on_quit_pressed() -> void:
	if _busy or _modal_open:
		return
	quit_pressed.emit()
	_busy = true
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", 1.0, 0.38).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_callback(get_tree().quit)
