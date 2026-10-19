extends Node
# SHADOW DELIVERY opening cutscene.
# Controls: SPACE / ENTER / click = next line.  ESC = skip the whole cutscene.
# Each shot is one function. Add, remove or reorder shots in _play().

const Art: Script = preload("res://cutscene/art.gd")
const ACTOR: PackedScene = preload("res://cutscene/actor.tscn")
const NEXT_SCENE: String = "res://level_1.tscn"
const SETTINGS_PATH: String = "user://settings.cfg"
const SETTINGS_SECTION: String = "progress"
const CUTSCENE_SEEN_KEY: String = "cutscene_seen"
const W := 640.0
const H := 360.0
const GROUND := 292.0

signal advanced

var world: Node2D
var caption: Label
var fade: ColorRect
var flash: ColorRect
var dim: ColorRect
var title_layer: CanvasLayer
var _typing: Tween
var _hold_tween: Tween
var _holding := false
var _done := false

func _ready() -> void:
	world = Node2D.new()
	world.scale = Vector2(2.0, 2.0) # Cutscene shots are authored at 640x360; the current game viewport is 1280x720.
	add_child(world)

	var fl := CanvasLayer.new()
	fl.layer = 5
	fl.scale = Vector2(2.0, 2.0)
	add_child(fl)
	flash = Art.rect(fl, Vector2.ZERO, Vector2(W, H), Color(1, 1, 1, 0))
	dim = Art.rect(fl, Vector2.ZERO, Vector2(W, H), Color(0, 0, 0, 0))

	var ui := CanvasLayer.new()
	ui.layer = 10
	ui.scale = Vector2(2.0, 2.0)
	add_child(ui)
	Art.rect(ui, Vector2(0, 0), Vector2(W, 32), Color.BLACK)
	Art.rect(ui, Vector2(0, H - 48), Vector2(W, 48), Color.BLACK)
	caption = Label.new()
	caption.position = Vector2(24, H - 46)
	caption.size = Vector2(W - 48, 44)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.add_theme_font_size_override("font_size", 15)
	ui.add_child(caption)
	var hint := Label.new()
	hint.text = "SPACE: next    ESC: skip"
	hint.position = Vector2(W - 190, 8)
	hint.add_theme_font_size_override("font_size", 10)
	hint.modulate = Color(1, 1, 1, 0.45)
	ui.add_child(hint)

	title_layer = CanvasLayer.new()
	title_layer.layer = 12
	title_layer.scale = Vector2(2.0, 2.0)
	add_child(title_layer)

	var top := CanvasLayer.new()
	top.layer = 20
	top.scale = Vector2(2.0, 2.0)
	add_child(top)
	fade = Art.rect(top, Vector2.ZERO, Vector2(W, H), Color(0, 0, 0, 1))

	call_deferred("_play")

func _play() -> void:
	await _shot_bedroom()
	await _shot_street()
	await _shot_alley()
	await _shot_awakening()
	await _shot_red_sky()
	await _shot_government()
	await _shot_lab()
	await _shot_rebellion()
	await _shot_title()
	_finish()

# ---------------------------------------------------------------- input / flow

func _input(event: InputEvent) -> void:
	if _done:
		return

	var escape_pressed: bool = event.is_action_pressed("ui_cancel")
	if event is InputEventKey:
		var key_event := event as InputEventKey
		if key_event.pressed and not key_event.echo and key_event.keycode == KEY_ESCAPE:
			escape_pressed = true
	if escape_pressed:
		_finish()
		return

	var pressed: bool = event.is_action_pressed("ui_accept")
	if event is InputEventKey:
		var key_event := event as InputEventKey
		if key_event.pressed and not key_event.echo and key_event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
			pressed = true
	if event is InputEventMouseButton and event.pressed:
		pressed = true
	if not pressed:
		return

	if _typing != null and _typing.is_valid() and _typing.is_running():
		# Finish the typing tween so its finished signal still fires.
		_typing.custom_step(100.0)
		caption.visible_ratio = 1.0
	elif _holding:
		_hold_tween.kill()
		advanced.emit()

func _finish() -> void:
	if _done:
		return
	_done = true
	_save_cutscene_seen()
	# Use the project's transition autoload for a clean fade into Level 1.
	await SceneTransition.transition_to_scene(NEXT_SCENE)


func _save_cutscene_seen() -> void:
	var settings := ConfigFile.new()
	var load_error: Error = settings.load(SETTINGS_PATH)
	if load_error != OK and load_error != ERR_FILE_NOT_FOUND:
		push_warning("Could not read %s before saving cutscene progress." % SETTINGS_PATH)
		return
	settings.set_value(SETTINGS_SECTION, CUTSCENE_SEEN_KEY, true)
	var save_error: Error = settings.save(SETTINGS_PATH)
	if save_error != OK:
		push_warning("Could not save cutscene progress to %s." % SETTINGS_PATH)


