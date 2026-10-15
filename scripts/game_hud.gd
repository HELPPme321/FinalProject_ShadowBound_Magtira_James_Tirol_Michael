extends CanvasLayer
## Neon HUD built from standard Godot controls and reusable styles.

var _root: Control
var _health_bar: ProgressBar
var _health_value: Label
var _ability_bar: ProgressBar
var _ability_fill_cyan: StyleBoxFlat
var _ability_fill_violet: StyleBoxFlat
var _ability_title: Label
var _ability_detail: Label
var _heal_detail: Label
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

	var health_panel := _make_panel(Vector2(24, 22), Vector2(300, 112))
	_root.add_child(health_panel)
	var health_stack := VBoxContainer.new()
	health_stack.add_theme_constant_override("separation", 8)
	health_panel.add_child(health_stack)

	var heading := _make_label("DELIVERY OPERATIVE  /  VITALS", 12, Color("#83dfff"))
	health_stack.add_child(heading)

	var health_row := HBoxContainer.new()
	health_row.add_theme_constant_override("separation", 12)
	health_stack.add_child(health_row)
	var health_title := _make_label("INTEGRITY", 14, Color("#eaf7ff"))
	health_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	health_row.add_child(health_title)
	_health_value = _make_label("100 / 100", 12, Color("#a9c7dc"))
	health_row.add_child(_health_value)

	_health_bar = _make_progress_bar(14, Color("#54e7ff"))
	health_stack.add_child(_health_bar)

	var ability_panel := PanelContainer.new()
	ability_panel.anchor_left = 1.0
	ability_panel.anchor_right = 1.0
	ability_panel.offset_left = -324.0
	ability_panel.offset_right = -24.0
	ability_panel.offset_top = 22.0
	ability_panel.offset_bottom = 134.0
	ability_panel.custom_minimum_size = Vector2(300, 112)
	ability_panel.size = Vector2(300, 112)
	ability_panel.add_theme_stylebox_override("panel", _panel_style())
	_root.add_child(ability_panel)

	var ability_stack := VBoxContainer.new()
	ability_stack.add_theme_constant_override("separation", 7)
	ability_panel.add_child(ability_stack)
	_ability_title = _make_label("SHADOW LINK  /  TAB", 12, Color("#c5a9ff"))
	ability_stack.add_child(_ability_title)
	_ability_bar = _make_progress_bar(12, Color("#a98aff"))
	_ability_fill_cyan = _progress_fill(Color("#6ee9ff"))
	_ability_fill_violet = _progress_fill(Color("#b99aff"))
	ability_stack.add_child(_ability_bar)
	_ability_detail = _make_label("READY TO SEPARATE", 12, Color("#e8e1ff"))
	ability_stack.add_child(_ability_detail)
	_heal_detail = _make_label("HEAL  [H]   READY", 11, Color("#8fffdc"))
	ability_stack.add_child(_heal_detail)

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
	_message_label = _make_label("", 14, Color("#eefbff"))
	_message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_message_panel.add_child(_message_label)

	# Tiny lower-left control legend.
	var legend := _make_label("WASD / ARROWS   MOVE     •     SPACE   ATTACK     •     H   HEAL",
		11, Color(0.61, 0.76, 0.88, 0.75))
	legend.position = Vector2(28, 0)
	legend.anchor_top = 1.0
	legend.anchor_bottom = 1.0
	legend.offset_top = -34.0
	legend.offset_bottom = -14.0
	_root.add_child(legend)


func update_state(
	health: float,
	max_health: float,
	shadow_active: bool,
	ability_ratio: float,
	ability_title: String,
	ability_detail: String,
	heal_detail: String
) -> void:
	if not is_instance_valid(_health_bar):
		return
	_health_bar.max_value = maxf(max_health, 1.0)
	_health_bar.value = clampf(health, 0.0, max_health)
	_health_value.text = "%d / %d" % [roundi(health), roundi(max_health)]
	_ability_bar.value = clampf(ability_ratio, 0.0, 1.0) * 100.0
	_ability_title.text = ability_title
	_ability_detail.text = ability_detail
	_heal_detail.text = heal_detail
	_ability_bar.add_theme_stylebox_override("fill",
		_ability_fill_violet if shadow_active else _ability_fill_cyan)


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
	style.bg_color = Color(0.018, 0.03, 0.075, 0.88)
	style.border_color = Color(0.24, 0.66, 0.84, 0.62)
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.content_margin_left = 17.0
	style.content_margin_top = 13.0
	style.content_margin_right = 17.0
	style.content_margin_bottom = 13.0
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	style.shadow_size = 12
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
