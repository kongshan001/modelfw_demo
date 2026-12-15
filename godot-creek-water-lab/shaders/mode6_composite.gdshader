shader_type canvas_item;
render_mode unshaded, blend_mix;

// 模式 6 · 综合渲染（第二轮 T-20261215-011 重做）：
// 折射 / 统一水深色板 / 离线倒影 / 2 层 Voronoi 焦散（域扭曲 + 成片遮罩 + 收窗口）/ 拉长波光 / 泡沫 / 岸线泡沫
uniform sampler2D u_field : filter_linear, repeat_disable;
uniform sampler2D u_ground : filter_linear, repeat_disable;
uniform sampler2D u_noise : filter_linear, repeat_enable;
uniform sampler2D u_reflection : filter_linear, repeat_disable;
uniform sampler2D u_flow : filter_linear, repeat_disable;
uniform float u_time = 0.0;
uniform float u_scale = 1.0;
uniform float u_speed = 1.0;
uniform float u_strength = 1.0;
uniform float u_opacity = 0.96;
uniform float u_refr = 1.0;
uniform float u_depth_tint = 1.0;
uniform float u_refl = 1.0;
uniform float u_caustics = 1.0;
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
	vec2 p = UV * u_world;
	float s = max(u_scale, 0.2);

	// 两层滚动噪声 → 波面梯度（差分）
	vec2 wuv = p / (110.0 * s) + vec2(u_time * 0.22 * u_speed, 0.0);
	float e = 0.004;
	float h0 = texture(u_noise, wuv).r;
	float hx = texture(u_noise, wuv + vec2(e, 0.0)).r;
	float hy = texture(u_noise, wuv + vec2(0.0, e)).r;
	vec2 w2uv = p / (52.0 * s) + vec2(0.33, u_time * 0.34 * u_speed + 0.71);
	float h0b = texture(u_noise, w2uv).b;
	float hxb = texture(u_noise, w2uv + vec2(e, 0.0)).b;
	float hyb = texture(u_noise, w2uv + vec2(0.0, e)).b;
	vec2 wgrad = vec2(hx - h0, hy - h0) * 0.65 + vec2(hxb - h0b, hyb - h0b) * 0.95;
	float wave_h = h0 * 0.6 + h0b * 0.4;

	// 1) 折射：扰动河床采样
	vec2 bed_uv = UV + wgrad * (0.13 * u_strength * u_refr);
	vec3 bed = texture(u_ground, bed_uv).rgb;

	// 2) 水深着色（统一 ramp）
	vec3 wcol = cw_water_ramp(depth);
	float mixk = u_depth_tint > 0.5 ? mix(0.60, 0.90, smoothstep(0.02, 0.50, depth)) : 0.30;
	wcol += vec3(0.065, 0.085, 0.08) * (1.0 - smoothstep(0.08, 0.42, depth));
	vec3 col = mix(bed * 1.02, wcol, mixk);

	// 3) 焦散：域扭曲 + 2 层 Voronoi（74/33px）+ 成片遮罩 + 浅中水窗口
	if (u_caustics > 0.5) {
		vec2 pw = p + (texture(u_noise, p / (190.0 * s)).rg - 0.5) * 22.0;
		float c1 = cw_voronoi_edge(pw / (74.0 * s) + vec2(u_time * 0.28, u_time * 0.20));
		float c2 = cw_voronoi_edge(pw / (33.0 * s) + vec2(-u_time * 0.40, u_time * 0.31) + 7.3);
		float ca = (1.0 - smoothstep(0.0, 0.20, c1)) * 0.45 + (1.0 - smoothstep(0.0, 0.22, c2)) * 0.25;
		float cmask = smoothstep(0.36, 0.66, texture(u_noise, p / (150.0 * s) + vec2(u_time * 0.11, 0.37)).b);
		float cwin = smoothstep(0.05, 0.20, depth) * (1.0 - smoothstep(0.42, 0.68, depth));
		col += vec3(0.80, 0.94, 0.90) * ca * cmask * cwin * 0.50 * u_strength;
	}

	// 4) 倒影：离线镜像图 + 波面扰动
	if (u_refl > 0.5) {
		vec4 rf = texture(u_reflection, UV + wgrad * 0.07 * u_strength);
		col = mix(col, rf.rgb * 1.04, rf.a * 0.58 * smoothstep(0.05, 0.20, depth));
	}

	// 流向亮纹（拉长噪声，低对比）
	vec2 fuv = vec2(p.x / 96.0, p.y / 22.0) / s + vec2(u_time * 0.30, 0.0);
	col += vec3(0.80, 0.93, 0.94) * smoothstep(0.66, 0.80, texture(u_noise, fuv).b) * 0.14 * u_strength;
	col += vec3(0.78, 0.93, 0.93) * smoothstep(0.64, 0.84, wave_h) * 0.14 * u_strength;

	// 5) 波光：沿流向短亮划痕（只在波峰；不用高频 A 通道，避免 1px 孤立白点）
	if (u_sparkle > 0.5) {
		vec2 suv = vec2(p.x / 46.0, p.y / 13.0) / s + vec2(u_time * 0.42, 0.0);
		float sp = texture(u_noise, suv).b;
		float spark = smoothstep(0.86, 0.96, sp) * smoothstep(0.55, 0.75, wave_h);
		col += vec3(1.0, 0.98, 0.90) * spark * 0.38 * u_strength;
	}

	// 泡沫层（流场 A 通道：石基水花/尾流）+ 成片噪声断开
	float foam = smoothstep(0.50, 0.90, texture(u_flow, UV).a) * (0.45 + 0.55 * smoothstep(0.30, 0.70, texture(u_noise, p / (64.0 * s) + vec2(u_time * 0.04, 0.0)).r));
	col = mix(col, vec3(0.90, 0.96, 0.94), foam * 0.80 * u_strength);

	// 岸线泡沫（碎断）
	float shore = (1.0 - smoothstep(0.02, 0.07, depth)) * (0.35 + 0.65 * smoothstep(0.40, 0.72, texture(u_noise, p / (38.0 * s) + vec2(0.0, u_time * 0.05)).b));
	col = mix(col, vec3(0.84, 0.95, 0.95), shore * 0.62 * u_strength);

	float alpha = cov * u_opacity * mix(0.92, 1.0, smoothstep(0.02, 0.30, depth));
	COLOR = vec4(col, alpha);
}
