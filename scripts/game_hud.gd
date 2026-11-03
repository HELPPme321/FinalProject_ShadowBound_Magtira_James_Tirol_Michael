extends CanvasLayer
## Compact Shadowbound HUD: HP panel with transformation/heal bars directly below it.
const AbilityBar = preload("res://shadowbound_fx/scripts/ability_bar.gd")
var _root: Control
var _health_bar: ProgressBar
var _health_value: Label
var _shadow_ability_bar: Control
var _heal_ability_bar: Control
var _message_panel: PanelContainer
var _message_label: Label
var _message_serial: int = 0

func _ready() -> void:
	layer = 20
	var frame := Control.new()
	frame.name = "PremiumFrame"
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.set_script(load("res://scripts/premium_overlay.gd"))
	frame.set("mode", "hud")
	add_child(frame)
	_build_hud()

func _build_hud() -> void:
	_root = Control.new()
	_root.name = "HUDRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	var health_panel := _make_panel(Vector2(24, 22), Vector2(300, 154))
	_root.add_child(health_panel)
	var health_stack := VBoxContainer.new()
	health_stack.add_theme_constant_override("separation", 8)
	health_panel.add_child(health_stack)
	var heading := _make_label("OPERATIVE  /  FIELD STATUS", 12, Color("#91b7c2"))
	health_stack.add_child(heading)

	var health_row := HBoxContainer.new()
	health_row.add_theme_constant_override("separation", 12)
	health_stack.add_child(health_row)
	var health_title := _make_label("INTEGRITY", 14, Color("#dfe7ea"))
	health_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	health_row.add_child(health_title)
	_health_value = _make_label("100 / 100", 12, Color("#aabac2"))
	health_row.add_child(_health_value)
	_health_bar = _make_progress_bar(12, Color("#83aeb8"))
	health_stack.add_child(_health_bar)

	var ability_stack := VBoxContainer.new()
	ability_stack.name = "AbilityCooldowns"
	ability_stack.add_theme_constant_override("separation", 2)
	ability_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	health_stack.add_child(ability_stack)

	var shadow_bar: Control = AbilityBar.new()
	shadow_bar.set("title", "SHADOW")
	shadow_bar.set("key_name", "tab")
	shadow_bar.set("violet", true)
	shadow_bar.custom_minimum_size = Vector2(184, 22)
	shadow_bar.size = Vector2(184, 22)
	_shadow_ability_bar = shadow_bar
	ability_stack.add_child(shadow_bar)

	var heal_bar: Control = AbilityBar.new()
	heal_bar.set("title", "HEAL")
	heal_bar.set("key_name", "h")
	heal_bar.set("violet", false)
	heal_bar.custom_minimum_size = Vector2(184, 22)
	heal_bar.size = Vector2(184, 22)
	_heal_ability_bar = heal_bar
	ability_stack.add_child(heal_bar)

	_message_panel = _make_panel(Vector2.ZERO, Vector2(480, 56))
	_message_panel.anchor_left = 0.5
	_message_panel.anchor_right = 0.5
	_message_panel.anchor_top = 1.0
	_message_panel.anchor_bottom = 1.0
	_message_panel.offset_left = -240.0
	_message_panel.offset_right = 240.0
	_message_panel.offset_top = -94.0
	_message_panel.offset_bottom = -38.0
	_message_panel.visible = false
	_root.add_child(_message_panel)
	_message_label = _make_label("", 14, Color("#e0e8eb"))
	_message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_message_panel.add_child(_message_label)

	var legend := _make_label("WASD / ARROWS   MOVE     •     SPACE   ATTACK     •     TAB   TRANSFORM     •     H   HEAL",
		10, Color(0.55, 0.63, 0.68, 0.76))
	legend.position = Vector2(28, 0)
	legend.anchor_top = 1.0
	legend.anchor_bottom = 1.0
	legend.offset_top = -34.0
	legend.offset_bottom = -14.0
	_root.add_child(legend)

func update_state(health: float, max_health: float) -> void:
	if not is_instance_valid(_health_bar):
		return
	_health_bar.max_value = maxf(max_health, 1.0)
	_health_bar.value = clampf(health, 0.0, max_health)
	_health_value.text = "%d / %d" % [roundi(health), roundi(max_health)]

func start_shadow_active(seconds: float) -> void:
	if is_instance_valid(_shadow_ability_bar):
		_shadow_ability_bar.call("start_active", seconds)

func start_shadow_cooldown(seconds: float) -> void:
	if is_instance_valid(_shadow_ability_bar):
		_shadow_ability_bar.call("start_cooldown", seconds)

func start_heal_cooldown(seconds: float) -> void:
	if is_instance_valid(_heal_ability_bar):
		_heal_ability_bar.call("start_cooldown", seconds)

func show_message(message: String, duration: float = 1.4) -> void:
	if not is_instance_valid(_message_panel):
		return
	_message_serial += 1
	var request_id := _message_serial
	_message_label.text = message
	_message_panel.visible = true
	_message_panel.modulate.a = 0.0
	var fade := create_tween()
	fade.tween_property(_message_panel, "modulate:a", 1.0, 0.12)
	await fade.finished
	await get_tree().create_timer(duration).timeout
	if request_id == _message_serial and is_instance_valid(_message_panel):
		_message_panel.visible = false

func _make_panel(position_value: Vector2, size_value: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.position = position_value
	panel.custom_minimum_size = size_value
	panel.size = size_value
	panel.add_theme_stylebox_override("panel", _panel_style())
	return panel

func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.014, 0.022, 0.035, 0.96)
	style.border_color = Color(0.24, 0.35, 0.42, 0.72)
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.content_margin_left = 17.0
	style.content_margin_top = 13.0
	style.content_margin_right = 17.0
	style.content_margin_bottom = 13.0
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	style.shadow_size = 8
	style.shadow_offset = Vector2(0, 3)
	return style

func _make_label(text_value: String, font_size: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.8))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _make_progress_bar(height: float, fill_color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, height)
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = 100.0
	bar.show_percentage = false
	bar.add_theme_stylebox_override("background", _progress_background())
	bar.add_theme_stylebox_override("fill", _progress_fill(fill_color))
	return bar

func _progress_background() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#0a1327")
	style.set_corner_radius_all(3)
	return style

func _progress_fill(fill_color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill_color
	style.set_corner_radius_all(3)
	style.shadow_color = Color(fill_color.r, fill_color.g, fill_color.b, 0.45)
	style.shadow_size = 5
	return style
