extends Node2D
## Layered 2D dystopian city backdrop.
## Uses the supplied transparent pixel-art layers, parallax, rain, fog, neon flicker,
## animated lamp lights, and light-restriction zones. It does not change level geometry.

@export var camera_path: NodePath = NodePath("../Camera2D")
@export_range(0.0, 0.15, 0.01) var sky_parallax: float = 0.01
@export_range(0.0, 0.30, 0.01) var far_parallax: float = 0.07
@export_range(0.0, 0.45, 0.01) var mid_parallax: float = 0.16
@export_range(0.0, 0.65, 0.01) var near_parallax: float = 0.30
@export_range(0.0, 0.80, 0.01) var foreground_parallax: float = 0.46
@export_range(0.0, 0.90, 0.01) var props_parallax: float = 0.58
@export var enable_rain: bool = true
@export var enable_fog: bool = true
@export var enable_lamp_restrictions: bool = true
@export_range(40.0, 180.0, 5.0) var lamp_restriction_radius: float = 104.0

const SOURCE_SIZE := Vector2(640.0, 360.0)
const TILE_COPIES := 5

var _camera: Camera2D
var _layers: Array[Dictionary] = []
var _glows: Array[Dictionary] = []
var _lamp_zones: Array[Dictionary] = []
var _rain: CPUParticles2D
var _fog: CPUParticles2D
var _light_texture: GradientTexture2D
var _art_scale: float = 2.0
var _viewport_size := Vector2(1280.0, 720.0)
var _time := 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_camera = get_node_or_null(camera_path) as Camera2D
	_build_background_layers()
	_build_neon_glows()
	_build_street_lamps()
	_build_weather()
	get_viewport().size_changed.connect(_refresh_layout)
	_refresh_layout()
	_update_parallax()


func _process(delta: float) -> void:
	_time += delta
	_update_parallax()


func _refresh_layout() -> void:
	_viewport_size = get_viewport_rect().size
	if _viewport_size.x <= 0.0 or _viewport_size.y <= 0.0:
		_viewport_size = Vector2(1280.0, 720.0)

	# Cover the complete viewport without stretching the pixel-art layers.
	_art_scale = maxf(_viewport_size.x / SOURCE_SIZE.x, _viewport_size.y / SOURCE_SIZE.y)
	for layer in _layers:
		var sprites: Array = layer["sprites"]
		if not sprites.is_empty():
			var first_sprite := sprites[0] as Sprite2D
			if is_instance_valid(first_sprite) and first_sprite.texture != null:
				layer["tile_width"] = float(first_sprite.texture.get_width()) * _art_scale
		for sprite_variant in sprites:
			var sprite := sprite_variant as Sprite2D
			sprite.scale = Vector2.ONE * _art_scale

	if is_instance_valid(_rain):
		_rain.emission_rect_extents = Vector2(_viewport_size.x * 0.72, _viewport_size.y * 0.72)
	if is_instance_valid(_fog):
		_fog.emission_rect_extents = Vector2(_viewport_size.x * 0.72, _viewport_size.y * 0.22)
	_update_parallax()


func _camera_position() -> Vector2:
	if is_instance_valid(_camera):
		return _camera.global_position
	return Vector2.ZERO


func _parallax_origin(camera_position: Vector2, factor: float) -> Vector2:
	# The artwork moves more slowly than the world while remaining centered on
	# the camera, keeping the full image behind the player at every viewport size.
	return Vector2(
		camera_position.x * (1.0 - factor),
		camera_position.y
	)


func _update_parallax() -> void:
	var camera_position := _camera_position()
	for layer in _layers:
		var factor: float = float(layer["scroll"])
		var tile_width: float = float(layer["tile_width"])
		var sprites: Array = layer["sprites"]
		var origin := _parallax_origin(camera_position, factor)
		for i in range(sprites.size()):
			var sprite := sprites[i] as Sprite2D
			var copy_offset := float(i - int(sprites.size() / 2)) * tile_width
			sprite.position = origin + Vector2(copy_offset, 0.0)

	for glow in _glows:
		var sprite := glow["sprite"] as Sprite2D
		var factor: float = float(glow["scroll"])
		var art_center: Vector2 = glow["art_center"]
		var base_scale: float = float(glow["base_scale"])
		sprite.position = _parallax_origin(camera_position, factor) + art_center * _art_scale
		sprite.scale = Vector2.ONE * _art_scale * base_scale

	for lamp in _lamp_zones:
		var base: Vector2 = lamp["art_center"]
		var origin := _parallax_origin(camera_position, float(lamp["scroll"]))
		var lamp_position := origin + base * _art_scale
		var light := lamp["light"] as PointLight2D
		var zone := lamp["zone"] as Area2D
		light.position = lamp_position
		# Restrict the illuminated pavement beneath the fixture, not the lamp head.
		# This keeps the initial player spawn outside the restriction zone.
		zone.position = lamp_position + Vector2(0.0, 126.0)

	if is_instance_valid(_rain):
		_rain.global_position = camera_position
	if is_instance_valid(_fog):
		_fog.global_position = camera_position + Vector2(0.0, _viewport_size.y * 0.20)


