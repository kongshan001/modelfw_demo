// 地面投影影（条带）：UV.x 横向、UV.y 纵向；顶点 alpha 带每个投影物的不透明度（GT-R17 fallback）。
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform vec4 decal_color : source_color = vec4(0.02, 0.032, 0.042, 0.62);
uniform float opacity = 1.0;

void fragment() {
	float u = UV.x;
	float v = UV.y;
	float a = smoothstep(0.0, 0.26, u) * smoothstep(1.0, 0.74, u);
	a *= (0.55 + 0.45 * smoothstep(0.0, 0.35, v)) * smoothstep(1.0, 0.52, v);
	ALBEDO = decal_color.rgb;
	ALPHA = clamp(a * decal_color.a * opacity * COLOR.a, 0.0, 1.0);
}
