extends TextureRect
## Endlessly scrolls a horizontally tileable strip (clouds, fog). Make the rect
## at least one tile wider than the area it should cover.

@export var speed := 8.0         # px/s (negative = scroll left)
@export var tile_width := 1536.0

var _base_x := 0.0
var _offset := 0.0


func _ready() -> void:
	_base_x = position.x


func _process(delta: float) -> void:
	_offset = fposmod(_offset + speed * delta, tile_width)
	position.x = _base_x - tile_width + _offset
