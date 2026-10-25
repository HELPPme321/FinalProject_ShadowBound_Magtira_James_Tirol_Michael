extends Node2D
# Title screen. START plays the cutscene, then the cutscene loads main.tscn.
const Art := preload("res://art.gd")
const ACTOR := preload("res://actor.tscn")
const CUTSCENE := "res://cutscene.tscn"
var _starting := false
var _fade: ColorRect

func _ready() -> void:
	Art.gradient(self, Color("14040a"), Color("5a0f1c"))
	Art.glow(self, Vector2(500, 110), Vector2(110, 110), Color(1.0, 0.1, 0.1, 0.22))
	Art.ellipse(self, Vector2(500, 110), Vector2(42, 42), Color("b3202e"))
	Art.city(self, 21, 262.0, 70.0, 190.0, Color("1a0a14"), Color(0, 0, 0, 0), -20.0, 660.0, 200.0)
	Art.city(self, 5, 292.0, 30.0, 100.0, Color("0b050a"), Color("ff9a3c"), -20.0, 660.0, 200.0)
	Art.rect(self, Vector2(0, 292), Vector2(640, 80), Color("060409"))
	var boy := ACTOR.instantiate() as Node2D
	boy.position = Vector2(150, 292)
	boy.scale = Vector2(2, 2)
	add_child(boy)
	Art.add_aura(boy, 0.55)
	var ui := CanvasLayer.new()
	add_child(ui)
	var title := Label.new()
	title.text = "SHADOW DELIVERY"
	title.position = Vector2(0, 30)
	title.size = Vector2(640, 70)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 44)
	title.add_theme_color_override("font_color", Color(0.9, 0.85, 1.0))
	title.add_theme_color_override("font_outline_color", Color(0.1, 0.0, 0.2))
	title.add_theme_constant_override("outline_size", 10)
	ui.add_child(title)
	var button := Button.new()
	button.text = "START"
	button.position = Vector2(250, 150)
	button.size = Vector2(140, 44)
	button.add_theme_font_size_override("font_size", 22)
	button.pressed.connect(_on_start)
	ui.add_child(button)
	button.grab_focus()
	var hint := Label.new()
	hint.text = "Press ENTER or SPACE"
	hint.position = Vector2(0, 204)
	hint.size = Vector2(640, 20)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 11)
	hint.modulate = Color(1, 1, 1, 0.6)
	ui.add_child(hint)
	var blink := hint.create_tween().set_loops()
	blink.tween_property(hint, "modulate:a", 0.15, 0.8)
	blink.tween_property(hint, "modulate:a", 0.6, 0.8)
	_fade = Art.rect(ui, Vector2.ZERO, Vector2(640, 360), Color(0, 0, 0, 0))

func _on_start() -> void:
	if _starting:
		return
	_starting = true
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.6)
	tw.tween_callback(func() -> void: get_tree().change_scene_to_file(CUTSCENE))
