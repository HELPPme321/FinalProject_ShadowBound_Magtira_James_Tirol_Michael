extends Control
## Shadowbound main menu controller: transitions, audio, button wiring.

const GAME_SCENE := "res://cutscene/cutscene.tscn"   # <- point this at your first scene

@onready var _play = $UILayer/Menu/Buttons/PlayButton
@onready var _options = $UILayer/Menu/Buttons/OptionsButton
@onready var _quit = $UILayer/Menu/Buttons/QuitButton
@onready var _menu: Control = $UILayer/Menu
@onready var _logo_glow: TextureRect = $UILayer/Menu/LogoGlow
@onready var _panel = $OptionsLayer/OptionsPanel
@onready var _fade: ColorRect = $FadeLayer/Fade
@onready var _flash = $FXLayer/Flash
@onready var _thunder: AudioStreamPlayer = $Audio/Thunder
@onready var _hover_snd: AudioStreamPlayer = $Audio/Hover
@onready var _click_snd: AudioStreamPlayer = $Audio/Click

var _buttons: Array = []
var _busy := false
var _armed := false
var _t := 0.0


func _ready() -> void:
	_buttons = [_play, _options, _quit]
	_fade.color = Color(0, 0, 0, 1)
	create_tween().tween_property(_fade, "color:a", 0.0, 1.1)
	_play.pressed.connect(_on_play)
	_options.pressed.connect(_on_options)
	_quit.pressed.connect(_on_quit)
	for b in _buttons:
		b.highlighted.connect(_on_highlight)
		b.button_down.connect(_on_click)
	_flash.strike.connect(_on_strike)
	_panel.closed.connect(_on_options_closed)
	_load_menu_music()
	for p in [$Audio/Rain, $Audio/City, $Audio/Music]:
		p.finished.connect(p.play)
		p.play()
	_play.grab_focus.call_deferred()
	get_tree().create_timer(0.4).timeout.connect(_arm)


func _arm() -> void:
	_armed = true


func _process(delta: float) -> void:
	_t += delta
	_logo_glow.modulate.a = 0.38 + 0.17 * sin(_t * 1.7)


func _set_buttons_enabled(enabled: bool) -> void:
	for b in _buttons:
		b.disabled = not enabled
		b.focus_mode = Control.FOCUS_ALL if enabled else Control.FOCUS_NONE


func _on_highlight() -> void:
	if _armed:
		_hover_snd.play()


func _on_click() -> void:
	_click_snd.play()


func _on_strike(delay: float) -> void:
	get_tree().create_timer(delay).timeout.connect(_thunder.play)


func _on_play() -> void:
	if _busy:
		return
	_busy = true
	_set_buttons_enabled(false)
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.8)
	tw.tween_callback(_start_game)


func _start_game() -> void:
	if ResourceLoader.exists(GAME_SCENE):
		get_tree().change_scene_to_file(GAME_SCENE)
		return
	push_warning("Create %s to start the game." % GAME_SCENE)
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 0.0, 0.6)
	tw.tween_callback(_unlock)


func _unlock() -> void:
	_busy = false
	_set_buttons_enabled(true)
	_play.grab_focus()


func _on_options() -> void:
	if _busy:
		return
	_busy = true
	_set_buttons_enabled(false)
	create_tween().tween_property(_menu, "modulate:a", 0.0, 0.2)
	_panel.open()


func _on_options_closed() -> void:
	_busy = false
	_set_buttons_enabled(true)
	create_tween().tween_property(_menu, "modulate:a", 1.0, 0.25)
	_options.grab_focus()


func _on_quit() -> void:
	if _busy:
		return
	_busy = true
	_set_buttons_enabled(false)
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.6)
	tw.tween_callback(get_tree().quit)



func _load_menu_music() -> void:
	var track_bytes := PackedByteArray()
	for part_index in range(1, 5):
		var part_path := "res://shadowbound_menu/assets/audio/leberch-dark.part%d.bin" % part_index
		if not FileAccess.file_exists(part_path):
			push_warning("Leberch Dark menu music part missing: " + part_path)
			return
		track_bytes.append_array(FileAccess.get_file_as_bytes(part_path))
	if track_bytes.is_empty():
		return
	var track := AudioStreamMP3.new()
	track.data = track_bytes
	$Audio/Music.stream = track