func _build_background_layers() -> void:
	# Build this list at runtime because parallax factors are Inspector exports.
	var layer_definitions := [
		{"name": "Sky", "path": "res://shadowbound_environment/background/layer_sky.png", "scroll": sky_parallax},
		{"name": "FarBuildings", "path": "res://shadowbound_environment/background/layer_far.png", "scroll": far_parallax},
		{"name": "MidBuildings", "path": "res://shadowbound_environment/background/layer_mid.png", "scroll": mid_parallax},
		{"name": "NearBuildings", "path": "res://shadowbound_environment/background/layer_near.png", "scroll": near_parallax},
		{"name": "Foreground", "path": "res://shadowbound_environment/background/layer_foreground.png", "scroll": foreground_parallax},
		{"name": "StreetProps", "path": "res://shadowbound_environment/background/layer_props.png", "scroll": props_parallax},
	]
	for definition in layer_definitions:
		var texture := load(String(definition["path"])) as Texture2D
		if texture == null:
			push_warning("City background layer is missing: " + String(definition["path"]))
			continue

		var sprites: Array[Sprite2D] = []
		for i in range(TILE_COPIES):
			var sprite := Sprite2D.new()
			sprite.name = "%s_%d" % [String(definition["name"]), i]
			sprite.texture = texture
			sprite.centered = true
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			add_child(sprite)
			sprites.append(sprite)

		_layers.append({
			"name": String(definition["name"]),
			"scroll": float(definition["scroll"]),
			"tile_width": float(texture.get_width()) * _art_scale,
			"sprites": sprites,
		})


func _build_neon_glows() -> void:
	# Positions are authored in the original 640x360 composition and converted
	# to centered world coordinates at runtime.
	var definitions := [
		{
			"name": "HotelNeon",
			"path": "res://shadowbound_environment/background/glow_neon_magenta.png",
			"source_center": Vector2(83.0, 260.0),
			"base_scale": 1.0,
			"scroll": 0.30,
			"alpha": 0.72,
			"min_alpha": 0.42,
			"max_alpha": 0.76,
			"min_time": 0.65,
			"max_time": 1.55,
		},
		{
			"name": "CafeNeon",
			"path": "res://shadowbound_environment/background/glow_neon_amber.png",
			"source_center": Vector2(177.0, 236.0),
			"base_scale": 1.0,
			"scroll": 0.30,
			"alpha": 0.66,
			"min_alpha": 0.40,
			"max_alpha": 0.72,
			"min_time": 0.80,
			"max_time": 1.75,
		},
		{
			"name": "LampLeftGlow",
			"path": "res://shadowbound_environment/background/glow_neon_amber.png",
			"source_center": Vector2(203.0, 180.0),
			"base_scale": 1.30,
			"scroll": 0.58,
			"alpha": 0.42,
			"min_alpha": 0.27,
			"max_alpha": 0.48,
			"min_time": 0.60,
			"max_time": 1.20,
		},
		{
			"name": "LampRightGlow",
			"path": "res://shadowbound_environment/background/glow_neon_amber.png",
			"source_center": Vector2(553.0, 180.0),
			"base_scale": 1.30,
			"scroll": 0.58,
			"alpha": 0.40,
			"min_alpha": 0.25,
			"max_alpha": 0.46,
			"min_time": 0.70,
			"max_time": 1.35,
		},
		{
			"name": "DeliverySignGlow",
			"path": "res://shadowbound_environment/background/glow_neon_amber.png",
			"source_center": Vector2(608.0, 242.0),
			"base_scale": 1.10,
			"scroll": 0.58,
			"alpha": 0.25,
			"min_alpha": 0.16,
			"max_alpha": 0.30,
			"min_time": 0.95,
			"max_time": 1.80,
		},
	]

	for definition in definitions:
		var texture := load(String(definition["path"])) as Texture2D
		if texture == null:
			continue
		var sprite := Sprite2D.new()
		sprite.name = String(definition["name"])
		sprite.texture = texture
		sprite.centered = true
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.modulate.a = float(definition["alpha"])
		var additive := CanvasItemMaterial.new()
		additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		sprite.material = additive
		add_child(sprite)

		var source_center: Vector2 = definition["source_center"]
		var art_center := source_center - SOURCE_SIZE * 0.5
		_glows.append({
			"sprite": sprite,
			"art_center": art_center,
			"base_scale": float(definition["base_scale"]),
			"scroll": float(definition["scroll"]),
		})

		var base_alpha := float(definition["alpha"])
		var min_alpha := float(definition["min_alpha"])
		var max_alpha := float(definition["max_alpha"])
		var tw := create_tween().set_loops()
		tw.tween_property(
			sprite,
			"modulate:a",
			randf_range(min_alpha, max_alpha),
			randf_range(float(definition["min_time"]), float(definition["max_time"]))
		).set_trans(Tween.TRANS_SINE)
		tw.tween_property(
			sprite,
			"modulate:a",
			base_alpha,
			randf_range(float(definition["min_time"]), float(definition["max_time"]))
		).set_trans(Tween.TRANS_SINE)


