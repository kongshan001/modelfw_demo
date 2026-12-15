shader_type canvas_item;
render_mode unshaded, blend_mix;

// 模式 1 · 序列帧动画与平铺：4×4 动画图集（128px/帧，斜向白浪脊）逐帧切换，按 120px 平铺（每块砖相位+翻转变体）。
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
	float tile = max(120.0 * u_scale, 24.0);
	vec2 tuv = p / tile;
	vec2 cell = floor(tuv);
	vec2 f = fract(tuv);
	float phase = cw_hash21(cell + 3.1);
	// 每砖 2 种翻转变体，打散重复感
	float variant = cw_hash21(cell + 11.7);
	if (variant > 0.66) {
		f.x = 1.0 - f.x;
	} else if (variant > 0.33) {
		f.y = 1.0 - f.y;
	}
	float fps = 10.0 * max(u_speed, 0.05);
	float frame = mod(floor(u_time * fps + phase * 16.0), 16.0);
	float cx = mod(frame, 4.0);
	float cy = floor(frame / 4.0);
	vec4 sheet = texture(u_sheet, (vec2(cx, cy) + f) / vec2(4.0, 4.0));
	vec3 col = sheet.rgb;
	float depth = fld.r;
	// 水深：统一色板轻度调和 + 深浅明暗
	col = mix(col, cw_water_ramp(depth), 0.30);
	col *= mix(1.06, 0.92, depth);
	col = mix(col, vec3(0.93, 0.98, 0.98), smoothstep(0.72, 0.82, dot(sheet.rgb, vec3(0.299, 0.587, 0.114))) * 0.88 * u_strength);
	col += (sheet.rgb - 0.5) * 0.25 * (u_strength - 1.0);
	col = mix(vec3(dot(col, vec3(0.299, 0.587, 0.114))), col, 0.93);
	float alpha = cov * u_opacity * mix(0.70, 0.94, depth);
	COLOR = vec4(col, alpha);
}
