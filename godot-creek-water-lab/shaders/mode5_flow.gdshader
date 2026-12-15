shader_type canvas_item;
render_mode unshaded, blend_mix;

// 模式 5 · 流场贴图与绕流：u_flow(RG 方向 / B 速度 / A 水花) 驱动双段相位平移噪声。
// 第二轮：T=1.6、puv 130（≈2.2 倍速）；统一水色 + 白浪脊；u_show_flow=2 时显示速度热图（蓝慢→红快）。
uniform sampler2D u_field : filter_linear, repeat_disable;
uniform sampler2D u_flow : filter_linear, repeat_disable;
uniform sampler2D u_noise : filter_linear, repeat_enable;
uniform float u_time = 0.0;
uniform float u_scale = 1.0;
uniform float u_speed = 1.0;
uniform float u_strength = 1.0;
uniform float u_opacity = 0.92;
uniform float u_show_flow = 0.0;
uniform vec2 u_world = vec2(1280.0, 720.0);

#include "res://shaders/common.gdshaderinc"

void fragment() {
	vec4 fld = texture(u_field, UV);
	float cov = fld.g;
	if (cov < 0.01) {
		discard;
	}
	vec4 fl = texture(u_flow, UV);
	vec2 fdir = fl.rg * 2.0 - 1.0;
	float fspeed = fl.b;
	float foam_zone = fl.a;
	vec2 p = UV * u_world;
	float s = max(u_scale, 0.2);

	// 双段相位：A 从 0→1 周期推进，B 落后半周期；权重三角形交叉淡化避免无限漂移。
	float T = 1.6 / max(u_speed, 0.05);
	float ph = fract(u_time / T);
	float wA = 1.0 - abs(2.0 * ph - 1.0);
	vec2 puv = p / (130.0 * s);
	vec2 offA = fdir * (ph * fspeed * 1.15);
	vec2 offB = fdir * (fract(ph + 0.5) * fspeed * 1.15);
	float nA = texture(u_noise, puv - offA).r;
	float nB = texture(u_noise, puv - offB + vec2(0.43, 0.17)).r;
	float wav = mix(nB, nA, wA);
	float fine = texture(u_noise, p * 0.022 / s - fdir * u_time * 0.05 * fspeed).b;

	float depth = fld.r;
	vec3 col = cw_water_ramp(depth) * 1.03;
	// 慢流更浅更亮（对照教学）
	col = mix(col, vec3(0.52, 0.78, 0.78), (1.0 - fspeed) * 0.14);
	col *= 0.84 + 0.30 * wav;
	float hl = smoothstep(0.56, 0.76, wav);
	col += vec3(0.84, 0.96, 0.95) * hl * 0.32 * u_strength;
	col = mix(col, vec3(0.93, 0.98, 0.98), smoothstep(0.59, 0.645, wav) * 0.88 * u_strength);
	col += vec3(0.80, 0.95, 0.96) * smoothstep(0.62, 0.84, fine) * 0.14 * u_strength;

	// 石头周围的白沫与尾流
	float foam = smoothstep(0.45, 0.92, foam_zone) * (0.45 + 0.55 * smoothstep(0.30, 0.70, nA));
	col = mix(col, vec3(0.93, 0.98, 0.95), foam * 0.82 * u_strength);

	if (u_show_flow > 1.5) {
		// 速度热图教学视图：慢=蓝，中=绿/黄，快=橙红；叠加方向梳纹 + 网格
		float sp = clamp(fspeed, 0.0, 1.0);
		vec3 hc = mix(vec3(0.16, 0.36, 0.78), vec3(0.30, 0.78, 0.42), smoothstep(0.15, 0.50, sp));
		hc = mix(hc, vec3(0.96, 0.66, 0.18), smoothstep(0.50, 0.82, sp));
		hc = mix(hc, vec3(0.88, 0.24, 0.16), smoothstep(0.82, 1.0, sp));
		float comb = 0.82 + 0.18 * sin((p.x * fdir.x + p.y * fdir.y) * 0.42 + sp * 5.0);
		col = hc * comb;
		vec2 gg = abs(fract(p / 40.0) - 0.5);
		float gl = max(1.0 - smoothstep(0.0, 0.025, gg.x), 1.0 - smoothstep(0.0, 0.025, gg.y));
		col = mix(col, vec3(0.96, 0.98, 0.90), gl * 0.20);
	} else if (u_show_flow > 0.5) {
		vec2 g = p / 46.0;
		vec2 cell = floor(g);
		vec2 f = fract(g) - 0.5;
		vec2 cdir = texture(u_flow, (cell + 0.5) * 46.0 / u_world).rg * 2.0 - 1.0;
		float along = dot(f, cdir);
		float perp = abs(dot(f, vec2(-cdir.y, cdir.x)));
		float arrow = (1.0 - smoothstep(0.03, 0.055, perp)) * smoothstep(-0.24, -0.18, along) * (1.0 - smoothstep(0.18, 0.24, along));
		float head = (1.0 - smoothstep(0.08, 0.11, abs(along - 0.12))) * (1.0 - smoothstep(0.05, 0.09, perp * 2.2));
		col = mix(col, vec3(1.0, 0.94, 0.52), max(arrow, head) * 0.80);
	}

	float alpha = cov * u_opacity * mix(0.66, 0.94, depth);
	COLOR = vec4(col, alpha);
}
