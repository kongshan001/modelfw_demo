shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

// Falling meteor / star streak billboard (head at top, tail trails down). Optional lightning.
uniform vec4 u_color : source_color = vec4(1.0, 0.62, 0.22, 1.0);
uniform vec4 u_core : source_color = vec4(1.0, 0.96, 0.85, 1.0);
uniform float u_t = 0.0;
uniform float u_time = 0.0;
uniform float u_intensity = 1.0;
uniform float u_alpha = 1.0;
uniform float u_seed = 0.0;
uniform float u_trail = 0.5;
uniform float u_lightning = 0.0;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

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
	float head_y = 0.58;
	vec2 hp = p - vec2(0.0, head_y);
	float head = exp(-dot(hp, hp) * 16.0);
	float core_head = exp(-dot(hp, hp) * 70.0);
	float tail_len = mix(0.55, 1.0, clamp(u_trail, 0.0, 1.0));
	float ty = clamp((head_y - p.y) / (head_y + 1.0 + 0.001), 0.0, 1.0);
	float in_tail = step(p.y, head_y) * smoothstep(tail_len, tail_len - 0.25, ty);
	float width = mix(0.20, 0.05, ty);
	float wob = (hash21(vec2(floor(ty * 16.0), u_seed)) - 0.5) * 0.10 * ty;
	float tail = smoothstep(width, 0.0, abs(p.x - wob)) * in_tail * (0.55 + 0.45 * sin(ty * 30.0 - u_time * 14.0));

	float bolt = 0.0;
	if (u_lightning > 0.5) {
		float seg = floor((p.y + 1.0) * 7.0);
		float zx = (hash11(seg * 1.37 + u_seed * 9.0) - 0.5) * 0.34 * step(0.25, hash11(seg * 3.1 + u_seed));
		float b = smoothstep(0.055, 0.0, abs(p.x - zx)) * smoothstep(head_y - 0.1, head_y - 0.35, p.y) * smoothstep(-1.0, -0.5, p.y);
		bolt = b * (0.7 + 0.3 * sin(p.y * 18.0 + u_time * 30.0));
	}

	float prog = clamp(u_t, 0.0, 1.0);
	float appear = smoothstep(0.0, 0.06, prog);
	float fade = 1.0 - smoothstep(0.86, 1.0, prog);
	float a = (head * 1.15 + core_head * 0.9 + tail * 0.85 + bolt * 1.1) * appear * fade;
	vec3 col = mix(u_color.rgb, u_core.rgb, clamp(head + core_head + bolt * 0.6, 0.0, 1.0));
	ALBEDO = col * u_intensity * 1.35;
	ALPHA = clamp(a * u_alpha, 0.0, 1.0);
}
