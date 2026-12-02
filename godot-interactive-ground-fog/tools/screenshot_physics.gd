extends SceneTree

# 物理交互升级的同机位 before/after 截图（1280×720，真实 GPU，HUD 关闭）：
# 8 个固定机位/姿态：3/4 开敞、垂直俯视、低机位、3/4 尾流、俯视尾流、低机位尾流、
# 俯视密度场、6s 回填。同脚本同固定步长运行，before/after 可直接并排。
# 用法：
#   FOG_SHOT_DIR=res://docs/screenshots_physics_before godot --path . --resolution 1280x720 -s tools/screenshot_physics.gd
#   FOG_SHOT_DIR=res://docs/screenshots_physics_after  godot --path . --resolution 1280x720 -s tools/screenshot_physics.gd

const SIZE := Vector2i(1280, 720)
const FIXED_DT := 1.0 / 60.0
const DRIVE_FRAMES := 190

var _out := "res://docs/screenshots_physics_after"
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

	# 1–3：静止开敞区（无尾流），同机位的 3/4 / 俯视 / 低机位。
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

	# 4–6：从西向东直线全速穿过场坪，停车后同机位拍尾流。
	_scene.reset_fog()
	_scene.set_player_pose(Vector3(-16.0, 0.0, 2.0), -PI * 0.5)
	_scene.set_camera_mode(0)
	_cam_rig.update(0.0, true)
	await _frames(20)
	_scene.set_scripted_drive(1.0, 0.0)
	await _frames(DRIVE_FRAMES)
	_scene.clear_scripted_drive()
	await _frames(14)
	_scene.set_camera_mode(1)
	_cam_rig.update(0.0, true)
	await _frames(10)
	await _shot("04_wake_34")
	_scene.set_camera_mode(3)
	_cam_rig.update(0.0, true)
	await _frames(10)
	await _shot("05_wake_topdown")
	_scene.set_camera_mode(2)
	_cam_rig.update(0.0, true)
	await _frames(10)
	await _shot("06_wake_low")

	# 7：俯视调试视图：密度 / 速度 / 涡量 / 物理叠加。
	_scene.set_camera_mode(3)
	_cam_rig.update(0.0, true)
	_scene.set_view_mode(1)
	await _frames(8)
	await _shot("07_flow_density")
	_scene.set_view_mode(4)
	await _frames(6)
	await _shot("07b_velocity")
	_scene.set_view_mode(5)
	await _frames(6)
	await _shot("07c_vorticity")
	_scene.set_view_mode(6)
	await _frames(6)
	await _shot("07d_physics_overlay")
	_scene.set_view_mode(0)

	# 8：同一 3/4 机位等待 6s，检查平滑回填。
	_scene.set_camera_mode(1)
	_cam_rig.update(0.0, true)
	await _frames(360)
	await _shot("08_recovery_34")

	# 9：参数台（13 个滑杆布局检查）。
	_scene.set_quality(1)
	_scene.set_player_pose(Vector3(3.0, 0.0, 8.0), 0.0)
	_scene.set_camera_mode(1)
	_cam_rig.update(0.0, true)
	_scene.set_ui_visible(true)
	_scene.set_panel_visible(true)
	await _frames(30)
	await _shot("09_panel")

	print("GROUND_FOG_PHYSICS_SHOTS_OK dir=%s" % _out)
	quit(0)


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
