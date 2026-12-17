shader_type spatial;
render_mode unshaded, cull_disabled;
// 星火暖屿 · 环岛海水（unshaded 程序化，无贴图）
// 与 game_sim.gd 的 island_radius(θ) 共用同一公式：R(θ)=11 + 1.05 sin(3θ+0.6) + 0.55 sin(5θ-1.1)。
// 距离环带 → 岸边白沫 / 浅青 / 中青 / 深青；浅水区叠加流动焦散纹。

uniform vec3 col_deep : source_color = vec3(0.086, 0.435, 0.573);
uniform vec3 col_mid : source_color = vec3(0.196, 0.667, 0.686);
uniform vec3 col_shallow : source_color = vec3(0.470, 0.843, 0.733);
uniform vec3 col_foam : source_color = vec3(0.941, 0.980, 0.949);
uniform vec3 col_caustic : source_color = vec3(0.800, 0.984, 0.898);
uniform float island_base = 11.0;
uniform float shore_scale = 1.02;

varying vec3 wpos;

float island_r(float th) {
	return island_base + 1.05 * sin(3.0 * th + 0.6) + 0.55 * sin(5.0 * th - 1.1);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float th = atan(p.y, p.x);
	float R = island_r(th) * shore_scale;
	float d = length(p) - R;
	float t = clamp(d / 12.0, 0.0, 1.0);

	vec3 col = mix(col_shallow, col_mid, smoothstep(0.0, 0.30, t));
	col = mix(col, col_deep, smoothstep(0.30, 1.0, t));

	// 焦散：两组正弦波交织，浅水区更强
	float c1 = sin(p.x * 1.45 + TIME * 0.55 + sin(p.y * 1.15 + TIME * 0.40) * 1.5);
	float c2 = sin(p.y * 1.70 - TIME * 0.50 + sin(p.x * 0.95 - TIME * 0.30) * 1.3);
	float caust = smoothstep(0.45, 0.95, abs(c1 + c2) * 0.5);
	float shallow_mask = 1.0 - smoothstep(1.2, 8.5, d);
	col = mix(col, col_caustic, caust * 0.32 * shallow_mask);

	// 岸边两圈白沫（随时间/角度轻微摆动）+ 细碎噪声
	float wob = sin(th * 26.0 + TIME * 1.3) * 0.07;
	float band1 = 1.0 - smoothstep(0.0, 0.20, abs(d - 0.14 - wob));
	float band2 = 1.0 - smoothstep(0.0, 0.09, abs(d - 0.52 + wob * 0.6));
	float foam = clamp(band1 + band2 * 0.55, 0.0, 1.0);
	foam *= 0.78 + 0.22 * sin(p.x * 5.1 + TIME * 2.1) * sin(p.y * 4.3 - TIME * 1.7);
	col = mix(col, col_foam, foam * 0.92);

	// 远处海面细闪光
	float sp = sin(p.x * 3.1 + TIME * 1.9) * sin(p.y * 3.7 - TIME * 1.3);
	col += vec3(0.06, 0.08, 0.07) * smoothstep(0.86, 1.0, sp) * smoothstep(0.25, 0.8, t);

	ALBEDO = col;
}
