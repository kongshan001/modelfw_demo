shader_type canvas_item;
render_mode unshaded;

// Rounded-rect fill with a 3-stop vertical gradient (top -> mid -> bottom).
// Extended from the 2-stop rounded shader used by godot-inventory-ui
// (reuse: same SDF silhouette, border, gloss and sheen model) with an extra
// mid stop so the sampled panel gradient (edge -> light core -> deep edge)
// can be reproduced with one primitive.

uniform vec4 top_color : source_color = vec4(1.0);
uniform vec4 mid_color : source_color = vec4(0.0, 0.0, 0.0, 0.0);
uniform vec4 mid2_color : source_color = vec4(0.0, 0.0, 0.0, 0.0);
uniform vec4 bottom_color : source_color = vec4(1.0);
uniform float mid_pos = 0.5;
uniform float mid2_pos = 0.75;
uniform vec4 border_color : source_color = vec4(0.0);
uniform vec4 gloss_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec2 rect_size = vec2(100.0, 100.0);
uniform float radius = 10.0;
uniform float border_width = 2.0;
uniform float gloss = 0.0;
uniform float sheen = 0.0;

void fragment() {
	vec2 p = UV * rect_size;
	vec2 hs = rect_size * 0.5;
	vec2 q = abs(p - hs) - (hs - vec2(radius));
	float d = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius;
	float aa = 1.0;
	float mask = 1.0 - smoothstep(-aa, aa, d);
	if (mask <= 0.002) {
		discard;
	}
	float t = clamp(UV.y, 0.0, 1.0);
	vec4 base = mix(top_color, bottom_color, t);
	if (mid2_color.a > 0.001) {
		// 4 stops: top (0) -> mid (mid_pos) -> mid2 (mid2_pos) -> bottom (1)
		float m0 = clamp(mid_pos, 0.001, 0.998);
		float m1 = clamp(mid2_pos, m0 + 0.001, 0.999);
		if (t < m0) {
			base = mix(top_color, mid_color, t / m0);
		} else if (t < m1) {
			base = mix(mid_color, mid2_color, (t - m0) / (m1 - m0));
		} else {
			base = mix(mid2_color, bottom_color, (t - m1) / (1.0 - m1));
		}
	} else if (mid_color.a > 0.001) {
		float m0b = clamp(mid_pos, 0.001, 0.999);
		float k = t < m0b ? t / m0b : (t - m0b) / (1.0 - m0b);
		base = mix(top_color, mid_color, smoothstep(0.0, 1.0, k)) * step(t, m0b)
			+ mix(mid_color, bottom_color, smoothstep(0.0, 1.0, k)) * (1.0 - step(t, m0b));
	}
	vec3 fill = base.rgb;
	// soft top gloss
	fill = mix(fill, gloss_color.rgb, gloss * smoothstep(0.55, 0.0, UV.y) * 0.42);
	// diagonal icy sheen
	float diag = clamp((UV.x * 0.65 + (1.0 - UV.y) * 0.35), 0.0, 1.0);
	fill = mix(fill, gloss_color.rgb, sheen * smoothstep(0.2, 0.9, diag) * 0.22);
	// border, drawn inside the silhouette
	float inside_border = smoothstep(-border_width - aa, -border_width + aa, d);
	vec3 col = mix(fill, border_color.rgb, inside_border * step(0.001, border_width));
	// crisp inner highlight just inside the border
	float rim = 1.0 - smoothstep(1.2, 3.2, abs(d + border_width + 1.2));
	col = mix(col, gloss_color.rgb, rim * step(0.001, border_width) * 0.25);
	COLOR = vec4(col, base.a * mask);
}
