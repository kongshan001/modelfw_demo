shader_type spatial;
// 灯湾旅店 · 湖面：径向深浅 + 岸线泡沫 + 碎金波光 + 夜晚荧光。原创 shader。
render_mode unshaded, cull_disabled, depth_draw_opaque;

uniform vec4 shallow_color : source_color = vec4(0.38, 0.74, 0.78, 1.0);
uniform vec4 deep_color : source_color = vec4(0.10, 0.32, 0.46, 1.0);
uniform vec4 night_color : source_color = vec4(0.03, 0.08, 0.20, 1.0);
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
	vec3 col = mix(shallow_color.rgb, deep_color.rgb, smoothstep(7.0, 14.0, d));

	// 岸线泡沫
	float foam = smoothstep(7.12, 7.3, d) * (1.0 - smoothstep(7.3, 7.95, d));
	col = mix(col, vec3(0.95, 0.98, 0.95), foam * 0.7);

	// 缓慢微波纹
	float w = sin(world_pos.x * 1.4 + TIME * 0.5) * sin(world_pos.z * 1.7 - TIME * 0.4);
	col += vec3(0.018, 0.03, 0.032) * w;

	// 阳光碎金
	vec2 cell = floor(world_pos.xz * 3.4 + vec2(TIME * 0.22, -TIME * 0.16));
	float spark = step(0.972, hash(cell));
	float twinkle = 0.55 + 0.45 * sin(TIME * 3.0 + hash(cell + 13.0) * 20.0);
	col = mix(col, vec3(1.0), spark * twinkle * 0.85 * (1.0 - night));

	// 夜晚：蓝紫底色 + 缓慢荧光
	vec3 night_col = night_color.rgb + vec3(0.04, 0.15, 0.22) * (0.5 + 0.5 * sin(TIME * 0.8 + world_pos.x * 0.7));
	col = mix(col, night_col, night);

	ALBEDO = col;
	ALPHA = 1.0;
	EMISSION = night_col * night * 0.3 + vec3(spark * twinkle * 0.12 * (1.0 - night));
}
