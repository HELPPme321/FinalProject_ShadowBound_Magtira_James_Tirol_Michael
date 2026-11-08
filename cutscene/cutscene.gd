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

var camera_rig: Node2D
var world: Node2D
var caption: Label
var chapter_label: Label
var fade: ColorRect
var flash: ColorRect
var dim: ColorRect
var title_layer: CanvasLayer
var _typing: Tween
var _hold_tween: Tween
var _holding := false
var _done := false
var _narration_player: AudioStreamPlayer
var _rain_player: AudioStreamPlayer
var _city_player: AudioStreamPlayer
var _impact_player: AudioStreamPlayer
var _drone_player: AudioStreamPlayer
var _drone_playback: AudioStreamGeneratorPlayback
var _drone_phase := 0.0
var _drone_phase_b := 0.0
var _narration_lines: Dictionary = {}

func _ready() -> void:
	camera_rig = Node2D.new()
	camera_rig.name = "CinematicCamera"
	add_child(camera_rig)
	world = Node2D.new()
	world.name = "WorldArt"
	world.scale = Vector2(2.0, 2.0) # 640x360 artwork, scaled for the 1280x720 viewport.
	camera_rig.add_child(world)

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
	caption.add_theme_font_size_override("font_size", 14)
	caption.add_theme_color_override("font_color", Color("#edf2fa"))
	caption.add_theme_color_override("font_outline_color", Color("#05070d"))
	caption.add_theme_constant_override("outline_size", 3)
	ui.add_child(caption)
	var hint := Label.new()
	hint.text = "SPACE: next    ESC: skip"
	hint.position = Vector2(W - 190, 8)
	hint.add_theme_font_size_override("font_size", 10)
	hint.modulate = Color(1, 1, 1, 0.45)
	ui.add_child(hint)
	chapter_label = Label.new()
	chapter_label.name = "ChapterLabel"
	chapter_label.position = Vector2(24, 8)
	chapter_label.size = Vector2(W - 220, 18)
	chapter_label.add_theme_font_size_override("font_size", 9)
	chapter_label.add_theme_color_override("font_color", Color("#a8b8cf"))
	chapter_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	chapter_label.add_theme_constant_override("outline_size", 2)
	chapter_label.modulate.a = 0.0
	ui.add_child(chapter_label)

	title_layer = CanvasLayer.new()
	title_layer.layer = 12
	title_layer.scale = Vector2(2.0, 2.0)
	add_child(title_layer)

	var top := CanvasLayer.new()
	top.layer = 20
	top.scale = Vector2(2.0, 2.0)
	add_child(top)
	fade = Art.rect(top, Vector2.ZERO, Vector2(W, H), Color(0, 0, 0, 1))
	_setup_cutscene_audio()
	_load_narration_manifest()

	call_deferred("_play")

func _play() -> void:
	_start_atmosphere()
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
	for audio_player in [_narration_player, _rain_player, _city_player, _impact_player, _drone_player]:
		if is_instance_valid(audio_player):
			audio_player.stop()
	# Resolve the autoload at runtime instead of using a compile-time singleton
	# identifier. This also works if the editor has not refreshed its autoload
	# global cache after a branch switch.
	var transition_manager: Node = get_node_or_null("/root/SceneTransition")
	if is_instance_valid(transition_manager) and transition_manager.has_method("transition_to_scene"):
		await transition_manager.call("transition_to_scene", NEXT_SCENE)
		return

	# Safe fallback for projects where the SceneTransition autoload is not
	# configured: keep the cutscene's own fade, then load the gameplay scene.
	push_warning("SceneTransition autoload is unavailable; using the cutscene fade fallback.")
	await _fade_to(1.0, 0.5)
	var change_error: Error = get_tree().change_scene_to_file(NEXT_SCENE)
	if change_error != OK:
		push_error("Cutscene could not load the next scene: " + NEXT_SCENE)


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



