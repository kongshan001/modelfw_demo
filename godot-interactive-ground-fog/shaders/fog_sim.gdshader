shader_type canvas_item;
render_mode unshaded, blend_disabled;

// 2.5D 平流雾仿真（俯视 256×256，HDR-2D RGBA16F）：
//   RG = 流速（±2.5 m/s 编码），B = 密度，A = 尾流记忆（0–1，缓慢衰减）。
// 每帧只渲染目标 SubViewport 一次，读取上一张 ViewportTexture，避免同帧读写。
// 流向 = 风 + 密度梯度涡量 + 旋涡（带生命周期）+ 车体推力/拖曳 + 鼠标搅动；
// 输运 = 半拉格朗日反向追溯；扰动后按恢复速度回弹到基准噪声场。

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
uniform float u_relax = 0.42;

uniform float u_push = 2.4;
uniform float u_drag = 1.4;
uniform float u_clear = 1.00;
uniform vec4 u_movers[8];      // xy = uv, z = radius(uv), w = strength
uniform vec4 u_mover_vel[8];   // xy = world velocity m/s
uniform int u_mover_count = 0;
uniform vec4 u_vortices[8];    // xy = uv, z = strength, w = radius(uv)
uniform int u_vortex_count = 0;
uniform vec4 u_mouse = vec4(0.5, 0.5, 0.0, 0.0);  // xy = uv, z = strength, w = radius(uv)
uniform vec2 u_mouse_vel = vec2(0.0);

