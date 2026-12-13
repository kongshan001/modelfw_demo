// Ribbon streamer: UV gradient, moving streaks, edge glow and dissolve.
// u_mode=0 uses the 6-bone Blender Flutter animation; u_mode=1 bends the
// procedural mesh in the vertex shader.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform float u_mode : hint_range(0.0, 1.0) = 0.0;
uniform vec4 u_tint : source_color = vec4(1.0);
uniform float u_brightness : hint_range(0.2, 3.0) = 1.0;
uniform float u_uv_speed : hint_range(0.0, 4.0) = 1.0;
uniform float u_opacity : hint_range(0.0, 1.0) = 0.9;
uniform float u_dissolve : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_world;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (u_mode > 0.5) {
		float t = UV.x;
		VERTEX.x += sin(TIME * 2.4 + t * 5.2) * 0.055 * t;
		VERTEX.z += cos(TIME * 2.0 + t * 4.1) * 0.040 * t;
	}
}

void fragment() {
	float u = UV.x;
	float v = UV.y;
	vec3 c = mix(vec3(0.35, 1.0, 0.84), vec3(0.44, 0.75, 1.0), smoothstep(0.0, 0.55, u));
	c = mix(c, vec3(0.75, 0.40, 1.0), smoothstep(0.45, 1.0, u));
	float edge = smoothstep(0.5, 0.0, abs(v - 0.5));
	float streak = 0.55 + 0.45 * sin(u * 46.0 - TIME * 6.0 * u_uv_speed + v * 4.0);
	float n = hash21(UV * vec2(23.0, 7.0) + 3.1);
	float mask = smoothstep(u_dissolve - 0.08, u_dissolve + 0.08, n);
	float a = u_opacity * edge * streak * (0.55 + 0.45 * (1.0 - u)) * mask;
	ALBEDO = c * u_tint.rgb * u_brightness;
	ALPHA = clamp(a, 0.0, 1.0);
}
