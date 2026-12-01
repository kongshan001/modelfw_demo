shader_type sky;

// 原创黄昏天空：冷灰蓝顶、暖橙地平线、低太阳圆盘与薄云带。
// 与贴地雾的冷暖对比是本 demo 的可读性核心。

uniform vec3 top_color : source_color = vec3(0.10, 0.145, 0.175);
uniform vec3 horizon_color : source_color = vec3(0.55, 0.52, 0.47);
uniform vec3 ground_color : source_color = vec3(0.17, 0.18, 0.17);
uniform vec3 sun_color : source_color = vec3(1.0, 0.62, 0.36);
uniform vec3 sun_dir = vec3(-0.45, 0.12, 0.88);
uniform float sun_size = 0.0018;
uniform float cloud_amount = 0.22;

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void sky() {
	vec3 d = EYEDIR;
	float h = clamp(d.y, -0.25, 1.0);
	float grad = smoothstep(-0.06, 0.55, h);
	vec3 col = mix(horizon_color, top_color, grad);
	col = mix(ground_color, col, smoothstep(-0.16, 0.015, h));

	float sun_align = max(dot(d, normalize(sun_dir)), 0.0);
	col += sun_color * pow(sun_align, 32.0) * 0.28;
	col += sun_color * pow(sun_align, 6.0) * 0.10;
	col = mix(col, sun_color * 1.6, smoothstep(1.0 - sun_size, 1.0, sun_align));

	// 薄云带：投影到天顶平面上的两层噪声，贴近地平线更密。
	vec2 cuv = d.xz / max(d.y + 0.18, 0.06);
	float band = smoothstep(-0.02, 0.08, h) * (1.0 - smoothstep(0.30, 0.62, h));
	float n = vnoise(cuv * 1.9 + vec2(2.3, 5.1)) * 0.62
			+ vnoise(cuv * 4.7 + vec2(-6.2, 1.4)) * 0.38;
	n = smoothstep(0.48, 0.82, n);
	float lit = pow(sun_align, 3.0) * 0.5 + 0.35;
	col = mix(col, mix(horizon_color, sun_color, lit * 0.55), n * band * cloud_amount);

	COLOR = col;
}
