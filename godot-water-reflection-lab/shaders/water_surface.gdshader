shader_type canvas_item;
render_mode blend_mix, unshaded;

// 水面三层：
//   1) 底色 + 深度渐变 + 两层慢漂的 -12% 深色层（视频：深浅 -12%，两层各自漂）
//   2) 22×11 世界像素网格的波纹（六成格子一道波，4s 生灭）+ 小波纹 + 扰动场高光
//   3) 高光 / 岸边泡沫白边 / 水面白色闪片
// 倒影四步：
//   1) 镜像 RT（ReflectionRig 的 320×180 相机）         u_refl_flip
//   2) 波纹法线/扰动场扰动 UV（行摆动 0.6+0.4 sin，≤2.4px） u_refl_wobble
//   3) 岸线/深度遮罩（浅水与岸边收敛）                    u_refl_mask
//   4) 水色 12% 混色 + 不透明度 + 菲涅尔/距离淡出          u_refl_tint
// 调试：u_debug 1=水掩码 2=深度 3=扰动法线 4=倒影 RT 原图

uniform sampler2D u_field : filter_linear, repeat_disable;
uniform sampler2D u_distort : filter_linear, repeat_disable;
uniform sampler2D u_reflection : filter_nearest, repeat_disable;

uniform vec2 u_world_size = vec2(1280.0, 720.0);
uniform float u_time = 0.0;

uniform bool u_layer_base = true;
uniform bool u_layer_waves = true;
uniform bool u_layer_foam = true;

uniform bool u_refl_flip = true;
uniform bool u_refl_wobble = true;
uniform bool u_refl_mask = true;
uniform bool u_refl_tint = true;

uniform float u_wave_speed = 1.0;
uniform float u_distort_strength = 1.0;
uniform float u_refl_opacity = 0.72;
uniform float u_ripple_scale = 1.0;
uniform float u_wave_density = 0.48;
uniform float u_night = 0.0;
uniform int u_debug = 0;

uniform vec4 u_shallow : source_color = vec4(0.46, 0.85, 0.81, 1.0);
uniform vec4 u_mid : source_color = vec4(0.16, 0.70, 0.71, 1.0);
uniform vec4 u_deep : source_color = vec4(0.09, 0.45, 0.56, 1.0);
uniform vec4 u_night_mid : source_color = vec4(0.09, 0.36, 0.47, 1.0);
uniform vec4 u_foam : source_color = vec4(0.86, 0.97, 0.94, 1.0);
uniform vec4 u_spark : source_color = vec4(0.95, 1.0, 1.0, 1.0);
uniform vec4 u_tint : source_color = vec4(0.18, 0.55, 0.61, 1.0);
uniform vec4 u_refl_deep : source_color = vec4(0.06, 0.24, 0.31, 1.0);

