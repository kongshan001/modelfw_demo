// 果冻泻湖水面：顶点级果冻晃动（弹性模态）+ 小波浪 + 深度色阶（高度图）+ 半透明 + 菲涅尔 + 高光/碎闪 + 岸线泡沫 + 果冻切边亮带。
// 思路复用 GT-R03（深度色阶/泡沫/高光）与 GT-R17（unshaded 自算光照）；参数与公式为本项目重写。
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, fog_disabled, specular_disabled;

uniform sampler2D height_map : filter_linear, repeat_disable;
uniform float map_area = 5.2;
uniform float max_height = 2.0;
uniform float sea_y = 1.3;
uniform float half_size = 2.6;

uniform float time = 0.0;
uniform float jelly_amp = 1.0;   // 果冻晃动开关 * 幅度
uniform float wave_amp = 1.0;    // 波浪开关 * 幅度
uniform float jelly_speed = 1.0;
uniform float wave_speed = 1.0;

uniform vec4 shallow_color : source_color = vec4(0.47, 0.94, 0.88, 1.0);
uniform vec4 mid_color : source_color = vec4(0.10, 0.78, 0.80, 1.0);
uniform vec4 deep_color : source_color = vec4(0.03, 0.52, 0.82, 1.0);
uniform vec4 foam_color : source_color = vec4(0.94, 1.0, 0.99, 1.0);
uniform vec4 sky_reflect : source_color = vec4(0.72, 0.94, 0.95, 1.0);
uniform vec4 sun_color : source_color = vec4(1.0, 0.96, 0.86, 1.0);
uniform vec4 caustic_color : source_color = vec4(0.78, 1.0, 0.94, 1.0);
uniform vec3 sun_dir = vec3(-0.4, 0.72, -0.35);
uniform float gloss = 1.0;
uniform float opacity_mult = 0.88;
uniform float foam_amount = 1.0;
uniform float sparkle = 1.0;
uniform vec2 poke_pos = vec2(0.0);
uniform float poke_time = -100.0;

varying vec3 v_world;
varying vec3 v_nrm;
varying float v_crest;

float water_h(vec2 p, float t) {
	float h = 0.0;
	// 小波浪（3 组方向波）
	h += wave_amp * 0.014 * sin(dot(p, vec2(1.0, 0.25)) * 5.46 - t * 2.1 * wave_speed);
	h += wave_amp * 0.009 * sin(dot(p, vec2(-0.55, 0.83)) * 7.66 - t * 2.6 * wave_speed + 1.3);
	h += wave_amp * 0.0045 * sin(dot(p, vec2(0.35, -0.94)) * 11.4 - t * 3.4 * wave_speed + 2.1);
	// 果冻晃动：低频弹性鼓包 + 斜向摆荡（大块果冻被拨动的感觉）
	float jt = t * jelly_speed;
	h += jelly_amp * 0.016 * sin(p.x * 2.05 + jt * 1.45) * sin(p.y * 1.85 - jt * 1.15);
	h += jelly_amp * 0.010 * sin((p.x + p.y) * 2.70 - jt * 1.90 + 0.6);
	h += jelly_amp * 0.008 * sin(p.x * 1.35 + jt * 1.10) * cos(p.y * 1.60 + jt * 0.80);
	// 点击水面的果冻涟漪（向外扩散的阻尼环）
	float pa = t - poke_time;
	if (pa > 0.0 && pa < 4.0) {
		float d = distance(p, poke_pos);
		float r = pa * 1.55;
		float ring = exp(-pow((d - r) / 0.26, 2.0)) * exp(-pa * 0.85);
		h += 0.032 * sin((d - r) * 11.5) * ring;
	}
	return h;
}

void vertex() {
	vec3 wp = VERTEX;
	float border = smoothstep(half_size, half_size - 0.22, max(abs(wp.x), abs(wp.z)));
	float h = water_h(wp.xz, time) * border;
	wp.y += h;
	// 解析法线（有限差分，步长 0.03）
	float e = 0.03;
	float hx0 = water_h(wp.xz + vec2(-e, 0.0), time);
	float hx1 = water_h(wp.xz + vec2(e, 0.0), time);
	float hz0 = water_h(wp.xz + vec2(0.0, -e), time);
	float hz1 = water_h(wp.xz + vec2(0.0, e), time);
	vec3 n = normalize(vec3(-(hx1 - hx0) / (2.0 * e) * border, 1.0, -(hz1 - hz0) / (2.0 * e) * border));
	VERTEX = wp;
	NORMAL = n;
	v_world = wp;
	v_nrm = n;
	v_crest = h;
}

