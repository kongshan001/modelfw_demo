// 方块切面糖果色分层：白沙层 / 贝壳层 / 焦糖层 / 巧克力层（边界带起伏 + 各层质感 + 自算光照）。
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, fog_disabled, specular_disabled;

uniform float time = 0.0;
uniform vec3 sun_dir = vec3(-0.4, 0.72, -0.35);
uniform vec4 sun_color : source_color = vec4(1.0, 0.95, 0.85, 1.0);
uniform float sun_energy = 1.0;
uniform vec4 ambient_sky : source_color = vec4(0.78, 0.90, 1.0, 1.0);
uniform vec4 ambient_ground : source_color = vec4(0.58, 0.50, 0.40, 1.0);
uniform float ambient_energy = 0.62;
uniform float focus = 0.0;  // 分层查看模式：色带边界描亮

uniform vec4 sand_c : source_color = vec4(0.97, 0.91, 0.79, 1.0);
uniform vec4 shell_c : source_color = vec4(0.95, 0.81, 0.75, 1.0);
uniform vec4 shell_hi : source_color = vec4(1.0, 0.96, 0.92, 1.0);
uniform vec4 caramel_c : source_color = vec4(0.86, 0.60, 0.25, 1.0);
uniform vec4 caramel_hi : source_color = vec4(0.96, 0.78, 0.42, 1.0);
uniform vec4 caramel_lo : source_color = vec4(0.66, 0.42, 0.17, 1.0);
uniform vec4 choco_c : source_color = vec4(0.29, 0.16, 0.12, 1.0);
uniform vec4 choco_hi : source_color = vec4(0.40, 0.24, 0.17, 1.0);
uniform vec4 edge_hi : source_color = vec4(1.0, 0.97, 0.88, 1.0);

varying vec3 v_world;
varying vec3 v_normal_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_normal_world = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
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

float wavy(float along, float y) {
	return 0.030 * sin(along * 3.3 + 0.8) + 0.014 * sin(along * 7.1 + y * 1.3) + 0.006 * sin(along * 15.0 + 2.0) + 0.008 * sin(y * 5.0 + along * 1.7);
}

void fragment() {
	vec3 n = normalize(v_normal_world);
	vec3 p = v_world;
	float along = p.x + p.z;
	float yw = p.y + wavy(along, p.y);

	const float Y_SAND = 0.66;
	const float Y_SHELL = 0.56;
	const float Y_CARAMEL = 0.30;

	vec3 col;
	if (yw > Y_SAND) {
		// 白沙层：细沙颗粒 + 少量贝壳屑
		float sp = hash21(floor(vec2(along * 70.0, yw * 70.0)));
		col = sand_c.rgb * (0.94 + 0.10 * vnoise(vec2(along * 9.0, yw * 14.0)));
		col *= 0.96 + 0.07 * step(0.90, sp);
		col = mix(col, edge_hi.rgb, 0.18 * step(0.985, sp));
	} else if (yw > Y_SHELL) {
		// 贝壳层：粉白底 + 珍珠/贝壳圆点 + 细横纹
		col = shell_c.rgb * (0.92 + 0.12 * vnoise(vec2(along * 11.0, yw * 18.0)));
		vec2 g = vec2(along, yw) * 15.0;
		vec2 gi = floor(g);
		vec2 gf = fract(g) - 0.5;
		float h = hash21(gi);
		vec2 off = vec2(hash21(gi + 3.1), hash21(gi + 7.7)) - 0.5;
		float d = length(gf - off * 0.55);
		float dot_mask = 1.0 - smoothstep(0.10, 0.20, d);
		col = mix(col, shell_hi.rgb, dot_mask * step(0.35, h) * 0.85);
		col *= 0.94 + 0.08 * sin(yw * 90.0 + along * 4.0);
	} else if (yw > Y_CARAMEL) {
		// 焦糖层：琥珀色 + 漩涡纹
		float sw = sin(yw * 32.0 + sin(along * 4.5) * 2.2 + along * 2.0);
		float sw2 = sin(yw * 76.0 + along * 3.1 + 1.7);
		col = caramel_c.rgb;
		col = mix(col, caramel_hi.rgb, smoothstep(0.25, 0.95, sw) * 0.55);
		col = mix(col, caramel_lo.rgb, smoothstep(0.30, 0.95, -sw) * 0.45);
		col *= 0.95 + 0.06 * sw2;
		col *= 0.95 + 0.08 * vnoise(vec2(along * 8.0, yw * 16.0));
	} else {
		// 巧克力层：深可可 + 碎粒
		float sp = hash21(floor(vec2(along * 55.0, yw * 55.0)));
		col = choco_c.rgb * (0.92 + 0.14 * vnoise(vec2(along * 10.0, yw * 12.0)));
		col = mix(col, choco_hi.rgb, step(0.88, sp) * 0.5);
		col *= 0.94 + 0.08 * sin(yw * 60.0 + along * 2.0);
	}

	// 层边界高光线（分层查看时更亮）
	float db = min(min(abs(yw - Y_SAND), abs(yw - Y_SHELL)), abs(yw - Y_CARAMEL));
	float bglow = 1.0 - smoothstep(0.006, 0.022, db);
	col = mix(col, edge_hi.rgb, bglow * (0.35 + 0.45 * focus));

	// 自算光照（竖直面：半球环境 + 侧面太阳）
	float hemi = clamp(n.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 amb = mix(ambient_ground.rgb, ambient_sky.rgb, hemi);
	float wrap_l = max(dot(n, normalize(sun_dir)) * 0.65 + 0.35, 0.0);
	vec3 lit = amb * ambient_energy + sun_color.rgb * sun_energy * wrap_l * 0.72;
	col *= lit;
	// 底部压暗 + 顶层略亮（果冻蛋糕的厚度感）
	col *= 0.80 + 0.20 * smoothstep(0.0, 0.30, p.y);
	col *= 1.0 + 0.10 * focus;
	ALBEDO = col;
}
