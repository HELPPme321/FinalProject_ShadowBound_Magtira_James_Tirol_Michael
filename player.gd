extends CharacterBody2D
## Grounded Player controller for SHADOW DELIVERY (Level 1) using noir_hero_template:
## - Modular State Machine: Idle, Run, Jump, Fall, Land, Dash (scripts/states/*)
## - Decoupled Input Buffer: PlayerInputBuffer (scripts/input/player_input_buffer.gd)
## - Level 1 Abilities:
##     1. Shadow Aura: Block & Parry (Right Click / Q) — first 0.24s is Perfect Parry window
##     2. 3-Hit Attack Combo (Left Mouse Click) — combo_1 -> combo_2 -> combo_3
##     3. Dash with i-frames (Shift) — ground & air dash, cancels block/combo
## - Authentic noir_hero_template 128x128 sprite sheets only (missing hurt/death not faked).

signal jumped
signal landed(impact_speed: float)
signal dashed(direction: float, is_air_dash: bool)
signal afterimage_requested(tex: Texture2D, world_pos: Vector2, flip_h: bool, sprite_scale_vec: Vector2, offset_vec: Vector2)
signal dropped_through_platform
signal death_animation_finished
signal block_started
signal block_ended
signal block_impact(attacker: Node2D, reduced_damage: float)
signal parry_succeeded(attacker: Node2D, world_pos: Vector2)
signal combo_strike_executed(combo_step: int, hit_center: Vector2, hit_range: float, damage: float, facing: float)
signal heal_requested(heal_amount: float, cooldown_duration: float)
signal heal_blocked(reason: StringName)
signal shadow_form_entered
signal shadow_form_exited(was_burnout: bool, cooldown_applied: float)
signal shadow_burnout_triggered(world_pos: Vector2, alert_radius: float)
signal shadow_activation_blocked(reason: StringName)
signal shadow_strike_executed(attacker_pos: Vector2, facing_dir: float, reach: float, is_shadow_form: bool)

const DEFAULT_CONFIG_PATH := "res://resources/movement_config.tres"
const NOIR_SPRITE_DIR := "res://sprites/noir_hero_template"
const NOIR_VFX_DIR := "res://sprites/noir_hero_template/combo_and_spawn_256"
const HEAL_FX_SCENE_PATH := "res://shadowbound_fx/scenes/HealFX.tscn"
const SHADOW_SWITCH_FX_SCENE_PATH := "res://shadowbound_fx/scenes/ShadowSwitchFX.tscn"
const LAYER_SHADOW_GRATES: int = 64 # Layer 7: Chain-link fences, iron bars & vents (blocks Human, Shadow ignores)
const CELL_SIZE := 128
const VFX_CELL_SIZE := 256
# In noir_hero_template 128x128 sheets, center is (64, 64) and feet sit at (64, 80) -> +16px below center
const FEET_OFFSET_Y := -16.0
const CHAR_PIXEL_HEIGHT := 32.0
const CHAR_PIXEL_RADIUS := 4.5

@export var config: MovementConfig
@export var sprite_scale: float = 2.0

@export_group("Health & Capped Healing (H Key)")
@export var max_health: int = 100
@export var heal_amount: int = 30
@export var heal_cooldown: float = 8.0
@export var max_heal_charges: int = 3

@export_group("Shadow Form & Burnout")
@export var shadow_form_enabled: bool = true
@export var max_shadow_duration: float = 6.0
@export var early_return_base_cd: float = 2.0
@export var early_return_time_scale: float = 0.75
@export var early_return_min_cd: float = 2.5
@export var early_return_max_cd: float = 6.5
@export var burnout_cooldown: float = 9.0
@export var burnout_alert_radius: float = 300.0
@export var burnout_stagger_duration: float = 0.6
@export var light_drain_multiplier: float = 3.0
@export var shadow_strike_cooldown: float = 0.75
@export var shadow_strike_reach: float = 120.0

@export_group("Attack Combo")
@export var combo_reset_time: float = 0.4
@export var attack_buffer_time: float = 0.15
@export var attack1_sound: AudioStream
@export var attack2_sound: AudioStream
@export var attack3_sound: AudioStream
@export var critic_attack_sound: AudioStream
@export var critic_attack2_sound: AudioStream

@export_group("Crit Settings & Feedback")
@export_range(0.0, 1.0) var crit_chance: float = 0.15
@export var crit_damage_multiplier: float = 1.0
@export var enable_crit_effects: bool = true
@export var crit_hit_stop: float = 0.05
@export var crit_camera_shake: float = 0.35
@export var crit_flash_color: Color = Color(2.5, 2.3, 1.4, 1.0)

@export_group("Player Audio")
@export var dash_sound: AudioStream = null
@export var run_loop_sound: AudioStream = null
@export var jump_sounds: Array[AudioStream] = []
@export var jump_moan_sound: AudioStream = null
@export var hurt_sounds: Array[AudioStream] = []
@export var land_sound: AudioStream = null
@export var death_sound: AudioStream = null
@export var jump_sound: AudioStream = null
@export var hurt_sound: AudioStream = null

@export_group("Player Audio Settings")
@export var hurt_volume_db: float = -3.0
@export var jump_volume_db: float = -6.0
@export var moan_volume_db: float = -6.0
@export var dash_volume_db: float = -4.0
@export var run_loop_volume_db: float = -8.0
@export var land_volume_db: float = -6.0
@export var moan_chance: float = 0.3
@export var run_speed_threshold: float = 40.0

@export_group("Future Sound Hooks")
@export var hit_thug_sound: AudioStream
@export var hit_boss_sound: AudioStream
@export var block_sound: AudioStream
@export var parry_sound: AudioStream
@export var heal_sound: AudioStream

@export_group("Legacy Overrides (Synced with MovementConfig)")
@export var walk_speed: float = 210.0
@export var run_speed: float = 330.0
@export var jump_velocity: float = -520.0
@export var gravity: float = 1020.0
@export var acceleration: float = 2800.0
@export var deceleration: float = 3400.0

var fsm: PlayerStateMachine
var input_buffer: PlayerInputBuffer

var is_active: bool = true
var is_dead: bool = false
var _facing: float = 1.0
var _active_arrow: Polygon2D
var _ground_shadow: Polygon2D
var _blend_sprite: AnimatedSprite2D
var _slash_vfx_sprite: AnimatedSprite2D
var _heal_fx: Node2D
var _heal_cooldown_timer: float = 0.0
var current_heal_charges: int = 3
var current_health: int = 100

var _target_anim: StringName = &"idle"
var _target_anim_speed: float = 1.0
var _motion_animation: StringName = &"idle"
var _one_shot_animation_active: bool = false
var _one_shot_animation_name: StringName = &""

var _coyote_timer: float = 0.0
var _dash_cooldown_timer: float = 0.0
var _invincibility_timer: float = 0.0
var _air_dashes_left: int = 1
var _is_dashing: bool = false
var _next_jump_boost_x: float = 0.0
var _pre_land_vy: float = 0.0
var _drop_through_timer: float = 0.0

# Shadow Aura Block & Parry state
var _is_blocking: bool = false
var _parry_window_timer: float = 0.0
var _block_cooldown_timer: float = 0.0
var _parry_flash_timer: float = 0.0
var _aura_alpha: float = 0.0
var _aura_time: float = 0.0

# 3-Hit Left-Click Attack Combo state
var combo_index: int = 0
var combo_step: int = 0
var combo_window_timer: float = 0.0
var attack_cooldown_timer: float = 0.0
var _combo_queued: bool = false
var last_combo_lunge_vx: float = 0.0
var is_attacking: bool = false
var _attack_buffer_timer: float = 0.0
var _combo_reset_timer: float = 0.0
var _combo_step: int = 0
var _combo_active_timer: float = 0.0
var _combo_hit_emitted: bool = false
var _combo_lunge_vx: float = 0.0
var _hit_targets_this_swing: Array = []
var _was_on_floor: bool = false

var _visual_scale: Vector2 = Vector2.ONE
var _shadow_stretch: Vector2 = Vector2.ONE
var _shadow_offset_x: float = 0.0
var _blend_alpha: float = 0.0
var _hurt_knockback_timer: float = 0.0
var _is_run_loop_active: bool = false
var _run_loop_debug_timer: float = 0.0

# Shadow Form, Scaled Cooldown & Burnout State
var shadow_ref: CharacterBody2D = null
var _shadow_switch_fx: Node2D = null
var is_shadow_form_active: bool = false
var shadow_time_used: float = 0.0
var shadow_remaining_time: float = 0.0
var shadow_cooldown_remaining: float = 0.0
var shadow_cooldown_total: float = 0.0
var is_burnout_cooldown: bool = false
var _burnout_stagger_timer: float = 0.0
var _cover_zones: int = 0
var _light_suppressor_ids: Dictionary = {}
var is_light_suppressed: bool = false
var _water_drag_sources: Dictionary = {}
var _water_drag_mult: float = 1.0
var _shadow_strike_cd_timer: float = 0.0
var _light_warn_label: Label = null

@onready var sprite: AnimatedSprite2D = get_node_or_null("Sprite2D") as AnimatedSprite2D
@onready var collision_shape: CollisionShape2D = get_node_or_null("CollisionShape2D") as CollisionShape2D
@onready var animation_player: AnimationPlayer = get_node_or_null("AnimationPlayer") as AnimationPlayer


func _ready() -> void:
	if config == null:
		if ResourceLoader.exists(DEFAULT_CONFIG_PATH):
			config = load(DEFAULT_CONFIG_PATH) as MovementConfig
		else:
			config = MovementConfig.new()

	add_to_group("player")
	motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED
	collision_layer = 2
	collision_mask = 1 | 8 | 16 | LAYER_SHADOW_GRATES # World(1) + OneWay(8) + Barriers(16) + ShadowGrates(64)
	floor_stop_on_slope = true
	floor_constant_speed = true
	floor_block_on_wall = false
	platform_on_leave = CharacterBody2D.PLATFORM_ON_LEAVE_ADD_UPWARD_VELOCITY
	platform_floor_layers = 1 | 8
	safe_margin = 0.08
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_apply_config_to_body()

	if sprite == null:
		push_error("Player needs an AnimatedSprite2D child named Sprite2D.")
		return

	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.centered = true
	sprite.offset = Vector2(0.0, FEET_OFFSET_Y)
	sprite.position = Vector2.ZERO
	sprite.scale = Vector2.ONE * sprite_scale

	_sync_collision_and_pivot()
	_create_ground_shadow()
	_setup_sprite_animations()
	_create_blend_sprite()
	_create_slash_vfx_sprite()
	_setup_heal_fx_node()
	_setup_shadow_switch_fx()
	_ensure_heal_input_action()
	_load_audio_hooks()

	if not sprite.animation_finished.is_connected(_on_sprite_animation_finished):
		sprite.animation_finished.connect(_on_sprite_animation_finished)
	if animation_player != null and not animation_player.animation_finished.is_connected(_on_animation_player_finished):
		animation_player.animation_finished.connect(_on_animation_player_finished)

	input_buffer = PlayerInputBuffer.new()
	input_buffer.ensure_default_bindings()

	fsm = PlayerStateMachine.new()
	fsm.setup(self, config, input_buffer)
	_air_dashes_left = config.max_air_dashes

	_create_active_indicator()
	_create_light_warning_indicator()
	set_active(true)


func _exit_tree() -> void:
	if fsm != null:
		fsm.teardown()
		fsm = null
	input_buffer = null


