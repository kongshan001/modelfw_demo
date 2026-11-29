shader_type spatial;
render_mode unshaded, cull_disabled;

// Surrounding deck plate under the 3D arena. Fills the screen area around the
// playfield with a dark forge gradient + faction haze instead of pure black.

uniform vec3 base_color : source_color = vec3(0.010, 0.022, 0.032);
uniform vec3 glow_color : source_color = vec3(0.030, 0.170, 0.180);
uniform vec3 ally_color : source_color = vec3(0.216, 0.878, 0.780);
uniform vec3 enemy_color : source_color = vec3(1.000, 0.384, 0.282);

void fragment() {
	vec2 uv = UV;
	vec3 col = base_color;
	// Cheap radial/side gradients (no exp/pow: this plane covers the screen).
	float d = length((uv - vec2(0.5, 0.54)) * vec2(1.1, 1.5));
	col += glow_color * (1.0 - smoothstep(0.0, 0.72, d)) * 0.55;
	float l = (1.0 - smoothstep(0.0, 0.32, abs(uv.x - 0.05))) * (1.0 - smoothstep(0.0, 0.55, abs(uv.y - 0.52)));
	float r = (1.0 - smoothstep(0.0, 0.32, abs(uv.x - 0.95))) * (1.0 - smoothstep(0.0, 0.55, abs(uv.y - 0.52)));
	col += ally_color * l * 0.12 + enemy_color * r * 0.12;
	col += vec3(0.010, 0.026, 0.032) * (1.0 - smoothstep(0.0, 0.08, abs(fract(uv.x * 12.0) - 0.5)));
	float vig = smoothstep(1.05, 0.25, length(uv - 0.5));
	col *= 0.45 + 0.55 * vig;
	ALBEDO = col;
}
