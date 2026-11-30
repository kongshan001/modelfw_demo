shader_type canvas_item;
render_mode blend_mix;

// 雷达扫描 + 余辉 —— 全部程序化绘制，无贴图。
// 画布空间：p 以雷达中心为原点、外环半径 = 1，y 轴向上（数学坐标）。
// 扫描角 u_angle 逆时针增长；拖尾取 mod(u_angle - pixel_angle, TAU) 为“落后角”。

// ── 几何（实际像素）──────────────────────────────────────────────
uniform vec2 u_resolution = vec2(1280.0, 720.0);
uniform vec2 u_center = vec2(473.6, 388.8);
uniform float u_radius = 302.4;

// ── 扫描束 / 拖尾 ────────────────────────────────────────────────
uniform float u_time = 0.0;
uniform float u_angle = 0.0;
uniform float u_beam_width = 0.05;
uniform float u_tail_len = 1.05;
uniform float u_tail_width = 0.42;
uniform float u_tail_softness = 0.55;
uniform float u_direction = 1.0;
uniform bool u_tail_on = true;
uniform bool u_local_on = false;

// ── 目标（最多 16 个）────────────────────────────────────────────
uniform int u_target_count = 0;
uniform vec2 u_target_pos[16];
uniform float u_target_glow[16];
uniform float u_target_flash[16];
uniform float u_target_group[16];

// ── 配色 ────────────────────────────────────────────────────────
uniform vec4 u_bg_top : source_color = vec4(0.012, 0.035, 0.050, 1.0);
uniform vec4 u_bg_bottom : source_color = vec4(0.002, 0.008, 0.012, 1.0);
uniform vec4 u_disc : source_color = vec4(0.018, 0.075, 0.080, 1.0);
uniform vec4 u_grid : source_color = vec4(0.20, 0.62, 0.58, 1.0);
uniform vec4 u_beam : source_color = vec4(0.48, 1.0, 0.86, 1.0);
uniform vec4 u_tail : source_color = vec4(0.06, 0.72, 0.56, 1.0);
uniform vec4 u_accent : source_color = vec4(0.72, 1.0, 0.92, 1.0);
uniform vec4 u_group_a : source_color = vec4(0.55, 1.0, 0.84, 1.0);
uniform vec4 u_group_b : source_color = vec4(1.0, 0.82, 0.46, 1.0);
uniform vec4 u_group_c : source_color = vec4(0.74, 0.64, 1.0, 1.0);

