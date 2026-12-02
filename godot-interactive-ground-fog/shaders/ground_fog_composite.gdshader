shader_type canvas_item;
render_mode unshaded;

// 全分辨率合成（1280×720）：场景纹理 × 雾透射率 + 半分辨率雾体散射。
// 半分辨率雾体在 fog_volume.gdshader 中 raymarch 到 640×360（质量档可调）。
// 视图模式：0 最终；1 密度+速度；2 仅场景；3 仅雾体；
//           4 速度场；5 涡量场（curl）；6 物理叠加（密度/速度/涡量）；
//           7 分层（R=近地、G=中层、B=上层）。

uniform sampler2D u_scene_tex : filter_linear, repeat_disable;
uniform sampler2D u_fog_rt : filter_linear, repeat_disable;
uniform sampler2D u_fog_tex : filter_linear, repeat_disable;
uniform sampler2D u_layer_tex : filter_linear, repeat_disable;
uniform vec2 u_resolution = vec2(1280.0, 720.0);
uniform float u_time = 0.0;
uniform int u_view_mode = 0;
uniform float u_dither = 1.0;
uniform float u_vmax = 4.0;
uniform float u_world_size = 72.0;

const float SIM_RES = 256.0;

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

vec2 decode_vel(vec2 rg) {
	return (rg - 0.5) * (2.0 * u_vmax);
}

// 俯视调试网格（2m 世界格）。
float debug_grid(vec2 uv) {
	vec2 grid = abs(fract(uv * 36.0) - 0.5);
	return 1.0 - smoothstep(0.44, 0.5, max(grid.x, grid.y));
}

