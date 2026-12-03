shader_type canvas_item;
render_mode unshaded, blend_disabled;

// 半分辨率雾体 pass（默认 640×360）：在 y∈[0, maxHeight] 薄板里 raymarch，
// 读取俯视仿真纹理的密度，按高度带衰减与 Beer–Lambert 积分。
// 输出 RGBA：RGB = 入散射颜色（已乘 1-T），A = 透射率 T。
// 全分辨率合成在 ground_fog_composite.gdshader 中做：scene*T + RGB。
// 该 pass 不使用屏幕深度，GL Compatibility 可用。

uniform sampler2D u_fog_tex : filter_linear, repeat_disable;
// 中层/上层密度（B=中层，A=上层；T-20261202-002 §3.5）。
uniform sampler2D u_layer_tex : filter_linear, repeat_disable;
uniform float u_layer_mid_h = 1.9;
uniform float u_layer_top_h = 3.5;
uniform float u_layer_soft = 0.45;
uniform vec3 u_cam_pos;
uniform vec3 u_cam_forward = vec3(0.0, -0.4, -1.0);
uniform vec3 u_cam_right = vec3(1.0, 0.0, 0.0);
uniform vec3 u_cam_up = vec3(0.0, 0.92, 0.0);
uniform float u_tan_half_fov = 0.51;
uniform float u_aspect = 1.7778;
uniform vec2 u_world_origin = vec2(-36.0, -36.0);
uniform float u_world_size = 72.0;

uniform float u_max_height = 5.2;
uniform float u_density = 0.65;
uniform float u_extinction = 0.65;
// 关键：GL Compatibility 的 canvas pass 按 sRGB 直出（实测 screen = scene_sRGB*T + scatter），
// 因此这里写目标显示色，而不是线性值。T-20261203-002：低 #AEB9B7（L*74）/ 高 #BCC6C4（L*79）。
uniform vec3 u_color_low : source_color = vec3(0.682, 0.725, 0.718);
uniform vec3 u_color_high : source_color = vec3(0.737, 0.776, 0.769);
uniform float u_color_lift = 0.0;

uniform vec3 u_sun_dir = vec3(-0.45, 0.35, 0.82);
uniform vec3 u_sun_color : source_color = vec3(0.949, 0.890, 0.788);  // #F2E3C9 暖白
uniform float u_sun_strength = 0.15;
uniform float u_sun_phase = 5.0;   // 相位指数（T-20261203-002：7→5，雾顶/受光面更软）
uniform vec4 u_lamps[6];
uniform int u_lamp_count = 0;
// 灯色目标 #E8C9A8（sRGB）；强度 1.25→0.10，只保留很弱的暖池。
uniform vec3 u_lamp_color : source_color = vec3(0.91, 0.79, 0.66);
uniform float u_lamp_strength = 0.10;

uniform int u_steps = 24;
uniform int u_detail = 1;
uniform float u_detail_amount = 0.45;
uniform float u_noise_scale = 0.9;
uniform vec2 u_wind = vec2(0.62, 0.18);
uniform float u_time = 0.0;
// T-20261202-003：体积细节随机扰动（时变域漂移 + 密度微闪，见 TECH §3.6）。
uniform float u_perturb = 1.0;
uniform float u_perturb_scale = 1.0;
uniform float u_perturb_freq = 1.0;
uniform float u_perturb_time = 0.0;
uniform float u_perturb_seed = 20261202.0;
uniform vec2 u_resolution = vec2(640.0, 360.0);
uniform float u_enabled = 1.0;

const float SLAB_FLOOR = 0.035;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash12(i);
	float b = hash12(i + vec2(1.0, 0.0));
	float c = hash12(i + vec2(0.0, 1.0));
	float d = hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// 时变细节：twist/drift 每像素在 raymarch 前算一次（避免每步 2 次 sin/cos）。
float detail_noise(vec3 p, vec2 twist, vec2 drift) {
	vec2 q = p.xz * u_noise_scale * 0.45 + vec2(p.y * 1.15);
	q += u_wind * u_time * 0.045 + twist + drift;
	float n = 0.0;
	float amp = 0.55;
	if (u_detail >= 1) {
		n += vnoise(q) * amp;
		q = q * 2.07 + vec2(7.1, 3.3);
		amp *= 0.5;
	}
	if (u_detail >= 2) {
		n += vnoise(q) * amp;
	}
	return n;
}

