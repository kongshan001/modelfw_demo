// 天空：夜蓝渐变 + 星点 + 月盘；A/B/C 概念 grade 只改 uniform。
shader_type sky;

uniform vec4 top_color : source_color = vec4(0.045, 0.085, 0.17, 1.0);
uniform vec4 horizon_color : source_color = vec4(0.16, 0.24, 0.38, 1.0);
uniform vec4 ground_color : source_color = vec4(0.07, 0.09, 0.14, 1.0);
uniform vec3 moon_dir = vec3(0.28, 0.52, -0.62);
uniform vec4 moon_color : source_color = vec4(0.74, 0.85, 1.0, 1.0);
uniform float moon_glow = 0.9;
uniform float stars = 0.65;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = clamp(d.y, 0.0, 1.0);
	vec3 col = mix(horizon_color.rgb, top_color.rgb, pow(h, 0.55));
	col = mix(ground_color.rgb, col, smoothstep(-0.16, 0.02, d.y));
	// 星点：方向格点哈希 + 格内圆点，只在天空上半球
	vec2 sp = d.xz / max(d.y + 0.30, 0.2) * 90.0;
	vec2 gc = floor(sp);
	vec2 gf = fract(sp) - 0.5;
	float rnd = hash21(gc);
	float star = (1.0 - smoothstep(0.0, 0.16, length(gf))) * step(0.982, rnd) * smoothstep(0.04, 0.30, d.y);
	col += vec3(0.72, 0.88, 1.0) * star * stars * (0.75 + 0.75 * hash21(gc + 3.7));
	float sd = max(dot(d, normalize(moon_dir)), 0.0);
	col += moon_color.rgb * pow(sd, 1400.0) * 2.6 * moon_glow;
	col += moon_color.rgb * pow(sd, 90.0) * 0.16 * moon_glow;
	COLOR = col;
}
