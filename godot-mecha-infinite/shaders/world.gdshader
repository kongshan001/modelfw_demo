shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;

// 自算光照 unshaded 世界材质（GT-R17 fallback：本机 GL Compatibility 直射光/阴影不可用）。
uniform vec3 sun_dir = vec3(-0.45, 0.72, 0.53);
uniform vec3 sun_color : source_color = vec3(1.0, 0.95, 0.84);
uniform vec3 sky_color : source_color = vec3(0.48, 0.68, 0.95);
uniform vec3 ground_color : source_color = vec3(0.30, 0.34, 0.38);
uniform vec3 fog_color : source_color = vec3(0.77, 0.86, 0.94);
uniform float fog_start = 30.0;
uniform float fog_end = 185.0;
uniform vec3 cam_pos = vec3(0.0);
uniform float ambient_strength = 0.70;
uniform float sun_strength = 0.85;
uniform float rim_strength = 0.20;
uniform bool use_tint = false;
uniform bool use_flash = false;

varying vec3 v_wpos;
varying vec3 v_wn;
varying vec4 v_custom;

void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_custom = INSTANCE_CUSTOM;
}

void fragment() {
	vec3 n = normalize(v_wn);
	vec3 sd = normalize(sun_dir);
	float ndl = max(dot(n, sd), 0.0);
	float hemi = n.y * 0.5 + 0.5;
	vec3 light = mix(ground_color, sky_color, hemi) * ambient_strength + sun_color * ndl * sun_strength;
	vec3 col = COLOR.rgb;
	if (use_tint) {
		col *= v_custom.rgb;
	}
	col *= light;
	if (use_flash) {
		col += vec3(1.0, 0.94, 0.82) * clamp(v_custom.r, 0.0, 1.0) * 1.35;
	}
	vec3 vdir = normalize(cam_pos - v_wpos);
	float rim = pow(1.0 - clamp(dot(n, vdir), 0.0, 1.0), 3.0);
	col += sky_color * rim * rim_strength;
	float d = distance(cam_pos, v_wpos);
	float f = clamp((d - fog_start) / max(fog_end - fog_start, 1.0), 0.0, 1.0);
	f = f * f * (3.0 - 2.0 * f);
	ALBEDO = mix(col, fog_color, f);
}
