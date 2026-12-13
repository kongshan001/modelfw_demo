// Magic ring: polar energy lines, rotating rune ticks, radial pulse and dissolve.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec4 u_tint : source_color = vec4(1.0);
uniform float u_brightness : hint_range(0.2, 3.0) = 1.0;
uniform float u_uv_speed : hint_range(0.0, 4.0) = 1.0;
uniform float u_opacity : hint_range(0.0, 1.0) = 1.0;
uniform float u_dissolve : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(113.5, 271.9));
	p += dot(p, p + 61.7);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 q = UV - 0.5;
	float r = length(q) * 2.0;
	float a = atan(q.y, q.x);
	float spin = TIME * 0.25 * u_uv_speed;
	float pulse = 0.5 + 0.5 * sin(r * 22.0 - TIME * 3.2 * max(u_uv_speed, 0.2));
	float ticks = pow(0.5 + 0.5 * sin(a * 24.0 + spin * 5.0), 10.0)
		* smoothstep(0.66, 0.80, r) * smoothstep(1.02, 0.92, r);
	float wave = smoothstep(0.025, 0.0, abs(r - (0.30 + 0.68 * fract(TIME * 0.16 * u_uv_speed + 0.15))));
	vec3 c = mix(vec3(0.30, 0.96, 0.82), vec3(1.0, 0.80, 0.40), smoothstep(0.35, 1.0, r));
	float n = hash21(UV * vec2(41.0, 37.0) + 13.1);
	float mask = smoothstep(u_dissolve - 0.08, u_dissolve + 0.08, n);
	float a_out = u_opacity * (0.28 + 0.42 * pulse + 0.55 * ticks + 0.55 * wave) * mask;
	ALBEDO = c * u_tint.rgb * u_brightness;
	ALPHA = clamp(a_out, 0.0, 1.0);
}
