shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float blur_lod : hint_range(0.0, 3.0, 0.1) = 1.25;

void fragment() {
	COLOR = textureLod(screen_texture, SCREEN_UV, blur_lod);
}
