shader_type canvas_item;
render_mode unshaded;

// 地面湿滑/积水合成：albedo × 空间湿度贴图 × 低洼积水 mask。
// 湿度贴图 RGBA8 100×60（16px/格），低洼 mask 400×240；灯光倒影来自 4 盏路灯。

uniform sampler2D u_wet_tex : filter_nearest, repeat_disable;
uniform sampler2D u_low_tex : filter_linear, repeat_disable;
uniform vec2 u_world_size = vec2(1600.0, 960.0);
uniform float u_time = 0.0;
uniform float u_rain = 0.0;
uniform vec4 u_lamp_a = vec4(0.0);
uniform vec4 u_lamp_b = vec4(0.0);
uniform vec4 u_lamp_c = vec4(0.0);
uniform vec4 u_lamp_d = vec4(0.0);
uniform vec4 u_zone = vec4(0.0, 0.0, 1600.0, 960.0);

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash12(i);
	float b = hash12(i + vec2(1.0, 0.0));
	float c = hash12(i + vec2(0.0, 1.0));
	float d = hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float lamp_spec(vec2 wp, vec4 lamp) {
	if (lamp.z < 0.5) {
		return 0.0;
	}
	vec2 d = wp - lamp.xy;
	float x = exp(-pow(d.x / 22.0, 2.0));
	float y = exp(-abs(d.y) / 58.0);
	return x * y * lamp.w;
}

float lamp_reflect(vec2 wp, vec4 lamp) {
	if (lamp.z < 0.5) {
		return 0.0;
	}
	vec2 d = wp - lamp.xy;
	float x = exp(-pow(d.x / 30.0, 2.0));
	float y = exp(-max(d.y, 0.0) / 92.0) * smoothstep(-6.0, 8.0, d.y);
	float shimmer = 0.72 + 0.28 * sin(d.y * 0.32 + u_time * 4.2 + d.x * 0.11);
	return x * y * shimmer * lamp.w;
}

// 积水里的像素扩散环：每个 20px 网格里按 hash 决定是否有一圈。
float puddle_rings(vec2 world_px) {
	vec2 w = world_px / 20.0;
	vec2 cell = floor(w);
	vec2 f = (fract(w) - 0.5) * 20.0;
	float h = hash12(cell + 7.1);
	if (h > 0.46) {
		return 0.0;
	}
	float phase = fract(u_time * 0.9 + h * 13.0);
	float r = 2.0 + phase * 15.0;
	float ring = smoothstep(1.5, 0.0, abs(length(f) - r));
	ring *= (1.0 - phase) * smoothstep(0.03, 0.25, u_rain);
	return ring;
}

void fragment() {
	vec2 world_px = UV * u_world_size;
	vec4 albedo = texture(TEXTURE, UV);
	float wet = texture(u_wet_tex, UV).r;
	float low = texture(u_low_tex, UV).r;
	// 只显示当前雨区内的湿滑/积水：全景调试时黄色框外保持干燥。
	float in_zone = step(u_zone.x, world_px.x) * step(world_px.x, u_zone.z)
			* step(u_zone.y, world_px.y) * step(world_px.y, u_zone.w);
	wet *= in_zone;

	float lum = dot(albedo.rgb, vec3(0.299, 0.587, 0.114));
	vec3 saturated = mix(vec3(lum), albedo.rgb, 1.0 + 0.46 * wet);
	vec3 wet_rgb = saturated * mix(1.0, 0.56, wet);

	// 湿石板的冷色微高光 + 路灯镜面 + 湿面暖色竖倒影
	float n = value_noise(world_px / 7.0 + vec2(0.0, u_time * 0.22));
	wet_rgb += vec3(0.030, 0.045, 0.058) * wet * smoothstep(0.54, 0.94, n);
	float spec = lamp_spec(world_px, u_lamp_a) + lamp_spec(world_px, u_lamp_b)
			+ lamp_spec(world_px, u_lamp_c) + lamp_spec(world_px, u_lamp_d);
	wet_rgb += vec3(1.0, 0.72, 0.38) * spec * wet * 0.30;
	float refl = lamp_reflect(world_px, u_lamp_a) + lamp_reflect(world_px, u_lamp_b)
			+ lamp_reflect(world_px, u_lamp_c) + lamp_reflect(world_px, u_lamp_d);
	wet_rgb += vec3(1.0, 0.74, 0.42) * refl * wet * 0.16;
	// 一点点湿石反光斑
	float glint = smoothstep(0.985, 1.0, hash12(floor(world_px / 3.0) + floor(u_time * 2.0)));
	wet_rgb += vec3(0.30, 0.38, 0.44) * glint * wet * 0.35;

	vec3 rgb = mix(albedo.rgb, wet_rgb, wet);

	// 低洼积水：干燥时门槛抬高 + 淡出，浅洼先干，深洼最后消失。
	float shift = (1.0 - wet) * 0.30;
	float gate_lo = 0.30 + shift;
	float gate_hi = 0.48 + shift;
	float fill = smoothstep(0.05, 0.30, wet);
	float puddle = smoothstep(gate_lo, gate_hi, low) * fill;
	float rim = smoothstep(gate_lo - 0.07, gate_lo, low)
			* (1.0 - smoothstep(gate_lo, gate_lo + 0.04, low)) * fill;
	if (puddle > 0.001) {
		vec3 water = mix(vec3(0.205, 0.275, 0.335), vec3(0.46, 0.58, 0.64),
				0.46 + 0.24 * n);
		water += vec3(1.0, 0.74, 0.42) * refl * 0.90;
		water += vec3(0.06, 0.09, 0.10) * smoothstep(0.35, 0.9, n);
		float ring = puddle_rings(world_px);
		water += vec3(0.48, 0.78, 0.82) * ring * 0.46;
		// 水边高光
		water += vec3(0.24, 0.34, 0.38) * smoothstep(gate_hi, gate_lo, low) * 0.28;
		rgb = mix(rgb, water, puddle * 0.86);
	}
	// 积水外围湿泥/湿边压暗
	rgb = mix(rgb, rgb * 0.62, rim * 0.55);

	COLOR = vec4(rgb, 1.0);
}
