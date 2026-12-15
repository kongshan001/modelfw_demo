shader_type canvas_item;
render_mode unshaded, blend_mix;

// 模式 7 · 高度场波纹 + 干涉 + 反射（第二轮：统一亮青水色，静水也有低强度焦散/亮纹）：
// u_height.R = 0.5 + 0.5*h（波动方程结果），用梯度扰动折射、倒影与高光。
uniform sampler2D u_field : filter_linear, repeat_disable;
uniform sampler2D u_ground : filter_linear, repeat_disable;
uniform sampler2D u_noise : filter_linear, repeat_enable;
uniform sampler2D u_reflection : filter_linear, repeat_disable;
uniform sampler2D u_height : filter_linear, repeat_disable;
uniform vec2 u_grid_size = vec2(128.0, 72.0);
uniform float u_time = 0.0;
uniform float u_scale = 1.0;
uniform float u_strength = 1.0;
uniform float u_opacity = 0.96;
uniform float u_refr = 1.0;
uniform float u_depth_tint = 1.0;
uniform float u_refl = 1.0;
uniform float u_sparkle = 1.0;
uniform vec2 u_world = vec2(1280.0, 720.0);

#include "res://shaders/common.gdshaderinc"

void fragment() {
	vec4 fld = texture(u_field, UV);
	float cov = fld.g;
	if (cov < 0.01) {
		discard;
	}
	float depth = fld.r;
	vec2 ts = 1.0 / u_grid_size;
	float hC = (texture(u_height, UV).r - 0.5) * 2.0;
	float hL = (texture(u_height, UV - vec2(ts.x, 0.0)).r - 0.5) * 2.0;
	float hR = (texture(u_height, UV + vec2(ts.x, 0.0)).r - 0.5) * 2.0;
	float hU = (texture(u_height, UV - vec2(0.0, ts.y)).r - 0.5) * 2.0;
	float hD = (texture(u_height, UV + vec2(0.0, ts.y)).r - 0.5) * 2.0;
	vec2 grad = vec2(hR - hL, hD - hU) * 1.0;

	vec2 roff = grad * (0.16 * u_strength * u_refr);
	vec3 bed = texture(u_ground, UV + roff).rgb;

	vec3 wcol = cw_water_ramp(depth);
	// 07 与参考 t412 同族：中层略偏绿青
	float gk = 1.0 - smoothstep(0.40, 0.78, depth);
	wcol = mix(wcol, vec3(0.46, 0.71, 0.69), 0.46 * gk);
	float mixk = u_depth_tint > 0.5 ? mix(0.60, 0.90, smoothstep(0.02, 0.50, depth)) : 0.32;
	wcol += vec3(0.065, 0.085, 0.08) * (1.0 - smoothstep(0.08, 0.42, depth));
	vec3 col = mix(bed * 1.02, wcol, mixk);

	if (u_refl > 0.5) {
		vec4 rf = texture(u_reflection, UV + grad * (0.22 * u_strength));
		col = mix(col, rf.rgb * 1.04, rf.a * 0.58 * smoothstep(0.05, 0.20, depth));
	}

	// 波峰 / 波谷着色（让干涉纹路更清楚；提亮后减弱压暗）
	float crest = smoothstep(0.030, 0.16, hC);
	float trough = smoothstep(0.030, 0.16, -hC);
	col += vec3(0.62, 0.90, 0.90) * crest * 0.16 * u_strength;
	col *= 1.0 - trough * 0.20 * u_strength;
	col *= clamp(1.0 + dot(grad, vec2(-0.65, -0.75)) * 2.2 * u_strength, 0.62, 1.40);

	// 高光：光从左上来
	float slope = dot(grad, vec2(-0.65, -0.75));
	float spec = smoothstep(0.06, 0.22, slope) * u_sparkle;
	col += vec3(1.0, 0.96, 0.82) * spec * 0.45 * u_strength;

	// 静态水感：低强度焦散（域扭曲 1 层）+ 流动亮纹（≤0.10）
	vec2 p = UV * u_world;
	float s = max(u_scale, 0.2);
	vec2 pw = p + (texture(u_noise, p / (190.0 * s)).rg - 0.5) * 18.0;
	float c1 = cw_voronoi_edge(pw / (72.0 * s) + vec2(u_time * 0.05, u_time * 0.03));
	float cm = smoothstep(0.38, 0.68, texture(u_noise, p / (150.0 * s) + vec2(u_time * 0.02, 0.37)).b);
	float cwin = smoothstep(0.05, 0.20, depth) * (1.0 - smoothstep(0.42, 0.68, depth));
	col += vec3(0.74, 0.90, 0.88) * (1.0 - smoothstep(0.0, 0.20, c1)) * cm * cwin * 0.16 * u_sparkle * u_strength;
	float rip = texture(u_noise, UV * vec2(9.0, 5.0) / s + vec2(u_time * 0.03, 0.0)).b;
	col += vec3(0.70, 0.88, 0.88) * smoothstep(0.62, 0.82, rip) * 0.10 * u_strength;

	col = mix(vec3(dot(col, vec3(0.299, 0.587, 0.114))), col, 1.10);
	float alpha = cov * u_opacity * mix(0.92, 0.97, smoothstep(0.02, 0.30, depth));
	COLOR = vec4(col, alpha);
}
