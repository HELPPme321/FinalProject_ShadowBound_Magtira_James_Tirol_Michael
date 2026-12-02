extends Node2D
## Level 2: "The Flooded Market" — 5-Room Stealth-Action Vertical Slice (Zero-Lag).
## Room 1: Sunken Pier (Searchlight + Drawbridge)
## Room 2: Awning Bazaar (MarketAwnings + Searchlight Breaker + Guard 1)
## Room 3: Electrified Canal (Live Floodwater + Overhead Truss + Guards 2 & 3 + 5.0s Gate)
## Room 4: Watchtower Square (Two-Tier Plaza + Regime Crate Lore + Cross-Searchlights + Guards 4 & 5)
## Room 5: Floodgate Lockdown (Drawbridge5 + Searchlight5 + Guards 6, 7, 8 + 5.5s Exit -> Chapter 3)
## Preserves 100% of Level 1 locked mechanics: LMB-only rear ambush, 3-stage Break & Hunt,
## ShadowGrates, proportional/burnout cooldowns, 3/3 capped healing, YOU DIED screen, 0 PointLight2D.

signal room_changed(room_index: int, room_title: String)
signal level_completed
signal health_depleted

const DEFAULT_CONFIG_PATH := "res://resources/movement_config.tres"
const GAME_FEEL_SCRIPT := preload("res://scripts/game_feel.gd")
const DEBUG_COLLISION_SCRIPT := preload("res://scripts/debug_collision_overlay.gd")
const NEXT_LEVEL_SCENE := "res://scenes/level_3_placeholder.tscn"

const GROUND_Y: float = 220.0
const LEVEL_LEFT_LIMIT: float = -40.0
const LEVEL_RIGHT_LIMIT: float = 8200.0
const LEVEL_TOP_LIMIT: float = -280.0
const LEVEL_BOTTOM_LIMIT: float = 360.0

const ROOM_SPAWN_POS := {
	1: Vector2(120.0, GROUND_Y),
	2: Vector2(1420.0, GROUND_Y),
	3: Vector2(2940.0, GROUND_Y),
	4: Vector2(4540.0, GROUND_Y),
	5: Vector2(6300.0, GROUND_Y),
}
const ROOM_TITLES := {
	1: "ROOM 01 // SUNKEN PIER — SEARCHLIGHTS & DRAWBRIDGE",
	2: "ROOM 02 // AWNING BAZAAR — SHADE & BREAKERS",
	3: "ROOM 03 // ELECTRIFIED CANAL — CUT CANAL POWER",
	4: "ROOM 04 // WATCHTOWER SQUARE — TWO-TIER AMBUSH",
	5: "ROOM 05 // FLOODGATE LOCKDOWN — FINAL ESCAPE",
}

@export var config: MovementConfig
@export var camera_lookahead_px: float = 42.0

var max_health: float = 100.0
var current_health: float = 100.0
var current_room: int = 1
var _active_checkpoint_pos: Vector2 = Vector2(120.0, GROUND_Y)
var _is_dead: bool = false
var _exit_triggered: bool = false
var _regime_log_shown: bool = false

var _feel: Node
var _debug_collision: Node2D
var _camera_focus: Vector2 = Vector2(160.0, 180.0)
var _lookahead_x: float = 0.0
var _death_drama_tween: Tween = null
var _night_watchers: Array[CharacterBody2D] = []
var _searchlights: Array[Node2D] = []
var _floodwater_zones: Array[Area2D] = []
var _drawbridges: Array[StaticBody2D] = []

@onready var player: CharacterBody2D = $Player
@onready var shadow: CharacterBody2D = $shadow
@onready var camera: Camera2D = $Camera2D
@onready var backdrop: Node2D = $CityBackdrop
@onready var hud: CanvasLayer = $GameHUD