func _sync_collision_and_pivot() -> void:
	var s := maxf(sprite_scale, 0.5)
	if sprite != null:
		sprite.offset = Vector2(0.0, FEET_OFFSET_Y)
		sprite.position = Vector2.ZERO
	if collision_shape != null:
		var cap_h := CHAR_PIXEL_HEIGHT * s
		var cap_r := CHAR_PIXEL_RADIUS * s
		collision_shape.position = Vector2(0.0, -cap_h * 0.5)
		var capsule := CapsuleShape2D.new()
		capsule.radius = cap_r
		capsule.height = cap_h
		collision_shape.shape = capsule


func _create_ground_shadow() -> void:
	_ground_shadow = Polygon2D.new()
	_ground_shadow.name = "GroundShadow"
	var pts := PackedVector2Array()
	for i in range(16):
		var a := float(i) * TAU / 16.0
		pts.append(Vector2(cos(a) * 16.0, sin(a) * 3.8))
	_ground_shadow.polygon = pts
	_ground_shadow.color = Color(0.02, 0.04, 0.07, 0.52)
	_ground_shadow.z_index = -1
	add_child(_ground_shadow)


func _create_blend_sprite() -> void:
	_blend_sprite = AnimatedSprite2D.new()
	_blend_sprite.name = "BlendSprite2D"
	_blend_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_blend_sprite.centered = true
	_blend_sprite.offset = Vector2(0.0, FEET_OFFSET_Y)
	_blend_sprite.position = Vector2.ZERO
	_blend_sprite.scale = Vector2.ONE * sprite_scale
	_blend_sprite.sprite_frames = sprite.sprite_frames
	_blend_sprite.visible = false
	add_child(_blend_sprite)


func _create_slash_vfx_sprite() -> void:
	_slash_vfx_sprite = AnimatedSprite2D.new()
	_slash_vfx_sprite.name = "SlashVFXSprite"
	_slash_vfx_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_slash_vfx_sprite.centered = true
	_slash_vfx_sprite.offset = Vector2(0.0, FEET_OFFSET_Y * 2.0)
	_slash_vfx_sprite.position = Vector2.ZERO
	# VFX sheets in combo_and_spawn_256 are 256x256 (2x of 128x128), so scale is 0.5 * sprite_scale
	_slash_vfx_sprite.scale = Vector2.ONE * (sprite_scale * 0.5)
	_slash_vfx_sprite.z_index = 2
	_slash_vfx_sprite.visible = false
	var vfx_frames := SpriteFrames.new()
	if vfx_frames.has_animation("default"):
		vfx_frames.remove_animation("default")
	_add_vfx_strip_frames(vfx_frames, &"combo_1", "2a_vfx_hit1_horizontal_row.png", 6, 22.0)
	_add_vfx_strip_frames(vfx_frames, &"combo_2", "2b_vfx_hit2_backhand_row.png", 6, 22.0)
	_add_vfx_strip_frames(vfx_frames, &"combo_3", "2d_vfx_hit3_finisher_8f_row.png", 8, 22.0)
	_slash_vfx_sprite.sprite_frames = vfx_frames
	_slash_vfx_sprite.animation_finished.connect(func() -> void:
		if is_instance_valid(_slash_vfx_sprite):
			_slash_vfx_sprite.visible = false
	)
	add_child(_slash_vfx_sprite)


func _add_vfx_strip_frames(frames: SpriteFrames, anim_name: StringName, file_name: String, frame_count: int, fps: float) -> void:
	var path := "%s/%s" % [NOIR_VFX_DIR, file_name]
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	if tex == null:
		var abs_p := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_p):
			var img := Image.load_from_file(abs_p)
			if img != null:
				tex = ImageTexture.create_from_image(img)
	if tex == null:
		return
	frames.add_animation(anim_name)
	frames.set_animation_speed(anim_name, fps)
	frames.set_animation_loop(anim_name, false)
	for i in range(frame_count):
		var at := AtlasTexture.new()
		at.atlas = tex
		at.region = Rect2(i * VFX_CELL_SIZE, 0, VFX_CELL_SIZE, VFX_CELL_SIZE)
		frames.add_frame(anim_name, at)


func _setup_heal_fx_node() -> void:
	_heal_fx = get_node_or_null("HealFX") as Node2D
	if _heal_fx == null and ResourceLoader.exists(HEAL_FX_SCENE_PATH):
		var packed := load(HEAL_FX_SCENE_PATH) as PackedScene
		if packed != null:
			_heal_fx = packed.instantiate() as Node2D
			_heal_fx.name = "HealFX"
			add_child(_heal_fx)


func _ensure_heal_input_action() -> void:
	if not InputMap.has_action("heal"):
		InputMap.add_action("heal")
		print("[Heal Debug] Added missing 'heal' action to InputMap.")
	var has_h_key := false
	for ev in InputMap.action_get_events("heal"):
		if ev is InputEventKey:
			var kev := ev as InputEventKey
			if kev.keycode == KEY_H or kev.physical_keycode == KEY_H:
				has_h_key = true
				break
	if not has_h_key:
		var ev := InputEventKey.new()
		ev.keycode = KEY_H
		ev.physical_keycode = KEY_H
		InputMap.action_add_event("heal", ev)
		print("[Heal Debug] Bound 'heal' action to H key (KEY_H) in InputMap.")


func _apply_config_to_body() -> void:
	if config == null:
		return
	floor_snap_length = config.floor_snap_length
	floor_max_angle = deg_to_rad(config.floor_max_angle_deg)
	walk_speed = config.walk_speed
	run_speed = config.run_speed
	jump_velocity = config.jump_force
	gravity = config.gravity
	acceleration = config.acceleration
	deceleration = config.deceleration


func _load_sheet_texture(file_name: String) -> Texture2D:
	var path := "%s/%s" % [NOIR_SPRITE_DIR, file_name]
	if ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		if tex != null:
			return tex
	var abs_path := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null:
			return ImageTexture.create_from_image(img)
	return null


func _add_strip_frames(
	frames: SpriteFrames,
	anim_name: StringName,
	file_name: String,
	start_frame: int,
	frame_count: int,
	fps: float,
	looped: bool,
	durations: Array = []
) -> void:
	var tex := _load_sheet_texture(file_name)
	if tex == null:
		return
	if not frames.has_animation(anim_name):
		frames.add_animation(anim_name)
	frames.set_animation_speed(anim_name, fps)
	frames.set_animation_loop(anim_name, looped)
	for i in range(frame_count):
		var at := AtlasTexture.new()
		at.atlas = tex
		at.region = Rect2((start_frame + i) * CELL_SIZE, 0, CELL_SIZE, CELL_SIZE)
		var dur: float = float(durations[i]) if i < durations.size() else 1.0
		frames.add_frame(anim_name, at, dur)


func _setup_sprite_animations() -> void:
	var frames := SpriteFrames.new()
	if frames.has_animation("default"):
		frames.remove_animation("default")

	# Authentic 128x128 strips from noir_hero_template (feet at y=80).
	# Note: hurt and death sheets are missing from noir_hero_template and are intentionally not faked.
	_add_strip_frames(frames, &"idle", "male_hero_template-idle.png", 0, 10, 9.0, true)
	_add_strip_frames(frames, &"walk", "male_hero_template-walk.png", 0, 10, 12.0, true)
	_add_strip_frames(frames, &"run", "male_hero_template-run.png", 0, 10, 16.0, true)
	_add_strip_frames(frames, &"jump", "male_hero_template-jump.png", 0, 6, 14.0, false, [0.65, 0.9, 1.0, 1.0, 1.1, 1.2])
	_add_strip_frames(frames, &"fall_start", "male_hero_template-fall.png", 0, 4, 12.0, false)
	_add_strip_frames(frames, &"fall", "male_hero_template-fall_loop.png", 0, 3, 10.0, true)
	# Land uses authentic crouch/recovery frames 0..1 from male_hero_template-jump.png
	_add_strip_frames(frames, &"land", "male_hero_template-jump.png", 0, 2, 16.0, false, [0.9, 1.1])
	# Dash uses authentic forward-lean sprint frames 0..5 from male_hero_template-run.png
	_add_strip_frames(frames, &"dash", "male_hero_template-run.png", 0, 6, 22.0, false, [0.7, 1.1, 1.1, 1.0, 0.9, 0.8])

	# Updated 3-Hit Left-Click Attack Combo from noir_hero_template (combo_hit1 6f, combo_hit2 6f, combo_hit3 8f)
	_add_strip_frames(frames, &"combo_1", "male_hero_template-combo_hit1.png", 0, 6, 18.0, false, [0.75, 0.85, 1.0, 1.0, 1.05, 1.1])
	_add_strip_frames(frames, &"combo_2", "male_hero_template-combo_hit2.png", 0, 6, 18.0, false, [0.75, 0.85, 1.0, 1.0, 1.05, 1.1])
	_add_strip_frames(frames, &"combo_3", "male_hero_template-combo_hit3.png", 0, 8, 18.0, false, [0.7, 0.85, 0.95, 1.0, 1.0, 1.1, 1.15, 1.2])

	# Updated 8-frame Spawn / Heal / Transform effect from noir_hero_template (male_hero_template-spawn.png)
	_add_strip_frames(frames, &"heal", "male_hero_template-spawn.png", 0, 8, 14.0, false)
	_add_strip_frames(frames, &"spawn", "male_hero_template-spawn.png", 0, 8, 14.0, false)
	_add_strip_frames(frames, &"transform", "male_hero_template-spawn.png", 0, 8, 14.0, false)

	# Full attack sequence for legacy callers
	_add_strip_frames(frames, &"attack", "male_hero_template-combo_hit1.png", 0, 6, 18.0, false)

	sprite.sprite_frames = frames
	sprite.play(&"idle")
	_motion_animation = &"idle"


func _create_active_indicator() -> void:
	var top_y := -(CHAR_PIXEL_HEIGHT * sprite_scale) - 12.0
	_active_arrow = Polygon2D.new()
	_active_arrow.name = "ActiveArrow"
	_active_arrow.polygon = PackedVector2Array([
		Vector2(-5.0, top_y - 8.0),
		Vector2(5.0, top_y - 8.0),
		Vector2(0.0, top_y)
	])
	_active_arrow.color = Color("#2ce6d8")
	_active_arrow.z_index = 10
	add_child(_active_arrow)


# ============================================================================
# RENDER STEP (_process): Input sampling, combat triggers & visual blending
# ============================================================================
func _process(delta: float) -> void:
	_aura_time += delta
	var can_accept_human_input := is_active and not is_dead and _burnout_stagger_timer <= 0.0
	if input_buffer != null and config != null:
		input_buffer.sample_render_input(delta, can_accept_human_input, config.buffer_time)

	_update_combat_inputs(delta)

	if not is_dead and fsm != null:
		fsm.render_update(delta)

	_update_visuals_and_animation_blending(delta)
	if _is_blocking or _aura_alpha > 0.01 or _parry_flash_timer > 0.0:
		queue_redraw()


