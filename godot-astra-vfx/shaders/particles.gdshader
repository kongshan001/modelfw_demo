shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

// GPU-animated MultiMesh particle field (original). One QuadMesh, one draw call.
// Per-instance custom data: x = angle01, y = radius01, z = speed01, w = phase01.
// Instance colour is multiplied into u_color.
uniform float u_time = 0.0;
uniform float u_t = 0.0;
uniform float u_oneshot = 1.0;
uniform int u_shape = 0;   // 0 dot, 1 star, 2 streak, 3 feather, 4 snowflake, 5 chevron, 6 arrow, 7 shard, 8 debris
uniform int u_motion = 0;  // 0 radial burst, 1 fountain up, 2 rain, 3 swirl orbit, 4 outward debris, 5 motes
uniform vec4 u_color : source_color = vec4(1.0, 0.8, 0.4, 1.0);
uniform float u_intensity = 1.0;
uniform float u_size = 1.0;
uniform float u_radius = 1.5;
uniform float u_spread = 1.0;
uniform float u_speed = 1.0;
uniform float u_gravity = 0.0;
uniform float u_amount = 1.0;
uniform float u_total = 64.0;
uniform float u_alpha = 1.0;
uniform float u_aspect = 1.0; // 1 = round quad, >1 stretches along local quad Y

varying vec3 v_col;
varying float v_life;

void vertex() {
	vec4 cd = INSTANCE_CUSTOM;
	float a = cd.x * 6.2831853;
	float b = cd.y;
	float c = cd.z;
	float d = cd.w;
	float active = step(float(INSTANCE_ID) + 0.5, u_amount * u_total);
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec2 dir = vec2(cos(a), sin(a));
	float t;
	float life;
	vec3 pos;
	float size = u_size * (0.55 + 0.75 * c);

	if (u_oneshot > 0.5) {
		float span = 0.62 + 0.30 * c;
		float lt = clamp((u_t - d * 0.18) / span, 0.0, 1.0);
		t = lt;
		life = sin(lt * 3.14159265);
	} else {
		float rate = 0.35 + 0.5 * c;
		t = fract(u_time * rate * u_speed + d);
		life = sin(t * 3.14159265);
	}

	if (u_motion == 0) {
		// radial burst
		float r = u_radius + t * u_spread * (0.45 + 0.85 * b);
		pos = origin + vec3(dir.x * r, sin(t * 3.14159265) * u_spread * 0.40 - u_gravity * t * t, dir.y * r);
	} else if (u_motion == 1) {
		// fountain upward
		float r = u_radius * b;
		pos = origin + vec3(dir.x * r, t * u_spread * (0.6 + 0.5 * c) - u_gravity * t * t, dir.y * r);
	} else if (u_motion == 2) {
		// rain falling from u_spread height
		float r = u_radius * (0.15 + 0.85 * b);
		pos = origin + vec3(dir.x * r, u_spread * (1.0 - t) + 0.15, dir.y * r);
	} else if (u_motion == 3) {
		// swirl orbit rising
		float ang = a + t * 6.2831853 * (0.7 + 0.6 * c);
		float r = u_radius * (0.35 + 0.65 * b);
		pos = origin + vec3(cos(ang) * r, t * u_spread + 0.05, sin(ang) * r);
	} else if (u_motion == 4) {
		// outward debris with arc + gravity
		float r = u_radius + t * u_spread * (0.5 + 0.9 * b);
		pos = origin + vec3(dir.x * r, 0.12 + sin(t * 3.14159265) * (0.3 + 0.7 * b) * u_gravity, dir.y * r);
	} else {
		// motes drifting up
		float ang = a + t * 1.2;
		float r = u_radius * (0.2 + 0.8 * b);
		pos = origin + vec3(cos(ang) * r, t * u_spread, sin(ang) * r);
	}
	pos.y = max(pos.y, 0.03);

	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	float sz = size * mix(0.25, 1.0, life) * active;
	// soft camera-facing billboard, optionally stretched along the screen-vertical axis
	vec3 world = pos + (right * VERTEX.x + up * VERTEX.y * u_aspect) * sz;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
	v_col = COLOR.rgb * u_color.rgb;
	v_life = life;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a = 0.0;
	if (u_shape == 0) {
		float r = length(p);
		a = smoothstep(1.0, 0.0, r);
		a *= a;
	} else if (u_shape == 1) {
		float r = length(p);
		float core = smoothstep(0.38, 0.0, r);
		float sx = exp(-abs(p.y) * 24.0) * exp(-abs(p.x) * 3.0);
		float sy = exp(-abs(p.x) * 24.0) * exp(-abs(p.y) * 3.0);
		a = clamp(core + (sx + sy) * 0.85, 0.0, 1.0) * smoothstep(1.0, 0.8, r);
	} else if (u_shape == 2) {
		float w = 0.14 * (1.0 - abs(p.y) * 0.6);
		a = smoothstep(w, 0.0, abs(p.x)) * smoothstep(1.0, 0.35, abs(p.y));
	} else if (u_shape == 3) {
		float leaf = 1.0 - smoothstep(0.0, 1.0, abs(p.x) * 2.1 / max(0.001, 1.0 - abs(p.y) * 0.92));
		a = leaf * smoothstep(1.0, 0.82, abs(p.y));
	} else if (u_shape == 4) {
		float r = length(p);
		float ang = atan(p.y, p.x);
		float spoke = smoothstep(0.09, 0.0, abs(sin(ang * 3.0)) * r) * smoothstep(0.95, 0.1, r);
		float hexr = smoothstep(0.09, 0.0, abs(r - 0.56)) * 0.55;
		float core = smoothstep(0.20, 0.0, r);
		a = clamp(spoke + hexr + core, 0.0, 1.0) * smoothstep(1.0, 0.85, r);
	} else if (u_shape == 5) {
		float v = 0.28 + abs(p.x) * 0.55;
		float band = smoothstep(0.17, 0.0, abs(p.y - v));
		float band2 = smoothstep(0.14, 0.0, abs(p.y - (v - 0.30)));
		a = clamp(band + band2 * 0.65, 0.0, 1.0) * smoothstep(1.0, 0.82, abs(p.x));
	} else if (u_shape == 6) {
		float shaft = smoothstep(0.11, 0.0, abs(p.x)) * step(p.y, 0.45) * smoothstep(-0.95, -0.55, p.y);
		float head = smoothstep(0.12, 0.56, p.y) * smoothstep(0.46, 0.0, abs(p.x)) * step(p.y, 0.78) * step(-0.2, p.y);
		a = clamp(shaft + head, 0.0, 1.0);
	} else if (u_shape == 7) {
		// shard: elongated diamond
		float d = abs(p.x) * 3.2 + abs(p.y) * 1.15;
		a = smoothstep(1.0, 0.86, d);
	} else {
		// debris: irregular triangle chunk
		float tri = step(p.y, 0.72 - abs(p.x) * 1.25) * step(-0.72, p.y) * step(abs(p.x), 0.72);
		float cut = step(abs(p.x + p.y * 0.5), 0.58);
		a = tri * cut;
	}
	ALBEDO = v_col * u_intensity * (0.55 + 0.6 * v_life) * 1.2;
	ALPHA = clamp(a * v_life * u_alpha, 0.0, 1.0);
}
