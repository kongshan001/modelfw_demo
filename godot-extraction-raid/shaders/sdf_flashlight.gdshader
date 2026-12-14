shader_type canvas_item;
// 2D SDF 手电筒 + 软阴影（T-20261215-004）
// 单 pass 全屏覆盖：每像素朝玩家手电方向做距离场安全圆步进（Ray Marching），
// 用 k·h/t 记录整条光路上擦墙最险的一步，产生近实远柔的半影；
// 保留暮色遮罩 / 3 灯池 / 撤离光 / 暗角 / 信号扫描带。旧 dusk_overlay 通过 F2 A/B 切换。
// debug_mode：0 正常 / 1 SDF 距离场 / 2 360° 软阴影可见度 / 3 手电光锥与半影

uniform sampler2D sdf_tex : filter_linear, repeat_disable;
uniform vec2 world_size = vec2(2400.0, 1500.0);
uniform vec2 view_center = vec2(1200.0, 750.0);
uniform vec2 view_span = vec2(1024.0, 576.0);
uniform vec2 player_pos = vec2(300.0, 760.0);
uniform vec2 aim_dir = vec2(1.0, 0.0);
uniform float flash_on = 1.0;
uniform float cone_half = 0.60;
uniform float cone_range = 500.0;
uniform float penumbra_k = 12.0;
uniform int march_steps = 32;
uniform float sdf_max_dist = 256.0;
uniform float darkness = 0.70;
uniform float vignette = 0.30;
uniform float sweep_speed = 0.045;
uniform vec2 lamp0_world = vec2(-9999.0);
uniform vec2 lamp1_world = vec2(-9999.0);
uniform vec2 lamp2_world = vec2(-9999.0);
uniform vec2 extract_world = vec2(-9999.0);
uniform float extract_power = 0.0;
uniform int debug_mode = 0;
uniform vec4 dusk_color : source_color = vec4(0.065, 0.055, 0.15, 1.0);
uniform vec4 beam_color : source_color = vec4(1.0, 0.86, 0.64, 1.0);

const float START_OFFSET = 8.0;
const float EPS_D = 2.0;
const float MIN_STEP = 3.0;
const float SAFETY = 0.85;

float sdf_at(vec2 p) {
	float r = texture(sdf_tex, p / world_size).r;
	return (r - 0.5) * 2.0 * sdf_max_dist;
}

// 安全圆步进：每步跳 h（安全半径），并记录 k*h/t 的最小值作为软阴影可见度。
float raymarch_vis(vec2 ro, vec2 light_pos) {
	float max_dist = length(light_pos - ro);
	if (max_dist < 0.001) {
		return 1.0;
	}
	vec2 rd = (light_pos - ro) / max_dist;
	float res = 1.0;
	float t = START_OFFSET;
	int steps = min(march_steps, 64);
	for (int i = 0; i < steps; i++) {
		if (t >= max_dist) {
			break;
		}
		float h = sdf_at(ro + rd * t);
		if (h < EPS_D) {
			return 0.0;
		}
		res = min(res, penumbra_k * h / t);
		t += clamp(h * SAFETY, MIN_STEP, max_dist - t);
	}
	return clamp(res, 0.0, 1.0);
}

// 扇形光锥：smoothstep 柔边 + 平方反比距离衰减（沿用课程参数结构）。
float spot_cone(vec2 p, vec2 lpos, vec2 ldir, float half_ang, float range) {
	vec2 v = p - lpos;
	float d = length(v);
	float c = dot(v / max(d, 1e-4), ldir);
	float cone = smoothstep(cos(half_ang), cos(half_ang * 0.52), c);
	float falloff = 1.0 / (1.0 + d * d * (2.6 / max(range * range, 0.2)));
	return cone * falloff;
}

float pool_world(vec2 p, vec2 lp, float radius) {
	if (lp.x < -1000.0) {
		return 0.0;
	}
	return 1.0 - smoothstep(24.0, radius, length(p - lp));
}

