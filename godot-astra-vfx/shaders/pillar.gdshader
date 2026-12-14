shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

// Light column / laser shader for CylinderMesh (original procedural).
// mode 0 honeycomb shell, 1 laser beam, 2 scarlet pillar, 3 hot core, 4 noise shaft.
uniform vec4 u_color : source_color = vec4(1.0, 0.82, 0.36, 1.0);
uniform vec4 u_core_color : source_color = vec4(1.0, 0.96, 0.82, 1.0);
uniform int u_mode = 0;
uniform float u_t = 0.0;
uniform float u_local_t = 0.0;
uniform float u_time = 0.0;
uniform float u_height = 7.5;
uniform float u_intensity = 1.0;
uniform float u_alpha = 1.0;
uniform float u_width = 0.9;

varying float v_h;
varying float v_around;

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

void vertex() {
	v_h = clamp(VERTEX.y / u_height + 0.5, 0.0, 1.0);
	v_around = UV.x;
}

void fragment() {
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float lt = clamp(u_local_t, 0.0, 1.0);
	float appear = smoothstep(0.0, 0.16, lt);
	float fade = 1.0 - smoothstep(0.78, 1.0, lt);
	float h = clamp(v_h, 0.0, 1.0);
	float top_fade = 1.0 - smoothstep(0.50, 1.0, h);
	float bottom = smoothstep(0.0, 0.05, h);
	float a = 0.0;
	vec3 col = u_color.rgb;
	float t = u_time;

	if (u_mode == 0) {
		// honeycomb shell wrapped round the cylinder
		vec2 hp = vec2(v_around * 14.0, h * (u_height / max(0.2, u_width)) * 3.6);
		vec2 hq = hp - hex_center(hp);
		float edge = smoothstep(0.12, 0.03, hex_edge(hq));
		float cell = smoothstep(0.42, 0.0, hex_edge(hq));
		float streaks = fbm(vec2(v_around * 20.0, h * 5.0 - t * 1.4));
		a = (edge * 0.80 + cell * 0.10 + streaks * 0.12) * top_fade * bottom * (0.55 + 0.55 * facing);
		col = mix(u_color.rgb, u_core_color.rgb, clamp(edge * (0.35 + 0.55 * h) + cell * 0.3, 0.0, 1.0));
	} else if (u_mode == 1) {
		// laser: bright centre line (cylinder silhouette facing), moving bands
		float bands = 0.78 + 0.22 * sin(h * 26.0 - t * 16.0);
		a = pow(facing, 3.0) * bands * (0.62 + 0.22 * fbm(vec2(v_around * 8.0, h * 10.0 - t * 5.0)));
		col = mix(u_color.rgb, u_core_color.rgb, pow(facing, 2.0));
	} else if (u_mode == 2) {
		// scarlet pillar: translucent shaft + streak grain
		float streaks = fbm(vec2(v_around * 18.0, h * 4.0 - t * 1.2));
		float grain = smoothstep(0.35, 0.85, streaks);
		a = (0.10 + 0.30 * pow(facing, 1.7) + grain * 0.40) * top_fade * bottom;
		col = mix(u_color.rgb, u_core_color.rgb, clamp(pow(facing, 4.0) * 0.85 + grain * 0.22, 0.0, 1.0));
	} else if (u_mode == 3) {
		// white-hot core column
		float pulse = 0.85 + 0.15 * sin(h * 18.0 - t * 10.0);
		a = pow(facing, 1.6) * pulse * bottom * top_fade;
		col = u_core_color.rgb;
	} else {
		// noisy translucent shaft (fallback)
		float streaks = fbm(vec2(v_around * 16.0, h * 6.0 - t * 2.0));
		a = pow(facing, 1.8) * (0.45 + 0.6 * streaks) * bottom * top_fade;
		col = u_color.rgb;
	}

	a *= appear * fade * u_alpha;
	ALBEDO = col * u_intensity * 1.15;
	ALPHA = clamp(a, 0.0, 1.0);
}
