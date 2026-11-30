shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

#include "res://shaders/paper_common.gdshaderinc"

// 手绘水：流动的水纹笔触 + 岸边白沫 + 可选同心涟漪；不用反射/折射。
// 溪流带 UV（u 横向 0..1，v 沿流向），喷泉水面用同心涟漪模式。

uniform vec4 deep_color : source_color = vec4(0.44, 0.67, 0.64, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.62, 0.81, 0.76, 1.0);
uniform vec4 glint_color : source_color = vec4(0.90, 0.96, 0.90, 1.0);
uniform float flow_speed = 0.10;
uniform float wave_amp = 0.0;
uniform float foam_edge = 0.0;
uniform float ripple_amount = 0.0;
uniform float paper_grain = 0.07;

varying vec3 v_world;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (wave_amp > 0.0001) {
		VERTEX.y += sin(wp.x * 1.7 + wp.z * 1.1 + TIME * 1.15) * wave_amp
			+ sin(wp.z * 2.6 - TIME * 0.85) * wave_amp * 0.55;
	}
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = UV;
	float t = TIME * flow_speed;

	float n = fbm2(vec2(uv.x * 7.0, uv.y * 26.0 - t * 9.0));
	float n2 = vnoise(vec2(uv.x * 21.0 + 3.0, uv.y * 58.0 - t * 16.0));
	vec3 col = mix(deep_color.rgb, shallow_color.rgb, smoothstep(0.22, 0.78, n));

	// 流动的浅色笔触 + 少量深色线，模拟水彩勾线。
	float streak = smoothstep(0.80, 0.98, vnoise(vec2(uv.x * 9.0 + sin(uv.y * 6.0 + t * 2.0), uv.y * 44.0 - t * 12.0)));
	col = mix(col, glint_color.rgb, streak * 0.30);
	float dark_line = smoothstep(0.88, 0.99, vnoise(vec2(uv.x * 30.0 + 7.0, uv.y * 70.0 - t * 17.0)));
	col = mix(col, deep_color.rgb * 0.82, dark_line * 0.22);

	if (ripple_amount > 0.0001) {
		float d = length(uv - 0.5);
		float rings = sin(d * 95.0 - TIME * 2.6);
		col = mix(col, glint_color.rgb, smoothstep(0.72, 1.0, rings) * smoothstep(0.5, 0.06, d) * ripple_amount);
	}

	if (foam_edge > 0.0001) {
		float e = min(uv.x, 1.0 - uv.x);
		float edge = 1.0 - smoothstep(0.0, foam_edge, e);
		edge *= 0.55 + 0.45 * vnoise(vec2(uv.y * 31.0 - t * 10.0, 1.7));
		col = mix(col, glint_color.rgb, edge * 0.82);
	}

	// 纸纹让水面也有纸张颗粒。
	float grain = hash13(floor(v_world * 24.0));
	col *= 1.0 + (grain - 0.5) * paper_grain;

	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
