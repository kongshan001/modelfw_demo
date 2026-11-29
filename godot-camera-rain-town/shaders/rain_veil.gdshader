shader_type canvas_item;
render_mode unshaded, blend_mix;

// 雨幕：只覆盖雨区矩形（普通模式=相机视口；全景调试=黄色相机框）。
// 屏幕空间斜向细纹 + 冷色薄雾，可整体关闭。
uniform float u_intensity = 0.0;
uniform float u_time = 0.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	float diag = SCREEN_UV.x * 1.25 + SCREEN_UV.y * 0.62;
	float band = 0.5 + 0.5 * sin((diag + u_time * 0.16) * 42.0);
	float broad = 0.5 + 0.5 * sin((SCREEN_UV.x * 2.4 - SCREEN_UV.y * 1.2 - u_time * 0.09) * 6.2831);
	float grain = hash12(floor(SCREEN_UV * vec2(640.0, 360.0)) + floor(u_time * 12.0));
	float streak = smoothstep(0.86, 1.0, band) * 0.045 + smoothstep(0.93, 1.0, grain) * 0.025;
	float alpha = (0.032 + 0.020 * broad + streak) * u_intensity;
	vec3 tint = mix(vec3(0.50, 0.60, 0.70), vec3(0.62, 0.72, 0.82), broad);
	COLOR = vec4(tint, alpha);
}