func _wait(sec: float) -> void:
	var tw := create_tween()
	tw.tween_interval(sec)
	await tw.finished

func _join(tw: Tween) -> void:
	if tw != null and tw.is_valid():
		await tw.finished

func _hold(sec: float) -> void:
	_holding = true
	_hold_tween = create_tween()
	_hold_tween.tween_interval(sec)
	_hold_tween.finished.connect(func() -> void: advanced.emit())
	await advanced
	_holding = false

func _say(text: String) -> void:
	caption.text = text
	caption.visible_ratio = 0.0
	_typing = create_tween()
	_typing.tween_property(caption, "visible_ratio", 1.0, float(text.length()) * 0.03)
	await _typing.finished
	await _hold(0.9 + float(text.length()) * 0.02)

# Show a line without waiting. Use when the picture keeps moving under the text.
func _say_now(text: String) -> void:
	caption.text = text
	caption.visible_ratio = 1.0

func _silence() -> void:
	caption.text = ""

func _fade_to(a: float, t: float) -> void:
	var tw := create_tween()
	tw.tween_property(fade, "color:a", a, t)
	await tw.finished

func _scene_start() -> void:
	fade.color.a = 1.0
	_clear()

func _clear() -> void:
	for c in world.get_children():
		c.queue_free()
	world.position = Vector2.ZERO
	dim.color.a = 0.0
	flash.color.a = 0.0
	caption.text = ""

func _shake(amount: float, time: float) -> void:
	var tw := create_tween()
	var steps := int(time / 0.04)
	for i in steps:
		tw.tween_property(world, "position", Vector2(randf_range(-amount, amount), randf_range(-amount, amount)), 0.04)
	tw.tween_property(world, "position", Vector2.ZERO, 0.04)

func _flash(color: Color, t: float) -> void:
	flash.color = color
	var tw := create_tween()
	tw.tween_property(flash, "color:a", 0.0, t)

func _dim_to(a: float, t: float) -> Tween:
	var tw := create_tween()
	tw.tween_property(dim, "color:a", a, t)
	return tw

func _title_card(text: String, size: int, color: Color, hold_time: float) -> void:
	var l := Label.new()
	l.text = text
	l.position = Vector2(0, 110)
	l.size = Vector2(W, 80)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 10)
	l.pivot_offset = Vector2(W / 2.0, 40)
	l.modulate.a = 0.0
	l.scale = Vector2(1.5, 1.5)
	title_layer.add_child(l)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(l, "modulate:a", 1.0, 0.4)
	tw.tween_property(l, "scale", Vector2.ONE, 0.4)
	await tw.finished
	await _wait(hold_time)
	var out := create_tween()
	out.tween_property(l, "modulate:a", 0.0, 0.5)
	await out.finished
	l.queue_free()

# ---------------------------------------------------------------- actors

func _boy(pos: Vector2, right: bool) -> Node2D:
	var b := ACTOR.instantiate() as Node2D
	b.position = pos
	b.scale = Vector2(2, 2)
	world.add_child(b)
	_face(b, right)
	return b

func _sprites(b: Node2D) -> Array:
	var out: Array = [b.get_node("Sprite")]
	var aura := b.get_node_or_null("Aura")
	if aura:
		out.append(aura.get_node("Sprite"))
	return out

func _face(b: Node2D, right: bool) -> void:
	# The art faces left. flip_h turns him to face right.
	for s in _sprites(b):
		(s as AnimatedSprite2D).flip_h = right

func _anim(b: Node2D, anim: String, speed: float = 1.0) -> void:
	for s in _sprites(b):
		(s as AnimatedSprite2D).play(anim)
		(s as AnimatedSprite2D).speed_scale = speed

func _parcel(parent: Node2D, pos: Vector2) -> Node2D:
	var p := Node2D.new()
	p.position = pos
	parent.add_child(p)
	Art.rect(p, Vector2(-7, -6), Vector2(14, 12), Color("8a6a3a"))
	Art.rect(p, Vector2(-1, -6), Vector2(2, 12), Color("c9a86a"))
	return p

func _flinch(b: Node2D) -> void:
	var spr := b.get_node("Sprite") as AnimatedSprite2D
	spr.self_modulate = Color(1.0, 0.35, 0.35)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(spr, "self_modulate", Color.WHITE, 0.25)
	tw.tween_property(b, "position:x", b.position.x, 0.25).from(b.position.x + randf_range(-5.0, 5.0))

func _thug(x: float, right: bool, hood: bool) -> Node2D:
	var t: Node2D = Art.person(world, Color(0.015, 0.015, 0.03), 2.0, hood, Color(0.9, 0.9, 1.0), Color(0, 0, 0, 0)) as Node2D
	t.position = Vector2(x, GROUND)
	Art.face(t, right)
	return t

