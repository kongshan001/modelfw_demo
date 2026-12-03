shader_type canvas_item;
render_mode unshaded, blend_disabled;

// 中层/上层雾密度仿真（T-20261202-002，256² HDR-2D RGBA16F，与主仿真同步 60/30Hz）：
//   B = 中层密度（默认 1.9–3.5m），A = 上层密度（默认 3.5–5.2m）。
// 两层独立基准噪声尺度/漂移/密度比例；速度场读取主仿真的上一帧纹理：
//   中层 0.82×主流 + 0.22×风，上层 0.55×主流 + 0.12×风（层间有滞后/视差）。
// 交互按层衰减：车身排除与尾流带只留软阴影（中层 0.55、上层 0.18 权重），
// 底层驱散最多、上层最少；密度不足部分由各层自己的基准回弹/扩散填回。
// T-20261202-003：两层各自叠加独立相位/尺度的 curl 扰动与密度微闪；
//   RG 改为调试通道：R = 近地密度 EMA（0.35s），G = 近地密度时间差分（×6 居中）。

uniform sampler2D u_prev : filter_linear, repeat_disable;
uniform sampler2D u_vel_tex : filter_linear, repeat_disable;
uniform bool u_seed = false;
uniform float u_dt = 0.016;
uniform float u_time = 0.0;
uniform vec2 u_world_origin = vec2(-36.0, -36.0);
uniform float u_world_size = 72.0;
uniform float u_noise_scale = 0.9;
uniform float u_wind_strength = 0.35;
uniform vec2 u_wind = vec2(0.62, 0.18);
uniform float u_relax = 0.30;
uniform float u_mid_density = 0.70;   // 中层相对基准密度（参数台“中层密度”）
uniform float u_top_density = 0.28;   // 上层相对基准密度（参数台“上层密度”）
uniform float u_mid_interact = 0.55;  // 中层交互权重 → 底层交互的 55%
uniform float u_top_interact = 0.18;  // 上层交互权重 → 底层交互的 18%
uniform float u_layer_noise = 1.0;    // 分层噪声尺度倍率
uniform float u_disperse = 1.0;       // 与底层一致的速度驱散档位
// T-20261202-003 逐层随机扰动：独立相位/尺度/幅度（见 TECH §3.6）。
uniform float u_perturb = 1.0;        // 扰动强度（0–2）
uniform float u_perturb_scale = 1.0;  // 空间尺度倍率
uniform float u_perturb_freq = 1.0;   // 时间频率倍率
uniform float u_perturb_time = 0.0;   // 扰动时钟（暂停时冻结）
uniform float u_perturb_seed = 20261202.0;
uniform float u_layer_perturb = 1.0;  // 逐层扰动权重（0–1.5）
uniform vec4 u_movers[8];
uniform vec4 u_mover_vel[8];
uniform int u_mover_count = 0;

const float VMAX = 4.0;
const float EDGE = 0.0025;

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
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

float fbm2(vec2 p) {
	float v = 0.0;
	float amp = 0.6;
	for (int i = 0; i < 2; i++) {
		v += vnoise(p) * amp;
		p = p * 2.03 + vec2(11.7, 7.3);
		amp *= 0.5;
	}
	return v;
}

float fbm3(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 3; i++) {
		v += vnoise(p) * amp;
		p = p * 2.03 + vec2(11.7, 7.3);
		amp *= 0.5;
	}
	return v;
}

float fbm4(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		v += vnoise(p) * amp;
		p = p * 2.03 + vec2(11.7, 7.3);
		amp *= 0.5;
	}
	return v;
}

vec2 decode_vel(vec2 rg) {
	return (rg - 0.5) * (2.0 * VMAX);
}

