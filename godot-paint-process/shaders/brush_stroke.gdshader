shader_type canvas_item;
render_mode unshaded;

// Brush-ribbon shader for Paint Process Lab (original).
// UV.x = across the stroke (0..1); UV.y = arc length (positive for wet strokes,
// negative for broad fill strokes so fills stay opaque with only a thin feathered rim).
// Adds feathered edges, bristle streaks and dry-brush break-up so plain triangle
// strips read as painted strokes. Vertex COLOR carries the paint colour.

void fragment() {
	float across = UV.x;
	float along = abs(UV.y);
	bool is_fill = UV.y < 0.0;
	float d = abs(across - 0.5) * 2.0;                       // 0 centre, 1 edge

	float edge_soft = is_fill ? 0.80 : 0.58;
	float edge_amt = is_fill ? 0.55 : 0.86;
	float edge = 1.0 - smoothstep(edge_soft, 1.0, d) * edge_amt;

	float lane = floor(across * 7.0) + 1.0;
	float streak = fract(sin(lane * 12.9898 + 4.1414) * 43758.5453);
	float grain_amp = is_fill ? 0.035 : 0.18;
	float grain = 1.0 - grain_amp * (0.5 + 0.5 * sin(along * 0.105 + streak * 26.0));

	float n = fract(sin(floor(across * 15.0) * 7.31 + floor(along * 0.17) * 13.17) * 43758.5453);
	float dry_amt = is_fill ? 0.02 : 0.12;
	float dry = mix(1.0, step(0.20, n), dry_amt + (is_fill ? 0.03 : 0.26) * d);

	COLOR.a *= edge * grain * dry;
}
