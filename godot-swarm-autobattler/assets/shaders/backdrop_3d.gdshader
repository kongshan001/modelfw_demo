shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

// Deep-forge backdrop: vertical gradient + horizon glow + faint scanlines and
// stars. Procedural (no texture, no third-party art).

uniform vec3 top_color : source_color = vec3(0.008, 0.022, 0.036);
uniform vec3 bottom_color : source_color = vec3(0.035, 0.095, 0.110);
uniform vec3 glow_color : source_color = vec3(0.080, 0.360, 0.390);
uniform float glow_strength = 0.70;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 uv = UV;
	vec3 col = mix(bottom_color, top_color, smoothstep(0.0, 1.0, uv.y));
	float horizon = exp(-pow((uv.y - 0.55) * 7.0, 2.0));
	col += glow_color * horizon * glow_strength;
	vec2 c = uv - vec2(0.5, 0.56);
	col += glow_color * exp(-dot(c, c) * 14.0) * 0.45;
	// Faction haze behind each gate cluster.
	float l = exp(-pow((uv.x - 0.10) * 3.2, 2.0)) * exp(-pow((uv.y - 0.52) * 7.0, 2.0));
	float r = exp(-pow((uv.x - 0.90) * 3.2, 2.0)) * exp(-pow((uv.y - 0.52) * 7.0, 2.0));
	col += vec3(0.03, 0.30, 0.28) * l * 0.45;
	col += vec3(0.38, 0.06, 0.04) * r * 0.45;
	// Sparse stars in the upper third; static, cheap.
	vec2 cell = floor(uv * vec2(240.0, 150.0));
	float star = step(0.9965, hash21(cell)) * smoothstep(0.30, 0.62, uv.y);
	col += vec3(0.55, 0.78, 0.85) * star * 0.55;
	// Faint horizontal scanlines (forge machinery read).
	col *= 0.94 + 0.06 * sin(uv.y * 520.0);
	ALBEDO = col;
}
