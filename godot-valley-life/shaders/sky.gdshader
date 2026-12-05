// 天空 shader：灰平基线 ↔ 蓝顶暖地平线；太阳盘随太阳层开关。
shader_type sky;

uniform vec4 top_color : source_color = vec4(0.60, 0.67, 0.70, 1.0);
uniform vec4 horizon_color : source_color = vec4(0.72, 0.76, 0.77, 1.0);
uniform vec4 ground_color : source_color = vec4(0.43, 0.48, 0.49, 1.0);
uniform vec3 sun_dir = vec3(0.35, 0.55, -0.5);
uniform vec4 sun_color : source_color = vec4(1.0, 0.78, 0.48, 1.0);
uniform float sun_glow = 0.0;

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = clamp(d.y, 0.0, 1.0);
	vec3 col = mix(horizon_color.rgb, top_color.rgb, pow(h, 0.55));
	col = mix(ground_color.rgb, col, smoothstep(-0.16, 0.02, d.y));
	float sd = max(dot(d, normalize(sun_dir)), 0.0);
	col += sun_color.rgb * pow(sd, 220.0) * 2.2 * sun_glow;
	col += sun_color.rgb * pow(sd, 9.0) * 0.10 * sun_glow;
	COLOR = col;
}
