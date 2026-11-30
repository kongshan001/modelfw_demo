shader_type spatial;
// 河床焦散：干涉正弦网 + 缓慢漂移，叠加混合。纯程序化，不依赖光照贴图。
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 caustic_color : source_color = vec4(0.52, 0.86, 0.84, 1.0);
uniform float strength = 0.20;

varying vec3 v_world;
varying vec2 v_uv;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_uv = UV;
}

void fragment() {
	vec2 p = v_world.xz;
	float a = sin(p.x * 6.2 + TIME * 1.4 + sin(p.y * 4.7 + TIME * 0.9) * 2.1);
	float b = sin(p.y * 5.3 - TIME * 1.1 + sin(p.x * 3.9 - TIME * 0.7) * 1.9);
	float c = sin((p.x + p.y) * 7.8 + TIME * 0.8);
	float band = pow(max(0.0, a * b * 0.7 + c * 0.3), 4.0);
	float edge = smoothstep(0.0, 0.16, v_uv.x) * smoothstep(1.0, 0.84, v_uv.x);
	float pulse = 0.82 + 0.18 * sin(TIME * 0.8 + p.x * 0.4);
	ALBEDO = caustic_color.rgb;
	ALPHA = clamp(band * strength * edge * pulse, 0.0, 1.0);
}
