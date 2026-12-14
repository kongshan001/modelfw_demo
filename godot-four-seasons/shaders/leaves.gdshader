// 四季山谷 · 树叶/灌木 shader：四季色板混合、春花、冬季落叶（discard）、积雪、风摆、自算光照。
// 顶点属性：COLOR.rgb = 明度变化(灰度)，COLOR.a = AO；UV.x = 色板/落叶变体 0..1。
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
uniform float rim_strength = 0.0;
uniform vec4 rim_color : source_color = vec4(0.81, 0.91, 1.0, 1.0);
uniform float fog_density = 0.0;
uniform vec4 fog_color : source_color = vec4(0.69, 0.75, 0.77, 1.0);
uniform vec4 leaf_a : source_color = vec4(0.53, 0.72, 0.29, 1.0);
uniform vec4 leaf_b : source_color = vec4(0.75, 0.86, 0.48, 1.0);
uniform vec4 blossom_color : source_color = vec4(0.96, 0.66, 0.76, 1.0);
uniform float blossom = 0.0;
uniform float leaf_retention = 1.0;
uniform float snow_cover = 0.0;
uniform vec4 snow_color : source_color = vec4(0.70, 0.75, 0.81, 1.0);
uniform float lightning = 0.0;

varying vec3 v_world;
varying vec3 v_normal_world;
varying vec4 v_color;
varying vec2 v_variant;

void vertex() {
	v_color = COLOR;
	v_variant = UV;
	vec3 p = VERTEX;
	// 风摆：按顶点高度与位置相位（合并网格局部即世界坐标）
	float amp = (0.028 + 0.13 * wind) * clamp(VERTEX.y * 0.35, 0.0, 1.2);
	float sway = sin(time * 1.5 + VERTEX.x * 0.45 + VERTEX.z * 0.35 + VERTEX.y * 0.25);
	p.x += sway * amp;
	p.z += cos(time * 1.15 + VERTEX.z * 0.5 + VERTEX.x * 0.2) * amp * 0.6;
	VERTEX = p;
	v_world = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	v_normal_world = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float variant = clamp(v_variant.x, 0.0, 1.0);
	// 冬季落叶：retention 之外直接丢弃
	if (variant < 1.0 - leaf_retention) {
		discard;
	}
	vec3 n = normalize(v_normal_world);
	vec3 base = mix(leaf_a.rgb, leaf_b.rgb, smoothstep(0.0, 1.0, variant)) * v_color.rgb;
	if (blossom > 0.001 && variant > 1.0 - blossom) {
		base = blossom_color.rgb * v_color.rgb;
	}
	float snow_m = smoothstep(0.35, 0.85, n.y);
	base = mix(base, snow_color.rgb, clamp(snow_cover, 0.0, 1.0) * snow_m * 0.85);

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
	if (rim_strength > 0.0001) {
		vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world);
		float rim = pow(1.0 - clamp(dot(n, view_dir), 0.0, 1.0), 3.2);
		col += rim_color.rgb * rim * rim_strength;
	}
	col += vec3(0.70, 0.80, 1.0) * lightning * 0.14 * (0.45 + 0.55 * hemi);
	float dist = length(CAMERA_POSITION_WORLD - v_world);
	float fogf = 1.0 - exp(-fog_density * fog_density * dist * dist);
	col = mix(col, fog_color.rgb, fogf);
	ALBEDO = col;
}
