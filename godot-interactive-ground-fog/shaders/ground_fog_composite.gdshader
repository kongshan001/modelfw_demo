shader_type canvas_item;
render_mode unshaded;

// 全分辨率合成（1280×720）：场景纹理 × 雾透射率 + 半分辨率雾体散射。
// 半分辨率雾体在 fog_volume.gdshader 中 raymarch 到 640×360（质量档可调）。
// 视图模式：0 最终；1 密度+速度；2 仅场景；3 仅雾体；
//           4 速度场；5 涡量场（curl）；6 物理叠加（密度/速度/涡量）；
//           7 分层（R=近地、G=中层、B=上层）；
//           8 扰动场（随机强迫方向/强度）；9 时差（近地密度时间差分）。

uniform sampler2D u_scene_tex : filter_linear, repeat_disable;
uniform sampler2D u_fog_rt : filter_linear, repeat_disable;
uniform sampler2D u_fog_tex : filter_linear, repeat_disable;
uniform sampler2D u_layer_tex : filter_linear, repeat_disable;
uniform vec2 u_resolution = vec2(1280.0, 720.0);
uniform float u_time = 0.0;
uniform int u_view_mode = 0;
uniform float u_dither = 1.0;
uniform float u_vmax = 4.0;
uniform vec2 u_world_origin = vec2(-36.0, -36.0);
uniform float u_world_size = 72.0;
// T-20261202-003：扰动场调试视图参数（与 fog_sim.gdshader 同式）。
uniform float u_perturb = 1.0;
uniform float u_perturb_scale = 1.0;
uniform float u_perturb_freq = 1.0;
uniform float u_gust = 1.0;
uniform float u_perturb_time = 0.0;
uniform float u_perturb_seed = 20261202.0;
// T-20261203-007（M 续跑）：局部对比增强的分项增益，仅用于调参/证据隔离（默认 1）。
uniform float u_scene_boost = 1.35;
uniform float u_detail_boost = 0.90;
// T-20261203-007：中/低档跳过 12/64px 两路密度高通采样（每像素 −8 taps），
// 保 32px 中尺度 + scene/fog 2px；高档（1.0）保留全部。
uniform float u_detail_taps = 1.0;

const float SIM_RES = 256.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec3 grade(vec3 col) {
	// T-20261203-005（M 档）：S 的 1.65× levels 是“明度证明”的钝器，把清水区压到
	// 26 L*、雾顶 78 L*。M 回调到 1.32×，并用 toe lift（^0.94）+ 高光肩部把
	// 暗地抬回 33–35 L*、亮雾压回 ~73 L*（brief P0-1：清水区 35–45、混合雾罩 54–69）。
	col = clamp((col - 0.5) * 1.32 + 0.5, 0.0, 1.0);
	col = pow(col, vec3(0.92));
	// 肩部：只有 col > 0.72 才滚降，避免雾顶/白围栏硬切；按通道做，近似 filmic。
	col = col / (1.0 + max(col - 0.70, 0.0) * 0.75);
	return col;
}

vec3 final_color(vec3 col, float dither_amt, vec2 frag) {
	float d = hash12(frag + vec2(u_time * 37.0, u_time * 17.0)) - 0.5;
	return max(col + d * dither_amt, vec3(0.0));
}

vec2 decode_vel(vec2 rg) {
	return (rg - 0.5) * (2.0 * u_vmax);
}