varying vec2 v_world;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash12(i);
	float b = hash12(i + vec2(1.0, 0.0));
	float c = hash12(i + vec2(0.0, 1.0));
	float d = hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm2(vec2 p) {
	return vnoise(p) * 0.65 + vnoise(p * 2.03 + 17.1) * 0.35;
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 fuv = v_world / u_world_size;
	vec4 field = texture(u_field, fuv);
	float dither = hash12(floor(v_world)) - 0.5;
	float mask = smoothstep(0.46, 0.54, field.r + dither * 0.10);

	// 扰动场 + 梯度（点击/雨滴/鱼/角色）。
	float dist_texel_x = 1.0 / 160.0;
	float dist_texel_y = 1.0 / 90.0;
	float dh = texture(u_distort, fuv).r;
	float dhl = texture(u_distort, fuv - vec2(dist_texel_x, 0.0)).r;
	float dhr = texture(u_distort, fuv + vec2(dist_texel_x, 0.0)).r;
	float dhu = texture(u_distort, fuv - vec2(0.0, dist_texel_y)).r;
	float dhd = texture(u_distort, fuv + vec2(0.0, dist_texel_y)).r;
	vec2 grad = vec2(dhr - dhl, dhd - dhu) * 2.0;
	vec3 n_dist = normalize(vec3(-grad.x, -grad.y, 1.0));

	if (u_debug == 1) {
		COLOR = vec4(vec3(field.r), 1.0);
	} else if (u_debug == 2) {
		vec3 dc = mix(vec3(0.02, 0.10, 0.16), vec3(0.55, 0.95, 0.90), field.g);
		COLOR = vec4(dc, 1.0);
	} else if (u_debug == 3) {
		COLOR = vec4(grad.x * 0.5 + 0.5, grad.y * 0.5 + 0.5, 0.5, 1.0);
	} else if (mask < 0.01) {
		COLOR = vec4(0.0);
	} else {
		float depth = clamp(field.g, 0.0, 1.0);
		float flow_speed = field.b * 26.0;
		float flow_angle = field.a * 6.2831853 - 3.14159265;
		vec2 flow_dir = vec2(cos(flow_angle), sin(flow_angle));
		float t = u_time * u_wave_speed;
		vec2 p = v_world - flow_dir * (flow_speed * t * 0.55);

		// ── 第 1 层：底色 + 深度渐变 + 深浅漂移 ──────────────────────
		vec3 mid = mix(u_mid.rgb, u_night_mid.rgb, u_night);
		vec3 water = mix(u_shallow.rgb, mid, smoothstep(0.0, 0.36, depth));
		water = mix(water, u_deep.rgb, smoothstep(0.30, 0.92, depth));
		float n1 = fbm2(p * 0.010 + vec2(t * 0.020, -t * 0.013));
		float band1 = 0.5 + 0.5 * sin(p.x * 0.031 - p.y * 0.017 + t * 0.30 + n1 * 5.0);
		float dark1 = smoothstep(0.34, 0.86, n1 * 0.62 + band1 * 0.38);
		float n2 = fbm2(p * 0.021 - vec2(t * 0.043, t * 0.011));
		float band2 = 0.5 + 0.5 * sin(p.y * 0.041 + p.x * 0.012 - t * 0.52 + n2 * 4.0);
		float dark2 = smoothstep(0.40, 0.90, n2 * 0.55 + band2 * 0.45);
		vec3 dark_tone = water * 0.88;
		if (u_layer_base) {
			water = mix(water, dark_tone, dark1 * 0.55);
			water = mix(water, dark_tone, dark2 * 0.28);
			water = mix(water, u_deep.rgb, u_night * 0.35);
		}

		vec3 col = vec3(0.0);
		float alpha = 0.0;
		if (u_layer_base) {
			col = water;
			alpha = mix(0.80, 0.94, depth);
		}

		// ── 倒影（四步） ─────────────────────────────────────────────
		vec4 refl = vec4(0.0);
		if (u_refl_flip) {
			vec2 ruv = SCREEN_UV;
			if (u_refl_wobble) {
				float wob = 2.4 * (0.6 * sin(v_world.y * 0.045 + t * 1.8)
						+ 0.4 * sin(v_world.y * 0.11 - t * 2.4));
				vec2 off = vec2(wob + grad.x * 26.0, grad.y * 12.0) * u_distort_strength;
				// RT 320×180：对齐到 2 个内部像素（=1 个 RT texel），保持像素感。
				off = floor(off / 2.0 + 0.5) * 2.0;
				ruv += off * SCREEN_PIXEL_SIZE;
			}
			refl = texture(u_reflection, ruv);
		}
		if (refl.a > 0.004) {
			vec3 rc = refl.rgb;
			float ra = refl.a;
			if (u_refl_tint) {
				rc = mix(rc, u_tint.rgb, 0.12) * 0.96;
				rc = mix(rc, u_refl_deep.rgb, smoothstep(0.4, 1.0, depth) * 0.22);
				ra *= u_refl_opacity;
				// 伪菲涅尔：用扰动法线 + 屏幕外倾角；掠射处反射更强。
				vec3 V = normalize(vec3((SCREEN_UV - 0.5) * 0.9, 1.0));
				float fres = pow(1.0 - clamp(dot(n_dist, V), 0.0, 1.0), 2.0);
				ra *= clamp(0.72 + fres * 1.05, 0.0, 1.0);
			} else {
				ra *= 0.95;
			}
			if (u_refl_mask) {
				float shore_cut = smoothstep(0.0, 0.014, depth);
				float dist_fade = 1.0 - smoothstep(0.34, 0.98, depth) * 0.72;
				ra *= shore_cut * dist_fade;
			}
			ra = clamp(ra, 0.0, 0.92);
			col = mix(col, rc, ra);
			alpha = max(alpha, ra);
		}

		if (u_debug == 4) {
			COLOR = refl.a > 0.004 ? vec4(refl.rgb, 1.0) : vec4(0.0);
		} else {
			// ── 第 2 层：22×11 网格波纹 + 小涟漪 ─────────────────────
			vec2 cell = vec2(26.0, 13.0) * max(0.30, u_ripple_scale);
			vec2 q = p / cell;
			vec2 cid = floor(q);
			vec2 local = fract(q);
			float h1 = hash12(cid + 7.0);
			float active = step(h1, u_wave_density);
			float phase = fract(t / 4.0 + hash12(cid + 3.0));
			float env = sin(phase * PI);
			float yline = 0.5 + 0.15 * sin((local.x + phase) * 9.4248 + h1 * 6.2832);
			float hs = hash12(cid + 11.0);
			float dstart = 0.12 + hs * 0.24;
			float dlen = 0.26 + hs * 0.34;
			float dash = (1.0 - smoothstep(0.03, 0.13, abs(local.y - yline)))
					* smoothstep(dstart - 0.02, dstart + 0.06, local.x)
					* (1.0 - smoothstep(dstart + dlen, dstart + dlen + 0.08, local.x));
			dash *= active * env;
			float ring_phase = fract(t / 4.0 + hash12(cid + 9.0));
			float rd = length(local - vec2(0.5));
			float ring = (1.0 - smoothstep(0.010, 0.055, abs(rd - ring_phase * 0.30)))
					* (1.0 - ring_phase) * step(0.78, hash12(cid + 13.0));
			float waves_alpha = max(dash * 0.30, ring * 0.24);
			vec3 wave_col = mix(mid, vec3(0.86, 0.98, 0.96), 0.45);
			float ring_hi = smoothstep(0.62, 0.86, dh);
			vec3 L = normalize(vec3(-0.35, -0.55, 0.75));
			vec3 H = normalize(L + vec3(0.0, 0.0, 1.0));
			float spec = pow(max(dot(n_dist, H), 0.0), 34.0);
			if (u_layer_waves) {
				col = mix(col, wave_col, waves_alpha);
				alpha = max(alpha, waves_alpha * 0.92);
				col = mix(col, u_spark.rgb, ring_hi * 0.20);
				alpha = max(alpha, ring_hi * 0.30);
				col = mix(col, u_spark.rgb, spec * 0.22);
			}

			// ── 第 3 层：岸边泡沫白边 + 高光闪片 ─────────────────────
			if (u_layer_foam) {
				float shore = 1.0 - smoothstep(0.0, 0.11, depth);
				float foam_n = vnoise(vec2(p.x * 0.085, p.y * 0.13) + vec2(t * 0.55, -t * 0.18));
				float foam = shore * smoothstep(0.42, 0.86, foam_n + 0.20 * sin(p.x * 0.41 + t * 1.2));
				float edge_line = 1.0 - smoothstep(0.0, 0.035, depth);
				col = mix(col, u_foam.rgb, edge_line * 0.72);
				alpha = max(alpha, edge_line * 0.92);
				col = mix(col, u_foam.rgb, foam * 0.60);
				alpha = max(alpha, foam * 0.80);
				// 稀疏白色闪片（水面小横杠）。
				vec2 sc = floor(p / vec2(9.0, 5.0));
				float sh = hash12(sc + 41.0);
				float tw = 0.5 + 0.5 * sin(t * 2.6 + sh * 12.6);
				float s_local = fract(p / vec2(9.0, 5.0)).y;
				float spark = step(0.976, sh) * tw
						* (1.0 - smoothstep(0.0, 0.09, abs(s_local - 0.5)))
						* (1.0 - smoothstep(0.30, 0.75, fract(p.x / 9.0)));
				spark *= mix(0.35, 1.0, shore);
				col = mix(col, u_spark.rgb, spark * 0.9);
				alpha = max(alpha, spark * 0.9);
			}

			alpha = clamp(alpha, 0.0, 0.97);
			COLOR = vec4(col, alpha * mask);
		}
	}
}