func _update_combat_inputs(delta: float) -> void:
	if _parry_window_timer > 0.0:
		_parry_window_timer = maxf(0.0, _parry_window_timer - delta)
	if _block_cooldown_timer > 0.0:
		_block_cooldown_timer = maxf(0.0, _block_cooldown_timer - delta)
	if _parry_flash_timer > 0.0:
		_parry_flash_timer = maxf(0.0, _parry_flash_timer - delta)
	if _hurt_knockback_timer > 0.0:
		_hurt_knockback_timer = maxf(0.0, _hurt_knockback_timer - delta)

	if not is_active or is_dead or _burnout_stagger_timer > 0.0 or input_buffer == null or config == null:
		if _is_blocking:
			_stop_blocking()
		return

	# 1. Shadow Aura Block & Parry (Right Mouse Click / Q)
	var wants_block := input_buffer.block_held and not _is_dashing
	if input_buffer.consume_buffered(&"shadow_block") and not _is_dashing:
		wants_block = true
		if _block_cooldown_timer <= 0.0:
			_parry_window_timer = config.parry_window
			_block_cooldown_timer = config.parry_cooldown
		if is_attacking or _combo_active_timer > 0.0:
			_cancel_combo()

	if wants_block and not _is_blocking:
		_is_blocking = true
		block_started.emit()
	elif not wants_block and _is_blocking:
		_stop_blocking()

	# 2. Left-Click 3-Hit Attack Combo with Auto-Chaining & Buffering
	if _attack_buffer_timer > 0.0:
		_attack_buffer_timer = maxf(0.0, _attack_buffer_timer - delta)

	if _combo_reset_timer > 0.0:
		_combo_reset_timer = maxf(0.0, _combo_reset_timer - delta)
		if _combo_reset_timer <= 0.0:
			combo_index = 0
			_combo_step = 0
			# [TEMPORARY DEBUG PRINT - DELETE AFTER VERIFICATION]
			print("[Attack Combo] Reset window expired -> combo_index=%d | is_attacking=%s" % [combo_index, str(is_attacking)])

	var atk_just := input_buffer != null and input_buffer.consume_buffered(&"attack")
	if TutorialMessageUi.is_consuming_clicks or _is_ui_blocking_mouse_attack():
		atk_just = false
		_attack_buffer_timer = 0.0

	if atk_just:
		if is_attacking:
			_attack_buffer_timer = attack_buffer_time
			# [TEMPORARY DEBUG PRINT - DELETE AFTER VERIFICATION]
			print("[Attack Combo] Click buffered during swing | combo_index=%d | is_attacking=%s | buffer=%.2fs" % [
				combo_index, str(is_attacking), _attack_buffer_timer
			])
		elif not _is_dashing and _hurt_knockback_timer <= 0.0:
			if _is_blocking:
				_stop_blocking()
			if _combo_reset_timer > 0.0:
				combo_index = (combo_index + 1) % 3
				_combo_reset_timer = 0.0
				# [TEMPORARY DEBUG PRINT - DELETE AFTER VERIFICATION]
				print("[Attack Combo] Click in combo window -> Next hit | combo_index=%d | is_attacking=true" % combo_index)
			else:
				combo_index = 0
				# [TEMPORARY DEBUG PRINT - DELETE AFTER VERIFICATION]
				print("[Attack Combo] First click -> Hit 1 | combo_index=%d | is_attacking=true" % combo_index)
			_start_combo_swing(combo_index)

	if is_attacking and not _combo_hit_emitted:
		_combo_active_timer = maxf(0.0, _combo_active_timer - delta)
		# Trigger hit detection midway through legacy _start_combo_swing
		if _combo_active_timer <= 0.14:
			_emit_combo_strike()
		if _combo_active_timer <= 0.0:
			_finish_current_attack_swing()


func _stop_blocking() -> void:
	if not _is_blocking:
		return
	_is_blocking = false
	_parry_window_timer = 0.0
	block_ended.emit()


func _cancel_combo() -> void:
	is_attacking = false
	_combo_active_timer = 0.0
	_attack_buffer_timer = 0.0
	_combo_reset_timer = 0.0
	_combo_lunge_vx = 0.0
	combo_index = 0
	_combo_step = 0
	if _one_shot_animation_name in [&"combo_1", &"combo_2", &"combo_3", &"attack"]:
		_one_shot_animation_active = false
		_one_shot_animation_name = &""
	# [TEMPORARY DEBUG PRINT - DELETE AFTER VERIFICATION]
	print("[Attack Combo] Combo CANCELLED | combo_index=%d | is_attacking=%s" % [combo_index, str(is_attacking)])


func _start_combo_swing(idx: int) -> void:
	combo_index = clampi(idx, 0, 2)
	_combo_step = combo_index + 1
	is_attacking = true
	_update_run_loop_audio()
	_combo_hit_emitted = false
	_attack_buffer_timer = 0.0
	_combo_reset_timer = 0.0
	_combo_active_timer = 0.22 if combo_index < 2 else 0.28

	# Allow directional re-aim on combo step start
	if input_buffer != null and absf(input_buffer.move_axis) > 0.1:
		_facing = signf(input_buffer.move_axis)

	var step_lunge := 95.0 if combo_index == 0 else (120.0 if combo_index == 1 else 165.0)
	_combo_lunge_vx = _facing * step_lunge

	var anim_name := StringName("combo_%d" % _combo_step)
	play_optional_animation(anim_name)
	if is_instance_valid(_slash_vfx_sprite) and _slash_vfx_sprite.sprite_frames != null and _slash_vfx_sprite.sprite_frames.has_animation(anim_name):
		_slash_vfx_sprite.flip_h = _facing < 0.0
		_slash_vfx_sprite.visible = true
		_slash_vfx_sprite.frame = 0
		_slash_vfx_sprite.play(anim_name)
	_apply_squash_stretch(Vector2(1.14, 0.90) if combo_index < 2 else Vector2(1.22, 0.84))

	_play_combo_swing_sound()

	# [TEMPORARY DEBUG PRINT - DELETE AFTER VERIFICATION]
	print("[Attack Combo] Started swing %d | combo_index=%d | is_attacking=%s | anim=%s" % [
		_combo_step, combo_index, str(is_attacking), anim_name
	])


func _finish_current_attack_swing() -> void:
	if not is_attacking:
		return

	if not _combo_hit_emitted:
		_emit_combo_strike()

	var atk_held := false
	var atk_buffered := _attack_buffer_timer > 0.0
	if TutorialMessageUi.is_consuming_clicks or _is_ui_blocking_mouse_attack():
		atk_held = false
		atk_buffered = false

	if atk_held or atk_buffered:
		_attack_buffer_timer = 0.0
		combo_index = (combo_index + 1) % 3
		# [TEMPORARY DEBUG PRINT - DELETE AFTER VERIFICATION]
		print("[Attack Combo] Chaining to next hit | combo_index=%d | is_attacking=%s | held=%s | buffered=%s" % [
			combo_index, str(is_attacking), str(atk_held), str(atk_buffered)
		])
		_start_combo_swing(combo_index)
	else:
		is_attacking = false
		_combo_active_timer = 0.0
		_attack_buffer_timer = 0.0
		_combo_reset_timer = combo_reset_time
		_one_shot_animation_active = false
		_one_shot_animation_name = &""
		# [TEMPORARY DEBUG PRINT - DELETE AFTER VERIFICATION]
		print("[Attack Combo] Swing finished -> Return to idle (reset window active) | combo_index=%d | is_attacking=%s | reset_window=%.2fs" % [
			combo_index, str(is_attacking), _combo_reset_timer
		])


func _emit_combo_strike() -> void:
	_combo_hit_emitted = true
	var dmg := config.combo_hit_1_damage
	var reach := config.combo_attack_range
	if combo_index == 1:
		dmg = config.combo_hit_2_damage
		reach = config.combo_attack_range * 1.06
	elif combo_index >= 2:
		dmg = config.combo_hit_3_damage
		reach = config.combo_attack_range * 1.18
	var hit_center := global_position + Vector2(_facing * (reach * 0.48), -32.0)
	combo_strike_executed.emit(_combo_step, hit_center, reach, dmg, _facing)


# ============================================================================
# SFX & AUDIO HOOKS
# ============================================================================

func _load_audio_hooks() -> void:
	if attack1_sound == null and ResourceLoader.exists("res://audio/sfx/attack1.wav"):
		attack1_sound = load("res://audio/sfx/attack1.wav") as AudioStream
	if attack2_sound == null and ResourceLoader.exists("res://audio/sfx/attack2.wav"):
		attack2_sound = load("res://audio/sfx/attack2.wav") as AudioStream
	if attack3_sound == null and ResourceLoader.exists("res://audio/sfx/attack3.wav"):
		attack3_sound = load("res://audio/sfx/attack3.wav") as AudioStream
	if critic_attack_sound == null and ResourceLoader.exists("res://audio/sfx/critic_attack.wav"):
		critic_attack_sound = load("res://audio/sfx/critic_attack.wav") as AudioStream
	if critic_attack2_sound == null and ResourceLoader.exists("res://audio/sfx/critic_attack2.wav"):
		critic_attack2_sound = load("res://audio/sfx/critic_attack2.wav") as AudioStream
	if dash_sound == null and ResourceLoader.exists("res://audio/sfx/dash.wav"):
		dash_sound = load("res://audio/sfx/dash.wav") as AudioStream
	if run_loop_sound == null and ResourceLoader.exists("res://audio/sfx/run_loop.wav"):
		run_loop_sound = load("res://audio/sfx/run_loop.wav") as AudioStream
	if jump_moan_sound == null and ResourceLoader.exists("res://audio/sfx/jump_moan.wav"):
		jump_moan_sound = load("res://audio/sfx/jump_moan.wav") as AudioStream

	if jump_sounds.is_empty():
		for i in range(1, 9):
			var p := "res://audio/sfx/jump_%d.wav" % i
			if ResourceLoader.exists(p):
				jump_sounds.append(load(p) as AudioStream)

	if hurt_sounds.is_empty():
		for i in range(1, 11):
			var p := "res://audio/sfx/hurt_%d.wav" % i
			if ResourceLoader.exists(p):
				hurt_sounds.append(load(p) as AudioStream)


func _play_combo_swing_sound() -> void:
	if not is_active or is_dead:
		return

	var stream: AudioStream = null
	match combo_index:
		0: stream = attack1_sound
		1: stream = attack2_sound
		2: stream = attack3_sound
		_: stream = attack1_sound

	var vol_jitter := randf_range(-1.5, 1.5)
	var sound_mgr = get_node_or_null("/root/SoundManager")
	if sound_mgr != null and sound_mgr.has_method("play_sfx"):
		if stream != null:
			sound_mgr.call("play_sfx", stream, vol_jitter, 0.95, 1.05, &"SFX")
		else:
			sound_mgr.call("play_attack", combo_index, false, vol_jitter)
	elif stream != null:
		var p := AudioStreamPlayer.new()
		p.stream = stream
		p.bus = &"SFX"
		p.volume_db = vol_jitter
		p.pitch_scale = randf_range(0.95, 1.05)
		add_child(p)
		p.play()
		p.finished.connect(p.queue_free)


func play_hook_hit_thug() -> void:
	var sound_mgr = get_node_or_null("/root/SoundManager")
	if sound_mgr != null:
		if hit_thug_sound != null:
			sound_mgr.call("play_sfx", hit_thug_sound)
		else:
			sound_mgr.call("play_hit_thug")


func play_hook_hit_boss() -> void:
	var sound_mgr = get_node_or_null("/root/SoundManager")
	if sound_mgr != null:
		if hit_boss_sound != null:
			sound_mgr.call("play_sfx", hit_boss_sound)
		else:
			sound_mgr.call("play_hit_boss")


func play_hook_block() -> void:
	var sound_mgr = get_node_or_null("/root/SoundManager")
	if sound_mgr != null:
		if block_sound != null:
			sound_mgr.call("play_sfx", block_sound)
		else:
			sound_mgr.call("play_block")


func play_hook_parry() -> void:
	var sound_mgr = get_node_or_null("/root/SoundManager")
	if sound_mgr != null:
		if parry_sound != null:
			sound_mgr.call("play_sfx", parry_sound)
		else:
			sound_mgr.call("play_parry")


