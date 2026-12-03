shader_type canvas_item;
render_mode unshaded, blend_disabled;

// 2.5D 平流雾仿真（俯视 256×256，HDR-2D RGBA16F）：
//   RG = 流速（±VMAX=4 m/s 编码），B = 密度，A = 尾流卷吸年龄（0–1，缓慢衰减）。
// T-20261202-001 物理交互模型（见 docs/TECH.md §3.4）：
//   速度 = 风 + 密度梯度涡量 + curl 噪声 + 偶极势流动量源（车/机器人）+ 交替符号涡街 + 鼠标；
//   密度 = 半拉格朗日平流 + 连续性修正 + 扩散回填 + 基准回弹 + 固体排除边界；
//   车体不再直接“清薄”，低密度由排除边界产生并被动量场输运成尾流。

uniform sampler2D u_prev : filter_linear, repeat_disable;
uniform bool u_seed = false;
uniform float u_dt = 0.016;
uniform float u_time = 0.0;
uniform vec2 u_world_origin = vec2(-36.0, -36.0);
uniform float u_world_size = 72.0;

uniform float u_noise_scale = 0.9;
uniform float u_wind_strength = 0.35;
uniform vec2 u_wind = vec2(0.62, 0.18);
uniform float u_swirl_gain = 0.30;
uniform float u_vorticity_gain = 0.75;
uniform float u_damping = 0.982;
uniform float u_relax = 0.30;

uniform float u_push = 2.4;
uniform float u_drag = 1.4;
uniform float u_clear = 1.00;
uniform float u_momentum = 1.0;       // 动量强度（0–3）
uniform float u_turbulence = 0.45;    // curl 噪声强度（0–1.5）
uniform float u_diffuse = 0.45;       // 扩散回填（0–1.5 /s）
uniform float u_continuity = 0.60;    // 连续性修正增益
uniform float u_pile = 1.0;           // 车头/侧缘堆积增益
// T-20261203-005（M 档）：S 的 0.37 亏损在 1.65× levels 下把尾流放大到 −21 L*；
// M 的 tone 回调后按目标 −5…−8 重定标；T-20261203-007 续调 0.45→0.15（保留 ≥85%）；尾流暗度主要来自涡核 0.65→0.30，
// 冷影 0.08→0.04，目标 5.5–8.5m ROI −5…−8，形由 band/涡街维持。
uniform float u_wake_floor = 0.05;
uniform float u_disperse = 1.0;       // 速度驱散（0–2）：车下动态压力亏损 + 尾流强度
uniform float u_compress = 1.0;       // 边缘压缩带强度（0–2）
// T-20261202-003 随机扰动（见 TECH §3.6）：时变 curl 噪声 + 空间相干阵风 + 密度微闪。
uniform float u_perturb = 1.0;         // 扰动强度（0–2）；0 时完全关闭新增强迫
uniform float u_perturb_scale = 1.0;   // 空间尺度倍率（0.4–2.5）
uniform float u_perturb_freq = 1.0;    // 时间频率倍率（0–2）
uniform float u_gust = 1.0;            // 阵风强度（0–2）
uniform float u_perturb_time = 0.0;    // 扰动时钟（暂停时冻结）
uniform float u_perturb_seed = 20261202.0;  // 随机种子（相位偏移）
uniform vec4 u_movers[8];      // xy = uv, z = radius(uv), w = strength
uniform vec4 u_mover_vel[8];   // xy = world velocity m/s
uniform int u_mover_count = 0;
uniform vec4 u_vortices[18];   // xy = uv, z = signed strength, w = radius(uv)
uniform int u_vortex_count = 0;
uniform vec4 u_mouse = vec4(0.5, 0.5, 0.0, 0.0);  // xy = uv, z = strength, w = radius(uv)
uniform vec2 u_mouse_vel = vec2(0.0);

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

float hash11(float p) {
	return hash21(vec2(p, 17.31));
}

