// Sword-tip trail: UV.x follows the history (0 newest, 1 oldest), UV.y across.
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
	float across = UV.y;
	float taper = pow(1.0 - u, 1.35);
	float edge = smoothstep(0.5, 0.0, abs(across - 0.5));
	float streak = 0.60 + 0.40 * sin(u * 42.0 - TIME * 8.0 * u_uv_speed + across * 6.0);
	vec3 c = mix(vec3(1.0, 0.94, 0.78), vec3(0.40, 0.95, 1.0), smoothstep(0.0, 0.5, u));
	c = mix(c, vec3(0.70, 0.45, 1.0), smoothstep(0.5, 1.0, u));
	float n = hash21(UV * vec2(37.0, 5.0) + 2.3);
	float mask = smoothstep(u_dissolve - 0.08, u_dissolve + 0.08, n);
	ALBEDO = c * u_tint.rgb * u_brightness;
	ALPHA = clamp(u_opacity * taper * edge * streak * mask, 0.0, 1.0);
}
