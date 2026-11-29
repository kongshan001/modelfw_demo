extends SceneTree
var sv: SubViewport
func _initialize(): _run.call_deferred()
func _run():
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	sv = SubViewport.new()
	sv.size = Vector2i(800, 600)
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	sv.own_world_3d = true
	root.add_child(sv)
	var world := Node3D.new()
	sv.add_child(world)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 4.5, 16)
	cam.look_at_from_position(Vector3(0, 4.5, 16), Vector3(0, 3.0, 0), Vector3.UP)
	world.add_child(cam)
	cam.current = true
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.02, 0.03, 0.04)
	env.environment = e
	world.add_child(env)
	var view = load("res://scripts/swarm_battle_view_3d.gd").new()
	root.add_child(view)
	await process_frame
	var mesh: ArrayMesh = view._build_arch_mesh(1)
	# 1) StandardMaterial3D vertex color
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color.WHITE
	sm.vertex_color_use_as_albedo = true
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = sm
	world.add_child(mi)
	for i in 5: await process_frame
	await RenderingServer.frame_post_draw
	sv.get_texture().get_image().save_png("/tmp/vc_standard.png")
	# 2) custom shader COLOR -> varying -> ALBEDO, MultiMesh 1 instance
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D(Basis(), Vector3(0, 0, 0)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded;
varying float v_part;
void vertex() { v_part = UV.x; }
void fragment() {
	float p = floor(v_part + 0.5);
	vec3 c = vec3(0.9, 0.94, 0.98);
	if (p > 0.5 && p < 1.5) { c = vec3(0.42, 0.47, 0.52); }
	else if (p > 1.5 && p < 2.5) { c = vec3(1.0, 0.85, 0.4); }
	else if (p > 2.5) { c = vec3(0.5, 0.8, 1.0); }
	ALBEDO = c;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mmi.material_override = mat
	mi.visible = false
	world.add_child(mmi)
	for i in 5: await process_frame
	await RenderingServer.frame_post_draw
	sv.get_texture().get_image().save_png("/tmp/vc_multimesh.png")
	print("VC_PROBE_OK")
	quit(0)
