extends SceneTree

# 10 秒演示时间线（30fps × 300 帧，1280×720）：白天 final → 雨 → 夜。
# 逐帧抓 1280×720 SubViewport；之后用 tools/build_media.sh 转 MP4/GIF。
# 用法：godot --path godot-water-reflection-lab --fixed-fps 30 -s tools/capture_water_reflection.gd

const OUT := "/tmp/wr_frames"
const SIZE := Vector2i(1280, 720)
const FRAMES := 300

var _scene
var _vp: SubViewport


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	_clear_frames()
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.msaa_2d = Viewport.MSAA_DISABLED
	root.add_child(_vp)
	_scene = load("res://scenes/main.tscn").instantiate()
	_vp.add_child(_scene)
	await process_frame
	await create_timer(0.6).timeout
	_scene.get_hud().set_stats_visible(false)
	_scene.set_ui_visible(true)

	var cam: Camera2D = _scene.get_camera()
	var base_pos := Vector2(430, 392)
	var pan_pos := Vector2(506, 424)
	cam.position = base_pos

	for i in FRAMES:
		var t := float(i) / 30.0
		if i == 30:
			_scene.spawn_ripple_world(Vector2(438, 505), 0.6)
		if i == 60:
			_scene.set_rain(true)
		if i == 90:
			_scene.spawn_ripple_world(Vector2(500, 480), 0.85)
		if i == 150:
			_scene.spawn_ripple_world(Vector2(400, 470), 0.85)
		if i == 195:
			_scene.set_rain(false)
		if i == 225:
			_scene.spawn_ripple_world(Vector2(438, 505), 0.7)
		if i == 240:
			_scene.set_night(true)
		# 0-2s 静止，2-6.5s 缓慢右移，6.5-8s 回位，8-10s 夜景静止。
		if i >= 60 and i < 195:
			var k := float(i - 60) / 135.0
			cam.position = base_pos.lerp(pan_pos, smoothstep(0.0, 1.0, k))
		elif i >= 195 and i < 240:
			var k2 := float(i - 195) / 45.0
			cam.position = pan_pos.lerp(base_pos, smoothstep(0.0, 1.0, k2))
		else:
			cam.position = base_pos
		await process_frame
		await RenderingServer.frame_post_draw
		var img: Image = _vp.get_texture().get_image()
		var err := img.save_png("%s/frame_%03d.png" % [OUT, i])
		if err != OK:
			printerr("save frame %d failed: %d" % [i, err])
		if i % 60 == 0:
			print("CAPTURE frame=%d t=%.1fs" % [i, t])
	print("WATER_REFLECTION_CAPTURE_OK frames=%d" % FRAMES)
	quit(0)


func _clear_frames() -> void:
	var dir := DirAccess.open(OUT)
	if dir == null:
		return
	dir.list_dir_begin()
	var f := dir.get_next()
	while f != "":
		if not dir.current_is_dir() and f.ends_with(".png"):
			dir.remove(f)
		f = dir.get_next()
	dir.list_dir_end()
