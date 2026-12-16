// 巨神体表峡谷地形：苔藓路（平）+ 峡谷岩（陡坡）按法线混合，色块/贴图可切。
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

#include "res://shaders/lighting.gdshaderinc"

uniform sampler2D tex_moss : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_rock : source_color, filter_linear_mipmap, repeat_enable;
uniform float use_texture = 1.0;
uniform float uv_scale = 0.17;
uniform float rock_uv_scale = 0.09;
uniform vec4 moss_flat : source_color = vec4(0.16, 0.24, 0.16, 1.0);
uniform vec4 rock_flat : source_color = vec4(0.20, 0.25, 0.32, 1.0);
uniform vec4 moss_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 rock_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 skin_tint : source_color = vec4(1.12, 0.90, 1.10, 1.0);
uniform float moss_gain = 1.75;
uniform float rock_gain = 1.95;

varying vec3 v_world;
varying vec3 v_nrm;
varying vec4 v_col;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_col = COLOR;
}

void fragment() {
	vec3 n = normalize(v_nrm);
	float slope = 1.0 - clamp(n.y, 0.0, 1.0);
	float rockw = smoothstep(0.10, 0.40, slope);
	// 高层（巨神脊背/表皮）带一点冷紫肤色
	float high = smoothstep(2.6, 6.5, v_world.y - 0.0);
	vec2 uv = v_world.xz * uv_scale;
	vec2 uv2 = vec2(v_world.x + v_world.y * 0.6, v_world.z + v_world.y * 0.4) * rock_uv_scale;
	vec3 base;
	if (use_texture > 0.5) {
		vec3 moss = texture(tex_moss, uv).rgb * moss_tint.rgb * moss_gain;
		vec3 rock = texture(tex_rock, uv2).rgb * rock_tint.rgb * rock_gain;
		base = mix(moss, rock, rockw);
	} else {
		base = mix(moss_flat.rgb, rock_flat.rgb, rockw);
	}
	base *= v_col.rgb;
	base = mix(base, base * skin_tint.rgb, high);
	vec3 col = titan_shade(base, n, v_world, v_col.a, 0.0, CAMERA_POSITION_WORLD);
	ALBEDO = col;
}
