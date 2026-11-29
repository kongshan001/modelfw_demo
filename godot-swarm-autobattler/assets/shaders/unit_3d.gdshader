shader_type spatial;
render_mode cull_disabled, unshaded;

// T-20261126-033: instanced low-poly unit shader for MultiMeshInstance3D.
// Per instance (INSTANCE_CUSTOM, vertex stage only on GL Compatibility):
//   x = idle phase 0..1, y = hit flash 0..1, z = attack progress 0..1,
//   w = code: bit0 team, bit1 gold elite, bits2+ card tier.
// Team / gold colour comes from uniforms, so no per-instance colour buffer is
// needed (16 floats per unit instead of 20).

uniform vec3 ally_color : source_color = vec3(0.216, 0.878, 0.780);
uniform vec3 enemy_color : source_color = vec3(1.000, 0.384, 0.282);
uniform vec3 gold_color : source_color = vec3(0.941, 0.706, 0.353);
uniform vec3 fog_color : source_color = vec3(0.012, 0.030, 0.050);
uniform float fog_start = 820.0;
uniform float fog_end = 1650.0;
uniform float hover = 0.0;
uniform float sway_amount = 1.0;

varying float v_part;
varying vec4 v_custom;

void vertex() {
	v_part = UV.x;
	v_custom = INSTANCE_CUSTOM;
	float phase = v_custom.x;
	float atk = clamp(v_custom.z, 0.0, 1.0);
	float t = TIME;
	float bob = sin(t * 2.6 + phase * 6.28318) * 0.16;
	float sway = sin(t * 3.1 + phase * 12.566) * 0.09
		* smoothstep(1.5, 7.0, VERTEX.y) * sway_amount;
	float lunge = sin(atk * 3.14159) * 0.85;
	// Flyers/core use the hover uniform; melee units keep their feet on the deck.
	VERTEX.y += bob + hover;
	VERTEX.x += lunge + sway;
}

void fragment() {
	float code = v_custom.w;
	float team = mod(code, 2.0);
	float gold = mod(floor(code * 0.5), 2.0);
	vec3 team_col = mix(ally_color, enemy_color, team);
	float part = floor(v_part + 0.5);
	vec3 shell_col = mix(vec3(0.68, 0.74, 0.78), team_col, 0.90);
	vec3 dark_col = mix(vec3(0.26, 0.31, 0.35), team_col, 0.58);
	vec3 edge_col = mix(vec3(0.90, 0.94, 1.0), team_col, 0.50);
	vec3 accent_col = mix(vec3(0.95, 0.55, 0.16), team_col, 0.12);
	vec3 base = shell_col;
	float accent = 0.0;
	if (part > 0.5 && part < 1.5) {
		base = dark_col;
	} else if (part > 1.5 && part < 2.5) {
		base = accent_col;
		accent = 1.0;
	} else if (part > 2.5) {
		base = edge_col;
	}
	base = mix(base, gold_color, gold * 0.20);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	// Fake two-directional shading (no per-pixel light loop): key from above /
	// front-right in view space, fill from the left. 3000 units at 1080p is
	// fill-rate bound on Intel HD 6000, so this replaces real lights.
	float ndl = clamp(dot(NORMAL, normalize(vec3(0.35, 0.82, 0.45))), 0.0, 1.0);
	float ndl2 = clamp(dot(NORMAL, normalize(vec3(-0.45, 0.20, 0.70))), 0.0, 1.0);
	float shade = 0.30 + 0.36 * ndl + 0.10 * ndl2;
	vec3 col = base * shade;
	col += base * 0.14;
	col += accent_col * accent * 0.30;
	col += mix(team_col, vec3(1.0), 0.30) * rim * (0.16 + 0.14 * gold);
	col += vec3(1.0, 0.95, 0.85) * clamp(v_custom.y, 0.0, 1.0) * 1.10;
	col += gold_color * gold * rim * 0.35;
	float fog = smoothstep(fog_start, fog_end, length(VERTEX));
	ALBEDO = mix(col, fog_color, fog);
}
