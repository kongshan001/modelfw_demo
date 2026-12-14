// 四季山谷 · 天空 shader：昼夜渐变 + 太阳盘 + 月亮盘 + 星空 + 闪电提亮。
shader_type sky;

uniform vec4 top_color : source_color = vec4(0.25, 0.50, 0.82, 1.0);
uniform vec4 horizon_color : source_color = vec4(0.75, 0.88, 0.93, 1.0);
uniform vec4 ground_color : source_color = vec4(0.42, 0.50, 0.49, 1.0);
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.3);
uniform vec4 sun_color : source_color = vec4(1.0, 0.78, 0.48, 1.0);
uniform float sun_glow = 1.0;
uniform vec3 moon_dir = vec3(0.0, -1.0, -0.3);
uniform vec4 moon_color : source_color = vec4(0.82, 0.88, 1.0, 1.0);
uniform float moon_glow = 0.0;
uniform float star_glow = 0.0;
uniform float flash = 0.0;
uniform float time = 0.0;

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = clamp(d.y, 0.0, 1.0);
	vec3 col = mix(horizon_color.rgb, top_color.rgb, pow(h, 0.55));
	col = mix(ground_color.rgb, col, smoothstep(-0.16, 0.02, d.y));

	float sd = max(dot(d, normalize(sun_dir)), 0.0);
	col += sun_color.rgb * pow(sd, 220.0) * 2.2 * sun_glow;
	col += sun_color.rgb * pow(sd, 9.0) * 0.10 * sun_glow;

	float md = max(dot(d, normalize(moon_dir)), 0.0);
	col += moon_color.rgb * pow(md, 700.0) * 2.0 * moon_glow;
	col += moon_color.rgb * pow(md, 28.0) * 0.16 * moon_glow;

	// 星空：方向网格哈希，只有夜间可见；轻微闪烁
	vec3 g = floor(d * 150.0);
	float hsh = fract(sin(dot(g, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
	float tw = 0.65 + 0.35 * sin(time * 1.7 + hsh * 40.0);
	float star = step(0.9925, hsh) * tw * smoothstep(0.03, 0.35, d.y);
	col += vec3(0.82, 0.90, 1.0) * star * 1.3 * star_glow;

	col += vec3(0.82, 0.88, 1.0) * flash * 0.70;
	COLOR = col;
}