# Lamp post with soft light.
func _lamp(x: float, top: float) -> void:
	Art.rect(world, Vector2(x, top), Vector2(4, GROUND - top), Color("05060b"))
	Art.rect(world, Vector2(x - 8, top - 4), Vector2(20, 6), Color("05060b"))
	Art.glow(world, Vector2(x + 2, top + 8), Vector2(46, 36), Color(1.0, 0.8, 0.4, 0.10))

# Red sky city. Returns the red layer so its alpha can be animated.
func _red_city(red_alpha: float) -> Node2D:
	Art.gradient(world, Color("070916"), Color("1a2040"))
	var red := Node2D.new()
	world.add_child(red)
	Art.gradient(red, Color("2a0508"), Color("a01220"))
	Art.glow(red, Vector2(470, 120), Vector2(120, 120), Color(1.0, 0.1, 0.1, 0.25))
	Art.ellipse(red, Vector2(470, 120), Vector2(44, 44), Color("d0202e"))
	red.modulate.a = red_alpha
	Art.city(world, 31, 262.0, 70.0, 190.0, Color("0b0610"), Color(0, 0, 0, 0), -20.0, 660.0, 200.0)
	Art.city(world, 33, 280.0, 40.0, 110.0, Color("07040a"), Color("ff7a3c"), -20.0, 660.0, 200.0)
	Art.rect(world, Vector2(0, GROUND), Vector2(W, 80), Color("060409"))
	Art.rect(world, Vector2(0, GROUND), Vector2(W, 4), Color("160a14"))
	return red

# ---------------------------------------------------------------- shots

func _shot_bedroom() -> void:
	_scene_start()
	Art.gradient(world, Color("0a0c14"), Color("141826"))
	Art.rect(world, Vector2(400, 60), Vector2(160, 120), Color("1b2347"))
	Art.city(world, 3, 180.0, 12.0, 50.0, Color("0b0e1f"), Color("ffd27a"), 400.0, 560.0, 0.0)
	for r in [Rect2(396, 56, 168, 5), Rect2(396, 178, 168, 5), Rect2(396, 56, 5, 127), Rect2(559, 56, 5, 127), Rect2(478, 56, 4, 127), Rect2(396, 116, 168, 4)]:
		Art.rect(world, (r as Rect2).position, (r as Rect2).size, Color("05060b"))
	Art.rect(world, Vector2(0, GROUND), Vector2(W, 80), Color("10121a"))
	Art.poly(world, PackedVector2Array([Vector2(400, 180), Vector2(560, 180), Vector2(470, GROUND), Vector2(250, GROUND)]), Color(0.5, 0.6, 1.0, 0.07))
	# bed
	Art.rect(world, Vector2(34, 224), Vector2(8, 68), Color("11131c"))
	Art.rect(world, Vector2(40, 262), Vector2(210, 30), Color("1b1f2e"))
	Art.rect(world, Vector2(46, 244), Vector2(198, 20), Color("2a3350"))
	Art.rect(world, Vector2(46, 232), Vector2(44, 14), Color("3b4468"))
	# nightstand + alarm clock
	Art.rect(world, Vector2(270, 262), Vector2(44, 30), Color("171a26"))
	Art.rect(world, Vector2(282, 248), Vector2(20, 14), Color("0a0b10"))
	var digits: ColorRect = Art.rect(world, Vector2(286, 252), Vector2(12, 5), Color("ff3b30")) as ColorRect
	var blink := create_tween().set_loops()
	blink.tween_property(digits, "modulate:a", 0.2, 0.5)
	blink.tween_property(digits, "modulate:a", 1.0, 0.5)
	# door
	Art.rect(world, Vector2(560, 150), Vector2(56, 142), Color("0c0e16"))
	Art.rect(world, Vector2(604, 222), Vector2(4, 6), Color("4a4f6a"))

	await _fade_to(0.0, 1.0)
	await _say("Night. The city sleeps beneath its government's watchful eyes.")
	var boy := _boy(Vector2(210.0, GROUND), true)
	boy.modulate.a = 0.0
	var appear := create_tween()
	appear.tween_property(boy, "modulate:a", 1.0, 1.2)
	await _say("A young delivery boy wakes. His shift is about to begin.")
	_anim(boy, "walk")
	var walk := create_tween()
	walk.tween_property(boy, "position:x", 520.0, 3.2)
	await _join(walk)
	_anim(boy, "idle")
	await _fade_to(1.0, 0.8)

