extends Control
## Options screen: master / music / sound-effect volume + fullscreen. Esc closes.

signal closed

@onready var _panel: Control = $PanelRoot
@onready var _master = $PanelRoot/MasterSlider
@onready var _music = $PanelRoot/MusicSlider
@onready var _sfx = $PanelRoot/SfxSlider
@onready var _full = $PanelRoot/FullscreenToggle
@onready var _back: TextureButton = $PanelRoot/BackButton
@onready var _tick: AudioStreamPlayer = $Tick

var _rest := Vector2.ZERO
var _tw: Tween


func _ready() -> void:
	visible = false
	modulate.a = 0.0
	_rest = _panel.position
	_master.value = GameSettings.master
	_music.value = GameSettings.music
	_sfx.value = GameSettings.sfx
	_full.on = GameSettings.fullscreen
	_master.value_changed.connect(_on_master)
	_music.value_changed.connect(_on_music)
	_sfx.value_changed.connect(_on_sfx)
	_full.changed.connect(_on_full)
	for s in [_master, _music, _sfx]:
		s.released.connect(_play_tick)
	_back.pressed.connect(close)


func open() -> void:
	if visible:
		return
	visible = true
	_panel.position = _rest + Vector2(0, 14)
	if _tw and _tw.is_valid():
		_tw.kill()
	_tw = create_tween().set_parallel(true)
	_tw.tween_property(self, "modulate:a", 1.0, 0.22)
	_tw.tween_property(_panel, "position", _rest, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_master.grab_focus()


func close() -> void:
	if not visible:
		return
	GameSettings.save_settings()
	if _tw and _tw.is_valid():
		_tw.kill()
	_tw = create_tween()
	_tw.tween_property(self, "modulate:a", 0.0, 0.18)
	_tw.tween_callback(_finish_close)


func _finish_close() -> void:
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _on_master(v: float) -> void:
	GameSettings.master = v
	GameSettings.apply_all()


func _on_music(v: float) -> void:
	GameSettings.music = v
	GameSettings.apply_all()


func _on_sfx(v: float) -> void:
	GameSettings.sfx = v
	GameSettings.apply_all()


func _on_full(on: bool) -> void:
	GameSettings.fullscreen = on
	GameSettings.apply_all()


func _play_tick() -> void:
	_tick.play()
