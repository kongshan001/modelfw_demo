shader_type canvas_item;
render_mode unshaded, blend_mix;

// 模式 2 · UV 滚动：可平铺水纹图按屏幕方向平移采样坐标（方向固定，不随河道弯）。
uniform sampler2D u_field : filter_linear, repeat_disable;
uniform sampler2D u_noise : filter_linear, repeat_enable;
uniform float u_time = 0.0;
uniform float u_scale = 1.0;
uniform float u_speed = 1.0;
uniform float u_strength = 1.0;
uniform float u_opacity = 0.9;
uniform float u_dir_deg = 0.0;
uniform vec2 u_world = vec2(1280.0, 720.0);

void fragment() {
	vec4 fld = texture(u_field, UV);
	float cov = fld.g;
	if (cov < 0.01) {
		discard;
	}
	float ang = radians(u_dir_deg);
	vec2 dir = vec2(cos(ang), sin(ang));
	vec2 p = UV * u_world / (128.0 * max(u_scale, 0.2));
	vec2 uv1 = p + dir * u_time * 0.22 * u_speed;
	vec4 n1 = texture(u_noise, uv1);
	vec2 uv2 = p * 1.7 + dir * u_time * 0.36 * u_speed + vec2(0.37, 0.11);
	vec4 n2 = texture(u_noise, uv2);
	float wav = n1.r * 0.65 + n2.g * 0.35;
	float hl = smoothstep(0.58, 0.80, wav);
	float hl2 = smoothstep(0.68, 0.88, n1.b) * 0.55;
	float depth = fld.r;
	vec3 shallow = vec3(0.56, 0.80, 0.76);
	vec3 deep = vec3(0.14, 0.42, 0.50);
	vec3 col = mix(shallow, deep, smoothstep(0.04, 0.80, depth));
	col *= 0.86 + 0.28 * wav;
	col += vec3(0.82, 0.96, 0.95) * (hl * 0.36 + hl2 * 0.26) * u_strength;
	float alpha = cov * u_opacity * mix(0.62, 0.93, depth);
	COLOR = vec4(col, alpha);
}