func _shot_street() -> void:
	_scene_start()
	Art.gradient(world, Color("070916"), Color("1a2040"))
	Art.city(world, 7, 255.0, 70.0, 170.0, Color("0d1126"), Color("4a5080"), -20.0, 660.0, 200.0)
	Art.city(world, 9, 275.0, 40.0, 110.0, Color("080a18"), Color("c9a24a"), -20.0, 660.0, 200.0)
	Art.rect(world, Vector2(0, GROUND), Vector2(W, 80), Color("0b0d17"))
	Art.rect(world, Vector2(0, GROUND), Vector2(W, 3), Color("1c2038"))
	for lx in [110.0, 330.0, 550.0]:
		_lamp(float(lx), 170.0)

	var boy := _boy(Vector2(-60.0, GROUND), true)
	var parcel := _parcel(boy, Vector2(14, -48))
	_anim(boy, "walk")
	await _fade_to(0.0, 0.8)
	var w := create_tween()
	w.tween_property(boy, "position:x", 300.0, 3.5)
	await _say("He collects the parcel and walks the empty streets. Nobody asks what is inside.")
	await _join(w)
	_anim(boy, "idle")

	var t1: Node2D = Art.person(world, Color(0.015, 0.015, 0.03), 2.0, true, Color(0, 0, 0, 0), Color(0, 0, 0, 0)) as Node2D
	var t2: Node2D = Art.person(world, Color(0.015, 0.015, 0.03), 2.0, true, Color(0, 0, 0, 0), Color(0, 0, 0, 0)) as Node2D
	t1.position = Vector2(-120.0, GROUND)
	t2.position = Vector2(-200.0, GROUND)
	Art.run_cycle(t1, 0.16)
	Art.run_cycle(t2, 0.16)
	var a := create_tween()
	a.tween_property(t1, "position:x", 332.0, 1.3)
	var b := create_tween()
	b.tween_property(t2, "position:x", 250.0, 1.3)
	await _join(a)
	b.kill()
	parcel.reparent(t1, false)
	parcel.position = Vector2(12, -50)
	_flash(Color(1, 1, 1, 0.5), 0.2)
	_shake(4.0, 0.25)
	var a2 := create_tween().set_parallel(true)
	a2.tween_property(t1, "position:x", 800.0, 1.6)
	a2.tween_property(t2, "position:x", 860.0, 1.9)
	await _say("Two criminals snatch his parcel and flee into a dark alley.")
	_face(boy, true)
	_anim(boy, "walk", 1.8)
	var chase := create_tween()
	chase.tween_property(boy, "position:x", 760.0, 2.6)
	await _wait(1.5)
	await _fade_to(1.0, 0.7)

func _shot_alley() -> void:
	_scene_start()
	Art.gradient(world, Color("020205"), Color("0a0910"))
	Art.city(world, 11, 300.0, 230.0, 300.0, Color("06070d"), Color("1b1d33"), -20.0, 660.0, 100.0)
	for fx in [70.0, 210.0, 390.0, 530.0]:
		var fxf := float(fx)
		Art.rect(world, Vector2(fxf, 110), Vector2(36, 3), Color("0d0f1a"))
		Art.rect(world, Vector2(fxf, 160), Vector2(36, 3), Color("0d0f1a"))
		Art.rect(world, Vector2(fxf + 16.0, 110), Vector2(3, 50), Color("0d0f1a"))
	Art.rect(world, Vector2(0, GROUND), Vector2(W, 80), Color("08090f"))
	Art.rect(world, Vector2(50, GROUND - 30), Vector2(44, 30), Color("11131d"))
	Art.rect(world, Vector2(240, GROUND - 22), Vector2(26, 22), Color("11131d"))
	# flickering lamp
	Art.rect(world, Vector2(590, 120), Vector2(4, GROUND - 120), Color("05060b"))
	var lamp_glow := Node2D.new()
	world.add_child(lamp_glow)
	Art.glow(lamp_glow, Vector2(592, 132), Vector2(60, 50), Color(1.0, 0.6, 0.2, 0.10))
	var fl := create_tween().set_loops()
	fl.tween_property(lamp_glow, "modulate:a", 0.2, 0.13)
	fl.tween_property(lamp_glow, "modulate:a", 1.0, 0.31)
	fl.tween_property(lamp_glow, "modulate:a", 0.5, 0.09)
	fl.tween_property(lamp_glow, "modulate:a", 1.0, 0.4)

	var boy := _boy(Vector2(-60.0, GROUND), true)
	_anim(boy, "walk", 1.8)
	var t1: Node2D = Art.person(world, Color(0.015, 0.015, 0.03), 2.0, true, Color(0, 0, 0, 0), Color(0, 0, 0, 0)) as Node2D
	var t2: Node2D = Art.person(world, Color(0.015, 0.015, 0.03), 2.0, true, Color(0, 0, 0, 0), Color(0, 0, 0, 0)) as Node2D
	t1.position = Vector2(-150.0, GROUND)
	t2.position = Vector2(-230.0, GROUND)
	Art.run_cycle(t1, 0.15)
	Art.run_cycle(t2, 0.15)
	await _fade_to(0.0, 0.6)
	var mv := create_tween().set_parallel(true)
	mv.tween_property(boy, "position:x", 330.0, 2.2)
	mv.tween_property(t1, "position:x", 560.0, 1.9)
	mv.tween_property(t2, "position:x", 500.0, 2.0)
	await _join(mv)
	Art.stop_cycle(t1)
	Art.stop_cycle(t2)
	Art.face(t1, false)
	Art.face(t2, false)
	_anim(boy, "idle")
	await _say("He chases them down the alley... straight into a trap.")

	var l1 := _thug(80.0, true, false)
	var l2 := _thug(170.0, true, false)
	var r1 := _thug(430.0, false, false)
	var r2 := _thug(640.0, false, true)
	var gang: Array = [l1, l2, r1, r2]
	for g in gang:
		(g as Node2D).modulate.a = 0.0
		create_tween().tween_property(g, "modulate:a", 1.0, 0.8)
	_dim_to(0.35, 1.0)
	await _wait(0.9)
	var attackers: Array = [l1, r1, l2, t1, r2, t2]
	await _say("A gang of thugs closes in. They beat him for fun.")

	var close_in := create_tween().set_parallel(true)
	close_in.tween_property(l1, "position:x", boy.position.x - 60.0, 0.9)
	close_in.tween_property(l2, "position:x", boy.position.x - 115.0, 1.0)
	close_in.tween_property(r1, "position:x", boy.position.x + 62.0, 0.9)
	close_in.tween_property(t1, "position:x", boy.position.x + 118.0, 1.0)
	close_in.tween_property(t2, "position:x", boy.position.x + 172.0, 1.1)
	close_in.tween_property(r2, "position:x", boy.position.x + 226.0, 1.1)
	await _join(close_in)

	var hits := create_tween()
	for i in 8:
		hits.tween_callback(_hit.bind(boy, attackers[i % attackers.size()] as Node2D))
		hits.tween_interval(0.5)
	await _wait(4.2)
	hits.kill()
	create_tween().tween_property(boy.get_node("Sprite"), "self_modulate", Color(0.6, 0.6, 0.7), 0.6)
	_silence()
	_stash_alley(boy, attackers)