// 随机强迫（T-20261202-003）：域扭曲 curl 噪声（多不可约频率、无平铺）
// + 空间相干阵风（大尺度方向场、慢包络与 hash 定时的偶发脉冲）。
// 输出为加速度量级（m/s²），与风/旋涡项同一量纲；u_perturb=0 时外部不调用。
vec2 perturb_force(vec2 world, float t, float seed_off) {
	float sc = u_perturb_scale;
	// 两个不可约频率的漂移：避免任何单一循环周期。
	vec2 flow = vec2(t * 0.22, -t * 0.16) * u_perturb_freq;
	vec2 q = world * (0.075 * sc) + vec2(seed_off * 13.7, seed_off * 7.3) + flow;
	// 域扭曲让涡丝在演化中弯曲/分叉，而不是整体平移。
	vec2 wq = q * 0.62 + vec2(1.7, 9.2);
	vec2 warp = vec2(fbm2(wq + vec2(t * 0.08, 0.0)),
			fbm2(wq + vec2(-t * 0.06, 3.1))) - 0.5;
	float e = 0.30;
	vec2 qq = q + warp * 1.35;
	float p0 = fbm2(qq);
	float px = fbm2(qq + vec2(e, 0.0));
	float py = fbm2(qq + vec2(0.0, e));
	vec2 curl = vec2(py - p0, -(px - p0)) / e;

	// 空间相干阵风：方向/强度随时间变化，叠加偶发阵风脉冲（事件间隔由 hash 决定）。
	vec2 gq = world * (0.013 * (0.55 + 0.75 * sc))
			+ vec2(seed_off * 5.3, seed_off * 3.9) * 0.37
			+ vec2(t * 0.06, -t * 0.045);
	vec2 gdir = vec2(fbm2(gq + vec2(2.1, 4.7)), fbm2(gq + vec2(-7.3, 1.9))) - 0.5;
	float genv = smoothstep(0.32, 0.86, fbm2(gq * 1.6 + vec2(t * 0.09, -t * 0.07)
			+ vec2(9.1, -4.4)));
	float rate = 0.35 * max(u_perturb_freq, 0.05);
	float phase = t * rate + seed_off * 7.0;
	float cell = floor(phase);
	float frac = fract(phase);
	float hp = hash11(cell);
	float hg = hash11(cell + 11.7);
	float pulse = exp(-pow((frac - hp) * 10.0, 2.0)) * (0.35 + 0.65 * step(0.30, hg));
	genv = max(genv, pulse);
	return curl * (u_perturb * 1.30) + gdir * (u_gust * genv * 1.90);
}

// 尾流小尺度湍流：更高频的 curl（只在尾流带内叠加，见 fragment 的 wake_turb）。
vec2 wake_curl(vec2 world, float t, float seed_off) {
	vec2 q = world * (0.42 * u_perturb_scale)
			+ vec2(t * 1.20, -t * 0.95) * u_perturb_freq + seed_off * 0.41;
	float e = 0.28;
	float p0 = fbm2(q);
	float px = fbm2(q + vec2(e, 0.0));
	float py = fbm2(q + vec2(0.0, e));
	return vec2(py - p0, -(px - p0)) / e;
}

vec2 decode_vel(vec2 rg) {
	return (rg - 0.5) * (2.0 * VMAX);
}

vec2 encode_vel(vec2 v) {
	return clamp(v / VMAX, vec2(-1.0), vec2(1.0)) * 0.5 + 0.5;
}

// T-20261203-002 / brief P0-2：大尺度覆盖 mask（清水区 ↔ 浓雾区）。
// 与 fog_layer_sim.gdshader 共用同一世界函数与常数（三层覆盖一致，不出现层间错位）。
// T-20261203-005（M）：0.12/1.30 + macro×1.80 → 软过渡薄厚渐变；
// T-20261203-007：两 octave 覆盖团（5.2m 权重 0.15）+ 0.22/2.10（T-map 清 20–35%、浓 10–25%；薄区更清）。
// T-20261203-007（M 续跑）：世界尺度 0.05→0.095（≈10.5m 主团，640 下 ≈175px）——
//   10s 演化场 FFT 的 360px 峰由 20m 覆盖团主导（150–220px 门禁）；扰动主尺度
//   0.088（≈11.4m）与之对齐。漂移 0.16/0.11（≈0.17 m/s）、warp 0.20/0.16（≈0.6 m/s 原地翻涌）。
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

