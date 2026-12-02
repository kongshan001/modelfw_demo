extends SceneTree

# 分层与更强驱散的同机位 before/after 截图（T-20261202-002，1280×720，真实 GPU，HUD 关闭）：
# 01–03 静止开敞（3/4 / 俯视 / 低机位）；04–06 三档速度俯视（2 / 5 / 7 m/s，行驶中拍摄）；
# 07–08 5 m/s 的 3/4 / 低机位；09 俯视密度场；10 分层调试（仅分层构建可用）；
# 11 停车 6s 回填 3/4；12 参数台。同脚本同固定步长运行，before/after 可直接并排。
# 用法：
#   FOG_SHOT_DIR=res://docs/screenshots_layers_before godot --path . --resolution 1280x720 -s tools/screenshot_layers.gd
#   FOG_SHOT_DIR=res://docs/screenshots_layers_after  godot --path . --resolution 1280x720 -s tools/screenshot_layers.gd

const SIZE := Vector2i(1280, 720)
const FIXED_DT := 1.0 / 60.0
const DRIVE_FRAMES := 200

var _out := "res://docs/screenshots_layers_after"
var _vp: SubViewport
var _scene
var _cam_rig


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var env := OS.get_environment("FOG_SHOT_DIR")
	if env != "":
		_out = env
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.msaa_2d = Viewport.MSAA_DISABLED
	root.add_child(_vp)
	_scene = load("res://scenes/main.tscn").instantiate()
	_vp.add_child(_scene)
	await process_frame
	await create_timer(1.0).timeout
	_scene.set_quality(2)
	_scene.set_auto_demo(false)
	_scene.set_ui_visible(false)
	_scene.set_fixed_step(FIXED_DT)
	_cam_rig = _scene.get_camera_rig()

	# 01–03：静止开敞区，同机位 3/4 / 俯视 / 低机位。
	_scene.reset_fog()
	_scene.set_player_pose(Vector3(0.0, 0.0, 7.0), 0.0)
	_scene.set_camera_mode(1)
	_cam_rig.update(0.0, true)
	await _frames(120)
	await _shot("01_open_34")
	_scene.set_camera_mode(3)
	_cam_rig.update(0.0, true)
	await _frames(20)
	await _shot("02_open_topdown")
	_scene.set_camera_mode(2)
	_cam_rig.update(0.0, true)
	await _frames(20)
	await _shot("03_open_low")

	# 04–06：三档速度俯视（行驶中拍摄，车下核心与尾流同时可见）。
	# 玩家最高 7 m/s；油门 0.30/0.72/1.0 对应约 2.1/5.0/7.0 m/s。
	var speeds := [
		{"throttle": 0.30, "label": "04_wake2_topdown"},
		{"throttle": 0.72, "label": "05_wake5_topdown"},
		{"throttle": 1.00, "label": "06_wake7_topdown"},
	]
	for pair in speeds:
		await _drive_shot(float(pair["throttle"]), 3, String(pair["label"]))

	# 07–09：5 m/s 的 3/4、低机位与俯视密度场。
	_scene.reset_fog()
	_scene.set_player_pose(Vector3(-16.0, 0.0, 2.0), -PI * 0.5)
	_scene.set_camera_mode(1)
	_cam_rig.update(0.0, true)
	await _frames(10)
	_scene.set_scripted_drive(0.72, 0.0)
	await _frames(DRIVE_FRAMES)
	await _shot("07_wake5_34")
	_scene.set_camera_mode(2)
	_cam_rig.update(0.0, true)
	await _frames(20)
	await _shot("08_wake5_low")
	_scene.set_camera_mode(3)
	_cam_rig.update(0.0, true)
	_scene.set_view_mode(1)
	await _frames(12)
	await _shot("09_flow_density")
	_scene.set_view_mode(0)

	# 10：分层调试（仅分层构建有 u_layer_tex；旧构建跳过）。
	var vol_shader: Shader = _scene.fog_material.shader
	if vol_shader != null and vol_shader.code.contains("u_layer_tex"):
		_scene.set_view_mode(7)
		await _frames(10)
		await _shot("10_layers_topdown")
		_scene.set_view_mode(0)
	_scene.clear_scripted_drive()

	# 11：停车 6s 后的 3/4 回填。
	_scene.set_camera_mode(1)
	_cam_rig.update(0.0, true)
	await _frames(360)
	await _shot("11_recovery_34")

	# 12：参数台。
	_scene.set_quality(1)
	_scene.set_player_pose(Vector3(3.0, 0.0, 8.0), 0.0)
	_scene.set_camera_mode(1)
	_cam_rig.update(0.0, true)
	_scene.set_ui_visible(true)
	_scene.set_panel_visible(true)
	await _frames(30)
	await _shot("12_panel")

	print("GROUND_FOG_LAYERS_SHOTS_OK dir=%s" % _out)
	quit(0)


func _drive_shot(throttle: float, camera_mode: int, shot_name: String) -> void:
	_scene.reset_fog()
	_scene.set_player_pose(Vector3(-16.0, 0.0, 2.0), -PI * 0.5)
	_scene.set_camera_mode(camera_mode)
	_cam_rig.update(0.0, true)
	await _frames(10)
	_scene.set_scripted_drive(throttle, 0.0)
	await _frames(DRIVE_FRAMES)
	await _shot(shot_name)
	_scene.clear_scripted_drive()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := _vp.get_texture().get_image()
	var path := "%s/%s.png" % [_out, shot_name]
	var err := img.save_png(path)
	if err != OK:
		printerr("save failed ", path, " err=", err)
	print("SHOT %s %dx%d" % [shot_name, img.get_width(), img.get_height()])