# Alley actors are handed to the next shot through meta on the world node.
func _stash_alley(boy: Node2D, attackers: Array) -> void:
	world.set_meta("boy", boy)
	world.set_meta("attackers", attackers)

func _hit(boy: Node2D, att: Node2D) -> void:
	var dir := signf(boy.position.x - att.position.x)
	var tw := att.create_tween()
	tw.tween_property(att, "position:x", att.position.x + dir * 24.0, 0.07)
	tw.tween_property(att, "position:x", att.position.x, 0.14)
	_flinch(boy)
	_shake(4.0, 0.2)
	_flash(Color(1, 1, 1, 0.25), 0.15)
	var sp: Polygon2D = Art.star(world, Vector2(boy.position.x - dir * 24.0, GROUND - randf_range(40.0, 120.0)), 12.0, Color(1.0, 0.95, 0.8)) as Polygon2D
	var stw := sp.create_tween().set_parallel(true)
	stw.tween_property(sp, "scale", Vector2(2.2, 2.2), 0.2)
	stw.tween_property(sp, "modulate:a", 0.0, 0.2)
	stw.chain().tween_callback(sp.queue_free)

func _shot_awakening() -> void:
	# Continues in the alley. No scene reset.
	var boy := world.get_meta("boy") as Node2D
	var attackers := world.get_meta("attackers") as Array
	boy.position.x = 330.0

	# heartbeat
	for i in 2:
		_dim_to(0.7, 0.18)
		_shake(3.0, 0.2)
		await _wait(0.3)
		_dim_to(0.35, 0.3)
		await _wait(0.5)
	await _say("As he struggles, his shadow merges with his body.")

	# shadow lies on the floor, then rises into him
	var sh := ACTOR.instantiate() as Node2D
	sh.position = boy.position
	sh.scale = Vector2(2.0, -0.35)
	world.add_child(sh)
	var sspr := sh.get_node("Sprite") as AnimatedSprite2D
	sspr.flip_h = (boy.get_node("Sprite") as AnimatedSprite2D).flip_h
	var smat: ShaderMaterial = Art.solid_material(Color(0.0, 0.0, 0.0, 0.0), false) as ShaderMaterial
	sspr.material = smat
	var fade_in := create_tween()
	fade_in.tween_method(func(v: float) -> void: smat.set_shader_parameter("tint", Color(0.0, 0.0, 0.0, v)), 0.0, 0.9, 0.8)
	await _join(fade_in)
	_shake(2.0, 0.6)
	var rise := create_tween().set_parallel(true)
	rise.tween_property(sh, "scale:y", 2.0, 1.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	rise.tween_method(func(v: float) -> void: smat.set_shader_parameter("tint", Color(0.35 * v, 0.1 * v, 0.9 * v, 0.9)), 0.0, 1.0, 1.4)
	await _join(rise)

	# merge
	sh.queue_free()
	_flash(Color(0.6, 0.3, 1.0, 0.9), 0.7)
	_shake(10.0, 0.6)
	Art.add_aura(boy, 0.6)
	(boy.get_node("Sprite") as AnimatedSprite2D).self_modulate = Color.WHITE
	var rg: Line2D = Art.ring(world, Vector2(boy.position.x, GROUND - 50.0), 20.0, Color(0.7, 0.4, 1.0), 6.0) as Line2D
	var rtw := create_tween().set_parallel(true)
	rtw.tween_property(rg, "scale", Vector2(16, 16), 0.7)
	rtw.tween_property(rg, "modulate:a", 0.0, 0.7)
	rtw.chain().tween_callback(rg.queue_free)
	for att in attackers:
		var a2 := att as Node2D
		var push := signf(a2.position.x - boy.position.x)
		create_tween().tween_property(a2, "position:x", a2.position.x + push * 90.0, 0.5).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_dim_to(0.15, 0.8)
	await _title_card("SHADOW-BOUND", 44, Color(0.78, 0.55, 1.0), 1.0)

	await _say("Immense strength awakens. He blocks every blow, and feels more alive than ever.")
	# blocked strikes
	var strikes := create_tween()
	for i in 4:
		strikes.tween_callback(_strike.bind(boy, attackers[i] as Node2D))
		strikes.tween_interval(0.9)
	await _wait(3.8)

	await _say("Terrified, the thugs flee.")
	for att in attackers:
		var a3 := att as Node2D
		var away := signf(a3.position.x - boy.position.x)
		Art.face(a3, away > 0.0)
		Art.run_cycle(a3, 0.14)
		create_tween().tween_property(a3, "position:x", boy.position.x + away * 520.0, 1.5)
	await _wait(1.8)
	await _fade_to(1.0, 0.8)

func _strike(boy: Node2D, att: Node2D) -> void:
	var dir := signf(boy.position.x - att.position.x)
	var tw := att.create_tween()
	tw.tween_property(att, "position:x", boy.position.x - dir * 48.0, 0.18)
	tw.tween_callback(_block_spark.bind(boy, -dir))
	tw.tween_property(att, "position:x", boy.position.x - dir * 130.0, 0.35).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)

