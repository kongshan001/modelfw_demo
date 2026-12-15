shader_type sky;

// 云层使用启动时程序化烘焙的 128×64 可平铺噪声纹理（2 次采样），避免每像素 fbm 拖慢 Intel HD 6000。
uniform vec3 zenith_color : source_color = vec3(0.16, 0.42, 0.86);
uniform vec3 horizon_color : source_color = vec3(0.76, 0.87, 0.96);
uniform vec3 cloud_color : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 cloud_shade : source_color = vec3(0.62, 0.72, 0.86);
uniform vec3 sun_dir = vec3(-0.45, 0.68, 0.58);
uniform vec3 sun_color : source_color = vec3(1.0, 0.93, 0.78);
uniform sampler2D cloud_tex : filter_linear, repeat_enable;
uniform float cloud_scale = 0.45;

void sky() {
	vec3 d = normalize(EYEDIR);
	float up = clamp(d.y, 0.0, 1.0);
	vec3 col = mix(horizon_color, zenith_color, pow(up, 0.55));
	vec3 sd = normalize(sun_dir);
	float s = max(dot(d, sd), 0.0);
	col += sun_color * (pow(s, 24.0) * 0.35 + pow(s, 300.0) * 1.8);
	if (d.y > -0.02) {
		vec2 uv = d.xz / (d.y + 0.14) * cloud_scale;
		vec2 uv2 = uv * 2.3 + vec2(0.37, 0.21);
		float c = texture(cloud_tex, uv).r;
		float c2 = texture(cloud_tex, uv2).r;
		float dens = smoothstep(0.42, 0.62, c * 0.72 + c2 * 0.28);
		dens *= smoothstep(0.0, 0.10, d.y);
		vec3 ccol = mix(cloud_shade, cloud_color, smoothstep(0.30, 0.72, c * 0.5 + c2 * 0.5));
		col = mix(col, ccol, dens * 0.95);
	}
	if (d.y < 0.0) {
		col = mix(horizon_color, cloud_shade, clamp(-d.y * 6.0, 0.0, 1.0));
	}
	COLOR = col;
}
