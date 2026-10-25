class_name ShadowOptionsPanel
extends PanelContainer
## Options panel: master / music / effects volume + fullscreen. Saved to user://settings.cfg.
signal back_requested
const CFG_PATH := "user://settings.cfg"
var ui_font: Font
var title_font: Font
var back_button: ShadowButton
var _cfg := ConfigFile.new()

static func ensure_buses() -> void:
	for n in ["Music", "SFX"]:
		if AudioServer.get_bus_index(n) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, n)
			AudioServer.set_bus_send(i, "Master")

func _ready() -> void:
	add_theme_stylebox_override("panel", ShadowStyle.panel())
	_cfg.load(CFG_PATH)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 22)
	add_child(col)
	var title := _label("OPTIONS", 34, Color(0.93, 0.98, 1.0))
	title.add_theme_color_override("font_outline_color", Color(0.3, 0.9, 1.0, 0.45))
	title.add_theme_constant_override("outline_size", 6)
	if title_font:
		title.add_theme_font_override("font", title_font)
	col.add_child(title)
	_add_slider(col, "MASTER", "Master", "master")
	_add_slider(col, "MUSIC", "Music", "music")
	_add_slider(col, "EFFECTS", "SFX", "sfx")
	_add_fullscreen(col)
	back_button = ShadowButton.new()
	back_button.text = "BACK"
	back_button.icon_kind = ShadowButton.Icon.BACK
	back_button.font = ui_font
	back_button.font_size = 24
	back_button.custom_minimum_size = Vector2(0, 58)
	back_button.pressed.connect(func() -> void: back_requested.emit())
	col.add_child(back_button)

func _label(t: String, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	if ui_font:
		l.add_theme_font_override("font", ui_font)
	return l

func _add_slider(parent: Control, label_text: String, bus_name: String, key: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	parent.add_child(row)
	var l := _label(label_text, 22, ShadowStyle.TEXT)
	l.custom_minimum_size = Vector2(140, 0)
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.01
	s.value = float(_cfg.get_value("audio", key, 0.8))
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size = Vector2(220, 28)
	_style_slider(s)
	row.add_child(s)
	var v := _label("", 20, Color(0.55, 0.92, 1.0))
	v.custom_minimum_size = Vector2(60, 0)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(v)
	var apply := func(val: float) -> void:
		var idx := AudioServer.get_bus_index(bus_name)
		if idx < 0:
			idx = 0
		AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(val, 0.0001)))
		AudioServer.set_bus_mute(idx, val <= 0.001)
		v.text = "%d%%" % roundi(val * 100.0)
	apply.call(s.value)
	s.value_changed.connect(func(val: float) -> void:
		apply.call(val)
		_cfg.set_value("audio", key, val)
		_cfg.save(CFG_PATH)
	)

func _style_slider(s: HSlider) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.1, 0.16, 0.26, 0.9)
	track.set_corner_radius_all(2)
	track.content_margin_top = 3.0
	track.content_margin_bottom = 3.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = ShadowStyle.CYAN
	fill.set_corner_radius_all(2)
	fill.content_margin_top = 3.0
	fill.content_margin_bottom = 3.0
	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)
	var dot := ShadowStyle.dot_texture(10, Color(0.85, 0.98, 1.0))
	s.add_theme_icon_override("grabber", dot)
	s.add_theme_icon_override("grabber_highlight", dot)

func _add_fullscreen(parent: Control) -> void:
	var saved := bool(_cfg.get_value("video", "fullscreen", false))
	if saved:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	var fs := CheckButton.new()
	fs.text = "FULLSCREEN"
	fs.button_pressed = saved or DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	fs.add_theme_font_size_override("font_size", 22)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		fs.add_theme_color_override(c, ShadowStyle.TEXT)
	if ui_font:
		fs.add_theme_font_override("font", ui_font)
	fs.toggled.connect(func(on: bool) -> void:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)
		_cfg.set_value("video", "fullscreen", on)
		_cfg.save(CFG_PATH)
	)
	parent.add_child(fs)
