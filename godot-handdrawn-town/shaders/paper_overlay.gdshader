shader_type canvas_item;
render_mode unshaded;

// 全屏纸感后处理：细颗粒 + 纤维 + 暖纸色调 + 奶油色暗角。
// 只在屏幕空间加纹理，不改几何亮度结构。

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float grain = 0.045;
uniform float fibre = 0.035;
uniform float warm = 0.35;
uniform float vignette = 0.20;
uniform float fade = 1.0;

#include "res://shaders/paper_noise.gdshaderinc"

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 c = texture(screen_tex, uv).rgb;

	float g = hash12(floor(uv * vec2(1920.0, 1080.0)));
	float f = vnoise(uv * vec2(430.0, 260.0));
	c *= 1.0 + (g - 0.5) * grain + (f - 0.5) * fibre;

	// 暖纸洗色（很轻），再轻微提对比。
	c = mix(c, c * vec3(1.0, 0.972, 0.918), warm);
	c = (c - 0.5) * 1.025 + 0.5;

	// 奶油色暗角，不用黑色，保持纸面透气。
	float d = distance(uv, vec2(0.5, 0.48));
	c = mix(c, vec3(0.952, 0.918, 0.850), smoothstep(0.40, 0.93, d) * vignette);

	c *= fade;
	COLOR = vec4(c, 1.0);
}
