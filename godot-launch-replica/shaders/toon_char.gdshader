shader_type spatial;
// 灯湾旅店 · 角色 toon 材质（KayKit 贴图 + 3 阶光 + 边缘光 + 夜色），与场景同一主光。
// 不使用引擎直射光（Intel GL Compatibility 不稳定），只用法线方向做 band。
render_mode unshaded, cull_disabled, depth_draw_opaque;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec3 sun_dir = vec3(-0.42, 0.82, -0.46);
uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform vec3 shade_tint : source_color = vec3(0.80, 0.86, 1.0);
uniform vec3 night_tint : source_color = vec3(0.42, 0.48, 0.76);

void fragment() {
	vec4 c = texture(albedo_tex, UV);
	vec3 base = c.rgb * tint.rgb * tint.a;
	vec3 n = normalize(NORMAL);
	vec3 l = normalize((VIEW_MATRIX * vec4(sun_dir, 0.0)).xyz);
	float ndl = dot(n, l);
	float band = mix(0.76, 0.90, smoothstep(-0.25, 0.10, ndl));
	band = mix(band, 1.0, smoothstep(0.40, 0.62, ndl));
	float rim = 0.10 * pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 2.6);
	float shade = 1.0 - smoothstep(-0.1, 0.85, ndl);

	vec3 lit = base * (band + rim);
	lit = mix(lit, lit * shade_tint, shade * 0.30);

	float lum = dot(lit, vec3(0.299, 0.587, 0.114));
	vec3 night_col = vec3(lum) * night_tint * 1.3 + vec3(0.024, 0.03, 0.06);
	lit = mix(lit, night_col, night * 0.72);

	ALBEDO = lit;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
