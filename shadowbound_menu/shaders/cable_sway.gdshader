shader_type canvas_item;
// Sways a region of the texture (hanging cables / pipes). region = (u0, v0, u1, v1) in UV.
uniform vec4 region = vec4(0.0, 0.0, 1.0, 1.0);
uniform float amp = 0.006;
uniform float speed = 1.4;

void fragment() {
	vec2 uv = UV;
	float inx = smoothstep(region.x, region.x + 0.02, UV.x) * (1.0 - smoothstep(region.z - 0.02, region.z, UV.x));
	float iny = smoothstep(region.y, region.y + 0.02, UV.y) * (1.0 - smoothstep(region.w - 0.04, region.w, UV.y));
	float free_end = clamp((UV.y - region.y) / max(region.w - region.y, 0.001), 0.0, 1.0);
	uv.x += sin(TIME * speed + UV.y * 40.0) * amp * inx * iny * free_end;
	COLOR = texture(TEXTURE, uv);
}
