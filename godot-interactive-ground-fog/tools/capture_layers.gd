extends SceneTree

# 10 秒 / 30 fps / 1280×720 分层与三速驱散演示帧（仿真 60Hz，每输出帧推进 2 帧）：
#   0–2s  俯视低速 2.1 m/s：短尾流 + 边缘压缩环 + 三层噪声
#   2–4s  俯视中速 5.0 m/s：更长尾流、交替涡街开始出现
#   4–6s  俯视高速 7.0 m/s：长尾流 + 清晰涡街
#   6–8s  贴地低机位 5.0 m/s：近地快层 / 中上层慢层的视差与卷动
#   8–10s 3/4 机位停车：扩散回填
# 每个分段在固定起点重播（剪辑切口），三段速度可直接对比；车最高 7 m/s，探针另测 8 m/s。
# 用法：godot --path godot-interactive-ground-fog --resolution 1280x720 -s tools/capture_layers.gd

const OUT := "/tmp/ground_fog_layers_frames"
const FPS := 30
const FRAMES := 300
const SIZE := Vector2i(1280, 720)
const SEGMENT := 60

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
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var img := _vp.get_texture().get_image()
		var err := img.save_png("%s/frame_%04d.png" % [OUT, i])
		if err != OK:
			printerr("save frame failed ", i, " err=", err)
		if i % 30 == 0:
			print("CAPTURE frame=%d t=%.1fs" % [i, float(i) / float(FPS)])
	print("GROUND_FOG_LAYERS_CAPTURE_OK frames=%d fps=%d size=%dx%d" % [
			FRAMES, FPS, SIZE.x, SIZE.y])
	quit(0)


func _begin_segment(seg: int) -> void:
	match seg:
		0:
			_start(Vector3(-16.0, 0.0, 2.0), -PI * 0.5, 0.30, 3)
		1:
			_start(Vector3(-16.0, 0.0, 2.0), -PI * 0.5, 0.72, 3)
		2:
			_start(Vector3(-16.0, 0.0, 2.0), -PI * 0.5, 1.00, 3)
		3:
			_start(Vector3(-16.0, 0.0, 2.0), -PI * 0.5, 0.72, 2)
		_:
			_scene.reset_fog()
			_scene.set_player_pose(Vector3(0.0, 0.0, 7.0), 0.0)
			_scene.set_camera_mode(1)
			_scene.set_view_mode(0)
			_scene.set_scripted_drive(0.0, 0.0)
			_cam_rig.update(0.0, true)


func _start(pos: Vector3, heading: float, throttle: float, camera_mode: int) -> void:
	_scene.reset_fog()
	_scene.set_player_pose(pos, heading)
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
