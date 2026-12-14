// 四季山谷 · 角色自算光照 shader（unshaded，与 GT-R17 世界同参数）
// 用于所有 GLB 角色（公开 CC0 回退 / 外部私有模型）：贴图 albedo + 太阳/月光 + 补光 + 天光 + 轮廓光 + 闪电 + 距离雾。
// 本机 GL Compatibility 直射光/阴影不可靠，因此角色不依赖引擎灯，保证昼夜/天气下表现一致。
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform bool use_texture = false;
uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.3);
uniform vec4 sun_color : source_color = vec4(1.0, 0.95, 0.86, 1.0);
uniform float sun_energy = 1.4;
uniform vec3 fill_dir = vec3(0.0, 0.55, -0.5);
uniform vec4 fill_color : source_color = vec4(0.5, 0.66, 0.88, 1.0);
uniform float fill_energy = 0.3;
uniform float ambient_energy = 0.5;
uniform vec4 ambient_sky : source_color = vec4(0.66, 0.78, 0.88, 1.0);
uniform vec4 ambient_ground : source_color = vec4(0.48, 0.45, 0.41, 1.0);
uniform float top_energy = 0.32;
uniform float rim_strength = 0.45;
uniform vec4 rim_color : source_color = vec4(0.81, 0.91, 1.0, 1.0);
uniform float rim_power = 3.2;
uniform float fog_density = 0.0;
uniform vec4 fog_color : source_color = vec4(0.69, 0.75, 0.77, 1.0);
uniform float lightning = 0.0;

varying vec3 v_world;
varying vec3 v_normal_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_normal_world = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(v_normal_world);
	vec3 base = albedo_color.rgb;
	if (use_texture) {
		base *= texture(albedo_tex, UV).rgb;
	}
	float hemi = clamp(n.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 amb = mix(ambient_ground.rgb, ambient_sky.rgb, hemi);
	vec3 col = base * amb * ambient_energy * 0.78;
	col += base * vec3(0.55 + 0.45 * hemi) * top_energy * 0.66;
	col += base * 0.05;
	if (sun_energy > 0.0001) {
		float sun_l = max(dot(n, normalize(sun_dir)), 0.0);
		col += base * sun_color.rgb * sun_energy * 0.56 * (0.15 + 0.85 * sun_l);
	}
	if (fill_energy > 0.0001) {
		float fill_l = dot(n, normalize(fill_dir)) * 0.5 + 0.5;
		col += base * fill_color.rgb * fill_energy * 0.50 * fill_l;
	}
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world);
	float rim = pow(1.0 - clamp(dot(n, view_dir), 0.0, 1.0), rim_power);
	col += rim_color.rgb * rim * rim_strength;
	col += vec3(0.70, 0.80, 1.0) * lightning * 0.14 * (0.45 + 0.55 * hemi);
	float dist = length(CAMERA_POSITION_WORLD - v_world);
	float fogf = 1.0 - exp(-fog_density * fog_density * dist * dist);
	col = mix(col, fog_color.rgb, fogf);
	ALBEDO = col;
}
