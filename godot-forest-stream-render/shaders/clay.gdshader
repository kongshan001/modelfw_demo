shader_type spatial;
// 纯模型模式：无贴图、无阴影、无环境光依赖的暖灰陶土材质。
// 用固定方向的柔和 key/fill 明暗保留体块，避免 GL 环境切换时串色。
render_mode unshaded, cull_disabled;

uniform vec4 clay_color : source_color = vec4(0.70, 0.69, 0.66, 1.0);
uniform vec3 key_dir = vec3(-0.35, 0.75, 0.55);
uniform float ambient = 0.58;

varying vec3 v_world_normal;

void vertex() {
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(v_world_normal);
	float key = max(dot(n, normalize(key_dir)), 0.0);
	float up = n.y * 0.5 + 0.5;
	float shade = ambient + 0.30 * up + 0.28 * key;
	ALBEDO = clay_color.rgb * shade;
	ROUGHNESS = 1.0;
}