func _block_spark(boy: Node2D, side: float) -> void:
	_shake(5.0, 0.2)
	_flash(Color(0.7, 0.4, 1.0, 0.35), 0.2)
	var sp: Polygon2D = Art.star(world, Vector2(boy.position.x + side * 40.0, GROUND - 90.0), 16.0, Color(0.85, 0.7, 1.0)) as Polygon2D
	var tw := sp.create_tween().set_parallel(true)
	tw.tween_property(sp, "scale", Vector2(2.5, 2.5), 0.25)
	tw.tween_property(sp, "modulate:a", 0.0, 0.25)
	tw.chain().tween_callback(sp.queue_free)

func _shot_red_sky() -> void:
	_scene_start()
	var red := _red_city(0.0)
	var boy := _boy(Vector2(230.0, GROUND), true)
	Art.add_aura(boy, 0.5)
	await _fade_to(0.0, 0.8)
	await _say("Suddenly, the sky turns blood-red.")
	var sky := create_tween()
	sky.tween_property(red, "modulate:a", 1.0, 2.5)
	_shake(3.0, 2.5)
	for i in 3:
		var rg: Line2D = Art.ring(world, Vector2(boy.position.x, GROUND - 50.0), 20.0, Color(1.0, 0.2, 0.25, 0.8), 4.0) as Line2D
		var tw := create_tween().set_parallel(true)
		tw.tween_property(rg, "scale", Vector2(30, 30), 1.8)
		tw.tween_property(rg, "modulate:a", 0.0, 1.8)
		tw.chain().tween_callback(rg.queue_free)
		await _wait(0.8)
	await _say("Someone has awakened their shadow power. Someone has become Shadow-Bound.")
	await _fade_to(1.0, 0.8)

