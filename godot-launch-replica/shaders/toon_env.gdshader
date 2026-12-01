shader_type spatial;
// 灯湾旅店 · 环境手绘图集 toon 材质（P0-1，原创）。
// 不依赖引擎光源：单主光 3 阶（1.0 / 0.82 / 0.62）+ 顶点 AO + 冷色暗部 + 8% 边缘光。
// 图集 4×4：UV 为世界尺寸平铺坐标，UV2.x 为图集格号；顶点色 RGB=底色（线性），A=AO。
render_mode unshaded, cull_disabled, depth_draw_opaque;

uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 sun_dir = vec3(-0.42, 0.82, -0.46);
uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform float brightness : hint_range(0.6, 1.6) = 1.06;
uniform float tex_gamma : hint_range(0.5, 1.2) = 0.78;
uniform vec3 shade_tint : source_color = vec3(0.82, 0.86, 1.0);
uniform vec3 night_tint : source_color = vec3(0.38, 0.44, 0.72);

varying vec4 v_col;
varying vec2 v_uv;
varying float v_cell;
varying vec3 v_world;

void vertex() {
	v_col = COLOR;
	v_uv = UV;
	v_cell = UV2.x;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float idx = floor(v_cell + 0.5);
	vec2 cell = vec2(mod(idx, 4.0), floor(idx / 4.0));
	vec2 f = fract(v_uv);
	// 2px 内缩，防止 mipmap / 过滤串格
	vec2 auv = (cell + vec2(0.008) + f * 0.984) * 0.25;
	vec3 t = pow(texture(tex, auv).rgb, vec3(tex_gamma));
	// 低频宏观色差，避免大面积单色
	float macro = 0.95 + 0.08 * (0.5 + 0.5 * sin(v_world.x * 1.25 + sin(v_world.z * 0.9) * 1.3) * cos(v_world.z * 1.05 - v_world.x * 0.65));
	vec3 albedo = t * v_col.rgb * brightness * macro;

	vec3 n = normalize(NORMAL);
	vec3 l = normalize((VIEW_MATRIX * vec4(sun_dir, 0.0)).xyz);
	float ndl = dot(n, l);
	float band = mix(0.72, 0.90, smoothstep(-0.22, 0.12, ndl));
	band = mix(band, 1.0, smoothstep(0.42, 0.62, ndl));

	float ao = clamp(v_col.a, 0.55, 1.0);
	float rim = 0.06 * pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 3.0);
	float shade = 1.0 - smoothstep(-0.1, 0.85, ndl);

	vec3 lit = albedo * (band * ao + rim);
	lit = mix(lit, lit * shade_tint, shade * 0.32);

	float lum = dot(lit, vec3(0.299, 0.587, 0.114));
	vec3 night_col = vec3(lum) * night_tint * 1.25 + vec3(0.022, 0.028, 0.055);
	lit = mix(lit, night_col, night * 0.78);

	ALBEDO = lit;
}
