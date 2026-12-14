shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

// Billboarding funnel / flame tongue column (original procedural).
// mode 0 gold sand vortex, 1 flame column, 2 pale mist vortex.
uniform vec4 u_color : source_color = vec4(0.80, 0.56, 0.26, 1.0);
uniform vec4 u_core : source_color = vec4(1.0, 0.86, 0.55, 1.0);
uniform int u_mode = 0;
uniform float u_t = 0.0;
uniform float u_local_t = 0.0;
uniform float u_time = 0.0;
uniform float u_intensity = 1.0;
uniform float u_alpha = 1.0;
uniform float u_seed = 0.0;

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
	float v = clamp(1.0 - UV.y, 0.0, 1.0); // 0 bottom, 1 top
	float t = u_time + u_seed * 3.0;
	float w;
	float a = 0.0;
	vec3 col = u_color.rgb;

	if (u_mode == 1) {
		// flame tongue: narrow base, flickering body
		w = mix(0.22, 0.62, pow(v, 0.9));
		float u = p.x / max(0.05, w);
		float uu = u + 0.20 * sin(v * 6.5 - t * 4.5 + u_seed * 3.0);
		float flick = 0.5 + 0.5 * sin(v * 10.0 - t * 7.0 + uu * 4.0 + u_seed * 5.0);
		float n = fbm(vec2(uu * 2.2 + u_seed, v * 3.2 - t * 2.4));
		float env = smoothstep(0.0, 0.12, v) * smoothstep(1.0, 0.40, v);
		float inside = smoothstep(1.0, 0.25, abs(uu));
		float hot = exp(-uu * uu * 4.0) * smoothstep(0.85, 0.05, v);
		float body = inside * (0.35 + 0.65 * n) * (0.55 + 0.45 * flick);
		a = (body * 0.55 + hot * 0.55) * env;
		col = mix(u_color.rgb, u_core.rgb, clamp(hot * 0.9 + n * 0.3, 0.0, 1.0));
	} else if (u_mode == 2) {
		// pale mist funnel
		w = mix(0.28, 0.86, pow(v, 0.78));
		float u = p.x / max(0.05, w);
		float n = fbm(vec2(u * 2.0 + u_seed, v * 2.6 - t * 0.9));
		float rib = pow(0.5 + 0.5 * sin(u * 5.0 + v * 8.0 - t * 2.6 + u_seed * 4.0), 2.0);
		float env = smoothstep(0.0, 0.15, v) * smoothstep(1.0, 0.55, v);
		float inside = smoothstep(1.0, 0.55, abs(u));
		a = (rib * 0.38 + n * 0.36) * inside * env;
		col = mix(u_color.rgb, u_core.rgb, clamp(n * 0.55 + rib * 0.25, 0.0, 1.0));
	} else {
		// gold sand vortex funnel
		w = mix(0.22, 0.90, pow(v, 0.76));
		float u = p.x / max(0.05, w);
		float n = fbm(vec2(u * 1.8 + u_seed, v * 2.4 - t * 1.1));
		float r1 = pow(0.5 + 0.5 * sin(u * 4.2 + v * 9.0 - t * 3.4 + u_seed * 4.0), 3.0);
		float r2 = pow(0.5 + 0.5 * sin(u * 3.0 - v * 6.0 + t * 2.2 + u_seed * 2.0), 3.0);
		float ribbons = max(r1, r2 * 0.8);
		float env = smoothstep(0.0, 0.10, v) * smoothstep(1.0, 0.58, v);
		float inside = smoothstep(1.0, 0.62, abs(u));
		float hot = exp(-u * u * 5.0) * smoothstep(0.55, 0.05, v);
		a = (ribbons * inside * 0.62 + n * inside * 0.22 + hot * 0.60) * env;
		col = mix(u_color.rgb, u_core.rgb, clamp(ribbons * inside * 0.7 + hot * 0.7 + n * 0.15, 0.0, 1.0));
	}

	float lt = clamp(u_local_t, 0.0, 1.0);
	float appear = smoothstep(0.0, 0.16, lt);
	float fade = 1.0 - smoothstep(0.78, 1.0, lt);
	a *= appear * fade * u_alpha;
	ALBEDO = col * u_intensity * 1.25;
	ALPHA = clamp(a, 0.0, 1.0);
}