func _setup_cutscene_audio() -> void:
	_narration_player = _make_audio_player("Narration", "Master")
	_rain_player = _make_audio_player("CutsceneRain", "Ambience")
	_city_player = _make_audio_player("CutsceneCity", "Ambience")
	_impact_player = _make_audio_player("CinematicImpact", "SFX")
	_drone_player = _make_audio_player("CinematicDrone", "Ambience")
	var drone_stream := AudioStreamGenerator.new()
	drone_stream.mix_rate = 22050.0
	drone_stream.buffer_length = 0.4
	_drone_player.stream = drone_stream
	_drone_player.volume_db = -24.0

	_rain_player.stream = load("res://shadowbound_menu/assets/audio/rain_loop.wav") as AudioStream
	_city_player.stream = load("res://shadowbound_menu/assets/audio/city_loop.wav") as AudioStream
	_impact_player.stream = load("res://shadowbound_menu/assets/audio/thunder.wav") as AudioStream
	_impact_player.volume_db = -17.0
	_rain_player.volume_db = -31.0
	_city_player.volume_db = -39.0


func _make_audio_player(node_name: String, bus_name: String) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = node_name
	if AudioServer.get_bus_index(bus_name) >= 0:
		player.bus = bus_name
	else:
		player.bus = "Master"
	add_child(player)
	return player


func _load_narration_manifest() -> void:
	var manifest_path := "res://cutscene/narration/narration_lines.json"
	if not FileAccess.file_exists(manifest_path):
		push_warning("Narration manifest missing; the cutscene will use timed subtitles.")
		return
	var manifest_text := FileAccess.get_file_as_string(manifest_path)
	var parsed: Variant = JSON.parse_string(manifest_text)
	if not (parsed is Dictionary):
		push_warning("Narration manifest is invalid; the cutscene will use timed subtitles.")
		return
	for section in parsed.get("sections", []):
		for line in section.get("lines", []):
			_narration_lines[str(line.get("caption", ""))] = line


func _start_atmosphere() -> void:
	for player in [_rain_player, _city_player]:
		if is_instance_valid(player) and player.stream != null:
			player.finished.connect(_restart_ambience.bind(player))
			player.play()
	if is_instance_valid(_drone_player):
		_drone_player.play()
		_drone_playback = _drone_player.get_stream_playback() as AudioStreamGeneratorPlayback


func _restart_ambience(player: AudioStreamPlayer) -> void:
	if not _done and is_instance_valid(player) and player.stream != null:
		player.play()


func _play_impact() -> void:
	if is_instance_valid(_impact_player) and _impact_player.stream != null:
		_impact_player.stop()
		_impact_player.play()


func _fade_ambience(rain_db: float, city_db: float, duration: float) -> void:
	var tw := create_tween().set_parallel(true)
	if is_instance_valid(_rain_player):
		tw.tween_property(_rain_player, "volume_db", rain_db, duration).set_trans(Tween.TRANS_SINE)
	if is_instance_valid(_city_player):
		tw.tween_property(_city_player, "volume_db", city_db, duration).set_trans(Tween.TRANS_SINE)
	if is_instance_valid(_drone_player):
		var drone_db := -55.0 if minf(rain_db, city_db) <= -45.0 else -24.0
		tw.tween_property(_drone_player, "volume_db", drone_db, duration).set_trans(Tween.TRANS_SINE)


func _process(_delta: float) -> void:
	# Procedural low drone: two quiet, slowly beating sine layers. No extra
	# audio download is required, and the ambience bus fades it around the reveal.
	if not is_instance_valid(_drone_playback):
		return
	var available := _drone_playback.get_frames_available()
	if available <= 0:
		return
	var buffer := PackedVector2Array()
	buffer.resize(available)
	var rate := 22050.0
	for i in range(available):
		var sample := sin(_drone_phase) * 0.58 + sin(_drone_phase_b) * 0.24
		var value := sample * 0.075
		buffer[i] = Vector2(value, value)
		_drone_phase = fposmod(_drone_phase + TAU * 42.0 / rate, TAU)
		_drone_phase_b = fposmod(_drone_phase_b + TAU * 56.5 / rate, TAU)
	_drone_playback.push_buffer(buffer)


