extends Node2D
## Level controller: bounded shadow-form timer, cooldown, attacks, healing and HUD.
## Gameplay timings are exported in the Inspector; missing custom animations are optional.

signal shadow_form_started
signal shadow_form_ended
signal attack_performed(actor: Node2D)
signal healed(actor: Node2D, amount: float)
signal health_depleted
signal animation_hook_requested(actor: Node, animation_name: StringName)

const EFFECT_SCRIPT = preload("res://scripts/temporary_effect.gd")
const HEAL_FX_SCENE = preload("res://shadowbound_fx/scenes/HealFX.tscn")
const SHADOW_SWITCH_FX_SCENE = preload("res://shadowbound_fx/scenes/ShadowSwitchFX.tscn")

@export_group("Camera")
@export var camera_speed: float = 5.0

@export_group("Shadow form")
@export var transformation_duration: float = 6.0
@export var transformation_cooldown: float = 9.0
@export var shadow_follow_offset: Vector2 = Vector2(-30.0, -50.0)
@export var shadow_return_speed: float = 720.0
@export var maximum_shadow_distance: float = 360.0
@export var shadow_enter_sound: AudioStream
@export var shadow_return_sound: AudioStream

@export_group("Combat")
@export var attack_damage: float = 25.0
@export var attack_range: float = 120.0
@export var attack_cooldown: float = 0.75
@export var attack_sound: AudioStream

@export_group("Healing")
@export var max_health: float = 100.0
@export var starting_health: float = 100.0
@export var healing_amount: float = 30.0
@export var healing_cooldown: float = 8.0
@export var healing_sound: AudioStream

@export_group("Street lighting")
@export var lamps_block_shadow_transition: bool = true

var controlling_shadow: bool = false
var current_health: float = 100.0
var _transform_time_left: float = 0.0
var _transform_cooldown_left: float = 0.0
var _healing_cooldown_left: float = 0.0
var _attack_cooldown_left: float = 0.0
var _health_depleted_emitted: bool = false
var _sfx_player: AudioStreamPlayer
var _heal_fx: Node2D
var _shadow_switch_fx: Node2D
var _switching: bool = false
var _switch_target_shadow: bool = false
var _switch_message: String = ""

@onready var player: CharacterBody2D = $Player
@onready var shadow: CharacterBody2D = $shadow
@onready var camera: Camera2D = $Camera2D
@onready var hud: CanvasLayer = get_node_or_null("GameHUD") as CanvasLayer
@onready var city_backdrop: Node2D = get_node_or_null("CityBackdrop") as Node2D


func _ready() -> void:
	_ensure_action("switch", KEY_TAB)
	_ensure_action("switch_control", KEY_TAB)
	_ensure_action("shadow_attack", KEY_SPACE)
	_ensure_action("heal", KEY_H)

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.name = "GameplaySFX"
	if AudioServer.get_bus_index("SFX") >= 0:
		_sfx_player.bus = "SFX"
	else:
		_sfx_player.bus = "Master"
	add_child(_sfx_player)

	_heal_fx = HEAL_FX_SCENE.instantiate() as Node2D
	_heal_fx.name = "HealFX"
	add_child(_heal_fx)

	_shadow_switch_fx = SHADOW_SWITCH_FX_SCENE.instantiate() as Node2D
	_shadow_switch_fx.name = "ShadowSwitchFX"
	_shadow_switch_fx.connect("switched", Callable(self, "_on_shadow_switch_switched"))
	_shadow_switch_fx.connect("finished", Callable(self, "_on_shadow_switch_finished"))
	add_child(_shadow_switch_fx)

	current_health = clampf(starting_health, 0.0, max_health)
	shadow.global_position = player.global_position + shadow_follow_offset
	shadow.set_active(false)
	player.set_active(true)
	camera.global_position = player.global_position
	_update_hud()


func _physics_process(_delta: float) -> void:
	if _switching or not controlling_shadow or maximum_shadow_distance <= 0.0:
		return
	var offset := shadow.global_position - player.global_position
	if offset.length() > maximum_shadow_distance:
		shadow.global_position = player.global_position + offset.normalized() * maximum_shadow_distance