// 稳定 4×4 Bayer（无时间项）：半分辨率放大后仍是固定细纹，不会闪。
float bayer2(vec2 a) {
	a = floor(a);
	return fract(a.x / 2.0 + a.y * a.y * 0.75);
}

float bayer4(vec2 a) {
	return bayer2(0.5 * a) * 0.25 + bayer2(a);
}

void fragment() {
	if (u_enabled < 0.5) {
		COLOR = vec4(0.0, 0.0, 0.0, 1.0);
	} else {
		vec2 frag = UV * u_resolution;
		vec2 ndc = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
		vec3 rd = normalize(u_cam_forward
				+ u_cam_right * (ndc.x * u_tan_half_fov * u_aspect)
				+ u_cam_up * (ndc.y * u_tan_half_fov));
		vec3 ro = u_cam_pos;

		float y0 = SLAB_FLOOR;
		float y1 = max(u_max_height, y0 + 0.05);
		float t_enter = 0.0;
		float t_exit = 140.0;
		bool inside = ro.y >= y0 && ro.y <= y1;
		if (abs(rd.y) < 0.00035) {
			if (!inside) {
				t_exit = -1.0;
			}
		} else {
			float ta = (y0 - ro.y) / rd.y;
			float tb = (y1 - ro.y) / rd.y;
			t_enter = max(t_enter, min(ta, tb));
			t_exit = min(t_exit, max(ta, tb));
		}
		float slab_len = t_exit - t_enter;
		if (slab_len <= 0.0) {
			COLOR = vec4(0.0, 0.0, 0.0, 1.0);
		} else {
			int steps = clamp(u_steps, 6, 48);
			float step_len = slab_len / float(steps);
			// 稳定 4×4 Bayer 只打散积分量化；固定图案随半分辨率放大，不随时间闪烁。
			float jitter = (bayer4(frag) - 0.5) * step_len * 0.7;
			float t = t_enter + step_len * 0.5 + jitter;

			float transmittance = 1.0;
			vec3 scatter = vec3(0.0);
			float phase = pow(max(dot(rd, u_sun_dir), 0.0), u_sun_phase);
			// 分层纹理每 3 步采样一次（层场平滑，隔步复用不产生可见跳变；省 ~2/3 额外 fetch）。
			vec4 layer_s = vec4(0.0);

			// 灯池在薄板内变化很小：整条射线只算一次（原为每步 × 每灯 exp）。
			vec3 lamp_mid = ro + rd * (t_enter + slab_len * 0.5);
			vec3 lamp_add = vec3(0.0);
			for (int j = 0; j < 6; j++) {
				if (j >= u_lamp_count) {
					break;
				}
				vec3 dl = lamp_mid - u_lamps[j].xyz;
				float glow = exp(-dot(dl, dl) * u_lamps[j].w);
				lamp_add += u_lamp_color * glow * u_lamp_strength;
			}

			// 体积级大尺度密度扰动（T-20261203-002 / brief P0-3）：~20m 团块 + 第二 octave，
			// 每像素一次；与近地密度场同世界坐标，慢速演化，中/上层幅度 ×0.6。
			// 尺度 0.075→0.05、时间 0.55/0.42→0.016/0.012（0.3–0.4 m/s）、幅度 0.30→0.50；
			// 加原地 warp ±0.12（0.05–0.10Hz）；微闪/detail twist/drift 同步降高频。
			float vol_mod = 1.0;
			vec2 detail_twist = vec2(0.0);
			vec2 detail_drift = vec2(0.0);
			// 柱状雾纹理（T-20261203-002 S 档补充）：沿视线方向一致的 3–6m 密度叶瓣。
			// 3D detail 噪声沿 y 去相关，ray 积分会把它平均掉；这里用 xz-only 噪声，
			// 让雾团内部有可读的叶瓣/边缘（局部对比 + 25% 缩略图），且不随时间闪烁。
			float col_tex = 0.0;
			if (u_perturb > 0.001) {
				float pt = u_perturb_time;
				// T-20261203-007（M 续跑）：大团尺度 0.05→0.095（≈10.5m，与覆盖 mask/扰动
				// 对齐进 150–220px 门禁）、漂移 0.040/0.030（≈0.42/0.32 m/s）、warp 0.10/0.083；
				// 幅度 0.55/0.18→0.20/0.05（带通 14%→5–6%，时间尺度保持 0.7–0.9s）；
				// T-20261203-007 续调：漂移 0.100/0.075→0.150/0.110（≈1.58/1.16 m/s，
				// 全局时间序列相关时间 1.2→0.8–0.9s）。
				vec2 vq = lamp_mid.xz * (0.095 * u_perturb_scale)
						+ vec2(pt * 0.150, -pt * 0.110) * u_perturb_freq
						+ vec2(u_perturb_seed * 0.37);
				vec2 vw = vec2(vnoise(vq * 0.6 + vec2(1.7, 9.2) + vec2(pt * 0.18, 0.0)),
						vnoise(vq * 0.6 + vec2(-4.1, 3.3) + vec2(0.0, -pt * 0.145))) - 0.5;
				float n1 = vnoise(vq + vw * 0.16);                    // warp ±0.08（噪声坐标）
				float n2 = vnoise(vq * 2.1 + vec2(7.1, 3.3) - vw * 0.16);
				vol_mod = 1.0 + u_perturb * (0.16 * (n1 - 0.5) * 2.0
						+ 0.05 * (n2 - 0.5) * 2.0);
				detail_twist = vec2(sin(pt * 0.50 + lamp_mid.z * 0.15
						+ u_perturb_seed * 0.11),
						cos(pt * 0.40 + lamp_mid.x * 0.13
						+ u_perturb_seed * 0.17)) * (0.65 * u_perturb_scale);
				detail_drift = vec2(pt * 0.16, -pt * 0.12) * u_perturb_freq;
				// T-20261203-005（M）：柱状纹理保留 3–6m 主叶瓣，但压低 1.5m/1m 细 octave
				// （0.35/0.45→0.42/0.22），配合 detail 增益 5.0→3.6，减少“脏斑/沙沙”。
				// T-20261203-007：时间 0.025/0.018→0.035/0.025（≈0.22/0.16 m/s，叶瓣原地卷曲）。
				vec2 cq = lamp_mid.xz * (u_noise_scale * 0.35)
						+ vec2(pt * 0.035, -pt * 0.025);
				// T-20261203-007：细 octave 0.42/0.30→0.28/0.16；增益 5.0→3.6（注释与代码对齐）。
				col_tex = (vnoise(cq) - 0.5) * 0.70
						+ (vnoise(cq * 2.1 + vec2(3.7, 8.1)) - 0.5) * 0.28
						+ (vnoise(cq * 3.2 + vec2(11.3, -4.7)) - 0.5) * 0.16;
			}

			for (int i = 0; i < 48; i++) {
				if (i >= steps || transmittance < 0.012) {
					break;
				}
				vec3 p = ro + rd * t;
				float h = clamp((p.y - y0) / (y1 - y0), 0.0, 1.0);
				float profile = 1.0 - smoothstep(0.0, 1.0, h);
				// 顶部 6% 柔化，避免低机位看到一条平直雾顶。
				profile *= 1.0 - smoothstep(0.94, 1.0, h);
				profile *= mix(1.0, 0.88, smoothstep(0.0, 0.08, h));

				vec2 suv = (p.xz - u_world_origin) / u_world_size;
				vec2 warp = vec2(0.0);
				float dn = 0.0;
				if (u_detail > 0 || u_perturb > 0.001) {
					dn = detail_noise(p, detail_twist, detail_drift);
					if (u_detail > 0) {
						float dn2 = vnoise(p.xz * u_noise_scale * 0.72
								+ vec2(p.y * 1.35) + vec2(-3.7, 5.1));
						warp = (vec2(dn, dn2) - 0.5) * 0.012;
					}
				}
				vec4 near_s = texture(u_fog_tex,
						clamp(suv + warp, vec2(0.0015), vec2(0.9985)));
				float near_d = near_s.b;
				// A = 尾流卷吸年龄；在未加色前把尾流带压暗 4%（brief P0-4 的“冷影”），
				// 密度差小时也能读出方向。只作用于近地权重。
				float near_wake = near_s.a;
				if (i % 3 == 0) {
					// 中/上层由独立仿真驱动（更慢的漂移/输运），这里只做轻度 UV 扰动。
					layer_s = texture(u_layer_tex,
							clamp(suv + warp * 1.25, vec2(0.0015), vec2(0.9985)));
				}
				// 层间权重：以世界高度 + 细节噪声扰动分界（避免平直层缝），
				// 三层权重和为 1；层密度已在中/上层仿真里按参数缩放。
				float y_wave = p.y + (dn - 0.5) * 0.55;
				float w_mid = smoothstep(u_layer_mid_h - u_layer_soft,
						u_layer_mid_h + u_layer_soft, y_wave);
				float w_top = smoothstep(u_layer_top_h - u_layer_soft,
						u_layer_top_h + u_layer_soft, y_wave);
				float layer_d = near_d * (1.0 - w_mid)
						+ w_mid * mix(layer_s.b, layer_s.a, w_top);
				float density = layer_d;
				if (u_detail > 0) {
					// 上层细节略弱，形成“近地细密、上层薄而缓”的层感。
					float detail_amt = u_detail_amount * (1.0 - 0.35 * w_top);
					density *= mix(1.0, clamp(0.25 + 1.50 * dn, 0.0, 1.8), detail_amt);
				}
				// 随机密度微闪：近地强、上层弱（T-20261203-007：0.06/0.05→0.04/0.03），
				// 随扰动时间缓慢起伏；只做呼吸，不抢大尺度翻涌。
				if (u_perturb > 0.001) {
					density *= 1.0 + u_perturb * mix(0.04, 0.03, w_mid) * (dn - 0.5);
				}
				// 柱状纹理乘到整列密度：幅度随 detail 参数（默认 0.55 → ±~28%）。
				density *= max(0.12, 1.0 + col_tex * (3.6 * u_detail_amount));
				density = clamp(density * profile, 0.0, 1.6);
				density *= mix(vol_mod, 1.0 + (vol_mod - 1.0) * 0.6, w_mid);

				vec3 fog_col = mix(u_color_low, u_color_high, h) + vec3(u_color_lift);
				// 层间微 tonal 分离：中层略沉、上层略亮（±4%/2.5%，软过渡，不改变整体雾色）。
				fog_col *= mix(1.0, 0.96, w_mid * (1.0 - w_top));
				fog_col *= mix(1.0, 1.025, w_top);
				// T-20261203-005（M / brief P1-2）：雾受光近似。
				// 本机 GL Compatibility 直接光≈0，用两个解析项代替：天光高度项 + 低角度太阳
				// 前向散射（phase）；再加一条沿太阳方位的 15–20m 软“光幕”，只做加色，
				// 不依赖屏幕深度/体积光，成本为每像素 1 次 vnoise。
				float sky_amb = mix(0.35, 0.75, h);
				fog_col += u_sun_color * u_sun_strength * (0.30 + 0.55 * phase) * sky_amb;
				vec2 sun_xz = normalize(u_sun_dir.xz);
				vec2 sun_perp = vec2(-sun_xz.y, sun_xz.x);
				float curtain = vnoise(vec2(dot(lamp_mid.xz, sun_perp) * 0.055
						+ u_perturb_time * 0.010,
						dot(lamp_mid.xz, sun_xz) * 0.018));
				curtain = smoothstep(0.55, 0.92, curtain);
				fog_col += u_sun_color * (u_sun_strength * 0.25 * curtain);
				fog_col += lamp_add;
				// 受光介质近似：厚处更亮、薄处略沉（0.90–1.12）；本机 GL 直接光≈0 时，
				// 这是雾的“光照出口”，不依赖场景方向光。厚/薄取样目标差 ≥8 L*。
				fog_col *= mix(0.84, 1.14, clamp(density * 1.15, 0.0, 1.0));
				// 尾流带冷影（仅近地）：fog_col ×0.96（T-20261203-007：0.92→0.96，尾流 ΔL* 收回 −5…−8）。
				fog_col *= 1.0 - 0.020 * clamp(near_wake, 0.0, 1.0) * (1.0 - w_mid);

				float sigma = density * u_density * u_extinction;
				float step_t = exp(-sigma * step_len);
				scatter += transmittance * fog_col * (1.0 - step_t);
				transmittance *= step_t;
				t += step_len;
			}
			COLOR = vec4(scatter, clamp(transmittance, 0.0, 1.0));
		}
	}
}
