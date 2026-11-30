shader_type spatial;
// 草叶：交叉三角叶片 + UV 高度风摆 + 实例颜色；双面渲染，不投影。
render_mode diffuse_lambert, specular_disabled, cull_disabled;

uniform vec4 base_color : source_color = vec4(0.20, 0.28, 0.10, 1.0);
uniform vec4 tip_color : source_color = vec4(0.58, 0.66, 0.28, 1.0);
uniform float sway_amount = 0.16;
uniform float wind_speed = 1.0;

varying vec3 v_instance_color;

void vertex() {
	v_instance_color = COLOR.rgb;
	vec3 wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float phase = wpos.x * 0.8 + wpos.z * 0.63;
	float sway = sin(TIME * wind_speed * 1.7 + phase) + 0.4 * sin(TIME * wind_speed * 2.9 + phase * 1.7);
	float bend = UV.y * UV.y;
	VERTEX.x += sway * sway_amount * bend;
	VERTEX.z += cos(TIME * wind_speed * 1.3 + phase) * sway_amount * 0.55 * bend;
}

void fragment() {
	vec3 col = mix(base_color.rgb, tip_color.rgb, pow(UV.y, 1.15));
	col *= mix(vec3(1.0), v_instance_color, 0.55);
	ALBEDO = col;
	ROUGHNESS = 1.0;
	EMISSION = col * 0.10;
	BACKLIGHT = vec3(0.05, 0.07, 0.02);
}
