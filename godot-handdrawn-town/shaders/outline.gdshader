shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque;

#include "res://shaders/paper_sway.gdshaderinc"

// 反向外壳墨线：宽度按世界位置轻微抖动，边缘略有手绘不匀。
// 相机缩放时由 main.gd 调 width，保持约 1.5–2px 的屏幕线宽。

uniform vec4 line_color : source_color = vec4(0.27, 0.21, 0.17, 1.0);
uniform float width = 0.05;
uniform float wobble : hint_range(0.0, 1.0) = 0.55;
uniform float wobble_scale = 5.0;
uniform float sway_amount = 0.0;
uniform float sway_speed = 1.0;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float n = hash13(floor(wp * wobble_scale + 0.37));
	float w = width * (1.0 - wobble * 0.5 + n * wobble);
	VERTEX = hand_sway(VERTEX, wp, sway_amount, sway_speed);
	VERTEX += normalize(NORMAL) * w;
}

void fragment() {
	ALBEDO = line_color.rgb;
}
