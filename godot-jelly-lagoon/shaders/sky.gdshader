// 棚拍背景天空：青绿渐变（中心亮 / 上下暗）+ 太阳/月亮盘 + 夜晚星点。
// 对应参考视频的 teal 摄影棚背景，而不是写实天空。
shader_type sky;

uniform vec4 top_color : source_color = vec4(0.05, 0.42, 0.46, 1.0);
uniform vec4 mid_color : source_color = vec4(0.10, 0.62, 0.64, 1.0);
uniform vec4 bottom_color : source_color = vec4(0.03, 0.30, 0.35, 1.0);
uniform vec3 sun_dir = vec3(-0.4, 0.72, -0.35);
uniform vec4 sun_color : source_color = vec4(1.0, 0.93, 0.78, 1.0);
uniform float sun_glow = 0.35;
uniform float star_amount = 0.0;

float hash31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	// 屏幕中央（朝向场景）最亮，向上/下渐暗
	float h = d.y;
	vec3 col = mix(mid_color.rgb, top_color.rgb, smoothstep(0.0, 0.75, h));
	col = mix(col, bottom_color.rgb, smoothstep(0.0, -0.55, h));
	// 轻微的水平中心亮带，模拟棚拍柔光
	float band = exp(-pow((h - 0.12) * 2.4, 2.0));
	col *= 0.86 + 0.24 * band;
	float sd = max(dot(d, normalize(sun_dir)), 0.0);
	col += sun_color.rgb * pow(sd, 160.0) * 1.8 * sun_glow;
	col += sun_color.rgb * pow(sd, 12.0) * 0.10 * sun_glow;
	if (star_amount > 0.001) {
		vec3 q = floor(d * 260.0);
		float s = hash31(q);
		col += vec3(0.85, 0.92, 1.0) * step(0.9965, s) * star_amount * smoothstep(-0.05, 0.35, d.y);
	}
	COLOR = col;
}