// T-20261203-002 / brief P0-2：大尺度覆盖 mask。
// 与 fog_sim.gdshader 的函数逐字一致（近地/中层/上层共用同一覆盖，层间不错位）。
// T-20261203-005（M）：0.12/1.30 + macro×1.80 → 软过渡薄厚渐变。
// T-20261203-007：两 octave 覆盖团（5.2m 权重 0.15）+ 0.22/2.10（与近地同步，T-map 覆盖率重标）。
// T-20261203-007（M 续跑）：与近地同步 —— 尺度 0.095（≈10.5m）、漂移 0.16/0.11、warp 0.20/0.16。
float coverage_mask(vec2 world, float t) {
	vec2 q = world * 0.095 + vec2(t * 0.016, -t * 0.011);
	vec2 wq = q * 0.85 + vec2(1.7, 9.2);
	vec2 warp = vec2(vnoise(wq + vec2(t * 0.20, 0.0)),
			vnoise(wq + vec2(0.0, t * 0.16))) - 0.5;
	// T-20261203-007：覆盖团改为单 octave（10.5m）+ warp 形变 —— 去掉 fbm3 的 5.2m 第二
	// octave（参考口径 90px 峰的主要来源之一），让 10–12m 主团在演化场中占优；
	// 高低端 0.54/1.85 维持 T-map 浓雾区 ≥10%、清区 ≤35%。
	float macro = vnoise(q + warp * 0.55 + vec2(3.1, -1.7)) * 0.85
			+ vnoise((q + warp * 0.55) * 2.03 + vec2(11.7, 7.3)) * 0.15;
	return mix(0.22, 2.10, smoothstep(0.15, 0.70, macro));
}

// 中层基准：噪声尺度 0.72×底层、漂移 0.40×、独立相位；乘中层密度比例与覆盖 mask。
float base_mid(vec2 uv) {
	vec2 world = uv * u_world_size + u_world_origin;
	vec2 drift = u_wind * u_time * 0.40;
	vec2 q = world * u_noise_scale * 0.078 * (0.72 * u_layer_noise) + drift * 0.06
			+ vec2(-4.3, 6.1);
	float macro = fbm3(q);
	float micro = fbm3(q * 2.0 + vec2(5.7, -2.9));
	float n = macro * 0.66 + micro * 0.34;
	float cover = smoothstep(0.38, 0.62, n);
	return clamp((0.40 + cover * 0.60) * coverage_mask(world, u_perturb_time), 0.0, 1.0)
			* u_mid_density;
}

// 上层基准：更粗的团块（0.52×尺度）、更慢的漂移（0.28×）、独立相位；乘上层密度比例与覆盖 mask。
float base_top(vec2 uv) {
	vec2 world = uv * u_world_size + u_world_origin;
	vec2 drift = u_wind * u_time * 0.28;
	vec2 q = world * u_noise_scale * 0.078 * (0.52 * u_layer_noise) + drift * 0.06
			+ vec2(8.9, -3.4);
	float macro = fbm3(q + vec2(1.3, 8.2));
	float micro = fbm3(q * 2.2 + vec2(-6.4, 2.7));
	float n = macro * 0.72 + micro * 0.28;
	float cover = smoothstep(0.38, 0.64, n);
	return clamp((0.40 + cover * 0.60) * coverage_mask(world, u_perturb_time), 0.0, 1.0)
			* u_top_density;
}

// 逐层独立相位的扰动速度（m/s）：curl 噪声；中层 0.75 尺度、上层 0.52 尺度。
// T-20261203-002：时间 0.20/0.16→0.030/0.024（世界 0.4 m/s 慢漂），与底层“大而慢的原地翻涌”一致。
vec2 perturb_vel(vec2 uv, float seed_off, float scale_mul) {
	vec2 world = uv * u_world_size + u_world_origin;
	vec2 q = world * (0.10 * u_perturb_scale * scale_mul)
			+ vec2(u_perturb_time * 0.030, -u_perturb_time * 0.024) * u_perturb_freq
			+ vec2(seed_off * 9.1, seed_off * 5.7);
	float e = 0.35;
	float p0 = fbm2(q);
	float px = fbm2(q + vec2(e, 0.0));
	float py = fbm2(q + vec2(0.0, e));
	return vec2(py - p0, -(px - p0)) / e * 0.8;
}

