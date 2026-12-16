// 后处理：调色 + 暗角（CanvasLayer 屏幕后处理；不影响 UI 层）。
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float saturation : hint_range(0.0, 1.5) = 1.02;
uniform float contrast : hint_range(0.5, 1.6) = 1.08;
uniform vec4 shadow_tint : source_color = vec4(-0.012, 0.010, 0.030, 0.0);
uniform vec4 highlight_tint : source_color = vec4(0.030, 0.012, -0.016, 0.0);
uniform float vignette : hint_range(0.0, 1.0) = 0.46;

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float luma = dot(c, vec3(0.2126, 0.7152, 0.0722));
	c = mix(vec3(luma), c, saturation);
	c = (c - vec3(0.5)) * contrast + vec3(0.5);
	float hi = smoothstep(0.25, 0.85, luma);
	c += shadow_tint.rgb * (1.0 - hi) + highlight_tint.rgb * hi;
	vec2 q = SCREEN_UV - 0.5;
	float v = smoothstep(0.86, 0.22, length(q * vec2(1.0, 0.82)));
	c *= mix(1.0 - vignette, 1.0, v);
	float dither = fract(sin(dot(SCREEN_UV, vec2(12.9898, 78.233))) * 43758.5453);
	c += (dither - 0.5) * 0.006;
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
