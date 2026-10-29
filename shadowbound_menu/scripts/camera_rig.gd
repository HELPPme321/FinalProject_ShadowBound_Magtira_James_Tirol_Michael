extends Node2D
## Cinematic camera: slow drift + subtle breathing zoom. Layers are parallaxed by
## shifting each child group (those with metadata "depth") against the drift vector.
## depth 0 = infinitely far, 1 = same plane as the player, >1 = nearer.

@export var drift_amp := Vector2(14.0, 6.0)        # px
@export var drift_period := Vector2(34.0, 47.0)    # seconds
@export var breathe_amount := 0.012                # 1.2 % zoom
@export var breathe_period := 19.0                 # seconds

const VIEW := Vector2(1280, 720)
const WORLD_MARGIN := Vector2(24, 24)              # margin baked into the layer art

var _t := 0.0
var _groups: Array = []                            # [node, base_position, depth]


func _ready() -> void:
	for child in get_children():
		if child is Node2D and child.has_meta("depth"):
			_groups.append([child, child.position, float(child.get_meta("depth"))])


func _process(delta: float) -> void:
	_t += delta
	var drift := Vector2(
		sin(_t * TAU / drift_period.x),
		sin(_t * TAU / drift_period.y + 1.3)
	) * drift_amp
	for entry in _groups:
		(entry[0] as Node2D).position = entry[1] - drift * entry[2]
	var z := 1.0 + breathe_amount * (0.5 - 0.5 * cos(_t * TAU / breathe_period))
	scale = Vector2(z, z)
	position = VIEW * 0.5 - (VIEW * 0.5 + WORLD_MARGIN) * z
