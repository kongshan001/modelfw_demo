shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

// 车底软接触影：径向衰减的透明贴片，替代实时阴影（GL Compatibility 性能预算内）。

uniform vec2 u_size = vec2(2.8, 4.2);
uniform float u_strength = 0.42;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	p *= vec2(u_size.x / max(u_size.y, 0.001), 1.0);
	float d = length(p);
	ALBEDO = vec3(0.012, 0.016, 0.016);
	ALPHA = (1.0 - smoothstep(0.25, 1.0, d)) * u_strength;
}
