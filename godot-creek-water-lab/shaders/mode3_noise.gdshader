shader_type canvas_item;
render_mode unshaded, blend_mix;

// 模式 3 · 多层噪声：大波 + 中波 + 细碎波，三层不同尺度/方向/速度叠加。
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
	vec2 d2 = vec2(dir.x * 0.5 - dir.y * 0.866, dir.x * 0.866 + dir.y * 0.5);
	vec2 p = UV * u_world;
	float s = max(u_scale, 0.2);

	vec2 l1 = p / (190.0 * s) - dir * u_time * 0.045 * u_speed;
	vec2 l2 = p / (105.0 * s) - d2 * u_time * 0.085 * u_speed;
	vec2 l3 = p / (48.0 * s) - dir * u_time * 0.16 * u_speed;
	float a = texture(u_noise, l1).r;
	float b = texture(u_noise, l2 + vec2(0.13, 0.71)).g;
	float c = texture(u_noise, l3 + vec2(0.57, 0.29)).b;
	float h = a * 0.52 + b * 0.31 + c * 0.17;

	float hl = smoothstep(0.56, 0.72, h) * (1.0 - smoothstep(0.74, 0.90, h));
	float fine = smoothstep(0.64, 0.82, c);
	float depth = fld.r;

	vec3 col = mix(vec3(0.54, 0.79, 0.75), vec3(0.13, 0.40, 0.49), smoothstep(0.03, 0.78, depth));
	col *= 0.80 + 0.42 * h;
	col = mix(col, col * 0.72, smoothstep(0.58, 0.88, h) * 0.45);
	col += vec3(0.86, 0.97, 0.96) * (hl * 0.55 * u_strength + fine * 0.28 * u_strength);
	float alpha = cov * u_opacity * mix(0.64, 0.94, depth);
	COLOR = vec4(col, alpha);
}