func _make_radial_light_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.24, 0.62, 1.0])
	gradient.colors = PackedColorArray([
		Color(1.0, 0.97, 0.82, 0.72),
		Color(1.0, 0.78, 0.49, 0.36),
		Color(1.0, 0.64, 0.34, 0.11),
		Color(1.0, 0.56, 0.25, 0.0),
	])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 128
	texture.height = 128
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture


func _build_street_lamps() -> void:
	_light_texture = _make_radial_light_texture()
	var lamp_definitions := [
		{"name": "WestStreetLamp", "source_center": Vector2(203.0, 180.0), "energy": 0.72, "radius": lamp_restriction_radius},
		{"name": "EastStreetLamp", "source_center": Vector2(553.0, 180.0), "energy": 0.66, "radius": lamp_restriction_radius * 0.92},
	]

	for definition in lamp_definitions:
		var light := PointLight2D.new()
		light.name = String(definition["name"]) + "Light"
		light.texture = _light_texture
		light.color = Color(1.0, 0.77, 0.47, 1.0)
		light.energy = float(definition["energy"])
		light.texture_scale = 2.6
		light.shadow_enabled = false
		add_child(light)

		var zone := Area2D.new()
		zone.name = String(definition["name"]) + "ShadowRestriction"
		zone.collision_layer = 0
		zone.collision_mask = 0
		zone.monitoring = false
		zone.monitorable = false
		var shape_node := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = float(definition["radius"])
		shape_node.shape = circle
		zone.add_child(shape_node)
		add_child(zone)

		var source_center: Vector2 = definition["source_center"]
		var art_center := source_center - SOURCE_SIZE * 0.5
		var radius_value := float(definition["radius"])
		_lamp_zones.append({
			"art_center": art_center,
			"scroll": props_parallax,
			"light": light,
			"zone": zone,
			"radius": radius_value,
		})

		var base_energy := float(definition["energy"])
		var flicker := create_tween().set_loops()
		flicker.tween_property(light, "energy", base_energy * 0.82, randf_range(0.65, 1.25)).set_trans(Tween.TRANS_SINE)
		flicker.tween_property(light, "energy", base_energy, randf_range(0.45, 1.1)).set_trans(Tween.TRANS_SINE)


func is_shadow_restricted(world_position: Vector2) -> bool:
	if not enable_lamp_restrictions:
		return false
	for lamp in _lamp_zones:
		var zone := lamp["zone"] as Area2D
		var radius_value := float(lamp["radius"])
		if is_instance_valid(zone) and world_position.distance_squared_to(zone.global_position) <= radius_value * radius_value:
			return true
	return false


func _build_weather() -> void:
	if enable_fog:
		var fog_texture := load("res://shadowbound_environment/fx/fog_puff.png") as Texture2D
		if fog_texture != null:
			_fog = CPUParticles2D.new()
			_fog.name = "DriftingStreetFog"
			_fog.texture = fog_texture
			_fog.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			_fog.amount = 10
			_fog.lifetime = 18.0
			_fog.preprocess = 18.0
			_fog.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
			_fog.emission_rect_extents = Vector2(640.0, 150.0)
			_fog.direction = Vector2(1.0, -0.015)
			_fog.spread = 8.0
			_fog.initial_velocity_min = 3.0
			_fog.initial_velocity_max = 8.0
			_fog.gravity = Vector2.ZERO
			_fog.scale_amount_min = 0.80
			_fog.scale_amount_max = 1.65
			_fog.color = Color(0.54, 0.72, 0.88, 0.14)
			_fog.z_index = 0
			add_child(_fog)

	if enable_rain:
		var rain_texture := load("res://shadowbound_environment/fx/rain_streak.png") as Texture2D
		if rain_texture != null:
			_rain = CPUParticles2D.new()
			_rain.name = "CityRain"
			_rain.texture = rain_texture
			_rain.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			_rain.amount = 180
			_rain.lifetime = 1.45
			_rain.preprocess = 1.45
			_rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
			_rain.emission_rect_extents = Vector2(900.0, 620.0)
			_rain.direction = Vector2(0.13, 1.0)
			_rain.spread = 7.0
			_rain.initial_velocity_min = 260.0
			_rain.initial_velocity_max = 390.0
			_rain.gravity = Vector2(16.0, 75.0)
			_rain.scale_amount_min = 0.8
			_rain.scale_amount_max = 1.15
			_rain.color = Color(0.60, 0.76, 0.91, 0.24)
			_rain.z_index = 5
			add_child(_rain)


func get_shadow_restriction_areas() -> Array[Area2D]:
	var result: Array[Area2D] = []
	for lamp in _lamp_zones:
		var zone := lamp["zone"] as Area2D
		if is_instance_valid(zone):
			result.append(zone)
	return result
