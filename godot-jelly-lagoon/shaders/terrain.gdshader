// 沙底 / 沙岛地形：干沙、湿沙带、水下白沙底、礁盘色、蓝洞深色、焦散光网 + 自算光照。
// 世界坐标直接驱动，和 water.gdshader 共用同一张高度图（高度场解析函数烘焙）。
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, fog_disabled, specular_disabled;

uniform float time = 0.0;
uniform vec3 sun_dir = vec3(-0.4, 0.72, -0.35);
uniform vec4 sun_color : source_color = vec4(1.0, 0.95, 0.85, 1.0);
uniform float sun_energy = 1.0;
uniform vec4 ambient_sky : source_color = vec4(0.78, 0.90, 1.0, 1.0);
uniform vec4 ambient_ground : source_color = vec4(0.58, 0.50, 0.40, 1.0);
uniform float ambient_energy = 0.62;

uniform vec4 sand_dry : source_color = vec4(0.97, 0.92, 0.81, 1.0);
uniform vec4 sand_wet : source_color = vec4(0.86, 0.78, 0.62, 1.0);
uniform vec4 sand_under : source_color = vec4(0.95, 0.90, 0.77, 1.0);
uniform vec4 sand_deep : source_color = vec4(0.30, 0.62, 0.70, 1.0);
uniform vec4 grass_color : source_color = vec4(0.62, 0.82, 0.44, 1.0);
uniform vec4 reef_color : source_color = vec4(0.86, 0.69, 0.55, 1.0);
uniform vec4 caustic_color : source_color = vec4(0.80, 1.0, 0.94, 1.0);
uniform float caustic_strength = 1.0;
uniform float sea_y = 1.3;
uniform vec4 reefs[8];
uniform float reef_count = 8.0;
uniform vec3 island_center = vec3(-1.48, -1.48, 1.2);

varying vec3 v_world;
varying vec3 v_normal_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_normal_world = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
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

float fbm2(vec2 p) {
	return vnoise(p) * 0.6 + vnoise(p * 2.13 + 3.7) * 0.4;
}

float caustic_lines(vec2 p, float t) {
	vec2 q = p * 7.5;
	float a = sin(q.x * 2.3 + t * 0.9 + sin(q.y * 1.9 + t * 0.55) * 1.4);
	float b = sin(q.y * 2.6 - t * 0.8 + sin(q.x * 2.1 - t * 0.47) * 1.4);
	float c = sin((q.x + q.y) * 2.0 + t * 1.05 + sin(q.x - q.y + t * 0.3) * 1.1);
	float ridge = pow(max(a * b, 0.0), 2.0) + 0.75 * pow(max(b * c, 0.0), 2.2) + 0.5 * pow(max(a * c, 0.0), 2.4);
	return smoothstep(0.48, 0.96, ridge);
}

void fragment() {
	vec3 n = normalize(v_normal_world);
	vec3 p = v_world;
	float y = p.y;
	float depth = max(sea_y - y, 0.0);

	// 基础干沙 + 沙粒斑点
	vec3 col = sand_dry.rgb * (0.94 + 0.10 * fbm2(p.xz * 7.0));
	float speck = hash21(floor(p.xz * 90.0));
	col *= 0.97 + 0.06 * step(0.93, speck);

	// 岛心草斑
	float di = length(p.xz - island_center.xy);
	float grass = (1.0 - smoothstep(0.30, 0.76, di)) * smoothstep(0.10, 0.42, fbm2(p.xz * 5.0 + 1.3));
	grass *= smoothstep(sea_y + 0.05, sea_y + 0.20, y);
	col = mix(col, grass_color.rgb * (0.82 + 0.28 * fbm2(p.xz * 9.0)), grass * 0.92);

	// 湿沙带 + 水线暗带
	float wet = 1.0 - smoothstep(0.0, 0.075, abs(y - sea_y));
	col = mix(col, sand_wet.rgb, wet * 0.82);
	float wline = 1.0 - smoothstep(0.0, 0.024, abs(y - sea_y));
	col = mix(col, sand_wet.rgb * 0.66, wline * 0.55);

	// 水下沙底
	float under = smoothstep(0.0, 0.03, depth);
	vec3 ucol = sand_under.rgb * (0.94 + 0.10 * fbm2(p.xz * 12.0));
	float reef_m = 0.0;
	for (int i = 0; i < 8; i++) {
		if (float(i) >= reef_count) {
			break;
		}
		vec4 r = reefs[i];
		float d = length(p.xz - r.xy);
		reef_m = max(reef_m, 1.0 - smoothstep(r.z * 0.22, r.z, d));
	}
	ucol = mix(ucol, reef_color.rgb * (0.88 + 0.20 * fbm2(p.xz * 16.0)), reef_m * 0.78);
	// 水体吸收：水下越深越偏青绿（与半透明水面叠加后更有果冻通透感）
	float absorb = smoothstep(0.0, 0.42, depth);
	ucol = mix(ucol, ucol * vec3(0.18, 0.55, 0.60), absorb * 0.88);
	float deep_t = smoothstep(0.24, 0.74, depth);
	ucol = mix(ucol, sand_deep.rgb, deep_t * 0.86);
	// 焦散光网
	float caus = caustic_lines(p.xz, time) * smoothstep(0.015, 0.09, depth) * (1.0 - smoothstep(0.58, 0.95, depth));
	caus *= caustic_strength;
	ucol += caustic_color.rgb * caus * 0.055;
	// 沙纹
	ucol *= 0.95 + 0.07 * sin((p.x + p.z) * 26.0 + fbm2(p.xz * 8.0) * 4.0);
	col = mix(col, ucol, under);

	// 自算光照
	float hemi = clamp(n.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 amb = mix(ambient_ground.rgb, ambient_sky.rgb, hemi);
	float wrap_l = max(dot(n, normalize(sun_dir)) * 0.65 + 0.35, 0.0);
	vec3 lit = amb * ambient_energy + sun_color.rgb * sun_energy * wrap_l * 0.54;
	col *= lit;
	col += col * 0.08 * (1.0 - under) * (1.0 - reef_m);
	ALBEDO = col;
}
