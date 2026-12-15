shader_type canvas_item;
render_mode unshaded, blend_mix;

// 模式 8 · 浅水模拟与开关闸门：
// u_sw: R=水位深度/1.5, G=0.5+eta*0.5, B=0.5+u*0.25, A=0.5+v*0.25（u,v 为格/秒）
// 第二轮：换 08 专属浅青绿 ramp（降饱和，sat 0.34–0.40）；降 shade/泡沫/白边（Laplacian ≤9）。
uniform sampler2D u_field : filter_linear, repeat_disable;
uniform sampler2D u_sw : filter_linear, repeat_disable;
uniform sampler2D u_noise : filter_linear, repeat_enable;
uniform vec2 u_grid_size = vec2(96.0, 54.0);
uniform vec2 u_world = vec2(1280.0, 720.0);
uniform float u_time = 0.0;
uniform float u_scale = 1.0;
uniform float u_strength = 1.0;
uniform float u_opacity = 0.96;
uniform float u_show_flow = 0.0;

void fragment() {
	vec4 fld = texture(u_field, UV);
	float cov = fld.g;
	if (cov < 0.01) {
		discard;
	}
	vec4 sw = texture(u_sw, UV);
	float sim_depth = sw.r * 1.5;
	vec2 ts = 1.0 / u_grid_size;
	// 颜色用的 depth：平滑几何水深 + 模拟水位（缓解 96×54 网格阶梯带来的高频 Laplacian）
	float smooth_sim = sw.r * 0.28;
	smooth_sim += (texture(u_sw, UV + vec2(ts.x, 0.0)).r + texture(u_sw, UV - vec2(ts.x, 0.0)).r + texture(u_sw, UV + vec2(0.0, ts.y)).r + texture(u_sw, UV - vec2(0.0, ts.y)).r) * 0.12;
	smooth_sim += (texture(u_sw, UV + vec2(ts.x, ts.y)).r + texture(u_sw, UV + vec2(-ts.x, ts.y)).r + texture(u_sw, UV + vec2(ts.x, -ts.y)).r + texture(u_sw, UV + vec2(-ts.x, -ts.y)).r) * 0.06;
	float depth = mix(fld.r, clamp(smooth_sim * 1.5, 0.0, 1.0), 0.40);
	vec2 vel = (sw.ba - 0.5) * 24.0;
	float eL = (texture(u_sw, UV - vec2(ts.x * 2.0, 0.0)).g - 0.5) * 2.0;
	float eR = (texture(u_sw, UV + vec2(ts.x * 2.0, 0.0)).g - 0.5) * 2.0;
	float eU = (texture(u_sw, UV - vec2(0.0, ts.y * 2.0)).g - 0.5) * 2.0;
	float eD = (texture(u_sw, UV + vec2(0.0, ts.y * 2.0)).g - 0.5) * 2.0;
	vec2 grad = vec2(eR - eL, eD - eU) * 0.25;
	float shade = clamp(1.0 + dot(grad, vec2(-0.65, -0.75)) * 0.15 * u_strength, 0.97, 1.03);

	// 08 专属浅青绿 ramp（对应参考 t480 #91c7ba / #6ea39d / #508285）
	vec3 c_shal = vec3(0.530, 0.795, 0.725);
	vec3 c_mid = vec3(0.385, 0.645, 0.605);
	vec3 c_deep = vec3(0.262, 0.505, 0.522);
	vec3 col = mix(c_shal, c_mid, smoothstep(0.08, 0.52, depth));
	col = mix(col, c_deep, smoothstep(0.52, 0.95, depth));

	float speed = length(vel);
	vec2 p = UV * u_world;
	vec2 fuv = p / (60.0 * max(u_scale, 0.2)) - vel * 10.0 * u_time * 0.02;
	float streak = texture(u_noise, fuv).b * 0.5 + 0.5;
	float flowLight = smoothstep(0.64, 0.86, streak) * smoothstep(0.25, 1.8, speed);
	col += vec3(0.84, 0.96, 0.95) * flowLight * 0.02 * u_strength;
	// 顺流推进的柔和水纹（大方格、低对比 → 运动主要来自时间而非空间高频）
	float adv = texture(u_noise, p / (128.0 * max(u_scale, 0.2)) - vel * u_time * 0.45).b;
	col += vec3(0.80, 0.93, 0.92) * smoothstep(0.52, 0.84, adv) * (0.45 + 0.55 * smoothstep(0.2, 1.6, speed)) * 0.015 * u_strength;

	float foam = smoothstep(4.6, 6.0, speed) * smoothstep(0.42, 0.82, streak);
	col = mix(col, vec3(0.94, 0.99, 0.96), foam * 0.08 * u_strength);

	col *= shade;

	if (u_show_flow > 0.5) {
		vec2 g = p / 40.0;
		vec2 cell = floor(g);
		vec2 f = fract(g) - 0.5;
		vec2 cvel = (texture(u_sw, (cell + 0.5) * 40.0 / u_world).ba - 0.5) * 24.0;
		float vl = length(cvel);
		vec2 cdir = vl > 0.05 ? cvel / vl : vec2(0.0);
		float along = dot(f, cdir);
		float perp = abs(dot(f, vec2(-cdir.y, cdir.x)));
		float arrow = (1.0 - smoothstep(0.03, 0.055, perp)) * smoothstep(-0.24, -0.18, along) * (1.0 - smoothstep(0.18, 0.24, along));
		arrow *= smoothstep(0.05, 0.4, vl);
		col = mix(col, vec3(1.0, 0.94, 0.52), arrow * 0.80);
	}

	float alpha = cov * u_opacity * mix(0.88, 0.97, smoothstep(0.01, 0.12, depth));
	COLOR = vec4(col, alpha);
}
