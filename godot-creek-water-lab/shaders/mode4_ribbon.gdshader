shader_type canvas_item;
render_mode unshaded, blend_mix;

// 模式 4 · 曲线网格与河道转弯：UV.x 横跨河宽、UV.y 沿河弧长（/64px），纹理沿 v 滚动。
// 第二轮：沿河速度 0.36/0.58（≈23 px/s）；横段 8；统一水色 + 白浪脊层。
uniform sampler2D u_noise : filter_linear, repeat_enable;
uniform float u_time = 0.0;
uniform float u_scale = 1.0;
uniform float u_speed = 1.0;
uniform float u_strength = 1.0;
uniform float u_opacity = 0.92;
uniform float u_grid = 0.0;
uniform float u_across_seg = 8.0;
uniform float u_v_step = 1.0;

#include "res://shaders/common.gdshaderinc"

void fragment() {
	float u = UV.x;
	float v = UV.y;
	float edge = abs(u * 2.0 - 1.0);
	float depth = 1.0 - edge;
	float s = max(u_scale, 0.2);

	vec2 f1 = vec2(u * 2.2 * s, v / s) + vec2(0.0, -u_time * 0.36 * u_speed);
	vec2 f2 = vec2(u * 4.6 * s + 0.37, v * 2.3 / s) + vec2(0.11, -u_time * 0.58 * u_speed);
	float n1 = texture(u_noise, f1).r;
	float n2 = texture(u_noise, f2).g;
	float wav = n1 * 0.62 + n2 * 0.38;
	float streak = smoothstep(0.58, 0.78, wav);

	vec3 col = cw_water_ramp(depth) * 1.03;
	col *= 0.86 + 0.28 * wav;
	col += vec3(0.85, 0.97, 0.96) * streak * 0.30 * u_strength;
	col = mix(col, vec3(0.93, 0.98, 0.98), smoothstep(0.605, 0.625, wav) * 0.98 * u_strength);

	// 岸边白沫（贴边）
	float foam = smoothstep(0.84, 0.985, edge) * (0.55 + 0.45 * smoothstep(0.32, 0.62, n1));
	col = mix(col, vec3(0.92, 0.98, 0.94), foam * 0.75 * u_strength);

	if (u_grid > 0.5) {
		float gu = abs(fract(u * u_across_seg + 0.5) - 0.5);
		float gv = abs(fract(v / max(u_v_step, 0.001) + 0.5) - 0.5);
		float line = max(1.0 - smoothstep(0.0, 0.06, gu), 1.0 - smoothstep(0.0, 0.06, gv));
		col = mix(col, vec3(0.96, 0.90, 0.48), line * 0.70);
	}

	float alpha = smoothstep(0.0, 0.035, u) * smoothstep(0.0, 0.035, 1.0 - u);
	alpha *= u_opacity * mix(0.64, 0.94, depth);
	COLOR = vec4(col, alpha);
}
