extends SceneTree

# 10 秒 / 30 fps / 1280×720 物理交互演示帧（仿真 60 Hz，每输出帧推进 2 帧）：
#   0–2s   3/4 机位，低速 2.1 m/s：柔和绕流尾流
#   2–4s   垂直俯视，全速 7 m/s：交替涡街与长尾流
#   4–6s   垂直俯视 + 涡量调试，左转：不对称涡街
#   6–8s   贴地低机位，滑行：近看卷动/打散
#   8–10s  3/4 机位，停车：扩散回填
# 用法：godot --path godot-interactive-ground-fog --resolution 1280x720 -s tools/capture_physics.gd

const OUT := "/tmp/ground_fog_physics_frames"
const FPS := 30
const FRAMES := 300
const SIZE := Vector2i(1280, 720)

var _vp: SubViewport
var _scene


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	_clear_frames()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.msaa_2d = Viewport.MSAA_DISABLED
	root.add_child(_vp)
	_scene = load("res://scenes/main.tscn").instantiate()
	_vp.add_child(_scene)
	await process_frame
	await create_timer(1.2).timeout
	_scene.set_quality(2)
	_scene.set_auto_demo(false)
	_scene.set_ui_visible(false)
	_scene.set_fixed_step(1.0 / 60.0)
	_scene.set_player_pose(Vector3(-18.0, 0.0, 8.0), -PI * 0.5)
	_scene.set_camera_mode(1)
	_scene.set_view_mode(0)
	await create_timer(1.2).timeout

	for i in FRAMES:
		_apply_segment(i)
		# 仿真 60Hz：每个 30fps 输出帧推进两次。
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var img := _vp.get_texture().get_image()
		var err := img.save_png("%s/frame_%04d.png" % [OUT, i])
		if err != OK:
			printerr("save frame failed ", i, " err=", err)
		if i % 30 == 0:
			print("CAPTURE frame=%d t=%.1fs" % [i, float(i) / float(FPS)])
	print("GROUND_FOG_PHYSICS_CAPTURE_OK frames=%d fps=%d size=%dx%d" % [
			FRAMES, FPS, SIZE.x, SIZE.y])
	quit(0)


func _apply_segment(i: int) -> void:
	if i < 60:
		_scene.set_scripted_drive(0.30, 0.0)
		_scene.set_camera_mode(1)
		_scene.set_view_mode(0)
	elif i < 120:
		_scene.set_scripted_drive(1.0, 0.0)
		_scene.set_camera_mode(3)
		_scene.set_view_mode(0)
	elif i < 180:
		_scene.set_scripted_drive(1.0, 0.30)
		_scene.set_camera_mode(3)
		_scene.set_view_mode(5)
	elif i < 240:
		_scene.set_scripted_drive(0.55, 0.0)
		_scene.set_camera_mode(2)
		_scene.set_view_mode(0)
	else:
		_scene.set_scripted_drive(0.0, 0.0)
		_scene.set_camera_mode(1)
		_scene.set_view_mode(0)


func _clear_frames() -> void:
	var dir := DirAccess.open(OUT)
	if dir == null:
		return
	for f in dir.get_files():
		if f.begins_with("frame_") and f.ends_with(".png"):
			dir.remove(f)
