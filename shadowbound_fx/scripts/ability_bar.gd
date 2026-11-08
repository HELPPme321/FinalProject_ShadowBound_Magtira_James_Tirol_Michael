extends Control
## HUD ability bar in the style of the reference:  [KEY]  TITLE ............ (+) 6.0s
## States: READY (key glows), ACTIVE (counts down the effect), COOLDOWN (key greyed, counts down).

enum Mode { READY, ACTIVE, COOLDOWN }

@export var title := "HEALING"
@export var key_name := "h"          # "h" or "tab" (matches assets/ui/key_<name>_*.png)
@export var violet := false

var mode := Mode.READY
var _remaining := 0.0
var _key: TextureRect
var _time_label: Label
var _tex := {}


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	custom_minimum_size = Vector2(maxf(custom_minimum_size.x, 184.0), 22)
	size = custom_minimum_size
	var accent := Color(0.7, 0.55, 1.0) if violet else Color(0.35, 0.95, 0.8)

	var bar := NinePatchRect.new()
	bar.texture = load("res://shadowbound_fx/assets/ui/bar_%s.png" % ("violet" if violet else "green"))
	bar.patch_margin_left = 8
	bar.patch_margin_right = 8
	bar.patch_margin_top = 8
	bar.patch_margin_bottom = 8
	bar.size = size
	add_child(bar)

	var supplied_icons: Dictionary = {}
	if key_name == "h":
		supplied_icons = {
			"ready": "res://shadowbound_environment/ui/key_h.png",
			"used": "res://shadowbound_environment/ui/key_h_used.png",
			"pressed": "res://shadowbound_environment/ui/key_h.png",
		}
	elif key_name == "tab":
		supplied_icons = {
			"ready": "res://shadowbound_environment/ui/key_tab.png",
			"used": "res://shadowbound_environment/ui/key_tab_cd.png",
			"pressed": "res://shadowbound_environment/ui/key_tab.png",
		}
	var use_supplied_icons := not supplied_icons.is_empty() and ResourceLoader.exists(String(supplied_icons["ready"]))
	for state in ["ready", "used", "pressed"]:
		var supplied_path := String(supplied_icons.get(state, ""))
		if use_supplied_icons and ResourceLoader.exists(supplied_path):
			_tex[state] = load(supplied_path)
		else:
			_tex[state] = load("res://shadowbound_fx/assets/ui/key_%s_%s.png" % [key_name, state])
	_key = TextureRect.new()
	_key.texture = _tex["ready"]
	_key.position = Vector2(3, 2)
	var icon_scale := 1.0 if use_supplied_icons else 0.68
	_key.scale = Vector2.ONE * icon_scale
	add_child(_key)

	var key_w := float((_tex["ready"] as Texture2D).get_width()) * icon_scale
	var title_label := Label.new()
	title_label.text = title
	title_label.position = Vector2(key_w * 0.68 + 8.0, 4)
	title_label.add_theme_font_size_override("font_size", 8)
	title_label.add_theme_color_override("font_color", Color(0.86, 0.94, 1.0))
	add_child(title_label)

	var icon := TextureRect.new()
	icon.texture = load("res://shadowbound_fx/assets/ui/icon_plus_%s.png" % ("violet" if violet else "green"))
	icon.position = Vector2(size.x - 48.0, 4)
	icon.scale = Vector2(0.68, 0.68)
	add_child(icon)

	_time_label = Label.new()
	_time_label.position = Vector2(size.x - 32.0, 4)
	_time_label.add_theme_font_size_override("font_size", 8)
	_time_label.add_theme_color_override("font_color", accent)
	add_child(_time_label)
	_apply()


func is_ready() -> bool:
	return mode == Mode.READY


func press_flash() -> void:
	_key.texture = _tex["pressed"]
	await get_tree().create_timer(0.09).timeout
	_apply()


func start_active(seconds: float) -> void:
	mode = Mode.ACTIVE
	_remaining = seconds
	_key.texture = _tex["pressed"]
	_time_label.text = "%.1fs" % _remaining


func start_cooldown(seconds: float) -> void:
	mode = Mode.COOLDOWN
	_remaining = seconds
	_key.texture = _tex["used"]
	_time_label.text = "%.1fs" % _remaining


func _process(delta: float) -> void:
	if mode == Mode.READY:
		return
	_remaining = maxf(0.0, _remaining - delta)
	_time_label.text = "%.1fs" % _remaining
	if _remaining <= 0.0 and mode == Mode.COOLDOWN:
		mode = Mode.READY
		_apply()
		var tw := create_tween()                      # little pop when it becomes ready again
		scale = Vector2(1.0, 1.0)
		tw.tween_property(self, "modulate", Color(1.5, 1.5, 1.5), 0.08)
		tw.tween_property(self, "modulate", Color.WHITE, 0.25)


func _apply() -> void:
	match mode:
		Mode.READY:
			_key.texture = _tex["ready"]
			_time_label.text = "READY"
		Mode.ACTIVE:
			_key.texture = _tex["pressed"]
		Mode.COOLDOWN:
			_key.texture = _tex["used"]
