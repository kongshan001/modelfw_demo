shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

// 贴地软影：给体素树 / 石 / 木结构一个廉价的接触阴影，补足 GL 兼容模式的阴影手感。
uniform vec4 tint : source_color = vec4(0.004, 0.012, 0.010, 0.55);
uniform float core : hint_range(0.0, 1.0) = 0.20;
uniform float falloff : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float d = distance(UV, vec2(0.5)) * 2.0;
	float a = 1.0 - smoothstep(core, falloff, d);
	a *= a;
	ALBEDO = tint.rgb;
	ALPHA = a * tint.a;
}
