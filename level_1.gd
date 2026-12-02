extends Node2D
## Level 1: "The Old Quarter" — 5-Room Vertical Slice (Zero-Lag).
## Room 1: Learn | Room 2: Combine (4.5s) | Room 3: Light Suppression & Ambush
## Room 4: The Overpass (2 Guards) | Room 5: Lockdown Courtyard (2 Guards, 5.0s Exit)
## All geometry, grates, switches, doors, cover alcoves, checkpoints, and NightWatchers
## live cleanly as modular sub-scenes inside res://level_1.tscn.

signal room_changed(room_index: int, room_title: String)
signal level_completed
signal health_depleted

const DEFAULT_CONFIG_PATH := "res://resources/movement_config.tres"
const GAME_FEEL_SCRIPT := preload("res://scripts/game_feel.gd")
const DEBUG_COLLISION_SCRIPT := preload("res://scripts/debug_collision_overlay.gd")
const NEXT_LEVEL_SCENE := "res://scenes/level_2_placeholder.tscn"

const GROUND_Y: float = 220.0
const LEVEL_LEFT_LIMIT: float = -40.0
const LEVEL_RIGHT_LIMIT: float = 7140.0
const LEVEL_TOP_LIMIT: float = -280.0
const LEVEL_BOTTOM_LIMIT: float = 360.0

const ROOM_SPAWN_POS := {
	1: Vector2(120.0, GROUND_Y),
	2: Vector2(1180.0, GROUND_Y),
	3: Vector2(2540.0, GROUND_Y),
	4: Vector2(3920.0, GROUND_Y),
	5: Vector2(5520.0, GROUND_Y),
}
const ROOM_TITLES := {
	1: "ROOM 01 // LEARN — THE OLD QUARTER",
	2: "ROOM 02 // COMBINE — TIMED SPLIT-POSITION",
	3: "ROOM 03 // SUPPRESSION — LIGHT BREAKS SHADOW",
	4: "ROOM 04 // THE OVERPASS — VERTICAL AMBUSH",
	5: "ROOM 05 // LOCKDOWN COURTYARD — FINAL ESCAPE",
}

@export var config: MovementConfig
@export var camera_lookahead_px: float = 42.0

var max_health: float = 100.0
var current_health: float = 100.0
var current_room: int = 1
var _active_checkpoint_pos: Vector2 = Vector2(120.0, GROUND_Y)
var _is_dead: bool = false
var _exit_triggered: bool = false

var _feel: Node
var _debug_collision: Node2D
var _camera_focus: Vector2 = Vector2(160.0, 180.0)
var _lookahead_x: float = 0.0
var _death_drama_tween: Tween = null
var _night_watchers: Array[CharacterBody2D] = []

@onready var player: CharacterBody2D = $Player
@onready var shadow: CharacterBody2D = $shadow
@onready var camera: Camera2D = $Camera2D
@onready var backdrop: Node2D = $CityBackdrop
@onready var hud: CanvasLayer = $GameHUD

@onready var door1: StaticBody2D = get_node_or_null("Room1_Learn/Door1") as StaticBody2D
@onready var switch1: Area2D = get_node_or_null("Room1_Learn/Switch1") as Area2D
@onready var door2: StaticBody2D = get_node_or_null("Room2_Combine/Door2") as StaticBody2D
@onready var switch2: Area2D = get_node_or_null("Room2_Combine/Switch2") as Area2D
@onready var door3: StaticBody2D = get_node_or_null("Room3_Test/Door3") as StaticBody2D
@onready var switch3: Area2D = get_node_or_null("Room3_Test/Switch3") as Area2D
@onready var door4: StaticBody2D = get_node_or_null("Room4_Overpass/Door4") as StaticBody2D
@onready var switch4: Area2D = get_node_or_null("Room4_Overpass/Switch4") as Area2D
@onready var shutter5a: StaticBody2D = get_node_or_null("Room5_Courtyard/SecurityShutter5A") as StaticBody2D
@onready var switch5a: Area2D = get_node_or_null("Room5_Courtyard/Switch5A") as Area2D
@onready var exit_door: StaticBody2D = get_node_or_null("Room5_Courtyard/ExitDoor") as StaticBody2D
@onready var switch5b: Area2D = get_node_or_null("Room5_Courtyard/Switch5B") as Area2D
@onready var exit_beacon: Area2D = get_node_or_null("Room5_Courtyard/ExitBeacon") as Area2D


