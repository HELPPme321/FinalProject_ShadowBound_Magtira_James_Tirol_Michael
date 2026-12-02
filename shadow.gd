extends CharacterBody2D
## Shadow Wraith Controller (Steps 2, 3, 4, 5):
## - Uses the purple Shadow Familiar sprite atlas.
##   with consistent (160, 128) core pivot.
## - Modular 4-state machine (Follow, Controlled, Attack, Phase) in res://scripts/shadow_states/.
## - Floating spring-damper follow physics, gentle bobbing, directional travel stretch, and
##   smooth dual-sprite cross-fade transitions with zero hard cuts.
## - Wall phasing only through designated phase walls (layer 5 / bit 16, group 'phase_wall')
##   via collision layer/mask swap.

signal state_changed(previous_state: StringName, new_state: StringName)
signal phase_started(world_pos: Vector2, direction: Vector2)
signal phase_ended(world_pos: Vector2)
signal attack_burst_triggered(world_pos: Vector2, facing_dir: float)

const DEFAULT_CONFIG_PATH := "res://resources/movement_config.tres"
const CORE_OFFSET_Y: float = -36.0
const LAYER_WORLD: int = 1
const LAYER_SHADOW: int = 4
const LAYER_ONE_WAY: int = 8
const LAYER_PHASE_WALLS: int = 16
const LAYER_SHADOW_PHASING: int = 32
const LAYER_SHADOW_GRATES: int = 64 # Layer 7: Chain-link fences, vents & grates (Shadow ignores)

@export var config: MovementConfig
@export_range(0.1, 1.0, 0.05) var alpha_when_idle: float = 0.88

@export_group("Shadow Movement & Tether")
@export var shadow_free_float: bool = true
@export var shadow_move_speed: float = 180.0
@export var max_tether_distance: float = 360.0

var fsm: ShadowStateMachine
var player_ref: CharacterBody2D
var is_active: bool = false
var _dissolving: bool = false
var _facing: float = 1.0
var _hover_time: float = 0.0
var _input_dir: Vector2 = Vector2.ZERO
var _is_surging: bool = false
var _dash_stretching: bool = false
var _attack_queued: bool = false
var _phase_cooldown_timer: float = 0.0
var _candidate_phase_dir: Vector2 = Vector2.RIGHT
var _cached_phase_walls: Array[Node2D] = []
var _phase_walls_cached: bool = false
var _light_sear_ids: Dictionary = {}
var is_light_suppressed: bool = false
var _sear_sfx_timer: float = 0.0
var _reaction_time: float = 0.0
var _was_seared := false

# Visual & cross-fade blending state
var _active_arrow: Polygon2D
var _blend_sprite: AnimatedSprite2D
var _blend_alpha: float = 0.0
var _target_anim: StringName = &"idle"
var _target_anim_speed: float = 1.0
var _visual_scale: Vector2 = Vector2(0.32, 0.32)
var _visual_rot: float = 0.0

@onready var sprite: AnimatedSprite2D = get_node_or_null("Sprite2D") as AnimatedSprite2D
@onready var collision_shape: CollisionShape2D = get_node_or_null("CollisionShape2D") as CollisionShape2D


func _ready() -> void:
	if config == null:
		if ResourceLoader.exists(DEFAULT_CONFIG_PATH):
			config = load(DEFAULT_CONFIG_PATH) as MovementConfig
		else:
			config = MovementConfig.new()

	add_to_group("shadow")
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING if shadow_free_float else CharacterBody2D.MOTION_MODE_GROUNDED
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	if sprite == null:
		push_error("Shadow requires an AnimatedSprite2D child named Sprite2D.")
		return

	var base_s := config.shadow_sprite_scale if config != null else 0.32
	_visual_scale = Vector2(base_s, base_s)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.centered = true
	sprite.offset = Vector2.ZERO
	sprite.position = Vector2(0.0, CORE_OFFSET_Y)
	sprite.scale = _visual_scale

	if collision_shape != null:
		collision_shape.position = Vector2(0.0, CORE_OFFSET_Y)

	_create_blend_sprite()
	_create_active_indicator()

	fsm = ShadowStateMachine.new()
	fsm.setup(self, config)
	fsm.state_changed.connect(_on_fsm_state_changed)

	set_active(false)


