extends TextureButton
## Pixel menu button: normal texture + faded hover/pressed overlays,
## compression + light pulse on press, gentle cyan "breathing" at rest.
## Hover is driven by focus, so mouse and keyboard/gamepad look identical.

signal highlighted

@export var hover_texture: Texture2D
@export var pressed_texture: Texture2D
@export var pulse_phase := 0.0

var _hover: TextureRect
var _press: TextureRect
var _flash: TextureRect
var _tw_hover: Tween
var _tw_press: Tween
var _rest_pos := Vector2.ZERO
var _t := 0.0


func _ready() -> void:
	_rest_pos = position
	pivot_offset = size * 0.5
	_hover = _overlay(hover_texture, false)
	_press = _overlay(pressed_texture, false)
	_flash = _overlay(hover_texture, true)
	mouse_entered.connect(grab_focus)
	focus_entered.connect(_on_focus_entered)
	focus_exited.connect(_on_focus_exited)
	button_down.connect(_on_down)
	button_up.connect(_on_up)


func _overlay(tex: Texture2D, additive: bool) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.modulate.a = 0.0
	if additive:
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		r.material = m
	add_child(r)
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return r


func _process(delta: float) -> void:
	_t += delta
	var v := 0.93 + 0.07 * sin(_t * 1.6 + pulse_phase)
	self_modulate = Color(v, v, v, 1.0)


func _fade_hover(target: float) -> void:
	if _tw_hover and _tw_hover.is_valid():
		_tw_hover.kill()
	_tw_hover = create_tween()
	_tw_hover.tween_property(_hover, "modulate:a", target, 0.12)


func _on_focus_entered() -> void:
	_fade_hover(1.0)
	highlighted.emit()


func _on_focus_exited() -> void:
	_fade_hover(0.0)


func _on_down() -> void:
	if _tw_press and _tw_press.is_valid():
		_tw_press.kill()
	_tw_press = create_tween().set_parallel(true)
	_tw_press.tween_property(_press, "modulate:a", 1.0, 0.04)
	_tw_press.tween_property(self, "scale", Vector2(0.985, 0.94), 0.06)
	_tw_press.tween_property(self, "position", _rest_pos + Vector2(0, 3), 0.06)
	_flash.modulate.a = 0.75
	create_tween().tween_property(_flash, "modulate:a", 0.0, 0.22)


func _on_up() -> void:
	if _tw_press and _tw_press.is_valid():
		_tw_press.kill()
	_tw_press = create_tween().set_parallel(true)
	_tw_press.tween_property(_press, "modulate:a", 0.0, 0.10)
	_tw_press.tween_property(self, "scale", Vector2.ONE, 0.10)
	_tw_press.tween_property(self, "position", _rest_pos, 0.10)
