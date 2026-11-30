shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;

// 灰潮竞技场地面：单 DrawCall 的世界坐标石板 + 苔痕 + 裂缝 + 仪式环。
// 本机 GL Compatibility 下不使用方向光，亮度全部在片元里烘焙。

uniform vec3 stone_a : source_color = vec3(0.235, 0.265, 0.27);
uniform vec3 stone_b : source_color = vec3(0.13, 0.155, 0.16);
uniform vec3 moss : source_color = vec3(0.22, 0.36, 0.31);
uniform vec3 ember : source_color = vec3(0.82, 0.44, 0.18);
uniform float arena_radius = 22.0;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	float d = length(p);
	float t = TIME;
	vec3 col = mix(stone_b, stone_a, 0.5 + 0.5 * sin(p.x * 0.35 + sin(p.y * 0.47)) * sin(p.y * 0.29));

	// 大石板：旋转 45° 的网格缝
	vec2 g = p * 0.62 + vec2(0.31, 0.17);
	vec2 f = abs(fract(g) - 0.5);
	float grout = smoothstep(0.455, 0.5, max(f.x, f.y));
	col = mix(col, col * 0.56, grout * 0.85);
	float chip = smoothstep(0.88, 1.0, hash21(floor(g)));
	col = mix(col, stone_b * 0.72, 0.0);

	// 苔痕 / 灰烬斑
	float moss_mask = smoothstep(0.30, 0.78, sin(p.x * 0.24 + 1.3) * sin(p.y * 0.19 + 0.7) * 0.5 + 0.5);
	moss_mask *= smoothstep(0.15, 0.75, hash21(floor(p * 0.35)));
	col = mix(col, moss, moss_mask * 0.16);

	// 裂缝
	float crack = smoothstep(0.78, 0.97, abs(sin(p.x * 1.9 + sin(p.y * 0.52) * 2.1) * sin(p.y * 1.6 + sin(p.x * 0.44) * 1.7)));
	col = mix(col, col * 0.48, crack * 0.22);

	// 中央仪式环 + Boss 环
	float ring_a = 1.0 - smoothstep(0.0, 0.10, abs(d - 13.4));
	float ring_b = 1.0 - smoothstep(0.0, 0.07, abs(d - 6.6));
	col += ember * (ring_a * 0.15 + ring_b * 0.09) * (0.62 + 0.38 * sin(t * 0.9));

	// 边缘沉暗
	float edge = 1.0 - smoothstep(arena_radius - 7.0, arena_radius + 1.0, d);
	col *= 0.30 + 0.70 * edge;

	ALBEDO = col;
}
