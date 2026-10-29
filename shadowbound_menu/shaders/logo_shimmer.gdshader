shader_type canvas_item;
// A slow highlight sweep across the logo letters.
uniform float speed = 0.18;
uniform float width = 0.12;
uniform vec3 shine : source_color = vec3(0.6, 0.85, 1.0);

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float p = fract(TIME * speed) * 1.8 - 0.4;
	float d = abs((UV.x + UV.y * 0.35) - p);
	float band = smoothstep(width, 0.0, d);
	c.rgb += shine * band * 0.35 * c.a;
	COLOR = c;
}
