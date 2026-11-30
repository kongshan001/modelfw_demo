shader_type spatial;
// 雾片：软边面片 + 世界坐标噪声漂移，补足 GL Compatibility 的体积雾。
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 fog_color : source_color = vec4(0.98, 0.87, 0.68, 1.0);
uniform float opacity = 0.22;
uniform float drift_speed = 0.03;

varying vec2 v_uv;
varying vec3 v_world;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x),
		mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	v_uv = UV;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float edge = pow(max(sin(v_uv.x * 3.14159), 0.0), 1.35) * pow(max(sin(v_uv.y * 3.14159), 0.0), 1.25);
	float n = vnoise(v_world.xz * 0.18 + vec2(TIME * drift_speed, TIME * drift_speed * 0.6));
	n = 0.40 + 0.60 * smoothstep(0.22, 0.88, n);
	ALBEDO = fog_color.rgb;
	ALPHA = clamp(edge * n * opacity * COLOR.a, 0.0, 1.0);
}
