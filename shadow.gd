extends CharacterBody2D
## Shadow-form controller. TAB duration/cooldown and return effects live in level_1.gd.
## The supplied shadow strip supplies the silhouette; no replacement art is drawn.

@export_group("Movement")
@export var speed: float = 220.0
@export var acceleration: float = 1200.0
@export var deceleration: float = 1600.0
@export var idle_sheet: Texture2D
@export var use_optional_idle_sheet: bool = true
@export_range(0.1, 1.0, 0.05) var alpha_when_idle: float = 0.85

const FRAME_SIZE: int = 96
const SHADOW_SHEET_PATH: String = "res://sprites/shadow_idle_strip_12x1.png"

var is_active: bool = false
var _active_arrow: Polygon2D
var _motion_animation: StringName = &""
var _one_shot_animation_active: bool = false
var _one_shot_animation_name: StringName = &""

@onready var sprite: AnimatedSprite2D = get_node_or_null("Sprite2D") as AnimatedSprite2D
@onready var collision_shape: CollisionShape2D = get_node_or_null("CollisionShape2D") as CollisionShape2D
@onready var animation_player: AnimationPlayer = get_node_or_null("AnimationPlayer") as AnimationPlayer


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = 4
	# Keep the shadow's ability to pass through world objects; switch areas can
	# still detect it through their collision mask.
	collision_mask = 4
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	if sprite == null:
		push_error("Shadow needs an AnimatedSprite2D child named Sprite2D.")
		return

	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# The frame bottom is aligned with this body's origin (its feet).
	sprite.position = Vector2(0.0, -40.0)
	if collision_shape != null:
		collision_shape.position = Vector2(0.0, -28.0)
		var body_shape := RectangleShape2D.new()
		body_shape.size = Vector2(50.0, 52.0)
		collision_shape.shape = body_shape


	_setup_sprite_animations()
	if sprite != null and not sprite.animation_finished.is_connected(_on_sprite_animation_finished):
		sprite.animation_finished.connect(_on_sprite_animation_finished)
	if animation_player != null and not animation_player.animation_finished.is_connected(_on_animation_player_finished):
		animation_player.animation_finished.connect(_on_animation_player_finished)
	_create_active_indicator()
	_apply_shadow_tint()
	set_active(false)


func _setup_sprite_animations() -> void:
	if idle_sheet == null and use_optional_idle_sheet and ResourceLoader.exists(SHADOW_SHEET_PATH):
		idle_sheet = load(SHADOW_SHEET_PATH) as Texture2D

	if idle_sheet == null:
		if sprite.sprite_frames != null:
			if sprite.sprite_frames.has_animation("idle"):
				sprite.play("idle")
			elif sprite.sprite_frames.has_animation("default"):
				sprite.play("default")
			elif sprite.sprite_frames.get_animation_names().size() > 0:
				sprite.play(sprite.sprite_frames.get_animation_names()[0])
		else:
			push_warning("Shadow sprite sheet is missing; assign " + SHADOW_SHEET_PATH + " to restore the shadow art.")
		return

	var columns: int = int(idle_sheet.get_width() / FRAME_SIZE)
	var rows: int = int(idle_sheet.get_height() / FRAME_SIZE)
	if columns * rows != 12 or idle_sheet.get_width() % FRAME_SIZE != 0 or idle_sheet.get_height() % FRAME_SIZE != 0:
		push_warning("Shadow sheet must contain twelve 96x96 frames. Keeping the current SpriteFrames.")
		return

	var frames := SpriteFrames.new()
	if frames.has_animation("default"):
		frames.remove_animation("default")

	var idle_textures: Array[Texture2D] = []
	for row in range(rows):
		for column in range(columns):
			var frame := AtlasTexture.new()
			frame.atlas = idle_sheet
			frame.region = Rect2(column * FRAME_SIZE, row * FRAME_SIZE, FRAME_SIZE, FRAME_SIZE)
			idle_textures.append(frame)

	_add_animation(frames, "idle", idle_textures, 10.0, true)
	# No separate walk/attack/heal sheets were supplied. Keep the hooks ready
	# without fabricating new poses; level_1.gd handles placeholder feedback.
	_add_animation(frames, "walk", idle_textures, 12.0, true)
	var single_frame: Array[Texture2D] = [idle_textures[0]]
	_add_animation(frames, "attack", single_frame, 8.0, false)
	_add_animation(frames, "heal", single_frame, 8.0, false)

	sprite.sprite_frames = frames
	sprite.play("idle")
	_motion_animation = &"idle"


