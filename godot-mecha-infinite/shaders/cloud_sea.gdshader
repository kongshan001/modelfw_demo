shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, shadows_disabled;

// 云海平面：程序化 fbm 云团 + 距离雾，用来隐藏地形边界。
uniform vec3 cam_pos = vec3(0.0);
uniform vec3 cloud_color : source_color = vec3(0.97, 0.98, 1.0);
uniform vec3 shade_color : source_color = vec3(0.66, 0.77, 0.90);
uniform vec3 fog_color : source_color = vec3(0.77, 0.86, 0.94);
uniform float fog_end = 185.0;
uniform float drift = 0.004;

varying vec3 v_wpos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm3(vec2 p) {
	float s = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 3; i++) {
		s += vnoise(p) * amp;
		p = p * 2.07 + vec2(13.7, 7.1);
		amp *= 0.5;
	}
	return s;
}

void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = v_wpos.xz * 0.016 + vec2(TIME * drift, TIME * drift * 0.5);
	float a = fbm3(p);
	float b = fbm3(p * 2.7 + vec2(4.0, -2.0));
	float fluff = smoothstep(0.28, 0.70, a * 0.70 + b * 0.38);
	vec3 col = mix(shade_color, cloud_color, fluff);
	float d = distance(cam_pos, v_wpos);
	float f = clamp(d / fog_end, 0.0, 1.0);
	f = f * f * (3.0 - 2.0 * f);
	ALBEDO = mix(col, fog_color, f);
}
