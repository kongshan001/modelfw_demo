// 十层光影 · 低模世界主光照 shader（unshaded 自算光照）
// 本机 GL Compatibility 的直射光不可用（见 docs/gl-probe.md），所以太阳/天光/冷暖/轮廓/Fog/AO
// 全部由 uniform 驱动，在所有渲染后端行为一致。
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

uniform vec4 albedo_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec3 sun_dir = vec3(0.35, 0.55, -0.5);
uniform vec4 sun_color : source_color = vec4(1.0, 0.78, 0.48, 1.0);
uniform float sun_energy = 0.0;
uniform vec3 fill_dir = vec3(-0.55, 0.45, 0.55);
uniform vec4 fill_color : source_color = vec4(0.35, 0.55, 0.85, 1.0);
uniform float fill_energy = 0.0;
uniform float ambient_energy = 0.30;
uniform vec4 ambient_sky : source_color = vec4(0.86, 0.90, 0.91, 1.0);
uniform vec4 ambient_ground : source_color = vec4(0.55, 0.53, 0.50, 1.0);
uniform float top_energy = 0.48;
uniform float rim_strength = 0.0;
uniform vec4 rim_color : source_color = vec4(0.81, 0.91, 1.0, 1.0);
uniform float rim_power = 3.2;
uniform float ao_strength = 0.0;
uniform float fog_density = 0.0;
uniform vec4 fog_color : source_color = vec4(0.69, 0.75, 0.77, 1.0);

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
	vec3 base = v_color.rgb * albedo_tint.rgb;
	float hemi = clamp(n.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 amb = mix(ambient_ground.rgb, ambient_sky.rgb, hemi);

	vec3 col = base * amb * ambient_energy;
	col += base * vec3(0.55 + 0.45 * hemi) * top_energy;
	col += base * 0.05; // 最低环境反弹，避免桥底/树冠下方纯黑
	col += base * vec3(0.30, 0.24, 0.18) * clamp(-n.y, 0.0, 1.0) * 0.35; // 地面/水面反弹
	if (sun_energy > 0.0001) {
		float sun_l = max(dot(n, normalize(sun_dir)), 0.0);
		col += base * sun_color.rgb * sun_energy * sun_l;
	}
	if (fill_energy > 0.0001) {
		float fill_l = max(dot(n, normalize(fill_dir)), 0.0);
		col += base * fill_color.rgb * fill_energy * fill_l;
	}
	// 顶点烘焙 AO（COLOR.a；地形在生成时写入接触遮蔽，其他部件为 1）
	col *= mix(1.0, v_color.a, ao_strength);
	// 菲涅尔轮廓光：只给角色/灯笼框架/桥木（材质上控制）
	if (rim_strength > 0.0001) {
		vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world);
		float rim = pow(1.0 - clamp(dot(n, view_dir), 0.0, 1.0), rim_power);
		col += rim_color.rgb * rim * rim_strength;
	}
	// 距离雾：层关闭时 fog_density=0
	float dist = length(CAMERA_POSITION_WORLD - v_world);
	float fogf = 1.0 - exp(-fog_density * fog_density * dist * dist);
	col = mix(col, fog_color.rgb, fogf);
	ALBEDO = col;
}
