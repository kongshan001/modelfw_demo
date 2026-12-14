shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

// Dark smoke / dust billboard (alpha-blended, original procedural noise puff).
uniform vec4 u_color : source_color = vec4(0.17, 0.14, 0.13, 1.0);
uniform float u_t = 0.0;
uniform float u_time = 0.0;
uniform float u_alpha = 1.0;
uniform float u_seed = 0.0;
uniform float u_fire = 0.0;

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
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float t = u_time + u_seed * 4.0;
	float n = fbm(p * 2.4 + vec2(u_seed * 5.0, -t * 0.7) + fbm(p * 1.5 + t * 0.2) * 0.8);
	float a = smoothstep(0.98, 0.22, r) * smoothstep(0.22, 0.78, n) * (0.35 + 0.75 * n);
	vec3 col = mix(u_color.rgb, vec3(0.92, 0.28, 0.07), smoothstep(0.58, 0.26, n) * u_fire);
	float prog = clamp(u_t, 0.0, 1.0);
	float fade = smoothstep(0.0, 0.10, prog) * (1.0 - smoothstep(0.65, 1.0, prog));
	ALBEDO = col;
	ALPHA = clamp(a * u_alpha * fade, 0.0, 1.0);
}
