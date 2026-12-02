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
uniform float u_wake_floor = 0.42;    // 尾流卷吸亏损上限
uniform float u_disperse = 1.0;       // 速度驱散（0–2）：车下动态压力亏损 + 尾流强度
uniform float u_compress = 1.0;       // 边缘压缩带强度（0–2）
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

vec2 decode_vel(vec2 rg) {
	return (rg - 0.5) * (2.0 * VMAX);
}

vec2 encode_vel(vec2 v) {
	return clamp(v / VMAX, vec2(-1.0), vec2(1.0)) * 0.5 + 0.5;
}

// 基准噪声场：两层 FBM 叠出大团块 + 细丝；随时间顺风缓慢平移。
// T-015：抬高下限、压低细碎能量（大团 10–20m、细丝 3–5m、细节量 ≤0.35）。
float baseline_density(vec2 uv) {
	vec2 world = uv * u_world_size + u_world_origin;
	vec2 drift = u_wind * u_time * 0.55;
	vec2 q = world * u_noise_scale * 0.078 + drift * 0.06;
	float macro = fbm3(q + vec2(3.1, -1.7));
	float micro = fbm4(q * 2.4 + vec2(-8.2, 4.4));
	float n = macro * 0.78 + micro * 0.22;
	// 大块留白 + 丝状浓雾：保留少量空洞，但避免二值化成棉块。
	float cover = smoothstep(0.22, 0.80, n);
	return clamp(0.34 + cover * 0.52, 0.0, 1.0);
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

	// 车体/机器人：偶极势流动量源（前方滞止、两侧绕流）+ 静止局部排开。
	// 清薄项只作为“固体排除”边界（见文件末密度封顶），不再直接擦除。
	float clear = 0.0;
	float rim = 0.0;
	float pressure = 0.0;
	float compression = 0.0;
	float vortex_core = 0.0;
	float vortex_shell = 0.0;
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
		// （τ_wake ≈ 1.8·U，2/5/8 m/s → 3.6/9.0/14.4m），让快速车辆留下更长的稀薄尾流。
		// 强度随速度驱散档位略增，配合更深的速度相关尾流下限。
		if (mspd > 0.4) {
			vec2 side_dir = vec2(-un.y, un.x);
			vec2 rel = (uv - u_movers[i].xy) * u_world_size;
			float along = -dot(rel, un);
			float lateral = abs(dot(rel, side_dir));
			float wlen = clamp(mspd * 1.8, 2.5, 16.0);
			float band = (1.0 - smoothstep(radius * 0.65, radius * 1.25, lateral))
					* smoothstep(-radius * 0.30, radius * 0.30, along)
					* (1.0 - smoothstep(wlen * 0.70, wlen, along));
			wake_src = max(wake_src, band * trail_speed * w * (1.00 + 0.55 * u_disperse));
		}
	}

	// 涡街：交替符号涡量；只注入切向力 + 轻微卷吸，不清薄密度。
	for (int i = 0; i < 18; i++) {
		if (i >= u_vortex_count) {
			break;
		}
		vec2 d = (uv - u_vortices[i].xy) * u_world_size;
		float dist = length(d);
		float radius = max(u_vortices[i].w * u_world_size, 0.05);
		float f = 1.0 - smoothstep(0.0, radius, dist);
		float strength = u_vortices[i].z;
		vec2 tangent = vec2(-d.y, d.x) / max(dist, 0.001);
		force += tangent * strength * f;
		// 涡核离心排开：雾被甩向涡外缘（密度由平流形成“清核 + 亮环”）。
		force += (d / max(dist, 0.001)) * abs(strength) * 0.10 * f;
		// 低压涡核的亚网格密度响应：核心稀薄 + 外环轻微堆积（随 |Γ| 增大），
		// 让打旋在成片里可读；只封顶/抬底，不逐帧乘性衰减。
		float core = 1.0 - smoothstep(0.0, radius * 0.55, dist);
		float shell = smoothstep(radius * 0.42, radius * 0.62, dist)
				* (1.0 - smoothstep(radius * 0.62, radius * 0.95, dist));
		vortex_core = max(vortex_core, core * clamp(abs(strength) * 0.28, 0.0, 1.0));
		vortex_shell = max(vortex_shell, shell * clamp(abs(strength) * 0.20, 0.0, 1.0));
		wake_src = max(wake_src, f * clamp(abs(strength) * 0.35, 0.0, 1.0));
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
	float relax_local = u_relax * (1.0 - 0.42 * clamp(wake, 0.0, 1.0));
	density = mix(density, base, clamp(relax_local * u_dt, 0.0, 1.0));

	// 固体排除边界 + 速度相关动态压力：静止车下保留 ~38–40%，
	// 2/5/8 m/s 依次降到 ~35/19/14%（目标 35–45 / 25–35 / 10–20%）。
	float clear_n = 1.0 - exp(-clear * u_clear * 0.9);
	float keep = clamp(1.0 - 0.72 * clear_n - 0.24 * u_disperse * pressure, 0.08, 1.0);
	density = min(density, base * keep);
	// 尾流卷吸亏损：速度越快尾流带越深（下限 55% → 保留 ≥45%），A 通道提供拖尾记忆。
	wake = max(wake * exp(-0.18 * u_dt), wake_src);
	float wake_floor = 1.0 - u_wake_floor * clamp(wake, 0.0, 1.0);
	density = min(density, base * wake_floor);
	// 涡核低压：核心密度上限随 |Γ| 加深（≤45%），外环轻微堆积（小量加色，不覆盖尾流封顶）。
	density = min(density, base * (1.0 - 0.60 * vortex_core));
	density = clamp(density + vortex_shell * 0.0015, 0.0, 1.0);
	// 车头/侧缘堆积：与基准回弹平衡，避免亮环。
	density = clamp(density + rim * 0.0008 * u_pile, 0.0, 1.0);
	// 边缘压缩带：在车身外缘把密度抬到环境之上（≤1.30×），尾流内衰减；
	// 与动态压力亏损配对，近似“核心亏损 → 边缘压缩”的再分配。
	density = min(density + base * 0.17 * u_compress * compression
			* (1.0 - 0.55 * clamp(wake, 0.0, 1.0)), base * 1.30);
	density = clamp(density, 0.0, 1.0);
	if (u_seed) {
		density = base;
		wake = 0.0;
	}

	COLOR = vec4(encode_vel(vel), density, clamp(wake, 0.0, 1.0));
}
