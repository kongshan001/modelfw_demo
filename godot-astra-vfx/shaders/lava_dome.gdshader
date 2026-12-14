shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque, blend_mix, shadows_disabled;

// Opaque molten sphere (SphereMesh). mode 0 = lava fire dome, mode 1 = dark core with glowing cracks.
// Noise is driven by object-space position (no UV seam / pole pinch).
uniform vec4 u_color : source_color = vec4(1.0, 0.42, 0.08, 1.0);
uniform vec4 u_color2 : source_color = vec4(1.0, 0.80, 0.28, 1.0);
uniform vec4 u_dark : source_color = vec4(0.13, 0.035, 0.012, 1.0);
uniform int u_mode = 0;
uniform float u_t = 0.0;
uniform float u_time = 0.0;
uniform float u_intensity = 1.0;
uniform float u_seed = 0.0;
uniform float u_alpha = 1.0;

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
	vec2 p = vec2(v_pos.x + v_pos.z * 0.55, v_pos.y - v_pos.z * 0.25) * 2.1 + vec2(u_seed * 1.3, 0.0);
	float n1 = fbm(p + vec2(u_time * 0.35, -u_time * 0.55));
	float n2 = fbm(p * 2.4 + vec2(-u_time * 0.5, u_time * 0.25) + n1 * 1.5);
	float veins = smoothstep(0.44, 0.74, n2 * 0.65 + n1 * 0.5);
	float rim = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	vec3 c;
	if (u_mode == 0) {
		c = mix(u_dark.rgb, u_color.rgb, smoothstep(0.26, 0.60, n2));
		c = mix(c, u_color2.rgb, veins * (0.65 + 0.35 * rim));
		c += u_color2.rgb * pow(rim, 2.0) * 0.35;
	} else {
		c = mix(vec3(0.035, 0.03, 0.03), u_dark.rgb, smoothstep(0.30, 0.70, n1));
		c = mix(c, u_color.rgb, veins * 0.55);
		c += u_color.rgb * pow(rim, 3.0) * 0.65;
	}
	ALBEDO = c * u_intensity * 1.1;
}
