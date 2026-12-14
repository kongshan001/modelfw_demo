shader_type canvas_item;

// Screen-space vignette (original, no textures).
uniform float u_strength = 0.55;

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float v = smoothstep(0.55, 1.45, length(uv * vec2(0.86, 1.0)));
	COLOR = vec4(0.0, 0.0, 0.0, v * u_strength);
}
