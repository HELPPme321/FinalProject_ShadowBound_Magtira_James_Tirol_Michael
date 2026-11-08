extends Node2D
## TAB transformation (Courier <-> Shadow). 12 frames, 128x128, 14 fps = 0.86 s per direction.
## Your character scripts stay untouched. From your TAB handler call ONE line:
##
##     $ShadowSwitchFX.to_shadow(courier_sprite, shadow_sprite)    # Courier -> Shadow
##     $ShadowSwitchFX.to_courier(shadow_sprite, courier_sprite)   # Shadow -> Courier
##
## Signals: `switched` (the moment of the swap - flip your gameplay state here) and `finished`.
## The old form breaks into cyan-violet embers from the feet up while the new form is pushed out
## of the rift, so both directions look identical and seamless. Works with any sprite art.
##
## Playback: out/in sheets are one-shot (no loop). Frames 0-3 the rift opens and shadow tendrils
## gather, 4-6 peak flash and swap, 7-11 smoke and embers clear. `rift_loop_sheet.png` (6 frames, loop)
## and `wisp_loop_sheet.png` are extras for a standing portal or ambient wisps.

signal switched
signal finished

const SHEET_OUT := "res://shadowbound_fx/assets/fx/shadow_switch/switch_out_sheet.png"
const SHEET_IN := "res://shadowbound_fx/assets/fx/shadow_switch/switch_in_sheet.png"
const DISSOLVE := preload("res://shadowbound_fx/shaders/shadow_dissolve.gdshader")
const LIGHT := "res://shadowbound_fx/assets/fx/light_soft.png"
const SPARK := "res://shadowbound_fx/assets/fx/particles/shadow_spark.png"
const TRANSFORM_ACCENT := "res://shadowbound_environment/fx/transform_sheet_8x1.png"
const ACCENT_FRAME := 96
const ACCENT_FRAMES := 8
const ACCENT_FPS := 14.0
const FRAME := 128
const FRAMES := 12
const FEET := Vector2(64, 118)       # feet position inside a frame

@export var fps := 14.0
@export var feet_offset := Vector2.ZERO
@export var spark_particles := true

var _sprite: AnimatedSprite2D
var _burst: AnimatedSprite2D
var _sparks: GPUParticles2D
var _light: PointLight2D
var _busy := false


func _ready() -> void:
	z_index = 3
	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = _build_frames()
	_sprite.centered = false
	_sprite.position = -FEET + feet_offset
	_sprite.visible = false
	add_child(_sprite)

	_burst = AnimatedSprite2D.new()
	_burst.name = "SuppliedTransformEnergy"
	_burst.sprite_frames = _build_transform_burst()
	_burst.centered = false
	_burst.position = Vector2(-48.0, -88.0)
	_burst.visible = false
	_burst.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_burst.z_index = 2
	_burst.animation_finished.connect(_on_burst_finished)
	add_child(_burst)

	_sparks = _make_sparks()
	add_child(_sparks)
	_light = PointLight2D.new()
	_light.texture = load(LIGHT)
	_light.color = Color(0.55, 0.45, 1.0)
	_light.energy = 0.0
	_light.texture_scale = 1.6
	_light.position = feet_offset + Vector2(0, -32)
	add_child(_light)


func is_busy() -> bool:
	return _busy


func to_shadow(courier: CanvasItem, shadow: CanvasItem) -> void:
	_run("out", courier, shadow)


func to_courier(shadow: CanvasItem, courier: CanvasItem) -> void:
	_run("in", shadow, courier)


