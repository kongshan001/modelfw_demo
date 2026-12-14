// 四季山谷 · 草 shader：MultiMesh 实例色 + 季节目标色 + 积雪 + 风摆 + 自算光照。
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

uniform float time = 0.0;
uniform float wind = 0.0;
uniform vec3 sun_dir = vec3(0.35, 0.55, 0.5);
uniform vec4 sun_color : source_color = vec4(1.0, 0.78, 0.48, 1.0);
uniform float sun_energy = 0.0;
uniform vec3 fill_dir = vec3(-0.55, 0.45, -0.55);
uniform vec4 fill_color : source_color = vec4(0.35, 0.55, 0.85, 1.0);
uniform float fill_energy = 0.0;
uniform float ambient_energy = 0.30;
uniform vec4 ambient_sky : source_color = vec4(0.86, 0.90, 0.91, 1.0);
uniform vec4 ambient_ground : source_color = vec4(0.55, 0.53, 0.50, 1.0);
uniform float top_energy = 0.48;
uniform float fog_density = 0.0;
uniform vec4 fog_color : source_color = vec4(0.69, 0.75, 0.77, 1.0);
uniform vec4 grass_target : source_color = vec4(0.5, 0.69, 0.29, 1.0);
uniform float snow_cover = 0.0;
uniform vec4 snow_color : source_color = vec4(0.70, 0.75, 0.81, 1.0);
uniform float lightning = 0.0;

varying vec3 v_world;
varying vec3 v_normal_world;
varying vec4 v_color;

void vertex() {
	vec3 p = VERTEX;
	float phase = MODEL_MATRIX[3].x * 1.7 + MODEL_MATRIX[3].z * 2.3;
	float amp = 0.085 * (0.55 + 2.1 * wind);
	float sway = sin(time * 1.55 + phase) * amp + sin(time * 3.3 + phase * 1.7) * amp * 0.28;
	p.x += sway * p.y;
	p.z += sway * 0.45 * p.y;
	VERTEX = p;
	v_color = COLOR;
	v_world = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	v_normal_world = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(v_normal_world);
	// 季节目标色替换草色 70%，保留实例明度变化
	vec3 base = mix(v_color.rgb, grass_target.rgb * (0.80 + 0.50 * v_color.g), 0.70);
	base = mix(base, snow_color.rgb * (0.85 + 0.15 * v_normal_world.y), clamp(snow_cover, 0.0, 1.0) * 0.62);
	float hemi = clamp(n.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 amb = mix(ambient_ground.rgb, ambient_sky.rgb, hemi);
	vec3 col = base * amb * ambient_energy;
	col += base * vec3(0.55 + 0.45 * hemi) * top_energy;
	col += base * 0.05;
	if (sun_energy > 0.0001) {
		col += base * sun_color.rgb * sun_energy * max(dot(n, normalize(sun_dir)), 0.0);
	}
	if (fill_energy > 0.0001) {
		col += base * fill_color.rgb * fill_energy * max(dot(n, normalize(fill_dir)), 0.0);
	}
	col += vec3(0.70, 0.80, 1.0) * lightning * 0.14 * (0.45 + 0.55 * hemi);
	float dist = length(CAMERA_POSITION_WORLD - v_world);
	float fogf = 1.0 - exp(-fog_density * fog_density * dist * dist);
	col = mix(col, fog_color.rgb, fogf);
	ALBEDO = col;
}