// 基准噪声场：三层 FBM 叠出大团块 + 中尺度 + 细丝；随时间顺风缓慢平移。
// T-20261203-002：乘大尺度覆盖 mask，让雾有“清—薄—厚”三档与可见边界。
// T-20261203-005（M）：S 的 cover=smoothstep(0.38,0.62) 把雾压成硬块；M 改为
//   0.24–0.78 的软过渡 + 三层权重（14m/7m/2.8m），得到“局部软雾团 + 薄厚渐变”。
// T-20261203-007（M 续跑）：主团 0.078→0.088（≈12.6m，640 下 ≈207px），与覆盖 mask
//   对齐进 150–220px 演化尺度门禁；漂移 0.06→0.08（≈0.34 m/s，仍慢漂、不整体平移）。
float baseline_density(vec2 uv) {
	vec2 world = uv * u_world_size + u_world_origin;
	vec2 drift = u_wind * u_time * 0.55;
	vec2 q = world * u_noise_scale * 0.088 + drift * 0.08;
	float macro = fbm3(q + vec2(3.1, -1.7));            // ≈12.6m 主团
	float mid = fbm3(q * 1.9 + vec2(-8.2, 4.4));        // ≈6.6m 中尺度叶瓣
	float fine = fbm2(q * 4.1 + vec2(2.7, -9.6));       // ≈3.1m 边缘细丝（低权重）
	// T-20261203-007：权重 0.54/0.32/0.14→0.78/0.16/0.06（参考口径主波长 90→150–200px：
	// 压低 5–7m 中尺度能量，让 ≈12.6m 主团占优；保留少量中尺度维持 σ8/25% 对比）。
	float n = macro * 0.78 + mid * 0.16 + fine * 0.06;
	float cover = smoothstep(0.24, 0.78, n);
	float base = 0.46 + 0.66 * cover;
	// 允许 >1 的基线：稠密团中心饱和到密度上限，顶视 T 才会落入 10–25% 的浓雾区。
	return clamp(base * coverage_mask(world, u_perturb_time), 0.0, 1.25);
}

