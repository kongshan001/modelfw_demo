// 四季山谷 · 溪流/池塘水面：正弦波 + 菲涅尔 + 太阳高光 + 岸浅色 + 雨点涟漪 + 冬季结冰 + 距离雾。
// UV.x 沿河道横向 0..1（v_edge 用于岸线）；关闭 motion 时静止。
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always;

uniform float time = 0.0;
uniform float motion = 1.0;
uniform float wind = 0.0;
uniform float rain = 0.0;
uniform float ice = 0.0;
uniform float lightning = 0.0;
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.3);
uniform vec4 sun_color : source_color = vec4(1.0, 0.85, 0.62, 1.0);
uniform float sun_energy = 1.0;
uniform vec4 shallow_color : source_color = vec4(0.25, 0.53, 0.56, 1.0);
uniform vec4 deep_color : source_color = vec4(0.06, 0.24, 0.28, 1.0);
uniform vec4 sky_tint : source_color = vec4(0.54, 0.75, 0.82, 1.0);
uniform vec4 shore_tint : source_color = vec4(0.50, 0.72, 0.68, 1.0);
uniform float ambient_energy = 0.6;
uniform float fog_density = 0.0;
uniform vec4 fog_color : source_color = vec4(0.69, 0.75, 0.77, 1.0);

varying vec3 v_world;
varying vec3 v_normal;
varying float v_edge;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	vec3 p = VERTEX;
	float t = time * motion;
	float ic = clamp(ice, 0.0, 1.0);
	float amp = (1.0 - ic * 0.97) * (0.75 + 0.6 * wind) * motion;
	float h = sin(p.x * 2.3 + t * 1.1) * 0.020
		+ sin(p.z * 3.7 - t * 1.4) * 0.014
		+ sin((p.x + p.z) * 6.2 + t * 2.1) * 0.007;
	float dx = cos(p.x * 2.3 + t * 1.1) * 0.020 * 2.3
		+ cos((p.x + p.z) * 6.2 + t * 2.1) * 0.007 * 6.2;
	float dz = cos(p.z * 3.7 - t * 1.4) * 0.014 * 3.7
		+ cos((p.x + p.z) * 6.2 + t * 2.1) * 0.007 * 6.2;
	p.y += h * amp;
	VERTEX = p;
	v_normal = normalize(vec3(-dx * amp, 1.0, -dz * amp));
	v_world = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	v_edge = abs(UV.x * 2.0 - 1.0);
}

void fragment() {
	vec3 n = normalize(v_normal);
	vec3 v = normalize(CAMERA_POSITION_WORLD - v_world);
	float fres = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 3.0);
	float ic = clamp(ice, 0.0, 1.0);
	float edge = clamp(v_edge, 0.0, 1.0);
	float inner = 1.0 - edge;

	vec3 col = mix(shallow_color.rgb, deep_color.rgb, smoothstep(0.05, 0.75, inner));
	col = mix(col, sky_tint.rgb, fres * 0.38);
	float shore = smoothstep(0.62, 1.0, edge);
	col = mix(col, shore_tint.rgb, shore * 0.24);
	// 岸线泡沫带（结冰时减弱）
	float foam = smoothstep(0.86, 0.99, edge)
		* (0.55 + 0.45 * sin(v_world.z * 5.0 - time * motion * 2.0 + sin(v_world.x * 7.0) * 2.0));
	col += vec3(0.42, 0.52, 0.50) * foam * 0.10 * (1.0 - ic * 0.8);

	// 雨点涟漪：两层网格随机相位的扩散圆环
	float rip = 0.0;
	if (rain > 0.01) {
		for (int i = 0; i < 2; i++) {
			float fi = float(i);
			vec2 q = v_world.xz * (1.15 + 0.55 * fi) + vec2(fi * 17.3, fi * 9.1);
			vec2 cell = floor(q);
			vec2 f = fract(q) - 0.5;
			float hsh = hash21(cell + fi * 3.7);
			float phase = fract(time * 0.85 + hsh);
			float r = phase * 0.46;
			vec2 off = (vec2(hash21(cell + 1.3), hash21(cell + 2.7)) - 0.5) * 0.4;
			float d = length(f - off);
			rip += smoothstep(0.055, 0.0, abs(d - r)) * (1.0 - phase);
		}
	}
	col += vec3(0.78, 0.88, 0.96) * rip * rain * 0.62;

	// 太阳高光
	vec3 l = normalize(sun_dir);
	vec3 hvec = normalize(l + v);
	float spec = pow(max(dot(n, hvec), 0.0), 110.0);
	col += sun_color.rgb * spec * 2.2 * sun_energy * (1.0 - ic * 0.82);

	// 流动带（波动的水纹高光）
	float bands = 0.5 + 0.5 * sin(v_world.z * 6.0 - time * motion * 2.7
		+ sin(v_world.x * 3.4) * 1.8 + sin(v_world.z * 1.7) * 0.7);
	col += sky_tint.rgb * bands * 0.045 * (0.25 + 0.75 * motion) * (1.0 - ic * 0.8);

	// 冬季结冰感：乳白冰面 + 裂纹高光
	vec3 ice_col = mix(vec3(0.56, 0.68, 0.76), vec3(0.78, 0.86, 0.92), fres);
	col = mix(col, ice_col, ic * 0.80);
	float crack = smoothstep(0.985, 1.0, sin(v_world.x * 9.0 + sin(v_world.z * 3.1) * 2.0) * 0.5 + 0.5);
	col += vec3(0.92, 0.96, 1.0) * crack * ic * 0.05;

	col += vec3(0.75, 0.85, 1.0) * lightning * 0.16;

	float dist = length(CAMERA_POSITION_WORLD - v_world);
	float fogf = 1.0 - exp(-fog_density * fog_density * dist * dist);
	col = mix(col, fog_color.rgb, fogf);
	float light_f = 0.30 + 0.36 * ambient_energy + 0.26 * sun_energy;
	ALBEDO = col * light_f;
}
