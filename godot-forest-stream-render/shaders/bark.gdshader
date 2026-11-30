shader_type spatial;
// 树皮：竖向沟壑 + 根部苔色。顶点色给出基础色，不使用贴图。
render_mode diffuse_lambert, specular_disabled;

uniform float ridge_strength = 0.22;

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
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x),
		mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float ridge = vnoise(vec2(v_world.x * 5.0 + v_world.z * 3.5, v_world.y * 0.9));
	float fine = vnoise(vec2(v_world.x * 13.0 + v_world.z * 11.0, v_world.y * 5.0));
	vec3 col = COLOR.rgb * (0.80 + 0.30 * ridge) * (0.94 + 0.08 * fine);
	float moss = smoothstep(0.65, 0.95, vnoise(v_world.xz * 1.2 + 9.0)) * (1.0 - smoothstep(0.4, 1.8, v_world.y));
	col = mix(col, col * vec3(0.80, 0.96, 0.66), moss * 0.35);
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.03;
}