void fragment() {
	vec2 uv = UV;
	vec4 prev_center = texture(u_prev, uv);
	vec2 vel = decode_vel(prev_center.rg);
	if (u_seed) {
		vel = vec2(0.0);
	}

	// 半拉格朗日反向追溯：按当前流速向回采样；流速本身也输运。
	vec2 back_uv = clamp(uv - vel * u_dt / u_world_size, vec2(EDGE), vec2(1.0 - EDGE));
	vec4 advected = texture(u_prev, back_uv);
	vel = decode_vel(advected.rg);
	if (u_seed) {
		vel = vec2(0.0);
	}
	float density = advected.b;
	// A = 尾流卷吸年龄（0–1）：只由移动尾流/旋涡写入，缓慢衰减并随流输运。
	float wake = advected.a;
	float wake_src = 0.0;

	// 邻域采样（同一批读取用于密度梯度 / 速度散度 / 扩散回填）。
	float texel_uv = 1.0 / 256.0;
	vec2 tuv = vec2(texel_uv, 0.0);
	vec4 s_l = texture(u_prev, clamp(back_uv - tuv.xy, vec2(EDGE), vec2(1.0 - EDGE)));
	vec4 s_r = texture(u_prev, clamp(back_uv + tuv.xy, vec2(EDGE), vec2(1.0 - EDGE)));
	vec4 s_d = texture(u_prev, clamp(back_uv - tuv.yx, vec2(EDGE), vec2(1.0 - EDGE)));
	vec4 s_u = texture(u_prev, clamp(back_uv + tuv.yx, vec2(EDGE), vec2(1.0 - EDGE)));

	vec2 world = uv * u_world_size + u_world_origin;
	vec2 force = u_wind * u_wind_strength;

	// 环境旋涡：两路低频噪声差作为推力，让雾自己翻涌。
	vec2 drift = u_wind * u_time * 0.55;
	vec2 sq = world * u_noise_scale * 0.085 + drift * 0.035;
	float s1 = fbm3(sq + vec2(2.3, 8.1));
	float s2 = fbm3(sq + vec2(-6.7, 1.9));
	force += vec2(s1 - 0.5, s2 - 0.5) * u_swirl_gain;

	// 密度梯度涡量：沿等密度线旋转，保持大团块边缘卷曲。
	vec2 grad = vec2(s_r.b - s_l.b, s_u.b - s_d.b);
	force += vec2(-grad.y, grad.x) * u_vorticity_gain;

	// curl 噪声：小尺度无散度湍流（2 层 value noise 的前向差分）。
	if (u_turbulence > 0.001) {
		vec2 tq = world * u_noise_scale * 0.55 + drift * 0.08 + vec2(0.0, u_time * 0.03);
		float e = 0.35;
		float p0 = fbm2(tq);
		float px = fbm2(tq + vec2(e, 0.0));
		float py = fbm2(tq + vec2(0.0, e));
		vec2 curl = vec2(py - p0, -(px - p0)) / e;
		force += curl * u_turbulence * 0.60;
	}

	// T-20261202-003 随机强迫：非周期 curl + 空间相干阵风；暂停时扰动时钟冻结。
	if (u_perturb > 0.001) {
		force += perturb_force(world, u_perturb_time, u_perturb_seed * 0.6180339);
	}

	// 车体/机器人：偶极势流动量源（前方滞止、两侧绕流）+ 静止局部排开。
	// 清薄项只作为“固体排除”边界（见文件末密度封顶），不再直接擦除。
	float clear = 0.0;
	float rim = 0.0;
	float pressure = 0.0;
	float compression = 0.0;
	float vortex_core = 0.0;
	float vortex_shell = 0.0;
	float wake_turb = 0.0;
	float wake_flutter = 0.0;
	for (int i = 0; i < 8; i++) {
		if (i >= u_mover_count) {
			break;
		}
		vec2 d = (uv - u_movers[i].xy) * u_world_size;
		float dist = length(d);
		float radius = max(u_movers[i].z * u_world_size, 0.05);
		float f_body = 1.0 - smoothstep(0.0, radius, dist);
		vec2 dir = d / max(dist, 0.001);
		float w = clamp(u_movers[i].w, 0.0, 1.4);
		vec2 mv = u_mover_vel[i].xy;
		float mspd = length(mv);
		float moving = smoothstep(0.03, 0.25, mspd);
		vec2 un = mspd > 0.05 ? mv / mspd : vec2(0.0);

		if (mspd > 0.05) {
			vec2 flow = mv * 0.55 + u_wind * u_wind_strength * 0.25;
			float flow_spd = length(flow);
			float r2s = dot(d, d) + 0.30 * radius * radius;
			vec2 dip = flow * (radius * radius)
					* (un * r2s - 2.0 * dot(d, un) * d) / (r2s * r2s);
			vec2 target = clamp(flow + dip, vec2(-VMAX * 0.85), vec2(VMAX * 0.85));
			// T-20261202-002：近场作用半径 1.5R→1.9R、移动松弛 3.2→4.2/s，
			// 让高速车辆前方的排开/绕流更强、更宽。
			float mask = 1.0 - smoothstep(radius * 0.85, radius * 1.9, dist);
			float kappa = u_momentum * w * mix(1.1, 4.2, moving);
			force += (target - vel) * mask * kappa;
			// 车体拖曳：沿速度的弱动量射流（与偶极子分工，不重复计算）。
			force += mv * u_drag * 0.02 * f_body * w;
			// 动态压力：速度越快，车下/紧邻车体的驻点区越稀薄（10–20% 保留）。
			// 线性速度系数 U/8 是探针调参结果：2/5/8 m/s → 保留 ~33/24/15%。
			float speed01 = clamp(mspd / 8.0, 0.0, 1.0);
			float press_mask = 1.0 - smoothstep(radius * 0.98, radius * 1.32, dist);
			pressure = max(pressure, press_mask * w * speed01);
		}
		// 静止物体：弱径向排开，只影响局部。
		force += dir * u_push * 0.20 * f_body * w * (1.0 - moving);

		clear += f_body * max(w, 0.8) * 2.2;
		vec2 trail_uv = u_movers[i].xy - mv * (0.12 / u_world_size);
		vec2 dt2 = (uv - trail_uv) * u_world_size;
		float ft = 1.0 - smoothstep(0.0, radius * 0.82, length(dt2));
		float trail_speed = clamp(mspd / 5.0, 0.0, 1.0);
		float front = clamp(dot(-dir, mv / max(mspd, 0.001)) * 0.5 + 0.5, 0.0, 1.0);
		float ring = smoothstep(0.16, 0.42, f_body) * (1.0 - smoothstep(0.42, 0.80, f_body));
		rim += ring * w * (0.4 + 0.6 * front) * (0.35 + 0.65 * moving);
		// 边缘压缩带：车体排开的雾在 0.96–1.85R 外缘形成高于环境的压缩环
		// （近似把核心亏损的一部分重新分配到边缘，见 TECH §3.5.4）。
		float q = dist / max(radius, 0.001);
		float comp_ring = smoothstep(0.96, 1.14, q) * (1.0 - smoothstep(1.30, 1.85, q));
		compression = max(compression, comp_ring * w * (0.45 + 0.55 * moving)
				* (0.55 + 0.45 * front));
		// 卷吸年龄只由移动尾流写入；静止车辆不写。
		wake_src = max(wake_src, ft * trail_speed * w * 1.00);
		// 尾流带：沿 −速度方向写入一条速度相关长度的卷吸亏损带
		// （τ_wake ≈ 2.0·U，2/5/8 m/s → 4.0/10.0/16.0m），让快速车辆留下更长的稀薄尾流。
		// 强度随速度驱散档位略增；低速 ×1.3 让 2 m/s 尾流不消失。
		// T-20261203-005（M）：核心仍按 brief 0.45–0.95R，但外缘拉到 1.10R 做软边，
		// 避免 M 的 tone 下出现一条硬边“黑带”。
		if (mspd > 0.4) {
			vec2 side_dir = vec2(-un.y, un.x);
			vec2 rel = (uv - u_movers[i].xy) * u_world_size;
			float along = -dot(rel, un);
			float lateral = abs(dot(rel, side_dir));
			float wlen = clamp(mspd * 3.0, 4.0, 22.0);
			float low_boost = 1.0 + 0.30 * (1.0 - smoothstep(0.0, 3.0, mspd));
			float band = (1.0 - smoothstep(radius * 0.45, radius * 1.00, lateral))
					* smoothstep(radius * 0.30, radius * 0.65, along)
					* (1.0 - smoothstep(wlen * 0.75, wlen, along));
			wake_src = max(wake_src, band * trail_speed * w
					* (0.80 + 0.20 * u_disperse) * low_boost);
			// 尾流小尺度湍流强度（在 mover 循环外只算一次 curl，不随 mover 数线性涨成本）。
			wake_turb = max(wake_turb, band * trail_speed * clamp(mspd / 5.0, 0.0, 1.5)
					* low_boost);
		}
	}

	// 尾流叠加更强小尺度湍流：车后沿 −v 的尾流带里加高频 curl + 密度细碎起伏。
	if (wake_turb > 0.001 && u_perturb > 0.001) {
		force += wake_curl(world, u_perturb_time, u_perturb_seed)
				* (wake_turb * u_perturb * 0.15);
		vec2 wf = world * (0.95 * u_perturb_scale)
				+ vec2(u_perturb_time * 1.50, -u_perturb_time * 1.20) * u_perturb_freq
				+ vec2(u_perturb_seed * 0.73);
		wake_flutter = wake_turb * u_perturb * 0.05 * (fbm2(wf) - 0.5);
	}

	// 涡街：交替符号涡量；只注入切向力 + 轻微卷吸，不清薄密度。
	for (int i = 0; i < 18; i++) {
		if (i >= u_vortex_count) {
			break;
		}
		vec2 d = (uv - u_vortices[i].xy) * u_world_size;
		float dist = length(d);
		// 负半径 = 环境随机涡团：切向力保留，直接密度响应削减到 15%。
		float ambient = step(u_vortices[i].w, 0.0);
		float radius = max(abs(u_vortices[i].w) * u_world_size, 0.05);
		float f = 1.0 - smoothstep(0.0, radius, dist);
		float strength = u_vortices[i].z;
		vec2 tangent = vec2(-d.y, d.x) / max(dist, 0.001);
		force += tangent * strength * f;
		// 涡核离心排开：雾被甩向涡外缘（密度由平流形成“清核 + 亮环”）。
		force += (d / max(dist, 0.001)) * abs(strength) * 0.10 * f;
		// 低压涡核的亚网格密度响应：核心稀薄 + 外环轻微堆积（随 |Γ| 增大），
		// 让打旋在成片里可读；只封顶/抬底，不逐帧乘性衰减。
		float dens_scale = 1.0 - 0.85 * ambient;
		float core = 1.0 - smoothstep(0.0, radius * 0.55, dist);
		float shell = smoothstep(radius * 0.42, radius * 0.62, dist)
				* (1.0 - smoothstep(radius * 0.62, radius * 0.95, dist));
		vortex_core = max(vortex_core, core * clamp(abs(strength) * 0.28, 0.0, 1.0) * dens_scale);
		vortex_shell = max(vortex_shell, shell * clamp(abs(strength) * 0.20, 0.0, 1.0) * dens_scale);
		wake_src = max(wake_src, f * clamp(abs(strength) * 0.35, 0.0, 1.0) * dens_scale);
	}

	// 鼠标搅动：动量注入 + 轻微混合稀释（保持拖拽可读）。
	if (u_mouse.z > 0.0) {
		vec2 d = (uv - u_mouse.xy) * u_world_size;
		float dist = length(d);
		float radius = max(u_mouse.w * u_world_size, 0.05);
		float f = 1.0 - smoothstep(0.0, radius, dist);
		force += (d / max(dist, 0.001)) * u_mouse.z * f * 1.5;
		force += u_mouse_vel * 0.55 * f;
		clear += f * min(u_mouse.z, 1.0) * 0.12;
	}

	vel = (vel + force * u_dt) * u_damping;
	vel = clamp(vel, vec2(-VMAX), vec2(VMAX));

	float base = baseline_density(uv);
	// 密度微闪：两个低频、缓慢演化的噪声（≤±2.3%），是“呼吸”而非高频闪烁。
	if (u_perturb > 0.001) {
		float micro = vnoise(world * (0.85 * u_perturb_scale)
				+ vec2(u_perturb_time * 0.80, -u_perturb_time * 0.60)
				+ vec2(u_perturb_seed * 0.17));
		float micro2 = vnoise(world * (1.55 * u_perturb_scale)
				+ vec2(-u_perturb_time * 0.50, u_perturb_time * 0.68)
				+ vec2(u_perturb_seed * 0.31 + 4.3, 8.1));
		// 时变随机密度调制（零均值）：直接调制基准场；
		// 固体排除/尾流下限都以调制后的 base 为基准，T-002 保留率不被随机源改变。
		// T-20261203-002（brief P0-3）：尺度 0.11→0.06、时间 0.30/0.23→0.040/0.030、幅度 0.30。
		// T-20261203-005（M）：主尺度 0.06→0.075、时间 0.5–0.7 m/s、第二 octave 1.5×、幅度 0.26。
		// T-20261203-007（M 续跑）：尺度 0.088（≈11.4m，640 下 ≈186px）；漂移 0.115/0.085
		// （≈1.31/0.97 m/s，参考口径 0.1–3Hz 带通才能看到 11m 演化）；第二 octave 1.7×
		// （≈6.7m）权重 0.40→0.08（压低 90px 峰）；幅度 0.38→0.14（带通 14%→5–6%）。
		vec2 dq = world * (0.088 * u_perturb_scale)
				+ vec2(u_perturb_time * 0.115, -u_perturb_time * 0.085) * u_perturb_freq
				+ u_perturb_seed * 0.53;
		// fbm2 的均值约 0.45：先去均值再放大，得到近似零均值、±0.9 的调制。
		float dsrc = (fbm2(dq + vec2(3.7, -6.1)) - 0.45) * 2.0
				+ (fbm2(dq * 1.7 + vec2(-8.3, 4.9)) - 0.45) * 0.08;
		base = clamp(base * (1.0 + u_perturb * (0.10 * dsrc
				+ 0.006 * (micro - 0.5) + 0.003 * (micro2 - 0.5))), 0.0, 1.20);
	}
	// 连续性修正：辐散变薄、辐合增厚（用上一帧邻域速度的中心差分）。
	vec2 v_l = decode_vel(s_l.rg);
	vec2 v_r = decode_vel(s_r.rg);
	vec2 v_d = decode_vel(s_d.rg);
	vec2 v_u = decode_vel(s_u.rg);
	float cell = u_world_size / 256.0;
	float div = (v_r.x - v_l.x + v_u.y - v_d.y) / (2.0 * cell);
	density *= clamp(1.0 - div * u_continuity * u_dt, 0.92, 1.08);

	// 扩散回填：向邻域平均密度混合（侧向/底部补给，指数平滑）。
	float diff_alpha = clamp(u_diffuse * u_dt, 0.0, 0.35);
	float avg_neighbor = (s_l.b + s_r.b + s_d.b + s_u.b) * 0.25;
	density = mix(density, avg_neighbor, diff_alpha);

	// 基准噪声回弹：平滑填回，不突变；尾流内抑制更强（湍流卷吸让亏损保持更久）。
	float relax_local = u_relax * (1.0 + 4.5 * clamp(wake, 0.0, 1.0));
	density = mix(density, base, clamp(relax_local * u_dt, 0.0, 1.0));
	// 尾流密度细碎起伏（亚网格湍流；在封顶之前，避免突破固体排除/尾流下限）。
	density *= 1.0 + wake_flutter;

	// 固体排除边界 + 速度相关动态压力：静止车下保留 ~38–40%，
	// 2/5/8 m/s 依次降到 ~35/19/14%（目标 35–45 / 25–35 / 10–20%）。
	float clear_n = 1.0 - exp(-clear * u_clear * 0.9);
	float keep = clamp(1.0 - 0.72 * clear_n - 0.24 * u_disperse * pressure, 0.08, 1.0);
	density = min(density, base * keep);
	// 尾流卷吸亏损：速度越快尾流带越深（T-20261203-005：M 重定标亏损 ≤16% → 保留 ≥84%），
	// A 通道提供拖尾记忆。
	wake = max(wake * exp(-0.18 * u_dt), wake_src);
	float wake_floor = 1.0 - u_wake_floor * clamp(wake, 0.0, 1.0);
	density = min(density, base * wake_floor);
	// 涡核低压：核心密度上限随 |Γ| 加深（T-20261203-002：0.60→0.65），
	// 外环堆积 0.0015→0.0025（更可读的“清核 + 亮环”，不覆盖尾流封顶）。
	density = min(density, base * (1.0 - 0.10 * vortex_core));
	density = clamp(density + vortex_shell * 0.0010, 0.0, 1.0);
	// 车头/侧缘堆积：与基准回弹平衡，避免亮环。
	density = clamp(density + rim * 0.0008 * u_pile, 0.0, 1.0);
	// 边缘压缩带：在车身外缘把密度抬到环境之上（≤1.35×），尾流内衰减；
	// 与动态压力亏损配对，近似“核心亏损 → 边缘压缩”的再分配。
	density = min(density + base * 0.24 * u_compress * compression
			* (1.0 - 0.55 * clamp(wake, 0.0, 1.0)), base * 1.35);
	density = clamp(density, 0.0, 1.0);
	if (u_seed) {
		density = base;
		wake = 0.0;
	}

	COLOR = vec4(encode_vel(vel), density, clamp(wake, 0.0, 1.0));
}
