shader_type canvas_item;
render_mode unshaded, blend_mix;

// 模式 7 · 高度场波纹 + 干涉 + 反射：
// u_height.R = 0.5 + 0.5*h（波动方程结果），用梯度扰动折射、倒影与高光。
uniform sampler2D u_field : filter_linear, repeat_disable;
uniform sampler2D u_ground : filter_linear, repeat_disable;
uniform sampler2D u_noise : filter_linear, repeat_enable;
uniform sampler2D u_reflection : filter_linear, repeat_disable;
uniform sampler2D u_height : filter_linear, repeat_disable;
uniform vec2 u_grid_size = vec2(128.0, 72.0);
uniform float u_time = 0.0;
uniform float u_scale = 1.0;
uniform float u_strength = 1.0;
uniform float u_opacity = 0.96;
uniform float u_refr = 1.0;
uniform float u_depth_tint = 1.0;
uniform float u_refl = 1.0;
uniform float u_sparkle = 1.0;

void fragment() {
	vec4 fld = texture(u_field, UV);
	float cov = fld.g;
	if (cov < 0.01) {
		discard;
	}
	float depth = fld.r;
	vec2 ts = 1.0 / u_grid_size;
	float hC = (texture(u_height, UV).r - 0.5) * 2.0;
	float hL = (texture(u_height, UV - vec2(ts.x, 0.0)).r - 0.5) * 2.0;
	float hR = (texture(u_height, UV + vec2(ts.x, 0.0)).r - 0.5) * 2.0;
	float hU = (texture(u_height, UV - vec2(0.0, ts.y)).r - 0.5) * 2.0;
	float hD = (texture(u_height, UV + vec2(0.0, ts.y)).r - 0.5) * 2.0;
	vec2 grad = vec2(hR - hL, hD - hU) * 1.0;

	vec2 roff = grad * (0.16 * u_strength * u_refr);
	vec3 bed = texture(u_ground, UV + roff).rgb;

	vec3 shallow = vec3(0.60, 0.82, 0.76);
	vec3 mid = vec3(0.25, 0.57, 0.62);
	vec3 deep = vec3(0.08, 0.31, 0.41);
	float dt = smoothstep(0.04, 0.84, depth);
	vec3 wcol = mix(shallow, mid, smoothstep(0.0, 0.5, dt));
	wcol = mix(wcol, deep, smoothstep(0.45, 1.0, dt));
	float mixk = u_depth_tint > 0.5 ? smoothstep(0.06, 0.82, depth) * 0.86 : 0.42;
	vec3 col = mix(bed * 0.96, wcol, mixk);

	if (u_refl > 0.5) {
		vec4 rf = texture(u_reflection, UV + grad * (0.22 * u_strength));
		col = mix(col, rf.rgb * 1.04, rf.a * 0.55);
	}

	// 波峰 / 波谷着色（让干涉纹路更清楚）
	float crest = smoothstep(0.030, 0.16, hC);
	float trough = smoothstep(0.030, 0.16, -hC);
	col += vec3(0.62, 0.90, 0.90) * crest * 0.24 * u_strength;
	col *= 1.0 - trough * 0.28 * u_strength;
	col *= clamp(1.0 + dot(grad, vec2(-0.65, -0.75)) * 2.2 * u_strength, 0.62, 1.40);

	// 高光：光从左上来
	float slope = dot(grad, vec2(-0.65, -0.75));
	float spec = smoothstep(0.06, 0.22, slope) * u_sparkle;
	col += vec3(1.0, 0.96, 0.82) * spec * 0.45 * u_strength;

	// 细微滚动纹理让静止水面不死板
	float rip = texture(u_noise, UV * vec2(9.0, 5.0) / max(u_scale, 0.2) + vec2(u_time * 0.03, 0.0)).b;
	col += vec3(0.70, 0.88, 0.88) * smoothstep(0.62, 0.82, rip) * 0.08 * u_strength;

	float alpha = cov * u_opacity * mix(0.70, 0.95, smoothstep(0.04, 0.55, depth));
	COLOR = vec4(col, alpha);
}