func _chapter(text: String) -> void:
	if not is_instance_valid(chapter_label):
		return
	chapter_label.text = text
	chapter_label.modulate.a = 0.0
	chapter_label.position.x = 12.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(chapter_label, "modulate:a", 0.92, 0.45).set_trans(Tween.TRANS_SINE)
	tw.tween_property(chapter_label, "position:x", 24.0, 0.45).set_trans(Tween.TRANS_SINE)


func _camera_reset() -> void:
	if is_instance_valid(camera_rig):
		camera_rig.position = Vector2.ZERO
		camera_rig.scale = Vector2.ONE


func _camera_push(factor: float, duration: float) -> void:
	if not is_instance_valid(camera_rig):
		return
	var safe_factor := clampf(factor, 0.94, 1.15)
	var center := Vector2(W, H) # actual 1280x720 viewport center
	var target_position := center - center * safe_factor
	var tw := create_tween().set_parallel(true)
	tw.tween_property(camera_rig, "scale", Vector2.ONE * safe_factor, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(camera_rig, "position", target_position, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _title_card_show(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.position = Vector2(0, 110)
	label.size = Vector2(W, 80)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 10)
	label.pivot_offset = Vector2(W / 2.0, 40)
	label.modulate.a = 0.0
	label.scale = Vector2(1.35, 1.35)
	title_layer.add_child(label)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(label, "modulate:a", 1.0, 0.45).set_trans(Tween.TRANS_SINE)
	tw.tween_property(label, "scale", Vector2.ONE, 0.65).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return label


func _title_card_hide(label: Label, hold_time: float) -> void:
	if not is_instance_valid(label):
		return
	await _wait(hold_time)
	var tw := create_tween()
	tw.tween_property(label, "modulate:a", 0.0, 0.6)
	await tw.finished
	label.queue_free()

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
	caption.modulate.a = 0.0
	var cue: Dictionary = _narration_lines.get(text, {})
	var line_id := str(cue.get("id", ""))
	var pause_seconds := float(cue.get("pause_seconds", 1.0))
	var line_path := "res://cutscene/narration/audio/lines/%s.wav" % line_id
	var narration_stream: AudioStream = null
	if not line_id.is_empty() and FileAccess.file_exists(line_path):
		narration_stream = ResourceLoader.load(line_path) as AudioStream

	var fade_in := create_tween()
	fade_in.tween_property(caption, "modulate:a", 1.0, 0.16)
	if narration_stream != null and is_instance_valid(_narration_player):
		_narration_player.stream = narration_stream
		_narration_player.play()
		var speech_duration := maxf(narration_stream.get_length(), 0.5)
		var reveal_duration := clampf(speech_duration * 0.68, 0.5, 3.6)
		_typing = create_tween()
		_typing.tween_property(caption, "visible_ratio", 1.0, reveal_duration)
		await _typing.finished
		await _narration_player.finished
		await _hold(pause_seconds)
	else:
		# The ZIP contains the Kokoro generator, not the rendered WAVs. This
		# fallback keeps subtitle pacing usable until those cue files are generated.
		var word_count := maxi(text.split(" ", false).size(), 1)
		var read_duration := maxf(1.8, float(word_count) / 2.65)
		var reveal_duration := clampf(read_duration * 0.72, 0.6, 3.2)
		_typing = create_tween()
		_typing.tween_property(caption, "visible_ratio", 1.0, reveal_duration)
		await _typing.finished
		await _hold(maxf(0.0, read_duration - reveal_duration) + pause_seconds)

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
	_camera_reset()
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
	var label := _title_card_show(text, size, color)
	await _title_card_hide(label, hold_time)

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
	_chapter("01  /  THE COURIER")
	_camera_push(1.025, 7.0)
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
	await _say("But this story begins with an ordinary young man.")
	var boy := _boy(Vector2(210.0, GROUND), true)
	boy.modulate.a = 0.0
	var appear := create_tween()
	appear.tween_property(boy, "modulate:a", 1.0, 1.2)
	await _say("A delivery boy.")
	_anim(boy, "walk")
	var walk := create_tween()
	walk.tween_property(boy, "position:x", 520.0, 3.2)
	await _join(walk)
	_anim(boy, "idle")
	await _fade_to(1.0, 0.8)

func _shot_street() -> void:
	_scene_start()
	_chapter("01  /  THE COURIER")
	_camera_push(1.035, 7.5)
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
	await _say("Every night, he takes to the streets, carrying parcels through a city that has forgotten what freedom feels like.")
	await _join(w)
	_anim(boy, "idle")
	await _say("Until one night...")
	await _say("Everything changes.")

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
	await _say("Two criminals steal his delivery and disappear into a dark alley.")
	_face(boy, true)
	_anim(boy, "walk", 1.8)
	var chase := create_tween()
	chase.tween_property(boy, "position:x", 760.0, 2.6)
	await _say("Determined to recover the package, he follows them.")
	await _say("But he doesn't realize...")
	await _say("He's walking straight into a trap.")
	await _fade_to(1.0, 0.7)

func _shot_alley() -> void:
	_scene_start()
	_chapter("02  /  THE AMBUSH")
	_camera_push(1.075, 4.5)
	_fade_ambience(-34.0, -42.0, 1.0)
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
	# The chase resolves into the ambush; the narration cue is already on the street shot.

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
	await _say("Out of the darkness, a group of thugs surrounds him.")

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
	await _say("He tries to fight back.")
	await _say("But he's outnumbered.")
	await _say("And with every passing moment, his strength begins to fade.")
	await _say("Then...")
	_fade_ambience(-55.0, -55.0, 1.8)
	if hits.is_running():
		hits.kill()
	create_tween().tween_property(boy.get_node("Sprite"), "self_modulate", Color(0.6, 0.6, 0.7), 0.6)
	_silence()
	await _say("Something awakens.")
	_fade_ambience(-48.0, -48.0, 1.4)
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
	_chapter("03  /  THE AWAKENING")
	_camera_push(1.12, 3.2)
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
	await _say("His shadow begins to move.")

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
	await _say("It rises...")
	var rise := create_tween().set_parallel(true)
	rise.tween_property(sh, "scale:y", 2.0, 1.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	rise.tween_method(func(v: float) -> void: smat.set_shader_parameter("tint", Color(0.35 * v, 0.1 * v, 0.9 * v, 0.9)), 0.0, 1.0, 1.4)
	await _join(rise)
	await _say("And merges with his body.")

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
	await _say("An unknown force surges through him.")
	for att in attackers:
		var a2 := att as Node2D
		var push := signf(a2.position.x - boy.position.x)
		create_tween().tween_property(a2, "position:x", a2.position.x + push * 90.0, 0.5).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_dim_to(0.15, 0.8)
	# Blocked strikes now land under the narration instead of before it.
	var strikes := create_tween()
	for i in 4:
		strikes.tween_callback(_strike.bind(boy, attackers[i] as Node2D))
		strikes.tween_interval(0.9)
	await _say("His instincts take over. Every attack is blocked. A power he never knew existed has finally awakened.")
	await _say("He is no longer an ordinary human.")
	await _say("He has become...")
	var bound_title := _title_card_show("SHADOW-BOUND", 44, Color(0.78, 0.55, 1.0))
	_play_impact()
	_title_card_hide(bound_title, 3.0)
	await _say("A SHADOW-BOUND.")
	await _say("The thugs stand frozen in fear.")
	await _say("And then...")
	for att in attackers:
		var a3 := att as Node2D
		var away := signf(a3.position.x - boy.position.x)
		Art.face(a3, away > 0.0)
		Art.run_cycle(a3, 0.14)
		create_tween().tween_property(a3, "position:x", boy.position.x + away * 520.0, 1.5)
	await _say("They run.")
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
	_chapter("04  /  THE BLOOD-RED SKY")
	_camera_push(1.055, 6.0)
	_fade_ambience(-31.0, -37.0, 1.5)
	var red := _red_city(0.0)
	var boy := _boy(Vector2(230.0, GROUND), true)
	Art.add_aura(boy, 0.5)
	await _fade_to(0.0, 0.8)
	await _say("But this awakening comes at a price.")
	await _say("Above the city, the sky turns blood-red.")
	_play_impact()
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
	await _say("A warning.")
	await _say("A sign that a Shadow-Bound has emerged.")
	await _say("And somewhere in the shadows of the government...")
	await _say("They have detected him.")
	await _say("Now, he is being hunted.")
	await _fade_to(1.0, 0.8)

func _shot_government() -> void:
	_scene_start()
	_chapter("05  /  THE GOVERNMENT'S SECRET")
	_camera_push(1.035, 4.5)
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
	await _say("For years, the government has been hiding the truth.")
	await _say("Shadow-Bound individuals are captured.")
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
	_chapter("05  /  THE GOVERNMENT'S SECRET")
	_camera_push(1.045, 6.0)
	var lab := _build_lab()
	world.set_meta("lab", lab)
	var boy := _boy(Vector2(70.0, GROUND), true)
	Art.add_aura(boy, 0.5)
	world.set_meta("boy", boy)
	await _fade_to(0.0, 0.8)
	await _say("Their powers are extracted.")
	await _say("And their abilities are used to create powerful clones... weapons designed for human warfare.")
	await _say("People are disappearing.")
	await _say("Experiments are taking place in secret laboratories.")
	await _say("And the government will do anything to protect its greatest secret.")
	_shake(3.0, 0.3)
	await _wait(0.4)

func _shot_rebellion() -> void:
	# Continues in the lab. No scene reset.
	_chapter("06  /  THE REBELLION")
	_camera_push(1.015, 5.0)
	_fade_ambience(-29.0, -34.0, 1.5)
	var lab := world.get_meta("lab") as Dictionary
	var boy := world.get_meta("boy") as Node2D
	var tubes := lab["tubes"] as Array
	var captives := lab["captives"] as Array
	await _say("But the young courier discovers the truth.")
	await _say("And he refuses to become another prisoner of the regime.")
	var alarm: ColorRect = Art.rect(world, Vector2.ZERO, Vector2(W, H), Color(1, 0, 0, 0)) as ColorRect
	var at := create_tween().set_loops()
	at.tween_property(alarm, "color:a", 0.18, 0.3)
	at.tween_property(alarm, "color:a", 0.0, 0.3)

	await _say("What began as an ordinary delivery...")
	_anim(boy, "walk", 1.6)
	var run := create_tween()
	run.tween_property(boy, "position:x", 330.0, 2.6)
	await _say("Has become a fight against an entire government.")
	await _say("He will rescue those who were captured.")
	# Free each captive on the promise to rescue them.
	for i in 4:
		var tube := tubes[i] as ColorRect
		var cap := captives[i] as Node2D
		await _wait(0.55)
		_break_tube(tube)
		_shake(5.0, 0.3)
		Art.face(cap, false)
		Art.run_cycle(cap, 0.14)
		create_tween().tween_property(cap, "position:x", -80.0, 1.8)
	await _join(run)
	_anim(boy, "idle")
	await _say("He will destroy the laboratories.")
	await _say("And he will expose the truth buried beneath the city's darkness.")
	await _say("Because this time...")
	await _say("The shadows will not serve the government.")
	await _say("They will rise against it.")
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
	_chapter("07  /  FINAL TITLE REVEAL")
	_camera_push(1.06, 5.0)
	_red_city(1.0)
	var boy := _boy(Vector2(380.0, GROUND), false)
	Art.add_aura(boy, 0.6)
	_anim(boy, "idle")
	await _fade_to(0.0, 1.2)
	await _say("One young man.")
	await _say("One awakened power.")
	await _say("One government hiding the truth.")
	await _say("This is not just a story about survival.")
	await _say("This...")
	var final_title := _title_card_show("SHADOW DELIVERY", 46, Color(0.9, 0.85, 1.0))
	_play_impact()
	_title_card_hide(final_title, 4.0)
	await _say("IS SHADOW DELIVERY.")
	await _fade_to(1.0, 1.0)
