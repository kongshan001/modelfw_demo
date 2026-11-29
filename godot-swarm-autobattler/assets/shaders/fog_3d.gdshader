shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;

// One scrolling ground-mist layer reusing the T-026 fBm fog texture.
// Cheap fill-rate option: automatically disabled above 2000 units.

uniform sampler2D fog_tex : source_color, filter_linear, repeat_enable;
uniform vec2 scroll = vec2(0.004, 0.0015);
uniform vec4 tint : source_color = vec4(0.26, 0.72, 0.78, 0.10);
uniform float mist_scale = 4.0;

void fragment() {
	vec2 uv = UV * vec2(mist_scale, mist_scale * 0.55) + TIME * scroll;
	float a = texture(fog_tex, uv).a;
	ALBEDO = tint.rgb;
	ALPHA = tint.a * a;
}