func _ready() -> void:
	if config == null:
		if ResourceLoader.exists(DEFAULT_CONFIG_PATH):
			config = load(DEFAULT_CONFIG_PATH) as MovementConfig
		else:
			config = MovementConfig.new()

	max_health = float(player.get("max_health")) if "max_health" in player else 100.0
	current_health = max_health

	_ensure_action("jump", KEY_W)
	# Strictly enforce Dash = Q only (never Shift)
	if not InputMap.has_action("dash"):
		InputMap.add_action("dash")
	InputMap.action_erase_events("dash")
	_ensure_action("dash", KEY_Q)
	_ensure_action("shadow_block", KEY_F)
	# Strictly enforce Attack / Shadow Attack = Left Click ONLY (never SPACE)
	_ensure_strict_mouse_action(&"shadow_attack", MOUSE_BUTTON_LEFT)
	_ensure_strict_mouse_action(&"attack", MOUSE_BUTTON_LEFT)
	_ensure_action("heal", KEY_H)
	_ensure_action("interact", KEY_E)
	_ensure_action("toggle_collision_debug", KEY_F2)

	player.set("config", config)
	if is_instance_valid(shadow):
		shadow.set("config", config)
		if player.has_method("bind_shadow"):
			player.call("bind_shadow", shadow)
		shadow.visible = true
		shadow.set_physics_process(true)
		shadow.set_process(true)

	if is_instance_valid(backdrop):
		backdrop.set("config", config)
		if backdrop.has_method("snap_colors_to_awakening"):
			backdrop.call("snap_colors_to_awakening")

	_feel = GAME_FEEL_SCRIPT.new()
	_feel.name = "GameFeel"
	_feel.config = config
	add_child(_feel)

	_debug_collision = DEBUG_COLLISION_SCRIPT.new()
	_debug_collision.name = "DebugCollisionOverlay"
	_debug_collision.level_ref = self
	_debug_collision.player_ref = player
	_debug_collision.set_enabled(config.show_collision_shapes)
	add_child(_debug_collision)

	_configure_camera_limits()
	_bind_all_night_watchers()
	_connect_signals()

	var sm := get_node_or_null("/root/SoundManager")
	if sm != null and sm.has_method("start_ambient_loops"):
		sm.call("start_ambient_loops")

	if is_instance_valid(hud) and hud.has_method("bind_debug_panel"):
		hud.call("bind_debug_panel", config, player, self)

	Engine.time_scale = 1.0
	_set_room(1, ROOM_SPAWN_POS[1], true)

	# When arriving directly from the 2.5D Motion Comic intro cutscene, run the ~1.5s Parcel Snatcher arrival beat
	if get_tree() != null and get_tree().has_meta(&"arrived_from_intro_cutscene") and bool(get_tree().get_meta(&"arrived_from_intro_cutscene")):
		get_tree().set_meta(&"arrived_from_intro_cutscene", false)
		call_deferred("_play_intro_arrival_beat")


func _configure_camera_limits() -> void:
	if not is_instance_valid(camera):
		return
	camera.limit_left = int(LEVEL_LEFT_LIMIT)
	camera.limit_right = int(LEVEL_RIGHT_LIMIT)
	camera.limit_top = int(LEVEL_TOP_LIMIT)
	camera.limit_bottom = int(LEVEL_BOTTOM_LIMIT)
	camera.limit_smoothed = true


func _bind_all_night_watchers() -> void:
	_night_watchers.clear()
	for node in get_tree().get_nodes_in_group("night_watchers"):
		if node is CharacterBody2D and is_instance_valid(node):
			var nw := node as CharacterBody2D
			nw.set("target_player", player)
			nw.set("target_shadow", shadow)
			if nw.has_signal("player_spotted") and not nw.is_connected("player_spotted", _on_night_watcher_spotted):
				nw.connect("player_spotted", _on_night_watcher_spotted)
			if nw.has_signal("attack_hit") and not nw.is_connected("attack_hit", _on_night_watcher_attack_hit):
				nw.connect("attack_hit", _on_night_watcher_attack_hit)
			_night_watchers.append(nw)


func _connect_signals() -> void:
	if player.has_signal("jumped"):
		player.connect("jumped", _on_player_jumped)
	if player.has_signal("landed"):
		player.connect("landed", _on_player_landed)
	if player.has_signal("dashed"):
		player.connect("dashed", _on_player_dashed)
	if player.has_signal("afterimage_requested"):
		player.connect("afterimage_requested", _on_player_afterimage_requested)
	if player.has_signal("death_animation_finished"):
		player.connect("death_animation_finished", _on_player_death_animation_finished)
	if player.has_signal("heal_requested"):
		player.connect("heal_requested", _on_player_heal_requested)
	if player.has_signal("heal_blocked"):
		player.connect("heal_blocked", _on_player_heal_blocked)
	if player.has_signal("shadow_burnout_triggered"):
		player.connect("shadow_burnout_triggered", _on_player_shadow_burnout_triggered)
	if player.has_signal("shadow_activation_blocked"):
		player.connect("shadow_activation_blocked", _on_player_shadow_activation_blocked)
	if player.has_signal("shadow_strike_executed"):
		player.connect("shadow_strike_executed", _on_player_shadow_strike_executed)

	if is_instance_valid(hud):
		if hud.has_signal("respawn_requested"):
			hud.connect("respawn_requested", respawn_operative)
		if hud.has_signal("debug_action_requested"):
			hud.connect("debug_action_requested", _on_debug_action_requested)

	for cp in get_tree().get_nodes_in_group("checkpoints"):
		if cp.has_signal("checkpoint_activated"):
			cp.connect("checkpoint_activated", _on_checkpoint_activated)

	if is_instance_valid(door1) and door1.has_signal("opened"):
		door1.connect("opened", func() -> void: _announce_gate("GATE 01 UNLOCKED — RETURN [TAB] & PROCEED TO ROOM 02", 0.16))
	if is_instance_valid(door2) and door2.has_signal("opened"):
		door2.connect("opened", func() -> void: _announce_gate("TIMED GATE OPEN (4.5s) — RETURN [TAB] & SPRINT THROUGH!", 0.16))
	if is_instance_valid(door3) and door3.has_signal("opened"):
		door3.connect("opened", func() -> void: _announce_gate("GATE 03 UNLOCKED — PROCEED TO THE OVERPASS!", 0.18))
	if is_instance_valid(door4) and door4.has_signal("opened"):
		door4.connect("opened", func() -> void: _announce_gate("OVERPASS GATE UNLOCKED — ENTER LOCKDOWN COURTYARD!", 0.20))
	if is_instance_valid(shutter5a) and shutter5a.has_signal("opened"):
		shutter5a.connect("opened", func() -> void: _announce_gate("BREAKER 5A FLIPPED — OVERHEAD VENT LOOP UNSEALED!", 0.20))
	if is_instance_valid(exit_door) and exit_door.has_signal("opened"):
		exit_door.connect("opened", func() -> void: _announce_gate("EXIT GATE OPEN (5.0s) — SPRINT TO THE GREEN BEACON!", 0.26))
	if is_instance_valid(exit_beacon) and exit_beacon.has_signal("exit_reached"):
		exit_beacon.connect("exit_reached", _on_exit_beacon_reached)


