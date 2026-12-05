// 交互点地面光圈：加法混合 + 呼吸脉冲。颜色由资源类型决定。
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;

uniform vec4 color : source_color = vec4(1.0, 0.78, 0.42, 1.0);
uniform float strength = 1.0;
uniform float time = 0.0;
uniform float pulse = 1.0;

void fragment() {
	float a = 0.55 + 0.35 * sin(time * 2.6) * pulse;
	ALBEDO = color.rgb * strength;
	ALPHA = clamp(color.a * a, 0.0, 1.0);
}