func play_hook_dash() -> void:
	if _dash_cooldown_timer > 0.0 and not _is_dashing:
		return
	print("[PLAYER SFX TRIGGER] Hook dash called")
	var sound_mgr = get_node_or_null("/root/SoundManager")
	if sound_mgr != null:
		if sound_mgr.has_method("play_player_dash"):
			sound_mgr.call("play_player_dash")
		elif dash_sound != null:
			sound_mgr.call("play_sfx", dash_sound, dash_volume_db, 0.97, 1.03, &"SFX")
		elif sound_mgr.has_method("play_dash"):
			sound_mgr.call("play_dash", dash_volume_db)


func play_hook_jump() -> void:
	print("[PLAYER SFX TRIGGER] Hook jump called")
	var sound_mgr = get_node_or_null("/root/SoundManager")
	if sound_mgr != null:
		if sound_mgr.has_method("play_player_jump"):
			sound_mgr.call("play_player_jump")
		elif jump_sound != null:
			sound_mgr.call("play_sfx", jump_sound, jump_volume_db, 0.96, 1.04, &"SFX")
		elif sound_mgr.has_method("play_jump"):
			sound_mgr.call("play_jump", jump_volume_db)


func play_hook_heal() -> void:
	var sound_mgr = get_node_or_null("/root/SoundManager")
	if sound_mgr != null:
		if heal_sound != null:
			sound_mgr.call("play_sfx", heal_sound)
		else:
			sound_mgr.call("play_heal")


func play_hook_hurt(is_killing_blow: bool = false) -> void:
	print("[PLAYER SFX TRIGGER] Hook hurt called (killing_blow=%s)" % str(is_killing_blow))
	var sound_mgr = get_node_or_null("/root/SoundManager")
	if sound_mgr != null:
		if sound_mgr.has_method("play_player_hurt"):
			sound_mgr.call("play_player_hurt", is_killing_blow)
		elif hurt_sound != null:
			sound_mgr.call("play_sfx", hurt_sound, hurt_volume_db, 0.96, 1.04, &"SFX")
		elif sound_mgr.has_method("play_hurt"):
			sound_mgr.call("play_hurt", hurt_volume_db)


func play_hook_death() -> void:
	var sound_mgr = get_node_or_null("/root/SoundManager")
	if sound_mgr != null:
		if death_sound != null:
			sound_mgr.call("play_sfx", death_sound, -2.0, 0.95, 1.05, &"SFX")
		elif sound_mgr.has_method("play_death"):
			sound_mgr.call("play_death")


func play_hook_land() -> void:
	var sound_mgr = get_node_or_null("/root/SoundManager")
	if sound_mgr != null:
		if land_sound != null:
			sound_mgr.call("play_sfx", land_sound, land_volume_db, 0.95, 1.05, &"SFX")
		elif sound_mgr.has_method("play_player_land"):
			sound_mgr.call("play_player_land")


# ============================================================================
# FIXED PHYSICS STEP (_physics_process): State machine physics & move_and_slide
# ============================================================================
func _physics_process(delta: float) -> void:
	_apply_config_to_body()

	if _drop_through_timer > 0.0:
		_drop_through_timer = maxf(0.0, _drop_through_timer - delta)
		if _drop_through_timer <= 0.0:
			collision_mask |= 8

	if _dash_cooldown_timer > 0.0:
		_dash_cooldown_timer = maxf(0.0, _dash_cooldown_timer - delta)

	if _heal_cooldown_timer > 0.0:
		_heal_cooldown_timer = maxf(0.0, _heal_cooldown_timer - delta)

	if _invincibility_timer > 0.0:
		_invincibility_timer = maxf(0.0, _invincibility_timer - delta)

	if _burnout_stagger_timer > 0.0:
		_burnout_stagger_timer = maxf(0.0, _burnout_stagger_timer - delta)

	if _shadow_strike_cd_timer > 0.0:
		_shadow_strike_cd_timer = maxf(0.0, _shadow_strike_cd_timer - delta)

	if _combo_active_timer > 0.0:
		_combo_active_timer = maxf(0.0, _combo_active_timer - delta)
		if _combo_active_timer <= 0.0:
			is_attacking = false
			_combo_lunge_vx = 0.0
			if _one_shot_animation_name in [&"combo_1", &"combo_2", &"combo_3", &"attack"]:
				_one_shot_animation_active = false
				_one_shot_animation_name = &""
			_resync_facing_to_input()

	if attack_cooldown_timer > 0.0:
		attack_cooldown_timer = maxf(0.0, attack_cooldown_timer - delta)
		if attack_cooldown_timer <= 0.0:
			if combo_step >= 3:
				combo_step = 0
				_combo_step = 0
				combo_index = 0
				combo_window_timer = 0.0
				_combo_queued = false
				is_attacking = false
				_resync_facing_to_input()
			elif _combo_queued and not is_dead and _burnout_stagger_timer <= 0.0:
				_combo_queued = false
				try_shadow_strike()

	if combo_window_timer > 0.0:
		combo_window_timer = maxf(0.0, combo_window_timer - delta)
		if combo_window_timer <= 0.0 and attack_cooldown_timer <= 0.0:
			combo_step = 0
			_combo_step = 0
			combo_index = 0
			_combo_queued = false

	if shadow_cooldown_remaining > 0.0:
		shadow_cooldown_remaining = maxf(0.0, shadow_cooldown_remaining - delta)
		if shadow_cooldown_remaining <= 0.0:
			is_burnout_cooldown = false

	# Read heal (H) in _physics_process BEFORE any state, attacking, hurt, or shadow-mode checks
	# so no state can block the heal input by accident.
	if InputMap.has_action("heal") and Input.is_action_just_pressed("heal"):
		try_heal()

	if is_dead:
		_process_dead_physics(delta)
		_update_run_loop_audio()
		return

	# Track active Shadow Form duration (drains at 3.0x speed while Shadow is seared by a flashlight beam!)
	if is_shadow_form_active:
		var shadow_in_light := is_instance_valid(shadow_ref) and bool(shadow_ref.get("is_light_suppressed"))
		var drain_mult := light_drain_multiplier if shadow_in_light else 1.0
		shadow_time_used += delta * drain_mult
		shadow_remaining_time = maxf(0.0, max_shadow_duration - shadow_time_used)
		if shadow_remaining_time <= 0.0:
			_trigger_shadow_burnout()

	if is_on_floor():
		_coyote_timer = config.coyote_time
	else:
		_coyote_timer = maxf(0.0, _coyote_timer - delta)

	if fsm != null:
		fsm.physics_update(delta)

	if _burnout_stagger_timer > 0.0:
		velocity.x = move_toward(velocity.x, 0.0, config.deceleration * delta)

	# Apply forward combo step impulse during melee swings
	if _combo_active_timer > 0.0 and not _is_dashing:
		_combo_lunge_vx = move_toward(_combo_lunge_vx, 0.0, 420.0 * delta)
		velocity.x = lerpf(velocity.x, _combo_lunge_vx, 0.65)
	elif _is_blocking and is_on_floor() and not _is_dashing:
		# Braced stance while holding Shadow Aura Block
		velocity.x *= 0.55

	# Stair & small step-up assistance when moving horizontally on the ground
	if is_on_floor() and absf(velocity.x) > 15.0 and config.stair_step_height_px > 0.0:
		_apply_stair_step_up(delta)

	move_and_slide()

	# Exact landing frame fix: clear leftover air-combo lunge & unlock/re-sync facing to prevent moonwalking
	var landed_this_frame := is_on_floor() and not _was_on_floor
	if landed_this_frame:
		var h_input := input_buffer.move_axis if input_buffer != null else Input.get_axis("move_left", "move_right")
		if absf(h_input) < 0.05 or (h_input * _combo_lunge_vx) < 0.0:
			_combo_lunge_vx = 0.0
			if _combo_active_timer <= 0.0 and absf(h_input) < 0.05 and not _is_dashing:
				velocity.x = 0.0
		if _combo_active_timer <= 0.0:
			is_attacking = false
			if _one_shot_animation_name in [&"combo_1", &"combo_2", &"combo_3", &"attack"]:
				_one_shot_animation_active = false
				_one_shot_animation_name = &""
			_resync_facing_to_input()
	_was_on_floor = is_on_floor()
	_update_run_loop_audio()


func _resync_facing_to_input() -> void:
	if is_dead or _is_dashing:
		return
	var h_input := input_buffer.move_axis if input_buffer != null else Input.get_axis("move_left", "move_right")
	if absf(h_input) > 0.05:
		_facing = signf(h_input)
	elif absf(velocity.x) > 10.0 and _hurt_knockback_timer <= 0.0:
		_facing = signf(velocity.x)
	if is_instance_valid(sprite):
		sprite.flip_h = _facing < 0.0
	if is_instance_valid(_slash_vfx_sprite):
		_slash_vfx_sprite.flip_h = _facing < 0.0


func mark_target_hit_this_swing(target_id: int) -> bool:
	if _hit_targets_this_swing.has(target_id):
		return false
	_hit_targets_this_swing.append(target_id)
	return true


func _update_run_loop_audio() -> void:
	var sound_mgr = get_node_or_null("/root/SoundManager")
	if sound_mgr == null:
		return

	var is_running := (
		is_active
		and not is_dead
		and is_on_floor()
		and not _is_dashing
		and not is_attacking
		and _hurt_knockback_timer <= 0.0
		and absf(velocity.x) > run_speed_threshold
	)

	if is_running and not _is_run_loop_active:
		_is_run_loop_active = true
		print("[PLAYER SFX TRIGGER] Run loop transition: is_running=true (vx=%.1f)" % velocity.x)
		sound_mgr.call("start_run_loop", 0.0)
	elif not is_running and _is_run_loop_active:
		_is_run_loop_active = false
		print("[PLAYER SFX TRIGGER] Run loop transition: is_running=false (vx=%.1f)" % velocity.x)
		sound_mgr.call("stop_run_loop", 0.08)
	elif is_running and _is_run_loop_active and sound_mgr.has_method("is_run_loop_playing") and not bool(sound_mgr.call("is_run_loop_playing")):
		sound_mgr.call("start_run_loop", 0.0)

	if is_running:
		_run_loop_debug_timer += get_physics_process_delta_time()
		if _run_loop_debug_timer >= 1.0:
			_run_loop_debug_timer = 0.0
			var run_p = sound_mgr.get("_run_loop_player")
			var p_valid: bool = is_instance_valid(run_p)
			var s_null: bool = (run_p.stream == null) if p_valid else true
			var p_playing: bool = run_p.playing if p_valid else false
			var p_vol: float = float(run_p.volume_db) if p_valid else 0.0
			var p_bus: StringName = StringName(run_p.bus) if p_valid else &""
			var state_name: StringName = fsm.current_state_name if fsm != null else &"none"
			print("[RUN AUDIO DEBUG] on_floor=%s | speed=%.1f (variable: absf(velocity.x)) | threshold=%.1f | state=%s | run_p_valid=%s | stream_null=%s | playing=%s | volume_db=%.1f dB | bus=%s" % [
				str(is_on_floor()),
				absf(velocity.x),
				run_speed_threshold,
				state_name,
				str(p_valid),
				str(s_null),
				str(p_playing),
				p_vol,
				p_bus
			])
	else:
		_run_loop_debug_timer = 0.0


