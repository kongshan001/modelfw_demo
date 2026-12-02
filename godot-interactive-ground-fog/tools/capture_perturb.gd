extends SceneTree

# 10 秒 / 30 fps / 1280×720 随机扰动演示帧（仿真 60Hz，每输出帧推进 2 帧）：
#   0–2.5s  3/4 静止开敞：随机扰动下的雾团呼吸 / 缓慢翻涌
#   2.5–5s  俯视 5.0 m/s：尾流小尺度湍流 + 交替涡街
#   5–7.5s  贴地低机位 5.0 m/s：近地快层 / 中上层慢层的视差
#   7.5–10s 俯视 5.0 m/s + 扰动场调试：随机强迫方向/强度
# 每个分段在固定起点重播（剪辑切口），可复现。
# 用法：godot --path godot-interactive-ground-fog --resolution 1280x720 -s tools/capture_perturb.gd

const OUT := "/tmp/ground_fog_perturb_frames"
const FPS := 30
const FRAMES := 300
const SIZE := Vector2i(1280, 720)
const SEGMENT := 75

var _vp: SubViewport
var _scene
var _cam_rig
var _segment := -1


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
	_cam_rig = _scene.get_camera_rig()
	await create_timer(0.6).timeout

	for i in FRAMES:
		var seg := i / SEGMENT
		if seg != _segment:
			_segment = seg
			_begin_segment(seg)
			for k in 150:
				await process_frame
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var img := _vp.get_texture().get_image()
		var err := img.save_png("%s/frame_%04d.png" % [OUT, i])
		if err != OK:
			printerr("save frame failed ", i, " err=", err)
		if i % 30 == 0:
			print("CAPTURE frame=%d t=%.1fs" % [i, float(i) / float(FPS)])
	print("GROUND_FOG_PERTURB_CAPTURE_OK frames=%d fps=%d size=%dx%d" % [
			FRAMES, FPS, SIZE.x, SIZE.y])
	quit(0)


func _begin_segment(seg: int) -> void:
	match seg:
		0:
			_scene.reset_fog()
			_scene.set_player_pose(Vector3(0.0, 0.0, 7.0), 0.0)
			_scene.set_camera_mode(1)
			_scene.set_view_mode(0)
			_scene.clear_scripted_drive()
			_cam_rig.update(0.0, true)
		1:
			_start_drive(0.72, 3)
		2:
			_start_drive(0.72, 2)
		3:
			_start_drive(1.00, 3)
			_scene.set_view_mode(8)


func _start_drive(throttle: float, camera_mode: int) -> void:
	_scene.reset_fog()
	_scene.set_player_pose(Vector3(-16.0, 0.0, 2.0), -PI * 0.5)
	_scene.set_camera_mode(camera_mode)
	_scene.set_view_mode(0)
	_scene.set_scripted_drive(throttle, 0.0)
	_cam_rig.update(0.0, true)


func _clear_frames() -> void:
	var dir := DirAccess.open(OUT)
	if dir == null:
		return
	for f in dir.get_files():
		if f.begins_with("frame_") and f.ends_with(".png"):
			dir.remove(f)
