shader_type spatial;
// 灯湾旅店 · 湖面（T-008 色板整改）：浅/中/深 3 阶 + 岸线泡沫 + 碎金 + 夜间荧光。原创 shader。
render_mode unshaded, cull_disabled, depth_draw_opaque;

uniform vec4 shallow_color : source_color = vec4(0.375, 0.635, 0.620, 1.0);
uniform vec4 mid_color : source_color = vec4(0.205, 0.475, 0.525, 1.0);
uniform vec4 deep_color : source_color = vec4(0.110, 0.290, 0.375, 1.0);
uniform vec4 night_color : source_color = vec4(0.102, 0.165, 0.361, 1.0);
uniform float night : hint_range(0.0, 1.0) = 0.0;

varying vec3 world_pos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float d = length(world_pos.xz);
	vec3 col = mix(shallow_color.rgb, mid_color.rgb, smoothstep(6.9, 10.5, d));
	col = mix(col, deep_color.rgb, smoothstep(10.5, 17.0, d));

	// 岸线泡沫 + 湿沙过渡
	float foam = smoothstep(6.95, 7.12, d) * (1.0 - smoothstep(7.12, 7.9, d));
	col = mix(col, vec3(0.93, 0.94, 0.86), foam * 0.65);

	// 缓慢微波纹（横向）
	float w = sin(world_pos.x * 1.25 + TIME * 0.45) * sin(world_pos.z * 1.55 - TIME * 0.35);
	col += vec3(0.014, 0.026, 0.028) * w;
	float ripple = sin((world_pos.x + world_pos.z) * 3.0 + TIME * 0.6) * 0.5 + 0.5;
	col += vec3(0.012, 0.02, 0.02) * smoothstep(0.85, 1.0, ripple);

	// 阳光碎金：小亮点（避免整格白块）
	vec2 scaled = world_pos.xz * 3.2 + vec2(TIME * 0.2, -TIME * 0.15);
	vec2 cell = floor(scaled);
	vec2 f = fract(scaled) - 0.5;
	float dot_mask = smoothstep(0.16, 0.02, length(f));
	float spark = step(0.975, hash(cell)) * dot_mask;
	float twinkle = 0.55 + 0.45 * sin(TIME * 2.6 + hash(cell + 13.0) * 20.0);
	col = mix(col, vec3(1.0, 0.96, 0.84), spark * twinkle * 0.75 * (1.0 - night));

	vec3 night_col = night_color.rgb + vec3(0.03, 0.12, 0.18) * (0.5 + 0.5 * sin(TIME * 0.7 + world_pos.x * 0.6));
	col = mix(col, night_col, night);

	ALBEDO = col;
	ALPHA = 1.0;
	EMISSION = night_col * night * 0.28 + vec3(spark * twinkle * 0.08 * (1.0 - night));
}
