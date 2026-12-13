// Slash arc: tapered crescent glow with a hot core, moving streaks and dissolve.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec4 u_tint : source_color = vec4(1.0);
uniform float u_brightness : hint_range(0.2, 3.0) = 1.0;
uniform float u_uv_speed : hint_range(0.0, 4.0) = 1.0;
uniform float u_opacity : hint_range(0.0, 1.0) = 1.0;
uniform float u_dissolve : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

void fragment() {
	float u = UV.x;
	float v = UV.y;
	float taper = pow(sin(u * 3.14159), 0.55);
	float core = smoothstep(0.34, 0.0, abs(v - 0.5));
	float streak = pow(0.5 + 0.5 * sin(u * 27.0 - TIME * 9.0 * u_uv_speed + v * 3.0), 4.0);
	vec3 c = mix(vec3(1.0, 0.82, 0.42), vec3(0.50, 0.95, 1.0),
		smoothstep(0.20, 0.55, abs(v - 0.5)));
	float n = hash21(UV * vec2(31.0, 9.0) + 7.7);
	float mask = smoothstep(u_dissolve - 0.08, u_dissolve + 0.08, n);
	float a = u_opacity * taper * (0.38 + 0.62 * core + 0.38 * streak) * mask;
	ALBEDO = c * u_tint.rgb * u_brightness;
	ALPHA = clamp(a, 0.0, 1.0);
}