@onready var light_breaker: Area2D = get_node_or_null("Room1_SunkenPier/LightBreaker") as Area2D
@onready var drawbridge1: StaticBody2D = get_node_or_null("Room1_SunkenPier/Drawbridge1") as StaticBody2D
@onready var switch1: Area2D = get_node_or_null("Room1_SunkenPier/Switch1") as Area2D
@onready var breaker2a: Area2D = get_node_or_null("Room2_AwningBazaar/Breaker2A") as Area2D
@onready var door2: StaticBody2D = get_node_or_null("Room2_AwningBazaar/Door2") as StaticBody2D
@onready var switch2b: Area2D = get_node_or_null("Room2_AwningBazaar/Switch2B") as Area2D
@onready var switch3a: Area2D = get_node_or_null("Room3_ElectrifiedCanal/Switch3A") as Area2D
@onready var door3: StaticBody2D = get_node_or_null("Room3_ElectrifiedCanal/Door3") as StaticBody2D
@onready var switch3b: Area2D = get_node_or_null("Room3_ElectrifiedCanal/Switch3B") as Area2D
@onready var switch4a: Area2D = get_node_or_null("Room4_WatchtowerSquare/Switch4A") as Area2D
@onready var door4: StaticBody2D = get_node_or_null("Room4_WatchtowerSquare/Door4") as StaticBody2D
@onready var switch4b: Area2D = get_node_or_null("Room4_WatchtowerSquare/Switch4B") as Area2D
@onready var drawbridge5: StaticBody2D = get_node_or_null("Room5_FloodgateLockdown/Drawbridge5") as StaticBody2D
@onready var switch5a: Area2D = get_node_or_null("Room5_FloodgateLockdown/Switch5A") as Area2D
@onready var exit_door: StaticBody2D = get_node_or_null("Room5_FloodgateLockdown/ExitDoor") as StaticBody2D
@onready var switch5b: Area2D = get_node_or_null("Room5_FloodgateLockdown/Switch5B") as Area2D
@onready var exit_beacon: Area2D = get_node_or_null("Room5_FloodgateLockdown/ExitBeacon") as Area2D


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
		if backdrop.has_method("apply_flooded_market_grade"):
			backdrop.call("apply_flooded_market_grade")
		elif backdrop.has_method("snap_colors_to_awakening"):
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
	_bind_all_level2_hazards()
	_connect_signals()

	var sm := get_node_or_null("/root/SoundManager")
	if sm != null and sm.has_method("start_ambient_loops"):
		sm.call("start_ambient_loops")

	if is_instance_valid(hud) and hud.has_method("bind_debug_panel"):
		hud.call("bind_debug_panel", config, player, self)

	Engine.time_scale = 1.0
	_set_room(1, ROOM_SPAWN_POS[1], true)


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