# ============================================================================
# INCOMING DAMAGE EVALUATION (Block, Parry, Dash I-Frames)
# ============================================================================
func evaluate_incoming_hit(raw_damage: float, attacker: Node2D = null, knockback_dir: float = 0.0) -> Dictionary:
	if is_dead or raw_damage <= 0.0:
		return {"outcome": &"ignored", "damage": 0.0}
	if is_invincible():
		return {"outcome": &"evaded", "damage": 0.0}

	if _is_blocking:
		# Face the attacker when blocking/parrying
		if is_instance_valid(attacker):
			var to_att := attacker.global_position.x - global_position.x
			if absf(to_att) > 1.0:
				_facing = signf(to_att)
		if _parry_window_timer > 0.0:
			_parry_window_timer = 0.0
			_parry_flash_timer = 0.35
			_invincibility_timer = maxf(_invincibility_timer, 0.38)
			_apply_squash_stretch(Vector2(1.20, 0.84))
			if is_instance_valid(attacker) and attacker.has_method("on_parried"):
				attacker.call("on_parried", self)
			parry_succeeded.emit(attacker, global_position + Vector2(_facing * 18.0, -34.0))
			return {"outcome": &"parried", "damage": 0.0}
		else:
			var mult := clampf(1.0 - (config.block_damage_reduction if config != null else 0.75), 0.05, 1.0)
			var reduced := maxf(1.0, roundf(raw_damage * mult))
			velocity.x = knockback_dir * 135.0
			_apply_squash_stretch(Vector2(1.12, 0.90))
			block_impact.emit(attacker, reduced)
			return {"outcome": &"blocked", "damage": reduced}

	return {"outcome": &"hit", "damage": raw_damage}


# ============================================================================
# STATE MACHINE HELPERS & PHYSICS PRIMITIVES
# ============================================================================
func can_start_jump() -> bool:
	return is_active and not is_dead and (is_on_floor() or _coyote_timer > 0.0)


func can_jump_from_dash() -> bool:
	return is_active and not is_dead and (is_on_floor() or _coyote_timer > 0.0 or _air_dashes_left >= 0)


func can_start_dash() -> bool:
	if not is_active or is_dead or _dash_cooldown_timer > 0.0:
		return false
	if is_on_floor():
		return true
	return _air_dashes_left > 0


func refill_air_dashes() -> void:
	_air_dashes_left = config.max_air_dashes if config != null else 1


func set_next_jump_boost(boost_x: float) -> void:
	_next_jump_boost_x = boost_x


func execute_jump_launch(extra_boost_x: float = 0.0) -> void:
	if _is_blocking:
		_stop_blocking()
	_cancel_combo()
	reset_combo_chain()
	velocity.y = config.jump_force
	var boost := extra_boost_x if absf(extra_boost_x) > 0.01 else _next_jump_boost_x
	_next_jump_boost_x = 0.0
	if absf(boost) > 0.01:
		velocity.x = boost
	_coyote_timer = 0.0
	_one_shot_animation_active = false
	_one_shot_animation_name = &""
	_apply_squash_stretch(Vector2(0.84, 1.18))
	jumped.emit()
	play_hook_jump()
	_update_run_loop_audio()


func execute_landing_feedback(impact_vy: float) -> void:
	if impact_vy < 75.0:
		return
	var strength := clampf(impact_vy / maxf(config.max_fall_speed, 1.0), 0.25, 1.0)
	_apply_squash_stretch(Vector2(1.0 + 0.22 * strength, 1.0 - 0.20 * strength))
	landed.emit(impact_vy)
	play_hook_land()


func execute_dash_start(dash_dir: float, is_air: bool) -> void:
	if _is_blocking:
		_stop_blocking()
	_cancel_combo()
	reset_combo_chain()
	reset_combo_chain()
	_facing = dash_dir
	_is_dashing = true
	velocity.x = dash_dir * config.dash_speed
	velocity.y = 0.0
	_dash_cooldown_timer = maxf(config.dash_cooldown, 0.05)
	_invincibility_timer = maxf(config.dash_invincibility_time, 0.05)
	if is_air:
		_air_dashes_left = maxi(0, _air_dashes_left - 1)
	_one_shot_animation_active = false
	_one_shot_animation_name = &""
	_apply_squash_stretch(Vector2(1.24, 0.80))
	_shadow_stretch = Vector2(1.95, 0.62)
	_shadow_offset_x = -dash_dir * 12.0
	dashed.emit(dash_dir, is_air)
	play_hook_dash()
	_update_run_loop_audio()


func execute_dash_end() -> void:
	_is_dashing = false


func spawn_dash_afterimage() -> void:
	if sprite == null or sprite.sprite_frames == null:
		return
	if config != null and not config.enable_dash_fx:
		return
	var anim := sprite.animation
	if not sprite.sprite_frames.has_animation(anim):
		return
	var f_idx := clampi(sprite.frame, 0, maxi(0, sprite.sprite_frames.get_frame_count(anim) - 1))
	var tex := sprite.sprite_frames.get_frame_texture(anim, f_idx)
	if tex != null:
		afterimage_requested.emit(tex, global_position, sprite.flip_h, sprite.scale, sprite.offset)


func apply_horizontal_ground_physics(delta: float, dir_x: float) -> void:
	if _hurt_knockback_timer > 0.0:
		velocity.x = move_toward(velocity.x, 0.0, config.deceleration * 0.65 * delta)
		return
	var max_spd := (config.walk_speed if (input_buffer != null and input_buffer.walk_slow_held) else config.run_speed) * _water_drag_mult
	var target_speed := max_spd * dir_x
	var g_fric := config.ground_friction * config.friction
	var step_accel: float
	if absf(dir_x) > 0.01:
		var is_turning := (velocity.x * dir_x) < -10.0
		var base_acc := config.ground_turn_acceleration if is_turning else config.acceleration
		step_accel = base_acc * g_fric
		if _combo_active_timer <= 0.0:
			_facing = signf(dir_x)
	else:
		step_accel = config.deceleration * g_fric
	velocity.x = move_toward(velocity.x, target_speed, maxf(step_accel, 0.0) * delta)


func apply_horizontal_air_physics(delta: float, dir_x: float) -> void:
	var target_speed := config.run_speed * dir_x
	var a_fric := config.air_friction * config.friction
	var step_accel: float
	if absf(dir_x) > 0.01:
		var is_turning := (velocity.x * dir_x) < -10.0
		var base_acc := config.air_turn_acceleration if is_turning else config.air_acceleration
		step_accel = base_acc * a_fric
		if _combo_active_timer <= 0.0:
			_facing = signf(dir_x)
	else:
		step_accel = config.air_deceleration * a_fric
	velocity.x = move_toward(velocity.x, target_speed, maxf(step_accel, 0.0) * delta)


func apply_air_gravity(delta: float, is_falling: bool) -> void:
	var grav := config.get_fall_gravity() if is_falling else config.gravity
	if absf(velocity.y) <= config.apex_velocity_threshold:
		grav = config.gravity * config.apex_gravity_multiplier
	velocity.y = minf(velocity.y + grav * delta, config.max_fall_speed)


func try_drop_through_one_way() -> bool:
	var can_drop := false
	for i in range(get_slide_collision_count()):
		var col := get_slide_collision(i)
		if col == null:
			continue
		var collider := col.get_collider()
		if collider is CollisionObject2D and ((collider as CollisionObject2D).collision_layer & 8) != 0:
			can_drop = true
			break
		var shape_node := col.get_collider_shape() as CollisionShape2D
		if shape_node != null and shape_node.one_way_collision:
			can_drop = true
			break

	if not can_drop:
		return false

	collision_mask &= ~8
	_drop_through_timer = config.one_way_drop_duration
	global_position.y += 3.0
	velocity.y = maxf(velocity.y, 65.0)
	_coyote_timer = 0.0
	dropped_through_platform.emit()
	return true


func apply_upward_corner_correction(delta: float) -> void:
	if velocity.y >= 0.0 or config.corner_correction_px <= 0.0:
		return
	var step := Vector2(0.0, velocity.y * delta)
	if not test_move(global_transform, step):
		return
	for sign_dir in [-1.0, 1.0]:
		for offset_px in range(2, int(config.corner_correction_px) + 1, 2):
			var nudge := Vector2(sign_dir * float(offset_px), 0.0)
			var test_xform := global_transform.translated(nudge)
			if not test_move(test_xform, step):
				global_position += nudge
				return


func _apply_stair_step_up(delta: float) -> void:
	var horiz_step := Vector2(velocity.x * delta, 0.0)
	if not test_move(global_transform, horiz_step):
		return
	var max_step := int(clampf(config.stair_step_height_px, 2.0, 20.0))
	for h in range(2, max_step + 1, 2):
		var up_vec := Vector2(0.0, -float(h))
		var raised_xform := global_transform.translated(up_vec)
		if not test_move(raised_xform, horiz_step):
			global_position += up_vec
			return


# ============================================================================
# SHADOW AURA VISUALS (_draw) & ANIMATION BLENDING (Render Step)
# ============================================================================
func _draw() -> void:
	if _aura_alpha <= 0.01 and _parry_flash_timer <= 0.0:
		return
	var center := Vector2(0.0, -32.0)
	var is_parry_active := _parry_window_timer > 0.0 or _parry_flash_timer > 0.0
	var primary_col := Color(0.18, 0.94, 0.88, _aura_alpha * 0.88) if is_parry_active else Color(0.62, 0.36, 0.98, _aura_alpha * 0.72)
	var accent_col := Color(1.0, 0.62, 0.22, _aura_alpha * 0.92) if _parry_flash_timer > 0.0 else Color(0.16, 0.86, 0.82, _aura_alpha * 0.65)

	# Angular diamond-hex Shadow Aura barrier facing _facing
	var r_x := 22.0 + sin(_aura_time * 9.0) * 1.5
	var r_y := 34.0 + cos(_aura_time * 9.0) * 1.5
	if _parry_flash_timer > 0.0:
		var burst := (_parry_flash_timer / 0.35)
		r_x += (1.0 - burst) * 16.0
		r_y += (1.0 - burst) * 16.0

	var shield_pts := PackedVector2Array([
		center + Vector2(0.0, -r_y),
		center + Vector2(_facing * r_x, -r_y * 0.45),
		center + Vector2(_facing * (r_x + 4.0), 0.0),
		center + Vector2(_facing * r_x, r_y * 0.45),
		center + Vector2(0.0, r_y),
		center + Vector2(-_facing * r_x * 0.65, r_y * 0.35),
		center + Vector2(-_facing * r_x * 0.65, -r_y * 0.35),
		center + Vector2(0.0, -r_y),
	])
	draw_colored_polygon(
		PackedVector2Array(Array(shield_pts).slice(0, 7)),
		Color(primary_col.r, primary_col.g, primary_col.b, _aura_alpha * 0.16)
	)
	draw_polyline(shield_pts, primary_col, 2.2)

	# Forward angular parry crest
	var crest_pts := PackedVector2Array([
		center + Vector2(_facing * (r_x - 2.0), -18.0),
		center + Vector2(_facing * (r_x + 9.0), 0.0),
		center + Vector2(_facing * (r_x - 2.0), 18.0),
	])
	draw_polyline(crest_pts, accent_col, 2.5)


func request_state_animation(anim_name: StringName, spd_scale: float = 1.0) -> void:
	_target_anim = anim_name
	_target_anim_speed = spd_scale


