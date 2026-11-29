extends SceneTree

## T-20261126-033 probe (not game code): verifies the three engine features the
## 3D battle view depends on, under Godot 4.6 GL Compatibility on real GPU:
## 1) MultiMesh TRANSFORM_3D buffer float layout (12 transform + 4 custom)
## 2) nested SubViewport -> TextureRect 3D rendering
## 3) per-instance INSTANCE_CUSTOM in a spatial shader (team tint/flash path)
## Run: godot --path godot-swarm-autobattler -s tools/probe_3d.gd
## Output: /tmp/probe_3d.png + PROBE_3D_OK

const SHADER := """
shader_type spatial;
render_mode unshaded;
varying vec4 v_custom;
varying vec4 v_color;
void vertex() {
	v_custom = INSTANCE_CUSTOM;
	v_color = COLOR;
}
void fragment() {
	float t = step(0.5, v_custom.x);
	ALBEDO = mix(vec3(0.0, 1.0, 0.7), vec3(1.0, 0.25, 0.15), t);
	EMISSION = ALBEDO * (0.25 + v_custom.y);
}
"""

var outer: SubViewport
var inner: SubViewport


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	print("PROBE adapter=", RenderingServer.get_video_adapter_name(),
		" renderer=", RenderingServer.get_video_adapter_api_version())

	# 1) buffer layout
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = false
	var box := BoxMesh.new()
	box.size = Vector3(0.4, 0.4, 0.4)
	mm.mesh = box
	mm.instance_count = 2
	var buf := PackedFloat32Array()
	buf.resize(2 * 16)
	# identity, origin (0, 0, 0), custom (0, 0.1, 0, 0)
	buf[0] = 1.0; buf[1] = 0.0; buf[2] = 0.0; buf[3] = 0.0
	buf[4] = 0.0; buf[5] = 1.0; buf[6] = 0.0; buf[7] = 0.0
	buf[8] = 0.0; buf[9] = 0.0; buf[10] = 1.0; buf[11] = 0.0
	buf[12] = 0.0; buf[13] = 0.1; buf[14] = 0.0; buf[15] = 0.0
	# translated (+1.2, 0.2, 0), custom (1, 0.6, 0, 0)
	var o := 16
	buf[o + 0] = 1.0; buf[o + 1] = 0.0; buf[o + 2] = 0.0; buf[o + 3] = 1.2
	buf[o + 4] = 0.0; buf[o + 5] = 1.0; buf[o + 6] = 0.0; buf[o + 7] = 0.2
	buf[o + 8] = 0.0; buf[o + 9] = 0.0; buf[o + 10] = 1.0; buf[o + 11] = 0.0
	buf[o + 12] = 1.0; buf[o + 13] = 0.6; buf[o + 14] = 0.0; buf[o + 15] = 0.0
	mm.buffer = buf
	var t0 := mm.get_instance_transform(0)
	var t1 := mm.get_instance_transform(1)
	print("PROBE_MM0=", t0)
	print("PROBE_MM1=", t1)
	print("PROBE_MM_CUSTOM0=", mm.get_instance_custom_data(0), " CUSTOM1=", mm.get_instance_custom_data(1))
	var layout_ok := t0.origin.is_equal_approx(Vector3.ZERO) and t1.origin.is_equal_approx(Vector3(1.2, 0.2, 0)) \
		and t0.basis.is_equal_approx(Basis.IDENTITY)

	# 2) nested SubViewport 3D rendering + 3) INSTANCE_CUSTOM in spatial shader
	outer = SubViewport.new()
	outer.size = Vector2i(640, 360)
	outer.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	outer.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	root.add_child(outer)
	var holder := Control.new()
	holder.size = Vector2(640, 360)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer.add_child(holder)
	inner = SubViewport.new()
	inner.size = Vector2i(640, 360)
	inner.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	inner.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	inner.own_world_3d = true
	holder.add_child(inner)
	var tr := TextureRect.new()
	tr.texture = inner.get_texture()
	tr.size = Vector2(640, 360)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	holder.add_child(tr)
	var world := Node3D.new()
	inner.add_child(world)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 0, 3.2)
	cam.fov = 50
	world.add_child(cam)
	cam.current = true
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SHADER
	mat.shader = sh
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.position = Vector3(0, 0, 0)
	world.add_child(mmi)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.01, 0.02, 0.03)
	env.environment = e
	world.add_child(env)
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = outer.get_texture().get_image()
	var center := Color(0, 0, 0)
	var left := Color(0, 0, 0)
	var right := Color(0, 0, 0)
	if img != null and not img.is_empty():
		img.save_png("/tmp/probe_3d.png")
		center = img.get_pixel(320, 180)
		left = img.get_pixel(320, 180)
		right = img.get_pixel(465, 160)
	print("PROBE_PIXELS left=", left, " center=", center, " right=", right)
	print("PROBE_IMAGE=/tmp/probe_3d.png")
	var nested_ok := left.g > left.r and right.r > right.g
	print("PROBE_LAYOUT_OK=", layout_ok, " NESTED_CUSTOM_OK=", nested_ok)
	if layout_ok and nested_ok:
		print("PROBE_3D_OK")
		quit(0)
	else:
		printerr("PROBE_3D_FAILED")
		quit(1)
