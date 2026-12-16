// 通用 unshaded 自算光照材质（程序化几何 / 复用 GLB 的 Flat 色面）。
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

#include "res://shaders/lighting.gdshaderinc"

uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float use_texture = 0.0;
uniform float texture_gain = 1.0;
uniform float tex_scale = 1.0;
uniform float rim_mul = 0.0;
uniform float ao_from_color = 0.0;
uniform float emission_boost = 0.0;
uniform vec4 emission_color : source_color = vec4(1.0, 0.8, 0.5, 1.0);

varying vec3 v_world;
varying vec3 v_nrm;
varying vec4 v_col;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_col = COLOR;
}

void fragment() {
	vec3 base = albedo_color.rgb * v_col.rgb;
	if (use_texture > 0.5) {
		base *= texture(albedo_tex, UV * tex_scale).rgb * texture_gain;
	}
	float ao = mix(1.0, v_col.a, ao_from_color);
	vec3 col = titan_shade(base, normalize(v_nrm), v_world, ao, rim_mul, CAMERA_POSITION_WORLD);
	col += emission_color.rgb * emission_boost;
	ALBEDO = col;
}