func _process(delta: float) -> void:
	_transform_cooldown_left = maxf(0.0, _transform_cooldown_left - delta)
	_healing_cooldown_left = maxf(0.0, _healing_cooldown_left - delta)
	_attack_cooldown_left = maxf(0.0, _attack_cooldown_left - delta)

	if not _switching:
		if controlling_shadow:
			_transform_time_left = maxf(0.0, _transform_time_left - delta)
			if _transform_time_left <= 0.0:
				_end_shadow_form("SHADOW LINK EXPIRED")
		else:
			var follow_target := player.global_position + shadow_follow_offset
			shadow.global_position = shadow.global_position.move_toward(
				follow_target, maxf(shadow_return_speed, 0.0) * delta
			)

	var player_sprite := player.get_node_or_null("Sprite2D") as AnimatedSprite2D
	var shadow_sprite := shadow.get_node_or_null("Sprite2D") as AnimatedSprite2D
	if not controlling_shadow and player_sprite != null and shadow_sprite != null:
		shadow_sprite.flip_h = player_sprite.flip_h

	var camera_target: Vector2 = shadow.global_position if controlling_shadow else player.global_position
	camera.global_position = camera.global_position.lerp(
		camera_target, clampf(camera_speed * delta, 0.0, 1.0)
	)
	_update_hud()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and (event as InputEventKey).echo:
		return
	if _switching:
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("switch") or event.is_action_pressed("switch_control"):
		if controlling_shadow:
			_end_shadow_form("RETURNING TO OPERATIVE")
		else:
			_try_start_shadow_form()
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("shadow_attack"):
		if controlling_shadow:
			_try_shadow_attack()
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("heal"):
		_try_heal()
		get_viewport().set_input_as_handled()


func _try_start_shadow_form() -> void:
	if _switching:
		return
	if _transform_cooldown_left > 0.0:
		_show_message("SHADOW LINK RECHARGING")
		return
	if current_health <= 0.0:
		_show_message("OPERATIVE UNAVAILABLE")
		return
	if lamps_block_shadow_transition and is_instance_valid(city_backdrop) and city_backdrop.has_method("is_shadow_restricted"):
		if bool(city_backdrop.call("is_shadow_restricted", player.global_position)):
			_show_message("SHADOW FORM BLOCKED IN LAMP LIGHT")
			return

	shadow.global_position = player.global_position + shadow_follow_offset
	_begin_shadow_switch(true, "SHADOW FORM")


func _end_shadow_form(message: String = "") -> void:
	if not controlling_shadow or _switching:
		return
	_begin_shadow_switch(false, message)


func _begin_shadow_switch(to_shadow: bool, message: String) -> void:
	if _switching or not is_instance_valid(_shadow_switch_fx):
		return
	var courier_sprite := player.get_node_or_null("Sprite2D") as AnimatedSprite2D
	var shadow_sprite := shadow.get_node_or_null("Sprite2D") as AnimatedSprite2D
	if courier_sprite == null or shadow_sprite == null:
		push_error("Shadow transformation needs Sprite2D on both Player and shadow.")
		return

	_switching = true
	_switch_target_shadow = to_shadow
	_switch_message = message
	player.set_active(false)
	shadow.set_active(false)
	_shadow_switch_fx.global_position = player.global_position.lerp(shadow.global_position, 0.5)
	if to_shadow:
		_shadow_switch_fx.call("to_shadow", courier_sprite, shadow_sprite)
	else:
		_shadow_switch_fx.call("to_courier", shadow_sprite, courier_sprite)


func _on_shadow_switch_switched() -> void:
	if not _switching:
		return
	if _switch_target_shadow:
		controlling_shadow = true
		_transform_time_left = maxf(transformation_duration, 0.1)
		_play_sound(shadow_enter_sound)
		shadow_form_started.emit()
		if is_instance_valid(hud) and hud.has_method("start_shadow_active"):
			hud.call("start_shadow_active", transformation_duration)
	else:
		controlling_shadow = false
		_transform_time_left = 0.0
		_play_sound(shadow_return_sound)
		shadow_form_ended.emit()


func _on_shadow_switch_finished() -> void:
	if not _switching:
		return
	if _switch_target_shadow:
		player.set_active(false)
		shadow.set_active(true)
	else:
		shadow.set_active(false)
		player.set_active(true)
		_transform_cooldown_left = maxf(transformation_cooldown, 0.0)
		if is_instance_valid(hud) and hud.has_method("start_shadow_cooldown"):
			hud.call("start_shadow_cooldown", transformation_cooldown)

	_switching = false
	if not _switch_message.is_empty():
		_show_message(_switch_message)
	_switch_message = ""


