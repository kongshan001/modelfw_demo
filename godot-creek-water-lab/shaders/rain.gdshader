shader_type canvas_item;
render_mode unshaded, blend_mix;

// 雨丝覆盖层（全屏 1 dc）：3 层斜向雨丝，强度由 u_rain 控制。
uniform float u_rain = 0.0;
uniform float u_time = 0.0;
uniform vec2 u_world = vec2(1280.0, 720.0);

float rhash(float n) {
	return fract(sin(n * 127.1 + 13.7) * 43758.5453);
}

void fragment() {
	if (u_rain < 0.01) {
		discard;
	}
	vec2 p = UV * u_world;
	float a = 0.0;
	for (int L = 0; L < 3; L++) {
		float fl = float(L);
		float col_w = 78.0 + fl * 34.0;
		float x = p.x + p.y * 0.24 + fl * 41.0;
		float cx = floor(x / col_w);
		float fx = fract(x / col_w);
		float rnd = rhash(cx + fl * 17.3);
		float speed = 520.0 + rnd * 300.0;
		float yphase = fract((p.y + u_time * speed) / (u_world.y * 1.35) + rnd * 5.0);
		float len = 0.035 + 0.045 * rnd;
		float streak = smoothstep(0.0, 0.012, yphase) * (1.0 - smoothstep(len * 0.6, len, yphase));
		float lane = 0.5 + (rnd - 0.5) * 0.55;
		float colx = 1.0 - smoothstep(0.0, 0.075, abs(fx - lane));
		float on = step(rnd, u_rain * 0.92 + 0.08);
		a += colx * streak * on * (0.34 + 0.32 * rnd);
	}
	float alpha = clamp(a * (0.55 + 0.45 * u_rain), 0.0, 0.82);
	COLOR = vec4(0.80, 0.90, 1.0, alpha);
}
