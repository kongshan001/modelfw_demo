shader_type spatial;
// 树冠/灌木：低模面片 + 顶点风摆 + 逆光透叶。顶点色变化由建模时写入。
render_mode diffuse_lambert, specular_disabled, cull_disabled;

uniform float sway_amount = 0.10;
uniform float wind_speed = 1.0;
uniform vec4 backlight_color : source_color = vec4(1.0, 0.78, 0.42, 1.0);
uniform float backlight_amount = 0.22;
uniform vec3 tint = vec3(1.0);

varying vec3 v_world;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void vertex() {
	float h = smoothstep(1.0, 6.0, VERTEX.y);
	float phase = MODEL_MATRIX[3].x * 0.7 + MODEL_MATRIX[3].z * 0.45;
	float s = sin(TIME * wind_speed * 1.05 + phase) + 0.45 * sin(TIME * wind_speed * 2.3 + phase * 1.7);
	VERTEX.x += s * sway_amount * (0.35 + h);
	VERTEX.z += cos(TIME * wind_speed * 0.83 + phase) * sway_amount * 0.6 * (0.35 + h);
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 col = COLOR.rgb * tint;
	float n = hash12(floor(v_world.xz * 3.0) + floor(v_world.y * 2.0));
	col *= 0.94 + 0.12 * n;
	ALBEDO = col;
	ROUGHNESS = 0.92;
	SPECULAR = 0.05;
	BACKLIGHT = backlight_color.rgb * col * backlight_amount * (0.5 + 0.5 * n);
}
