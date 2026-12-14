shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

// Flat ground pool (quad). mode 0 water swirl, 1 acid rings, 2 purple pool.
uniform vec4 u_color : source_color = vec4(0.25, 0.48, 1.0, 1.0);
uniform vec4 u_color2 : source_color = vec4(0.75, 0.90, 1.0, 1.0);
uniform int u_mode = 0;
uniform float u_t = 0.0;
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

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float r = length(uv);
	float ang = atan(uv.y, uv.x);
	float prog = clamp(u_t, 0.0, 1.0);
	float grow = smoothstep(0.0, 0.12, prog);
	float fade = 1.0 - smoothstep(0.80, 1.0, prog);
	float rr = r / max(0.08, grow);
	float t = u_time + u_seed * 2.0;
	float a = 0.0;
	vec3 col = u_color.rgb;

	if (u_mode == 0) {
		// water swirl: spiral arms + bubbles + bright rim
		float arms = sin(ang * 3.0 + rr * 7.0 - t * 2.4);
		float m = smoothstep(0.05, 0.80, arms * 0.5 + 0.5);
		float body = m * smoothstep(0.98, 0.55, rr) * smoothstep(0.05, 0.22, rr);
		vec2 gp = uv * 6.5;
		vec2 gi = floor(gp);
		float bh = hash21(gi + 3.3);
		float bubble = smoothstep(0.20, 0.05, length(fract(gp) - 0.5)) * step(0.70, bh) * smoothstep(0.9, 0.4, rr);
		float rim = smoothstep(0.055, 0.0, abs(rr - 0.80)) + 0.5 * smoothstep(0.04, 0.0, abs(rr - 0.68));
		float core = exp(-rr * rr * 12.0) * 0.65;
		a = body * 0.85 + bubble * 0.8 + rim * 1.15 + core;
		col = mix(u_color.rgb, u_color2.rgb, clamp(bubble + rim * 0.65 + core * 0.8 + m * 0.2, 0.0, 1.0));
	} else if (u_mode == 1) {
		// acid: concentric spiral rings with a dark hole
		float rings = sin(rr * 21.0 - t * 3.2 + ang * 2.0);
		float m = smoothstep(0.15, 0.9, rings * 0.5 + 0.5) * smoothstep(0.98, 0.55, rr) * smoothstep(0.10, 0.30, rr);
		float rim = smoothstep(0.06, 0.0, abs(rr - 0.84)) * 0.9;
		float halo = exp(-rr * rr * 2.2) * 0.22;
		a = m * 0.95 + rim + halo;
		col = mix(u_color.rgb, u_color2.rgb, clamp(m * 0.75 + rim * 0.6, 0.0, 1.0));
	} else {
		// purple pool: spiral + bright rim
		float arms = sin(ang * 4.0 - rr * 8.0 + t * 3.0);
		float m = smoothstep(0.15, 0.85, arms * 0.5 + 0.5) * smoothstep(0.95, 0.5, rr) * smoothstep(0.10, 0.28, rr);
		float rim = smoothstep(0.05, 0.0, abs(rr - 0.82)) * 1.1;
		a = m * 0.8 + rim + exp(-rr * rr * 10.0) * 0.4;
		col = mix(u_color.rgb, u_color2.rgb, clamp(m * 0.6 + rim * 0.6 + exp(-rr * rr * 10.0) * 0.5, 0.0, 1.0));
	}

	a *= grow * fade * u_alpha;
	ALBEDO = col * u_intensity * 1.15;
	ALPHA = clamp(a, 0.0, 1.0);
}
