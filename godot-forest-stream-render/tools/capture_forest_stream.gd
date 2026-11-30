extends SceneTree
## 10 秒 / 30fps 源帧：完整渲染环绕 → 纯模型同机位 → 水/火近景 → 雾光束收尾。
## 用法：godot --path . --fixed-fps 30 -s tools/capture_forest_stream.gd
## 输出：/tmp/forest_stream_frames/frame_0000.jpg ... frame_0299.jpg
## 之后用 ffmpeg 编码 MP4/GIF（命令见 docs/TECH.md / README）。

const FRAME_DIR := "/tmp/forest_stream_frames"
const FRAME_COUNT := 300
const SIZE := Vector2i(1280, 720)

var vp: SubViewport
var main


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(FRAME_DIR)
	_clean_frames()
	call_deferred("_run")


func _clean_frames() -> void:
	var dir := DirAccess.open(FRAME_DIR)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		if entry.ends_with(".jpg") or entry.ends_with(".png"):
			dir.remove(entry)
		entry = dir.get_next()
	dir.list_dir_end()


func _run() -> void:
	vp = SubViewport.new()
	vp.size = SIZE
	vp.size_2d_override = SIZE
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	root.add_child(vp)
	main = load("res://scenes/main.tscn").instantiate()
	vp.add_child(main)
	await _wait(30)
	main.demo_set_hud_visible(false)
	main.demo_set_overlay("完整渲染 · FULL RENDER", true)
	main.demo_set_mode(true)
	main.demo_set_layers_all(true)
	main.demo_set_time(15.5)
	await _wait(10)

	var wide_a := {"yaw": 27.0, "pitch": 25.5, "dist": 25.0, "focus": Vector3(0.4, 1.45, 1.6)}
	var wide_b := {"yaw": 37.0, "pitch": 23.5, "dist": 23.5, "focus": Vector3(0.6, 1.45, 1.2)}
	var water := {"yaw": 7.0, "pitch": 26.0, "dist": 9.5, "focus": Vector3(2.1, 0.15, 4.4)}
	var fire := {"yaw": 12.0, "pitch": 20.0, "dist": 7.6, "focus": Vector3(-5.1, 0.9, 4.8)}
	var outro := {"yaw": 30.0, "pitch": 25.0, "dist": 24.0, "focus": Vector3(0.4, 1.7, 1.0)}

	for frame in range(FRAME_COUNT):
		if frame == 111:
			main.demo_set_mode(false)
			main.demo_set_overlay("纯模型 · BASE MESH", true)
		elif frame == 191:
			main.demo_set_mode(true)
			main.demo_set_overlay("完整渲染 · FULL RENDER", true)
			main.demo_set_view(water["yaw"], water["pitch"], water["dist"], water["focus"])
		elif frame == 236:
			main.demo_set_view(fire["yaw"], fire["pitch"], fire["dist"], fire["focus"])
		elif frame == 271:
			main.demo_set_view(outro["yaw"], outro["pitch"], outro["dist"], outro["focus"])

		if frame < 111:
			var t := _smooth(float(frame) / 110.0)
			main.demo_set_view(
				lerpf(wide_a["yaw"], wide_b["yaw"], t),
				lerpf(wide_a["pitch"], wide_b["pitch"], t),
				lerpf(wide_a["dist"], wide_b["dist"], t),
				(wide_a["focus"] as Vector3).lerp(wide_b["focus"], t))
		elif frame < 191:
			var t2 := _smooth(float(frame - 111) / 79.0)
			main.demo_set_view(
				lerpf(wide_b["yaw"], wide_b["yaw"] + 6.0, t2),
				wide_b["pitch"],
				lerpf(wide_b["dist"], wide_b["dist"] - 1.5, t2),
				wide_b["focus"])
		elif frame >= 236 and frame < 271:
			var t3 := _smooth(float(frame - 236) / 34.0)
			main.demo_set_view(
				lerpf(fire["yaw"], fire["yaw"] + 9.0, t3),
				lerpf(fire["pitch"], fire["pitch"] - 2.0, t3),
				lerpf(fire["dist"], fire["dist"] + 0.8, t3),
				fire["focus"])
		elif frame >= 271:
			var t4 := _smooth(float(frame - 271) / 28.0)
			main.demo_set_view(
				lerpf(outro["yaw"] - 4.0, outro["yaw"] + 3.0, t4),
				lerpf(outro["pitch"], outro["pitch"] + 2.0, t4),
				lerpf(outro["dist"] + 2.0, outro["dist"], t4),
				outro["focus"])

		await RenderingServer.frame_post_draw
		var image := vp.get_texture().get_image()
		var path := "%s/frame_%04d.jpg" % [FRAME_DIR, frame]
		var err := image.save_jpg(path, 0.92)
		if err != OK:
			printerr("FAILED frame ", frame, " err=", err)
			quit(1)
			return
		if frame % 30 == 0:
			print("FRAME ", frame)

	print("FOREST_STREAM_VIDEO_FRAMES_OK frames=%d" % FRAME_COUNT)
	quit(0)


func _smooth(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func _wait(frames: int) -> void:
	for _i in range(frames):
		await process_frame
	await RenderingServer.frame_post_draw
