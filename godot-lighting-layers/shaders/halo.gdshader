// 灯笼加法光晕（球形软光，避免依赖 shader billboard；辉光层开启时可见）。
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;

uniform vec4 color : source_color = vec4(1.0, 0.62, 0.24, 1.0);
uniform float strength = 1.0;

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = color.rgb * strength * (0.25 + 0.75 * facing);
	ALPHA = pow(facing, 0.65) * 0.38;
}