func _update_visuals_and_animation_blending(delta: float) -> void:
	if sprite == null or sprite.sprite_frames == null:
		return

	var target_aura := 1.0 if (_is_blocking or _parry_flash_timer > 0.0) else 0.0
	_aura_alpha = move_toward(_aura_alpha, target_aura, delta * 9.5)

	# 1. Smooth feet-pivoted squash-and-stretch recovery
	var scale_blend := 1.0 - exp(-18.0 * delta)
	_visual_scale = _visual_scale.lerp(Vector2.ONE, scale_blend)
	sprite.scale = _visual_scale * sprite_scale

	# 2. Facing & velocity lean tilt (hard anti-moonwalk guard when not locked in active swing)
	if not is_dead and _combo_active_timer <= 0.0 and _hurt_knockback_timer <= 0.0 and not _is_dashing:
		var h_in := input_buffer.move_axis if input_buffer != null else 0.0
		if absf(h_in) > 0.05:
			_facing = signf(h_in)
		elif absf(velocity.x) > 10.0:
			_facing = signf(velocity.x)
	sprite.flip_h = _facing < 0.0
	if is_instance_valid(_slash_vfx_sprite):
		_slash_vfx_sprite.flip_h = _facing < 0.0
	var target_tilt := 0.0
	if _is_dashing:
		target_tilt = 0.075 * _facing
	elif _combo_active_timer > 0.0:
		target_tilt = 0.055 * _facing
	elif is_on_floor() and absf(velocity.x) > 150.0:
		target_tilt = 0.038 * _facing
	sprite.rotation = lerpf(sprite.rotation, target_tilt, 1.0 - exp(-15.0 * delta))

	# 3. Invincibility / Block Aura / Burnout Stagger tint
	if _burnout_stagger_timer > 0.0 and not is_dead:
		var pulse := 0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.055)
		sprite.modulate = Color(1.35, 0.45 + 0.30 * pulse, 0.50 + 0.25 * pulse, 1.0)
	elif _parry_flash_timer > 0.0 and not is_dead:
		sprite.modulate = Color(0.65, 1.0, 0.96, 1.0)
	elif _is_blocking and not is_dead:
		sprite.modulate = Color(0.84, 0.78, 1.0, 1.0)
	elif _invincibility_timer > 0.0 and not is_dead:
		var flash := 0.82 + 0.18 * sin(Time.get_ticks_msec() * 0.045)
		sprite.modulate = Color(flash, 0.94 + 0.06 * flash, 1.0, 1.0)
	elif not is_dead:
		sprite.modulate = Color.WHITE

	# 4. Ground shadow stretch during dash & air scale
	if is_instance_valid(_ground_shadow):
		var target_sh_scale := Vector2(1.95, 0.62) if _is_dashing else (Vector2.ONE if is_on_floor() else Vector2(0.72, 0.65))
		var sh_blend := 1.0 - exp(-16.0 * delta)
		_shadow_stretch = _shadow_stretch.lerp(target_sh_scale, sh_blend)
		_shadow_offset_x = lerpf(_shadow_offset_x, (-_facing * 12.0) if _is_dashing else 0.0, sh_blend)
		_ground_shadow.scale = _shadow_stretch
		_ground_shadow.position = Vector2(_shadow_offset_x, 0.0)
		_ground_shadow.visible = is_on_floor() or _is_dashing

	# 5. Dual-sprite cross-fade blending between state animations (zero hard cuts)
	if is_instance_valid(_blend_sprite) and _blend_alpha > 0.001:
		var blend_dur := maxf(config.anim_blend_time if config != null else 0.075, 0.015)
		_blend_alpha = maxf(0.0, _blend_alpha - delta / blend_dur)
		_blend_sprite.scale = sprite.scale
		_blend_sprite.rotation = sprite.rotation
		_blend_sprite.flip_h = sprite.flip_h
		_blend_sprite.modulate = Color(1.0, 1.0, 1.0, _blend_alpha * 0.65)
		if _blend_alpha <= 0.005:
			_blend_sprite.visible = false

	if _one_shot_animation_active:
		return

	sprite.speed_scale = _target_anim_speed
	if sprite.sprite_frames.has_animation(_target_anim) and sprite.animation != _target_anim:
		_start_crossfade_from_current()
		sprite.play(_target_anim)
		_motion_animation = _target_anim


func _start_crossfade_from_current() -> void:
	if not is_instance_valid(_blend_sprite) or sprite == null or sprite.sprite_frames == null:
		return
	var blend_dur := config.anim_blend_time if config != null else 0.075
	if blend_dur <= 0.005:
		return
	var prev_anim := sprite.animation
	if prev_anim.is_empty() or not sprite.sprite_frames.has_animation(prev_anim):
		return
	_blend_sprite.sprite_frames = sprite.sprite_frames
	_blend_sprite.animation = prev_anim
	_blend_sprite.frame = sprite.frame
	_blend_sprite.flip_h = sprite.flip_h
	_blend_sprite.scale = sprite.scale
	_blend_sprite.rotation = sprite.rotation
	_blend_alpha = 1.0
	_blend_sprite.modulate = Color(1.0, 1.0, 1.0, 0.65)
	_blend_sprite.visible = true


func _process_dead_physics(delta: float) -> void:
	if not is_on_floor():
		velocity.y = minf(velocity.y + config.get_fall_gravity() * delta, config.max_fall_speed)
	velocity.x = move_toward(velocity.x, 0.0, config.deceleration * 0.85 * delta)
	move_and_slide()


func _apply_squash_stretch(target: Vector2) -> void:
	if config != null and not config.enable_squash_stretch:
		return
	var intensity := config.squash_stretch_intensity if config != null else 1.0
	_visual_scale = Vector2.ONE.lerp(target, clampf(intensity, 0.0, 2.0))


func is_invincible() -> bool:
	return _invincibility_timer > 0.0 or _is_dashing


func is_dashing() -> bool:
	return _is_dashing


func is_blocking() -> bool:
	return _is_blocking


func is_in_parry_window() -> bool:
	return _is_blocking and _parry_window_timer > 0.0


func get_combo_step() -> int:
	return _combo_step


func get_state_name() -> StringName:
	if _is_blocking:
		return &"ParryAura" if _parry_window_timer > 0.0 else &"BlockAura"
	if _combo_active_timer > 0.0:
		return StringName("Combo%d" % _combo_step)
	return fsm.current_state_name if fsm != null else &"Idle"


func get_dash_cooldown_left() -> float:
	return _dash_cooldown_timer


func get_heal_cooldown_left() -> float:
	return _heal_cooldown_timer


func get_heal_charges() -> int:
	return current_heal_charges


func get_max_heal_charges() -> int:
	return max_heal_charges


func reset_heal_charges() -> void:
	current_heal_charges = max_heal_charges
	_heal_cooldown_timer = 0.0


func _emit_heal_blocked(reason: StringName) -> void:
	heal_blocked.emit(reason)
	var sm := get_node_or_null("/root/SoundManager")
	if sm != null and sm.has_method("play_ability_blocked"):
		sm.call("play_ability_blocked")


func try_heal() -> bool:
	if not InputMap.has_action("heal") or is_dead:
		return false
	if current_heal_charges <= 0:
		_emit_heal_blocked(&"no_charges")
		return false
	if _heal_cooldown_timer > 0.0:
		_emit_heal_blocked(&"cooldown")
		return false

	var level_node := get_parent()
	if level_node != null and "current_health" in level_node and "max_health" in level_node:
		var cur_hp := float(level_node.get("current_health"))
		var max_hp := float(level_node.get("max_health"))
		if cur_hp >= max_hp:
			_emit_heal_blocked(&"full_hp")
			if level_node.has_method("notify_heal_blocked_full"):
				level_node.call("notify_heal_blocked_full")
			return false
	elif current_health >= max_health:
		_emit_heal_blocked(&"full_hp")
		return false

	current_heal_charges = maxi(0, current_heal_charges - 1)
	current_health = mini(max_health, current_health + heal_amount)
	_heal_cooldown_timer = heal_cooldown
	play_heal_effect()
	heal_requested.emit(float(heal_amount), heal_cooldown)
	return true


func play_heal_effect() -> void:
	if is_instance_valid(_heal_fx) and _heal_fx.has_method("play"):
		_heal_fx.call("play")
	else:
		print("[Heal Debug] Note: HealFX child node not found; playing player 'heal' sprite animation.")
	# Only play the full-body 'heal' sprite animation if not mid-combo swing so attacking is never interrupted
	if _combo_active_timer <= 0.0 and not _is_dashing:
		play_optional_animation(&"heal")


func get_air_dashes_left() -> int:
	return _air_dashes_left


func play_hurt_reaction(knockback_dir: float = 0.0) -> void:
	if is_dead:
		return
	# Clear stagger cleanly if damaged so controls never deadlock
	_burnout_stagger_timer = 0.0
	_cancel_combo()
	if absf(knockback_dir) > 0.01:
		_facing = -signf(knockback_dir)
		velocity.x = knockback_dir * 210.0
		_hurt_knockback_timer = 0.16
	_invincibility_timer = maxf(_invincibility_timer, 0.25)
	play_hook_hurt(false)
	_update_run_loop_audio()


func take_damage(amount: float, knockback_dir: float = 0.0) -> void:
	if is_dead or is_invincible():
		return
	play_hurt_reaction(knockback_dir)


func play_death() -> void:
	if is_dead:
		return
	is_dead = true
	is_active = false
	_is_dashing = false
	_burnout_stagger_timer = 0.0
	clear_light_exposure()
	clear_water_drag()
	if is_shadow_form_active:
		is_shadow_form_active = false
		if is_instance_valid(shadow_ref):
			shadow_ref.call("snap_back_to_player", global_position)
	_stop_blocking()
	_cancel_combo()
	reset_combo_chain()
	if is_instance_valid(_active_arrow):
		_active_arrow.visible = false
	if is_instance_valid(_blend_sprite):
		_blend_sprite.visible = false
	play_hook_death()
	_update_run_loop_audio()
	# Note: noir_hero_template has no dedicated death sprite sheet; do not fake with scaling/fading.
	get_tree().create_timer(0.65).timeout.connect(func() -> void: death_animation_finished.emit())


func revive(spawn_pos: Vector2) -> void:
	is_dead = false
	_is_dashing = false
	_burnout_stagger_timer = 0.0
	is_shadow_form_active = false
	shadow_time_used = 0.0
	shadow_remaining_time = 0.0
	shadow_cooldown_remaining = 0.0
	shadow_cooldown_total = 0.0
	is_burnout_cooldown = false
	_cover_zones = 0
	_shadow_strike_cd_timer = 0.0
	clear_light_exposure()
	clear_water_drag()
	if is_instance_valid(shadow_ref) and shadow_ref.has_method("clear_light_exposure"):
		shadow_ref.call("clear_light_exposure")
	_stop_blocking()
	_cancel_combo()
	reset_combo_chain()
	global_position = spawn_pos
	velocity = Vector2.ZERO
	_visual_scale = Vector2.ONE
	_shadow_stretch = Vector2.ONE
	_one_shot_animation_active = false
	_one_shot_animation_name = &""
	_invincibility_timer = 0.0
	_dash_cooldown_timer = 0.0
	_heal_cooldown_timer = 0.0
	current_health = max_health
	current_heal_charges = max_heal_charges
	_combo_step = 0
	refill_air_dashes()
	if input_buffer != null:
		input_buffer.clear_all()
	if fsm != null:
		fsm.transition_to(&"Idle", {}, true)
	if sprite != null:
		sprite.scale = Vector2.ONE * sprite_scale
		sprite.rotation = 0.0
		sprite.modulate = Color.WHITE
		sprite.speed_scale = 1.0
		sprite.visible = true
	if is_instance_valid(shadow_ref):
		shadow_ref.call("restore_after_revive", spawn_pos + Vector2(-42.0 * _facing, -32.0))
	set_active(true)


# ============================================================================
# SHADOW FORM CONTROLLER: SCALED EARLY-RETURN COOLDOWN & BURNOUT SYSTEM
# ============================================================================
func _setup_shadow_switch_fx() -> void:
	if not ResourceLoader.exists(SHADOW_SWITCH_FX_SCENE_PATH):
		return
	var packed := load(SHADOW_SWITCH_FX_SCENE_PATH) as PackedScene
	if packed == null:
		return
	_shadow_switch_fx = packed.instantiate() as Node2D
	_shadow_switch_fx.name = "ShadowSwitchFX"
	add_child(_shadow_switch_fx)