func _announce_gate(msg: String, trauma: float) -> void:
	if is_instance_valid(_feel):
		_feel.add_trauma(trauma, 0.75)
	if is_instance_valid(hud):
		hud.call("show_message", msg, 2.0)


## ~1.5s non-interactive arrival beat after the intro cutscene:
## Parcel Snatcher sprints past Door1 clutching the stolen package as Door1 slams shut with a heavy clang,
## then unlocks player movement and shows "[TAB] SEPARATE SHADOW".
func _play_intro_arrival_beat() -> void:
	if _is_dead or not is_instance_valid(player):
		return
	player.call("set_active", false)

	var runner := Node2D.new()
	runner.name = "IntroParcelSnatcher"
	runner.global_position = Vector2(465.0, GROUND_Y)
	runner.z_index = 2
	add_child(runner)

	# Reuse existing thug Run.png sprite sheet (128x128 frames, zero new asset overhead)
	var run_tex_path := "res://sprites/thugs_level1/Run.png"
	if ResourceLoader.exists(run_tex_path):
		var tex := load(run_tex_path) as Texture2D
		if tex != null:
			var sf := SpriteFrames.new()
			if sf.has_animation("default"):
				sf.remove_animation("default")
			sf.add_animation("run")
			sf.set_animation_speed("run", 13.0)
			sf.set_animation_loop("run", true)
			var cols := maxi(1, int(floor(float(tex.get_width()) / 128.0)))
			for c in range(cols):
				var at := AtlasTexture.new()
				at.atlas = tex
				at.region = Rect2(c * 128, 0, 128, mini(128, tex.get_height()))
				sf.add_frame("run", at)
			var spr := AnimatedSprite2D.new()
			spr.sprite_frames = sf
			spr.position = Vector2(0.0, -64.0)
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			spr.modulate = Color(0.76, 0.82, 0.90, 1.0)
			spr.play("run")
			runner.add_child(spr)

	# Pixel-art sealed delivery box clutched under the Snatcher's arm
	var parcel_path := "res://assets/props/delivery_parcel.png"
	if ResourceLoader.exists(parcel_path):
		var parcel_spr := Sprite2D.new()
		parcel_spr.name = "DeliveryParcelSprite"
		parcel_spr.texture = load(parcel_path) as Texture2D
		parcel_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		parcel_spr.scale = Vector2(0.55, 0.55)
		parcel_spr.position = Vector2(12.0, -32.0)
		parcel_spr.rotation = -0.10
		runner.add_child(parcel_spr)
	else:
		var parcel := Polygon2D.new()
		parcel.polygon = PackedVector2Array([Vector2(4, -36), Vector2(20, -38), Vector2(21, -26), Vector2(5, -24)])
		parcel.color = Color(0.46, 0.36, 0.25, 1.0)
		runner.add_child(parcel)

	# Briefly lift Door1 so Snatcher bolts underneath, then slam it shut behind him at t = 0.85s
	if is_instance_valid(door1) and door1.has_method("open"):
		door1.call("open")

	var tw := create_tween()
	tw.tween_property(runner, "global_position:x", 855.0, 1.10).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.parallel().tween_callback(func() -> void:
		if is_instance_valid(door1) and door1.has_method("close"):
			door1.call("close")
		if is_instance_valid(_feel):
			_feel.add_trauma(0.32, 0.85)
			if is_instance_valid(door1):
				_feel.spawn_dust(self, Vector2(door1.global_position.x, GROUND_Y), "land", 1.0, 1.2)
		var sm := get_node_or_null("/root/SoundManager")
		if sm != null and sm.has_method("play_execution_strike"):
			sm.call("play_execution_strike", -2.0)
	).set_delay(0.78)
	tw.tween_property(runner, "modulate:a", 0.0, 0.22)
	tw.tween_callback(func() -> void:
		if is_instance_valid(runner):
			runner.queue_free()
		if not _is_dead and is_instance_valid(player):
			player.call("set_active", true)
		if is_instance_valid(hud):
			hud.call("show_message", "[TAB] SEPARATE SHADOW", 2.6)
	)


