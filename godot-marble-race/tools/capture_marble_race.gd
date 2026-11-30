extends SceneTree

# 10 秒 / 30fps / 1920×1080 演示帧采集。
# 用法：godot --path godot-marble-race --fixed-fps 30 -s tools/capture_marble_race.gd
# 输出：/tmp/marble_race_frames/frame_0000.jpg ... 0299.jpg；之后用 tools/build_media.sh 编码。

const FRAME_DIR := "/tmp/marble_race_frames"
const FRAME_COUNT := 300
const SIZE := Vector2i(1920, 1080)

var _vp: SubViewport
var _demo

func _initialize() -> void:
	Engine.max_fps = 0
	DirAccess.make_dir_recursive_absolute(FRAME_DIR)
	_clean_frames()
	call_deferred("_run")

func _clean_frames() -> void:
	var dir := DirAccess.open(FRAME_DIR)
	if dir == null:
		return
	dir.list_dir_begin()
	var file := dir.get_next()
	while file != "":
		if file.ends_with(".jpg") or file.ends_with(".png"):
			dir.remove(file)
		file = dir.get_next()
	dir.list_dir_end()

func _run() -> void:
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.size_2d_override = Vector2i(1280, 720)
	_vp.size_2d_override_stretch = true
	_vp.own_world_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.msaa_3d = Viewport.MSAA_DISABLED
	root.add_child(_vp)
	_demo = load("res://scenes/demo.tscn").instantiate()
	_vp.add_child(_demo)
	await _wait(10)
	for frame in FRAME_COUNT:
		await process_frame
		await RenderingServer.frame_post_draw
		var image := _vp.get_texture().get_image()
		var path := "%s/frame_%04d.jpg" % [FRAME_DIR, frame]
		var err := image.save_jpg(path, 0.92)
		if err != OK:
			printerr("FAILED frame ", frame, " err=", err)
			quit(1)
			return
		if frame % 30 == 0:
			print("FRAME ", frame)
	print("MARBLE_RACE_VIDEO_FRAMES_OK frames=%d" % FRAME_COUNT)
	quit(0)

func _wait(n: int) -> void:
	for i in n:
		await process_frame
	await RenderingServer.frame_post_draw