func _exit_tree() -> void:
	if fsm != null:
		fsm.teardown()
		fsm = null
	player_ref = null
	_cached_phase_walls.clear()


func _get_phase_walls() -> Array[Node2D]:
	if not _phase_walls_cached:
		_cached_phase_walls.clear()
		if is_inside_tree():
			for n in get_tree().get_nodes_in_group("phase_wall"):
				if n is Node2D:
					_cached_phase_walls.append(n as Node2D)
			_phase_walls_cached = true
	return _cached_phase_walls


func _on_fsm_state_changed(prev_state: StringName, next_state: StringName) -> void:
	state_changed.emit(prev_state, next_state)


func _create_blend_sprite() -> void:
	_blend_sprite = AnimatedSprite2D.new()
	_blend_sprite.name = "BlendSprite2D"
	_blend_sprite.sprite_frames = sprite.sprite_frames
	_blend_sprite.centered = true
	_blend_sprite.offset = Vector2.ZERO
	_blend_sprite.position = sprite.position
	_blend_sprite.scale = sprite.scale
	_blend_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_blend_sprite.visible = false
	add_child(_blend_sprite)
	move_child(_blend_sprite, sprite.get_index())


func _create_active_indicator() -> void:
	_active_arrow = Polygon2D.new()
	_active_arrow.name = "ActiveArrow"
	_active_arrow.polygon = PackedVector2Array([
		Vector2(-6.0, -86.0),
		Vector2(6.0, -86.0),
		Vector2(0.0, -74.0)
	])
	_active_arrow.color = Color("#b28cff")
	_active_arrow.z_index = 10
	add_child(_active_arrow)


func set_light_exposure(source_id: int, exposed: bool) -> void:
	if exposed:
		_light_sear_ids[source_id] = true
	else:
		_light_sear_ids.erase(source_id)
	is_light_suppressed = not _light_sear_ids.is_empty()


func clear_light_exposure() -> void:
	_light_sear_ids.clear()
	is_light_suppressed = false


func is_in_light() -> bool:
	return is_light_suppressed


func _unhandled_input(event: InputEvent) -> void:
	if not is_active or _dissolving:
		return
	if event is InputEventKey and (event as InputEventKey).echo:
		return
	if InputMap.has_action("interact") and event.is_action_pressed("interact", false):
		if trigger_interact():
			get_viewport().set_input_as_handled()
		return
	var is_left_click_attack := (
		(InputMap.has_action("shadow_attack") and event.is_action_pressed("shadow_attack", false))
		or (InputMap.has_action("attack") and event.is_action_pressed("attack", false))
	)
	if is_left_click_attack:
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			if is_instance_valid(player_ref):
				if player_ref.has_method("_is_ui_blocking_mouse_attack") and bool(player_ref.call("_is_ui_blocking_mouse_attack")):
					return
				if player_ref.has_method("try_shadow_strike"):
					player_ref.call("try_shadow_strike")
					get_viewport().set_input_as_handled()


func trigger_interact() -> bool:
	if not is_active or _dissolving or not is_inside_tree():
		return false
	var origin := global_position + Vector2(0.0, CORE_OFFSET_Y)
	var best_node: Node2D = null
	var best_dist := 76.0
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
			return bool(res.get("success", false)) or res.get("reason", &"") == &"requires_physical_form"
	return false


# ============================================================================
# RENDER STEP (_process): Input sampling, bobbing, travel stretch & cross-fade
# ============================================================================
func _process(delta: float) -> void:
	_hover_time += delta

	if is_active and not _dissolving:
		_input_dir = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		_is_surging = InputMap.has_action("dash") and Input.is_action_pressed("dash")
	else:
		_input_dir = Vector2.ZERO
		_is_surging = false

	if not _dissolving and fsm != null:
		fsm.render_update(delta)

	_reaction_time = maxf(0.0, _reaction_time - delta)
	var seared := is_active and is_light_suppressed
	if seared and not _was_seared:
		play_reaction()
	_was_seared = seared
	_update_visuals_and_blending(delta)

	# Crackling light-sear flicker & audio cue while Shadow is caught inside a flashlight beam
	if is_active and is_light_suppressed and is_instance_valid(sprite):
		var flicker := 0.55 + 0.45 * absf(sin(_hover_time * 34.0))
		sprite.modulate = Color(1.16, 1.16, 1.16, flicker)
		_sear_sfx_timer -= delta
		if _sear_sfx_timer <= 0.0:
			_sear_sfx_timer = 0.28
			var sm := get_node_or_null("/root/SoundManager")
			if sm != null and sm.has_method("play_shadow_warning_tick"):
				sm.call("play_shadow_warning_tick")
	else:
		_sear_sfx_timer = 0.0


