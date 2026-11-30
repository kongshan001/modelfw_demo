#include "res://shaders/paper_common.gdshaderinc"

// 树叶/布幔的风摆：按世界位置错相，整片树冠一起轻晃。
// 世界位置由 vertex() 传入（空间着色器的内置变量不在辅助函数里可见）。
vec3 hand_sway(vec3 vpos, vec3 wp, float amount, float speed) {
	if (amount <= 0.0001) {
		return vpos;
	}
	float t = TIME * speed;
	float ph = t + wp.x * 0.55 + wp.z * 0.42;
	float gust = 0.75 + 0.25 * sin(t * 0.37 + wp.x * 0.08 + wp.z * 0.06);
	vpos.x += (sin(ph) + 0.25 * sin(ph * 2.3 + 1.7)) * amount * gust;
	vpos.z += cos(ph * 0.83 + 1.0) * amount * 0.55 * gust;
	vpos.y += sin(ph * 1.7 + wp.y * 0.9) * amount * 0.12;
	return vpos;
}
