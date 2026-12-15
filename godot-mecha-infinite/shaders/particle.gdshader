shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

// 粒子/子弹/伤害火花：颜色与生命淡出放在 MultiMesh 的 INSTANCE_CUSTOM（rgb+alpha）。
uniform vec3 cam_pos = vec3(0.0);
uniform float fog_end = 185.0;
uniform float intensity = 2.2;

varying vec3 v_wpos;
varying vec4 v_custom;

void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_custom = INSTANCE_CUSTOM;
}

void fragment() {
	float d = distance(cam_pos, v_wpos);
	float fade = clamp(1.0 - d / fog_end, 0.0, 1.0);
	fade = fade * fade;
	ALBEDO = v_custom.rgb * intensity * fade;
	ALPHA = clamp(v_custom.a, 0.0, 1.0) * fade;
}
