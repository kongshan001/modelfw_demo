shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

// 加法发光：翼刃边、推进焰、能量球、环门灯板、水晶。
uniform vec3 cam_pos = vec3(0.0);
uniform float fog_end = 185.0;
uniform float intensity = 1.7;
uniform bool use_flash = false;

varying vec3 v_wpos;
varying vec4 v_custom;

void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_custom = INSTANCE_CUSTOM;
}

void fragment() {
	vec3 c = COLOR.rgb;
	float a = COLOR.a > 0.001 ? COLOR.a : 1.0;
	float d = distance(cam_pos, v_wpos);
	float fade = clamp(1.0 - d / fog_end, 0.0, 1.0);
	fade = fade * fade;
	float boost = 1.0;
	if (use_flash) {
		boost += clamp(v_custom.r, 0.0, 1.0) * 1.4;
	}
	ALBEDO = c * a * intensity * boost;
	ALPHA = clamp(fade, 0.0, 1.0);
}
