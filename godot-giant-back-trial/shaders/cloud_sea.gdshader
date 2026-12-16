// 云海：大面积水平面，缓慢横移，远处融入雾色。
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform sampler2D cloud_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float uv_scale = 0.030;
uniform float scroll_speed = 0.010;
uniform vec4 tint : source_color = vec4(0.82, 0.90, 1.0, 1.0);
uniform float brightness = 0.90;
uniform float alpha_max = 0.96;
uniform float fade_dist = 0.0;
uniform vec4 fog_color : source_color = vec4(0.13, 0.20, 0.32, 1.0);

varying vec3 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = v_world.xz * uv_scale + vec2(TIME * scroll_speed, TIME * scroll_speed * 0.35);
	vec3 c = texture(cloud_tex, uv).rgb * tint.rgb * brightness;
	float l = dot(c, vec3(0.30, 0.55, 0.15));
	c = mix(vec3(l), c, 0.55);
	c = mix(c, fog_color.rgb * 1.30, 0.35);
	float dist = length(CAMERA_POSITION_WORLD - v_world);
	float far = 1.0 - exp(-dist * 0.012);
	c = mix(c, fog_color.rgb * 1.20, far * 0.85);
	ALBEDO = c;
	ALPHA = alpha_max;
}
