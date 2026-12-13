// Pond water: vertex waves, layered caustics, fish ripples and a fake fresnel
// sheen. Unshaded because this Intel GL Compatibility box ignores light nodes
// for standard materials (see docs/TECH.md §8).
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec4 u_tint : source_color = vec4(1.0);
uniform float u_brightness : hint_range(0.2, 3.0) = 1.0;
uniform vec2 u_fish_pos[8];

varying vec3 v_world;

float wave_height(vec2 p, float t) {
	return sin(p.x * 0.8 + t * 0.9) * 0.030
		+ sin(p.y * 1.1 - t * 0.7) * 0.024
		+ sin((p.x + p.y) * 0.5 + t * 0.4) * 0.020
		+ sin(p.x * 2.7 - p.y * 1.9 + t * 1.6) * 0.006;
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = wave_height(wp.xz, TIME);
	VERTEX.y += h;
	v_world = wp + vec3(0.0, h, 0.0);
	float dx = 0.8 * 0.030 * cos(wp.x * 0.8 + TIME * 0.9)
		+ 0.5 * 0.020 * cos((wp.x + wp.z) * 0.5 + TIME * 0.4)
		+ 2.7 * 0.006 * cos(wp.x * 2.7 - wp.z * 1.9 + TIME * 1.6);
	float dz = 1.1 * 0.024 * cos(wp.z * 1.1 - TIME * 0.7)
		+ 0.5 * 0.020 * cos((wp.x + wp.z) * 0.5 + TIME * 0.4)
		- 1.9 * 0.006 * cos(wp.x * 2.7 - wp.z * 1.9 + TIME * 1.6);
	NORMAL = normalize(vec3(-dx, 1.0, -dz));
}

void fragment() {
	vec2 p = v_world.xz;
	float r = length(p);
	vec3 deep = vec3(0.012, 0.055, 0.075);
	vec3 shallow = vec3(0.045, 0.210, 0.215);
	vec3 col = mix(shallow, deep, smoothstep(2.2, 8.6, r));

	// two crossing caustic sheets
	float c1 = 0.5 + 0.5 * sin(p.x * 2.3 + TIME * 0.8 + sin(p.y * 1.7));
	float c2 = 0.5 + 0.5 * sin((p.x + p.y) * 1.3 - TIME * 0.55 + cos(p.x * 1.1));
	float caustic = pow(c1 * c2, 3.0);
	col += vec3(0.12, 0.46, 0.42) * caustic * 0.30;

	// soft sparkle
	float sp = pow(max(0.0, sin(p.x * 4.7 + TIME * 1.2) * sin(p.y * 3.9 - TIME * 1.0)), 34.0);
	col += vec3(0.60, 0.95, 0.90) * sp * 0.34;

	// fish ripple rings (unused slots sit at 9999,9999)
	for (int i = 0; i < 8; i++) {
		vec2 d = p - u_fish_pos[i];
		float dist = length(d);
		float ring = 0.5 + 0.5 * sin(dist * 15.0 - TIME * 3.1 + float(i) * 1.7);
		ring = pow(ring, 8.0) * exp(-dist * 0.85);
		col += vec3(0.28, 0.62, 0.58) * ring * 0.18;
	}

	float fres = pow(1.0 - clamp(dot(NORMAL, normalize(VIEW)), 0.0, 1.0), 3.0);
	col += vec3(0.42, 0.66, 0.78) * fres * 0.16;

	ALBEDO = col * u_tint.rgb * u_brightness;
}
