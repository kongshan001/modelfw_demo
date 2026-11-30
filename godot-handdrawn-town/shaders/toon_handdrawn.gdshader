shader_type spatial;
render_mode cull_back, depth_draw_opaque;

#include "res://shaders/paper_sway.gdshaderinc"

// 原创手绘低模材质：
// - 世界空间纸纹颗粒（不动贴图、不随相机滑动）
// - 三阶受光（暗部抬亮，避免死黑，保留水彩的通透）
// - 暗面交叉排线（可选，按太阳方向判断）
// - 树冠风摆（顶点级）

uniform vec4 base_color : source_color = vec4(0.9, 0.85, 0.75, 1.0);
uniform vec3 sun_dir = vec3(-0.45, 0.8, 0.35);
uniform float paper_grain : hint_range(0.0, 0.35) = 0.08;
uniform float mottle : hint_range(0.0, 0.5) = 0.0;
uniform float hatch_amount : hint_range(0.0, 0.5) = 0.0;
uniform float hatch_scale = 2.0;
uniform float sway_amount = 0.0;
uniform float sway_speed = 1.0;
uniform float band_min : hint_range(0.0, 1.0) = 0.40;
uniform vec4 emission_color : source_color = vec4(0.0);
uniform float emission_amount = 0.0;

varying vec3 v_world;
varying vec3 v_nworld;

void vertex() {
	vec3 world_before = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX = hand_sway(VERTEX, world_before, sway_amount, sway_speed);
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nworld = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 base = base_color.rgb;

	// 纸纹：低频纤维 + 高频颗粒，贴在世界空间，物体转动时纹理不动。
	float fibre = vnoise(v_world.xz * 8.0 + vec2(v_world.y * 3.1));
	float grain = hash13(floor(v_world * 26.0));
	base *= 1.0 + (fibre - 0.5) * paper_grain * 1.7 + (grain - 0.5) * paper_grain;

	if (mottle > 0.0001) {
		float m = vnoise(v_world.xz * 0.23 + vec2(v_world.y * 0.13));
		base *= 1.0 + (m - 0.5) * mottle;
	}

	if (hatch_amount > 0.0001) {
		float ndl = dot(v_nworld, normalize(sun_dir));
		float shade = smoothstep(0.58, -0.12, ndl);
		base = mix(base, base * 0.76, hatch_lines(v_world, hatch_scale) * hatch_amount * shade);
	}

	ALBEDO = base;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = emission_color.rgb * emission_amount;
}

void light() {
	vec3 n = normalize(NORMAL);
	float ndl = dot(n, normalize(LIGHT));
	// 三阶：投影面（0）→ 中间调 → 受光面，边界柔化一点点。
	float lit = smoothstep(-0.04, 0.16, ndl);
	float band = mix(band_min, 1.0, lit);
	float hi = smoothstep(0.62, 0.98, ndl) * 0.09;
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (band + hi) / PI;
}