func get_level_state_name() -> StringName:
	match current_room:
		1: return &"Room1_Learn"
		2: return &"Room2_Combine"
		3: return &"Room3_Suppression"
		4: return &"Room4_Overpass"
		5: return &"Room5_Courtyard"
	return &"Room1_Learn"


# ============================================================================
# TACTICAL COMBAT RESOLUTION (Strict Sneak-Behind-Only Ambush vs. Guards)
# ============================================================================
func _on_player_shadow_strike_executed(attacker_pos: Vector2, facing_dir: float, reach: float, is_shadow_form: bool) -> void:
	if _is_dead:
		return
	var sm := get_node_or_null("/root/SoundManager")

	# 1. Synchronous live flashlight check across ALL alive guards (Cross-Light Override)
	var attacker_in_cover := false if is_shadow_form else (player.has_method("is_in_cover") and bool(player.call("is_in_cover")))
	if player.has_method("is_currently_light_suppressed") and bool(player.call("is_currently_light_suppressed", attacker_pos, attacker_in_cover)):
		if sm != null and sm.has_method("play_ability_blocked"):
			sm.call("play_ability_blocked")
		if is_instance_valid(hud) and hud.has_method("trigger_light_suppressed_feedback"):
			hud.call("trigger_light_suppressed_feedback")
		return

	var hit_any := false
	var highest_stage := 0
	var any_frontal_block := false
	var combo_step_now: int = clampi(int(player.get("combo_step")), 1, 3) if "combo_step" in player else 1

	# Collect all live NightWatchers + any street thugs / enemies dynamically (supports direct active overlap)
	var candidate_targets: Array[Node2D] = []
	var seen_ids: Dictionary = {}
	for nw in _night_watchers:
		if is_instance_valid(nw) and not seen_ids.has(nw.get_instance_id()):
			seen_ids[nw.get_instance_id()] = true
			candidate_targets.append(nw)
	for en in get_tree().get_nodes_in_group("enemies"):
		if en is Node2D and is_instance_valid(en) and not seen_ids.has(en.get_instance_id()):
			seen_ids[en.get_instance_id()] = true
			candidate_targets.append(en as Node2D)

	for nw in candidate_targets:
		if not is_instance_valid(nw) or ("is_dead" in nw and bool(nw.get("is_dead"))):
			continue
		var g_center := nw.global_position + Vector2(0.0, -32.0)
		var dx := g_center.x - attacker_pos.x
		var dy := absf(g_center.y - attacker_pos.y)
		if dy > 74.0 or g_center.distance_to(attacker_pos) > reach:
			continue
		# Must be in front of attacker (or closely overlapping)
		if dx * facing_dir < -26.0:
			continue
		if player.has_method("mark_target_hit_this_swing") and not bool(player.call("mark_target_hit_this_swing", nw.get_instance_id())):
			continue

		# 2. Strict Sneak-Behind-Only check: reject head-on / frontal attacks (rel_x * facing >= -6.0)
		var rel_x := attacker_pos.x - nw.global_position.x
		var g_facing := float(nw.get("facing")) if "facing" in nw else -1.0
		var is_thug := nw.has_method("take_stealth_damage") and not nw.is_in_group("night_watchers")
		if rel_x * g_facing >= -6.0:
			if is_thug:
				nw.call("take_stealth_damage", 25.0, attacker_pos, combo_step_now)
			elif nw.has_method("take_damage"):
				nw.call("take_damage", 25, attacker_pos, true, combo_step_now)
			any_frontal_block = true
			continue

		var res: Dictionary = (
			nw.call("take_stealth_damage", 25.0, attacker_pos, combo_step_now)
			if is_thug else nw.call("take_damage", 25, attacker_pos, true, combo_step_now)
		)
		if bool(res.get("blocked_frontal", false)):
			any_frontal_block = true
			continue
		if bool(res.get("hit", false)):
			hit_any = true
			var stage := int(res.get("stage", combo_step_now))
			highest_stage = maxi(highest_stage, stage)
			if stage >= 3:
				# Stage 3 (25 -> 0 HP): SHADOW EXECUTION (critic_attack.wav + enemy_death.wav + weighty 0.08s hit-stop)
				if sm != null and sm.has_method("play_execution_strike"):
					sm.call("play_execution_strike")
				elif sm != null and sm.has_method("play_critic_attack"):
					sm.call("play_critic_attack")
				if is_instance_valid(_feel):
					_feel.hit_stop(0.08, 0.06)
					_feel.add_trauma(0.38, 0.90)
					_feel.spawn_damage_burst(g_center)
			elif stage == 2:
				# Stage 2 (50 -> 25 HP): LENS SHATTER / COMBO HIT 2
				if sm != null and sm.has_method("play_lens_shatter"):
					sm.call("play_lens_shatter")
				elif sm != null and sm.has_method("play_critic_attack"):
					sm.call("play_critic_attack")
				if is_instance_valid(_feel):
					_feel.hit_stop(0.05, 0.08)
					_feel.add_trauma(0.28, 0.82)
					_feel.spawn_damage_burst(g_center)
			else:
				# Stage 1 (75 -> 50 HP): OPENING AMBUSH / COMBO HIT 1
				if sm != null and sm.has_method("play_attack"):
					sm.call("play_attack", randi() % 2, false)
				if is_instance_valid(_feel):
					_feel.hit_stop(0.04, 0.08)
					_feel.add_trauma(0.18, 0.72)
					_feel.spawn_damage_burst(g_center)

	var slash_pos := attacker_pos + Vector2(facing_dir * 42.0, 0.0)
	if hit_any or not any_frontal_block:
		if is_instance_valid(_feel):
			_feel.spawn_wraith_slash_fx(slash_pos, facing_dir, combo_step_now, is_shadow_form)
			if hit_any and combo_step_now == 3 and highest_stage < 3:
				_feel.hit_stop(0.06, 0.06)
				_feel.add_trauma(0.28, 0.85)
			elif hit_any and combo_step_now == 2 and highest_stage < 2:
				_feel.hit_stop(0.03, 0.08)

	if hit_any and is_instance_valid(hud):
		match highest_stage:
			3:
				hud.call("show_message", "SHADOW EXECUTION", 1.5)
			2:
				hud.call("show_message", "FLASHLIGHT CRACKED!", 1.5)
			_:
				hud.call("show_message", "AMBUSHED — GUARD ENRAGED!", 1.4)
	elif not hit_any and any_frontal_block:
		if player.has_method("reset_combo_chain"):
			player.call("reset_combo_chain")
		if sm != null and sm.has_method("play_ability_blocked"):
			sm.call("play_ability_blocked")
		if is_instance_valid(hud):
			hud.call("show_message", "GUARD FACING YOU — SNEAK BEHIND", 1.4)
	elif not hit_any and sm != null and sm.has_method("play_attack"):
		sm.call("play_attack", 0, false, -3.0)