# ============================================================================
# FIXED PHYSICS STEP (_physics_process): State machine physics & move_and_slide
# ============================================================================
func _physics_process(delta: float) -> void:
	if _phase_cooldown_timer > 0.0:
		_phase_cooldown_timer = maxf(0.0, _phase_cooldown_timer - delta)

	if _dissolving:
		velocity = velocity.move_toward(Vector2.ZERO, 1200.0 * delta)
		move_and_slide()
		return

	if fsm != null:
		fsm.physics_update(delta)

	move_and_slide()
	_clamp_to_human_tether()


func _clamp_to_human_tether() -> void:
	if not is_active or not is_instance_valid(player_ref) or max_tether_distance <= 0.0:
		return
	var anchor := player_ref.global_position
	var offset := global_position - anchor
	var dist := offset.length()
	if dist > max_tether_distance:
		var dir := offset / dist
		global_position = anchor + dir * max_tether_distance
		var outward := velocity.dot(dir)
		if outward > 0.0:
			velocity -= dir * outward


func snap_back_to_player(target_pos: Vector2 = Vector2.INF) -> void:
	global_position = get_follow_target_position() if target_pos == Vector2.INF else target_pos
	velocity = Vector2.ZERO
	_input_dir = Vector2.ZERO
	set_active(false)
	if fsm != null:
		fsm.transition_to(&"Follow", {}, true)


# ============================================================================
# STATE MACHINE HELPERS & COLLISION LAYER SWAP FOR DESIGNATED PHASE WALLS
# ============================================================================
func get_state_name() -> StringName:
	return fsm.current_state_name if fsm != null else &"Follow"


func get_facing() -> float:
	return _facing


func set_facing(dir_x: float) -> void:
	if absf(dir_x) > 0.01:
		_facing = signf(dir_x)


func sync_facing_with_player() -> void:
	if is_instance_valid(player_ref) and player_ref.has_method("get_facing"):
		_facing = float(player_ref.call("get_facing"))


func get_input_vector() -> Vector2:
	return _input_dir


func get_follow_target_position() -> Vector2:
	if not is_instance_valid(player_ref):
		return global_position
	var p_facing := float(player_ref.call("get_facing")) if player_ref.has_method("get_facing") else 1.0
	var offset_cfg := config.shadow_follow_offset if config != null else Vector2(-42.0, -32.0)
	var trail_extra := (-18.0 * p_facing) if _dash_stretching else 0.0
	var side_offset := Vector2(-absf(offset_cfg.x) * p_facing + trail_extra, offset_cfg.y)
	return player_ref.global_position + side_offset


func apply_companion_collision_layers() -> void:
	collision_layer = LAYER_SHADOW
	collision_mask = 0


func apply_controlled_collision_layers() -> void:
	collision_layer = LAYER_SHADOW
	# Collides with World (1) and Phase Walls (16), explicitly IGNORES ShadowGrates (64)
	if shadow_free_float:
		collision_mask = LAYER_WORLD | LAYER_PHASE_WALLS
	else:
		collision_mask = LAYER_WORLD | LAYER_ONE_WAY | LAYER_PHASE_WALLS


func apply_controlled_physics(delta: float) -> void:
	var acc := config.shadow_acceleration if config != null else 2200.0
	var dec := config.shadow_deceleration if config != null else 2600.0
	var t_boost := config.shadow_turn_boost if config != null else 1.55
	var target_speed := shadow_move_speed

	if shadow_free_float:
		if motion_mode != CharacterBody2D.MOTION_MODE_FLOATING:
			motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
			apply_controlled_collision_layers()
		if _input_dir.length_squared() > 0.001:
			if absf(_input_dir.x) > 0.05:
				_facing = signf(_input_dir.x)
			var is_turning := velocity.dot(_input_dir) < -20.0
			var step_acc := (acc * t_boost) if is_turning else acc
			velocity = velocity.move_toward(_input_dir.normalized() * target_speed, maxf(step_acc, 0.0) * delta)
		else:
			velocity = velocity.move_toward(Vector2.ZERO, maxf(dec, 0.0) * delta)
	else:
		if motion_mode != CharacterBody2D.MOTION_MODE_GROUNDED:
			motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED
			apply_controlled_collision_layers()
		var grav := config.gravity if config != null else 1020.0
		if not is_on_floor():
			velocity.y = minf(velocity.y + grav * delta, 780.0)
		elif Input.is_action_just_pressed("move_up") or (InputMap.has_action("jump") and Input.is_action_just_pressed("jump")):
			velocity.y = config.jump_force if config != null else -480.0
		if absf(_input_dir.x) > 0.05:
			_facing = signf(_input_dir.x)
			velocity.x = move_toward(velocity.x, _input_dir.x * target_speed, acc * delta)
		else:
			velocity.x = move_toward(velocity.x, 0.0, dec * delta)


