shader_type canvas_item;
render_mode unshaded, blend_mix;

// 模式 8 · 浅水模拟与开关闸门：
// u_sw: R=水位深度/1.5, G=0.5+eta*0.5, B=0.5+u*0.25, A=0.5+v*0.25（u,v 为格/秒）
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
	float depth = sw.r * 1.5;
	if (depth < 0.004) {
		discard;
	}
	vec2 vel = (sw.ba - 0.5) * 24.0;
	vec2 ts = 1.0 / u_grid_size;
	float eL = (texture(u_sw, UV - vec2(ts.x, 0.0)).g - 0.5) * 2.0;
	float eR = (texture(u_sw, UV + vec2(ts.x, 0.0)).g - 0.5) * 2.0;
	float eU = (texture(u_sw, UV - vec2(0.0, ts.y)).g - 0.5) * 2.0;
	float eD = (texture(u_sw, UV + vec2(0.0, ts.y)).g - 0.5) * 2.0;
	vec2 grad = vec2(eR - eL, eD - eU) * 0.5;
	float shade = clamp(1.0 + dot(grad, vec2(-0.65, -0.75)) * 5.0 * u_strength, 0.72, 1.30);

	vec3 col = mix(vec3(0.72, 0.86, 0.72), vec3(0.25, 0.62, 0.68), smoothstep(0.0, 0.45, depth));
	col = mix(col, vec3(0.07, 0.30, 0.42), smoothstep(0.45, 1.0, depth));

	float speed = length(vel);
	vec2 p = UV * u_world;
	vec2 fuv = p / (60.0 * max(u_scale, 0.2)) - vel * 10.0 * u_time * 0.02;
	float streak = texture(u_noise, fuv).b;
	float flowLight = smoothstep(0.52, 0.80, streak) * smoothstep(0.25, 1.8, speed);
	col += vec3(0.84, 0.96, 0.95) * flowLight * 0.28 * u_strength;

	float foam = smoothstep(2.2, 4.2, speed) * smoothstep(0.30, 0.72, streak);
	col = mix(col, vec3(0.94, 0.99, 0.96), foam * 0.62 * u_strength);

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

	float edgeLine = smoothstep(0.0, 0.04, depth) * (1.0 - smoothstep(0.04, 0.12, depth));
	col += vec3(0.72, 0.92, 0.90) * edgeLine * 0.35;
	float alpha = cov * u_opacity * smoothstep(0.01, 0.10, depth);
	COLOR = vec4(col, alpha);
}