# ============================================================================
# ROOM ORCHESTRATION, CHECKPOINTS & COMPLETION FLOW
# ============================================================================
func _set_room(room_idx: int, spawn_pos: Vector2, teleport_player: bool) -> void:
	current_room = clampi(room_idx, 1, 5)
	_active_checkpoint_pos = spawn_pos
	var title: String = ROOM_TITLES.get(current_room, ROOM_TITLES[1])

	if teleport_player and is_instance_valid(player):
		player.call("revive", spawn_pos)
		player.call("set_active", true)
		if is_instance_valid(shadow) and shadow.has_method("snap_back_to_player"):
			shadow.call("snap_back_to_player", spawn_pos + Vector2(-42.0, -32.0))
		_snap_camera_to(spawn_pos + Vector2(40.0, -40.0))

	if is_instance_valid(hud):
		hud.call("set_stage_label", title)
		hud.call("update_boss_state", false)
		hud.call("set_player_in_boss_range", false)

	room_changed.emit(current_room, title)
	_update_hud()


func skip_to_room(room_idx: int) -> void:
	var clamped := clampi(room_idx, 1, 5)
	_is_dead = false
	_exit_triggered = false
	current_health = max_health
	Engine.time_scale = 1.0
	get_tree().paused = false
	if is_instance_valid(hud):
		hud.call("hide_death_overlay")
	if is_instance_valid(backdrop) and backdrop.has_method("snap_colors_to_awakening"):
		backdrop.call("snap_colors_to_awakening")
	for nw in _night_watchers:
		if is_instance_valid(nw) and nw.has_method("reset_state"):
			nw.call("reset_state")
	if is_instance_valid(exit_beacon) and exit_beacon.has_method("reset_beacon"):
		exit_beacon.call("reset_beacon")

	if clamped >= 2 and is_instance_valid(door1) and door1.has_method("open"):
		door1.call("open")
	if clamped >= 3 and is_instance_valid(door2) and door2.has_method("open"):
		door2.call("open")
	if clamped >= 4 and is_instance_valid(door3) and door3.has_method("open"):
		door3.call("open")
	if clamped >= 5 and is_instance_valid(door4) and door4.has_method("open"):
		door4.call("open")

	_set_room(clamped, ROOM_SPAWN_POS[clamped], true)
	if is_instance_valid(hud):
		hud.call("show_message", ROOM_TITLES[clamped], 1.8)


func _on_checkpoint_activated(cp: Area2D) -> void:
	var r_idx: int = int(cp.get("room_index"))
	var spawn_p: Vector2 = cp.call("get_spawn_position") if cp.has_method("get_spawn_position") else cp.global_position
	var msg: String = str(cp.get("toast_message"))
	_set_room(r_idx, spawn_p, false)
	if is_instance_valid(_feel):
		_feel.play_sfx(&"heal", null, spawn_p)
	if is_instance_valid(hud) and not msg.is_empty():
		hud.call("show_message", msg, 2.2)


