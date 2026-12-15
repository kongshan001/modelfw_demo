shader_type canvas_item;
render_mode unshaded, blend_mix;

// 模式 5 · 流场贴图与绕流：u_flow(RG 方向 / B 速度 / A 水花) 驱动双段相位平移噪声。
uniform sampler2D u_field : filter_linear, repeat_disable;
uniform sampler2D u_flow : filter_linear, repeat_disable;
uniform sampler2D u_noise : filter_linear, repeat_enable;
uniform float u_time = 0.0;
uniform float u_scale = 1.0;
uniform float u_speed = 1.0;
uniform float u_strength = 1.0;
uniform float u_opacity = 0.92;
uniform float u_show_flow = 0.0;
uniform vec2 u_world = vec2(1280.0, 720.0);

void fragment() {
	vec4 fld = texture(u_field, UV);
	float cov = fld.g;
	if (cov < 0.01) {
		discard;
	}
	vec4 fl = texture(u_flow, UV);
	vec2 fdir = fl.rg * 2.0 - 1.0;
	float fspeed = fl.b;
	float foam_zone = fl.a;
	vec2 p = UV * u_world;
	float s = max(u_scale, 0.2);

	// 双段相位：A 从 0→1 周期推进，B 落后半周期；权重三角形交叉淡化避免无限漂移。
	float T = 2.4 / max(u_speed, 0.05);
	float ph = fract(u_time / T);
	float wA = 1.0 - abs(2.0 * ph - 1.0);
	vec2 puv = p / (150.0 * s);
	vec2 offA = fdir * (ph * fspeed * 1.15);
	vec2 offB = fdir * (fract(ph + 0.5) * fspeed * 1.15);
	float nA = texture(u_noise, puv - offA).r;
	float nB = texture(u_noise, puv - offB + vec2(0.43, 0.17)).r;
	float wav = mix(nB, nA, wA);
	float fine = texture(u_noise, p * 0.022 / s - fdir * u_time * 0.05 * fspeed).b;

	float depth = fld.r;
	vec3 col = mix(vec3(0.54, 0.80, 0.76), vec3(0.12, 0.39, 0.48), smoothstep(0.04, 0.80, depth));
	// 慢流更浅更亮（对照教学）
	col = mix(col, vec3(0.52, 0.78, 0.78), (1.0 - fspeed) * 0.22);
	col *= 0.84 + 0.30 * wav;
	float hl = smoothstep(0.56, 0.76, wav);
	col += vec3(0.84, 0.96, 0.95) * hl * 0.35 * u_strength;
	col += vec3(0.80, 0.95, 0.96) * smoothstep(0.62, 0.84, fine) * 0.20 * u_strength;

	// 石头周围的白沫与尾流
	float foam = smoothstep(0.45, 0.92, foam_zone) * (0.45 + 0.55 * smoothstep(0.30, 0.70, nA));
	col = mix(col, vec3(0.93, 0.98, 0.95), foam * 0.82 * u_strength);

	// 流场箭头（教学开关）
	if (u_show_flow > 0.5) {
		vec2 g = p / 46.0;
		vec2 cell = floor(g);
		vec2 f = fract(g) - 0.5;
		vec2 cdir = texture(u_flow, (cell + 0.5) * 46.0 / u_world).rg * 2.0 - 1.0;
		float along = dot(f, cdir);
		float perp = abs(dot(f, vec2(-cdir.y, cdir.x)));
		float arrow = (1.0 - smoothstep(0.03, 0.055, perp)) * smoothstep(-0.24, -0.18, along) * (1.0 - smoothstep(0.18, 0.24, along));
		// 箭头头部：沿向一侧加宽
		float head = (1.0 - smoothstep(0.08, 0.11, abs(along - 0.12))) * (1.0 - smoothstep(0.05, 0.09, perp * 2.2));
		col = mix(col, vec3(1.0, 0.94, 0.52), max(arrow, head) * 0.80);
	}

	float alpha = cov * u_opacity * mix(0.66, 0.94, depth);
	COLOR = vec4(col, alpha);
}