const float VMAX = 2.5;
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
	// A = 尾流记忆（0–1）：只由移动尾流/旋涡写入，缓慢衰减并随流输运。
	float wake = advected.a;
	float wake_src = 0.0;

	vec2 world = uv * u_world_size + u_world_origin;
	vec2 force = u_wind * u_wind_strength;

	// 环境旋涡：两路低频噪声差作为推力，让雾自己翻涌。
	vec2 drift = u_wind * u_time * 0.55;
	vec2 sq = world * u_noise_scale * 0.085 + drift * 0.035;
	float s1 = fbm3(sq + vec2(2.3, 8.1));
	float s2 = fbm3(sq + vec2(-6.7, 1.9));
	force += vec2(s1 - 0.5, s2 - 0.5) * u_swirl_gain;

	// 密度梯度涡量：沿等密度线旋转，保持大团块边缘卷曲。
	float texel_world = u_world_size / 256.0;
	float d_l = texture(u_prev, clamp(uv - vec2(texel_world / u_world_size, 0.0), vec2(EDGE), vec2(1.0 - EDGE))).b;
	float d_r = texture(u_prev, clamp(uv + vec2(texel_world / u_world_size, 0.0), vec2(EDGE), vec2(1.0 - EDGE))).b;
	float d_d = texture(u_prev, clamp(uv - vec2(0.0, texel_world / u_world_size), vec2(EDGE), vec2(1.0 - EDGE))).b;
	float d_u = texture(u_prev, clamp(uv + vec2(0.0, texel_world / u_world_size), vec2(EDGE), vec2(1.0 - EDGE))).b;
	vec2 grad = vec2(d_r - d_l, d_u - d_d);
	force += vec2(-grad.y, grad.x) * u_vorticity_gain;

	// 车体：径向推开 + 沿速度拖曳 + 目标清薄；被挤开的雾在边缘堆起一圈亮边。
	// T-015：静止车辆仍按 0.8 强度“占据体积”，清薄走目标值而不是每步乘零。
	float clear = 0.0;
	float rim = 0.0;
	for (int i = 0; i < 8; i++) {
		if (i >= u_mover_count) {
			break;
		}
		vec2 d = (uv - u_movers[i].xy) * u_world_size;
		float dist = length(d);
		float radius = max(u_movers[i].z * u_world_size, 0.05);
		float f = 1.0 - smoothstep(0.0, radius, dist);
		vec2 dir = d / max(dist, 0.001);
		float w_clear = max(u_movers[i].w, 0.8);
		force += dir * u_push * f * u_movers[i].w;
		force += u_mover_vel[i].xy * u_drag * f;
		clear += f * w_clear * 2.2;
		rim += smoothstep(0.16, 0.42, f) * (1.0 - smoothstep(0.42, 0.80, f)) * u_movers[i].w;
		// 尾流：在车后 0.12s 的位置再挖一道更窄的沟，拉出持续轨迹。
		// 0.55→2.4：在高光学厚度下仍能读出 ΔL* −4…−10 的软暗槽；
		// 速度因子避免静止时“尾流”与车体重叠把密度清成黑洞。
		vec2 trail_uv = u_movers[i].xy - u_mover_vel[i].xy * (0.12 / u_world_size);
		vec2 dt2 = (uv - trail_uv) * u_world_size;
		float ft = 1.0 - smoothstep(0.0, radius * 0.82, length(dt2));
		float trail_speed = clamp(length(u_mover_vel[i].xy) / 2.0, 0.0, 1.0);
		clear += ft * w_clear * 2.4 * trail_speed;
		wake_src = max(wake_src, ft * trail_speed * w_clear * 1.10);
	}

	// 旋涡：切向力 + 轻度持续清薄；强度由 CPU 按生命周期衰减后传入。
	// 清薄项让尾流在车离开后仍保留 2–3s 的软暗槽（参考 7–8s 尾流仍在）。
	for (int i = 0; i < 8; i++) {
		if (i >= u_vortex_count) {
			break;
		}
		vec2 d = (uv - u_vortices[i].xy) * u_world_size;
		float dist = length(d);
		float radius = max(u_vortices[i].w * u_world_size, 0.05);
		float f = 1.0 - smoothstep(0.0, radius, dist);
		vec2 tangent = vec2(-d.y, d.x) / max(dist, 0.001);
		force += tangent * u_vortices[i].z * f;
		clear += f * clamp(u_vortices[i].z * 0.15, 0.0, 1.2);
		wake_src = max(wake_src, f * clamp(u_vortices[i].z * 0.30, 0.0, 1.0));
	}

	// 鼠标搅动。
	if (u_mouse.z > 0.0) {
		vec2 d = (uv - u_mouse.xy) * u_world_size;
		float dist = length(d);
		float radius = max(u_mouse.w * u_world_size, 0.05);
		float f = 1.0 - smoothstep(0.0, radius, dist);
		force += (d / max(dist, 0.001)) * u_mouse.z * f * 1.5;
		force += u_mouse_vel * 0.55 * f;
		clear += f * min(u_mouse.z, 1.0) * 0.55;
	}

	vel = (vel + force * u_dt) * u_damping;
	vel = clamp(vel, vec2(-VMAX), vec2(VMAX));

	float base = baseline_density(uv);
	// 目标清薄：车下保留 ~43%（brief 40–55%），尾流/车后到 ~38% 以读出 ΔL* −4…−10。
	// 趋近速率 8/s；离开后由 u_relax 回弹到基准噪声场。
	float clear_n = 1.0 - exp(-clear * u_clear * 0.9);
	float keep = 1.0 - 0.72 * clear_n;
	density = mix(density, base * keep, clamp(u_dt * 8.0, 0.0, 1.0));
	// 边缘堆积：rim 每步累加，0.0008 与 0.24/s 回弹平衡在 ~0.003 量级。
	density = clamp(density + rim * 0.0008, 0.0, 1.0);
	density = mix(density, base, clamp(u_relax * u_dt, 0.0, 1.0));
	// 尾流记忆：移动尾流/旋涡写入，0.14/s 衰减；让软暗槽在车离开后仍保留数秒。
	wake = max(wake * exp(-0.18 * u_dt), wake_src);
	// 目标下限而非每帧乘性衰减，避免把尾流累积成黑洞（brief 40–55% 保留）。
	density = min(density, base * (1.0 - 0.70 * clamp(wake, 0.0, 1.0)));
	density = clamp(density, 0.0, 1.0);
	if (u_seed) {
		density = base;
		wake = 0.0;
	}

	COLOR = vec4(encode_vel(vel), density, clamp(wake, 0.0, 1.0));
}
