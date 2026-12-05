// 地面贴片：太阳投影影（长椭圆）与接触 AO（小圆）。opacity/尺寸由实例/材质控制。
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform vec4 decal_color : source_color = vec4(0.03, 0.05, 0.06, 0.45);
uniform float opacity = 1.0;
uniform float core = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float a = smoothstep(1.0, 0.0, d);
	a = pow(a, 1.35) * mix(1.0, 0.85, core);
	ALBEDO = decal_color.rgb;
	ALPHA = clamp(a * decal_color.a * opacity * COLOR.a, 0.0, 1.0);
}
