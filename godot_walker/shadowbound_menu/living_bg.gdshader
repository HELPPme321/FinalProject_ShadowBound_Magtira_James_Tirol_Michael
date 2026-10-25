shader_type canvas_item;
// Animated painted alley: drifting clouds, flowing smoke, wet-street shimmer and rain ripples.
uniform sampler2D masks : filter_linear, repeat_disable;
uniform float aspect = 1.79;
uniform vec2 moon_pos = vec2(0.598, 0.100);
uniform vec2 lamp_pos = vec2(0.438, 0.170);
uniform float flow_strength : hint_range(0.0, 0.03) = 0.006;
uniform float breathe : hint_range(0.0, 0.01) = 0.002;
uniform float cloud_amount : hint_range(0.0, 1.0) = 0.8;
uniform float star_amount : hint_range(0.0, 1.0) = 0.9;
uniform float wet_amount : hint_range(0.0, 1.0) = 1.0;
uniform float lamp_flicker : hint_range(0.0, 1.0) = 1.0;
uniform float lightning : hint_range(0.0, 1.0) = 0.0;
float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}
float vnoise(vec2 p) {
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
	mat2 rot = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6));
	for (int i = 0; i < 5; i++) {
		v += a * vnoise(p);
		p = rot * p;
		a *= 0.5;
	}
	return v;
}
float luma(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }
void fragment() {
	vec2 uv = UV;
	float t = TIME;
	vec4 m = texture(masks, uv);
	vec2 p = vec2(uv.x * aspect, uv.y);
	vec2 duv = vec2(0.0);
	if (m.g > 0.01) {
		vec2 q = p * 5.0;
		vec2 w = vec2(fbm(q + vec2(t * 0.22, -t * 0.16)), fbm(q + vec2(-t * 0.18, t * 0.27) + 7.3)) - 0.5;
		duv += w * flow_strength * 2.0 * m.g;
	}
	if (m.a > 0.01) {
		float pin = 1.0 - smoothstep(0.55, 0.80, uv.y);
		duv.y += sin(t * 1.7) * breathe * m.a * pin;
		duv.x += sin(t * 1.1 + uv.y * 9.0) * breathe * 0.6 * m.a * pin;
	}
	float fl = m.b * wet_amount;
	vec2 uv2 = uv + duv;
	uv2.x += sin(uv.y * 240.0 + t * 1.6) * 0.0007 * fl;
	vec4 col = texture(TEXTURE, uv2);
	float lum = luma(col.rgb);
	float sky = m.r;
	float dens = 0.0;
	if (sky > 0.01) {
		vec2 cp = vec2(p.x, p.y * 1.7) * 2.4;
		float d1 = fbm(cp + vec2(t * 0.018, 0.0));
		float d2 = fbm(cp * 1.9 + vec2(t * 0.034 + 3.1, 1.7));
		float dd = d1 * 0.62 + d2 * 0.42;
		dens = smoothstep(0.40, 0.78, dd);
		float moonlit = exp(-length((uv - moon_pos) * vec2(aspect, 1.0)) * 2.4);
		vec3 dark_c = vec3(0.04, 0.08, 0.13);
		vec3 lit_c = vec3(0.50, 0.68, 0.86);
		vec3 ccol = mix(dark_c, lit_c, clamp(moonlit * (1.3 - dens * 0.4), 0.0, 1.0));
		col.rgb = mix(col.rgb, ccol, dens * cloud_amount * sky * 0.6);
		float rim = smoothstep(0.40, 0.50, dd) * (1.0 - smoothstep(0.50, 0.68, dd));
		col.rgb += vec3(0.35, 0.55, 0.75) * rim * moonlit * 0.35 * sky * cloud_amount;
		vec2 sp = vec2(uv.x * aspect, uv.y) * 70.0;
		vec2 cell = floor(sp);
		vec2 f = fract(sp) - 0.5;
		float h = hash21(cell);
		vec2 off = vec2(hash21(cell + 1.7), hash21(cell + 9.2)) - 0.5;
		float d = length(f - off * 0.6);
		float tw = 0.5 + 0.5 * sin(t * (1.5 + h * 3.0) + h * 40.0);
		float star = step(0.93, h) * (1.0 - smoothstep(0.0, 0.14, d)) * tw;
		float dark = 1.0 - smoothstep(0.14, 0.30, lum);
		col.rgb += vec3(0.8, 0.9, 1.0) * star * star_amount * sky * dark * (1.0 - dens * 0.8);
		col.rgb += vec3(0.20, 0.30, 0.55) * lightning * sky * (0.30 + dens * 1.1);
	}
	col.rgb += vec3(0.02, 0.03, 0.06) * lightning;
	vec2 lv = uv - lamp_pos;
	float cone_w = 0.02 + max(lv.y, 0.0) * 0.30;
	float cone = (1.0 - smoothstep(0.0, cone_w, abs(lv.x + lv.y * 0.10))) * smoothstep(0.0, 0.04, lv.y) * (1.0 - smoothstep(0.30, 0.62, lv.y));
	float shimmer = 0.55 + 0.45 * fbm(vec2(lv.x * 26.0 * aspect, lv.y * 5.0 - t * 0.45));
	col.rgb += vec3(0.20, 0.65, 0.80) * cone * shimmer * 0.12 * lamp_flicker;
	if (fl > 0.01) {
		float vis = smoothstep(0.06, 0.22, lum);
		vec2 rp = vec2(uv.x * aspect, (uv.y - 0.78) * 4.0) * 14.0;
		vec2 id = floor(rp);
		vec2 fp = fract(rp) - 0.5;
		float h = hash21(id);
		float phase = fract(t * (0.35 + 0.4 * h) + h * 10.0);
		vec2 c = vec2(hash21(id + 3.3), hash21(id + 8.8)) - 0.5;
		float d = length((fp - c * 0.5) * vec2(1.0, 2.2));
		float ring = (1.0 - smoothstep(0.0, 0.03, abs(d - phase * 0.45))) * (1.0 - phase);
		ring *= step(0.55, h);
		col.rgb += vec3(0.45, 0.75, 1.0) * ring * 0.5 * fl * vis;
		float sh = fbm(vec2(uv.x * aspect * 18.0, uv.y * 70.0 + t * 0.4));
		float under_lamp = exp(-((uv.x - lamp_pos.x) * aspect * 3.2) * ((uv.x - lamp_pos.x) * aspect * 3.2));
		col.rgb += vec3(0.35, 0.80, 1.0) * smoothstep(0.55, 0.90, sh) * (0.10 + 0.35 * under_lamp * lamp_flicker) * fl * vis;
	}
	float smoke_dark = 1.0 - smoothstep(0.05, 0.25, lum);
	col.rgb += vec3(0.30, 0.12, 0.55) * m.g * smoke_dark * 0.14 * (0.5 + 0.5 * sin(t * 0.9 + uv.x * 6.0));
	col.rgb *= 1.0 + 0.012 * sin(t * 0.7);
	COLOR = vec4(col.rgb, col.a);
}
