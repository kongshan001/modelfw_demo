// 低模主光照 shader（unshaded 自算，GT-R17 GL fallback 思路）：
// 顶点色 albedo + 半球环境光 + 自算太阳 + 水下青色补光 + 菲涅尔轮廓光 + 自发光。
// 本机 GL Compatibility 直射光不可用，太阳/天光由 uniform 统一驱动。
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, fog_disabled, specular_disabled;

uniform vec3 sun_dir = vec3(-0.4, 0.72, -0.35);
uniform vec4 sun_color : source_color = vec4(1.0, 0.95, 0.85, 1.0);
uniform float sun_energy = 1.0;
uniform vec4 ambient_sky : source_color = vec4(0.78, 0.90, 1.0, 1.0);
uniform vec4 ambient_ground : source_color = vec4(0.58, 0.50, 0.40, 1.0);
uniform float ambient_energy = 0.62;
uniform vec4 rim_color : source_color = vec4(1.0, 0.96, 0.86, 1.0);
uniform float rim_strength = 0.22;
uniform float rim_power = 3.0;
uniform float emissive = 0.0;
uniform float water_glow = 0.30;
uniform vec4 underwater_tint : source_color = vec4(0.22, 0.78, 0.82, 1.0);
uniform float sea_y = 1.3;

varying vec3 v_world;
varying vec3 v_normal_world;
varying vec4 v_color;

void vertex() {
	v_color = COLOR;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_normal_world = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(v_normal_world);
	vec3 base = v_color.rgb;
	float hemi = clamp(n.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 amb = mix(ambient_ground.rgb, ambient_sky.rgb, hemi);
	float ndl = dot(n, normalize(sun_dir));
	float wrap_l = max(ndl * 0.70 + 0.30, 0.0);
	vec3 col = base * amb * ambient_energy;
	col += base * sun_color.rgb * sun_energy * wrap_l * 0.82;
	col += base * vec3(0.07, 0.055, 0.04);
	// 水下物件受青绿环境光（会被半透明水面再叠一层）
	if (v_world.y < sea_y) {
		float uw = clamp((sea_y - v_world.y) / 0.42, 0.0, 1.0);
		col = mix(col, col * mix(vec3(1.0), underwater_tint.rgb * 1.45, 0.75) + base * underwater_tint.rgb * 0.10, uw * water_glow);
	}
	if (emissive > 0.001) {
		col += base * emissive;
	}
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world);
	float rim = pow(1.0 - clamp(dot(n, view_dir), 0.0, 1.0), rim_power);
	col += rim_color.rgb * rim * rim_strength * 0.55;
	ALBEDO = col;
}