func _run(mode: String, old_form: CanvasItem, new_form: CanvasItem) -> void:
	if _busy:
		return
	_busy = true
	var old_mat := old_form.material
	var new_mat := new_form.material
	var m_old := _make_material(_bounds(old_form))
	var m_new := _make_material(_bounds(new_form))
	m_new.set_shader_parameter("progress", 1.0)       # starts invisible
	old_form.material = m_old
	new_form.material = m_new
	new_form.visible = true

	_sprite.sprite_frames.set_animation_speed(mode, fps)
	_sprite.visible = true
	_sprite.play(mode)

	# The supplied eight-frame energy tendril overlays the directional dissolve.
	# The existing Courier and Shadow sprites remain unmodified.
	_burst.visible = true
	_burst.frame = 0
	_burst.modulate = Color(0.70, 0.56, 1.0, 1.0) if mode == "out" else Color(0.45, 0.96, 0.88, 1.0)
	_burst.play("burst")

	if spark_particles:
		_sparks.restart()
		_sparks.emitting = true

	var dur := float(FRAMES) / fps
	var tw := create_tween().set_parallel(true)
	tw.tween_method(func(v: float) -> void: m_old.set_shader_parameter("progress", v), 0.0, 1.0, dur * 0.42).set_delay(dur * 0.14)
	tw.tween_method(func(v: float) -> void: m_new.set_shader_parameter("progress", v), 1.0, 0.0, dur * 0.42).set_delay(dur * 0.40)
	tw.tween_property(_light, "energy", 1.1, dur * 0.18).set_delay(dur * 0.30).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_light, "energy", 0.0, dur * 0.35).set_delay(dur * 0.48).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void: switched.emit()).set_delay(dur * 0.45)
	tw.tween_callback(func() -> void:
		old_form.visible = false
		old_form.material = old_mat
		new_form.material = new_mat
		_sprite.visible = false
		_busy = false
		finished.emit()
	).set_delay(dur + 0.05)


func _on_burst_finished() -> void:
	if is_instance_valid(_burst):
		_burst.visible = false


func _build_transform_burst() -> SpriteFrames:
	var sheet := load(TRANSFORM_ACCENT) as Texture2D
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	frames.add_animation("burst")
	frames.set_animation_speed("burst", ACCENT_FPS)
	frames.set_animation_loop("burst", false)
	for i in ACCENT_FRAMES:
		var atlas_frame := AtlasTexture.new()
		atlas_frame.atlas = sheet
		atlas_frame.region = Rect2(i * ACCENT_FRAME, 0, ACCENT_FRAME, ACCENT_FRAME)
		frames.add_frame("burst", atlas_frame)
	return frames


func _bounds(n: CanvasItem) -> Vector2:
	## (top_y, height) of the sprite in local pixels, so the dissolve runs feet -> head.
	if n is AnimatedSprite2D:
		var a := n as AnimatedSprite2D
		if a.sprite_frames:
			var tex := a.sprite_frames.get_frame_texture(a.animation, a.frame)
			if tex:
				var h := float(tex.get_height())
				return Vector2((-h * 0.5 if a.centered else 0.0) + a.offset.y, h)
	elif n is Sprite2D:
		var s := n as Sprite2D
		if s.texture:
			var h := float(s.texture.get_height()) / float(maxi(1, s.vframes))
			return Vector2((-h * 0.5 if s.centered else 0.0) + s.offset.y, h)
	return Vector2(-16.0, 32.0)


func _make_material(b: Vector2) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = DISSOLVE
	m.set_shader_parameter("top_y", b.x)
	m.set_shader_parameter("height", b.y)
	m.set_shader_parameter("progress", 0.0)
	return m


func _build_frames() -> SpriteFrames:
	var f := SpriteFrames.new()
	f.remove_animation("default")
	for pair in [["out", SHEET_OUT], ["in", SHEET_IN]]:
		var sheet: Texture2D = load(pair[1])
		f.add_animation(pair[0])
		f.set_animation_speed(pair[0], fps)
		f.set_animation_loop(pair[0], false)
		for i in FRAMES:
			var at := AtlasTexture.new()
			at.atlas = sheet
			at.region = Rect2(i * FRAME, 0, FRAME, FRAME)
			f.add_frame(pair[0], at)
	return f


func _make_sparks() -> GPUParticles2D:
	var p := GPUParticles2D.new()
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(10.0, 16.0, 1.0)
	m.direction = Vector3(0.0, -1.0, 0.0)
	m.spread = 180.0
	m.initial_velocity_min = 14.0
	m.initial_velocity_max = 46.0
	m.gravity = Vector3(0.0, -10.0, 0.0)
	m.damping_min = 20.0
	m.damping_max = 40.0
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.15, 0.7, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(0.8, 0.7, 1.0, 1), Color(0.5, 0.3, 1.0, 0)])
	var gt := GradientTexture1D.new()
	gt.gradient = g
	m.color_ramp = gt
	p.process_material = m
	p.texture = load(SPARK)
	p.amount = 28
	p.lifetime = 0.8
	p.one_shot = true
	p.explosiveness = 0.5
	p.emitting = false
	p.position = feet_offset + Vector2(0, -32)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = add
	return p