func apply_attack_physics(delta: float) -> void:
	var dec := (config.shadow_deceleration if config != null else 2900.0) * 0.72
	if _input_dir.length_squared() > 0.001:
		var spd := (config.shadow_speed if config != null else 280.0) * 0.65
		velocity = velocity.move_toward(_input_dir * spd, dec * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, dec * delta)


func queue_attack() -> bool:
	if _dissolving or get_state_name() == &"Phase":
		return false
	_attack_queued = true
	if fsm != null and fsm.current_state_name != &"Attack":
		fsm.transition_to(&"Attack")
	return true


func consume_attack_request() -> bool:
	if _attack_queued:
		_attack_queued = false
		return true
	return false


func execute_attack_burst() -> void:
	_attack_queued = false
	if absf(_input_dir.x) > 0.05:
		_facing = signf(_input_dir.x)
	var lunge_spd := config.shadow_attack_lunge_speed if config != null else 320.0
	var lunge_dir := _input_dir.normalized() if _input_dir.length_squared() > 0.01 else Vector2(_facing, 0.0)
	velocity = lunge_dir * lunge_spd
	attack_burst_triggered.emit(global_position + Vector2(_facing * 32.0, CORE_OFFSET_Y), _facing)


func execute_attack_end() -> void:
	pass


func can_begin_wall_phase() -> bool:
	if _phase_cooldown_timer > 0.0 or _dissolving:
		return false

	# 1. Check active slide collisions against a designated phaseable wall (layer 16 / group 'phase_wall')
	for i in range(get_slide_collision_count()):
		var col := get_slide_collision(i)
		if col == null:
			continue
		var collider := col.get_collider()
		if _is_designated_phase_wall(collider):
			var into_wall := -col.get_normal()
			if _input_dir.dot(into_wall) > 0.2 or _is_surging:
				_candidate_phase_dir = Vector2(signf(into_wall.x) if absf(into_wall.x) > 0.1 else _facing, 0.0)
				return true

	# 2. Check proximity to any designated phase_wall when pressing toward it or pressing the dash key
	var probe_dir := _input_dir.normalized() if _input_dir.length_squared() > 0.01 else Vector2(_facing, 0.0)
	if absf(probe_dir.x) < 0.15 and not _is_surging:
		return false
	var horiz_dir := signf(probe_dir.x) if absf(probe_dir.x) >= 0.15 else _facing
	var check_x := global_position.x + horiz_dir * 26.0
	var check_y := global_position.y + CORE_OFFSET_Y
	for wall_node in _get_phase_walls():
		if is_instance_valid(wall_node) and _point_inside_phase_wall(wall_node, Vector2(check_x, check_y), 14.0):
			_candidate_phase_dir = Vector2(horiz_dir, 0.0)
			return true

	return false


func compute_phase_direction() -> Vector2:
	if absf(_candidate_phase_dir.x) > 0.05:
		_facing = signf(_candidate_phase_dir.x)
		return _candidate_phase_dir.normalized()
	if absf(_input_dir.x) > 0.05:
		_facing = signf(_input_dir.x)
		return Vector2(_facing, 0.0)
	return Vector2(_facing, 0.0)


func begin_wall_phase_collision_swap(phase_dir: Vector2) -> void:
	# Swap collision layer to LAYER_SHADOW_PHASING (32) and remove LAYER_PHASE_WALLS (16) from mask,
	# while keeping LAYER_WORLD (1) active so solid walls & floors still block the shadow!
	collision_layer = LAYER_SHADOW_PHASING
	collision_mask = LAYER_WORLD
	phase_started.emit(global_position + Vector2(0.0, CORE_OFFSET_Y), phase_dir)


