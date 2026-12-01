shader_type canvas_item;
render_mode unshaded, blend_disabled;

// 探针着色器：验证 GL Compatibility 下双 SubViewport 乒乓、vec4 数组 uniform、
// 半拉格朗日回溯、交互推力与回弹。正式模拟在 shaders/fog_sim.gdshader。

uniform sampler2D u_prev : filter_linear, repeat_disable;
uniform float u_dt = 0.016;
uniform float u_time = 0.0;
uniform float u_relax = 0.5;
uniform float u_seed = 0.0;
uniform vec4 u_movers[4];
uniform int u_mover_count = 0;

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		v += vnoise(p) * amp;
		p = p * 2.03 + vec2(11.7, 7.3);
		amp *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 uv = UV;
	vec4 p = texture(u_prev, uv);
	vec2 vel = (p.rg - 0.5) * 2.0 * 2.5;
	vec2 uv2 = uv - vel * u_dt / 48.0;
	float dens = texture(u_prev, uv2).b;
	float base = 0.25 + 0.55 * fbm(uv * 4.0 + vec2(u_time * 0.03, 0.0));
	vec2 force = vec2(0.15, 0.05);
	float clear = 0.0;
	for (int i = 0; i < 4; i++) {
		if (i >= u_mover_count) {
			break;
		}
		vec2 d = uv - u_movers[i].xy;
		float dist = length(d) * 48.0;
		float f = 1.0 - smoothstep(0.0, max(u_movers[i].z, 0.001), dist);
		force += normalize(d + 1e-5) * u_movers[i].w * f * 2.0;
		clear += f;
	}
	vel = clamp(vel + force * u_dt, vec2(-2.5), vec2(2.5)) * 0.99;
	dens *= 1.0 - clamp(clear * 0.8, 0.0, 0.9);
	dens = mix(dens, base, clamp(u_relax * u_dt, 0.0, 1.0));
	if (u_seed > 0.5) {
		dens = base;
		vel = vec2(0.0);
	}
	COLOR = vec4(vel / 2.5 * 0.5 + 0.5, clamp(dens, 0.0, 1.0), 1.0);
}
