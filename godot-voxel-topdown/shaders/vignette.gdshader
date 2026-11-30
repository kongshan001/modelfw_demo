shader_type canvas_item;
render_mode blend_mix, unshaded;

// 夜营暗角：只压边缘，不改变中心亮度。
uniform vec4 edge_color : source_color = vec4(0.0, 0.008, 0.02, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.52;
uniform float inner : hint_range(0.0, 1.0) = 0.36;
uniform float outer : hint_range(0.0, 1.0) = 0.82;

void fragment() {
	float d = distance(UV, vec2(0.5, 0.5)) * 1.41421356;
	float v = smoothstep(inner, outer, d);
	COLOR = vec4(edge_color.rgb, v * strength);
}
