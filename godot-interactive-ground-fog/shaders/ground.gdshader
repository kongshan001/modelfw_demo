shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

// 原创程序化堆场地面：混凝土板缝、沥青外圈、停车位与安全线、污渍与灯下微光。
// 全部世界坐标生成，无贴图、无 UV 接缝。

// T-015 方向 A：地面反照率抬到目标 L* 38–45；标线降对比（#9FA9A4 附近）。
uniform vec3 concrete : source_color = vec3(0.54, 0.57, 0.54);
uniform vec3 concrete_dark : source_color = vec3(0.42, 0.45, 0.43);
uniform vec3 asphalt : source_color = vec3(0.30, 0.33, 0.32);
uniform vec3 paint : source_color = vec3(0.62, 0.65, 0.60);
uniform vec3 safety : source_color = vec3(0.70, 0.52, 0.24);
uniform vec2 apron_center = vec2(0.0, 2.0);
uniform vec2 apron_half = vec2(20.0, 14.0);

varying vec3 v_world;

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

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		v += vnoise(p) * amp;
		p = p * 2.03 + vec2(9.7, 3.1);
		amp *= 0.5;
	}
	return v;
}

float line_mask(float coord, float center, float half_width) {
	return 1.0 - smoothstep(half_width, half_width + 0.035, abs(coord - center));
}

float rect_border(vec2 p, vec2 half_extent, float half_width) {
	vec2 d = abs(p) - half_extent;
	float edge = max(d.x, d.y);
	return 1.0 - smoothstep(half_width, half_width + 0.04, abs(edge));
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = v_world.xz;
	vec2 ap = p - apron_center;

	// 外圈沥青 + 场内混凝土，交界用噪声抖动避免直线。
	vec2 d = abs(ap) - apron_half;
	float outside = max(d.x, d.y) + (fbm(p * 0.35) - 0.5) * 0.9;
	float on_apron = 1.0 - smoothstep(-0.10, 0.10, outside);

	// 混凝土地板：4m 板缝 + 大尺度色差 + 细噪。
	vec2 tile = abs(fract(ap / 4.0) - 0.5);
	float seam = 1.0 - smoothstep(0.465, 0.5, max(tile.x, tile.y));
	float broad = fbm(p * 0.11 + vec2(4.1, 8.7));
	float fine = vnoise(p * 3.1);
	vec3 conc = mix(concrete_dark, concrete, broad * 0.8 + 0.2);
	conc *= 0.88 + 0.12 * fine;
	conc *= 1.0 - seam * 0.22;

	// 沥青外圈：细骨料噪点 + 轻微湿痕。
	float gravel = hash21(floor(p * 14.0));
	vec3 asph = asphalt * (0.85 + 0.3 * gravel);
	asph *= 0.82 + 0.2 * fbm(p * 0.5 + vec2(1.3, -2.2));
	float stain = smoothstep(0.62, 0.9, fbm(p * 0.16 + vec2(-3.0, 5.0)));
	asph = mix(asph, asphalt * 0.55, stain * 0.55);

	vec3 col = mix(asph, conc, on_apron);

	// 场边白线（双线）与四角安全漆。
	float border = rect_border(ap, apron_half - vec2(0.6), 0.10);
	float border2 = rect_border(ap, apron_half - vec2(1.0), 0.05);
	col = mix(col, paint, border * 0.55 + border2 * 0.30);

	// 东西向停车位：每 3.2m 一条短线 + 端头横线。
	float bay_x = abs(fract((ap.x + 1.6) / 3.2 + 0.5) - 0.5) * 3.2;
	float bays = (1.0 - smoothstep(0.06, 0.10, bay_x))
			* step(abs(ap.y - 9.0), 4.0) * (1.0 - smoothstep(0.0, 0.06, outside));
	float head_line = line_mask(ap.y, 12.6, 0.055) * (1.0 - smoothstep(0.0, 0.06, outside));
	col = mix(col, paint, bays * 0.42 + head_line * 0.42);

	// 中央黄色安全线：两段虚线。
	float dash = step(0.5, fract(p.y / 4.0));
	float safety_line = line_mask(ap.x, 0.0, 0.07) * dash
			* step(abs(ap.y), apron_half.y - 3.0) * (1.0 - smoothstep(0.0, 0.06, outside));
	col = mix(col, safety, safety_line * 0.6);

	// 墙面/货箱落影的近似：沿场边压暗。
	float edge_shade = 1.0 - smoothstep(apron_half.y - 4.0, apron_half.y - 0.2, abs(ap.y)) * 0.10;
	col *= edge_shade;

	ALBEDO = col;
	ROUGHNESS = mix(0.94, 0.78, stain * on_apron);
	SPECULAR = 0.35;
}
