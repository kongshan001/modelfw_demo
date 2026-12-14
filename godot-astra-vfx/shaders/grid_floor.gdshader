shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque, blend_mix, shadows_disabled;

// Procedural checker-tile floor (original). No textures.
uniform vec3 u_base_a : source_color = vec3(0.105, 0.120, 0.135);
uniform vec3 u_base_b : source_color = vec3(0.145, 0.165, 0.185);
uniform vec3 u_line : source_color = vec3(0.24, 0.27, 0.31);
uniform vec3 u_bg : source_color = vec3(0.031, 0.039, 0.055);
uniform float u_tile = 1.5;
uniform float u_fade_start = 9.0;
uniform float u_fade_end = 26.0;
uniform float u_glow = 0.12;
uniform float u_bright = 1.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz / u_tile;
	vec2 cell = floor(p);
	float checker = mod(cell.x + cell.y, 2.0);
	vec3 col = mix(u_base_a, u_base_b, checker) * u_bright;
	vec2 f = fract(p);
	float lw = 0.030;
	float line = max(smoothstep(1.0 - lw, 1.0, f.x), smoothstep(lw, 0.0, f.x));
	line = max(line, max(smoothstep(1.0 - lw, 1.0, f.y), smoothstep(lw, 0.0, f.y)));
	col = mix(col, u_line * u_bright, line * 0.6);
	// faint inner tile highlight
	col += col * 0.35 * smoothstep(0.52, 0.98, f.x) * smoothstep(0.52, 0.98, f.y) * 0.4;
	float d = length(wpos.xz);
	col += col * (u_glow * exp(-d * d / 34.0));
	float fade = smoothstep(u_fade_start, u_fade_end, d);
	ALBEDO = mix(col, u_bg, fade);
}