func _shot_government() -> void:
	_scene_start()
	Art.gradient(world, Color("030608"), Color("07121a"))
	Art.rect(world, Vector2(0, GROUND), Vector2(W, 80), Color("04080c"))
	# big screen
	Art.rect(world, Vector2(126, 56), Vector2(388, 208), Color("0a1014"))
	Art.rect(world, Vector2(134, 64), Vector2(372, 192), Color("07181d"))
	var gx := 134.0
	while gx <= 506.0:
		Art.rect(world, Vector2(gx, 64), Vector2(1, 192), Color(0.1, 0.5, 0.55, 0.28))
		gx += 20.0
	var gy := 64.0
	while gy <= 256.0:
		Art.rect(world, Vector2(134, gy), Vector2(372, 1), Color(0.1, 0.5, 0.55, 0.28))
		gy += 20.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 26:
		Art.rect(world, Vector2(140.0 + rng.randf_range(0, 340), 70.0 + rng.randf_range(0, 170)), Vector2(rng.randf_range(10, 30), rng.randf_range(8, 22)), Color(0.1, 0.3, 0.34, 0.8))
	# eye emblem
	Art.ellipse(world, Vector2(320, 40), Vector2(26, 11), Color("a01a24"))
	Art.ellipse(world, Vector2(320, 40), Vector2(7, 7), Color("050608"))
	# blip
	var blip: Polygon2D = Art.ellipse(world, Vector2(360, 160), Vector2(5, 5), Color("ff2a3a")) as Polygon2D
	var bt := create_tween().set_loops()
	bt.tween_property(blip, "scale", Vector2(1.8, 1.8), 0.4)
	bt.tween_property(blip, "scale", Vector2.ONE, 0.4)
	var lbl := Label.new()
	lbl.text = "SIGNAL DETECTED"
	lbl.position = Vector2(236, 80)
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", Color("ff3b4a"))
	world.add_child(lbl)
	var lt := create_tween().set_loops()
	lt.tween_property(lbl, "modulate:a", 0.2, 0.35)
	lt.tween_property(lbl, "modulate:a", 1.0, 0.35)
	# officers watching
	var o1: Node2D = Art.person(world, Color(0.01, 0.015, 0.02), 2.0, false, Color(0, 0, 0, 0), Color(0, 0, 0, 0)) as Node2D
	o1.position = Vector2(70.0, GROUND)
	var o2: Node2D = Art.person(world, Color(0.01, 0.015, 0.02), 2.0, false, Color(0, 0, 0, 0), Color(0, 0, 0, 0)) as Node2D
	o2.position = Vector2(570.0, GROUND)
	Art.face(o2, false)
	# red alert wash
	var alert: ColorRect = Art.rect(world, Vector2.ZERO, Vector2(W, H), Color(1, 0, 0, 0)) as ColorRect
	var at := create_tween().set_loops()
	at.tween_property(alert, "color:a", 0.2, 0.4)
	at.tween_property(alert, "color:a", 0.0, 0.4)

	await _fade_to(0.0, 0.8)
	await _say("The government detects the phenomenon... and hunts him down.")
	_shake(3.0, 0.4)
	await _fade_to(1.0, 0.8)

func _build_lab() -> Dictionary:
	Art.gradient(world, Color("02070a"), Color("04141a"))
	Art.rect(world, Vector2(0, 40), Vector2(W, 6), Color("0c1a20"))
	Art.rect(world, Vector2(0, 52), Vector2(W, 3), Color("0c1a20"))
	Art.rect(world, Vector2(0, GROUND), Vector2(W, 80), Color("060d11"))
	# central machine
	Art.rect(world, Vector2(350, 70), Vector2(54, 222), Color("0b161b"))
	Art.glow(world, Vector2(377, 120), Vector2(34, 34), Color(0.6, 0.2, 1.0, 0.25))
	var tubes: Array = []
	var captives: Array = []
	for i in 4:
		var x := 150.0 + float(i) * 52.0
		Art.glow(world, Vector2(x + 20.0, 200), Vector2(24, 80), Color(0.5, 0.15, 0.9, 0.12))
		var cap: Node2D = Art.person(world, Color(0.02, 0.02, 0.04), 1.6, false, Color(0, 0, 0, 0), Color(0.5, 0.15, 0.9, 0.18)) as Node2D
		cap.position = Vector2(x + 20.0, GROUND - 4.0)
		captives.append(cap)
		var glass: ColorRect = Art.rect(world, Vector2(x, 110), Vector2(40, 182), Color(0.2, 0.9, 0.8, 0.14)) as ColorRect
		Art.rect(world, Vector2(x - 3, 106), Vector2(46, 6), Color("0a1418"))
		Art.rect(world, Vector2(x - 3, 288), Vector2(46, 6), Color("0a1418"))
		tubes.append(glass)
		# energy packets drain toward the machine
		var pk: ColorRect = Art.rect(world, Vector2(x + 18.0, 108), Vector2(4, 4), Color(0.7, 0.4, 1.0)) as ColorRect
		pk.material = Art.additive()
		var ptw := create_tween().set_loops()
		ptw.tween_interval(float(i) * 0.35)
		ptw.tween_property(pk, "position", Vector2(x + 18.0, 49.0), 0.5)
		ptw.tween_property(pk, "position", Vector2(375.0, 49.0), 0.8)
		ptw.tween_property(pk, "position", Vector2(375.0, 100.0), 0.3)
	# clone soldiers
	var clones: Array = []
	for row in 2:
		for col in 3:
			var c: Node2D = Art.person(world, Color(0.015, 0.02, 0.025), 1.7, false, Color(1.0, 0.15, 0.1), Color(0, 0, 0, 0)) as Node2D
			c.position = Vector2(450.0 + float(col) * 52.0, GROUND - float(row) * 14.0)
			Art.face(c, false)
			clones.append(c)
	return {"tubes": tubes, "captives": captives, "clones": clones}

