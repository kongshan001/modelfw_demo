shader_type canvas_item;
render_mode unshaded, blend_mix;

// 后处理（第二轮 P2-1）：暗角（四角 ×0.82–0.86）+ 左上暖主光 / 右下冷调（很轻）。
uniform vec2 u_world = vec2(1280.0, 720.0);
uniform float u_vignette = 0.18;
uniform float u_tint = 0.05;

void fragment() {
	vec2 p = UV * u_world;
	vec2 c = (p - u_world * 0.5) / (u_world * 0.5);
	float rad = length(c) / 1.4142;            // 0 中心 → 1 四角
	float a0 = smoothstep(0.42, 1.05, rad) * u_vignette;
	vec3 c0 = vec3(0.02, 0.05, 0.07) * a0;
	float wl = clamp(dot(c, vec2(-0.7071, -0.7071)), -1.0, 1.0);  // 左上 = +1
	float a1 = max(wl, 0.0) * u_tint;
	vec3 c1 = vec3(1.0, 0.88, 0.68) * a1;
	float a2 = max(-wl, 0.0) * u_tint;
	vec3 c2 = vec3(0.62, 0.80, 1.0) * a2;
	// 依次合成（c1 over c0, 再 c2 over）
	vec3 cc = c1 + c0 * (1.0 - a1);
	float aa = a1 + a0 * (1.0 - a1);
	cc = c2 + cc * (1.0 - a2);
	aa = a2 + aa * (1.0 - a2);
	COLOR = vec4(cc / max(aa, 0.0001), clamp(aa, 0.0, 0.8));
}
