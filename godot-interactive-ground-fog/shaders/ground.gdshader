shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

// 原创程序化堆场地面（M 档，T-20261203-004）：混凝土场坪 + 沥青环路 + 草地条
// + 西侧装卸带/南侧通道/大门引道三条服务道路 + 碎石/泥土 + 井盖/排水沟/水洼。
// 全部世界坐标生成，无贴图、无 UV 接缝。
// T-20261203-001 暗调色板：沥青 #46514F / 草地 #3E5747 / 混凝土 #5A6462 / 划线 #C9D2CC。
// 性能：大/中尺度噪声只算一次并跨材质复用（P95 门禁 33.3ms，Intel HD 6000）。

uniform vec3 concrete : source_color = vec3(0.353, 0.392, 0.384);      // #5A6462 L*41
uniform vec3 concrete_dark : source_color = vec3(0.290, 0.333, 0.325); // #4A5553
uniform vec3 asphalt : source_color = vec3(0.275, 0.318, 0.310);       // #46514F L*33.5
uniform vec3 grass : source_color = vec3(0.243, 0.341, 0.278);         // #3E5747 L*34.6
uniform vec3 paint : source_color = vec3(0.788, 0.824, 0.800);         // #C9D2CC
uniform vec3 safety : source_color = vec3(0.70, 0.55, 0.28);           // 低饱和琥珀安全线
uniform vec3 dirt : source_color = vec3(0.357, 0.353, 0.302);          // 碎石/泥 L*38
uniform vec2 apron_center = vec2(0.0, 2.0);
uniform vec2 apron_half = vec2(20.0, 14.0);
uniform float ring_width = 2.8;   // 场坪外沥青环路宽度（m），再往外为草地
// 物体接触影烘焙图（world_builder 生成 512² R8，90×90m）：乘算暗化，中心 0.55–0.70。
uniform sampler2D u_shadow_tex : filter_linear, repeat_disable, hint_default_white;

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

