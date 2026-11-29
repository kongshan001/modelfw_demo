extends SceneTree

# 10 秒演示（30fps，1280×720）：雨随镜头 → 停雨仍湿 → 快进晾干 →
# DEBUG 全景框内雨/框外干，并移动虚拟镜头框。HUD 面板隐藏，保留字幕。
# 用法：godot --path godot-camera-rain-town --fixed-fps 30 -s tools/video_camera_rain.gd
# 之后用 tools/build_media.sh 调 ffmpeg 生成 mp4/gif。

const OUT := "/tmp/camera_rain_frames"
const SIZE := Vector2i(1280, 720)
const FPS := 30
const FRAMES := 300

var _scene
var _vp: SubViewport


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	_clear_frames()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.msaa_2d = Viewport.MSAA_DISABLED
	_vp.snap_2d_transforms_to_pixel = true
	_vp.snap_2d_vertices_to_pixel = true
	root.add_child(_vp)
	_scene = load("res://scenes/main.tscn").instantiate()
	_vp.add_child(_scene)
	await process_frame
	await process_frame
	_scene.get_node("HUD").scale = Vector2.ONE
	_scene.set_ui_visible(false)
	_scene.set_stats_visible(false)
	_scene.set_camera_state(Vector2(812, 515), 0.8, true)
	_scene.set_rain_on(true)
	_scene.set_wet_level(1.0)
	_scene.set_rain_global(false)
	_scene.set_debug(false, true)
	_scene.show_caption("雨只下在镜头里 · 相机限定雨")

	# 预热，让着色器/雨丝/涟漪进入稳定状态（不录）。
	for _i in 45:
		await process_frame

	for i in FRAMES:
		var dt := 1.0 / float(FPS)
		if i == 0:
			_scene.show_caption("雨只下在镜头里 · 6s 湿透")
		if i < 90:
			# 镜头缓慢左移：雨始终保持铺满视口，地面留下湿痕。
			_scene.get_camera().move_pan(Vector2(-0.18, 0.02), dt)
		if i == 90:
			_scene.set_rain_on(false)
			_scene.show_caption("停雨 · 石板仍湿 · 40s 才晾干")
		if i == 115:
			_scene.set_toggle("fast", true)
			_scene.show_caption("晾干 40s（快进 ×6）· 低洼水洼先缩")
		if i == 235:
			_scene.set_toggle("fast", false)
			_scene.set_rain_on(true)
			_scene.set_debug(true, true)
			_scene.show_caption("DEBUG 全景 · 框内下雨 / 框外干")
		if i > 238 and i < 299:
			_scene.get_camera().move_pan(Vector2(0.5, 0.10), dt)
		await process_frame
		await RenderingServer.frame_post_draw
		var img := _vp.get_texture().get_image()
		var err := img.save_png("%s/frame_%03d.png" % [OUT, i])
		if err != OK:
			printerr("save frame %d failed: %d" % [i, err])
		if i % 60 == 0:
			print("CAPTURE frame=%d" % i)
	print("CAMERA_RAIN_CAPTURE_OK frames=%d" % FRAMES)
	quit(0)


func _clear_frames() -> void:
	var dir := DirAccess.open(OUT)
	if dir == null:
		return
	for f in dir.get_files():
		if f.begins_with("frame_") and f.ends_with(".png"):
			dir.remove(f)