// 扰动场调试：与 fog_sim.gdshader 的 perturb_force 同式（只用于视图 8）。
float hash21c(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21c(i);
	float b = hash21c(i + vec2(1.0, 0.0));
	float c = hash21c(i + vec2(0.0, 1.0));
	float d = hash21c(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm2c(vec2 p) {
	float v = 0.0;
	float amp = 0.6;
	for (int i = 0; i < 2; i++) {
		v += vnoise2(p) * amp;
		p = p * 2.03 + vec2(11.7, 7.3);
		amp *= 0.5;
	}
	return v;
}

float hash11c(float p) {
	return hash21c(vec2(p, 17.31));
}

vec2 perturb_force_dbg(vec2 world, float t, float seed_off) {
	float sc = u_perturb_scale;
	vec2 flow = vec2(t * 0.22, -t * 0.16) * u_perturb_freq;
	vec2 q = world * (0.075 * sc) + vec2(seed_off * 13.7, seed_off * 7.3) + flow;
	vec2 wq = q * 0.62 + vec2(1.7, 9.2);
	vec2 warp = vec2(fbm2c(wq + vec2(t * 0.08, 0.0)),
			fbm2c(wq + vec2(-t * 0.06, 3.1))) - 0.5;
	float e = 0.30;
	vec2 qq = q + warp * 1.35;
	float p0 = fbm2c(qq);
	float px = fbm2c(qq + vec2(e, 0.0));
	float py = fbm2c(qq + vec2(0.0, e));
	vec2 curl = vec2(py - p0, -(px - p0)) / e;
	vec2 gq = world * (0.013 * (0.55 + 0.75 * sc))
			+ vec2(seed_off * 5.3, seed_off * 3.9) * 0.37
			+ vec2(t * 0.06, -t * 0.045);
	vec2 gdir = vec2(fbm2c(gq + vec2(2.1, 4.7)), fbm2c(gq + vec2(-7.3, 1.9))) - 0.5;
	float genv = smoothstep(0.32, 0.86, fbm2c(gq * 1.6 + vec2(t * 0.09, -t * 0.07)
			+ vec2(9.1, -4.4)));
	float rate = 0.35 * max(u_perturb_freq, 0.05);
	float phase = t * rate + seed_off * 7.0;
	float cellv = floor(phase);
	float frac = fract(phase);
	float hp = hash11c(cellv);
	float hg = hash11c(cellv + 11.7);
	float pulse = exp(-pow((frac - hp) * 10.0, 2.0)) * (0.35 + 0.65 * step(0.30, hg));
	genv = max(genv, pulse);
	return curl * (u_perturb * 1.30) + gdir * (u_gust * genv * 1.90);
}

// 俯视调试网格（2m 世界格）。
float debug_grid(vec2 uv) {
	vec2 grid = abs(fract(uv * 36.0) - 0.5);
	return 1.0 - smoothstep(0.44, 0.5, max(grid.x, grid.y));
}

void fragment() {
	vec2 frag = UV * u_resolution;
	vec3 scene = texture(u_scene_tex, UV).rgb;
	vec3 out_col;
	if (u_view_mode == 2) {
		out_col = final_color(grade(scene), 1.5 / 255.0 * u_dither, frag);
	} else if (u_view_mode == 1) {
		vec4 f = texture(u_fog_tex, UV);
		vec2 vel = decode_vel(f.rg);
		float density = f.b;
		float speed = clamp(length(vel) / u_vmax, 0.0, 1.0);
		vec3 col = mix(vec3(0.035, 0.055, 0.065), vec3(0.45, 0.82, 0.84), density);
		col += vec3(1.0, 0.55, 0.20) * speed * 0.55;
		float band = abs(fract(density * 8.0) - 0.5);
		col += vec3(0.12, 0.22, 0.22) * (1.0 - smoothstep(0.02, 0.055, band)) * step(0.03, density);
		col *= 1.0 - debug_grid(UV) * 0.28;
		col *= 1.0 - dot(UV - 0.5, UV - 0.5) * 0.45;
		out_col = final_color(grade(col), 1.0 / 255.0, frag);
	} else if (u_view_mode == 4) {
		// 速度场：亮度=速度，方向=色相条纹；2m 网格。
		vec4 f = texture(u_fog_tex, UV);
		vec2 vel = decode_vel(f.rg);
		float speed = clamp(length(vel) / u_vmax, 0.0, 1.0);
		float angle = atan(vel.y, vel.x);
		vec3 col = mix(vec3(0.020, 0.035, 0.045), vec3(0.16, 0.70, 0.78), speed);
		col += vec3(0.95, 0.60, 0.22) * 0.20 * (0.5 + 0.5 * sin(angle * 2.0
				+ dot(frag, vec2(0.62, 0.36)) * 0.045));
		col *= 1.0 - debug_grid(UV) * 0.35;
		out_col = final_color(grade(col), 1.0 / 255.0, frag);
	} else if (u_view_mode == 5) {
		// 涡量场：curl = ∂vz/∂x − ∂vx/∂z，蓝负红正；密度作为暗背景。
		vec2 tx = vec2(1.0 / SIM_RES, 0.0);
		vec4 l = texture(u_fog_tex, clamp(UV - vec2(tx.x, 0.0), vec2(0.001), vec2(0.999)));
		vec4 r = texture(u_fog_tex, clamp(UV + vec2(tx.x, 0.0), vec2(0.001), vec2(0.999)));
		vec4 d = texture(u_fog_tex, clamp(UV - vec2(0.0, tx.x), vec2(0.001), vec2(0.999)));
		vec4 u = texture(u_fog_tex, clamp(UV + vec2(0.0, tx.x), vec2(0.001), vec2(0.999)));
		vec2 vl = decode_vel(l.rg);
		vec2 vr = decode_vel(r.rg);
		vec2 vd = decode_vel(d.rg);
		vec2 vu = decode_vel(u.rg);
		float cell = u_world_size / SIM_RES;
		float curl = ((vr.y - vl.y) - (vu.x - vd.x)) / (2.0 * cell);
		float s = clamp(curl / (1.0 + abs(curl)), -1.0, 1.0);
		float density = (l.b + r.b + d.b + u.b) * 0.25;
		vec3 col = mix(vec3(0.025, 0.040, 0.050), vec3(0.11, 0.17, 0.16), density);
		col += vec3(0.95, 0.30, 0.12) * max(s, 0.0);
		col += vec3(0.12, 0.38, 0.95) * max(-s, 0.0);
		col *= 1.0 - debug_grid(UV) * 0.30;
		out_col = final_color(grade(col), 1.0 / 255.0, frag);
	} else if (u_view_mode == 7) {
		// 分层视图：R=近地层、G=中层、B=上层（×2.1 提亮便于读数）；2m 网格。
		vec4 near_s = texture(u_fog_tex, UV);
		vec4 layer_s = texture(u_layer_tex, UV);
		vec3 col = vec3(near_s.b * 0.92, layer_s.b * 1.15, layer_s.a * 2.10);
		col *= 1.0 - debug_grid(UV) * 0.25;
		col *= 1.0 - dot(UV - 0.5, UV - 0.5) * 0.35;
		out_col = final_color(grade(col), 1.0 / 255.0, frag);
	} else if (u_view_mode == 6) {
		// 物理叠加：密度灰度 + 速度青色 + 涡量橙/蓝，便于一眼看耦合。
		vec2 tx = vec2(1.0 / SIM_RES, 0.0);
		vec4 c = texture(u_fog_tex, UV);
		vec4 l = texture(u_fog_tex, clamp(UV - vec2(tx.x, 0.0), vec2(0.001), vec2(0.999)));
		vec4 r = texture(u_fog_tex, clamp(UV + vec2(tx.x, 0.0), vec2(0.001), vec2(0.999)));
		vec4 d = texture(u_fog_tex, clamp(UV - vec2(0.0, tx.x), vec2(0.001), vec2(0.999)));
		vec4 u = texture(u_fog_tex, clamp(UV + vec2(0.0, tx.x), vec2(0.001), vec2(0.999)));
		vec2 vel = decode_vel(c.rg);
		float speed = clamp(length(vel) / u_vmax, 0.0, 1.0);
		float cell = u_world_size / SIM_RES;
		float curl = (((decode_vel(r.rg).y - decode_vel(l.rg).y)
				- (decode_vel(u.rg).x - decode_vel(d.rg).x)) / (2.0 * cell));
		float s = clamp(curl / (1.0 + abs(curl)), -1.0, 1.0);
		vec3 col = mix(vec3(0.020, 0.030, 0.035), vec3(0.55, 0.66, 0.62), c.b);
		col += vec3(0.10, 0.55, 0.62) * speed * 0.75;
		col += vec3(0.95, 0.40, 0.14) * max(s, 0.0) * 0.55;
		col += vec3(0.16, 0.34, 0.90) * max(-s, 0.0) * 0.45;
		col *= 1.0 - debug_grid(UV) * 0.32;
		out_col = final_color(grade(col), 1.0 / 255.0, frag);
	} else if (u_view_mode == 8) {
		// 扰动场：方向/强度来自与仿真同式的随机强迫；密度作为暗背景。
		vec2 world = UV * u_world_size + u_world_origin;
		vec2 pf = perturb_force_dbg(world, u_perturb_time, u_perturb_seed * 0.6180339)
				* u_perturb;
		float mag = clamp(length(pf) / 0.75, 0.0, 1.0);
		float angle = atan(pf.y, pf.x);
		float density = texture(u_fog_tex, UV).b;
		vec3 col = mix(vec3(0.020, 0.035, 0.045), vec3(0.10, 0.62, 0.70), mag);
		col += vec3(0.95, 0.62, 0.22) * 0.20 * (0.5 + 0.5 * sin(angle * 2.0
				+ dot(frag, vec2(0.05, 0.07))));
		col += vec3(0.10, 0.14, 0.13) * density;
		col *= 1.0 - debug_grid(UV) * 0.30;
		out_col = final_color(grade(col), 1.0 / 255.0, frag);
	} else if (u_view_mode == 9) {
		// 时差：R=近地密度 EMA（暗背景），G=时间差分（红=增厚、蓝=变薄）。
		vec4 layer_s = texture(u_layer_tex, UV);
		float diff = (layer_s.g - 0.5) / 6.0;
		vec3 col = vec3(0.025, 0.040, 0.045);
		col += vec3(0.90, 0.32, 0.10) * clamp(diff * 14.0, 0.0, 1.0);
		col += vec3(0.10, 0.36, 0.92) * clamp(-diff * 14.0, 0.0, 1.0);
		col += vec3(0.32, 0.42, 0.39) * layer_s.r * 0.12;
		col *= 1.0 - debug_grid(UV) * 0.25;
		out_col = final_color(grade(col), 1.0 / 255.0, frag);
	} else {
		vec4 fog = texture(u_fog_rt, UV);
		float transmittance = clamp(fog.a, 0.0, 1.0);
		vec3 scene_c = scene;
		vec3 fog_c = fog.rgb;
		if (u_view_mode == 0) {
			// T-20261203-005（M / brief §3.7.6）：levels 回调后 σ8/25% 会掉；TECH 已记录
			// “补对比优先局部结构/材质，而不是继续加 levels”。这里用 5-tap 局部对比增强：
			// 场景细节（0.75×）透出雾幕，雾体颗粒（0.22×）保留叶瓣；只增局部，不改全局 tone。
			vec2 px = 2.0 / u_resolution;
			vec3 s_avg = (texture(u_scene_tex, UV + vec2(px.x, 0.0)).rgb
					+ texture(u_scene_tex, UV - vec2(px.x, 0.0)).rgb
					+ texture(u_scene_tex, UV + vec2(0.0, px.y)).rgb
					+ texture(u_scene_tex, UV - vec2(0.0, px.y)).rgb) * 0.25;
			scene_c = clamp(scene + (scene - s_avg) * 1.25 * u_scene_boost, 0.0, 1.0);
			// 第二尺度（≈16px / 1m）：补 25% 缩略图的局部对比（σ8 在 320×180 约 32px@720p）。
			vec2 px2 = 16.0 / u_resolution;
			vec3 s_avg2 = (texture(u_scene_tex, UV + vec2(px2.x, 0.0)).rgb
					+ texture(u_scene_tex, UV - vec2(px2.x, 0.0)).rgb
					+ texture(u_scene_tex, UV + vec2(0.0, px2.y)).rgb
					+ texture(u_scene_tex, UV - vec2(0.0, px2.y)).rgb) * 0.25;
			scene_c = clamp(scene_c + (scene - s_avg2) * 0.95 * u_scene_boost, 0.0, 1.0);
			vec2 px3 = 32.0 / u_resolution;
			vec3 s_avg3 = (texture(u_scene_tex, UV + vec2(px3.x, 0.0)).rgb
					+ texture(u_scene_tex, UV - vec2(px3.x, 0.0)).rgb
					+ texture(u_scene_tex, UV + vec2(0.0, px3.y)).rgb
					+ texture(u_scene_tex, UV - vec2(0.0, px3.y)).rgb) * 0.25;
			scene_c = clamp(scene_c + (scene - s_avg3) * 0.90 * u_scene_boost, 0.0, 1.0);
			vec3 f_avg = (texture(u_fog_rt, UV + vec2(px.x, 0.0)).rgb
					+ texture(u_fog_rt, UV - vec2(px.x, 0.0)).rgb
					+ texture(u_fog_rt, UV + vec2(0.0, px.y)).rgb
					+ texture(u_fog_rt, UV - vec2(0.0, px.y)).rgb) * 0.25;
			fog_c = max(fog.rgb + (fog.rgb - f_avg) * 0.55 * u_detail_boost, vec3(0.0));
			// 密度细节叠加：256² 密度场比半分辨率雾体更锐。采样偏移取 12px/32px
			// （≈0.7m/2m，2.6/7.7 texel），避开 1 texel 尺度，防止 256² 方格被放大成格纹。
			vec2 dpx = 12.0 / u_resolution;
			vec2 dpx2 = 32.0 / u_resolution;
			vec2 dpx3 = 64.0 / u_resolution;
			float d0 = texture(u_fog_tex, UV).b;
			float d_avg = 0.0;
			if (u_detail_taps > 0.5) {
				d_avg = (texture(u_fog_tex, UV + vec2(dpx.x, 0.0)).b
						+ texture(u_fog_tex, UV - vec2(dpx.x, 0.0)).b
						+ texture(u_fog_tex, UV + vec2(0.0, dpx.y)).b
						+ texture(u_fog_tex, UV - vec2(0.0, dpx.y)).b) * 0.25;
			}
			float d_avg2 = (texture(u_fog_tex, UV + vec2(dpx2.x, 0.0)).b
					+ texture(u_fog_tex, UV - vec2(dpx2.x, 0.0)).b
					+ texture(u_fog_tex, UV + vec2(0.0, dpx2.y)).b
					+ texture(u_fog_tex, UV - vec2(0.0, dpx2.y)).b) * 0.25;
			float d_avg3 = 0.0;
			if (u_detail_taps > 0.5) {
				d_avg3 = (texture(u_fog_tex, UV + vec2(dpx3.x, 0.0)).b
						+ texture(u_fog_tex, UV - vec2(dpx3.x, 0.0)).b
						+ texture(u_fog_tex, UV + vec2(0.0, dpx3.y)).b
						+ texture(u_fog_tex, UV - vec2(0.0, dpx3.y)).b) * 0.25;
			}
			float dens_hp2 = clamp((d0 - d_avg2) * 1.2, -0.5, 0.5);
			if (u_detail_taps > 0.5) {
				float dens_hp = clamp((d0 - d_avg) * 1.4, -0.5, 0.5);
				float dens_hp3 = clamp((d0 - d_avg3) * 1.1, -0.5, 0.5);
				fog_c *= 1.0 + (dens_hp * 0.75 + dens_hp2 * 0.95 + dens_hp3 * 0.95)
						* u_detail_boost;
			} else {
				fog_c *= 1.0 + dens_hp2 * 0.95 * u_detail_boost;
			}
		}
		vec3 col = scene_c * transmittance + fog_c;
		if (u_view_mode == 3) {
			col = fog.rgb;
		}
		col *= 1.0 - dot(UV - 0.5, UV - 0.5) * 0.06;
		out_col = final_color(grade(col), 1.5 / 255.0 * u_dither, frag);
	}
	COLOR = vec4(out_col, 1.0);
}