func _bind_all_level2_hazards() -> void:
	_searchlights.clear()
	for node in get_tree().get_nodes_in_group("light_hazards"):
		if node is Node2D and is_instance_valid(node):
			var sl := node as Node2D
			sl.set("target_player", player)
			sl.set("target_shadow", shadow)
			if sl.has_signal("alarm_triggered") and not sl.is_connected("alarm_triggered", _on_searchlight_alarm):
				sl.connect("alarm_triggered", _on_searchlight_alarm)
			_searchlights.append(sl)

	_floodwater_zones.clear()
	for node in get_tree().get_nodes_in_group("floodwater_zones"):
		if node is Area2D and is_instance_valid(node):
			_floodwater_zones.append(node as Area2D)

	_drawbridges.clear()
	for node in get_tree().get_nodes_in_group("market_drawbridges"):
		if node is StaticBody2D and is_instance_valid(node):
			_drawbridges.append(node as StaticBody2D)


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

	for canal: Area2D in get_tree().get_nodes_in_group("lethal_canals"):
		if is_ancestor_of(canal):
			canal.body_entered.connect(_on_lethal_canal_entered)
	if is_instance_valid(light_breaker):
		light_breaker.connect("activated", func() -> void: _announce_gate("SEARCHLIGHT OFF", 0.12))
	if is_instance_valid(drawbridge1) and drawbridge1.has_signal("lowered"):
		drawbridge1.connect("lowered", func() -> void: _announce_gate("DRAWBRIDGE 01 LOWERED — CROSS TO AWNING BAZAAR!", 0.22))
	if is_instance_valid(breaker2a) and breaker2a.has_signal("activated"):
		breaker2a.connect("activated", func() -> void: _announce_gate("BAZAAR SEARCHLIGHT KILLED — FLANK THE WATCHER!", 0.16))
	if is_instance_valid(door2) and door2.has_signal("opened"):
		door2.connect("opened", func() -> void: _announce_gate("BAZAAR GATE OPEN — ENTER ELECTRIFIED CANAL!", 0.18))
	if is_instance_valid(door3) and door3.has_signal("opened"):
		door3.connect("opened", func() -> void: _announce_gate("CANAL GATE OPEN (5.0s) — SPRINT TO WATCHTOWER SQUARE!", 0.20))
	if is_instance_valid(switch4a) and switch4a.has_signal("activated"):
		switch4a.connect("activated", func() -> void: _announce_gate("WEST TOWER SEARCHLIGHT KILLED — CLEAR THE PLAZA!", 0.18))
	if is_instance_valid(door4) and door4.has_signal("opened"):
		door4.connect("opened", func() -> void: _announce_gate("PLAZA GATE UNLOCKED — ENTER FLOODGATE LOCKDOWN!", 0.22))
	if is_instance_valid(drawbridge5) and drawbridge5.has_signal("lowered"):
		drawbridge5.connect("lowered", func() -> void: _announce_gate("LOCKYARD SEARCHLIGHT KILLED & BRIDGE LOWERED!", 0.24))
	if is_instance_valid(exit_door) and exit_door.has_signal("opened"):
		exit_door.connect("opened", func() -> void: _announce_gate(_exit_gate_message(), 0.28))
	if is_instance_valid(exit_beacon) and exit_beacon.has_signal("exit_reached"):
		exit_beacon.connect("exit_reached", _on_exit_beacon_reached)

	var lore_trigger := get_node_or_null("Room4_WatchtowerSquare/RegimeLogTrigger") as Area2D
	if is_instance_valid(lore_trigger):
		lore_trigger.body_entered.connect(_on_regime_log_entered)


func _on_regime_log_entered(body: Node2D) -> void:
	if _regime_log_shown or body != player or _is_dead:
		return
	_regime_log_shown = true
	if is_instance_valid(hud) and hud.has_method("show_message"):
		hud.call("show_message", "REGIME LOG #04 — SUBJECT EXTRACTION EN ROUTE TO SIGNAL TOWER", 3.2)


func _exit_gate_message() -> String:
	return "FLOODGATE EXIT OPEN (5.5s) - SPRINT TO THE BEACON!"


func _announce_gate(msg: String, trauma: float) -> void:
	if is_instance_valid(_feel):
		_feel.add_trauma(trauma, 0.78)
	if is_instance_valid(hud):
		hud.call("show_message", msg, 2.0)


func _on_searchlight_alarm(_origin: Vector2, _radius: float) -> void:
	if is_instance_valid(_feel):
		_feel.add_trauma(0.32, 0.80)


func get_level_state_name() -> StringName:
	match current_room:
		1: return &"Room1_SunkenPier"
		2: return &"Room2_AwningBazaar"
		3: return &"Room3_ElectrifiedCanal"
		4: return &"Room4_WatchtowerSquare"
		5: return &"Room5_FloodgateLockdown"
	return &"Room1_SunkenPier"


