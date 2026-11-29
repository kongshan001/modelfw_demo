shader_type canvas_item;
render_mode unshaded, blend_mix;

// 调试热图：蓝色=湿度 0..1，青色=低洼积水 mask，细网格=16px 湿度格。
uniform sampler2D u_wet_tex : filter_nearest, repeat_disable;
uniform sampler2D u_low_tex : filter_linear, repeat_disable;
uniform vec4 u_zone = vec4(0.0, 0.0, 1600.0, 960.0);

void fragment() {
	vec2 world_px = UV * vec2(1600.0, 960.0);
	float wet = texture(u_wet_tex, UV).r;
	float low = texture(u_low_tex, UV).r;
	float in_zone = step(u_zone.x, world_px.x) * step(world_px.x, u_zone.z)
			* step(u_zone.y, world_px.y) * step(world_px.y, u_zone.w);
	wet *= in_zone;
	float shift = (1.0 - wet) * 0.30;
	float pud = smoothstep(0.30 + shift, 0.48 + shift, low) * smoothstep(0.05, 0.30, wet);

	vec3 c = mix(vec3(0.08, 0.16, 0.32), vec3(0.34, 0.72, 0.98), wet);
	float gx = abs(fract(UV.x * 100.0) - 0.5);
	float gy = abs(fract(UV.y * 60.0) - 0.5);
	float line = (1.0 - smoothstep(0.44, 0.5, gx)) + (1.0 - smoothstep(0.44, 0.5, gy));
	c = mix(c, vec3(0.85, 0.94, 1.0), line * 0.10);
	c = mix(c, vec3(0.30, 0.92, 0.88), pud * 0.75);

	float alpha = clamp(wet * 0.25 + pud * 0.14, 0.0, 0.46);
	COLOR = vec4(c, alpha);
}
