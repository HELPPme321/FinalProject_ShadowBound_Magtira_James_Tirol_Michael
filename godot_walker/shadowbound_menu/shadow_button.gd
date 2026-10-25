class_name ShadowButton
extends Button
## Premium menu button: chamfered glowing panel, vector icon, animated hover / press.
enum Icon { PLAY, CONTINUE, GEAR, STAR, QUIT, BACK }
signal hovered
@export var icon_kind: Icon = Icon.PLAY
@export var font: Font
@export var font_size: int = 26
const CHAMFER := 14.0
const FILL_IDLE := Color(0.03, 0.06, 0.11, 0.74)
const FILL_HOT := Color(0.05, 0.17, 0.27, 0.92)
const BORDER_IDLE := Color(0.16, 0.42, 0.78)
const CYAN := Color(0.35, 0.92, 1.0)
const TEXT_IDLE := Color(0.62, 0.78, 0.92)
var _hover := 0.0:
	set(v):
		_hover = v
		_refresh()
var _press := 0.0:
	set(v):
		_press = v
		_refresh()
var _tween: Tween

func _ready() -> void:
	flat = true
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for s in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(s, StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color", "font_disabled_color"]:
		add_theme_color_override(c, Color(0, 0, 0, 0))
	resized.connect(func() -> void: pivot_offset = size * 0.5)
	mouse_entered.connect(_on_mouse_entered)
	focus_entered.connect(_on_focus_entered)
	focus_exited.connect(_on_focus_exited)
	button_down.connect(_on_button_down)

func _refresh() -> void:
	scale = Vector2.ONE * (1.0 + 0.03 * _hover) * Vector2(1.0 + 0.02 * _press, 1.0 - 0.07 * _press)
	queue_redraw()

func _on_mouse_entered() -> void:
	if not disabled and focus_mode != Control.FOCUS_NONE:
		grab_focus()

func _on_focus_entered() -> void:
	_animate_hover(1.0)
	hovered.emit()

func _on_focus_exited() -> void:
	_animate_hover(0.0)

func _animate_hover(target: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "_hover", target, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _on_button_down() -> void:
	_press = 1.0
	var t := create_tween()
	t.tween_property(self, "_press", 0.0, 0.3).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)

func _draw() -> void:
	var w := size.x
	var h := size.y
	var c := CHAMFER
	var fade := 0.35 if disabled else 1.0
	var pts := PackedVector2Array([Vector2(c, 0.0), Vector2(w, 0.0), Vector2(w, h - c), Vector2(w - c, h), Vector2(0.0, h), Vector2(0.0, c)])
	var closed := pts.duplicate()
	closed.append(pts[0])
	var fill := FILL_IDLE.lerp(FILL_HOT, _hover)
	fill.a *= fade
	draw_colored_polygon(pts, fill)
	draw_rect(Rect2(c, 2.0, w - c - 2.0, h * 0.42), Color(1, 1, 1, 0.02 + 0.035 * _hover))
	var edge := BORDER_IDLE.lerp(CYAN, _hover)
	for i in 3:
		var ga := (0.05 + 0.12 * _hover) * float(3 - i) / 3.0 * fade
		draw_polyline(closed, Color(edge.r, edge.g, edge.b, ga), 11.0 - 3.5 * i, true)
	draw_polyline(closed, Color(edge.r, edge.g, edge.b, fade), 2.0, true)
	var notch := Color(CYAN.r, CYAN.g, CYAN.b, (0.5 + 0.5 * _hover) * fade)
	draw_rect(Rect2(w - 5.0, 0.0, 5.0, 5.0), notch)
	draw_rect(Rect2(0.0, h - 5.0, 5.0, 5.0), notch)
	var bar_h := h * 0.62 * _hover
	draw_rect(Rect2(0.0, (h - bar_h) * 0.5, 5.0, bar_h), Color(CYAN.r, CYAN.g, CYAN.b, fade))
	var icon_col := TEXT_IDLE.lerp(CYAN, _hover)
	icon_col.a *= fade
	_draw_icon(Vector2(38.0 + 4.0 * _hover, h * 0.5), 11.0, icon_col)
	var f: Font = font if font else get_theme_default_font()
	var tx := 76.0 + 10.0 * _hover
	var ty := (h - f.get_height(font_size)) * 0.5 + f.get_ascent(font_size)
	if _hover > 0.01:
		draw_string_outline(f, Vector2(tx, ty), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 7, Color(CYAN.r, CYAN.g, CYAN.b, 0.22 * _hover * fade))
	var tcol := TEXT_IDLE.lerp(Color.WHITE, _hover)
	tcol.a *= fade
	draw_string(f, Vector2(tx, ty), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, tcol)
	if _hover > 0.01:
		var cx := w - 44.0 - (1.0 - _hover) * 16.0
		var cm := h * 0.5
		draw_polyline(PackedVector2Array([Vector2(cx, cm - 8.0), Vector2(cx + 8.0, cm), Vector2(cx, cm + 8.0)]), Color(CYAN.r, CYAN.g, CYAN.b, _hover), 3.0, true)
	if _press > 0.001:
		draw_colored_polygon(pts, Color(1, 1, 1, 0.3 * _press))

func _draw_icon(c: Vector2, r: float, col: Color) -> void:
	match icon_kind:
		Icon.PLAY:
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.6, -r), c + Vector2(r, 0.0), c + Vector2(-r * 0.6, r)]), col)
		Icon.CONTINUE:
			for k in 2:
				var ox := -r * 0.55 + k * r * 0.95
				draw_colored_polygon(PackedVector2Array([c + Vector2(ox - r * 0.45, -r * 0.85), c + Vector2(ox + r * 0.5, 0.0), c + Vector2(ox - r * 0.45, r * 0.85)]), col)
		Icon.GEAR:
			draw_arc(c, r * 0.6, 0.0, TAU, 24, col, 3.0, true)
			for i in 8:
				var ang := i * TAU / 8.0
				var d := Vector2(cos(ang), sin(ang))
				draw_line(c + d * r * 0.7, c + d * r * 1.05, col, 4.0)
		Icon.STAR:
			var pts := PackedVector2Array()
			for i in 10:
				var ang := -PI * 0.5 + i * PI / 5.0
				var rr := r if i % 2 == 0 else r * 0.45
				pts.append(c + Vector2(cos(ang), sin(ang)) * rr)
			draw_colored_polygon(pts, col)
		Icon.QUIT:
			draw_line(c + Vector2(-r * 0.75, -r * 0.75), c + Vector2(r * 0.75, r * 0.75), col, 3.0, true)
			draw_line(c + Vector2(r * 0.75, -r * 0.75), c + Vector2(-r * 0.75, r * 0.75), col, 3.0, true)
		Icon.BACK:
			draw_polyline(PackedVector2Array([c + Vector2(r * 0.4, -r * 0.8), c + Vector2(-r * 0.5, 0.0), c + Vector2(r * 0.4, r * 0.8)]), col, 3.5, true)