float hash21(vec2 v) {
	vec3 p3 = fract(vec3(v.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float wrap_pi(float x) {
	return mod(x + PI, TAU) - PI;
}

float circle_line(float rr, float width_px, float r, float aa) {
	float halfw = max(width_px * 0.5, 0.55) / u_radius;
	return 1.0 - smoothstep(halfw, halfw + aa, abs(r - rr));
}

vec3 group_color(float g) {
	if (g < 0.5) {
		return u_group_a.rgb;
	}
	if (g < 1.5) {
		return u_group_b.rgb;
	}
	return u_group_c.rgb;
}

void fragment() {
	vec2 frag = UV * u_resolution;
	vec2 p = (frag - u_center) / u_radius;
	p.y = -p.y;
	float r = length(p);
	float ang = atan(p.y, p.x);
	float aa = 1.0 / max(u_radius, 1.0);
	float inside = 1.0 - smoothstep(1.0 - aa, 1.0 + aa, r);

	// ── 页面底色：纵向渐变 + 稀疏点阵 + 暗角 ─────────────────────
	vec3 col = mix(u_bg_top.rgb, u_bg_bottom.rgb, smoothstep(0.0, 1.0, UV.y));
	vec2 dot_cell = fract(frag / 28.0) - 0.5;
	float dot_m = 1.0 - smoothstep(0.028, 0.062, length(dot_cell));
	col += u_grid.rgb * dot_m * step(0.62, hash21(floor(frag / 28.0))) * 0.05;
	col *= 1.0 - 0.24 * smoothstep(0.55, 1.15, length((UV - 0.5) * vec2(1.0, 0.82)) * 1.45);

	// ── 雷达盘底色 ───────────────────────────────────────────────
	vec3 disc_col = u_disc.rgb * (0.55 + 0.55 * exp(-r * 1.9));
	col = mix(col, disc_col, inside * 0.86);

	// 外环微光（盘外）
	col += u_beam.rgb * 0.06 * exp(-max(r - 1.0, 0.0) * 16.0) * (1.0 - inside);

	float cross_w = 0.8 / u_radius;
	float cross_x = 1.0 - smoothstep(cross_w, cross_w + aa, abs(p.x));
	float cross_y = 1.0 - smoothstep(cross_w, cross_w + aa, abs(p.y));
	float cross = (cross_x + cross_y) * (1.0 - smoothstep(0.94, 1.0, r));

	// 同心环
	float rings = circle_line(0.25, 1.0, r, aa) * 0.38;
	rings += circle_line(0.50, 1.0, r, aa) * 0.46;
	rings += circle_line(0.75, 1.0, r, aa) * 0.38;
	float rim = circle_line(1.0, 1.8, r, aa);
	float rim_glow = exp(-abs(r - 1.0) * 20.0) * 0.15;

	// 外圈刻度：每 10° 短刻度，每 30° 长刻度
	float tick_step = TAU / 36.0;
	float da_tick = abs(fract((ang + tick_step * 0.5) / tick_step) - 0.5) * tick_step;
	float tick_band = smoothstep(0.925, 0.945, r) * (1.0 - smoothstep(0.975, 0.992, r));
	float ticks = (1.0 - smoothstep(0.0007, 0.0016, da_tick)) * tick_band;
	float major_step = TAU / 12.0;
	float da_major = abs(fract((ang + major_step * 0.5) / major_step) - 0.5) * major_step;
	float majors = (1.0 - smoothstep(0.0012, 0.0026, da_major));
	majors *= smoothstep(0.905, 0.925, r) * (1.0 - smoothstep(0.975, 0.992, r));

	col += u_grid.rgb * (rings + cross * 0.34 + ticks * 0.40 + majors * 0.80);
	col += u_grid.rgb * rim_glow;
	col += u_accent.rgb * rim * 0.55;

	// 盘外元素裁掉，避免画到 UI 区
	float grid_mask = inside;

	// ── 局部坐标视图：随扫描角旋转的网格与 q 轴 ───────────────────
	float local = 0.0;
	if (u_local_on) {
		float ca = cos(-u_angle);
		float sa = sin(-u_angle);
		vec2 q = vec2(ca * p.x - sa * p.y, sa * p.x + ca * p.y);
		vec2 gl = abs(fract(q / 0.25 + 0.5) - 0.5) * 0.25;
		float gridq = (1.0 - smoothstep(0.0, aa * 2.4, gl.x));
		gridq += (1.0 - smoothstep(0.0, aa * 2.4, gl.y));
		local += gridq * 0.095;
		vec2 dirx = vec2(cos(u_angle), sin(u_angle));
		vec2 diry = vec2(-dirx.y, dirx.x);
		float ax = 1.0 - smoothstep(cross_w, cross_w + aa, abs(dot(p, diry)));
		float ay = 1.0 - smoothstep(cross_w, cross_w + aa, abs(dot(p, dirx)));
		local += ax * 0.50 + ay * 0.30;
	}
	col += u_grid.rgb * local * grid_mask;

	// ── 扫光拖尾：落后扫描角的扇形，按指数 + 截断双重渐隐 ────────
	float tail = 0.0;
	if (u_tail_on) {
		float behind = mod(u_direction * (u_angle - ang), TAU);
		float len = max(u_tail_len, 0.001);
		float soft = clamp(u_tail_softness, 0.05, 1.0);
		float decay_len = clamp(u_tail_width, 0.02, len);
		float fade = exp(-behind / decay_len);
		float cut = 1.0 - smoothstep(len * (0.60 + 0.24 * soft), len, behind);
		tail = fade * cut;
		tail *= smoothstep(0.0, 0.10, r) * (1.0 - smoothstep(0.90, 1.0, r));
		tail *= 0.55 + 0.45 * soft;
	}
	col += u_tail.rgb * tail * 0.42;

	// ── 扫描束：角度窗口（平滑边缘）+ 恒定像素宽的中心亮线 ────────
	float d_ang = abs(wrap_pi(ang - u_angle));
	float bw = max(u_beam_width, 0.001);
	float beam = exp(-pow(d_ang / bw, 2.0) * 1.8);
	beam += exp(-d_ang / (bw * 2.4)) * 0.34;
	beam *= smoothstep(0.0, 0.05, r) * (1.0 - smoothstep(0.955, 1.0, r));
	vec2 dir = vec2(cos(u_angle), sin(u_angle));
	float perp = abs(dot(p, vec2(-dir.y, dir.x)));
	float along = dot(p, dir);
	float core_line = (1.0 - smoothstep(0.0014, 0.0034, perp));
	core_line *= smoothstep(0.0, 0.03, along) * (1.0 - smoothstep(0.94, 1.0, r));
	beam += core_line * 0.85;
	col += u_beam.rgb * beam * 0.92 * grid_mask;

	// ── 目标 blip：组形状 / 命中闪光 / exp 余辉 ───────────────────
	vec3 blips = vec3(0.0);
	for (int i = 0; i < 16; i++) {
		if (i >= u_target_count) {
			break;
		}
		vec2 d = p - u_target_pos[i];
		float g = u_target_group[i];
		vec3 gc = group_color(g);
		float dist = length(d);
		float shape = dist;
		if (g > 0.5 && g < 1.5) {
			shape = (abs(d.x) + abs(d.y)) * 0.72;
		} else if (g > 1.5) {
			shape = abs(dist - 0.016) + 0.0045;
		}
		float glow = clamp(u_target_glow[i], 0.0, 1.0);
		float flash = clamp(u_target_flash[i], 0.0, 1.0);
		float core = 1.0 - smoothstep(0.008, 0.017, shape);
		float idle = (1.0 - smoothstep(0.0018, 0.0055, abs(dist - 0.030))) * 0.20;
		idle *= 0.72 + 0.28 * sin(u_time * 2.0 + float(i) * 1.7);
		float halo = exp(-dist * 19.0) * (0.08 + 1.15 * glow);
		float glow_disc = (1.0 - smoothstep(0.018, 0.050 + glow * 0.03, dist)) * glow * 0.30;
		float pulse_r = 0.034 + (1.0 - flash) * 0.105;
		float pulse = 1.0 - smoothstep(0.0025, 0.0090, abs(dist - pulse_r));
		pulse *= flash;
		float b = core * (0.24 + 1.35 * glow) + idle + halo + glow_disc + pulse;
		blips += gc * b;
	}
	col += blips * grid_mask;

	// ── 中心点（画在光束与 blip 之上）────────────────────────────
	float center_dot = 1.0 - smoothstep(0.009, 0.017, r);
	float center_ring = circle_line(0.045, 1.0, r, aa) * 0.45;
	col += u_accent.rgb * (center_dot * 0.95 + center_ring) * grid_mask;

	// 轻微胶片颗粒，抑制大面积渐变的色带
	col += (hash21(frag + vec2(17.0, 31.0)) - 0.5) * 0.006;

	COLOR = vec4(col, 1.0);
}
