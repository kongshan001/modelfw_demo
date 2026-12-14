shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque, blend_mix, shadows_disabled;

// Flat-shaded character surface (original). Fake key light + molten-fire blend.
uniform vec4 u_base : source_color = vec4(0.76, 0.78, 0.80, 1.0);
uniform vec4 u_fire_color : source_color = vec4(1.0, 0.42, 0.08, 1.0);
uniform vec4 u_fire_core : source_color = vec4(1.0, 0.86, 0.36, 1.0);
uniform float u_fire = 0.0;
uniform float u_time = 0.0;
uniform float u_intensity = 1.0;
uniform float u_flash = 0.0;

varying vec3 v_pos;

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

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(17.1, 9.2);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	v_pos = VERTEX;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float top = clamp(n.y * 0.5 + 0.5, 0.0, 1.0);
	float rim = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 2.0);
	vec3 base = u_base.rgb * (0.60 + 0.42 * top) + u_base.rgb * rim * 0.28;
	if (u_fire > 0.001) {
		vec2 fp = vec2(v_pos.x * 2.6 + v_pos.z * 2.6, v_pos.y * 1.8 - u_time * 1.15);
		float f1 = fbm(fp);
		float f2 = fbm(fp * 2.3 + vec2(3.1, -u_time * 0.8));
		float m = smoothstep(0.24, 0.76, f1 * 0.72 + f2 * 0.55 + rim * 0.22);
		vec3 fire = mix(vec3(0.55, 0.06, 0.01), u_fire_color.rgb, smoothstep(0.12, 0.58, m));
		fire = mix(fire, u_fire_core.rgb, smoothstep(0.58, 0.95, m + top * 0.2));
		base = mix(base, fire * (1.0 + 0.35 * rim), clamp(u_fire, 0.0, 1.0));
	}
	base = mix(base, vec3(1.0), clamp(u_flash, 0.0, 1.0));
	ALBEDO = base * u_intensity;
}
