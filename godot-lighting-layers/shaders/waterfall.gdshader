// 瀑布：滚动条纹 + 边缘淡出 + 距离雾；关闭动起来时 freeze。
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform float time = 0.0;
uniform float motion = 0.0;
uniform float bright = 1.0;
uniform float fog_density = 0.0;
uniform vec4 fog_color : source_color = vec4(0.69, 0.75, 0.77, 1.0);

varying vec2 v_uv;
varying vec3 v_world;

void vertex() {
	v_uv = UV;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = time * motion;
	float streak = sin(v_uv.x * 44.0 + sin(v_uv.y * 9.0 + t * 2.6) * 2.4
		+ sin(v_uv.x * 15.0 - t * 1.2) * 1.3);
	float n = 0.5 + 0.5 * streak;
	float body = smoothstep(0.02, 0.20, v_uv.y) * smoothstep(1.0, 0.86, v_uv.y);
	float edge = smoothstep(0.0, 0.05, v_uv.x) * smoothstep(1.0, 0.95, v_uv.x);
	vec3 col = mix(vec3(0.28, 0.52, 0.62), vec3(0.78, 0.92, 0.98), n);
	col += vec3(0.65, 0.85, 0.95) * pow(n, 7.0) * 0.75;
	col *= bright;
	float alpha = body * edge * (0.72 + 0.28 * n);
	float dist = length(CAMERA_POSITION_WORLD - v_world);
	float fogf = 1.0 - exp(-fog_density * fog_density * dist * dist);
	col = mix(col, fog_color.rgb, fogf);
	ALBEDO = col;
	ALPHA = alpha;
}
