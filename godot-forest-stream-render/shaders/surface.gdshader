shader_type spatial;
// 原创低模通用表面：顶点色为主，程序化细节按 surface_mode 区分地面/石头/木头/蘑菇。
// 不使用贴图；粗糙度高，保持手绘低模感。GL Compatibility 可用。
render_mode diffuse_lambert, specular_disabled, cull_disabled;

uniform int surface_mode = 0; // 0 generic, 1 ground, 2 stone, 3 wood, 4 mushroom
uniform float detail_strength = 0.14;
uniform vec4 warm_tint : source_color = vec4(1.0, 0.97, 0.90, 1.0);

varying vec3 v_world;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash12(i);
	float b = hash12(i + vec2(1.0, 0.0));
	float c = hash12(i + vec2(0.0, 1.0));
	float d = hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 col = COLOR.rgb;
	float n = vnoise(v_world.xz * 0.85) * 0.6 + vnoise(v_world.xz * 2.9) * 0.4;

	if (surface_mode == 1) {
		// 地面：低频斑驳 + 高处苔色 + 烘焙式叶影（补强 shadow map 的柔和斑驳）
		col *= 1.0 + (n - 0.5) * detail_strength * 2.0;
		float moss = smoothstep(0.55, 0.82, vnoise(v_world.xz * 0.33 + 17.0));
		col = mix(col, col * vec3(0.90, 1.02, 0.80), moss * 0.22);
		float leaf_noise = vnoise(v_world.xz * 1.25 + vnoise(v_world.xz * 0.28 + 4.0) * 2.4);
		float leaf_shadow = smoothstep(0.44, 0.60, leaf_noise);
		col *= 1.0 - 0.38 * leaf_shadow;
	} else if (surface_mode == 2) {
		// 石头：纵向纹层 + 苔痕
		float band = vnoise(vec2(v_world.x * 2.4 + v_world.z * 1.7, v_world.y * 5.5));
		col *= 0.86 + 0.24 * band;
		float moss = smoothstep(0.60, 0.86, vnoise(v_world.xz * 0.7 + 5.0)) * smoothstep(0.55, 0.9, v_world.y * 0.5);
		col = mix(col, col * vec3(0.82, 0.98, 0.72), moss * 0.3);
	} else if (surface_mode == 3) {
		// 木头：沿横轴的年轮/木纹
		float grain = sin((v_world.x + v_world.z) * 13.0 + vnoise(v_world.xz * 2.0) * 5.0);
		col *= 0.96 + 0.05 * grain;
	} else if (surface_mode == 4) {
		col *= 0.94 + 0.12 * n;
	} else {
		col *= 0.92 + 0.16 * n;
	}

	ALBEDO = col * warm_tint.rgb;
	ROUGHNESS = 0.97;
	SPECULAR = 0.08;
}
