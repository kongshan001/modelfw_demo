shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

// Additive radial glow for gate portals, core halo and the light cone.
// u_axis = 0 -> radial falloff for quads, 1 -> vertical falloff for cones/shafts.

uniform vec4 glow_color : source_color = vec4(0.35, 1.0, 0.90, 0.75);
uniform float falloff = 2.2;
uniform float pulse_speed = 1.6;
uniform float pulse_amount = 0.16;
uniform float axis = 0.0;

void fragment() {
	vec2 d = UV - 0.5;
	float r = length(d) * 2.0;
	float mask = pow(clamp(1.0 - r, 0.0, 1.0), falloff);
	float vertical = smoothstep(0.0, 0.18, UV.y) * smoothstep(1.0, 0.55, UV.y);
	mask = mix(mask, vertical * 0.55, axis);
	float pulse = 1.0 + sin(TIME * pulse_speed) * pulse_amount;
	ALBEDO = glow_color.rgb * pulse;
	ALPHA = glow_color.a * mask;
}