# ============================================================================
# TACTICAL COMBAT RESOLUTION (Strict Sneak-Behind-Only Ambush vs. Guards)
# ============================================================================
func _on_player_shadow_strike_executed(attacker_pos: Vector2, facing_dir: float, reach: float, is_shadow_form: bool) -> void:
	if _is_dead:
		return
	var sm := get_node_or_null("/root/SoundManager")

	# 1. Synchronous live flashlight & searchlight check across ALL alive guards & searchlights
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
		if dx * facing_dir < -26.0:
			continue
		if player.has_method("mark_target_hit_this_swing") and not bool(player.call("mark_target_hit_this_swing", nw.get_instance_id())):
			continue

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
				if sm != null and sm.has_method("play_execution_strike"):
					sm.call("play_execution_strike")
				elif sm != null and sm.has_method("play_critic_attack"):
					sm.call("play_critic_attack")
				if is_instance_valid(_feel):
					_feel.hit_stop(0.08, 0.06)
					_feel.add_trauma(0.38, 0.90)
					_feel.spawn_damage_burst(g_center)
			elif stage == 2:
				if sm != null and sm.has_method("play_lens_shatter"):
					sm.call("play_lens_shatter")
				elif sm != null and sm.has_method("play_critic_attack"):
					sm.call("play_critic_attack")
				if is_instance_valid(_feel):
					_feel.hit_stop(0.05, 0.08)
					_feel.add_trauma(0.28, 0.82)
					_feel.spawn_damage_burst(g_center)
			else:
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
	if is_instance_valid(backdrop) and backdrop.has_method("apply_flooded_market_grade"):
		backdrop.call("apply_flooded_market_grade")

	for nw in _night_watchers:
		if is_instance_valid(nw) and nw.has_method("reset_state"):
			nw.call("reset_state")
	for sl in _searchlights:
		if is_instance_valid(sl) and sl.has_method("reset_state"):
			sl.call("reset_state")
	for fw in _floodwater_zones:
		if is_instance_valid(fw) and fw.has_method("reset_state"):
			fw.call("reset_state")
	for db in _drawbridges:
		if is_instance_valid(db) and db.has_method("reset_state"):
			db.call("reset_state")
	if is_instance_valid(exit_beacon) and exit_beacon.has_method("reset_beacon"):
		exit_beacon.call("reset_beacon")

	if clamped >= 2 and is_instance_valid(drawbridge1) and drawbridge1.has_method("lower_bridge"):
		drawbridge1.call("lower_bridge")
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
		hud.call("set_stage_label", "LEVEL 02 COMPLETE // THE FLOODED MARKET CLEARED")
		hud.call("show_message", "BREACHED THE FLOODGATE — THE IRON CITADEL AWAITS...", 2.4)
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
# HEALTH, DEATH & CHECKPOINT-AWARE RESPAWN (Preserves Cleared Rooms!)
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


func _on_lethal_canal_entered(body: Node2D) -> void:
	if body != player or _is_dead or _exit_triggered:
		return
	current_health = 0.0
	player.set("current_health", 0)
	_update_hud()
	_trigger_player_death()


func respawn_operative() -> void:
	_is_dead = false
	current_health = max_health
	if _death_drama_tween and _death_drama_tween.is_valid():
		_death_drama_tween.kill()
	Engine.time_scale = 1.0
	get_tree().paused = false
	if is_instance_valid(camera):
		camera.zoom = Vector2.ONE
	if is_instance_valid(backdrop) and backdrop.has_method("apply_flooded_market_grade"):
		backdrop.call("apply_flooded_market_grade")
	if is_instance_valid(hud):
		hud.call("hide_death_overlay")

	# Reset only current & upcoming rooms so cleared rooms remain unlocked/cleared!
	for nw in _night_watchers:
		if not is_instance_valid(nw):
			continue
		var g_room := int(nw.get("room_index"))
		if g_room >= current_room or not bool(nw.get("is_dead")):
			nw.call("reset_state")
	for sl in _searchlights:
		if is_instance_valid(sl) and int(sl.get("room_index")) >= current_room:
			sl.call("reset_state")
	for fw in _floodwater_zones:
		if is_instance_valid(fw) and int(fw.get("room_index")) >= current_room:
			fw.call("reset_state")
	for db in _drawbridges:
		if is_instance_valid(db) and int(db.get("room_index")) >= current_room:
			db.call("reset_state")

	if current_room <= 1:
		for n in [drawbridge1, switch1, light_breaker]:
			if is_instance_valid(n) and n.has_method("reset_state"): n.call("reset_state")
	if current_room <= 2:
		for n in [breaker2a, door2, switch2b]:
			if is_instance_valid(n) and n.has_method("reset_state"): n.call("reset_state")
	if current_room <= 3:
		for n in [switch3a, door3, switch3b]:
			if is_instance_valid(n) and n.has_method("reset_state"): n.call("reset_state")
	if current_room <= 4:
		for n in [switch4a, door4, switch4b]:
			if is_instance_valid(n) and n.has_method("reset_state"): n.call("reset_state")
	if current_room <= 5:
		for n in [drawbridge5, switch5a, exit_door, switch5b]:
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
