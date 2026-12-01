shader_type canvas_item;
render_mode unshaded;

// 全分辨率合成（1280×720）：场景纹理 × 雾透射率 + 半分辨率雾体散射。
// 半分辨率雾体在 fog_volume.gdshader 中 raymarch 到 640×360（质量档可调）。
// 视图模式：0 最终；1 俯视密度/流速场；2 仅场景；3 仅雾体。

uniform sampler2D u_scene_tex : filter_linear, repeat_disable;
uniform sampler2D u_fog_rt : filter_linear, repeat_disable;
uniform sampler2D u_fog_tex : filter_linear, repeat_disable;
uniform vec2 u_resolution = vec2(1280.0, 720.0);
uniform float u_time = 0.0;
uniform int u_view_mode = 0;
uniform float u_dither = 1.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec3 grade(vec3 col) {
	// T-015：对比增强 0.07→0.02，避免放大雾-地明度落差。
	col = mix(col, col * col * (3.0 - 2.0 * col), 0.02);
	return col;
}

vec3 final_color(vec3 col, float dither_amt, vec2 frag) {
	float d = hash12(frag + vec2(u_time * 37.0, u_time * 17.0)) - 0.5;
	return max(col + d * dither_amt, vec3(0.0));
}

void fragment() {
	vec2 frag = UV * u_resolution;
	vec3 scene = texture(u_scene_tex, UV).rgb;
	vec3 out_col;
	if (u_view_mode == 2) {
		out_col = final_color(grade(scene), 1.5 / 255.0 * u_dither, frag);
	} else if (u_view_mode == 1) {
		vec4 f = texture(u_fog_tex, UV);
		vec2 vel = (f.rg - 0.5) * 5.0;
		float density = f.b;
		float speed = clamp(length(vel) / 2.5, 0.0, 1.0);
		vec3 col = mix(vec3(0.035, 0.055, 0.065), vec3(0.45, 0.82, 0.84), density);
		col += vec3(1.0, 0.55, 0.20) * speed * 0.55;
		float band = abs(fract(density * 8.0) - 0.5);
		col += vec3(0.12, 0.22, 0.22) * (1.0 - smoothstep(0.02, 0.055, band)) * step(0.03, density);
		vec2 grid = abs(fract(UV * 36.0) - 0.5);
		float line = 1.0 - smoothstep(0.44, 0.5, max(grid.x, grid.y));
		col *= 1.0 - line * 0.28;
		col *= 1.0 - dot(UV - 0.5, UV - 0.5) * 0.45;
		out_col = final_color(grade(col), 1.0 / 255.0, frag);
	} else {
		vec4 fog = texture(u_fog_rt, UV);
		float transmittance = clamp(fog.a, 0.0, 1.0);
		vec3 col = scene * transmittance + fog.rgb;
		if (u_view_mode == 3) {
			col = fog.rgb;
		}
		col *= 1.0 - dot(UV - 0.5, UV - 0.5) * 0.06;
		out_col = final_color(grade(col), 1.5 / 255.0 * u_dither, frag);
	}
	COLOR = vec4(out_col, 1.0);
}
