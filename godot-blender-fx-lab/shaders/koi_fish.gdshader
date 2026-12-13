// Koi: vertex colors from the Blender GLB, fake key/rim/spec lighting and an
// optional procedural swim deformation for the MultiMesh comparison.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform float u_mode : hint_range(0.0, 1.0) = 0.0; // 0 = Blender skin, 1 = procedural
uniform vec4 u_tint : source_color = vec4(1.0);
uniform float u_brightness : hint_range(0.2, 3.0) = 1.0;
uniform float u_rim : hint_range(0.0, 2.0) = 0.55;

varying vec3 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (u_mode > 0.5) {
		// UV.y runs head (0) -> tail (1); bend the body laterally.
		float t = UV.y;
		float phase = MODEL_MATRIX[3].x * 2.1 + MODEL_MATRIX[3].z * 1.7;
		VERTEX.x += sin(TIME * 3.2 + phase) * 0.052 * t * t;
		VERTEX.y += sin(TIME * 2.0 + phase) * 0.010 * t * t;
	}
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	vec3 key = normalize(vec3(-0.35, 0.55, 0.75));
	float ndl = clamp(dot(n, key), 0.0, 1.0);
	float rim = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 2.2);
	float spec = pow(clamp(dot(reflect(-key, n), v), 0.0, 1.0), 26.0);
	vec3 base = COLOR.rgb;
	vec3 col = base * (0.46 + 0.54 * ndl) * u_tint.rgb * u_brightness;
	col += vec3(0.32, 0.72, 0.82) * rim * u_rim * 0.75;
	col += vec3(1.0, 0.90, 0.70) * spec * 0.22;
	ALBEDO = col;
}
