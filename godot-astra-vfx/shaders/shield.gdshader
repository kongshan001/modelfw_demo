shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

// Bubble shield shell (SphereMesh). Fresnel rim + swirling bands + optional lightning.
uniform vec4 u_color : source_color = vec4(0.55, 0.72, 1.0, 1.0);
uniform vec4 u_core : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float u_t = 0.0;
uniform float u_local_t = 0.0;
uniform float u_time = 0.0;
uniform float u_intensity = 1.0;
uniform float u_alpha = 1.0;
uniform float u_seed = 0.0;
uniform float u_lightning = 0.0;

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

void fragment() {
	float rim = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	float rim2 = pow(rim, 2.6);
	float edge = smoothstep(0.35, 0.92, rim);
	float t = u_time + u_seed * 2.0;
	float bands = 0.5 + 0.5 * sin(UV.x * 12.0 + UV.y * 10.0 - t * 2.4);
	float band_mask = smoothstep(0.62, 0.95, bands) * edge * 0.55;
	float swirl = pow(0.5 + 0.5 * sin(atan(UV.y - 0.5, UV.x - 0.5) * 4.0 + UV.y * 9.0 - t * 1.8), 4.0) * edge * 0.45;
	float sparks = step(0.94, vnoise(UV * 26.0 + vec2(t * 0.6, -t * 0.4))) * edge * 0.9;
	float bolt = 0.0;
	if (u_lightning > 0.5) {
		float seg = floor((UV.y + UV.x * 0.15) * 9.0);
		float zx = (hash21(vec2(seg, u_seed)) - 0.5) * 0.22;
		float zig = smoothstep(0.045, 0.0, abs(UV.x - 0.5 - zx + 0.1 * sin(UV.y * 36.0 + t * 9.0)));
		bolt = zig * edge * smoothstep(0.12, 0.3, UV.y) * smoothstep(0.92, 0.7, UV.y);
	}
	float lt = clamp(u_local_t, 0.0, 1.0);
	float appear = smoothstep(0.0, 0.16, lt);
	float fade = 1.0 - smoothstep(0.78, 1.0, lt);
	float a = (rim2 * 0.75 + band_mask + swirl + sparks + bolt * 1.0) * appear * fade;
	vec3 col = mix(u_color.rgb, u_core.rgb, clamp(rim2 * 0.5 + edge * 0.25 + bolt + sparks, 0.0, 1.0));
	ALBEDO = col * u_intensity * 1.2;
	ALPHA = clamp(a * u_alpha, 0.0, 1.0);
}
