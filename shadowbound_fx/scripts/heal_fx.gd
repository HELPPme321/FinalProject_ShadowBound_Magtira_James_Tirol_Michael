extends Node2D
## Healing effect for the H key. 8 frames, 96x96, 12 fps = 0.67 s.
## Add it as a child of the player (or place it at the player's feet) and call play().
## It never touches your player scripts:  $HealFX.play()   ->  signal finished
##
## Playback: Frames 0-1 gather, 2-3 rise, 4-5 healing pulse (the dome ring), 6-7 fade out. Do not loop.

signal finished

const SHEET := "res://shadowbound_environment/fx/heal_sheet_8x1.png"
const LIGHT := "res://shadowbound_fx/assets/fx/light_soft.png"
const PLUS := "res://shadowbound_fx/assets/fx/particles/heal_plus_small.png"
const FRAME := 96
const FRAMES := 8
const FEET := Vector2(48, 87)      # feet position inside a frame

@export var fps := 12.0
@export var feet_offset := Vector2.ZERO
@export var extra_particles := true
@export var light_energy := 0.9

var _sprite: AnimatedSprite2D
var _plus: GPUParticles2D
var _follow_target: Node2D
var _light: PointLight2D


func _ready() -> void:
	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = _build_frames()
	_sprite.centered = false
	_sprite.position = -FEET + feet_offset
	_sprite.visible = false
	add_child(_sprite)
	_sprite.animation_finished.connect(_on_finished)

	_plus = _make_plus_particles()
	add_child(_plus)

	_light = PointLight2D.new()
	_light.texture = load(LIGHT)
	_light.color = Color(0.4, 1.0, 0.8)
	_light.energy = 0.0
	_light.texture_scale = 1.4
	_light.position = feet_offset + Vector2(0, -28)
	add_child(_light)
	z_index = 3


func play(follow_target: Node2D = null) -> void:
	_follow_target = follow_target
	if is_instance_valid(_follow_target):
		global_position = _follow_target.global_position
	_sprite.visible = true
	_sprite.sprite_frames.set_animation_speed("heal", fps)
	_sprite.play("heal")
	if extra_particles:
		_plus.restart()
		_plus.emitting = true
	var tw := create_tween()
	tw.tween_property(_light, "energy", light_energy, 0.25).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_light, "energy", 0.0, 0.5).set_trans(Tween.TRANS_SINE)


func _process(_delta: float) -> void:
	if is_instance_valid(_follow_target):
		global_position = _follow_target.global_position


func _on_finished() -> void:
	_sprite.visible = false
	_follow_target = null
	finished.emit()


func _build_frames() -> SpriteFrames:
	var sheet: Texture2D = load(SHEET)
	var f := SpriteFrames.new()
	f.remove_animation("default")
	f.add_animation("heal")
	f.set_animation_speed("heal", fps)
	f.set_animation_loop("heal", false)
	for i in FRAMES:
		var at := AtlasTexture.new()
		at.atlas = sheet
		at.region = Rect2(i * FRAME, 0, FRAME, FRAME)
		f.add_frame("heal", at)
	return f


func _make_plus_particles() -> GPUParticles2D:
	var p := GPUParticles2D.new()
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(14.0, 3.0, 1.0)
	m.direction = Vector3(0.0, -1.0, 0.0)
	m.spread = 12.0
	m.initial_velocity_min = 22.0
	m.initial_velocity_max = 44.0
	m.gravity = Vector3.ZERO
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.2, 0.75, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var gt := GradientTexture1D.new()
	gt.gradient = g
	m.color_ramp = gt
	p.process_material = m
	p.texture = load(PLUS)
	p.amount = 10
	p.lifetime = 0.9
	p.one_shot = true
	p.explosiveness = 0.35
	p.emitting = false
	p.position = feet_offset + Vector2(0, -6)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = add
	return p