func bind_shadow(shadow_node: CharacterBody2D) -> void:
	shadow_ref = shadow_node
	if is_instance_valid(shadow_ref):
		shadow_ref.set("player_ref", self)


func compute_early_return_cooldown(time_used: float) -> float:
	return clampf(
		early_return_base_cd + (early_return_time_scale * maxf(time_used, 0.0)),
		early_return_min_cd,
		early_return_max_cd
	)


func is_burnout_staggered() -> bool:
	return _burnout_stagger_timer > 0.0


var _cover_tween: Tween = null


func set_in_cover(entered: bool) -> void:
	var was_in := _cover_zones > 0
	_cover_zones = maxi(0, _cover_zones + (1 if entered else -1))
	var now_in := _cover_zones > 0
	if was_in != now_in:
		_update_cover_silhouette_visual(now_in)


func _update_cover_silhouette_visual(in_cover_now: bool) -> void:
	if not is_instance_valid(sprite) or is_dead:
		return
	if _cover_tween and _cover_tween.is_valid():
		_cover_tween.kill()
	var target_mod := Color(0.58, 0.66, 0.72, 0.94) if in_cover_now else (Color(1.24, 1.16, 0.92, 1.0) if is_light_suppressed else Color.WHITE)
	var target_scale := Vector2(2.04, 1.88) if in_cover_now else Vector2(2.0, 2.0)
	_cover_tween = create_tween().set_parallel(true)
	_cover_tween.tween_property(sprite, "modulate", target_mod, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_cover_tween.tween_property(sprite, "scale", target_scale, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func is_in_cover() -> bool:
	return _cover_zones > 0


func trigger_interact() -> bool:
	if is_dead or not is_active or is_burnout_staggered() or not is_inside_tree():
		return false
	var origin := global_position + Vector2(0.0, -32.0)
	var best_node: Node2D = null
	var best_dist := 78.0
	for n in get_tree().get_nodes_in_group("interactables"):
		if not (n is Node2D) or not is_instance_valid(n) or not n.has_method("try_interact"):
			continue
		var d := (n as Node2D).global_position.distance_to(origin)
		if d <= best_dist:
			best_dist = d
			best_node = n as Node2D
	if best_node != null:
		var res = best_node.call("try_interact", self)
		if res is Dictionary:
			return bool(res.get("success", false))
	return false


func get_shadow_hud_state() -> Dictionary:
	return {
		"enabled": shadow_form_enabled and is_instance_valid(shadow_ref),
		"active": is_shadow_form_active,
		"remaining": shadow_remaining_time,
		"max_duration": max_shadow_duration,
		"cooldown": shadow_cooldown_remaining,
		"cooldown_total": shadow_cooldown_total,
		"is_burnout": is_burnout_cooldown,
		"staggered": _burnout_stagger_timer > 0.0,
	}


func _create_light_warning_indicator() -> void:
	_light_warn_label = Label.new()
	_light_warn_label.name = "LightWarningLabel"
	_light_warn_label.text = "! LIGHT SEALED"
	_light_warn_label.position = Vector2(-56.0, -96.0)
	_light_warn_label.size = Vector2(112.0, 16.0)
	_light_warn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_light_warn_label.add_theme_font_size_override("font_size", 10)
	_light_warn_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.54, 1.0))
	_light_warn_label.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.02, 0.96))
	_light_warn_label.add_theme_constant_override("outline_size", 3)
	_light_warn_label.visible = false
	_light_warn_label.z_index = 14
	add_child(_light_warn_label)


func set_light_exposure(source_id: int, exposed: bool) -> void:
	if exposed:
		_light_suppressor_ids[source_id] = true
	else:
		_light_suppressor_ids.erase(source_id)
	is_light_suppressed = not _light_suppressor_ids.is_empty()
	if is_instance_valid(_light_warn_label):
		_light_warn_label.visible = is_light_suppressed and not is_dead
	if is_instance_valid(sprite) and not is_dead:
		if is_light_suppressed:
			sprite.modulate = Color(1.24, 1.16, 0.92, 1.0)
		elif is_in_cover():
			sprite.modulate = Color(0.58, 0.66, 0.72, 0.94)
		elif _burnout_stagger_timer <= 0.0:
			sprite.modulate = Color.WHITE


func clear_light_exposure() -> void:
	_light_suppressor_ids.clear()
	is_light_suppressed = false
	if is_instance_valid(_light_warn_label):
		_light_warn_label.visible = false
	if is_instance_valid(sprite) and not is_dead and _burnout_stagger_timer <= 0.0:
		sprite.modulate = Color(0.58, 0.66, 0.72, 0.94) if is_in_cover() else Color.WHITE


func set_water_drag(source_id: int, mult: float) -> void:
	if mult >= 0.999:
		_water_drag_sources.erase(source_id)
	else:
		_water_drag_sources[source_id] = clampf(mult, 0.35, 1.0)
	_recompute_water_drag()


func clear_water_drag() -> void:
	_water_drag_sources.clear()
	_water_drag_mult = 1.0


func get_water_drag_multiplier() -> float:
	return _water_drag_mult


func _recompute_water_drag() -> void:
	var lowest := 1.0
	for v in _water_drag_sources.values():
		lowest = minf(lowest, float(v))
	_water_drag_mult = lowest


## Synchronous live flashlight & searchlight suppression query across ALL alive guards & overhead hazards.
## Eliminates 1-frame _physics_process race conditions and enforces multi-guard / searchlight cross-light blocking.
func is_currently_light_suppressed(world_pos: Vector2 = Vector2.INF, in_cover: bool = false) -> bool:
	if not is_inside_tree():
		return is_light_suppressed
	var query_pos := world_pos
	if query_pos == Vector2.INF:
		query_pos = global_position + Vector2(0.0, -32.0)
	var seen: Dictionary = {}
	for group_name in ["night_watchers", "enemies", "light_hazards"]:
		for node in get_tree().get_nodes_in_group(group_name):
			if not is_instance_valid(node):
				continue
			var iid := node.get_instance_id()
			if seen.has(iid):
				continue
			seen[iid] = true
			if "is_dead" in node and bool(node.get("is_dead")):
				continue
			if node.has_method("is_position_in_flashlight"):
				if bool(node.call("is_position_in_flashlight", query_pos, in_cover)):
					return true
			if node.has_method("is_position_in_searchlight"):
				if bool(node.call("is_position_in_searchlight", query_pos, in_cover)):
					return true
	return false


func _is_ui_blocking_mouse_attack() -> bool:
	if not is_inside_tree() or get_tree() == null:
		return true
	if get_tree().has_meta(&"suppress_initial_click_until_msec"):
		if Time.get_ticks_msec() < int(get_tree().get_meta(&"suppress_initial_click_until_msec")):
			return true
	if get_tree().paused or TutorialMessageUi.is_consuming_clicks:
		return true
	var pm := get_node_or_null("/root/PauseManager")
	if pm != null and "is_paused" in pm and bool(pm.get("is_paused")):
		return true
	var hud_node := get_tree().root.find_child("GameHUD", true, false)
	if is_instance_valid(hud_node):
		if bool(hud_node.get("_death_active")) or bool(hud_node.get("_cutscene_active")):
			return true
	var vp := get_viewport()
	if vp != null:
		var hovered := vp.gui_get_hovered_control()
		if is_instance_valid(hovered) and hovered.is_visible_in_tree():
			if hovered is BaseButton or hovered is Range or hovered is LineEdit or hovered is TextEdit or hovered.mouse_filter == Control.MOUSE_FILTER_STOP:
				return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and (event as InputEventKey).echo:
		return
	if InputMap.has_action("switch_control") and event.is_action_pressed("switch_control", false):
		get_viewport().set_input_as_handled()
		try_toggle_shadow_form()
		return
	var is_left_click_attack := (
		(InputMap.has_action("shadow_attack") and event.is_action_pressed("shadow_attack", false))
		or (InputMap.has_action("attack") and event.is_action_pressed("attack", false))
	)
	if is_left_click_attack:
		# Strictly allow MOUSE_BUTTON_LEFT only (never Space or stray UI clicks)
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			if _is_ui_blocking_mouse_attack():
				return
			if not is_dead:
				get_viewport().set_input_as_handled()
				try_shadow_strike()
		return
	if InputMap.has_action("interact") and event.is_action_pressed("interact", false):
		if is_active and not is_shadow_form_active and not is_dead and not is_burnout_staggered():
			if trigger_interact():
				get_viewport().set_input_as_handled()


func reset_combo_chain() -> void:
	combo_step = 0
	_combo_step = 0
	combo_index = 0
	combo_window_timer = 0.0
	attack_cooldown_timer = 0.0
	_combo_queued = false
	_combo_lunge_vx = 0.0
	_combo_active_timer = 0.0
	_hit_targets_this_swing.clear()
	is_attacking = false
	if _one_shot_animation_name in [&"combo_1", &"combo_2", &"combo_3", &"attack"]:
		_one_shot_animation_active = false
		_one_shot_animation_name = &""


