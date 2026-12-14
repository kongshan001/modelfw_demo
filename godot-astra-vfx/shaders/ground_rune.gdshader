shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

// Flat ground decal (quad, UV 0..1). Nine procedural styles share this shader:
// 0 hex ring, 1 soft ring, 2 lightning cracks, 3 red spike ring, 4 shockwave ring,
// 5 gold spoke disc, 6 ember patch, 7 frost rune ring, 8 ember blast ring.
uniform vec4 u_color : source_color = vec4(1.0, 0.8, 0.32, 1.0);
uniform vec4 u_color2 : source_color = vec4(1.0, 0.95, 0.8, 1.0);
uniform int u_style = 0;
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

vec2 hex_center(vec2 p) {
	const vec2 s = vec2(1.0, 1.7320508);
	vec4 hC = floor(vec4(p, p - vec2(0.5, 1.0)) / s.xyxy) + 0.5;
	vec4 h = vec4(p - hC.xy * s, p - (hC.zw + 0.5) * s);
	return dot(h.xy, h.xy) < dot(h.zw, h.zw) ? hC.xy * s : (hC.zw + 0.5) * s;
}

float hex_edge(vec2 q) {
	q = abs(q);
	return 0.5 - max(q.x * 0.8660254 + q.y * 0.5, q.y);
}

