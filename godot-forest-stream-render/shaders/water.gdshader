shader_type spatial;
// 溪水（风格化无光照版本）：显式控制青绿色、顺流泡沫、太阳碎光、菲涅耳天空反射与屏幕折射。
// GL Compatibility 无平面反射/真实折射；此处用解析天空色 + 后缓冲位移近似。
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform vec4 deep_color : source_color = vec4(0.010, 0.16, 0.20, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.08, 0.30, 0.29, 1.0);
uniform vec4 foam_color : source_color = vec4(0.78, 0.90, 0.86, 1.0);
uniform vec4 sky_top_color : source_color = vec4(0.18, 0.36, 0.42, 1.0);
uniform vec4 sky_horizon_color : source_color = vec4(0.36, 0.54, 0.52, 1.0);
uniform vec4 sun_color : source_color = vec4(1.0, 0.86, 0.60, 1.0);
uniform vec3 sun_dir = vec3(-0.45, 0.58, 0.58);
uniform vec3 camera_pos = vec3(0.0, 10.0, 16.0);
uniform float flow_speed = 1.0;
uniform float wave_strength = 0.42;
uniform float refraction_strength = 0.012;
uniform float opacity = 0.92;
uniform float foam_amount = 0.30;

varying vec3 v_world;
varying vec2 v_uv;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x),
		mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.55;
	for (int i = 0; i < 4; i++) {
		v += vnoise(p) * a;
		p = p * 2.02 + vec2(11.7, 5.3);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float ripple = sin(world.z * 3.0 + TIME * 2.2) * 0.012
		+ sin((world.x + world.z) * 5.0 - TIME * 2.8) * 0.008;
	VERTEX.y += ripple;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_uv = UV;
}

void fragment() {
	vec2 p = v_world.xz;
	float t = TIME * flow_speed;

	vec2 uv1 = vec2(p.x * 0.85, p.y * 0.38 - t * 0.80);
	float n1 = fbm(uv1);
	float n2 = fbm(uv1 * 2.6 + vec2(t * 0.20, -t * 0.58) + vec2(3.2, 1.7));
	vec3 n = normalize(vec3((n1 - 0.5) * wave_strength + (n2 - 0.5) * 0.35,
		1.0,
		(n2 - 0.5) * wave_strength + (n1 - 0.5) * 0.28));

	vec3 view_world = normalize(camera_pos - v_world);
	float facing = clamp(dot(view_world, n), 0.0, 1.0);
	float fresnel = pow(1.0 - facing, 3.0);

	// 深/浅水色 + 岸边变浅
	float depth_mix = smoothstep(0.05, 0.95, fbm(p * 0.30 + vec2(4.0, 2.0)));
	vec3 base = mix(shallow_color.rgb, deep_color.rgb, depth_mix);
	float edge_fade = smoothstep(0.0, 0.24, abs(v_uv.x - 0.5) * 2.0);
	base = mix(base * 1.18 + vec3(0.02, 0.05, 0.04), base, edge_fade);

	// 屏幕折射：轻微位移后缓冲，偏青染色
	vec2 offs = n.xz * refraction_strength;
	vec3 behind = texture(screen_tex, SCREEN_UV + offs).rgb * vec3(0.55, 0.86, 0.90);
	vec3 col = mix(base, behind, 0.06);

	// 菲涅耳天空反射（解析青蓝天空）
	vec3 rdir = reflect(-view_world, n);
	float sky_t = clamp(rdir.y * 1.2 + 0.25, 0.0, 1.0);
	vec3 sky = mix(sky_horizon_color.rgb, sky_top_color.rgb, sky_t);
	col = mix(col, sky, fresnel * 0.14);

	// 顺流亮纹与太阳碎光
	float flow_band = sin(p.y * 2.2 - t * 2.4 + n1 * 8.0) * 0.5 + 0.5;
	float flow = smoothstep(0.74, 0.98, flow_band) * smoothstep(0.38, 0.72, n2);
	col += vec3(0.16, 0.34, 0.32) * flow * 0.20;
	vec3 half_dir = normalize(sun_dir + view_world);
	float spec = pow(max(dot(n, half_dir), 0.0), 260.0);
	float sparkle = pow(max(0.0, n1 * 0.75 + n2 * 0.55 - 0.56), 14.0);
	col += sun_color.rgb * (spec * 0.85 + sparkle * 0.45);

	// 水面焦散微光（与河床 caustics 呼应，但只作表面闪烁）
	float c1 = sin(p.x * 2.7 + TIME * 1.1 + sin(p.y * 1.7 + TIME * 0.7) * 2.1);
	float c2 = sin(p.y * 2.2 - TIME * 0.9 + sin(p.x * 1.4 - TIME * 0.5) * 1.9);
	float caustic = pow(max(0.0, c1 * c2), 3.0);
	col += vec3(0.18, 0.38, 0.34) * caustic * 0.18;

	// 太阳碎钻
	float glint = step(0.986, hash12(floor(p * 30.0) + floor(t * 11.0))) * smoothstep(0.15, 0.9, fresnel);
	col += sun_color.rgb * glint * 0.9;

	// 桥下柔和暗部（GL/Mobile 无平面反射时的接触阴影近似）
	vec2 bq = abs(p - vec2(2.2, 3.4)) / vec2(4.8, 2.1);
	float bsh = 1.0 - smoothstep(0.25, 1.0, max(bq.x, bq.y));
	col *= mix(1.0, 0.74, bsh);

	// 岸边泡沫 + 细碎顺流白纹
	float edge = smoothstep(0.70, 1.0, abs(v_uv.x * 2.0 - 1.0));
	float ripple = sin(p.y * 3.2 - t * 2.8 + n1 * 5.0) * 0.5 + 0.5;
	float fine = smoothstep(0.86, 0.98, ripple) * smoothstep(0.55, 0.85, n2);
	float streak = smoothstep(0.80, 0.97, fbm(vec2(p.x * 3.4, p.y * 0.42 - t * 1.5) + 7.0));
	float foam = (edge * 1.0 + fine * 0.10 + streak * 0.05 + sparkle * 0.55) * foam_amount;
	foam *= 0.82 + 0.18 * sin(t * 3.0 + p.y * 1.3);
	col = mix(col, foam_color.rgb, clamp(foam * 0.50, 0.0, 0.28));

	// 风格化轻微明暗，避免完全平涂
	col *= 0.78 + 0.08 * n1 + 0.04 * n.y;

	ALBEDO = col;
	ALPHA = clamp(opacity + fresnel * 0.06, 0.0, 1.0);
	ROUGHNESS = 0.10;
}