func try_shadow_strike() -> bool:
	if is_dead or _burnout_stagger_timer > 0.0:
		reset_combo_chain()
		return false

	# 1. Synchronous Flashlight & Searchlight Power Suppression check on the active form
	if is_shadow_form_active:
		if not is_instance_valid(shadow_ref):
			reset_combo_chain()
			return false
		var s_origin := shadow_ref.global_position + Vector2(0.0, -36.0)
		var shadow_lit := bool(shadow_ref.get("is_light_suppressed")) or is_currently_light_suppressed(s_origin, false)
		if shadow_lit:
			reset_combo_chain()
			shadow_activation_blocked.emit(&"light_suppressed")
			var sm := get_node_or_null("/root/SoundManager")
			if sm != null and sm.has_method("play_ability_blocked"):
				sm.call("play_ability_blocked")
			return false
	else:
		if not is_active:
			return false
		var h_origin := global_position + Vector2(0.0, -32.0)
		var human_lit := is_light_suppressed or is_currently_light_suppressed(h_origin, is_in_cover())
		if human_lit:
			reset_combo_chain()
			shadow_activation_blocked.emit(&"light_suppressed")
			var sm := get_node_or_null("/root/SoundManager")
			if sm != null and sm.has_method("play_ability_blocked"):
				sm.call("play_ability_blocked")
			return false

	# 2. Input buffering during recovery of Hit 1 or Hit 2 (queues next combo step smoothly!)
	if attack_cooldown_timer > 0.0:
		if combo_step in [1, 2]:
			_combo_queued = true
		return false

	# 3. Advance 3-Hit Combo Step (1 -> 2 -> 3 -> resets to 0 after finisher recovery)
	if combo_window_timer > 0.0 and combo_step in [1, 2]:
		combo_step += 1
	else:
		combo_step = 1
	_combo_step = combo_step
	combo_index = combo_step - 1
	_combo_queued = false
	_hit_targets_this_swing.clear()
	_combo_hit_emitted = true
	is_attacking = true

	var lunge_spd: float = 65.0 if combo_step == 1 else (95.0 if combo_step == 2 else 130.0)
	var reach_mult: float = 1.0 if combo_step == 1 else (1.08 if combo_step == 2 else 1.18)
	var step_reach: float = shadow_strike_reach * reach_mult
	var swing_cd: float = 0.24 if combo_step == 1 else (0.27 if combo_step == 2 else 0.44)
	var follow_win: float = 0.42 if combo_step == 1 else (0.45 if combo_step == 2 else 0.0)
	var pitch: float = 1.0 if combo_step == 1 else (1.12 if combo_step == 2 else 0.86)

	attack_cooldown_timer = swing_cd
	combo_window_timer = (swing_cd + follow_win) if follow_win > 0.0 else 0.0
	_shadow_strike_cd_timer = swing_cd

	# Play pitch-shifted swing SFX for unmistakable 3-hit rhythm
	var sm_swing := get_node_or_null("/root/SoundManager")
	var swing_stream: AudioStream = attack1_sound if combo_step == 1 else (attack2_sound if combo_step == 2 else attack3_sound)
	if sm_swing != null and swing_stream != null and sm_swing.has_method("play_sfx"):
		sm_swing.call("play_sfx", swing_stream, -5.0 if combo_step < 3 else -2.5, pitch - 0.02, pitch + 0.02, &"SFX")

	if is_shadow_form_active:
		var s_facing := float(shadow_ref.call("get_facing")) if shadow_ref.has_method("get_facing") else _facing
		var s_origin2 := shadow_ref.global_position + Vector2(0.0, -36.0)
		last_combo_lunge_vx = s_facing * lunge_spd
		shadow_ref.velocity.x = last_combo_lunge_vx
		shadow_ref.call("queue_attack")
		shadow_strike_executed.emit(s_origin2, s_facing, step_reach, true)
		return true

	# Human Form 3-Hit Combo execution (distinct animation, slash VFX strip, squash-stretch, forward lunge)
	if input_buffer != null and absf(input_buffer.move_axis) > 0.1:
		_facing = signf(input_buffer.move_axis)
	last_combo_lunge_vx = _facing * lunge_spd
	_combo_lunge_vx = last_combo_lunge_vx
	_combo_active_timer = 0.16 if combo_step == 1 else (0.18 if combo_step == 2 else 0.24)
	velocity.x = last_combo_lunge_vx

	var anim_name := StringName("combo_%d" % combo_step)
	play_optional_animation(anim_name)
	if is_instance_valid(_slash_vfx_sprite) and _slash_vfx_sprite.sprite_frames != null and _slash_vfx_sprite.sprite_frames.has_animation(anim_name):
		_slash_vfx_sprite.flip_h = _facing < 0.0
		_slash_vfx_sprite.visible = true
		_slash_vfx_sprite.frame = 0
		_slash_vfx_sprite.play(anim_name)
	_apply_squash_stretch(Vector2(1.12, 0.92) if combo_step == 1 else (Vector2(1.16, 0.88) if combo_step == 2 else Vector2(1.24, 0.82)))

	var h_origin2 := global_position + Vector2(0.0, -32.0)
	shadow_strike_executed.emit(h_origin2, _facing, step_reach, false)
	return true


func try_toggle_shadow_form() -> bool:
	if is_dead or not shadow_form_enabled or not is_instance_valid(shadow_ref):
		return false

	# Case A: Manual Return while Shadow Form is active
	if is_shadow_form_active:
		exit_shadow_form_manual()
		return true

	# Cannot activate during cutscene / inactive non-staggered state
	if not is_active and _burnout_stagger_timer <= 0.0:
		return false

	# Synchronous Flashlight Power Suppression seals Shadow Form while Human is exposed to any beam
	var h_origin := global_position + Vector2(0.0, -32.0)
	if is_light_suppressed or is_currently_light_suppressed(h_origin, is_in_cover()):
		shadow_activation_blocked.emit(&"light_suppressed")
		var sm := get_node_or_null("/root/SoundManager")
		if sm != null and sm.has_method("play_ability_blocked"):
			sm.call("play_ability_blocked")
		return false

	# Blocked activation during cooldown or burnout stagger
	if _burnout_stagger_timer > 0.0 or shadow_cooldown_remaining > 0.0:
		var reason: StringName = &"burnout" if is_burnout_cooldown else (&"stagger" if _burnout_stagger_timer > 0.0 else &"cooldown")
		shadow_activation_blocked.emit(reason)
		var sm := get_node_or_null("/root/SoundManager")
		if sm != null and sm.has_method("play_ability_blocked"):
			sm.call("play_ability_blocked")
		return false

	return enter_shadow_form()


func enter_shadow_form() -> bool:
	if is_dead or is_shadow_form_active or not is_instance_valid(shadow_ref):
		return false
	is_shadow_form_active = true
	shadow_time_used = 0.0
	shadow_remaining_time = max_shadow_duration
	is_burnout_cooldown = false

	# Human stops accepting movement/attack input (still obeys gravity if midair and stays vulnerable)
	set_active(false)

	# Activate Shadow right beside the Human
	shadow_ref.visible = true
	shadow_ref.set_physics_process(true)
	shadow_ref.set_process(true)
	shadow_ref.global_position = global_position + Vector2(_facing * 24.0, -8.0)
	shadow_ref.velocity = Vector2.ZERO
	shadow_ref.call("set_facing", _facing)
	shadow_ref.call("set_active", true)

	if is_instance_valid(_shadow_switch_fx) and _shadow_switch_fx.has_method("play_quick_rift"):
		_shadow_switch_fx.call("play_quick_rift", "out")

	shadow_form_entered.emit()
	return true


func exit_shadow_form_manual() -> void:
	if not is_shadow_form_active:
		return
	var applied_cd := compute_early_return_cooldown(shadow_time_used)
	is_shadow_form_active = false
	shadow_remaining_time = 0.0
	shadow_cooldown_remaining = applied_cd
	shadow_cooldown_total = applied_cd
	is_burnout_cooldown = false

	if is_instance_valid(shadow_ref):
		shadow_ref.call("set_active", false)

	if is_instance_valid(_shadow_switch_fx) and _shadow_switch_fx.has_method("play_quick_rift"):
		_shadow_switch_fx.call("play_quick_rift", "in")

	if not is_dead:
		set_active(true)

	shadow_form_exited.emit(false, applied_cd)


func _trigger_shadow_burnout() -> void:
	if not is_shadow_form_active:
		return
	is_shadow_form_active = false
	shadow_remaining_time = 0.0
	shadow_cooldown_remaining = burnout_cooldown
	shadow_cooldown_total = burnout_cooldown
	is_burnout_cooldown = true

	# 1. Violent Snap-Back of Shadow to Human's position
	if is_instance_valid(shadow_ref):
		shadow_ref.call("snap_back_to_player", global_position)
		shadow_ref.call("play_reaction")

	# 2. Return control to Human with 0.6s Burnout Stagger
	if not is_dead:
		set_active(true)
		_burnout_stagger_timer = burnout_stagger_duration
		_apply_squash_stretch(Vector2(1.22, 0.80))

	# 3. Expanding alert ring visual + sharp burnout audio cue
	_spawn_burnout_alert_ring()
	var sm := get_node_or_null("/root/SoundManager")
	if sm != null and sm.has_method("play_shadow_burnout"):
		sm.call("play_shadow_burnout")

	# 4. Alert all active enemies within burnout_alert_radius (220 px)
	_alert_nearby_enemies(global_position, burnout_alert_radius)

	shadow_burnout_triggered.emit(global_position, burnout_alert_radius)
	shadow_form_exited.emit(true, burnout_cooldown)


func _spawn_burnout_alert_ring() -> void:
	if not is_inside_tree():
		return
	var ring := Line2D.new()
	ring.name = "ShadowBurnoutAlertRing"
	ring.width = 4.0
	ring.default_color = Color(0.95, 0.24, 0.36, 0.92)
	ring.z_index = 12
	var pts := PackedVector2Array()
	var segs := 32
	for i in range(segs + 1):
		var a := float(i) / float(segs) * TAU
		pts.append(Vector2(cos(a), sin(a)) * 12.0)
	ring.points = pts
	ring.global_position = global_position + Vector2(0.0, -32.0)
	ring.scale = Vector2.ONE
	get_parent().add_child(ring)

	var target_scale := burnout_alert_radius / 12.0
	var tw := ring.create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector2(target_scale, target_scale), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(ring, "modulate:a", 0.0, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(ring.queue_free)


func _alert_nearby_enemies(alert_origin: Vector2, radius: float) -> void:
	if not is_inside_tree():
		return
	var seen: Dictionary = {}
	for group_name in ["enemies", "enemy"]:
		for node in get_tree().get_nodes_in_group(group_name):
			if not (node is Node2D) or not is_instance_valid(node):
				continue
			var iid := node.get_instance_id()
			if seen.has(iid):
				continue
			seen[iid] = true
			if (node as Node2D).global_position.distance_to(alert_origin) <= radius:
				if node.has_method("on_shadow_burnout_alert"):
					node.call("on_shadow_burnout_alert", alert_origin)


func get_facing() -> float:
	return _facing


func set_facing(dir: float) -> void:
	if absf(dir) > 0.01:
		_facing = signf(dir)
		if sprite != null:
			sprite.flip_h = _facing < 0.0


func set_active(value: bool) -> void:
	if is_dead and value:
		return
	is_active = value
	if not value:
		velocity.x = 0.0
		_is_dashing = false
		_stop_blocking()
		_cancel_combo()
		if input_buffer != null:
			input_buffer.clear_all()
		if sprite != null:
			sprite.rotation = 0.0
			sprite.speed_scale = 1.0
		if not is_dead:
			if fsm != null:
				fsm.transition_to(&"Idle", {}, true)
			_play_idle_animation()
	_update_run_loop_audio()
	if is_instance_valid(_active_arrow):
		_active_arrow.visible = value and not is_dead
	if sprite != null:
		sprite.modulate = Color(0.58, 0.66, 0.72, 0.94) if is_in_cover() else Color.WHITE


func _play_idle_animation() -> void:
	_one_shot_animation_active = false
	_one_shot_animation_name = &""
	if animation_player != null and animation_player.is_playing():
		animation_player.stop()
	if sprite == null or sprite.sprite_frames == null:
		return
	if sprite.sprite_frames.has_animation(&"idle"):
		sprite.speed_scale = 1.0
		sprite.play(&"idle")
		_motion_animation = &"idle"
		_target_anim = &"idle"


func _on_sprite_animation_finished() -> void:
	if sprite == null:
		return
	if is_attacking and sprite.animation in [&"combo_1", &"combo_2", &"combo_3", &"attack"]:
		_finish_current_attack_swing()
	if _one_shot_animation_active and sprite.animation == _one_shot_animation_name:
		_one_shot_animation_active = false
		_one_shot_animation_name = &""


func _on_animation_player_finished(animation_name: StringName) -> void:
	if _one_shot_animation_active and animation_name == _one_shot_animation_name:
		_one_shot_animation_active = false
		_one_shot_animation_name = &""


func play_optional_animation(animation_name: StringName) -> bool:
	if is_dead:
		return false
	var is_one_shot: bool = animation_name in [&"attack", &"combo_1", &"combo_2", &"combo_3", &"heal", &"transform"]
	if animation_player != null and animation_player.has_animation(animation_name):
		animation_player.play(animation_name)
		if is_one_shot:
			_one_shot_animation_active = true
			_one_shot_animation_name = animation_name
		_motion_animation = &""
		return true

	if sprite == null or sprite.sprite_frames == null or not sprite.sprite_frames.has_animation(animation_name):
		return false

	if is_one_shot:
		if sprite.sprite_frames.get_frame_count(animation_name) < 2:
			return false
		sprite.sprite_frames.set_animation_loop(animation_name, false)
		_one_shot_animation_active = true
		_one_shot_animation_name = animation_name

	_start_crossfade_from_current()
	sprite.speed_scale = 1.0
	sprite.play(animation_name)
	return true