void fragment() {
	vec2 uv = UV;
	vec4 prev = texture(u_prev, uv);
	vec2 vel = decode_vel(texture(u_vel_tex, uv).rg);
	if (u_seed) {
		vel = vec2(0.0);
	}
	float texel_uv = 1.0 / 256.0;
	vec2 tuv = vec2(texel_uv, 0.0);

	// 中层：0.82×主流 + 0.22×风；上层：0.55×主流 + 0.12×风。
	// T-20261202-003：各层叠加独立相位/尺度的 curl 扰动速度（冰层滞后与自身翻涌）。
	float seed_m = u_perturb_seed * 0.37 + 11.0;
	float seed_t = u_perturb_seed * 0.71 + 37.0;
	vec2 pv_mid = perturb_vel(uv, seed_m, 0.75)
			* (u_perturb * u_layer_perturb * 1.10);
	vec2 pv_top = perturb_vel(uv, seed_t, 0.52)
			* (u_perturb * u_layer_perturb * 0.80);
	vec2 flow_mid = vel * 0.82 + u_wind * u_wind_strength * 0.22 + pv_mid;
	vec2 flow_top = vel * 0.55 + u_wind * u_wind_strength * 0.12 + pv_top;
	vec2 back_mid = clamp(uv - flow_mid * u_dt / u_world_size,
			vec2(EDGE), vec2(1.0 - EDGE));
	vec2 back_top = clamp(uv - flow_top * u_dt / u_world_size,
			vec2(EDGE), vec2(1.0 - EDGE));
	float mid = texture(u_prev, back_mid).b;
	float top = texture(u_prev, back_top).a;
	vec4 ml = texture(u_prev, clamp(back_mid - tuv.xy, vec2(EDGE), vec2(1.0 - EDGE)));
	vec4 mr = texture(u_prev, clamp(back_mid + tuv.xy, vec2(EDGE), vec2(1.0 - EDGE)));
	vec4 md = texture(u_prev, clamp(back_mid - tuv.yx, vec2(EDGE), vec2(1.0 - EDGE)));
	vec4 mu = texture(u_prev, clamp(back_mid + tuv.yx, vec2(EDGE), vec2(1.0 - EDGE)));
	vec4 tl = texture(u_prev, clamp(back_top - tuv.xy, vec2(EDGE), vec2(1.0 - EDGE)));
	vec4 tr = texture(u_prev, clamp(back_top + tuv.xy, vec2(EDGE), vec2(1.0 - EDGE)));
	vec4 td = texture(u_prev, clamp(back_top - tuv.yx, vec2(EDGE), vec2(1.0 - EDGE)));
	vec4 tu = texture(u_prev, clamp(back_top + tuv.yx, vec2(EDGE), vec2(1.0 - EDGE)));

	// 层内扩散 + 各自基准回弹（上层更慢）。
	float mid_avg = (ml.b + mr.b + md.b + mu.b) * 0.25;
	float top_avg = (tl.a + tr.a + td.a + tu.a) * 0.25;
	mid = mix(mid, mid_avg, clamp(0.30 * u_dt, 0.0, 0.20));
	top = mix(top, top_avg, clamp(0.24 * u_dt, 0.0, 0.20));
	float bm = base_mid(uv);
	float bt = base_top(uv);
	// 逐层密度微闪（独立相位/幅度，≤±2%/1.5%）。
	if (u_perturb > 0.001) {
		vec2 world = uv * u_world_size + u_world_origin;
		float fm = vnoise(world * (0.70 * u_perturb_scale)
				+ vec2(u_perturb_time * 0.45, -u_perturb_time * 0.35)
				+ vec2(seed_m * 0.23, 3.1));
		float ft = vnoise(world * (0.55 * u_perturb_scale)
				+ vec2(-u_perturb_time * 0.30, u_perturb_time * 0.38)
				+ vec2(seed_t * 0.19, 7.7));
		// T-20261203-002：层内密度调制尺度 0.09→0.05、时间 0.30/0.23→0.025/0.019；
		// 微闪 0.070/0.050→0.035/0.025（与底层同步降高频）。
		vec2 dq = world * (0.05 * u_perturb_scale)
				+ vec2(u_perturb_time * 0.025, -u_perturb_time * 0.019) * u_perturb_freq;
		float dm = (fbm2(dq + vec2(seed_m * 0.17, 2.3)) - 0.45) * 2.0;
		float dt2 = (fbm2(dq * 2.1 + vec2(-seed_t * 0.13, 6.7)) - 0.45) * 2.0;
		bm = clamp(bm * (1.0 + u_perturb * u_layer_perturb * (0.16 * dm
				+ 0.035 * (fm - 0.5))), 0.0, 1.0);
		bt = clamp(bt * (1.0 + u_perturb * u_layer_perturb * (0.13 * dt2
				+ 0.025 * (ft - 0.5))), 0.0, 1.0);
	}
	mid = mix(mid, bm, clamp(u_relax * 0.75 * u_dt, 0.0, 1.0));
	top = mix(top, bt, clamp(u_relax * 0.55 * u_dt, 0.0, 1.0));

	// 交互软阴影：复用底层“固体排除 + 动态压力 + 尾流带”源，按层权重衰减。
	float clear = 0.0;
	float pressure = 0.0;
	float wake = 0.0;
	for (int i = 0; i < 8; i++) {
		if (i >= u_mover_count) {
			break;
		}
		vec2 d = (uv - u_movers[i].xy) * u_world_size;
		float dist = length(d);
		float radius = max(u_movers[i].z * u_world_size, 0.05);
		float f_body = 1.0 - smoothstep(0.0, radius, dist);
		float w = clamp(u_movers[i].w, 0.0, 1.4);
		vec2 mv = u_mover_vel[i].xy;
		float mspd = length(mv);
		clear = max(clear, f_body * max(w, 0.8) * 2.2);
		float speed01 = clamp(mspd / 8.0, 0.0, 1.0);
		float press_mask = 1.0 - smoothstep(radius * 0.98, radius * 1.32, dist);
		pressure = max(pressure, press_mask * w * speed01);
		if (mspd > 0.4) {
			vec2 un = mv / mspd;
			vec2 side = vec2(-un.y, un.x);
			vec2 rel = (uv - u_movers[i].xy) * u_world_size;
			float along = -dot(rel, un);
			float lateral = abs(dot(rel, side));
			float wlen = clamp(mspd * 3.0, 4.0, 22.0);
			float low_boost = 1.0 + 0.30 * (1.0 - smoothstep(0.0, 3.0, mspd));
			float band = (1.0 - smoothstep(radius * 0.45, radius * 0.95, lateral))
					* smoothstep(radius * 0.30, radius * 0.65, along)
					* (1.0 - smoothstep(wlen * 0.70, wlen, along));
			wake = max(wake, band * clamp(mspd / 5.0, 0.0, 1.0) * w
					* (1.0 + 0.55 * u_disperse) * low_boost);
		}
	}
	float clear_n = 1.0 - exp(-clear * 0.9);
	float keep0 = clamp(1.0 - 0.72 * clear_n - 0.24 * u_disperse * pressure, 0.08, 1.0);
	mid = min(mid, bm * mix(1.0, keep0, u_mid_interact));
	top = min(top, bt * mix(1.0, keep0, u_top_interact));
	wake = clamp(wake, 0.0, 1.0);
	// T-20261203-005（M）：与近地 0.16 亏损同步；中/上层只留软阴影（0.42→0.30）。
	mid = min(mid, bm * (1.0 - 0.30 * u_mid_interact * wake));
	top = min(top, bt * (1.0 - 0.30 * u_top_interact * wake));

	// 调试通道（T-20261202-003）：R = 近地密度 EMA（0.35s），
	// G = 近地密度时间差分（×6 居中 0.5），供合成视图 9「时差」使用。
	float near_now = texture(u_vel_tex, uv).b;
	float ema_prev = prev.r;
	float near_diff = near_now - ema_prev;
	float ema_now = mix(ema_prev, near_now, clamp(u_dt / 0.35, 0.0, 1.0));
	if (u_seed) {
		mid = bm;
		top = bt;
		ema_now = near_now;
		near_diff = 0.0;
	}
	COLOR = vec4(clamp(ema_now, 0.0, 1.0),
			clamp(0.5 + near_diff * 6.0, 0.0, 1.0),
			clamp(mid, 0.0, 1.0), clamp(top, 0.0, 1.0));
}
