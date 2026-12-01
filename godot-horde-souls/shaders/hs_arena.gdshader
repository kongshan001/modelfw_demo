shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;

// 灰潮竞技场地面（P0-2 值结构版）：单 DrawCall 的世界坐标石板 + 三尺度细节。
// 调色板（美术 brief §1）：基色 #1c2628 / 石板 #232f32 / 裂缝 #0e1517 /
// 冷高光 #3a4a4d / 苔 #2b4a40；苔覆盖率 ≤8%，北向石板边 1–2px 冷高光。
// GL Compatibility 下不使用方向光，亮度全部在片元里烘焙。

uniform vec3 stone_base : source_color = vec3(0.125, 0.165, 0.176);
uniform vec3 stone_slab : source_color = vec3(0.161, 0.212, 0.224);
uniform vec3 crack_col : source_color = vec3(0.055, 0.082, 0.090);
uniform vec3 cold_edge : source_color = vec3(0.270, 0.350, 0.365);
uniform vec3 moss_col : source_color = vec3(0.169, 0.290, 0.251);
uniform vec3 ember : source_color = vec3(0.72, 0.38, 0.14);
uniform vec3 teal_ring : source_color = vec3(0.31, 0.87, 0.76);
uniform vec3 bone_ring : source_color = vec3(0.91, 0.89, 0.82);
uniform vec3 warm_pool : source_color = vec3(1.0, 0.62, 0.28);
uniform float arena_radius = 22.0;
uniform float wetness = 0.26;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	float d = length(p);
	float t = TIME;

	// --- 尺度 1：2–4m 大石板（旋转 45° 的网格） ---
	vec2 g = p * 0.36 + vec2(0.31, 0.17);
	vec2 gf = abs(fract(g) - 0.5);
	float grout = smoothstep(0.462, 0.5, max(gf.x, gf.y));
	float slab_id = hash21(floor(g));
	vec3 slab = mix(stone_base, stone_slab, 0.45 + 0.4 * slab_id);
	// 北向石板边 1–2px 冷高光（g.y 的上缘）
	float north = smoothstep(0.425, 0.487, gf.y) * (fract(g.y) < 0.5 ? 1.0 : 0.25);
	float east = smoothstep(0.44, 0.497, gf.x) * 0.45;
	slab = mix(slab, cold_edge, north * 0.48 + east * 0.24);
	slab = mix(slab, crack_col, grout * 0.78);

	// --- 尺度 2：20–40cm 裂缝（细、稀疏、有方向） ---
	vec2 c = p * 2.9 + vec2(vnoise(p * 0.7) * 1.4, vnoise(p * 0.6 + 7.0) * 1.4);
	float crack_a = 1.0 - smoothstep(0.0, 0.035, abs(fract(c.x + sin(c.y * 0.35) * 0.35) - 0.5));
	float crack_b = 1.0 - smoothstep(0.0, 0.028, abs(fract(c.y * 0.73 + 0.2) - 0.5));
	float crack = max(crack_a * step(0.68, hash21(floor(c * 0.5))), crack_b * step(0.86, hash21(floor(c * 0.5) + 3.1)));
	slab = mix(slab, crack_col, crack * 0.55);

	// --- 尺度 3：5–10cm 噪点 / 磨损 ---
	float n = vnoise(p * 13.0);
	slab = mix(slab, slab * 0.82, smoothstep(0.55, 0.95, n) * 0.35);
	float chip = step(0.93, hash21(floor(p * 9.0)));
	slab = mix(slab, stone_slab * 1.06, chip * 0.18);

	// --- 苔 / 湿痕：覆盖 ≤8% ---
	float moss_mask = smoothstep(0.58, 0.86, vnoise(p * 0.17 + 4.0) * 0.65 + vnoise(p * 0.55) * 0.35);
	moss_mask *= step(0.55, hash21(floor(p * 0.6)));
	moss_mask *= 1.0 - smoothstep(13.5, 18.0, d);
	slab = mix(slab, moss_col, moss_mask * 0.42);

	// 湿反射：低频冷光，不依赖引擎光照
	float wet = smoothstep(0.58, 0.9, vnoise(p * 0.75 + 9.0));
	slab = mix(slab, cold_edge * 1.08, wet * wetness * 0.45);

	// 四座火盆的暖光池回弹（P0-2：#ffb45a 光池的地面承接，2 主光之外的局部光）
	vec2 braziers[4];
	braziers[0] = vec2(-8.5, 8.5);
	braziers[1] = vec2(8.5, 8.5);
	braziers[2] = vec2(-8.5, -8.5);
	braziers[3] = vec2(8.5, -8.5);
	vec3 warm = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		float bd = length(p - braziers[i]);
		warm += warm_pool * smoothstep(5.5, 0.6, bd) * 0.16;
	}
	slab += warm * (0.82 + 0.18 * sin(t * 2.3));

	// 中央月照微亮：给中景石板一点中间调，避免整体压成黑
	float moonlit = smoothstep(18.0, 4.0, d);
	slab += cold_edge * moonlit * 0.10;

	// --- 仪式环（中央 / Boss）：P0-2 值结构里最大的一块“发光 accent” ---
	float ring_a = 1.0 - smoothstep(0.0, 0.22, abs(d - 13.4));
	float ring_b = 1.0 - smoothstep(0.0, 0.16, abs(d - 6.6));
	float ring = max(ring_a, ring_b);
	float ring_core = 1.0 - smoothstep(0.0, 0.085, abs(d - 13.4)) + (1.0 - smoothstep(0.0, 0.065, abs(d - 6.6)));
	slab += teal_ring * ring * (0.34 + 0.06 * sin(t * 0.9));
	slab += bone_ring * clamp(ring_core, 0.0, 1.0) * 0.62;
	slab += ember * ring * 0.10;

	// 边缘沉暗（与暗角/雾衔接）
	float edge = 1.0 - smoothstep(arena_radius - 7.0, arena_radius + 1.0, d);
	slab *= 0.36 + 0.64 * edge;

	ALBEDO = slab;
}
