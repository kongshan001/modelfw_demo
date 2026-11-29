shader_type canvas_item;
render_mode blend_mix;

// Routed by gamedev-router -> godot-shaders + shader-programming.
// Technique: two scrolling Voronoi F1/F2 edge fields, multiplied for thin caustic webs.

uniform vec4 deep_color : source_color = vec4(0.02, 0.08, 0.12, 1.0);
uniform vec4 water_color : source_color = vec4(0.06, 0.32, 0.38, 1.0);
uniform vec4 caustic_color : source_color = vec4(0.70, 0.95, 0.85, 1.0);
uniform float speed : hint_range(0.0, 3.0) = 1.0;
uniform float scale : hint_range(1.0, 30.0) = 8.0;
uniform float intensity : hint_range(0.0, 3.0) = 1.1;

vec2 hash22(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453123);
}

vec2 voronoi_f1_f2(vec2 p) {
	vec2 n = floor(p);
	vec2 f = fract(p);
	float f1 = 8.0;
	float f2 = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = hash22(n + g);
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < f1) {
				f2 = f1;
				f1 = d;
			} else if (d < f2) {
				f2 = d;
			}
		}
	}
	return vec2(sqrt(f1), sqrt(f2));
}

void fragment() {
	vec2 p = UV * scale;
	float t = TIME * speed;
	vec2 a = voronoi_f1_f2(p + vec2(t * 0.23, t * 0.17));
	vec2 b = voronoi_f1_f2(p * 1.73 - vec2(t * 0.19, t * 0.13));

	// F2 - F1 is the Voronoi cell border; smoothstep makes a soft lit ridge.
	float caustic_a = 1.0 - smoothstep(0.0, 0.22, a.y - a.x);
	float caustic_b = 1.0 - smoothstep(0.0, 0.16, b.y - b.x);
	float caustic = pow(caustic_a * caustic_b, 1.6);

	float depth = 0.5 + 0.5 * sin(UV.y * 6.2831 + t * 0.5);
	vec3 water = mix(deep_color.rgb, water_color.rgb, depth * 0.7);
	water += caustic_color.rgb * caustic * intensity;
	COLOR = vec4(water, 1.0);
}
