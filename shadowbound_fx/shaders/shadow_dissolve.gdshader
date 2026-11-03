shader_type canvas_item;
// Pixel-perfect dissolve used by the TAB transformation.
// progress 0 = fully visible, 1 = fully gone. The form breaks up from the feet upward into
// cyan-violet embers, so the old form is "pulled into the rift" and the new form is "pushed out".
// Works on ANY Sprite2D / AnimatedSprite2D (your own Courier and Shadow art included).

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float top_y = -16.0;      // top of the sprite in local pixels
uniform float height = 32.0;      // sprite height in pixels
uniform float edge_width : hint_range(0.02, 0.4) = 0.14;
uniform vec4 edge_a : source_color = vec4(0.62, 0.90, 1.0, 1.0);   // cyan-white
uniform vec4 edge_b : source_color = vec4(0.55, 0.32, 1.0, 1.0);   // violet

varying vec2 local;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	local = VERTEX;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec2 cell = floor(local);                                  // one random value per sprite pixel
	float n = hash(cell);
	float g = clamp((local.y - top_y) / height, 0.0, 1.0);     // 0 = head, 1 = feet
	float t = n * 0.45 + (1.0 - g) * 0.55;                     // feet dissolve first, head last
	float thr = progress * (1.0 + edge_width);
	float vis = step(thr - edge_width, t);                     // 1 = pixel still exists
	float edge = vis * (1.0 - step(thr, t));                   // 1 = pixel is in the glowing band
	vec3 glow = mix(edge_b.rgb, edge_a.rgb, hash(cell + vec2(7.0, 3.0)));
	COLOR = vec4(mix(tex.rgb, glow, edge), tex.a * vis);
}