func end_wall_phase_collision_swap() -> void:
	_phase_cooldown_timer = config.shadow_phase_cooldown if config != null else 0.35
	if is_active:
		apply_controlled_collision_layers()
	else:
		apply_companion_collision_layers()
	phase_ended.emit(global_position + Vector2(0.0, CORE_OFFSET_Y))


func is_overlapping_phase_wall() -> bool:
	var core_pos := global_position + Vector2(0.0, CORE_OFFSET_Y)
	for wall_node in _get_phase_walls():
		if is_instance_valid(wall_node) and _point_inside_phase_wall(wall_node, core_pos, 18.0):
			return true
	return false


func _is_designated_phase_wall(collider: Object) -> bool:
	if collider == null:
		return false
	if collider is Node and (collider as Node).is_in_group("phase_wall"):
		return true
	if collider is CollisionObject2D and ((collider as CollisionObject2D).collision_layer & LAYER_PHASE_WALLS) != 0:
		return true
	return false


func _point_inside_phase_wall(wall_node: Node2D, world_pt: Vector2, expand_px: float) -> bool:
	var wall_size: Vector2 = wall_node.get_meta("phase_wall_size", Vector2(28.0, 160.0))
	var half := wall_size * 0.5 + Vector2(expand_px, expand_px * 0.5)
	var center := wall_node.global_position
	return absf(world_pt.x - center.x) <= half.x and absf(world_pt.y - center.y) <= half.y


# ============================================================================
# ANIMATION REQUESTS, BOBBING, DIRECTIONAL STRETCH & CROSS-FADE BLENDING
# ============================================================================
func request_state_animation(anim_name: StringName, speed_scale: float = 1.0) -> void:
	if sprite == null or sprite.sprite_frames == null:
		return
	if not sprite.sprite_frames.has_animation(anim_name):
		return
	_target_anim = anim_name
	_target_anim_speed = speed_scale


func _switch_animation_smooth(next_anim: StringName, speed_scale: float = 1.0) -> void:
	if sprite == null or sprite.sprite_frames == null or not sprite.sprite_frames.has_animation(next_anim):
		return
	if sprite.animation == next_anim:
		sprite.speed_scale = speed_scale
		if not sprite.is_playing() and sprite.sprite_frames.get_animation_loop(next_anim):
			sprite.play(next_anim)
		return

	var b_time := config.shadow_anim_blend_time if config != null else 0.08
	if _blend_sprite != null and b_time > 0.005 and not sprite.animation.is_empty():
		_blend_sprite.sprite_frames = sprite.sprite_frames
		_blend_sprite.animation = sprite.animation
		_blend_sprite.frame = sprite.frame
		_blend_sprite.flip_h = sprite.flip_h
		_blend_sprite.scale = sprite.scale
		_blend_sprite.rotation = sprite.rotation
		_blend_sprite.position = sprite.position
		_blend_alpha = 0.68
		_blend_sprite.modulate = Color(1.0, 1.0, 1.0, _blend_alpha)
		_blend_sprite.visible = true

	sprite.speed_scale = speed_scale
	sprite.play(next_anim)


