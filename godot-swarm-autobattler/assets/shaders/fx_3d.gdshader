shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

// Instanced 3D VFX: particles (octahedron) and rings (flat annulus).
// INSTANCE_CUSTOM carries RGBA (vertex stage) because the GL Compatibility
// spatial fragment stage does not expose INSTANCE_CUSTOM directly.

varying vec4 v_custom;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
}

void fragment() {
	ALBEDO = v_custom.rgb;
	ALPHA = v_custom.a;
}
