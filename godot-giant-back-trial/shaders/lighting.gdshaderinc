// 《眠岳脊行》· 自算光照公共段（复用 GT-R17：本机 GL Compatibility 直射光/阴影不可用）
// 世界材质统一 unshaded，在 fragment 里算：天光半球 + 顶光 + 太阳/月光 + 暖补光 + 轮廓光 + 距离雾。
uniform vec3 sun_dir = vec3(0.28, 0.52, -0.62);
uniform vec4 sun_color : source_color = vec4(0.60, 0.74, 1.0, 1.0);
uniform float sun_energy = 0.46;
uniform vec3 fill_dir = vec3(-0.50, 0.35, 0.45);
uniform vec4 fill_color : source_color = vec4(1.0, 0.60, 0.30, 1.0);
uniform float fill_energy = 0.34;
uniform float ambient_energy = 0.56;
uniform vec4 ambient_sky : source_color = vec4(0.32, 0.45, 0.68, 1.0);
uniform vec4 ambient_ground : source_color = vec4(0.10, 0.13, 0.20, 1.0);
uniform float top_energy = 0.20;
uniform float rim_strength = 0.0;
uniform vec4 rim_color : source_color = vec4(0.58, 0.78, 1.0, 1.0);
uniform float rim_power = 3.0;
uniform float fog_density = 0.020;
uniform vec4 fog_color : source_color = vec4(0.13, 0.20, 0.32, 1.0);

vec3 titan_shade(vec3 base, vec3 n_world, vec3 world_pos, float ao, float rim_mul, vec3 cam_pos) {
	vec3 n = normalize(n_world);
	float hemi = clamp(n.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 amb = mix(ambient_ground.rgb, ambient_sky.rgb, hemi);
	vec3 col = base * amb * ambient_energy;
	col += base * vec3(0.55 + 0.45 * hemi) * top_energy;
	col += base * 0.04;                                        // 最低环境反弹，避免纯黑
	col += base * vec3(0.30, 0.24, 0.18) * clamp(-n.y, 0.0, 1.0) * 0.30; // 地面反弹
	float sun_l = max(dot(n, normalize(sun_dir)), 0.0);
	col += base * sun_color.rgb * sun_energy * sun_l;
	float fill_l = max(dot(n, normalize(fill_dir)), 0.0);
	col += base * fill_color.rgb * fill_energy * fill_l;
	col *= mix(1.0, ao, 0.85);
	if (rim_strength > 0.0001 && rim_mul > 0.0001) {
		vec3 view_dir = normalize(cam_pos - world_pos);
		float rim = pow(1.0 - clamp(dot(n, view_dir), 0.0, 1.0), rim_power);
		col += rim_color.rgb * rim * rim_strength * rim_mul;
	}
	float dist = length(cam_pos - world_pos);
	float fogf = 1.0 - exp(-fog_density * fog_density * dist * dist);
	col = mix(col, fog_color.rgb, fogf);
	return col;
}
