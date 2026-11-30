shader_type spatial;
// 伪体积光束：沿太阳方向的交叉面片 + 软边 + 流动噪声 + 加法混合。
// GL Compatibility 无真实体积雾/丁达尔，用本 shader 近似。
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 beam_color : source_color = vec4(1.0, 0.84, 0.55, 1.0);
uniform float intensity = 0.32;
uniform float animation_speed = 1.0;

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
	// 宽软边：中心浓、两侧渐隐，避免细线感
	float edge = smoothstep(0.0, 0.46, v_uv.x) * smoothstep(1.0, 0.54, v_uv.x);
	edge *= edge;
	float ends = smoothstep(0.0, 0.20, v_uv.y) * smoothstep(1.0, 0.42, v_uv.y);
	float n = vnoise(vec2(v_uv.x * 3.0 + v_world.x * 0.22, v_uv.y * 2.4 - TIME * 0.10 * animation_speed + v_world.z * 0.18));
	n = 0.12 + 0.88 * smoothstep(0.22, 0.88, n);
	// 靠近相机的一端淡出，避免光束像贴脸的白线
	float cam_fade = smoothstep(2.2, 6.5, distance(v_world, CAMERA_POSITION_WORLD));
	ALBEDO = beam_color.rgb;
	ALPHA = clamp(edge * ends * n * cam_fade * intensity, 0.0, 1.0);
}
