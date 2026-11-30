shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

// 贴地色光（机器人蓝光 / 篝火暖圈）：加法混合的软圆盘。
uniform vec4 tint : source_color = vec4(0.25, 0.65, 1.0, 0.30);
uniform float core : hint_range(0.0, 1.0) = 0.10;
uniform float falloff : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float d = distance(UV, vec2(0.5)) * 2.0;
	float a = 1.0 - smoothstep(core, falloff, d);
	a *= a;
	ALBEDO = tint.rgb;
	ALPHA = a * tint.a;
}
