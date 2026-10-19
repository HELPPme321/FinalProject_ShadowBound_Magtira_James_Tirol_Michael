extends RefCounted
# Shared drawing helpers for the start screen and cutscene.
# Everything here is built from simple shapes in code. No extra art files.

static func rect(parent: Node, pos: Vector2, size: Vector2, color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.position = pos
	r.size = size
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r

static func poly(parent: Node, pts: PackedVector2Array, color: Color) -> Polygon2D:
	var p := Polygon2D.new()
	p.polygon = pts
	p.color = color
	parent.add_child(p)
	return p

static func circle_points(radius: Vector2, n: int = 24) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * float(i) / float(n)
		pts.append(Vector2(cos(a) * radius.x, sin(a) * radius.y))
	return pts

static func ellipse(parent: Node, center: Vector2, radius: Vector2, color: Color) -> Polygon2D:
	var p := poly(parent, circle_points(radius), color)
	p.position = center
	return p

static func gradient(parent: Node, top: Color, bottom: Color) -> Polygon2D:
	var p := Polygon2D.new()
	p.polygon = PackedVector2Array([Vector2(0, 0), Vector2(640, 0), Vector2(640, 360), Vector2(0, 360)])
	p.vertex_colors = PackedColorArray([top, top, bottom, bottom])
	parent.add_child(p)
	return p

static func additive() -> CanvasItemMaterial:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return m

static func glow(parent: Node, center: Vector2, radius: Vector2, color: Color) -> void:
	var m := additive()
	for i in 3:
		var k := 1.0 - float(i) * 0.3
		var e := ellipse(parent, center, radius * k, Color(color.r, color.g, color.b, color.a * (0.4 + float(i) * 0.3)))
		e.material = m

static func star(parent: Node, center: Vector2, r: float, color: Color) -> Polygon2D:
	var pts := PackedVector2Array()
	for i in 16:
		var a := TAU * float(i) / 16.0
		var rr := r if i % 2 == 0 else r * 0.35
		pts.append(Vector2(cos(a) * rr, sin(a) * rr))
	var p := poly(parent, pts, color)
	p.position = center
	return p

static func ring(parent: Node, center: Vector2, radius: float, color: Color, width: float = 5.0) -> Line2D:
	var l := Line2D.new()
	l.points = circle_points(Vector2(radius, radius), 40)
	l.closed = true
	l.width = width
	l.default_color = color
	l.position = center
	parent.add_child(l)
	return l

static func city(parent: Node, seed_: int, base_y: float, min_h: float, max_h: float, color: Color, window_color: Color, x0: float, x1: float, depth: float) -> Node2D:
	var layer := Node2D.new()
	parent.add_child(layer)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var x := x0
	while x < x1:
		var w := minf(rng.randf_range(24.0, 56.0), x1 - x)
		var h := rng.randf_range(min_h, max_h)
		rect(layer, Vector2(x, base_y - h), Vector2(w, h + depth), color)
		if window_color.a > 0.0:
			var wy := base_y - h + 8.0
			while wy < base_y - 8.0:
				var wx := x + 5.0
				while wx < x + w - 8.0:
					if rng.randf() < 0.35:
						rect(layer, Vector2(wx, wy), Vector2(4, 5), window_color)
					wx += 9.0
				wy += 12.0
		x += w + rng.randf_range(0.0, 4.0)
	return layer

# Solid-color material for a sprite. Used for the shadow copy and the aura.
static func solid_material(color: Color, add: bool) -> ShaderMaterial:
	var sh := Shader.new()
	var mode := "render_mode blend_add;\n" if add else ""
	sh.code = "shader_type canvas_item;\n" + mode + "uniform vec4 tint : source_color = vec4(1.0);\nvoid fragment() {\n\tfloat a = texture(TEXTURE, UV).a;\n\tCOLOR = vec4(tint.rgb, tint.a * a);\n}\n"
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("tint", color)
	return m

# Purple shadow glow around the hero. Child of the hero so it follows him.
static func add_aura(b: Node2D, strength: float = 0.55) -> void:
	var a := (load("res://cutscene/actor.tscn") as PackedScene).instantiate() as Node2D
	a.name = "Aura"
	a.scale = Vector2(1.12, 1.12)
	b.add_child(a)
	b.move_child(a, 0)
	var spr := a.get_node("Sprite") as AnimatedSprite2D
	spr.flip_h = (b.get_node("Sprite") as AnimatedSprite2D).flip_h
	var mat := solid_material(Color(0.55, 0.15, 1.0, strength), true)
	spr.material = mat
	var tw := a.create_tween().set_loops()
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("tint", Color(0.55, 0.15, 1.0, v)), strength, strength * 0.45, 0.7)
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("tint", Color(0.55, 0.15, 1.0, v)), strength * 0.45, strength, 0.7)

