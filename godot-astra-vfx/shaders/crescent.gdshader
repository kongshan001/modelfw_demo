shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

// Crescent flame blade billboard (original procedural).
uniform vec4 u_color : source_color = vec4(1.0, 0.45, 0.25, 1.0);
uniform vec4 u_core : source_color = vec4(1.0, 0.96, 0.75, 1.0);
uniform float u_t = 0.0;
uniform float u_local_t = 0.0;
uniform float u_time = 0.0;
uniform float u_intensity = 1.0;
uniform float u_alpha = 1.0;
uniform float u_seed = 0.0;
uniform float u_rot = 0.0;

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
	float cr = cos(u_rot);
	float sr = sin(u_rot);
	p = vec2(p.x * cr - p.y * sr, p.x * sr + p.y * cr);
	// circle centre above the quad centre; visible arc sits in the lower half
	vec2 q = p - vec2(0.0, 0.42);
	float r = length(q);
	float ang = atan(q.y, q.x) + 1.5707963; // 0 at the bottom of the circle
	float arc = exp(-(ang / 0.88) * (ang / 0.88));
	float n = fbm(vec2(ang * 3.2 + u_seed * 2.3, r * 3.0 - u_time * 2.0));
	float spikes = pow(0.5 + 0.5 * sin(ang * 9.0 + n * 4.0 + u_seed * 5.0), 2.0);
	float tongue = 0.06 + 0.36 * arc * (0.40 + 0.60 * n) * (0.55 + 0.45 * spikes);
	float r0 = 0.44;
	float inside_band = smoothstep(r0 - 0.03, r0 + 0.03, r);
	float outer = 1.0 - smoothstep(r0 + tongue - 0.03, r0 + tongue + 0.05, r);
	float body = inside_band * outer * arc;
	float tip = max(r0 + 0.16, r0 + tongue * 0.55);
	float hot = smoothstep(r0 + 0.02, r0 + 0.10, r) * (1.0 - smoothstep(r0 + 0.12, tip, r)) * arc;
	float hz = (r - r0 - 0.10) / 0.20;
	float halo = exp(-hz * hz) * arc * 0.10 * (1.0 - smoothstep(0.50, 0.92, r));
	float win = 1.0 - smoothstep(0.86, 0.98, length(p));
	float lt = clamp(u_local_t, 0.0, 1.0);
	float appear = smoothstep(0.0, 0.18, lt);
	float fade = 1.0 - smoothstep(0.72, 1.0, lt);
	float a = (body * 0.95 + hot * 0.8 + halo) * appear * fade * win;
	vec3 col = mix(u_color.rgb, u_core.rgb, clamp(hot * 1.1 + body * 0.2, 0.0, 1.0));
	ALBEDO = col * u_intensity * 1.45;
	ALPHA = clamp(a * u_alpha, 0.0, 1.0);
}
