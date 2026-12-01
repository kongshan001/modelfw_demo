shader_type spatial;
render_mode unshaded, cull_back;

// P0-1 角色身份调色：保留 KayKit 贴图的细节亮度，把颜色重映射到本项目色板。
// 暗部/中间调/亮部三档 + 1px 概念 rim（normal·view 菲涅尔），
// 不依赖 GL Compatibility 不稳定的方向光；flash 用于受击白闪。

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform vec3 dark_col : source_color = vec3(0.06, 0.08, 0.09);
uniform vec3 mid_col : source_color = vec3(0.17, 0.23, 0.26);
uniform vec3 light_col : source_color = vec3(0.43, 0.52, 0.55);
uniform vec3 rim_col : source_color = vec3(0.31, 0.87, 0.76);
uniform float rim_strength = 0.35;
uniform float emissive = 0.0;
uniform float flash = 0.0;

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 col = mix(dark_col, mid_col, smoothstep(0.08, 0.48, l));
	col = mix(col, light_col, smoothstep(0.52, 0.86, l));
	float ndl = clamp(dot(NORMAL, normalize(vec3(0.35, 0.85, 0.25))), 0.0, 1.0);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.6);
	vec3 rgb = col * (0.76 + 0.30 * ndl) + rim_col * rim * rim_strength + col * emissive;
	rgb = mix(rgb, vec3(1.0, 0.96, 0.88), flash * 0.75);
	ALBEDO = rgb;
}
