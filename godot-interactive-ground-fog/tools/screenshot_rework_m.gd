extends SceneTree

# M 档「场景/遮挡」before/after 同机位截图（T-20261203-004，1280×720，真实 GPU，HUD 关闭）。
# 输出（FOG_SHOT_DIR，默认 res://docs/rework-M/art/after）：
#   01_34_hero          默认 3/4 机位（玩家出生点 0,7；相机模式 1）
#   02_topdown_default  俯视 23.5m（玩家 0,7；相机模式 3 = S/M 主片机位）
#   03_topdown_content  俯视 23.5m（玩家 0,3；取景北侧围栏/西侧货架/南侧通道）
#   04_34_props        西南货箱/树/围栏区 3/4（玩家 -12,13）
#   05_scene_34        仅场景（view 2，无雾合成），材质/明度对照
#   06_scene_topdown   仅场景俯视（view 2）
# 用法：
#   FOG_SHOT_DIR=res://docs/rework-M/art/before godot --path . --resolution 1280x720 -s tools/screenshot_rework_m.gd
#   FOG_SHOT_DIR=res://docs/rework-M/art/after  godot --path . --resolution 1280x720 -s tools/screenshot_rework_m.gd

const SIZE := Vector2i(1280, 720)
const FIXED_DT := 1.0 / 60.0

var _out := "res://docs/rework-M/art/after"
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

	await _pose_shot(Vector3(0.0, 0.0, 7.0), 0.0, 1, "01_34_hero")
	await _pose_shot(Vector3(0.0, 0.0, 7.0), 0.0, 3, "02_topdown_default")
	await _pose_shot(Vector3(0.0, 0.0, 3.0), 0.0, 3, "03_topdown_content")
	await _pose_shot(Vector3(-12.0, 0.0, 13.0), PI * 0.5, 1, "04_34_props")

	_scene.set_view_mode(2)
	await _pose_shot(Vector3(0.0, 0.0, 7.0), 0.0, 1, "05_scene_34")
	await _pose_shot(Vector3(0.0, 0.0, 3.0), 0.0, 3, "06_scene_topdown")
	_scene.set_view_mode(0)

	print("REWORK_M_SHOTS_OK dir=%s" % _out)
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
