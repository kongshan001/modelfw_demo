shader_type sky;

// 原创清晨雾港天空：冷灰青顶 + 暖灰地平线，明度低于亮雾、高于暗地，
// 维持“暗地 + 亮雾 + 中间调物体”的值结构（T-20261203-001，取代 T-015 高调天空）。

uniform vec3 top_color : source_color = vec3(0.173, 0.235, 0.247);
uniform vec3 horizon_color : source_color = vec3(0.498, 0.541, 0.522);
uniform vec3 ground_color : source_color = vec3(0.275, 0.318, 0.310);
uniform vec3 sun_color : source_color = vec3(0.949, 0.890, 0.788);
uniform vec3 sun_dir = vec3(-0.45, 0.35, 0.82);
uniform float sun_size = 0.0012;
uniform float cloud_amount = 0.14;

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
	// P1-2：去光轴/强光晕，只留很弱的漫射方向感。
	col += sun_color * pow(sun_align, 32.0) * 0.10;
	col += sun_color * pow(sun_align, 6.0) * 0.05;
	col = mix(col, sun_color * 1.5, smoothstep(1.0 - sun_size, 1.0, sun_align));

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
