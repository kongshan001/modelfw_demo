shader_type canvas_item;
render_mode unshaded, blend_mix;

// 模式 6 · 综合渲染：折射 / 水深着色 / 离线倒影 / 2 层 Voronoi 焦散 / 高频波光，五层可独立开关。
uniform sampler2D u_field : filter_linear, repeat_disable;
uniform sampler2D u_ground : filter_linear, repeat_disable;
uniform sampler2D u_noise : filter_linear, repeat_enable;
uniform sampler2D u_reflection : filter_linear, repeat_disable;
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
	vec2 wuv = p / (110.0 * s) + vec2(u_time * 0.05 * u_speed, 0.0);
	float e = 0.004;
	float h0 = texture(u_noise, wuv).r;
	float hx = texture(u_noise, wuv + vec2(e, 0.0)).r;
	float hy = texture(u_noise, wuv + vec2(0.0, e)).r;
	vec2 w2uv = p / (52.0 * s) + vec2(0.33, u_time * 0.09 * u_speed + 0.71);
	float h0b = texture(u_noise, w2uv).b;
	float hxb = texture(u_noise, w2uv + vec2(e, 0.0)).b;
	float hyb = texture(u_noise, w2uv + vec2(0.0, e)).b;
	vec2 wgrad = vec2(hx - h0, hy - h0) * 0.65 + vec2(hxb - h0b, hyb - h0b) * 0.95;
	float wave_h = h0 * 0.6 + h0b * 0.4;

	// 1) 折射：扰动河床采样
	vec2 bed_uv = UV + wgrad * (0.13 * u_strength * u_refr);
	vec3 bed = texture(u_ground, bed_uv).rgb;

	// 2) 水深着色
	vec3 shallow = vec3(0.60, 0.82, 0.76);
	vec3 mid = vec3(0.25, 0.57, 0.62);
	vec3 deep = vec3(0.08, 0.31, 0.41);
	float dt = smoothstep(0.04, 0.84, depth);
	vec3 wcol = mix(shallow, mid, smoothstep(0.0, 0.5, dt));
	wcol = mix(wcol, deep, smoothstep(0.45, 1.0, dt));
	float mixk = u_depth_tint > 0.5 ? smoothstep(0.06, 0.82, depth) * 0.86 : 0.42;
	vec3 col = mix(bed * 0.96, wcol, mixk);

	// 3) 焦散：2 层 Voronoi（只在浅中水窗口）
	if (u_caustics > 0.5) {
		float c1 = cw_voronoi_edge(p / (56.0 * s) + vec2(u_time * 0.10, u_time * 0.06));
		float c2 = cw_voronoi_edge(p / (23.0 * s) + vec2(-u_time * 0.17, u_time * 0.12) + 7.3);
		float ca = (1.0 - smoothstep(0.0, 0.36, c1)) * 0.85 + (1.0 - smoothstep(0.0, 0.40, c2)) * 0.45;
		float cwin = smoothstep(0.03, 0.26, depth) * (1.0 - smoothstep(0.58, 0.92, depth));
		col += vec3(0.78, 0.94, 0.86) * ca * cwin * 0.55 * u_strength;
	}

	// 4) 倒影：离线镜像图 + 波面扰动
	if (u_refl > 0.5) {
		vec4 rf = texture(u_reflection, UV + wgrad * 0.07 * u_strength);
		col = mix(col, rf.rgb * 1.04, rf.a * 0.55);
	}

	// 流动亮纹（基础水光）
	col += vec3(0.72, 0.90, 0.90) * smoothstep(0.60, 0.84, wave_h) * 0.16 * u_strength;

	// 5) 波光：高频闪烁
	if (u_sparkle > 0.5) {
		float sp = texture(u_noise, p / (17.0 * s) + vec2(u_time * 0.07, -u_time * 0.11)).a;
		float sp2 = texture(u_noise, p / (29.0 * s) - vec2(u_time * 0.05, u_time * 0.03) + vec2(0.41, 0.17)).a;
		float spark = smoothstep(0.74, 0.90, sp * 0.55 + sp2 * 0.55);
		col += vec3(1.0, 0.97, 0.82) * spark * 0.72 * u_strength;
	}

	col *= mix(0.92, 1.0, smoothstep(0.0, 0.15, depth));
	float alpha = cov * u_opacity * mix(0.90, 1.0, smoothstep(0.02, 0.3, depth));
	COLOR = vec4(col, alpha);
}
