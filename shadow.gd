extends CharacterBody2D
## Separated shadow controller. TAB/timer decisions live in level_1.gd.

@export var speed: float = 220.0
@export var idle_sheet: Texture2D
@export var use_optional_idle_sheet: bool = true
@export_range(0.1, 1.0, 0.05) var alpha_when_idle: float = 0.85

var is_active: bool = false
var _active_arrow: Polygon2D

@onready var sprite: AnimatedSprite2D = get_node_or_null("Sprite2D") as AnimatedSprite2D
@onready var glow: CanvasItem = get_node_or_null("Glow") as CanvasItem
@onready var collision_shape: CollisionShape2D = get_node_or_null("CollisionShape2D") as CollisionShape2D


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = 4
	# The shadow keeps its original design choice of passing through world
	# geometry. Switch areas can still detect it via collision layer 3.
	collision_mask = 4
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	if sprite == null:
		push_error("Shadow needs an AnimatedSprite2D child named Sprite2D.")
		return

	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.position = Vector2(0.0, -48.0)
	if collision_shape != null:
		collision_shape.position = Vector2(0.0, -26.0)
		var capsule := CapsuleShape2D.new()
		capsule.radius = 10.0
		capsule.height = 48.0
		collision_shape.shape = capsule

	if glow != null:
		glow.visible = false

	_setup_idle_animation()
	_create_active_indicator()
	_apply_shadow_tint(false)


func _setup_idle_animation() -> void:
	if idle_sheet == null and use_optional_idle_sheet:
		var candidates := [
			"res://sprites/shadow_idle_sheet_6x2.png",
			"res://sprites/shadow_idle_strip_12x1.png"
		]
		for path in candidates:
			if ResourceLoader.exists(path):
				idle_sheet = load(path) as Texture2D
				break

	if idle_sheet != null:
		var columns := int(idle_sheet.get_width() / 96)
		var rows := int(idle_sheet.get_height() / 96)
		if columns * rows == 12:
			# Reuse scene frames so future attack/heal clips survive idle setup.
			var frames: SpriteFrames = sprite.sprite_frames
			if frames == null:
				frames = SpriteFrames.new()
			if frames.has_animation("idle"):
				frames.remove_animation("idle")
			frames.add_animation("idle")
			frames.set_animation_speed("idle", 10.0)
			frames.set_animation_loop("idle", true)
			for row in range(rows):
				for column in range(columns):
					var frame := AtlasTexture.new()
					frame.atlas = idle_sheet
					frame.region = Rect2(column * 96, row * 96, 96, 96)
					frames.add_frame("idle", frame)
			sprite.sprite_frames = frames
			sprite.play("idle")
			return
		push_warning("Shadow sheet should contain twelve 96x96 frames; keeping its available scene animation.")

	# The animated sprite scene can be opened without custom art installed.
	if sprite.sprite_frames != null:
		if sprite.sprite_frames.has_animation("idle"):
			sprite.play("idle")
		elif sprite.sprite_frames.has_animation("default"):
			sprite.play("default")
		elif sprite.sprite_frames.get_animation_names().size() > 0:
			sprite.play(sprite.sprite_frames.get_animation_names()[0])
	else:
		# Clear procedural fallback silhouette, replaced automatically when
		# the real idle sheet is assigned in the Inspector.
		var silhouette := Polygon2D.new()
		silhouette.name = "FallbackSilhouette"
		silhouette.polygon = PackedVector2Array([
			Vector2(-10, -78), Vector2(4, -82), Vector2(15, -69),
			Vector2(12, -56), Vector2(20, -38), Vector2(15, -18),
			Vector2(11, 0), Vector2(-11, 0), Vector2(-17, -20),
			Vector2(-20, -40), Vector2(-13, -57), Vector2(-16, -68)
		])
		silhouette.color = Color(0.12, 0.08, 0.25, alpha_when_idle)
		add_child(silhouette)
		sprite.visible = false
		push_warning("Shadow idle sheet missing; using procedural silhouette until the sprite sheet is assigned.")


func _create_active_indicator() -> void:
	_active_arrow = Polygon2D.new()
	_active_arrow.name = "ActiveArrow"
	_active_arrow.polygon = PackedVector2Array([
		Vector2(-7.0, -99.0),
		Vector2(7.0, -99.0),
		Vector2(0.0, -87.0)
	])
	_active_arrow.color = Color("#aa98b6")
	_active_arrow.z_index = 10
	add_child(_active_arrow)


func _physics_process(_delta: float) -> void:
	if not is_active:
		velocity = Vector2.ZERO
		return

	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = direction * speed
	if sprite != null and direction.x != 0.0:
		sprite.flip_h = direction.x < 0.0
	move_and_slide()


func set_active(value: bool) -> void:
	is_active = value
	if is_instance_valid(_active_arrow):
		_active_arrow.visible = value
	_apply_shadow_tint(value)
	if glow != null:
		glow.visible = false


func _apply_shadow_tint(_active: bool) -> void:
	if sprite == null:
		return
	var alpha := clampf(alpha_when_idle, 0.1, 1.0)
	# Preserve the source palette exactly; only alpha is changed.
	sprite.modulate = Color(1.0, 1.0, 1.0, alpha)


func play_optional_animation(animation_name: StringName) -> bool:
	var animation_player := get_node_or_null("AnimationPlayer") as AnimationPlayer
	if animation_player != null and animation_player.has_animation(animation_name):
		animation_player.play(animation_name)
		return true
	if sprite != null and sprite.sprite_frames != null and sprite.sprite_frames.has_animation(animation_name):
		sprite.play(animation_name)
		return true
	return false
