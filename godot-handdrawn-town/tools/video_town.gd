extends SceneTree

## 10 秒 1280×720 / 30fps 演示：全景缓慢环绕 → 喷泉 → 钟楼 → 溪桥。
## 用法：godot --path godot-handdrawn-town --fixed-fps 30 -s tools/video_town.gd
## 之后：ffmpeg 转 mp4/gif（见 tools/build_media.sh）。

const OUT := "/tmp/paper_isle_frames"
const SIZE := Vector2i(1280, 720)
const FPS := 30
const FRAMES := 300

var _scene
var _vp: SubViewport

# time, target, yaw, pitch, size
const KEYS := [
	[0.0, Vector3(0, 3.4, 0), 16.0, 26.0, 41.0],
	[3.0, Vector3(0, 3.2, 0), 44.0, 30.0, 38.5],
	[4.8, Vector3(0, 1.3, 0.6), 52.0, 44.0, 13.5],
	[6.2, Vector3(0, 1.2, 0.6), 47.0, 43.0, 13.0],
	[7.6, Vector3(-1.0, 10.6, -9.0), 20.0, 10.0, 28.0],
	[8.8, Vector3(-1.0, 10.2, -9.0), 26.0, 11.0, 27.0],
	[10.0, Vector3(-10.6, 1.2, 11.8), 8.0, 31.0, 14.5],
]


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	_clear_frames()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.msaa_3d = Viewport.MSAA_2X
	root.add_child(_vp)
	_scene = load("res://scenes/main.tscn").instantiate()
	_vp.add_child(_scene)
	await process_frame
	await process_frame
	_scene.finish_fade()
	_scene.set_ui_visible(false)
	_scene.set_caption("")
	for _i in 20:
		await process_frame
	for i in FRAMES:
		var t := float(i) / float(FPS)
		_apply_time(t)
		await process_frame
		await RenderingServer.frame_post_draw
		var img := _vp.get_texture().get_image()
		var err := img.save_png("%s/frame_%03d.png" % [OUT, i])
		if err != OK:
			printerr("save frame %d failed: %d" % [i, err])
		if i % 60 == 0:
			print("CAPTURE frame=%d t=%.2f" % [i, t])
	print("TOWN_VIDEO_OK frames=%d" % FRAMES)
	quit(0)


func _apply_time(t: float) -> void:
	var a: Array = KEYS[0]
	var b: Array = KEYS[KEYS.size() - 1]
	for k in KEYS.size() - 1:
		if t >= float(KEYS[k][0]) and t <= float(KEYS[k + 1][0]):
			a = KEYS[k]
			b = KEYS[k + 1]
			break
	var span := maxf(float(b[0]) - float(a[0]), 0.001)
	var u := clampf((t - float(a[0])) / span, 0.0, 1.0)
	u = u * u * (3.0 - 2.0 * u)
	var target: Vector3 = (a[1] as Vector3).lerp(b[1], u)
	var yaw: float = lerpf(a[2], b[2], u)
	var pitch: float = lerpf(a[3], b[3], u)
	var size: float = lerpf(a[4], b[4], u)
	_scene.apply_custom_view(target, yaw, pitch, size, true)


func _clear_frames() -> void:
	var dir := DirAccess.open(OUT)
	if dir == null:
		return
	for f in dir.get_files():
		if f.begins_with("frame_") and f.ends_with(".png"):
			dir.remove(f)