void fragment() {
	vec2 uv = (UV * 2.0 - 1.0) * vec2(1.0, 1.0);
	float r = length(uv);
	float ang = atan(uv.y, uv.x);
	float prog = clamp(u_t, 0.0, 1.0);
	float grow = smoothstep(0.0, 0.10, prog);
	float fade = 1.0 - smoothstep(0.78, 1.0, prog);
	float a = 0.0;
	vec3 col = u_color.rgb;
	float rr = r / max(0.08, grow);
	float t = u_time + u_seed * 3.0;

	if (u_style == 0) {
		// honeycomb ring
		float ring = smoothstep(0.050, 0.0, abs(rr - 0.46)) + 0.55 * smoothstep(0.032, 0.0, abs(rr - 0.28));
		vec2 hp = uv * 4.6 / max(0.35, grow);
		vec2 hq = hp - hex_center(hp);
		float cells = smoothstep(0.11, 0.03, hex_edge(hq)) * step(r, 0.47 * grow) * smoothstep(0.10, 0.22, r);
		float ticks = pow(max(0.0, sin(ang * 12.0 + t * 0.4)), 8.0) * smoothstep(0.04, 0.0, abs(rr - 0.37));
		a = ring * 1.15 + cells * 0.85 + ticks * 0.6;
		col = mix(u_color.rgb, u_color2.rgb, clamp(cells * 0.55 + ring * 0.4, 0.0, 1.0));
	} else if (u_style == 1) {
		// soft ring + breathing glow
		float ring = smoothstep(0.045, 0.0, abs(rr - 0.42)) + 0.5 * smoothstep(0.03, 0.0, abs(rr - 0.30));
		float spokes = pow(max(0.0, sin(ang * 8.0 + t * 0.5)), 10.0) * smoothstep(0.06, 0.0, abs(rr - 0.36));
		a = ring * 1.1 + spokes * 0.4 + exp(-rr * rr * 5.0) * 0.08;
	} else if (u_style == 2) {
		// lightning cracks radiating from centre
		float ai = floor((ang + 3.14159265) / 6.2831853 * 7.0);
		float ah = hash21(vec2(ai, 3.7 + u_seed));
		float fa = fract((ang + 3.14159265) / 6.2831853 * 7.0);
		float wob = 0.5 + 0.5 * sin(fa * 31.0 + t * 2.0 + ai);
		float crack = smoothstep(0.11, 0.0, abs(fa - 0.5 - 0.10 * sin(r * 22.0 + ai))) * smoothstep(0.72 * (0.45 + ah), 0.05, rr);
		float glow = smoothstep(0.30, 0.0, abs(rr - 0.38)) * 0.5 + exp(-rr * rr * 4.0) * 0.25;
		a = crack * (0.6 + 0.6 * wob) + glow * 0.5 + smoothstep(0.04, 0.0, abs(rr - 0.42)) * 0.6;
		col = mix(u_color.rgb, u_color2.rgb, clamp(crack * 0.8, 0.0, 1.0));
	} else if (u_style == 3) {
		// red ring + sharp radial spikes
		float ring = smoothstep(0.05, 0.0, abs(rr - 0.36)) + 0.5 * smoothstep(0.03, 0.0, abs(rr - 0.24));
		float spikes = pow(max(0.0, sin(ang * 16.0 + 0.3)), 8.0) * smoothstep(0.50, 0.30, rr) * smoothstep(0.14, 0.26, rr);
		float outer = smoothstep(0.03, 0.0, abs(rr - 0.43 - 0.025 * sin(ang * 19.0))) * 0.6;
		a = ring * 1.1 + spikes * 1.1 + outer;
		col = mix(u_color.rgb, u_color2.rgb, clamp(spikes + ring * 0.4, 0.0, 1.0));
	} else if (u_style == 4) {
		// expanding shockwave ring
		float sp = smoothstep(0.0, 0.55, prog);
		float rad = mix(0.10, 0.46, sp);
		float ring = smoothstep(0.05, 0.0, abs(r - rad)) + 0.4 * smoothstep(0.09, 0.02, abs(r - rad * 0.78));
		a = ring * (1.0 - smoothstep(0.55, 1.0, prog)) * 1.3;
		col = mix(u_color.rgb, u_color2.rgb, smoothstep(0.03, 0.0, abs(r - rad)));
	} else if (u_style == 5) {
		// gold spoke disc (thunder rune)
		float disc = smoothstep(0.44, 0.40, rr) * smoothstep(0.05, 0.12, rr);
		float spokes = 0.35 + 0.65 * pow(abs(sin(ang * 22.0 + t * 0.35)), 0.45) * (0.55 + 0.45 * sin(rr * 30.0));
		float rim = smoothstep(0.035, 0.0, abs(rr - 0.43));
		float core = exp(-rr * rr * 8.0) * 0.6;
		a = disc * spokes * 0.85 + rim * 1.2 + core;
		col = mix(u_color.rgb, u_color2.rgb, clamp(rim + core + spokes * 0.25, 0.0, 1.0));
	} else if (u_style == 6) {
		// ember scorch patch
		vec2 np = uv * 3.2 + vec2(u_seed * 2.7, 0.0);
		float n = fbm(np + vec2(0.0, -t * 0.25));
		float patch = smoothstep(0.42, 0.62, n) * smoothstep(0.88, 0.32, r);
		float ember = smoothstep(0.52, 0.80, vnoise(uv * 17.0 + vec2(t * 0.8, -t * 0.5)));
		float hot = smoothstep(0.55, 0.85, vnoise(uv * 9.0 - vec2(t * 0.4, 0.0) + 7.0));
		a = patch * (0.35 + 0.65 * ember + hot * 0.5) * 1.1;
		col = mix(u_color.rgb, u_color2.rgb, clamp(ember * hot + hot * 0.4, 0.0, 1.0));
	} else if (u_style == 7) {
		// frost rune ring
		float rim = smoothstep(0.045, 0.0, abs(rr - 0.45)) + 0.55 * smoothstep(0.028, 0.0, abs(rr - 0.33));
		float dash = smoothstep(0.15, 0.0, abs(fract(ang / 6.2831853 * 24.0 + t * 0.05) - 0.5) - 0.28) * smoothstep(0.04, 0.0, abs(rr - 0.39));
		float glyph = step(0.45, hash21(vec2(floor(ang / 6.2831853 * 16.0), 4.0 + u_seed))) * smoothstep(0.06, 0.0, abs(rr - 0.25 - 0.05 * sin(ang * 16.0)));
		float spokes = pow(abs(sin(ang * 3.0)), 18.0) * smoothstep(0.36, 0.20, rr) * smoothstep(0.06, 0.14, rr) * 0.7;
		a = rim * 1.1 + dash * 0.8 + glyph * 0.7 + spokes;
		col = mix(u_color.rgb, u_color2.rgb, clamp(rim * 0.5 + dash * 0.5 + glyph * 0.4 + spokes, 0.0, 1.0));
	} else {
		// ember blast ring (burn quake)
		float sp = smoothstep(0.0, 0.5, prog);
		float rad = mix(0.08, 0.42, sp);
		float band = smoothstep(0.13, 0.0, abs(r - rad));
		float n = fbm(vec2(ang * 2.5, r * 6.0 - t * 1.5));
		float embers = smoothstep(0.35, 0.8, n) * band;
		float ring = smoothstep(0.035, 0.0, abs(r - rad)) * 0.9;
		a = (embers * 1.3 + ring) * (1.0 - smoothstep(0.6, 1.0, prog));
		col = mix(u_color.rgb, u_color2.rgb, clamp(embers * 1.2, 0.0, 1.0));
	}

	a *= grow * fade * u_alpha;
	ALBEDO = col * u_intensity * 1.3;
	ALPHA = clamp(a, 0.0, 1.0);
}
