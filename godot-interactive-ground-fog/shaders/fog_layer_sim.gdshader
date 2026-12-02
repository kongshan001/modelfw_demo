shader_type canvas_item;
render_mode unshaded, blend_disabled;

// 中层/上层雾密度仿真（T-20261202-002，256² HDR-2D RGBA16F，与主仿真同步 60/30Hz）：
//   B = 中层密度（默认 1.9–3.5m），A = 上层密度（默认 3.5–5.2m）。
// 两层独立基准噪声尺度/漂移/密度比例；速度场读取主仿真的上一帧纹理：
//   中层 0.82×主流 + 0.22×风，上层 0.55×主流 + 0.12×风（层间有滞后/视差）。
// 交互按层衰减：车身排除与尾流带只留软阴影（中层 0.55、上层 0.18 权重），
// 底层驱散最多、上层最少；密度不足部分由各层自己的基准回弹/扩散填回。
// RG 暂保留（0），后续可用于层间交互遮罩。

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

// 中层基准：噪声尺度 0.72×底层、漂移 0.40×、独立相位；乘中层密度比例。
float base_mid(vec2 uv) {
	vec2 world = uv * u_world_size + u_world_origin;
	vec2 drift = u_wind * u_time * 0.40;
	vec2 q = world * u_noise_scale * 0.078 * (0.72 * u_layer_noise) + drift * 0.06
			+ vec2(-4.3, 6.1);
	float macro = fbm3(q);
	float micro = fbm4(q * 2.2 + vec2(5.7, -2.9));
	float n = macro * 0.82 + micro * 0.18;
	float cover = smoothstep(0.22, 0.80, n);
	return clamp(0.34 + cover * 0.52, 0.0, 1.0) * u_mid_density;
}

// 上层基准：更粗的团块（0.52×尺度）、更慢的漂移（0.28×）、独立相位；乘上层密度比例。
float base_top(vec2 uv) {
	vec2 world = uv * u_world_size + u_world_origin;
	vec2 drift = u_wind * u_time * 0.28;
	vec2 q = world * u_noise_scale * 0.078 * (0.52 * u_layer_noise) + drift * 0.06
			+ vec2(8.9, -3.4);
	float macro = fbm3(q + vec2(1.3, 8.2));
	float micro = fbm4(q * 2.4 + vec2(-6.4, 2.7));
	float n = macro * 0.86 + micro * 0.14;
	float cover = smoothstep(0.26, 0.84, n);
	return clamp(0.34 + cover * 0.52, 0.0, 1.0) * u_top_density;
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
	vec2 back_mid = clamp(uv - (vel * 0.82 + u_wind * u_wind_strength * 0.22)
			* u_dt / u_world_size, vec2(EDGE), vec2(1.0 - EDGE));
	vec2 back_top = clamp(uv - (vel * 0.55 + u_wind * u_wind_strength * 0.12)
			* u_dt / u_world_size, vec2(EDGE), vec2(1.0 - EDGE));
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
			float wlen = clamp(mspd * 1.8, 2.5, 16.0);
			float band = (1.0 - smoothstep(radius * 0.65, radius * 1.25, lateral))
					* smoothstep(-radius * 0.30, radius * 0.30, along)
					* (1.0 - smoothstep(wlen * 0.70, wlen, along));
			wake = max(wake, band * clamp(mspd / 5.0, 0.0, 1.0) * w
					* (1.0 + 0.55 * u_disperse));
		}
	}
	float clear_n = 1.0 - exp(-clear * 0.9);
	float keep0 = clamp(1.0 - 0.72 * clear_n - 0.24 * u_disperse * pressure, 0.08, 1.0);
	mid = min(mid, bm * mix(1.0, keep0, u_mid_interact));
	top = min(top, bt * mix(1.0, keep0, u_top_interact));
	wake = clamp(wake, 0.0, 1.0);
	mid = min(mid, bm * (1.0 - 0.42 * u_mid_interact * wake));
	top = min(top, bt * (1.0 - 0.42 * u_top_interact * wake));

	if (u_seed) {
		mid = bm;
		top = bt;
	}
	COLOR = vec4(0.0, 0.0, clamp(mid, 0.0, 1.0), clamp(top, 0.0, 1.0));
}