func _shot_lab() -> void:
	_scene_start()
	var lab := _build_lab()
	world.set_meta("lab", lab)
	var boy := _boy(Vector2(70.0, GROUND), true)
	Art.add_aura(boy, 0.5)
	world.set_meta("boy", boy)
	await _fade_to(0.0, 0.8)
	await _say("Behind its authoritarian rule, the government secretly captures Shadow-Bound individuals.")
	await _say("It drains their powers...")
	await _say("...and uses them to create powerful clones for human warfare.")
	_shake(3.0, 0.3)
	await _wait(0.4)

func _shot_rebellion() -> void:
	# Continues in the lab. No scene reset.
	var lab := world.get_meta("lab") as Dictionary
	var boy := world.get_meta("boy") as Node2D
	var tubes := lab["tubes"] as Array
	var captives := lab["captives"] as Array
	await _say("After uncovering the conspiracy, he rebels against the regime.")
	var alarm: ColorRect = Art.rect(world, Vector2.ZERO, Vector2(W, H), Color(1, 0, 0, 0)) as ColorRect
	var at := create_tween().set_loops()
	at.tween_property(alarm, "color:a", 0.18, 0.3)
	at.tween_property(alarm, "color:a", 0.0, 0.3)

	_anim(boy, "walk", 1.6)
	var run := create_tween()
	run.tween_property(boy, "position:x", 330.0, 2.6)
	# free each captive as he passes
	for i in 4:
		var tube := tubes[i] as ColorRect
		var cap := captives[i] as Node2D
		await _wait(0.55)
		_break_tube(tube)
		_shake(5.0, 0.3)
		Art.face(cap, false)
		Art.run_cycle(cap, 0.14)
		create_tween().tween_property(cap, "position:x", -80.0, 1.8)
		if i == 0:
			_say_now("He frees the captured Shadow-Bound...")
	await _join(run)
	_anim(boy, "idle")
	await _hold(1.2)
	await _say("...and destroys the secret laboratories.")
	for i in 5:
		_boom(Vector2(randf_range(120.0, 600.0), randf_range(120.0, 270.0)))
		await _wait(0.35)
	_flash(Color(1.0, 0.9, 0.7, 1.0), 1.2)
	await _fade_to(1.0, 1.0)

func _break_tube(glass: ColorRect) -> void:
	glass.visible = false
	_flash(Color(0.7, 1.0, 1.0, 0.5), 0.3)
	for i in 10:
		var sh: ColorRect = Art.rect(world, glass.position + Vector2(randf_range(0, 40), randf_range(20, 160)), Vector2(3, 3), Color(0.7, 1.0, 1.0, 0.9)) as ColorRect
		var tw := sh.create_tween().set_parallel(true)
		tw.tween_property(sh, "position:y", sh.position.y + randf_range(30.0, 90.0), 0.7)
		tw.tween_property(sh, "modulate:a", 0.0, 0.7)
		tw.chain().tween_callback(sh.queue_free)

func _boom(pos: Vector2) -> void:
	var e: Polygon2D = Art.ellipse(world, pos, Vector2(10, 10), Color(1.0, 0.6, 0.2, 0.9)) as Polygon2D
	var core: Polygon2D = Art.ellipse(world, pos, Vector2(6, 6), Color(1.0, 0.95, 0.8, 1.0)) as Polygon2D
	e.material = Art.additive()
	var tw := create_tween().set_parallel(true)
	tw.tween_property(e, "scale", Vector2(7, 7), 0.5)
	tw.tween_property(e, "modulate:a", 0.0, 0.5)
	tw.tween_property(core, "scale", Vector2(5, 5), 0.3)
	tw.tween_property(core, "modulate:a", 0.0, 0.3)
	tw.chain().tween_callback(e.queue_free)
	tw.chain().tween_callback(core.queue_free)
	_shake(8.0, 0.35)
	_flash(Color(1.0, 0.7, 0.3, 0.45), 0.3)

func _shot_title() -> void:
	_scene_start()
	_red_city(1.0)
	var boy := _boy(Vector2(380.0, GROUND), false)
	Art.add_aura(boy, 0.6)
	_anim(boy, "idle")
	await _fade_to(0.0, 1.2)
	await _title_card("SHADOW DELIVERY", 46, Color(0.9, 0.85, 1.0), 2.2)
	await _say("An ordinary delivery boy. A rebel against the regime.")
	await _fade_to(1.0, 1.0)
