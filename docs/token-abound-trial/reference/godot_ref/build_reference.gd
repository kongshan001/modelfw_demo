extends SceneTree
# T-20261216-006 参考帧生成：Godot 4.6 GL Compatibility + game-assets（原创/CC0）摆一个 1280x720「风车小营」静帧。
# 用法：godot --path /tmp/token_trial_ref_godot --resolution 1280x720 -s build_reference.gd
# 末行 TOKEN_TRIAL_REF_OK。

const OUT := "/tmp/token_trial_ref_godot/ref_1280x720.png"
const ASSETS := {
	"windmill": "res://assets/windmill.glb",
	"tree": "res://assets/tree.glb",
	"rock": "res://assets/rock.glb",
	"bush": "res://assets/bush.glb",
}

func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	call_deferred("_run")

func _place(parent: Node, key: String, pos: Vector3, scl: float, rot_y_deg: float) -> Node3D:
	var scn: PackedScene = load(ASSETS[key])
	var inst: Node3D = scn.instantiate()
	inst.position = pos
	inst.scale = Vector3.ONE * scl
	inst.rotation_degrees.y = rot_y_deg
	parent.add_child(inst)
	return inst

func _flat_mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 1.0
	m.metallic = 0.0
	return m

func _run() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_DISABLED
	root.add_child(vp)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("6f8fb0")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8ea6c4")
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.84, 0.68)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	vp.add_child(sun)
	sun.look_at_from_position(Vector3(-5.0, 8.0, 6.0), Vector3.ZERO, Vector3.UP)

	# 地面（草）+ 土路
	var ground := MeshInstance3D.new()
	var gm := PlaneMesh.new()
	gm.size = Vector2(60, 60)
	ground.mesh = gm
	ground.material_override = _flat_mat(Color("5c8a48"))
	vp.add_child(ground)

	var path := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.8, 9.0)
	path.mesh = pm
	path.material_override = _flat_mat(Color("c9a66b"))
	path.position = Vector3(0.6, 0.012, 2.2)
	path.rotation_degrees.y = 12.0
	vp.add_child(path)

	# 资产摆放（均为 game-assets 内原创/CC0 GLB）
	_place(vp, "windmill", Vector3(-2.6, 2.1, 0.0), 4.2, 15.0)
	_place(vp, "tree", Vector3(3.3, 0.0, -1.2), 1.45, -20.0)
	_place(vp, "rock", Vector3(-4.4, 0.0, 1.2), 0.62, 20.0)
	_place(vp, "rock", Vector3(1.5, 0.0, 2.3), 0.36, -35.0)
	_place(vp, "bush", Vector3(1.7, 0.0, 1.2), 1.5, 0.0)
	_place(vp, "bush", Vector3(-1.0, 0.0, 2.4), 0.9, 60.0)

	var cam := Camera3D.new()
	cam.fov = 42.0
	cam.far = 200.0
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0.0, 2.3, 9.5), Vector3(0.0, 1.9, 0.0), Vector3.UP)
	cam.current = true

	for i in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = vp.get_texture().get_image()
	var err: int = img.save_png(OUT)
	if err != OK:
		printerr("REF_SAVE_FAIL err=", err)
		quit(1)
		return
	print("REF_SHOT ", OUT, " ", img.get_width(), "x", img.get_height())
	print("TOKEN_TRIAL_REF_OK")
	quit(0)
