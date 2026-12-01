shader_type spatial;
// 灯湾旅店 · 顶点色 toon 材质（小道具/植被/回退角色）：3 阶光 + 顶点 AO + 冷暗部 + 边缘光。
// 与 toon_env 同一光向，保证全场影子/明暗一致。
render_mode unshaded, cull_disabled, depth_draw_opaque;

uniform vec3 sun_dir = vec3(-0.42, 0.82, -0.46);
uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform float brightness : hint_range(0.6, 1.6) = 1.06;
uniform vec3 shade_tint : source_color = vec3(0.82, 0.86, 1.0);
uniform vec3 night_tint : source_color = vec3(0.38, 0.44, 0.72);

varying vec4 v_col;
varying vec3 v_world;

void vertex() {
	v_col = COLOR;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float macro = 0.95 + 0.08 * (0.5 + 0.5 * sin(v_world.x * 1.25 + sin(v_world.z * 0.9) * 1.3) * cos(v_world.z * 1.05 - v_world.x * 0.65));
	vec3 albedo = v_col.rgb * brightness * macro;
	vec3 n = normalize(NORMAL);
	vec3 l = normalize((VIEW_MATRIX * vec4(sun_dir, 0.0)).xyz);
	float ndl = dot(n, l);
	float band = mix(0.72, 0.90, smoothstep(-0.22, 0.12, ndl));
	band = mix(band, 1.0, smoothstep(0.42, 0.62, ndl));
	float ao = clamp(v_col.a, 0.55, 1.0);
	float rim = 0.07 * pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 3.0);
	float shade = 1.0 - smoothstep(-0.1, 0.85, ndl);

	vec3 lit = albedo * (band * ao + rim);
	lit = mix(lit, lit * shade_tint, shade * 0.32);

	float lum = dot(lit, vec3(0.299, 0.587, 0.114));
	vec3 night_col = vec3(lum) * night_tint * 1.25 + vec3(0.022, 0.028, 0.055);
	lit = mix(lit, night_col, night * 0.78);

	ALBEDO = lit;
}
