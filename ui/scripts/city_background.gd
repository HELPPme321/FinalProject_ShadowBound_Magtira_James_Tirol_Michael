extends ParallaxBackground
## Five separate 384x216 pixel-art layers, scaled to the current viewport without altering project settings.
@export_range(0.0, 30.0, 0.25) var autoscroll := 5.5
@export_range(0.0, 8.0, 0.1) var camera_breathe := 1.8
var _elapsed := 0.0

func _ready() -> void:
	get_viewport().size_changed.connect(_fit_layers)
	_fit_layers()

func _process(delta: float) -> void:
	_elapsed += delta
	if autoscroll > 0.0:
		scroll_offset.x -= autoscroll * delta
	scroll_offset.y = sin(_elapsed * 0.16) * camera_breathe

func _fit_layers() -> void:
	# Cover the viewport while preserving the artwork's aspect ratio. Each layer
	# repeats at its scaled texture width, so ultrawide/tall windows cannot show gaps.
	var visible_rect := get_viewport().get_visible_rect()
	var viewport_size := visible_rect.size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	var scale_factor := maxf(viewport_size.x / 384.0, viewport_size.y / 216.0)
	var scaled_size := Vector2(384.0, 216.0) * scale_factor
	var origin := visible_rect.position + (viewport_size - scaled_size) * 0.5
	for child in get_children():
		if child is ParallaxLayer:
			var layer := child as ParallaxLayer
			layer.motion_mirroring = Vector2(scaled_size.x, 0.0)
			var sprite := layer.get_node_or_null("Sprite") as Sprite2D
			if sprite:
				sprite.centered = false
				sprite.scale = Vector2.ONE * scale_factor
				sprite.position = origin
				sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
