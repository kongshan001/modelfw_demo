// 方块切面的果冻水层（地形边缘 → 海平面）：半透明青绿，顶部亮青果冻边。
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, specular_disabled;

uniform float time = 0.0;
uniform vec4 top_color : source_color = vec4(0.36, 0.95, 0.90, 1.0);
uniform vec4 bottom_color : source_color = vec4(0.04, 0.60, 0.70, 1.0);
uniform vec4 rim_color : source_color = vec4(0.86, 1.0, 0.98, 1.0);
uniform float opacity = 0.86;
uniform float sun_energy = 1.0;

varying vec3 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash21(vec2 p) {
	p = fract(p * vec2(127.11, 311.7));
	p += dot(p, p + 37.31);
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

void fragment() {
	float g = clamp(UV.y, 0.0, 1.0);  // 0 = 沙底边缘, 1 = 海平面
	vec3 col = mix(bottom_color.rgb, top_color.rgb, smoothstep(0.10, 0.92, g));
	float streak = vnoise(vec2(v_world.x * 4.0 + v_world.z * 4.0, g * 4.0 - time * 0.10));
	col *= 0.84 + 0.26 * streak;
	col += top_color.rgb * 0.10 * g;
	// 顶部果冻亮边
	float rim = smoothstep(0.84, 1.0, g);
	col = mix(col, rim_color.rgb, rim * 0.72 * sun_energy);
	// 底部略暗，表现半透明厚度
	col *= 0.82 + 0.18 * smoothstep(0.0, 0.35, g);
	float alpha = mix(0.62, 0.86, g);
	alpha = max(alpha, rim * 0.92);
	ALBEDO = col;
	ALPHA = clamp(alpha * opacity, 0.0, 0.96);
}
