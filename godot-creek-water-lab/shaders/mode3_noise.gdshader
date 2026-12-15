shader_type canvas_item;
render_mode unshaded, blend_mix;

// 模式 3 · 多层噪声：大波 + 中波 + 细碎波，三层不同尺度/方向/速度叠加。
// 第二轮：速度 0.11/0.20/0.34（对齐运动能量 2.2–3.5）；细碎波权重 0.17→0.12、尺度 48→56（降噪）；统一水色。
uniform sampler2D u_field : filter_linear, repeat_disable;
uniform sampler2D u_noise : filter_linear, repeat_enable;
uniform float u_time = 0.0;
uniform float u_scale = 1.0;
uniform float u_speed = 1.0;
uniform float u_strength = 1.0;
uniform float u_opacity = 0.9;
uniform float u_dir_deg = 0.0;
uniform vec2 u_world = vec2(1280.0, 720.0);

#include "res://shaders/common.gdshaderinc"

void fragment() {
	vec4 fld = texture(u_field, UV);
	float cov = fld.g;
	if (cov < 0.01) {
		discard;
	}
	float ang = radians(u_dir_deg);
	vec2 dir = vec2(cos(ang), sin(ang));
	vec2 d2 = vec2(dir.x * 0.5 - dir.y * 0.866, dir.x * 0.866 + dir.y * 0.5);
	vec2 p = UV * u_world;
	float s = max(u_scale, 0.2);

	vec2 l1 = p / (190.0 * s) - dir * u_time * 0.14 * u_speed;
	vec2 l2 = p / (105.0 * s) - d2 * u_time * 0.25 * u_speed;
	vec2 l3 = p / (56.0 * s) - dir * u_time * 0.40 * u_speed;
	float a = texture(u_noise, l1).r;
	float b = texture(u_noise, l2 + vec2(0.13, 0.71)).g;
	float c = texture(u_noise, l3 + vec2(0.57, 0.29)).b;
	float h = a * 0.58 + b * 0.32 + c * 0.10;

	float hl = smoothstep(0.56, 0.72, h) * (1.0 - smoothstep(0.74, 0.90, h));
	float hl2 = smoothstep(0.56, 0.74, b);
	float fine = smoothstep(0.66, 0.84, c);
	float depth = fld.r;

	vec3 col = cw_water_ramp(depth);
	// 中浅水偏绿青并提亮（与参考 t140 中水 #619898 / 浅水 #83bcb5 同族）
	float kk = 1.0 - smoothstep(0.42, 0.86, depth);
	col = mix(col, vec3(0.49, 0.73, 0.68), 0.46 * kk);
	col *= 1.03;
	col *= 0.66 + 0.68 * h;
	col = mix(col, col * 0.70, smoothstep(0.58, 0.88, h) * 0.50);
	col += vec3(0.86, 0.97, 0.96) * (hl * 0.50 + hl2 * 0.28 + fine * 0.05) * u_strength;
	col = mix(col, vec3(0.93, 0.98, 0.98), smoothstep(0.62, 0.66, h) * 0.80 * u_strength);
	float alpha = cov * u_opacity * mix(0.64, 0.94, depth);
	COLOR = vec4(col, alpha);
}
