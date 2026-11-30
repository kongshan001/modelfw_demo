#include "res://shaders/paper_noise.gdshaderinc"

// 交叉排线：两条对角线的世界空间暗纹，只用于暗面叠色。
float hatch_lines(vec3 wp, float scale) {
	float a = step(0.5, fract((wp.x + wp.z * 0.62) * scale));
	float b = step(0.5, fract((wp.x - wp.z * 0.78) * scale + 0.5));
	return a * 0.5 + b * 0.5;
}
