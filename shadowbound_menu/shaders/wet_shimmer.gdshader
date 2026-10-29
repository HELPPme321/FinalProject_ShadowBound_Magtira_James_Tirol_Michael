shader_type canvas_item;
render_mode blend_add;
// Sparse shimmering neon streaks on wet surfaces.
uniform vec4 tint : source_color = vec4(0.25, 0.6, 1.0, 1.0);
uniform float strength = 0.35;
uniform vec2 cells = vec2(90.0, 14.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 g = floor(UV * cells);
	float t = floor(TIME * 6.0);
	float n = hash(g + vec2(t * 0.37, floor(TIME * 0.5)));
	float streak = step(0.93, n);
	float fade = smoothstep(0.0, 0.25, UV.y) * (1.0 - smoothstep(0.75, 1.0, UV.y));
	COLOR = vec4(tint.rgb, streak * strength * fade);
}