void fragment() {
	vec2 frag = UV * u_resolution;
	vec3 scene = texture(u_scene_tex, UV).rgb;
	vec3 out_col;
	if (u_view_mode == 2) {
		out_col = final_color(grade(scene), 1.5 / 255.0 * u_dither, frag);
	} else if (u_view_mode == 1) {
		vec4 f = texture(u_fog_tex, UV);
		vec2 vel = decode_vel(f.rg);
		float density = f.b;
		float speed = clamp(length(vel) / u_vmax, 0.0, 1.0);
		vec3 col = mix(vec3(0.035, 0.055, 0.065), vec3(0.45, 0.82, 0.84), density);
		col += vec3(1.0, 0.55, 0.20) * speed * 0.55;
		float band = abs(fract(density * 8.0) - 0.5);
		col += vec3(0.12, 0.22, 0.22) * (1.0 - smoothstep(0.02, 0.055, band)) * step(0.03, density);
		col *= 1.0 - debug_grid(UV) * 0.28;
		col *= 1.0 - dot(UV - 0.5, UV - 0.5) * 0.45;
		out_col = final_color(grade(col), 1.0 / 255.0, frag);
	} else if (u_view_mode == 4) {
		// 速度场：亮度=速度，方向=色相条纹；2m 网格。
		vec4 f = texture(u_fog_tex, UV);
		vec2 vel = decode_vel(f.rg);
		float speed = clamp(length(vel) / u_vmax, 0.0, 1.0);
		float angle = atan(vel.y, vel.x);
		vec3 col = mix(vec3(0.020, 0.035, 0.045), vec3(0.16, 0.70, 0.78), speed);
		col += vec3(0.95, 0.60, 0.22) * 0.20 * (0.5 + 0.5 * sin(angle * 2.0
				+ dot(frag, vec2(0.62, 0.36)) * 0.045));
		col *= 1.0 - debug_grid(UV) * 0.35;
		out_col = final_color(grade(col), 1.0 / 255.0, frag);
	} else if (u_view_mode == 5) {
		// 涡量场：curl = ∂vz/∂x − ∂vx/∂z，蓝负红正；密度作为暗背景。
		vec2 tx = vec2(1.0 / SIM_RES, 0.0);
		vec4 l = texture(u_fog_tex, clamp(UV - vec2(tx.x, 0.0), vec2(0.001), vec2(0.999)));
		vec4 r = texture(u_fog_tex, clamp(UV + vec2(tx.x, 0.0), vec2(0.001), vec2(0.999)));
		vec4 d = texture(u_fog_tex, clamp(UV - vec2(0.0, tx.x), vec2(0.001), vec2(0.999)));
		vec4 u = texture(u_fog_tex, clamp(UV + vec2(0.0, tx.x), vec2(0.001), vec2(0.999)));
		vec2 vl = decode_vel(l.rg);
		vec2 vr = decode_vel(r.rg);
		vec2 vd = decode_vel(d.rg);
		vec2 vu = decode_vel(u.rg);
		float cell = u_world_size / SIM_RES;
		float curl = ((vr.y - vl.y) - (vu.x - vd.x)) / (2.0 * cell);
		float s = clamp(curl / (1.0 + abs(curl)), -1.0, 1.0);
		float density = (l.b + r.b + d.b + u.b) * 0.25;
		vec3 col = mix(vec3(0.025, 0.040, 0.050), vec3(0.11, 0.17, 0.16), density);
		col += vec3(0.95, 0.30, 0.12) * max(s, 0.0);
		col += vec3(0.12, 0.38, 0.95) * max(-s, 0.0);
		col *= 1.0 - debug_grid(UV) * 0.30;
		out_col = final_color(grade(col), 1.0 / 255.0, frag);
	} else if (u_view_mode == 7) {
		// 分层视图：R=近地层、G=中层、B=上层（×2.1 提亮便于读数）；2m 网格。
		vec4 near_s = texture(u_fog_tex, UV);
		vec4 layer_s = texture(u_layer_tex, UV);
		vec3 col = vec3(near_s.b * 0.92, layer_s.b * 1.15, layer_s.a * 2.10);
		col *= 1.0 - debug_grid(UV) * 0.25;
		col *= 1.0 - dot(UV - 0.5, UV - 0.5) * 0.35;
		out_col = final_color(grade(col), 1.0 / 255.0, frag);
	} else if (u_view_mode == 6) {
		// 物理叠加：密度灰度 + 速度青色 + 涡量橙/蓝，便于一眼看耦合。
		vec2 tx = vec2(1.0 / SIM_RES, 0.0);
		vec4 c = texture(u_fog_tex, UV);
		vec4 l = texture(u_fog_tex, clamp(UV - vec2(tx.x, 0.0), vec2(0.001), vec2(0.999)));
		vec4 r = texture(u_fog_tex, clamp(UV + vec2(tx.x, 0.0), vec2(0.001), vec2(0.999)));
		vec4 d = texture(u_fog_tex, clamp(UV - vec2(0.0, tx.x), vec2(0.001), vec2(0.999)));
		vec4 u = texture(u_fog_tex, clamp(UV + vec2(0.0, tx.x), vec2(0.001), vec2(0.999)));
		vec2 vel = decode_vel(c.rg);
		float speed = clamp(length(vel) / u_vmax, 0.0, 1.0);
		float cell = u_world_size / SIM_RES;
		float curl = (((decode_vel(r.rg).y - decode_vel(l.rg).y)
				- (decode_vel(u.rg).x - decode_vel(d.rg).x)) / (2.0 * cell));
		float s = clamp(curl / (1.0 + abs(curl)), -1.0, 1.0);
		vec3 col = mix(vec3(0.020, 0.030, 0.035), vec3(0.55, 0.66, 0.62), c.b);
		col += vec3(0.10, 0.55, 0.62) * speed * 0.75;
		col += vec3(0.95, 0.40, 0.14) * max(s, 0.0) * 0.55;
		col += vec3(0.16, 0.34, 0.90) * max(-s, 0.0) * 0.45;
		col *= 1.0 - debug_grid(UV) * 0.32;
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
