shader_type canvas_item;
// 单 pass 屏幕后处理：屏幕边缘径向模糊近似景深 + 暖高光/冷暗部调色 + 暗角 + 细颗粒。
// GL Compatibility 可用（screen texture）；未使用 depth texture，所以 DOF 不是真实 CoC。
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;

uniform float dof_amount = 1.0;
uniform float grade_amount = 1.0;
uniform float vignette_strength = 0.22;
uniform float saturation = 1.10;
uniform float grain_amount = 0.004;
uniform vec2 resolution = vec2(1280.0, 720.0);

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec3 col = texture(screen_tex, SCREEN_UV).rgb;

	// 近景/边缘柔焦：越靠画面边缘越模糊，主体（桥面）保持清晰
	if (dof_amount > 0.001) {
		vec2 q = (SCREEN_UV - 0.5) * vec2(1.0, 1.16);
		float r = length(q);
		float mask = smoothstep(0.42, 0.82, r) * 0.80 * dof_amount;
		vec2 px = 1.0 / resolution;
		float radius = mix(0.7, 3.6, smoothstep(0.38, 0.84, r));
		vec3 blur = vec3(0.0);
		float total = 0.0;
		for (int i = 0; i < 4; i++) {
			float ang = float(i) * 1.570796 + r * 3.0;
			float w = 1.0;
			vec2 dir = vec2(cos(ang), sin(ang));
			blur += texture(screen_tex, SCREEN_UV + dir * px * radius).rgb * w;
			total += w;
		}
		blur /= max(total, 0.001);
		col = mix(col, blur, clamp(mask, 0.0, 0.85));
	}

	if (grade_amount > 0.001) {
		float l = dot(col, vec3(0.299, 0.587, 0.114));
		// 冷暗部、暖高光（先染色再提饱和，避免发灰）
		float shadow = smoothstep(0.55, 0.05, l);
		float high = smoothstep(0.45, 1.0, l);
		col *= mix(vec3(1.0), vec3(0.90, 0.99, 1.07), shadow * 0.38 * grade_amount);
		col *= mix(vec3(1.0), vec3(1.09, 1.00, 0.88), high * 0.34 * grade_amount);
		col = (col - 0.5) * (1.0 + 0.18 * grade_amount) + 0.5;
		col *= mix(vec3(1.0), vec3(1.03, 1.005, 0.965), grade_amount);
		float lg = dot(col, vec3(0.299, 0.587, 0.114));
		col = mix(vec3(lg), col, 1.0 + 0.25 * grade_amount);
	}

	vec2 vq = (SCREEN_UV - 0.5) * vec2(1.14, 1.0);
	float vig = smoothstep(0.82, 0.20, length(vq));
	col *= mix(1.0 - vignette_strength, 1.0, vig);

	float g = hash12(SCREEN_UV * resolution + fract(TIME) * 53.0) - 0.5;
	col += g * grain_amount;

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
