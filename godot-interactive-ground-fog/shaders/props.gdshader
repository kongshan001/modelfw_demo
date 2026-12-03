shader_type spatial;
render_mode unshaded, cull_back;

// 原创物体材质：GL Compatibility 下本机直接光贡献≈0，改用材质内假光。
// 顶部/朝向太阳的面亮、背光面暗，兼作低模体积提示；ambient 0.70 + NdotL×0.30
// 对应 docs/art-review/扰动版终审与重构brief.md P0-1（影内 −8…−15 L* 由接触影负责）。

uniform vec4 base_color : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform float ambient : hint_range(0.0, 1.0) = 0.70;
uniform float sun_gain : hint_range(0.0, 0.60) = 0.30;
uniform vec3 sun_dir = vec3(-0.42, 0.42, 0.80);

void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float ndl = max(dot(n, normalize(sun_dir)), 0.0);
	ALBEDO = base_color.rgb * (ambient + sun_gain * ndl);
}