func _add_animation(
	frames: SpriteFrames,
	animation_name: StringName,
	textures: Array[Texture2D],
	fps: float,
	loop: bool
) -> void:
	frames.add_animation(animation_name)
	frames.set_animation_speed(animation_name, fps)
	frames.set_animation_loop(animation_name, loop)
	for frame_texture in textures:
		frames.add_frame(animation_name, frame_texture)


func _create_active_indicator() -> void:
	_active_arrow = Polygon2D.new()
	_active_arrow.name = "ActiveArrow"
	_active_arrow.polygon = PackedVector2Array([
		Vector2(-7.0, -96.0),
		Vector2(7.0, -96.0),
		Vector2(0.0, -84.0)
	])
	_active_arrow.color = Color("#a6c7ce")
	_active_arrow.z_index = 10
	add_child(_active_arrow)


func _physics_process(delta: float) -> void:
	var direction := Vector2.ZERO
	if is_active:
		direction = Input.get_vector("move_left", "move_right", "move_up", "move_down")

	if direction.length_squared() > 0.0:
		velocity = velocity.move_toward(direction * speed, maxf(acceleration, 0.0) * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, maxf(deceleration, 0.0) * delta)

	if sprite != null:
		if direction.x < 0.0:
			sprite.flip_h = true
		elif direction.x > 0.0:
			sprite.flip_h = false

		if not _one_shot_animation_active:
			var next_animation: StringName = &"walk" if direction.length_squared() > 0.0 else &"idle"
			if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(next_animation) and sprite.animation != next_animation:
				sprite.play(next_animation)
				_motion_animation = next_animation

	move_and_slide()


func set_active(value: bool) -> void:
	is_active = value
	if not value:
		# The inactive shadow follows through level_1.gd; it must not drift on its own.
		velocity = Vector2.ZERO
		_play_idle_animation()
	if is_instance_valid(_active_arrow):
		_active_arrow.visible = value
	_apply_shadow_tint()


func _play_idle_animation() -> void:
	_one_shot_animation_active = false
	_one_shot_animation_name = &""
	if animation_player != null and animation_player.is_playing():
		animation_player.stop()
	if sprite == null or sprite.sprite_frames == null:
		return
	if sprite.sprite_frames.has_animation("idle"):
		sprite.play("idle")
		_motion_animation = &"idle"
	elif sprite.sprite_frames.has_animation("default"):
		sprite.play("default")
		_motion_animation = &"default"


func _on_sprite_animation_finished() -> void:
	if _one_shot_animation_active and sprite != null and sprite.animation == _one_shot_animation_name:
		_one_shot_animation_active = false
		_one_shot_animation_name = &""


func _on_animation_player_finished(animation_name: StringName) -> void:
	if _one_shot_animation_active and animation_name == _one_shot_animation_name:
		_one_shot_animation_active = false
		_one_shot_animation_name = &""


func _apply_shadow_tint() -> void:
	if sprite == null:
		return
	# Preserve the source palette exactly. Only apply the requested translucency.
	sprite.modulate = Color(1.0, 1.0, 1.0, clampf(alpha_when_idle, 0.1, 1.0))


func play_optional_animation(animation_name: StringName) -> bool:
	var is_one_shot: bool = animation_name in [&"attack", &"heal", &"enter_shadow", &"return_from_shadow"]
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

	sprite.play(animation_name)
	return true
