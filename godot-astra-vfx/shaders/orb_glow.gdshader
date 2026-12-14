shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

// Camera-facing additive billboard sprite (original procedural).
// mode 0 soft glow, 1 swirl orb, 2 ring vortex, 3 star burst, 4 soft halo.
uniform vec4 u_color : source_color = vec4(1.0, 0.7, 0.3, 1.0);
uniform vec4 u_core : source_color = vec4(1.0, 0.95, 0.85, 1.0);
uniform int u_mode = 0;
uniform float u_t = 0.0;
uniform float u_time = 0.0;
uniform float u_intensity = 1.0;
uniform float u_alpha = 1.0;
uniform float u_spin = 0.0;
uniform float u_inner = 0.55;
uniform float u_seed = 0.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ang = atan(p.y, p.x) + u_spin;
	float prog = clamp(u_t, 0.0, 1.0);
	float appear = smoothstep(0.0, 0.08, prog);
	float fade = 1.0 - smoothstep(0.82, 1.0, prog);
	float a = 0.0;
	vec3 col = u_color.rgb;
	float t = u_time + u_seed * 4.0;

	if (u_mode == 0) {
		a = exp(-r * r * 5.0) * 0.9 + exp(-r * r * 22.0) * 0.8;
		col = mix(u_color.rgb, u_core.rgb, exp(-r * r * 12.0));
	} else if (u_mode == 1) {
		// swirl orb: spiral arms, dark eye, soft rim
		float n = 0.5 + 0.5 * sin(ang * 3.0 + r * 9.0 - t * 2.4);
		float n2 = 0.5 + 0.5 * sin(ang * 5.0 - r * 6.0 + t * 1.7);
		float ring = smoothstep(u_inner * 0.55, u_inner * 0.95, r) * smoothstep(1.0, 0.80, r);
		float eye = smoothstep(u_inner * 0.40, u_inner * 0.66, r);
		a = ring * eye * (0.35 + 0.9 * n * n2) + smoothstep(0.16, 0.0, r) * 0.85;
		col = mix(u_color.rgb, u_core.rgb, clamp(smoothstep(0.9, 0.3, r) * 0.3 + n * 0.32, 0.0, 1.0));
	} else if (u_mode == 2) {
		// ring vortex: bright ring with swirling bands, transparent core
		float ring = smoothstep(0.18, 0.02, abs(r - 0.60));
		float n = 0.5 + 0.5 * sin(ang * 7.0 + r * 14.0 - t * 5.0);
		float swirl = smoothstep(0.92, 0.20, r) * smoothstep(0.26, 0.50, r) * (0.3 + 0.9 * n);
		a = ring * (0.8 + 0.4 * n) + swirl * 0.75;
		col = mix(u_color.rgb, u_core.rgb, clamp(ring * 0.6 + swirl * 0.25, 0.0, 1.0));
		a *= smoothstep(1.0, 0.92, r);
	} else if (u_mode == 3) {
		// star burst flare: core + 8 spikes
		float core = exp(-r * r * 14.0);
		float sx = exp(-abs(p.y) * 26.0) * exp(-abs(p.x) * 2.6);
		float sy = exp(-abs(p.x) * 26.0) * exp(-abs(p.y) * 2.6);
		vec2 d = vec2(p.x + p.y, p.x - p.y) * 0.7071;
		float sd = exp(-abs(d.y) * 30.0) * exp(-abs(d.x) * 4.0) + exp(-abs(d.x) * 30.0) * exp(-abs(d.y) * 4.0);
		a = clamp(core * 1.2 + (sx + sy) * 0.85 + sd * 0.32, 0.0, 1.0) * smoothstep(1.0, 0.85, r);
		col = mix(u_color.rgb, u_core.rgb, clamp(core + sx + sy, 0.0, 1.0));
	} else {
		a = exp(-r * r * 2.6) * 0.78 + exp(-r * r * 9.0) * 0.4;
		col = mix(u_color.rgb, u_core.rgb, exp(-r * r * 5.0) * 0.6);
	}
	ALBEDO = col * u_intensity * 1.3;
	ALPHA = clamp(a * u_alpha * appear * fade, 0.0, 1.0);
}