static func _limb(n: Node2D, limb_name: String, pivot: Vector2, w: float, h: float, color: Color) -> void:
	var pv := Node2D.new()
	pv.name = limb_name
	pv.position = pivot
	n.add_child(pv)
	poly(pv, PackedVector2Array([Vector2(-w / 2.0, 0), Vector2(w / 2.0, 0), Vector2(w / 2.0, h), Vector2(-w / 2.0, h)]), color)

# Flat silhouette person for thieves, thugs, officers and clones. Origin at the feet. Faces right.
static func person(parent: Node, color: Color, s: float, hood: bool, eyes: Color, glow_color: Color) -> Node2D:
	var n := Node2D.new()
	n.scale = Vector2(s, s)
	parent.add_child(n)
	if glow_color.a > 0.0:
		glow(n, Vector2(0, -45), Vector2(26, 52), glow_color)
	_limb(n, "arm_r", Vector2(10, -70), 8.0, 32.0, color)
	_limb(n, "leg_r", Vector2(4, -30), 11.0, 30.0, color)
	poly(n, PackedVector2Array([Vector2(-11, -72), Vector2(11, -72), Vector2(13, -30), Vector2(-13, -30)]), color)
	var head := ellipse(n, Vector2(0, -82), Vector2(8, 9), color)
	head.name = "head"
	if hood:
		poly(n, PackedVector2Array([Vector2(-10, -74), Vector2(-9, -88), Vector2(0, -95), Vector2(9, -88), Vector2(10, -74)]), color)
	_limb(n, "leg_l", Vector2(-4, -30), 11.0, 30.0, color)
	_limb(n, "arm_l", Vector2(-10, -70), 8.0, 32.0, color)
	if eyes.a > 0.0:
		rect(n, Vector2(2, -84), Vector2(2, 2), eyes)
		rect(n, Vector2(6, -84), Vector2(2, 2), eyes)
	return n

static func face(n: Node2D, right: bool) -> void:
	n.scale.x = absf(n.scale.x) * (1.0 if right else -1.0)

static func run_cycle(n: Node2D, period: float) -> void:
	stop_cycle(n)
	var tweens: Array = []
	var specs := [["leg_l", 1.0], ["leg_r", -1.0], ["arm_l", -1.0], ["arm_r", 1.0]]
	for sp in specs:
		var limb := n.get_node(sp[0] as String) as Node2D
		var d: float = sp[1]
		var t := n.create_tween().set_loops()
		t.tween_property(limb, "rotation", 0.7 * d, period).from(-0.7 * d).set_trans(Tween.TRANS_SINE)
		t.tween_property(limb, "rotation", -0.7 * d, period).set_trans(Tween.TRANS_SINE)
		tweens.append(t)
	n.set_meta("cycle", tweens)

static func stop_cycle(n: Node2D) -> void:
	if n.has_meta("cycle"):
		for t in (n.get_meta("cycle") as Array):
			(t as Tween).kill()
		n.remove_meta("cycle")
	for limb_name in ["leg_l", "leg_r", "arm_l", "arm_r"]:
		var limb := n.get_node_or_null(limb_name) as Node2D
		if limb:
			limb.rotation = 0.0
