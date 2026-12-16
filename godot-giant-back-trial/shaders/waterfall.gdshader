// 瀑布水流：UV 纵向滚动 + 边缘淡出。
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform sampler2D flow_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float scroll_speed = 0.62;
uniform float uv_v_scale = 1.5;
uniform vec4 tint : source_color = vec4(0.82, 0.95, 1.0, 1.0);
uniform float brightness = 1.65;
uniform float edge_x = 0.16;
uniform float edge_y = 0.06;
uniform float alpha_max = 0.94;
uniform float fog_density = 0.020;
uniform vec4 fog_color : source_color = vec4(0.13, 0.20, 0.32, 1.0);

varying vec3 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = UV;
	uv.y += TIME * scroll_speed;
	vec3 c = texture(flow_tex, uv * vec2(1.0, uv_v_scale)).rgb * tint.rgb * brightness;
	float ax = smoothstep(0.0, edge_x, UV.x) * smoothstep(1.0, 1.0 - edge_x, UV.x);
	float ay = smoothstep(0.0, edge_y, UV.y) * smoothstep(1.0, 1.0 - edge_y, UV.y);
	float dist = length(CAMERA_POSITION_WORLD - v_world);
	float fogf = 1.0 - exp(-fog_density * fog_density * dist * dist);
	c = mix(c, fog_color.rgb * 1.25, fogf * 0.65);
	ALBEDO = c;
	ALPHA = ax * ay * alpha_max;
}