func _on_night_watcher_spotted(_guard: Node2D, _target: Node2D) -> void:
	if _is_dead or _exit_triggered:
		return
	if is_instance_valid(_feel):
		_feel.add_trauma(0.28, 0.75)
	if is_instance_valid(hud):
		hud.call("show_message", "SPOTTED BY NIGHT WATCHER!", 1.6)


func _on_night_watcher_attack_hit(guard: Node2D, _target: Node2D, damage: int) -> void:
	if _is_dead or _exit_triggered:
		return
	var kb_dir := signf(player.global_position.x - guard.global_position.x) if is_instance_valid(guard) else -1.0
	if absf(kb_dir) < 0.01:
		kb_dir = -1.0
	take_damage(float(damage), kb_dir)


func _on_exit_beacon_reached() -> void:
	if _exit_triggered or _is_dead:
		return
	_exit_triggered = true
	player.call("set_active", false)
	if is_instance_valid(hud):
		hud.call("set_exit_arrow", false)
		hud.call("set_stage_label", "LEVEL 01 COMPLETE // THE OLD QUARTER CLEARED")
		hud.call("show_message", "ESCAPED THE OLD QUARTER — THE SKY TURNS BLOOD RED...", 2.4)
	if is_instance_valid(_feel):
		_feel.add_trauma(0.42, 0.9)
		_feel.play_sfx(&"shadow_enter", null, player.global_position)
	if is_instance_valid(backdrop) and backdrop.has_method("transition_to_blood_red_sky"):
		backdrop.call("transition_to_blood_red_sky", 1.15)
	level_completed.emit()

	get_tree().create_timer(1.45).timeout.connect(func() -> void:
		if is_inside_tree():
			SceneTransition.transition_to_scene(NEXT_LEVEL_SCENE)
	)


# ============================================================================
# HEALTH, DEATH & CHECKPOINT-AWARE RESPAWN
# ============================================================================
func take_damage(amount: float, knockback_dir: float = 0.0) -> void:
	if amount <= 0.0 or _is_dead:
		return
	if player.has_method("is_invincible") and bool(player.call("is_invincible")):
		return
	current_health = clampf(current_health - amount, 0.0, max_health)
	player.set("current_health", int(round(current_health)))
	if is_instance_valid(_feel):
		_feel.add_trauma(0.32, 0.85)
		_feel.spawn_damage_burst(player.global_position + Vector2(0.0, -32.0))
	_update_hud()
	if current_health <= 0.0:
		_trigger_player_death()
	elif player.has_method("play_hurt_reaction"):
		player.call("play_hurt_reaction", knockback_dir)


func _on_player_heal_requested(heal_amount: float, _cooldown_duration: float) -> void:
	if _is_dead:
		return
	var prev_hp := current_health
	current_health = clampf(current_health + heal_amount, 0.0, max_health)
	player.set("current_health", int(round(current_health)))
	var restored := current_health - prev_hp
	if is_instance_valid(_feel):
		_feel.play_sfx(&"heal", null, player.global_position)
	if is_instance_valid(hud):
		var left: int = int(player.call("get_heal_charges")) if player.has_method("get_heal_charges") else 0
		var max_c: int = int(player.call("get_max_heal_charges")) if player.has_method("get_max_heal_charges") else 3
		hud.call("show_message", "INTEGRITY RESTORED +%d HP  (%d/%d)" % [roundi(restored), left, max_c], 1.2)
	_update_hud()


func _on_player_heal_blocked(reason: StringName) -> void:
	if is_instance_valid(hud):
		if hud.has_method("trigger_heal_blocked_feedback"):
			hud.call("trigger_heal_blocked_feedback")
		match reason:
			&"no_charges":
				hud.call("show_message", "NO HEAL CHARGES LEFT (0/3)", 1.1)
			&"full_hp":
				hud.call("show_message", "INTEGRITY FULL", 1.0)


func notify_heal_blocked_full() -> void:
	pass


func _trigger_player_death() -> void:
	if _is_dead:
		return
	_is_dead = true
	if is_instance_valid(_feel):
		_feel.add_trauma(0.62, 0.88)
	if _death_drama_tween and _death_drama_tween.is_valid():
		_death_drama_tween.kill()

	if player.has_method("play_death"):
		player.call("play_death")
	health_depleted.emit()

	if is_instance_valid(hud) and hud.has_method("show_death_overlay"):
		hud.call("show_death_overlay")


func _on_player_death_animation_finished() -> void:
	if _is_dead and is_instance_valid(hud) and hud.has_method("show_death_overlay"):
		hud.call("show_death_overlay")


