// 公共小函数（原创）：哈希 + 3×3 Voronoi 边距（焦散）+ 统一水深色板（第二轮 T-20261215-011）。
float cw_hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float cw_voronoi_edge(vec2 p) {
	vec2 n = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = vec2(cw_hash21(n + g), cw_hash21(n + g + vec2(17.3, 9.1)));
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < d1) {
				d2 = d1;
				d1 = d;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return sqrt(d2) - sqrt(d1);
}

// 统一水色：浅青 → 蓝青 → 深青蓝（8 模式共用，对应参考 t345 锚点 #87aeb6 / #4d8395 / #4a7178）
const vec3 CW_SHALLOW = vec3(0.545, 0.74, 0.76);
const vec3 CW_MID = vec3(0.30, 0.545, 0.635);
const vec3 CW_DEEP = vec3(0.265, 0.45, 0.50);

vec3 cw_water_ramp(float depth) {
	float dt = smoothstep(0.04, 0.84, depth);
	vec3 c = mix(CW_SHALLOW, CW_MID, smoothstep(0.0, 0.5, dt));
	return mix(c, CW_DEEP, smoothstep(0.45, 1.0, dt));
}
