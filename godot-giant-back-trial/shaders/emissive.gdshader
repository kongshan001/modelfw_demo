// 加法自发光：眠光点 / 火塘光晕 / 萤光 / 提灯光晕。亮度 >1 时触发 Environment.glow。
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;

uniform vec4 color_a : source_color = vec4(0.56, 0.91, 0.85, 1.0);
uniform vec4 color_b : source_color = vec4(1.0, 0.86, 0.56, 1.0);
uniform float brightness = 2.0;
uniform float pulse = 0.0;
uniform float pulse_speed = 1.4;
uniform float alpha = 1.0;
uniform float use_vertex_color = 0.0;
uniform float fog_fade = 0.020;
uniform float radial_fade = 0.0;
uniform float soft_sphere = 0.0;
uniform vec4 fog_color : source_color = vec4(0.13, 0.20, 0.32, 1.0);

varying vec3 v_world;
varying vec4 v_col;
varying vec3 v_nrm;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_col = COLOR;
	v_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float h = fract(sin(dot(v_world.xz, vec2(12.9898, 78.233))) * 43758.5453);
	vec3 c = mix(color_a.rgb, color_b.rgb, h) * brightness;
	if (use_vertex_color > 0.5) {
		c = v_col.rgb * brightness;
	}
	float p = 1.0 + pulse * sin(TIME * pulse_speed + v_world.x * 1.7 + v_world.z * 2.3);
	c *= p;
	float dist = length(CAMERA_POSITION_WORLD - v_world);
	float fogf = 1.0 - exp(-fog_fade * fog_fade * dist * dist);
	c = mix(c, fog_color.rgb, fogf * 0.6);
	ALBEDO = c;
	ALPHA = alpha;
	if (radial_fade > 0.5) {
		ALPHA = alpha * smoothstep(0.5, 0.04, length(UV - 0.5));
	}
	if (soft_sphere > 0.5) {
		float facing = clamp(dot(normalize(v_nrm), normalize(CAMERA_POSITION_WORLD - v_world)), 0.0, 1.0);
		ALPHA *= pow(facing, 2.2);
	}
}
