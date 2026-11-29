shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;

// Reuses the original T-026 baked arena texture as the 3D deck albedo.
// Bright pixels (lane / gate trim / tide well) stay emissive so the floor still
// reads at 3000 units and 25% thumbnail size. Distance haze matches unit_3d.

uniform sampler2D arena_tex : source_color, filter_linear, repeat_disable;
uniform vec3 fog_color : source_color = vec3(0.012, 0.030, 0.050);
uniform float fog_start = 880.0;
uniform float fog_end = 1750.0;
uniform float emission_boost = 0.55;

void fragment() {
	vec3 tex = texture(arena_tex, UV).rgb;
	// The baked deck is authored for 2D (very dark linear values); lift it so
	// the hex deck / lane / gate trim remain readable in a lit 3D scene.
	vec3 lifted = pow(tex, vec3(0.48)) * 0.46;
	float lum = dot(tex, vec3(0.299, 0.587, 0.114));
	ALBEDO = lifted;
	ROUGHNESS = 0.88;
	EMISSION = lifted * 0.30 + tex * smoothstep(0.08, 0.45, lum) * emission_boost * 2.0;
	float fog = smoothstep(fog_start, fog_end, length(VERTEX));
	ALBEDO = mix(ALBEDO, fog_color, fog);
	EMISSION *= 1.0 - fog;
}