func _try_shadow_attack() -> void:
	if _attack_cooldown_left > 0.0:
		_show_message("ATTACK RECHARGING")
		return

	_attack_cooldown_left = maxf(attack_cooldown, 0.05)
	_play_sound(attack_sound)
	var shadow_sprite := shadow.get_node_or_null("Sprite2D") as AnimatedSprite2D
	var facing_left := shadow_sprite != null and shadow_sprite.flip_h
	var slash_position := shadow.global_position + Vector2(-30.0 if facing_left else 30.0, -40.0)

	var used_custom_animation := _play_optional_animation(shadow, &"attack")
	if not used_custom_animation:
		_spawn_effect("attack", slash_position)

	for target in get_tree().get_nodes_in_group("enemy"):
		if target is Node2D and is_instance_valid(target):
			var enemy := target as Node2D
			if shadow.global_position.distance_to(enemy.global_position) <= attack_range:
				if enemy.has_method("take_damage"):
					enemy.call("take_damage", attack_damage)

	attack_performed.emit(shadow)


func _try_heal() -> void:
	if _healing_cooldown_left > 0.0:
		_show_message("HEALING RECHARGING")
		return
	if current_health >= max_health:
		_show_message("INTEGRITY ALREADY FULL")
		return
	if current_health <= 0.0:
		_show_message("OPERATIVE UNAVAILABLE")
		return

	var restored := minf(max_health - current_health, healing_amount)
	current_health += restored
	_healing_cooldown_left = maxf(healing_cooldown, 0.0)
	_play_sound(healing_sound)

	var active_actor: Node2D = shadow if controlling_shadow else player
	var used_custom_animation := _play_optional_animation(active_actor, &"heal")
	if not used_custom_animation and is_instance_valid(_heal_fx):
		_heal_fx.global_position = active_actor.global_position
		_heal_fx.call("play", active_actor)
	if is_instance_valid(hud) and hud.has_method("start_heal_cooldown"):
		hud.call("start_heal_cooldown", healing_cooldown)

	healed.emit(active_actor, restored)
	_show_message("INTEGRITY RESTORED  +%d" % roundi(restored))


func take_damage(amount: float) -> void:
	if amount <= 0.0 or current_health <= 0.0:
		return
	current_health = maxf(0.0, current_health - amount)
	_spawn_effect("damage", player.global_position + Vector2(0.0, -35.0))
	_show_message("INTEGRITY DAMAGED  -%d" % roundi(amount))
	if current_health <= 0.0:
		_health_depleted_emitted = true
		if controlling_shadow:
			_end_shadow_form("SHADOW LINK LOST")
		health_depleted.emit()


func _play_optional_animation(actor: Node, animation_name: StringName) -> bool:
	# This signal is a stable connection point for future custom animation logic.
	animation_hook_requested.emit(actor, animation_name)

	if actor.has_method("play_optional_animation"):
		if bool(actor.call("play_optional_animation", animation_name)):
			return true

	var animation_player := actor.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if animation_player != null and animation_player.has_animation(animation_name):
		animation_player.play(animation_name)
		return true

	var sprite := actor.get_node_or_null("Sprite2D") as AnimatedSprite2D
	if sprite != null and sprite.sprite_frames != null and sprite.sprite_frames.has_animation(animation_name):
		var is_one_shot := animation_name in [&"attack", &"heal", &"enter_shadow", &"return_from_shadow"]
		var frame_count := sprite.sprite_frames.get_frame_count(animation_name)
		# A single idle frame is not a real attack/heal animation. Let the
		# short non-placeholder visual effect play until authored frames exist.
		if is_one_shot and frame_count < 2:
			return false
		sprite.play(animation_name)
		return true
	return false


func _spawn_effect(effect_type: String, world_position: Vector2) -> void:
	var effect := EFFECT_SCRIPT.new() as Node2D
	effect.set("effect_type", effect_type)
	add_child(effect)
	effect.global_position = world_position


func _play_sound(stream: AudioStream) -> void:
	# Audio is optional; missing sound files do not block gameplay.
	if stream == null or not is_instance_valid(_sfx_player):
		return
	_sfx_player.stream = stream
	_sfx_player.play()


func _show_message(message: String) -> void:
	if is_instance_valid(hud) and hud.has_method("show_message"):
		hud.call("show_message", message)


func _update_hud() -> void:
	if not is_instance_valid(hud) or not hud.has_method("update_state"):
		return
	hud.call("update_state", current_health, max_health)


func _ensure_action(action: StringName, physical_key: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for existing_event in InputMap.action_get_events(action):
		if existing_event is InputEventKey:
			var key_event := existing_event as InputEventKey
			if key_event.physical_keycode == physical_key:
				return
	var event := InputEventKey.new()
	event.physical_keycode = physical_key
	InputMap.action_add_event(action, event)