float hash12(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 p = view_center + (UV - 0.5) * view_span;
	float d_pixel = sdf_at(p);
	float plen = length(p - player_pos);
	float cone = 0.0;
	if (flash_on > 0.5) {
		cone = spot_cone(p, player_pos, aim_dir, cone_half, cone_range);
	}
	float halo = exp(-plen / 100.0) * (0.45 * flash_on + 0.10) * (1.0 - smoothstep(120.0, 200.0, plen));

	bool need_ray = (debug_mode == 2 || debug_mode == 3) || (debug_mode == 0 && (cone > 0.002 || halo > 0.006));
	float vis = 0.0;
	if (need_ray && d_pixel > 0.0) {
		vis = raymarch_vis(p, player_pos);
	}

	vec3 out_col = vec3(0.0);
	float out_alpha = 1.0;
	if (debug_mode == 1) {
		// SDF 距离场：墙内暗色，墙外青蓝同心等值线
		float rings = 0.5 + 0.5 * cos(d_pixel * 0.09);
		vec3 col = mix(vec3(0.06, 0.14, 0.22), vec3(0.18, 0.52, 0.68), rings * 0.65);
		col = d_pixel < 0.0 ? vec3(0.025, 0.035, 0.05) : col;
		col = mix(col, vec3(1.0, 0.86, 0.64), 1.0 - smoothstep(5.0, 11.0, plen));
		col = mix(col, vec3(0.37, 0.89, 0.75), (1.0 - smoothstep(2.0, 3.5, abs(plen - 15.0))) * 0.9);
		out_col = col;
		out_alpha = 0.94;
	} else if (debug_mode == 2) {
		// 360° 软阴影可见度（不乘光锥）：灰白=照亮，暗=遮蔽，光锥区域叠暖色
		float show = d_pixel <= 0.0 ? 0.0 : vis;
		vec3 col = mix(vec3(0.03, 0.035, 0.06), vec3(0.86, 0.92, 1.0), show);
		col += vec3(0.30, 0.22, 0.08) * cone;
		out_col = col;
		out_alpha = 0.93;
	} else if (debug_mode == 3) {
		// 原始手电光锥 + 半影（不叠暮色）
		vec3 bc = beam_color.rgb * (cone * 2.15 + halo) * vis;
		out_col = clamp(bc, 0.0, 1.0);
		out_alpha = 0.95;
	} else {
		float illum = 0.0;
		illum += pool_world(p, lamp0_world, 196.0) * 0.72;
		illum += pool_world(p, lamp1_world, 196.0) * 0.72;
		illum += pool_world(p, lamp2_world, 196.0) * 0.72;
		float beam = cone * vis;
		illum += beam * 2.6;
		illum += halo * vis * 1.6;
		if (extract_power > 0.001) {
			illum += pool_world(p, extract_world, 173.0) * 0.5 * extract_power;
		}
		float clamped_illum = clamp(illum, 0.0, 1.0);
		float dark = darkness * (1.0 - clamped_illum);

		vec2 centered = (UV - vec2(0.5)) * vec2(1.0, 0.82);
		float vig = smoothstep(0.86, 0.22, length(centered));
		float vig_a = (1.0 - vig) * vignette * 0.55;

		// 缓慢上移的信号扫描带 + 轻微颗粒（只在暗处可见）
		float line_y = fract(UV.y - TIME * sweep_speed);
		float band = smoothstep(0.006, 0.0, abs(line_y - 0.5));
		float grain = hash12(floor(UV * vec2(320.0, 180.0)) + floor(TIME * 6.0)) - 0.5;

		float warm = clamp(beam + halo * vis * 0.6, 0.0, 1.0);
		out_col = mix(dusk_color.rgb, beam_color.rgb, clamp(warm * 0.9, 0.0, 1.0));
		float wash = clamp(warm * 0.30, 0.0, 0.30);
		out_alpha = clamp(dark + vig_a + band * 0.035 + grain * 0.028 * (1.0 - clamped_illum) + wash, 0.0, 0.92);
	}
	COLOR = vec4(out_col, out_alpha);
}