func _update_visuals_and_blending(delta: float) -> void:
	if sprite == null:
		return

	var animation := _target_anim
	var animation_speed := _target_anim_speed
	if _dissolving:
		animation = &"phase"
		animation_speed = 1.0
	elif _reaction_time > 0.0:
		animation = &"react"
		animation_speed = 1.0
	elif (_is_surging or _dash_stretching) and animation in [&"idle", &"move"]:
		animation = &"dash"
		animation_speed = 1.0
	_switch_animation_smooth(animation, animation_speed)

	# 1. Facing (the familiar sheet faces right; never desync from travel velocity outside attack).
	if not _dissolving and get_state_name() != &"Attack":
		if absf(_input_dir.x) > 0.05:
			_facing = signf(_input_dir.x)
		elif absf(velocity.x) > 10.0:
			_facing = signf(velocity.x)
	sprite.flip_h = _facing < 0.0

	# 2. Gentle floating bob in render loop (zero physics jitter)
	var bob_freq := config.shadow_bob_frequency if config != null else 3.5
	var bob_amp := config.shadow_bob_amplitude if config != null else 4.5
	var bob_y := sin(_hover_time * bob_freq) * bob_amp
	var bob_x := cos(_hover_time * bob_freq * 0.5) * (bob_amp * 0.30)
	sprite.position = Vector2(bob_x, CORE_OFFSET_Y + bob_y)

	# 3. Stretch in the direction of travel + slight aerodynamic lean
	var base_s := config.shadow_sprite_scale if config != null else 0.32
	var max_stretch := config.shadow_travel_stretch_max if config != null else 0.22
	var ref_spd := config.shadow_run_speed if config != null else 410.0
	var spd_ratio := clampf(velocity.length() / maxf(ref_spd, 1.0), 0.0, 1.35)
	var stretch := spd_ratio * max_stretch
	if _dash_stretching:
		stretch = maxf(stretch, 0.32)

	var target_scale := Vector2(
		base_s * (1.0 + stretch),
		base_s / sqrt(maxf(1.0 + stretch * 0.85, 0.5))
	)
	_visual_scale = _visual_scale.lerp(target_scale, 1.0 - exp(-16.0 * delta))
	sprite.scale = _visual_scale

	var target_rot := clampf((velocity.x * 0.00035) + (velocity.y * 0.00045 * _facing), -0.16, 0.16)
	_visual_rot = lerpf(_visual_rot, target_rot, 1.0 - exp(-14.0 * delta))
	sprite.rotation = _visual_rot

	# 4. Update cross-fade blend sprite
	if _blend_sprite != null and _blend_sprite.visible:
		var b_time := maxf(config.shadow_anim_blend_time if config != null else 0.08, 0.01)
		_blend_alpha = move_toward(_blend_alpha, 0.0, (0.68 / b_time) * delta)
		_blend_sprite.flip_h = sprite.flip_h
		_blend_sprite.position = sprite.position
		_blend_sprite.scale = sprite.scale
		_blend_sprite.rotation = sprite.rotation
		_blend_sprite.modulate = Color(1.0, 1.0, 1.0, _blend_alpha)
		if _blend_alpha <= 0.01:
			_blend_sprite.visible = false

	_apply_shadow_tint()


func play_reaction() -> void:
	_reaction_time = 0.25


func set_dash_stretch(stretching: bool) -> void:
	_dash_stretching = stretching


func dissolve_into_smoke() -> void:
	_dissolving = true
	is_active = false
	velocity = Vector2.ZERO
	if is_instance_valid(_active_arrow):
		_active_arrow.visible = false
	if sprite != null and sprite.sprite_frames != null and sprite.sprite_frames.has_animation(&"phase"):
		sprite.play(&"phase")


func restore_after_revive(pos: Vector2) -> void:
	_dissolving = false
	_reaction_time = 0.0
	_was_seared = false
	_dash_stretching = false
	var base_s := config.shadow_sprite_scale if config != null else 0.32
	_visual_scale = Vector2(base_s, base_s)
	global_position = pos
	velocity = Vector2.ZERO
	if sprite != null:
		sprite.scale = _visual_scale
		sprite.visible = true
	set_active(false)
	if fsm != null:
		fsm.transition_to(&"Follow", {}, true)


func set_active(value: bool) -> void:
	if _dissolving and value:
		return
	is_active = value
	if fsm != null:
		if value and fsm.current_state_name == &"Follow":
			fsm.transition_to(&"Controlled")
		elif not value and fsm.current_state_name == &"Controlled":
			fsm.transition_to(&"Follow")
	if is_instance_valid(_active_arrow):
		_active_arrow.visible = value and not _dissolving
	_apply_shadow_tint()


func _apply_shadow_tint() -> void:
	if sprite == null:
		return
	var target_alpha := 0.98 if is_active else clampf(alpha_when_idle, 0.1, 1.0)
	if get_state_name() == &"Phase":
		target_alpha = 0.86
	sprite.modulate = Color(1.0, 1.0, 1.0, target_alpha)


func play_optional_animation(animation_name: StringName) -> bool:
	if _dissolving:
		return false
	if animation_name == &"attack":
		return queue_attack()
	if animation_name == &"phase":
		if fsm != null:
			return fsm.transition_to(&"Phase")
	if sprite != null and sprite.sprite_frames != null and sprite.sprite_frames.has_animation(animation_name):
		request_state_animation(animation_name, 1.0)
		return true
	return false
