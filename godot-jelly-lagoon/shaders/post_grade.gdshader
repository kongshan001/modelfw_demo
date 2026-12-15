// 调色 + 暗角（CanvasLayer 屏幕后处理；不作用于 UI）。GT-R17 思路，参数为糖果果冻调校。
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float saturation : hint_range(0.0, 1.5) = 1.10;
uniform float contrast : hint_range(0.5, 1.6) = 1.04;
uniform vec4 shadow_tint : source_color = vec4(-0.010, 0.014, 0.020, 0.0);
uniform vec4 highlight_tint : source_color = vec4(0.024, 0.016, -0.004, 0.0);
uniform float vignette : hint_range(0.0, 1.0) = 0.44;

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float luma = dot(c, vec3(0.2126, 0.7152, 0.0722));
	c = mix(vec3(luma), c, saturation);
	c = (c - vec3(0.5)) * contrast + vec3(0.5);
	float hi = smoothstep(0.25, 0.85, luma);
	c += shadow_tint.rgb * (1.0 - hi) + highlight_tint.rgb * hi;
	vec2 q = SCREEN_UV - 0.5;
	float v = smoothstep(0.90, 0.28, length(q * vec2(1.0, 0.86)));
	c *= mix(1.0 - vignette, 1.0, v);
	float dither = fract(sin(dot(SCREEN_UV, vec2(12.9898, 78.233))) * 43758.5453);
	c += (dither - 0.5) * 0.005;
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
