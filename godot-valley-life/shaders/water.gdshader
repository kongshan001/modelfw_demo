// 水面：3 组正弦波 + 菲涅尔 + 太阳高光 + 流动带 + 岸浅色 + 距离雾。
// 关闭「动起来」时 wave=0、time=0，水面完全静止。
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always;

uniform float time = 0.0;
uniform float motion = 0.0;
uniform vec3 sun_dir = vec3(0.35, 0.55, -0.5);
uniform vec4 sun_color : source_color = vec4(1.0, 0.85, 0.62, 1.0);
uniform float sun_on = 0.0;
uniform vec4 shallow_color : source_color = vec4(0.25, 0.53, 0.56, 1.0);
uniform vec4 deep_color : source_color = vec4(0.06, 0.24, 0.28, 1.0);
uniform vec4 sky_tint : source_color = vec4(0.54, 0.75, 0.82, 1.0);
uniform vec4 shore_tint : source_color = vec4(0.50, 0.72, 0.68, 1.0);
uniform float ambient_energy = 0.6;
uniform float fog_density = 0.0;
uniform vec4 fog_color : source_color = vec4(0.69, 0.75, 0.77, 1.0);

varying vec3 v_world;
varying vec3 v_normal;

void vertex() {
	vec3 p = VERTEX;
	float t = time * motion;
	float h = sin(p.x * 2.3 + t * 1.1) * 0.020
		+ sin(p.z * 3.7 - t * 1.4) * 0.014
		+ sin((p.x + p.z) * 6.2 + t * 2.1) * 0.007;
	float dx = cos(p.x * 2.3 + t * 1.1) * 0.020 * 2.3
		+ cos((p.x + p.z) * 6.2 + t * 2.1) * 0.007 * 6.2;
	float dz = cos(p.z * 3.7 - t * 1.4) * 0.014 * 3.7
		+ cos((p.x + p.z) * 6.2 + t * 2.1) * 0.007 * 6.2;
	p.y += h * motion;
	VERTEX = p;
	v_normal = normalize(vec3(-dx * motion, 1.0, -dz * motion));
	v_world = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(v_normal);
	vec3 v = normalize(CAMERA_POSITION_WORLD - v_world);
	float fres = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 3.0);
	vec3 col = mix(deep_color.rgb, shallow_color.rgb, clamp(0.16 + fres * 0.95, 0.0, 1.0));
	col = mix(col, sky_tint.rgb, fres * 0.38);
	float shore = smoothstep(2.1, 0.55, abs(v_world.x));
	col = mix(col, shore_tint.rgb, shore * 0.22);
	float foam = smoothstep(1.72, 1.98, abs(v_world.x))
		* (0.55 + 0.45 * sin(v_world.z * 5.0 - time * motion * 2.0 + sin(v_world.x * 7.0) * 2.0));
	col += vec3(0.42, 0.52, 0.50) * foam * 0.08;
	vec3 l = normalize(sun_dir);
	vec3 h = normalize(l + v);
	float spec = pow(max(dot(n, h), 0.0), 110.0);
	col += sun_color.rgb * spec * 2.8 * sun_on;
	float bands = 0.5 + 0.5 * sin(v_world.z * 6.0 - time * motion * 2.7
		+ sin(v_world.x * 3.4) * 1.8 + sin(v_world.z * 1.7) * 0.7);
	col += sky_tint.rgb * bands * 0.045 * (0.25 + 0.75 * motion);
	float dist = length(CAMERA_POSITION_WORLD - v_world);
	float fogf = 1.0 - exp(-fog_density * fog_density * dist * dist);
	col = mix(col, fog_color.rgb, fogf);
	ALBEDO = col * mix(0.75, 1.0, ambient_energy / 0.6);
}
