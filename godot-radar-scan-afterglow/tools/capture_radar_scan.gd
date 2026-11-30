extends SceneTree

# 10 秒 / 30 fps / 1920×1080 演示帧：
# 全功能 → 指数衰减 → 命中保持 → 局部坐标 → 回到全功能 → 琥珀配色。
# 时间由帧号驱动，离线保存帧的耗时不影响节奏。
# 用法：godot --path godot-radar-scan-afterglow -s tools/capture_radar_scan.gd

const OUT := "/tmp/radar_scan_frames"
const SIZE := Vector2i(1920, 1080)
const FPS := 30
const FRAMES := 300

var _vp: SubViewport
var _scene
var _hud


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
	await create_timer(1.0).timeout

	_hud = _scene.get_hud()
	_scene.set_ui_scale(1.5)
	_hud.set_stats_visible(false)
	_scene.set_ui_visible(true)
	_scene.set_paused(false)
	_scene.set_group_count(3)
	_scene.set_target_count(12)

	var segment := -1
	for i in FRAMES:
		var want := _segment_at(i)
		if want != segment:
			segment = want
			_enter_segment(segment)
			await process_frame
		_scene.set_time_override(4.0 + float(i) / float(FPS))
		await process_frame
		await RenderingServer.frame_post_draw
		var img := _vp.get_texture().get_image()
		var err := img.save_png("%s/frame_%04d.png" % [OUT, i])
		if err != OK:
			printerr("save frame failed ", i, " err=", err)
		if i % 30 == 0:
			print("CAPTURE frame=%d t=%.1fs segment=%d" % [i, float(i) / FPS, segment])

	print("RADAR_SCAN_CAPTURE_OK frames=%d fps=%d size=%dx%d" % [
			FRAMES, FPS, SIZE.x, SIZE.y])
	quit(0)


func _segment_at(i: int) -> int:
	if i < 75:
		return 0   # 全功能
	if i < 135:
		return 1   # 指数衰减
	if i < 189:
		return 2   # 命中保持
	if i < 234:
		return 3   # 局部坐标
	if i < 270:
		return 4   # 回到全功能
	return 5       # 琥珀配色


func _enter_segment(segment: int) -> void:
	match segment:
		0:
			_scene.set_step(5)
			_scene.set_palette(0)
		1:
			_scene.set_step(4)
		2:
			_scene.set_step(3)
		3:
			_scene.set_step(2)
		4:
			_scene.set_step(5)
			_scene.set_palette(0)
		5:
			_scene.set_step(5)
			_scene.set_palette(1)


func _clear_frames() -> void:
	var dir := DirAccess.open(OUT)
	if dir == null:
		return
	for f in dir.get_files():
		if f.begins_with("frame_") and f.ends_with(".png"):
			dir.remove(f)
