// 水下生物（鱼群/鳐）：顶点色 + 自算光照 + 顶点动画（鱼尾摆动 / 鳐翼扇动）。
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, fog_disabled, specular_disabled;

uniform float time = 0.0;
uniform vec3 sun_dir = vec3(-0.4, 0.72, -0.35);
uniform vec4 sun_color : source_color = vec4(1.0, 0.95, 0.85, 1.0);
uniform float sun_energy = 1.0;
uniform vec4 ambient_sky : source_color = vec4(0.78, 0.90, 1.0, 1.0);
uniform vec4 ambient_ground : source_color = vec4(0.58, 0.50, 0.40, 1.0);
uniform float ambient_energy = 0.62;
uniform float swim_amp = 0.040;
uniform float swim_freq = 7.5;
uniform float wing_amp = 0.0;
uniform float wing_freq = 4.2;
uniform float sea_y = 1.3;
uniform vec4 underwater_tint : source_color = vec4(0.22, 0.78, 0.82, 1.0);

varying vec4 v_color;
varying vec3 v_world;
varying vec3 v_nrm;

void vertex() {
	vec3 v = VERTEX;
	float ph = MODEL_MATRIX[3].x * 3.1 + MODEL_MATRIX[3].z * 2.3;
	// 鱼尾：尾部顶点左右摆动（z 向）
	float tail_w = smoothstep(-0.015, -0.085, v.x);
	v.z += sin(time * swim_freq + ph) * swim_amp * tail_w;
	// 鳐翼：按 |z| 展向上下扇动
	if (wing_amp > 0.0001) {
		float span = clamp(abs(v.z) / 0.30, 0.0, 1.0);
		v.y += sin(time * wing_freq + ph - span * 1.7) * wing_amp * span;
	}
	VERTEX = v;
	v_color = COLOR;
	v_world = (MODEL_MATRIX * vec4(v, 1.0)).xyz;
	v_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(v_nrm);
	vec3 base = v_color.rgb;
	float hemi = clamp(n.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 amb = mix(ambient_ground.rgb, ambient_sky.rgb, hemi);
	float wrap_l = max(dot(n, normalize(sun_dir)) * 0.65 + 0.35, 0.0);
	vec3 col = base * amb * ambient_energy + base * sun_color.rgb * sun_energy * wrap_l * 0.8;
	// 水下青绿环境光
	float uw = clamp((sea_y - v_world.y) / 0.40, 0.0, 1.0);
	col = mix(col, col * mix(vec3(1.0), underwater_tint.rgb * 1.5, 0.70) + base * underwater_tint.rgb * 0.12, uw * 0.6);
	ALBEDO = col;
}