func respawn_operative() -> void:
	_is_dead = false
	current_health = max_health
	if _death_drama_tween and _death_drama_tween.is_valid():
		_death_drama_tween.kill()
	Engine.time_scale = 1.0
	get_tree().paused = false
	if is_instance_valid(camera):
		camera.zoom = Vector2.ONE
	if is_instance_valid(backdrop) and backdrop.has_method("snap_colors_to_awakening"):
		backdrop.call("snap_colors_to_awakening")
	if is_instance_valid(hud):
		hud.call("hide_death_overlay")

	# Revive guards in current & upcoming rooms; keep guards defeated in already-cleared rooms dead!
	for nw in _night_watchers:
		if not is_instance_valid(nw):
			continue
		var g_room := int(nw.get("room_index"))
		if g_room >= current_room:
			nw.call("reset_state")
		elif not bool(nw.get("is_dead")):
			nw.call("reset_state")

	# Reset puzzle doors/switches for current & upcoming rooms
	if current_room <= 1:
		for n in [door1, switch1]:
			if is_instance_valid(n) and n.has_method("reset_state"): n.call("reset_state")
	if current_room <= 2:
		for n in [door2, switch2]:
			if is_instance_valid(n) and n.has_method("reset_state"): n.call("reset_state")
	if current_room <= 3:
		for n in [door3, switch3]:
			if is_instance_valid(n) and n.has_method("reset_state"): n.call("reset_state")
	if current_room <= 4:
		for n in [door4, switch4]:
			if is_instance_valid(n) and n.has_method("reset_state"): n.call("reset_state")
	if current_room <= 5:
		for n in [shutter5a, switch5a, exit_door, switch5b]:
			if is_instance_valid(n) and n.has_method("reset_state"): n.call("reset_state")
	if is_instance_valid(exit_beacon) and exit_beacon.has_method("reset_beacon"):
		exit_beacon.call("reset_beacon")

	player.call("revive", _active_checkpoint_pos)
	player.set("current_health", int(round(max_health)))
	player.call("set_active", true)
	if is_instance_valid(shadow) and shadow.has_method("snap_back_to_player"):
		shadow.call("snap_back_to_player", _active_checkpoint_pos + Vector2(-42.0, -32.0))
	_snap_camera_to(_active_checkpoint_pos + Vector2(40.0, -40.0))
	_update_hud()


# ============================================================================
# PHYSICS, TETHERED CAMERA (65% SHADOW / 35% HUMAN) & HUD SYNC
# ============================================================================
func _physics_process(delta: float) -> void:
	if not is_instance_valid(player) or not is_instance_valid(camera):
		return
	var shadow_active := is_instance_valid(shadow) and bool(player.get("is_shadow_form_active"))
	var focus_actor: CharacterBody2D = shadow if shadow_active else player
	var target_look := clampf(focus_actor.velocity.x / 280.0, -1.0, 1.0) * camera_lookahead_px
	_lookahead_x = lerpf(_lookahead_x, target_look, 1.0 - exp(-6.5 * delta))

	var anchor_pos := player.global_position.lerp(shadow.global_position, 0.65) if shadow_active else player.global_position
	var desired_cam := anchor_pos + Vector2(_lookahead_x, -42.0)
	var cam_spd := config.camera_smooth_speed if config != null else 11.0
	_camera_focus = _camera_focus.lerp(desired_cam, 1.0 - exp(-maxf(cam_spd, 0.5) * delta))
	var shake_off: Vector2 = _feel.call("get_camera_shake_offset") if is_instance_valid(_feel) else Vector2.ZERO
	camera.global_position = _camera_focus + shake_off


func _process(_delta: float) -> void:
	if is_instance_valid(player) and is_instance_valid(backdrop) and backdrop.has_method("set_progression_intensity"):
		var prog := clampf((player.global_position.x - 120.0) / (6920.0 - 120.0), 0.0, 1.0)
		backdrop.call("set_progression_intensity", prog)
	_update_hud()


func _snap_camera_to(pos: Vector2) -> void:
	_camera_focus = pos
	if is_instance_valid(camera):
		camera.global_position = pos


func _update_hud() -> void:
	if not is_instance_valid(hud) or not is_instance_valid(player):
		return
	hud.call("update_state", current_health, max_health)
	var is_blk := bool(player.call("is_blocking")) if player.has_method("is_blocking") else false
	var is_pry := bool(player.call("is_in_parry_window")) if player.has_method("is_in_parry_window") else false
	var d_cd := float(player.call("get_dash_cooldown_left")) if player.has_method("get_dash_cooldown_left") else 0.0
	var h_cd := float(player.call("get_heal_cooldown_left")) if player.has_method("get_heal_cooldown_left") else 0.0
	hud.call("update_combat_abilities", is_blk, is_pry, d_cd <= 0.01, h_cd)
	if player.has_method("get_heal_charges") and hud.has_method("update_heal_charges"):
		hud.call("update_heal_charges", int(player.call("get_heal_charges")), int(player.call("get_max_heal_charges")))
	if player.has_method("get_shadow_hud_state") and hud.has_method("update_shadow_ability"):
		hud.call("update_shadow_ability", player.call("get_shadow_hud_state"))

	var show_exit_arrow := is_instance_valid(exit_door) and bool(exit_door.get("is_open")) and not _exit_triggered and is_instance_valid(exit_beacon)
	if show_exit_arrow:
		hud.call("set_exit_arrow", true, exit_beacon.global_position, player.global_position, camera.global_position, camera.zoom)
	else:
		hud.call("set_exit_arrow", false)


