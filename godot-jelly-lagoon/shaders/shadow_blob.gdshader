// 接触阴影贴片（MultiMesh）：径向柔和暗斑，贴在沙底/沙岛上（GL 无真实阴影的 fallback）。
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, specular_disabled;

uniform vec4 shadow_color : source_color = vec4(0.03, 0.12, 0.13, 1.0);
uniform float strength = 0.52;

void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float d = length(q);
	float a = (1.0 - smoothstep(0.22, 1.0, d)) * strength;
	ALBEDO = shadow_color.rgb;
	ALPHA = a;
}
