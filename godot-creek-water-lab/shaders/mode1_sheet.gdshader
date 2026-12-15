shader_type canvas_item;
render_mode unshaded, blend_mix;

// 模式 1 · 序列帧动画与平铺：4×4 动画图集逐帧切换，按 64px 平铺（每块砖相位错开）。
uniform sampler2D u_field : filter_linear, repeat_disable;
uniform sampler2D u_sheet : filter_linear, repeat_disable;
uniform float u_time = 0.0;
uniform float u_scale = 1.0;
uniform float u_speed = 1.0;
uniform float u_strength = 1.0;
uniform float u_opacity = 0.92;
uniform vec2 u_world = vec2(1280.0, 720.0);

#include "res://shaders/common.gdshaderinc"

void fragment() {
	vec4 fld = texture(u_field, UV);
	float cov = fld.g;
	if (cov < 0.01) {
		discard;
	}
	vec2 p = UV * u_world;
	float tile = max(64.0 * u_scale, 16.0);
	vec2 tuv = p / tile;
	vec2 cell = floor(tuv);
	vec2 f = fract(tuv);
	float phase = cw_hash21(cell + 3.1);
	float fps = 10.0 * max(u_speed, 0.05);
	float frame = mod(floor(u_time * fps + phase * 16.0), 16.0);
	float cx = mod(frame, 4.0);
	float cy = floor(frame / 4.0);
	vec4 sheet = texture(u_sheet, (vec2(cx, cy) + f) / vec2(4.0, 4.0));
	vec3 col = sheet.rgb;
	float depth = fld.r;
	col = mix(col * 1.04 + vec3(0.04, 0.08, 0.06), col * 0.86, depth);
	col += (sheet.rgb - 0.5) * 0.25 * (u_strength - 1.0);
	float alpha = cov * u_opacity * mix(0.68, 0.94, depth);
	COLOR = vec4(col, alpha);
}
