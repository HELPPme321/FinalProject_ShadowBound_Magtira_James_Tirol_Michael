shader_type canvas_item;
// Slow cinematic smoke, moonlit haze, cyan glow shimmer, and subtle vignette over the parallax art.
uniform float fog_strength : hint_range(0.0, 1.0) = 0.50;
uniform float shimmer_strength : hint_range(0.0, 0.04) = 0.012;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}
float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += noise2(p) * a;
		p = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p;
		a *= 0.5;
	}
	return v;
}
void fragment() {
	float t = TIME;
	vec2 uv = UV;
	uv.x += sin(t * 0.11 + uv.y * 2.4) * 0.0016;
	uv.y += cos(t * 0.09 + uv.x * 3.0) * 0.0010;
	vec4 col = texture(TEXTURE, uv);
	vec2 p = vec2(UV.x * 2.0, UV.y * 1.55);
	float cloud_a = fbm(p * 4.0 + vec2(-t * 0.024, t * 0.008));
	float cloud_b = fbm(p * 7.0 + vec2(t * 0.018, -t * 0.012) + 7.1);
	float cloud = smoothstep(0.42, 0.80, cloud_a * 0.68 + cloud_b * 0.38);
	float lower_fog = smoothstep(0.40, 0.96, UV.y);
	float side_fog = smoothstep(0.0, 0.46, UV.x) * (1.0 - smoothstep(0.64, 1.0, UV.x));
	float fog = cloud * lower_fog * side_fog * fog_strength * 0.28;
	col.rgb = mix(col.rgb, vec3(0.12, 0.31, 0.43), fog);
	float mist_band = 1.0 - smoothstep(0.02, 0.14, abs(UV.y - (0.78 + 0.026 * sin(UV.x * 5.5 + t * 0.16))));
	col.rgb = mix(col.rgb, vec3(0.20, 0.42, 0.54), mist_band * lower_fog * 0.10 * fog_strength);
	float lamp = exp(-length((UV - vec2(0.43, 0.24)) * vec2(1.0, 0.8)) * 6.0);
	col.rgb += vec3(0.04, 0.18, 0.24) * lamp * (0.5 + 0.5 * sin(t * 0.9)) * 0.09;
	float edge = length((UV - vec2(0.5)) * vec2(0.92, 1.0));
	float vignette = 1.0 - smoothstep(0.24, 0.93, edge);
	col.rgb *= mix(0.72, 1.04, vignette);
	col.rgb += vec3(0.08, 0.22, 0.32) * sin(t * 0.23 + UV.x * 3.2) * shimmer_strength;
	COLOR = vec4(col.rgb, col.a);
}