float fbm3(vec2 p) {
	float v = 0.0;
	float amp = 0.55;
	for (int i = 0; i < 3; i++) {
		v += vnoise(p) * amp;
		p = p * 2.07 + vec2(4.3, 7.9);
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

float rect_mask(vec2 p, vec2 half_extent, float soft) {
	vec2 d = abs(p) - half_extent;
	return 1.0 - smoothstep(-soft, soft, max(d.x, d.y));
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = v_world.xz;
	vec2 ap = p - apron_center;

	// ---- 共用三尺度噪声（每像素只算一次，跨材质复用） ----
	float n_big = fbm(p * 0.11 + vec2(4.1, 8.7));      // 大尺度斑块（~10–30m）
	float n_mid = fbm3(p * 0.46 + vec2(-2.2, 6.4));     // 中尺度（~2m）
	float n_edge = vnoise(p * 0.19 + vec2(3.7, 1.2));   // 边界抖动（~5m）
	float n_fine = vnoise(p * 3.1);                     // 细节
	float n_micro = vnoise(p * 7.0);                    // 草/沥青细粒
	float gravel = hash21(floor(p * 14.0));             // 骨料

	// ---- 材质分区（边界用噪声扰动，避免直线） ----
	vec2 d = abs(ap) - apron_half;
	float outside = max(d.x, d.y);
	float out_w = outside + (n_edge - 0.5) * 1.4;
	float on_apron = 1.0 - smoothstep(-0.12, 0.12, out_w);

	// 北侧草带（场坪边缘到北仓库前） + 南/东/西环路外草缘。
	float north_j = (n_edge - 0.5) * 0.9;
	float north_band = (1.0 - smoothstep(-13.1, -12.45, p.y + north_j))
			* smoothstep(-19.95, -19.25, p.y + north_j)
			* (1.0 - smoothstep(24.3, 25.1, abs(p.x)));
	float ring_grass = smoothstep(ring_width - 0.22, ring_width + 0.22, out_w);
	float grass_mask = max(north_band, ring_grass);
	grass_mask *= 1.0 - smoothstep(26.2, 27.2, max(abs(p.x), abs(p.y)));

	// ---- 服务道路（M 档）：西装卸带 / 南通道 / 大门引道 ----
	float lane_j = (n_edge - 0.5) * 0.28;
	float lane_w = (1.0 - smoothstep(-16.32, -15.92, p.x + lane_j))
			* smoothstep(-12.1, -11.9, p.y) * (1.0 - smoothstep(15.9, 16.15, p.y));
	float lane_s = smoothstep(13.12, 13.42, p.y + lane_j) * (1.0 - smoothstep(15.9, 16.15, p.y));
	float lane_g = (1.0 - smoothstep(2.86, 3.12, abs(p.x + lane_j)))
			* smoothstep(13.0, 13.3, p.y) * (1.0 - smoothstep(18.55, 18.8, p.y));
	float lane = max(max(lane_w, lane_s), lane_g);

	// ---- 混凝土场坪：4m 板缝 + 12m 伸缩缝 + 板幅色差 + 修补斑 + 轮迹 + 三级纹理 ----
	vec2 tile = abs(fract(ap / 4.0) - 0.5);
	float seam = 1.0 - smoothstep(0.465, 0.5, max(tile.x, tile.y));
	vec3 conc = mix(concrete_dark, concrete, n_big * 0.85 + 0.15);
	conc *= 0.92 + 0.16 * n_mid;
	conc *= 0.90 + 0.14 * n_fine;
	conc *= 1.0 - seam * 0.28;
	float slab = hash21(floor(ap / 4.0) + vec2(17.0, 9.0));
	conc *= 0.93 + 0.14 * slab;
	float jx = abs(fract(ap.x / 12.0 + 0.5) - 0.5) * 12.0;
	float jy = abs(fract(ap.y / 12.0 + 0.5) - 0.5) * 12.0;
	float joint = 1.0 - smoothstep(0.035, 0.075, min(jx, jy));
	conc *= 1.0 - joint * 0.18;
	float stain = smoothstep(0.60, 0.88, n_big * 0.85 + n_mid * 0.30);
	conc = mix(conc, conc * 0.70, stain * 0.70);
	float patch = smoothstep(0.56, 0.84, n_mid + 0.18 * n_big);
	conc = mix(conc, conc * 0.80, patch * 0.70);
	float wear_a = 1.0 - smoothstep(1.0, 2.6, abs(ap.y - 5.2));
	float wear_b = 1.0 - smoothstep(1.0, 2.6, abs(ap.y + 1.8));
	conc *= 1.0 - wear_a * 0.09 - wear_b * 0.07;

	// ---- 沥青环路：骨料 + 大尺度斑驳 + 湿痕 ----
	vec3 asph = asphalt * (0.86 + 0.28 * gravel);
	asph *= 0.86 + 0.24 * n_big;
	asph *= 0.94 + 0.10 * n_micro;
	asph = mix(asph, asphalt * 0.60, stain * 0.50);
	// 服务道路：补丁更细、轮迹磨亮（与环路区分）。
	vec3 lane_asph = asphalt * (0.90 + 0.24 * gravel);
	lane_asph *= 0.90 + 0.18 * n_mid;
	lane_asph *= 0.96 + 0.08 * n_fine;
	lane_asph = mix(lane_asph, asphalt * 0.72, patch * 0.45);
	float lane_wear = (1.0 - smoothstep(0.35, 1.15, abs(p.x + 0.0))) * lane_g
			+ (1.0 - smoothstep(0.5, 1.4, abs(p.y - 14.7))) * lane_s;
	lane_asph *= 1.0 - lane_wear * 0.06;

	// ---- 碎石/泥土（装卸带、北缘集装箱下、办公室周边） ----
	vec3 dirt_col = mix(dirt * 0.86, dirt * 1.14, gravel) * (0.92 + 0.16 * n_mid);
	float dirt_w = 1.0 - smoothstep(0.55, 1.0, length(vec2((p.x + 18.5) / 2.35, (p.y - 0.5) / 10.8))
			+ (n_mid - 0.5) * 0.22);
	float dirt_n = smoothstep(-12.0, -11.86, p.y) * (1.0 - smoothstep(-10.55, -10.3, p.y))
			* (1.0 - smoothstep(19.7, 19.95, abs(p.x)));
	dirt_n *= smoothstep(0.35, 0.75, n_mid + 0.35);
	float dirt_mask = max(dirt_w, dirt_n) * (1.0 - grass_mask);

	// ---- 草地：大斑块 + 修剪条纹 + 草簇 + 细噪 ----
	float mow = 0.5 + 0.5 * sin(p.y * 0.85 + (n_big - 0.5) * 2.4);
	vec3 gr = mix(grass * 0.80, grass * 1.10, n_big);
	gr *= 0.90 + 0.18 * n_mid;
	gr *= 0.96 + 0.08 * mow;
	gr *= 0.93 + 0.12 * n_micro;

	// ---- 合成 ----
	vec3 col = mix(asph, conc, on_apron);
	col = mix(col, gr, grass_mask);
	col = mix(col, lane_asph, lane * (1.0 - grass_mask));
	col = mix(col, dirt_col, dirt_mask * 0.85);

	// 草缘/环路外缘的混凝土路缘（细带，强化材质边界）。
	float curb_ring = 1.0 - smoothstep(0.07, 0.18, abs(out_w - ring_width + 0.08));
	col = mix(col, concrete_dark * 0.92, curb_ring * 0.75 * (1.0 - on_apron));

	// 场边双白线 + 停车位 + 中央琥珀安全虚线（服务道路上不画白色车位线）。
	float border = rect_border(ap, apron_half - vec2(0.6), 0.10);
	float border2 = rect_border(ap, apron_half - vec2(1.0), 0.05);
	col = mix(col, paint, (border * 0.55 + border2 * 0.30) * on_apron * (1.0 - lane * 0.9));

	float bay_x = abs(fract((ap.x + 1.6) / 3.2 + 0.5) - 0.5) * 3.2;
	float bays = (1.0 - smoothstep(0.06, 0.10, bay_x))
			* step(abs(ap.y - 7.6), 3.3) * (1.0 - smoothstep(0.0, 0.06, out_w));
	bays *= 1.0 - smoothstep(0.045, 0.105, abs(ap.y - 7.6) - 3.3);
	float head_line = line_mask(ap.y, 10.9, 0.055) * (1.0 - smoothstep(0.0, 0.06, out_w));
	col = mix(col, paint, (bays + head_line) * 0.34 * on_apron * (1.0 - lane));

	float dash = step(0.5, fract(p.y / 4.0));
	float safety_line = line_mask(p.x, 0.0, 0.07) * dash
			* step(-9.0, p.y) * (1.0 - smoothstep(18.4, 18.65, p.y));
	col = mix(col, safety, safety_line * 0.55);

	// 环路外侧虚线（弱对比，指示环路边界）。
	float ring_dash = step(0.5, fract((p.x + p.y) / 3.0));
	float ring_line = (1.0 - smoothstep(0.05, 0.09, abs(out_w - ring_width + 0.48)))
			* ring_dash * (1.0 - on_apron) * (1.0 - grass_mask);
	col = mix(col, paint, ring_line * 0.32);

	// 服务道路边线（白，磨损感）+ 大门引道斑马线 + 西侧禁停斜纹。
	float lane_edge_w = line_mask(p.x, -16.05, 0.055)
			* smoothstep(-11.9, -11.7, p.y) * (1.0 - smoothstep(15.85, 16.05, p.y));
	float lane_edge_s = line_mask(p.y, 13.28, 0.055)
			* smoothstep(3.05, 3.2, abs(p.x)) * (1.0 - smoothstep(19.8, 19.95, abs(p.x)));
	float lane_edge_g = line_mask(abs(p.x), 2.95, 0.05)
			* smoothstep(13.2, 13.35, p.y) * (1.0 - smoothstep(18.5, 18.7, p.y));
	float edge_wear = 0.72 + 0.28 * n_micro;
	float lane_edges = max(max(lane_edge_w, lane_edge_s), lane_edge_g);
	col = mix(col, paint, lane_edges * 0.34 * edge_wear);

	float bar = 1.0 - smoothstep(0.17, 0.23, abs(fract((p.x + 2.76) / 0.92) - 0.5) * 0.92);
	float crosswalk = bar * smoothstep(16.7, 16.9, p.y) * (1.0 - smoothstep(18.2, 18.4, p.y))
			* (1.0 - smoothstep(2.8, 3.0, abs(p.x)));
	col = mix(col, paint, crosswalk * 0.42);

	float hatch_rect = rect_mask(p - vec2(-7.0, 14.55), vec2(2.5, 1.25), 0.18);
	float hatch_stripe = smoothstep(0.42, 0.46, fract((p.x + p.y) / 1.35))
			* (1.0 - smoothstep(0.90, 0.94, fract((p.x + p.y) / 1.35)));
	col = mix(col, safety * 0.9, hatch_rect * hatch_stripe * 0.30);

	// 办公室混凝土垫层（南缘）。
	float office_pad = rect_mask(p - vec2(14.0, 17.6), vec2(1.9, 1.55), 0.12);
	col = mix(col, concrete * (0.94 + 0.08 * n_fine), office_pad * 0.85);

	// 井盖（两处）+ 装卸带排水沟。
	vec2 mh1 = p - vec2(5.4, 4.2);
	vec2 mh2 = p - vec2(-7.6, 9.6);
	float md1 = length(mh1);
	float md2 = length(mh2);
	float mh = (1.0 - smoothstep(0.33, 0.37, md1)) + (1.0 - smoothstep(0.33, 0.37, md2));
	float mh_rim = (smoothstep(0.28, 0.30, md1) * (1.0 - smoothstep(0.34, 0.36, md1))
			+ smoothstep(0.28, 0.30, md2) * (1.0 - smoothstep(0.34, 0.36, md2)));
	col = mix(col, vec3(0.115, 0.135, 0.130), clamp(mh, 0.0, 1.0) * 0.92);
	col = mix(col, vec3(0.30, 0.32, 0.31), clamp(mh_rim, 0.0, 1.0) * 0.45);
	vec2 gq = abs(p - vec2(-16.9, 2.2)) - vec2(0.34, 0.50);
	float grate = 1.0 - smoothstep(0.0, 0.05, max(gq.x, gq.y));
	float slats = step(0.5, fract((p.y - 1.7) / 0.16));
	col = mix(col, vec3(0.10, 0.12, 0.115), grate * 0.90);
	col = mix(col, vec3(0.27, 0.29, 0.28), grate * slats * 0.45);

	// 水洼/湿痕（服务道路与环路边缘）：压暗 + 降粗糙度。
	float pud = 1.0 - smoothstep(0.45, 1.0, length(vec2((p.x + 17.7) / 1.45, (p.y - 6.0) / 0.85)));
	pud = max(pud, 1.0 - smoothstep(0.45, 1.0, length(vec2((p.x - 0.7) / 2.0, (p.y - 15.0) / 0.72))));
	pud *= 0.55 + 0.45 * n_fine;
	col = mix(col, col * 0.68, pud * 0.85);

	// 场坪边缘建筑落影近似（只压场坪，不压草）。
	float edge_shade = 1.0 - smoothstep(apron_half.y - 4.0, apron_half.y - 0.2, abs(ap.y)) * 0.10;
	col *= mix(1.0, edge_shade, on_apron);

	// 极弱太阳方向渐变，打破整片平涂（不替代雾/光照）。
	vec2 sun2 = normalize(vec2(-0.42, 0.80));
	float sun_tint = clamp(dot(p, sun2) / 50.0 * 0.5 + 0.5, 0.0, 1.0);
	col *= 0.97 + 0.06 * sun_tint;

	// 物体接触影（烘焙 AO）：地面 albedo 乘算暗化，对应 brief α 0.30–0.45。
	vec2 suv = clamp((p + vec2(45.0)) / 90.0, vec2(0.0), vec2(1.0));
	col *= texture(u_shadow_tex, suv).r;

	ALBEDO = col;
	float rough = mix(mix(0.94, 0.86, stain), 0.98, grass_mask);
	rough = mix(rough, 0.92, lane);
	rough = mix(rough, 0.97, dirt_mask);
	rough = mix(rough, 0.42, pud * 0.8);
	ROUGHNESS = rough;
	SPECULAR = 0.35;
}
