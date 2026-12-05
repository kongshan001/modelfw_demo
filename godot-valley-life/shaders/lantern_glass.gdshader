// 灯笼玻璃/灯芯：HDR 自发光（驱动 Environment glow）+ 可开关的菲涅尔轮廓。
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform vec4 glow_color : source_color = vec4(1.0, 0.62, 0.25, 1.0);
uniform float emission = 2.2;
uniform float alpha = 0.72;
uniform float rim_strength = 0.0;
uniform vec4 rim_color : source_color = vec4(0.81, 0.91, 1.0, 1.0);
uniform float rim_power = 3.2;

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	ALBEDO = glow_color.rgb * emission + rim_color.rgb * rim * rim_strength;
	ALPHA = alpha;
}
