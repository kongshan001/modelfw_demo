shader_type canvas_item;
render_mode unshaded, blend_mix;

// 模式 2 · UV 滚动：采样坐标随方向左移 → 画面向右流动（与视频「采样位置左移，画面向右流动」一致）。
// 第二轮：流向修正为 -dir、速度 0.62/0.85（≈57 px/s）；统一水色 + 白浪脊层。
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
	vec2 p = UV * u_world / (128.0 * max(u_scale, 0.2));
	vec2 uv1 = p - dir * u_time * 0.47 * u_speed;
	vec4 n1 = texture(u_noise, uv1);
	vec2 uv2 = p * 1.7 - dir * u_time * 0.65 * u_speed + vec2(0.37, 0.11);
	vec4 n2 = texture(u_noise, uv2);
	float wav = n1.r * 0.65 + n2.g * 0.35;
	float hl = smoothstep(0.60, 0.80, wav);
	float hl2 = smoothstep(0.70, 0.88, n1.b) * 0.55;
	float depth = fld.r;
	vec3 col = cw_water_ramp(depth);
	col *= 0.80 + 0.40 * wav;
	col += vec3(0.86, 0.96, 0.96) * (hl * 0.34 + hl2 * 0.16) * u_strength;
	col = mix(col, vec3(0.93, 0.98, 0.98), smoothstep(0.605, 0.625, wav) * 0.98 * u_strength);
	float alpha = cov * u_opacity * mix(0.62, 0.93, depth);
	COLOR = vec4(col, alpha);
}
