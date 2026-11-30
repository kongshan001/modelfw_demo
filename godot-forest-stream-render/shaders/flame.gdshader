shader_type spatial;
// 火苗：交叉面片 + 程序化泪滴形 alpha + 向上流动的色带；加法混合。
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 outer_color : source_color = vec4(1.0, 0.32, 0.06, 1.0);
uniform vec4 inner_color : source_color = vec4(1.0, 0.82, 0.32, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.98, 0.88, 1.0);
uniform float intensity = 1.0;
uniform float seed = 0.0;

varying vec2 v_uv;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void vertex() {
	v_uv = UV;
}

void fragment() {
	float t = TIME * 2.4 + seed;
	vec2 uv = v_uv;
	float yy = clamp(uv.y, 0.0, 1.0);
	float sway = sin(yy * 6.5 - t * 2.1 + seed) * 0.075 * yy;
	float x = (uv.x - 0.5) + sway;
	float width = 0.34 * (1.0 - yy * 0.90) * smoothstep(0.0, 0.16, yy) + 0.016;
	float body = smoothstep(width, width * 0.18, abs(x));
	float top = smoothstep(1.0, 0.62, yy);
	float flick = 0.76 + 0.16 * sin(t * 5.7 + seed * 9.0) + 0.08 * sin(t * 11.3 + seed * 3.0);
	float a = body * top * flick * intensity;
	vec3 col = mix(outer_color.rgb, inner_color.rgb, smoothstep(0.12, 0.62, yy));
	col = mix(col, core_color.rgb, smoothstep(0.55, 0.95, yy) * 0.7);
	col *= 1.0 + 0.35 * (1.0 - yy);
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 1.0);
}