# ============================================================================
# INPUT, JUICE & DEBUG HOOKS (Gated to OS.is_debug_build())
# ============================================================================
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and (event as InputEventKey).echo:
		return
	if OS.is_debug_build():
		if event.is_action_pressed("toggle_collision_debug"):
			toggle_collision_shapes()
			get_viewport().set_input_as_handled()
			return
		if event is InputEventKey and event.pressed:
			match (event as InputEventKey).physical_keycode:
				KEY_1:
					skip_to_room(1)
					get_viewport().set_input_as_handled()
				KEY_2:
					skip_to_room(2)
					get_viewport().set_input_as_handled()
				KEY_3:
					skip_to_room(3)
					get_viewport().set_input_as_handled()
				KEY_4:
					skip_to_room(4)
					get_viewport().set_input_as_handled()
				KEY_5:
					skip_to_room(5)
					get_viewport().set_input_as_handled()


func toggle_collision_shapes() -> void:
	if config != null:
		config.show_collision_shapes = not config.show_collision_shapes
	if is_instance_valid(_debug_collision):
		var next_state: bool = config.show_collision_shapes if config != null else (not bool(_debug_collision.get("enabled")))
		_debug_collision.call("set_enabled", next_state)
		if is_instance_valid(hud):
			hud.call("show_message", "COLLISION SHAPES: %s [F2]" % ("VISIBLE" if next_state else "HIDDEN"), 1.1)


func _on_debug_action_requested(action_name: StringName) -> void:
	match action_name:
		&"toggle_collisions":
			toggle_collision_shapes()
		&"skip_room_1", &"skip_fight1", &"skip_cutscene":
			skip_to_room(1)
		&"skip_room_2", &"skip_climb":
			skip_to_room(2)
		&"skip_room_3", &"skip_fight2":
			skip_to_room(3)
		&"skip_room_4", &"skip_parcel":
			skip_to_room(4)
		&"skip_room_5", &"skip_exit":
			skip_to_room(5)
		&"test_hurt":
			take_damage(20.0, -float(player.call("get_facing")))
		&"test_heal":
			current_health = max_health
			if is_instance_valid(player):
				player.set("current_health", int(round(max_health)))
				if player.has_method("reset_heal_charges"):
					player.call("reset_heal_charges")
			_update_hud()
		&"refill_shadow":
			if is_instance_valid(player):
				player.set("shadow_cooldown_remaining", 0.0)
				player.set("shadow_cooldown_total", 0.0)
				player.set("is_burnout_cooldown", false)
				player.set("shadow_time_used", 0.0)
				player.set("shadow_remaining_time", float(player.get("max_shadow_duration")))
				player.call("clear_light_exposure")
			_update_hud()


func _on_player_jumped() -> void:
	if is_instance_valid(_feel):
		var facing := float(player.call("get_facing")) if player.has_method("get_facing") else 1.0
		_feel.spawn_dust(self, player.global_position, "jump", facing, 0.85)


func _on_player_landed(impact_speed: float) -> void:
	if is_instance_valid(_feel):
		var strength := clampf(impact_speed / 550.0, 0.5, 1.35)
		var facing := float(player.call("get_facing")) if player.has_method("get_facing") else 1.0
		_feel.spawn_dust(self, player.global_position, "land", facing, strength)


func _on_player_dashed(direction: float, is_air_dash: bool) -> void:
	if is_instance_valid(_feel):
		if not is_air_dash:
			_feel.spawn_dust(self, player.global_position, "dash", direction, 1.1)
		_feel.spawn_speed_streaks(player.global_position, direction)
		var nudge_px := config.dash_camera_nudge if config != null else 18.0
		_feel.trigger_camera_nudge(Vector2(direction * nudge_px, 0.0))


func _on_player_afterimage_requested(tex: Texture2D, world_pos: Vector2, flip_h: bool, scale_vec: Vector2, offset_vec: Vector2) -> void:
	if is_instance_valid(_feel):
		_feel.spawn_afterimage(tex, world_pos, flip_h, scale_vec, offset_vec)


func _on_player_shadow_burnout_triggered(_world_pos: Vector2, _alert_radius: float) -> void:
	if is_instance_valid(_feel):
		_feel.add_trauma(0.45, 0.85)
	if is_instance_valid(hud):
		hud.call("show_message", "SHADOW BURNOUT — WATCHERS ALERTED!", 1.8)


func _on_player_shadow_activation_blocked(reason: StringName) -> void:
	if not is_instance_valid(hud):
		return
	if reason == &"light_suppressed" and hud.has_method("trigger_light_suppressed_feedback"):
		hud.call("trigger_light_suppressed_feedback")
	elif hud.has_method("trigger_shadow_blocked_feedback"):
		hud.call("trigger_shadow_blocked_feedback")


func _ensure_action(action_name: StringName, keycode: Key) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	for existing_event in InputMap.action_get_events(action_name):
		if existing_event is InputEventKey and existing_event.physical_keycode == keycode:
			return
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	InputMap.action_add_event(action_name, event)


func _ensure_strict_mouse_action(action_name: StringName, button_idx: MouseButton) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	InputMap.action_erase_events(action_name)
	var ev := InputEventMouseButton.new()
	ev.button_index = button_idx
	InputMap.action_add_event(action_name, ev)
