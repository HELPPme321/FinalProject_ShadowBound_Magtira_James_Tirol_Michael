extends Node2D
## Restrained neon flicker with rare glitches (additive glows over the painted signs).
## SIGNS entry: [centre_x, centre_y, width, height, colour, base_alpha]  (world px)

const GLOW: Texture2D = preload("res://shadowbound_menu/assets/fx/glow_soft.png")
const SIGNS: Array = [
	[994.5, 631.5, 21.0, 33.0, Color(0.3, 0.85, 1.0), 0.55],
	[1000.5, 688.5, 16.5, 9.0, Color(0.3, 0.85, 1.0), 0.35],
	[996.0, 744.0, 19.5, 4.5, Color(0.3, 0.85, 1.0), 0.3],
	[607.5, 741.0, 24.0, 12.0, Color(0.3, 0.85, 1.0), 0.3],
	[1065.0, 378.0, 9.0, 75.0, Color(1.0, 0.45, 0.2), 0.5],
	[1065.0, 630.0, 7.5, 16.5, Color(1.0, 0.6, 0.25), 0.45],
]

var _sprites: Array = []
var _glitch: Array = []
var _t := 0.0


func _ready() -> void:
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for s in SIGNS:
		var sp := Sprite2D.new()
		sp.texture = GLOW
		sp.material = mat
		sp.position = Vector2(s[0], s[1])
		sp.scale = Vector2(maxf(s[2], 4.0), maxf(s[3], 4.0)) * 2.6 / 64.0
		add_child(sp)
		_sprites.append(sp)
		_glitch.append(0.0)


func _process(delta: float) -> void:
	_t += delta
	for i in _sprites.size():
		var s: Array = SIGNS[i]
		var a: float = s[5] * (0.9 + 0.1 * sin(_t * 3.0 + i))
		if fmod(_t * (1.3 + i * 0.4) + i * 1.7, 6.0) > 5.7:
			a *= 0.3
		if _glitch[i] > 0.0:
			_glitch[i] -= delta
			a *= 0.0 if int(_glitch[i] * 28.0) % 2 == 0 else 1.4
		elif randf() < delta * 0.04:
			_glitch[i] = 0.35
		var c: Color = s[4]
		(_sprites[i] as Sprite2D).modulate = Color(c.r, c.g, c.b, clampf(a, 0.0, 1.0))
