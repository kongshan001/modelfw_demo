shader_type canvas_item;
// 蓝调暮色全屏覆盖：暗色遮罩 + 3 个最近灯池 + 玩家径向光 + 瞄准锥 + 撤离点光 + 暗角 + 信号扫描带。
// 单次全屏 pass，无纹理采样；UI 层在其上方，不受影响。

uniform vec4 dusk_color : source_color = vec4(0.065, 0.055, 0.15, 1.0);
uniform float darkness : hint_range(0.0, 1.0) = 0.46;
uniform float aspect = 1.7777778;
uniform vec2 player_uv = vec2(0.5, 0.5);
uniform vec2 aim_dir = vec2(1.0, 0.0);
uniform vec2 lamp0_uv = vec2(-1.0, -1.0);
uniform vec2 lamp1_uv = vec2(-1.0, -1.0);
uniform vec2 lamp2_uv = vec2(-1.0, -1.0);
uniform vec2 extract_uv = vec2(-1.0, -1.0);
uniform float extract_power = 0.0;
uniform float vignette = 0.30;
uniform float sweep_speed = 0.045;

float pool(vec2 uv, vec2 pos, float radius) {
	if (pos.x < 0.0) {
		return 0.0;
	}
	vec2 d = (uv - pos) * vec2(aspect, 1.0);
	return 1.0 - smoothstep(0.04, radius, length(d));
}

float hash12(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV;
	float illum = 0.0;
	illum += pool(uv, lamp0_uv, 0.34) * 0.72;
	illum += pool(uv, lamp1_uv, 0.34) * 0.72;
	illum += pool(uv, lamp2_uv, 0.34) * 0.72;

	vec2 pd = (uv - player_uv) * vec2(aspect, 1.0);
	float plen = length(pd);
	illum += (1.0 - smoothstep(0.03, 0.30, plen)) * 0.62;

	vec2 dir = normalize(uv - player_uv + vec2(0.00001));
	float cone_dot = dot(dir, normalize(aim_dir + vec2(0.00001)));
	float cone = smoothstep(0.58, 0.94, cone_dot) * (1.0 - smoothstep(0.05, 0.52, plen)) * 0.55;
	illum += cone;

	if (extract_power > 0.001 && extract_uv.x >= 0.0) {
		illum += pool(uv, extract_uv, 0.30) * 0.5 * extract_power;
	}

	float dark = darkness * (1.0 - clamp(illum, 0.0, 1.0));

	vec2 centered = (uv - vec2(0.5)) * vec2(1.0, 0.82);
	float vig = smoothstep(0.86, 0.22, length(centered));
	float vig_a = (1.0 - vig) * vignette * 0.55;

	// 缓慢上移的信号扫描带 + 轻微颗粒（只在暗处可见）
	float line_y = fract(uv.y - TIME * sweep_speed);
	float band = smoothstep(0.006, 0.0, abs(line_y - 0.5));
	float grain = hash12(floor(uv * vec2(320.0, 180.0)) + floor(TIME * 6.0)) - 0.5;

	float alpha = clamp(dark + vig_a + band * 0.035 + grain * 0.028 * (1.0 - illum), 0.0, 0.9);
	COLOR = vec4(dusk_color.rgb, alpha);
}
