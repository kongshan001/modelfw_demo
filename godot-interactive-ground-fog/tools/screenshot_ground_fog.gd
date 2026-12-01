extends SceneTree

# 真实 GPU 截图（1280×720，HUD 由场景自带）：
# 雾前 / 雾后 / 低机位雾中 / 拨开尾流 / 低角度尾流 / 恢复 / 参数面板 / 俯视流场 / 3/4 尾流。
# 用法：godot --path godot-interactive-ground-fog --resolution 1280x720 -s tools/screenshot_ground_fog.gd

const OUT := "res://docs/screenshots"
const SIZE := Vector2i(1280, 720)

var _vp: SubViewport
var _scene
var _cam_rig


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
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
	_cam_rig = _scene.get_camera_rig()

	# 固定起始机位，保证雾前/雾后同机位。
	_scene.set_player_pose(Vector3(0.0, 0.0, 7.0), 0.0)
	_scene.set_camera_mode(0)
	_cam_rig.update(0.0, true)
	await create_timer(2.6).timeout

	_scene.set_view_mode(2)
	await _wait(4)
	await _shot("01_fog_before")

	_scene.set_view_mode(0)
	await _wait(4)
	await _shot("02_fog_after")

	# 低机位：相机在雾层内部。
	_scene.set_camera_mode(2)
	_cam_rig.update(0.0, true)
	await create_timer(0.8).timeout
	await _shot("03_inside_fog")

	# 南北向穿场 → 跟随视角能直接看到身后的拨雾通道。
	_scene.set_camera_mode(0)
	_scene.set_player_pose(Vector3(8.0, 0.0, 13.0), 0.0)
	_cam_rig.update(0.0, true)
	_scene.set_scripted_drive(0.85, 0.0)
	await create_timer(2.6).timeout
	_scene.clear_scripted_drive()
	await create_timer(0.3).timeout
	await _shot("04_wake")

	# 低机位：贴近尾流通道看雾被推开的近景。
	_scene.set_camera_mode(2)
	_cam_rig.update(0.0, true)
	await create_timer(0.3).timeout
	await _shot("08_wake_low")

	# 回到同一跟随机位等待回弹：通道应重新被雾填满。
	_scene.set_camera_mode(0)
	_cam_rig.update(0.0, true)
	await create_timer(0.3).timeout
	await _shot("04b_wake_pose")
	await create_timer(6.0).timeout
	await _shot("05_recovery")

	# 额外：高角度 3/4 展示同一尾流的平面形状。
	_scene.set_camera_mode(1)
	_cam_rig.update(0.0, true)
	await create_timer(0.5).timeout
	await _shot("09_wake_overhead")

	# 参数面板（跟随视角）。
	_scene.set_player_pose(Vector3(3.0, 0.0, 8.0), 0.0)
	_scene.set_camera_mode(0)
	_cam_rig.update(0.0, true)
	_scene.set_quality(1)
	_scene.set_ui_visible(true)
	_scene.set_panel_visible(true)
	await create_timer(1.8).timeout
	await _shot("06_panel")

	# 俯视密度/流速场：看 2.5D 仿真的纹理本身。
	_scene.set_ui_visible(false)
	_scene.set_view_mode(1)
	await _wait(4)
	await _shot("07_flow_field")

	# 垂直俯视：相机模式 3 看场地上的雾层与尾流投影。
	_scene.set_view_mode(0)
	_scene.set_player_pose(Vector3(3.0, 0.0, 8.0), 0.0)
	_scene.set_camera_mode(3)
	_cam_rig.update(0.0, true)
	await create_timer(0.8).timeout
	await _shot("10_topdown")

	print("GROUND_FOG_SHOTS_OK")
	quit(0)


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := _vp.get_texture().get_image()
	var path := "%s/%s.png" % [OUT, name]
	var err := img.save_png(path)
	if err != OK:
		printerr("save failed ", path, " err=", err)
	print("SHOT %s %dx%d" % [name, img.get_width(), img.get_height()])
