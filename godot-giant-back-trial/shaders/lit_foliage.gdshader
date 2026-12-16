// 复用植被（单面/薄片叶片）用 unshaded 自算光照，双面渲染。
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

#include "res://shaders/lighting.gdshaderinc"

uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float rim_mul = 0.25;

varying vec3 v_world;
varying vec3 v_nrm;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = FRONT_FACING ? normalize(v_nrm) : -normalize(v_nrm);
	// 叶片法线往天顶偏一点：避免背面死黑
	n = normalize(mix(n, vec3(0.0, 1.0, 0.0), 0.30));
	vec3 col = titan_shade(albedo_color.rgb, n, v_world, 1.0, rim_mul, CAMERA_POSITION_WORLD);
	ALBEDO = col;
}
