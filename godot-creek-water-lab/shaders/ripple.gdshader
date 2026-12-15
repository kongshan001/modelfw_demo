shader_type canvas_item;
render_mode unshaded, blend_mix;

// 涟漪环（MultiMesh 1 dc）：UV 画双环，实例色 COLOR 提供透明度。
uniform float u_on = 1.0;

void fragment() {
	vec2 c = UV - 0.5;
	float r = length(c) * 2.0;
	float ring1 = smoothstep(0.76, 0.84, r) * (1.0 - smoothstep(0.88, 0.97, r));
	float ring2 = smoothstep(0.42, 0.49, r) * (1.0 - smoothstep(0.52, 0.60, r));
	float a = (ring1 * 0.88 + ring2 * 0.55) * COLOR.a * u_on;
	COLOR = vec4(vec3(0.92, 0.99, 1.0) * COLOR.rgb, clamp(a, 0.0, 1.0));
}
