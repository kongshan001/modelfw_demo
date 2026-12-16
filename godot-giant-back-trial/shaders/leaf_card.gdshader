// 透明叶卡：alpha scissor 走不透明管线（避免排序问题）+ 轻微风摆 + 自算光照。
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

#include "res://shaders/lighting.gdshaderinc"

uniform sampler2D card_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 card_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float alpha_cut = 0.42;
uniform float sway = 0.05;
uniform float rim_mul = 0.30;

varying vec3 v_world;
varying vec3 v_nrm;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float ph = w.x * 0.7 + w.z * 0.9;
	float bend = UV.y * UV.y;
	VERTEX.x += sin(TIME * 1.3 + ph) * sway * bend;
	VERTEX.z += cos(TIME * 1.05 + ph) * sway * 0.6 * bend;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec4 t = texture(card_tex, UV);
	vec3 n = normalize(mix(normalize(v_nrm), vec3(0.0, 1.0, 0.0), 0.45));
	vec3 base = t.rgb * card_tint.rgb;
	vec3 col = titan_shade(base, n, v_world, 1.0, rim_mul, CAMERA_POSITION_WORLD);
	ALBEDO = col;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
}
