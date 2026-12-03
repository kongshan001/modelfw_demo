shader_type canvas_item;
render_mode unshaded;

// 水底背景 + 流体可视化。fluid_tex 来自 CPU 64×36 模拟：
// R = u (0..1 → -90..90 px/s), G = v, B = curl (0..1 → -6..6), A = dye。
uniform sampler2D fluid_tex : filter_linear, repeat_disable;
uniform float time = 0.0;
uniform int debug_mode = 0;
uniform vec2 fluid_grid = vec2(64.0, 36.0);

const vec3 WATER_TOP = vec3(0.22, 0.54, 0.53);
const vec3 WATER_BOT = vec3(0.045, 0.175, 0.225);
const vec3 DYE_TINT = vec3(0.55, 1.0, 0.90);

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float bayer4(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	float v = 0.0;
	if (y == 0) { v = x == 0 ? 0.0 : (x == 1 ? 8.0 : (x == 2 ? 2.0 : 10.0)); }
	else if (y == 1) { v = x == 0 ? 12.0 : (x == 1 ? 4.0 : (x == 2 ? 14.0 : 6.0)); }
	else if (y == 2) { v = x == 0 ? 3.0 : (x == 1 ? 11.0 : (x == 2 ? 1.0 : 9.0)); }
	else { v = x == 0 ? 15.0 : (x == 1 ? 7.0 : (x == 2 ? 13.0 : 5.0)); }
	return (v + 0.5) / 16.0;
}

float caustic(vec2 p, float t) {
	vec2 q = p * 0.050;
	float a = sin(q.x * 1.7 + t * 0.55 + sin(q.y * 2.1 - t * 0.40));
	float b = sin(q.y * 1.9 - t * 0.45 + sin(q.x * 1.3 + t * 0.33));
	float c = sin((q.x + q.y) * 1.05 + t * 0.75);
	float v = max(0.0, (a + b + c) / 3.0 * 0.5 + 0.5);
	return pow(v, 7.0);
}

vec3 speed_ramp(float s) {
	vec3 c = mix(vec3(0.03, 0.06, 0.20), vec3(0.05, 0.55, 0.75), smoothstep(0.0, 0.45, s));
	c = mix(c, vec3(0.85, 0.95, 0.35), smoothstep(0.45, 0.75, s));
	c = mix(c, vec3(1.0, 0.98, 0.90), smoothstep(0.75, 1.0, s));
	return c;
}

vec3 curl_ramp(float c) {
	// c in -1..1：0 = 深色底，负 = 蓝，正 = 橙红
	vec3 base = vec3(0.03, 0.09, 0.10);
	if (c >= 0.0) {
		return mix(base, vec3(1.0, 0.45, 0.15), clamp(c, 0.0, 1.0));
	}
	return mix(base, vec3(0.15, 0.45, 1.0), clamp(-c, 0.0, 1.0));
}

void fragment() {
	vec2 uv = UV;
	vec4 fl = texture(fluid_tex, uv);
	vec2 vel = fl.rg * 2.0 - 1.0;
	float speed = clamp(length(vel), 0.0, 1.0);
	float curl = (fl.b * 2.0 - 1.0);
	float dye = fl.a;
	// 调试/染料视图的显示增益（速度场原始值通常只有满量程的 5–25%）
	float speed_dbg = clamp(length(vel) * 2.2, 0.0, 1.0);
	float curl_dbg = clamp(curl * 2.4, -1.0, 1.0);
	float dye_dbg = clamp(dye * 3.0, 0.0, 1.0);

	vec3 col;
	if (debug_mode == 1) {
		col = speed_ramp(speed_dbg);
	} else if (debug_mode == 2) {
		col = curl_ramp(curl_dbg);
	} else if (debug_mode == 3) {
		col = mix(vec3(0.02, 0.08, 0.10), vec3(0.60, 1.0, 0.92), dye_dbg);
	} else {
		// 基础水色：上亮下深
		float depth = pow(uv.y, 1.25);
		col = mix(WATER_TOP, WATER_BOT, depth);
		// 斜向光柱
		float shaft = pow(max(0.0, sin(uv.x * 15.0 + uv.y * 3.2 + sin(uv.y * 5.0 + time * 0.18) * 2.2)), 14.0);
		col += vec3(0.07, 0.13, 0.12) * shaft * (0.6 - depth * 0.45);
		// 焦散：被局部水流轻微扰动
		vec2 cp = uv * vec2(640.0, 360.0) + vel * 24.0;
		float ca = caustic(cp, time);
		float ca2 = caustic(cp * 2.15 + vec2(31.0, 17.0), time * 1.35);
		col += vec3(0.085, 0.145, 0.12) * (ca * 0.75 + ca2 * 0.35) * smoothstep(0.10, 0.80, uv.y);
		// 涡旋处的细亮纹
		float streak = smoothstep(0.35, 0.95, abs(curl_dbg)) * 0.07;
		col += vec3(0.35, 0.75, 0.72) * streak;
		// 染料（鼠标水流/食物扰动）
		col = mix(col, DYE_TINT, dye_dbg * 0.50);
		col += DYE_TINT * dye_dbg * 0.14;
	}

	// 像素抖动 + 量化
	float dith = bayer4(FRAGCOORD.xy) - 0.5;
	col += dith * (1.0 / 44.0);
	col = floor(col * 36.0 + 0.5) / 36.0;

	// 调试网格：显示 64×36 网格
	if (debug_mode != 0) {
		vec2 g = fract(uv * fluid_grid);
		float line = step(0.94, g.x) + step(0.94, g.y);
		col = mix(col, vec3(0.85, 0.95, 0.95), line * 0.12);
	}
	// 暗角
	vec2 d = uv - 0.5;
	col *= 1.0 - dot(d, d) * 0.35;

	COLOR = vec4(col, 1.0);
}
