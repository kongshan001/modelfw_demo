shader_type canvas_item;
render_mode unshaded, blend_mix;

// 雨丝网格完全由 CPU 生成在相机矩形内；尾透明、头亮，一次 draw call。
void fragment() {
	COLOR = COLOR;
}
