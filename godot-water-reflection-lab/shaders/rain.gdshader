shader_type canvas_item;
render_mode blend_mix, unshaded;

// 雨丝顶点色直出；单 surface 动态网格，无粒子节点。

uniform float u_alpha_scale = 1.0;

void fragment() {
	COLOR = COLOR * vec4(1.0, 1.0, 1.0, u_alpha_scale);
}
