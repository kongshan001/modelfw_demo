shader_type spatial;
// 近黑门洞/阴影核心：关雾，保证深色（P0-1 Lmin），其余表面仍保留暖雾。
render_mode unshaded, cull_disabled, depth_draw_opaque, fog_disabled;
uniform vec4 color : source_color = vec4(0.035, 0.026, 0.02, 1.0);
void fragment() {
	ALBEDO = color.rgb;
}
