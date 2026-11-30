shader_type sky;
// 暖阳天空：垂直渐变 + 太阳宽辉光 + 地平线暖雾带。所有颜色由主控随日光时刻更新。
render_mode use_debanding;

uniform vec3 top_color : source_color = vec3(0.40, 0.57, 0.69);
uniform vec3 horizon_color : source_color = vec3(0.96, 0.82, 0.60);
uniform vec3 ground_color : source_color = vec3(0.26, 0.30, 0.20);
uniform vec3 sun_dir = vec3(-0.45, 0.55, 0.55);
uniform vec3 sun_color : source_color = vec3(1.0, 0.86, 0.58);
uniform float sun_amount = 0.55;
uniform float haze_amount = 0.6;

void sky() {
	float up = clamp(EYEDIR.y, 0.0, 1.0);
	vec3 col = mix(horizon_color, top_color, pow(up, 0.62));
	col = mix(col, ground_color, smoothstep(0.0, -0.38, EYEDIR.y));

	vec3 sdir = normalize(sun_dir);
	float sd = max(dot(EYEDIR, sdir), 0.0);
	col += sun_color * sun_amount * (0.38 * pow(sd, 6.0) + 1.1 * pow(sd, 180.0));

	float haze = exp(-abs(EYEDIR.y) * 7.5) * haze_amount;
	col = mix(col, horizon_color * 1.04, haze * 0.45);

	COLOR = col;
}
