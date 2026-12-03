extends SceneTree

# S 档「明度证明」美术底座 before/after 同机位截图（T-20261203-001，1280×720，真实 GPU，HUD 关闭）。
# 输出：
#   01_34_open / 02_topdown_open / 03_34_props / 04_topdown_props   成片（当前默认雾参数）
#   05_scene_34_open / 06_scene_topdown_open / 07_scene_34_props /
#   08_scene_topdown_props                                          仅场景（view 2，量地面/物体明度）
#   09_previewS_34_open / 10_previewS_topdown_open /
#   11_previewS_topdown_props                                       雾参数预览（runtime 覆盖，不入默认）：
#                                                                   density/extinction 0.60、雾色 #AEB9B7/#BCC6C4、
#                                                                   sun_strength 0.15；正式参数由 engineer 任务落地。
# 用法：
#   FOG_SHOT_DIR=res://docs/rework-S/art/before godot --path . --resolution 1280x720 -s tools/screenshot_rework_s.gd
#   FOG_SHOT_DIR=res://docs/rework-S/art/after  godot --path . --resolution 1280x720 -s tools/screenshot_rework_s.gd

const SIZE := Vector2i(1280, 720)
const FIXED_DT := 1.0 / 60.0

var _out := "res://docs/rework-S/art/after"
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

	_scene.reset_fog()
	await _frames(150)

	# 01–02：默认成片，开敞区 3/4 + 俯视。
	await _pose_shot(Vector3(0.0, 0.0, 7.0), 0.0, 1, "01_34_open")
	await _pose_shot(Vector3(0.0, 0.0, 8.0), 0.0, 3, "02_topdown_open")
	# 03–04：道具区（货箱/树/围栏），3/4 + 俯视。
	await _pose_shot(Vector3(-12.0, 0.0, 13.0), PI * 0.5, 1, "03_34_props")
	await _pose_shot(Vector3(-10.0, 0.0, 14.0), 0.0, 3, "04_topdown_props")

	# 05–08：仅场景（view 2），用于地面/物体明度测量（无雾）。
	_scene.set_view_mode(2)
	await _pose_shot(Vector3(0.0, 0.0, 7.0), 0.0, 1, "05_scene_34_open")
	await _pose_shot(Vector3(0.0, 0.0, 8.0), 0.0, 3, "06_scene_topdown_open")
	await _pose_shot(Vector3(-12.0, 0.0, 13.0), PI * 0.5, 1, "07_scene_34_props")
	await _pose_shot(Vector3(-10.0, 0.0, 14.0), 0.0, 3, "08_scene_topdown_props")
	# 12：东侧货箱组俯视（量货箱接触影；周圈为开阔地面）。
	await _pose_shot(Vector3(10.0, 0.0, 10.0), 0.0, 3, "12_scene_topdown_crates")
	_scene.set_view_mode(0)

	# 09–11：S 档雾参数预览（runtime 覆盖；不写回默认参数）。
	_scene.set_param("density", 0.60)
	_scene.set_param("extinction", 0.60)
	_scene.set_fog_color(Color(0.70, 0.745, 0.735))
	var fm = _scene.fog_material
	fm.set_shader_parameter("u_color_low", Color(0.682, 0.725, 0.718))   # #AEB9B7
	fm.set_shader_parameter("u_color_high", Color(0.737, 0.776, 0.769))  # #BCC6C4
	fm.set_shader_parameter("u_sun_strength", 0.15)
	await _pose_shot(Vector3(0.0, 0.0, 7.0), 0.0, 1, "09_previewS_34_open")
	await _pose_shot(Vector3(0.0, 0.0, 8.0), 0.0, 3, "10_previewS_topdown_open")
	await _pose_shot(Vector3(-10.0, 0.0, 14.0), 0.0, 3, "11_previewS_topdown_props")

	print("REWORK_S_SHOTS_OK dir=%s" % _out)
	quit(0)


func _pose_shot(pos: Vector3, heading: float, camera_mode: int, shot_name: String) -> void:
	_scene.set_player_pose(pos, heading)
	_scene.set_camera_mode(camera_mode)
	_cam_rig.update(0.0, true)
	await _frames(24)
	await _shot(shot_name)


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