float hash21(vec2 p) {
	p = fract(p * vec2(127.11, 311.7));
	p += dot(p, p + 37.31);
	return fract(p.x * p.y);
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

void fragment() {
	vec2 p = v_world.xz;
	vec2 uv = (p + half_size) / map_area;
	float floor_h = texture(height_map, uv).r * max_height;
	// 岛/礁出水处裁掉水面
	if (floor_h > sea_y - 0.008) {
		discard;
	}
	float depth = max(sea_y - floor_h, 0.0);
	float t = time;

	vec3 n = normalize(v_nrm);
	// 细节法线扰动（让高光有碎感）
	float dn1 = sin(p.x * 22.0 + t * 2.1 + sin(p.y * 17.0 - t * 1.3)) * 0.013;
	float dn2 = sin(p.y * 26.0 - t * 1.7 + sin(p.x * 19.0 + t * 1.1)) * 0.011;
	n = normalize(n + vec3(dn1, 0.0, dn2));

	// 深度色阶：浅水亮青 → 中水绿松石 → 蓝洞深青蓝
	vec3 base = mix(shallow_color.rgb, mid_color.rgb, smoothstep(0.02, 0.22, depth));
	base = mix(base, deep_color.rgb, smoothstep(0.22, 0.66, depth));

	// 水体内部光网（轻微焦散感）
	float ca = sin(p.x * 11.0 + t * 1.2 + sin(p.y * 9.0 - t * 0.8)) * sin(p.y * 12.0 - t * 1.0 + sin(p.x * 8.4 + t * 0.7));
	float caus_web = smoothstep(0.72, 0.99, ca * 0.5 + 0.5) * (1.0 - smoothstep(0.3, 0.85, depth));
	base += caustic_color.rgb * caus_web * 0.018;

	// 菲涅尔天空反射
	vec3 V = normalize(CAMERA_POSITION_WORLD - v_world);
	float fres = pow(1.0 - clamp(dot(n, V), 0.0, 1.0), 4.0);
	base = mix(base, sky_reflect.rgb, clamp(fres * 0.65, 0.0, 0.42));

	// 高光：宽 sheen + 紧高光 + 时间流动碎闪
	vec3 L = normalize(sun_dir);
	vec3 H = normalize(L + V);
	float ndh = max(dot(n, H), 0.0);
	float spec_tight = pow(ndh, 260.0) * 0.42;
	float spec_wide = pow(ndh, 60.0) * 0.035;
	float gcell = hash21(floor(p * 76.0 + vec2(t * 0.9, -t * 0.7)));
	float glint = smoothstep(0.955, 0.995, gcell) * smoothstep(0.50, 0.90, sin(p.x * 2.3 + p.y * 2.9 + t * 1.3) * 0.5 + 0.5);
	vec3 spec_col = sun_color.rgb * (spec_tight + spec_wide + glint * 0.30 * sparkle) * gloss;

	// 岸线泡沫（浅水深度）+ 岛缘浪花环
	float fn = vnoise(p * 14.0 + vec2(t * 0.35, -t * 0.28)) * 0.6 + vnoise(p * 33.0 - vec2(t * 0.5, 0.0)) * 0.4;
	float shore_foam = (1.0 - smoothstep(0.012, 0.080, depth)) * smoothstep(0.32, 0.70, fn);
	shore_foam += (1.0 - smoothstep(0.0, 0.032, depth)) * 0.55 * smoothstep(0.22, 0.55, fn);
	// 果冻切边亮带（方块边界）
	float edge = max(abs(p.x), abs(p.y)) / half_size;
	float edge_band = smoothstep(0.90, 1.0, edge);
	float rim_edge = edge_band * (0.26 + 0.26 * sin(edge * 26.0 + t * 1.6));

	vec3 out_col = base + spec_col;
	out_col = mix(out_col, foam_color.rgb, clamp(shore_foam, 0.0, 1.0) * foam_amount * 0.92);
	out_col = mix(out_col, foam_color.rgb, rim_edge * 0.60);

	// alpha：浅水更透、蓝洞更深；泡沫/高光/切边更实
	float alpha = mix(0.70, 0.93, smoothstep(0.05, 0.55, depth));
	alpha = max(alpha, clamp(shore_foam * 0.85, 0.0, 0.95));
	alpha = max(alpha, clamp(spec_tight * 0.85, 0.0, 0.95));
	alpha = max(alpha, rim_edge * 0.85);
	alpha *= opacity_mult;
	ALBEDO = out_col;
	ALPHA = clamp(alpha, 0.0, 0.98);
}
