extends SceneTree

# 真实 GPU 1920×1080 截图矩阵：
#   normal 雨 / 停雨湿 / 半干 / 干燥 / 相机框内雨外干 / 积水特写 / 热图 /
#   中文 HUD / 全局雨对比 / 相机移动后的空间湿度边界。
# 用法：godot --path godot-camera-rain-town -s tools/screenshot_camera_rain.gd

const OUT := "res://docs/shots"
const SIZE := Vector2i(1920, 1080)
const CENTER := Vector2(812, 515)

var _scene
var _vp: SubViewport
var _shot_index := 0


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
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
	_scene.get_node("HUD").scale = Vector2(1.5, 1.5)
	_scene.set_ui_visible(false)
	_scene.set_rain_on(true)
	_scene.set_camera_state(CENTER, 0.8, true)
	_scene.set_wet_level(1.0)
	await create_timer(1.8).timeout

	# 01 normal rain, soaked
	await _pose({
		"rain": true, "debug": false, "global": false, "heat": false, "ui": false,
		"camera": {"center": CENTER, "zoom": 0.8},
		"wet": 0.0, "caption": "相机限定雨 · 6s 湿透 · 雨随镜头", "simulate": 6.0,
	})
	await _shot("01_normal_rain")

	# 02 rain off, still wet
	await _pose({
		"rain": false, "debug": false, "global": false, "heat": false, "ui": false,
		"camera": {"center": CENTER, "zoom": 0.8},
		"wet": 1.0, "caption": "雨停 · 石板仍湿 · 40s 才晾干",
	})
	await _shot("02_rain_off_wet")

	# 03 half dry (22s of 40s dry-down, real curve)
	await _set_rain_off()
	_scene.simulate_weather(22.0)
	await _shot("03_half_dry", "停雨 22s · 半干 · 低洼水洼先缩")

	# 04 fully dry
	_scene.simulate_weather(20.0)
	await _shot("04_dry", "完全干燥 · 积水 mask 已消失")

	# 05 puddle / ripple closeup
	await _pose({
		"rain": true, "debug": false, "global": false, "heat": false, "ui": false,
		"camera": {"center": Vector2(812, 560), "zoom": 1.35},
		"wet": 0.0, "caption": "低洼积水 · 扩散涟漪 / 路灯倒影", "simulate": 6.0,
	})
	await _shot("05_puddle_closeup")

	# 06 debug overview: rain inside yellow camera frame, dry outside
	await _pose({
		"rain": true, "debug": true, "global": false, "heat": false, "ui": false,
		"camera": {"center": CENTER, "zoom": 0.8},
		"wet": 0.0, "caption": "DEBUG 全景 · 框内下雨 / 框外干（6s）",
		"simulate": 6.0,
	})
	await _shot("06_debug_camera_frame")

	# 07 wetness / puddle heatmap
	_scene.set_toggle("heatmap", true)
	await _shot("07_debug_heatmap", "调试热图 · 湿度格 / 低洼积水 mask")

	# 08 HUD with stats and controls
	await _pose({
		"rain": true, "debug": false, "global": false, "heat": false, "ui": true,
		"camera": {"center": CENTER, "zoom": 0.8},
		"wet": 0.0, "caption": "中文 UI · 雨强 / 风力 / 6s / 40s / FPS / draw calls",
		"simulate": 6.0,
	})
	Engine.max_fps = 60
	await create_timer(1.8).timeout
	await _shot_live("08_hud")
	Engine.max_fps = 0

	# 09 global rain comparison in debug overview
	await _pose({
		"rain": true, "debug": true, "global": true, "heat": false, "ui": false,
		"camera": {"center": CENTER, "zoom": 0.8},
		"wet": 0.0, "caption": "对比 · 全局雨：框外也下雨、也湿",
		"simulate": 6.0,
	})
	await _shot("09_debug_global_rain")

	# 10 spatial wetness after camera move: old area wet, new area starts dry
	await _pose({
		"rain": true, "debug": false, "global": false, "heat": false, "ui": false,
		"camera": {"center": CENTER, "zoom": 0.8},
		"wet": 0.0, "caption": "",
		"simulate": 6.0,
	})
	_scene.set_camera_state(Vector2(400, 650), 0.8, true)
	_scene.simulate_weather(1.0)
	await _shot("10_wet_trail", "相机移动 1s · 左侧新雨区 / 右侧旧湿区")

	print("CAMERA_RAIN_SHOTS_OK count=%d" % _shot_index)
	quit(0)


func _pose(p: Dictionary) -> void:
	_scene.set_paused(false)
	_scene.set_rain_on(bool(p["rain"]))
	_scene.set_rain_global(bool(p["global"]))
	var cam: Dictionary = p["camera"]
	_scene.set_camera_state(cam["center"], float(cam["zoom"]), true)
	_scene.set_debug(bool(p["debug"]), true)
	_scene.set_toggle("heatmap", bool(p["heat"]))
	_scene.set_wet_level(float(p["wet"]))
	if p.has("simulate"):
		_scene.simulate_weather(float(p["simulate"]))
	_scene.set_ui_visible(bool(p["ui"]))
	_scene.show_caption(str(p["caption"]))
	_scene.set_paused(false)
	await create_timer(0.65).timeout


func _set_rain_off() -> void:
	_scene.set_paused(false)
	_scene.set_rain_on(false)
	await create_timer(0.15).timeout


func _shot_live(shot_name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := _vp.get_texture().get_image()
	var path := OUT + "/" + shot_name + ".png"
	var err := image.save_png(path)
	if err != OK:
		printerr("failed to save ", path, ": ", err)
	else:
		_shot_index += 1
		print("SHOT ", path, " ", image.get_width(), "x", image.get_height())


func _shot(shot_name: String, caption := "") -> void:
	if caption != "":
		_scene.show_caption(caption)
	_scene.set_paused(true)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image := _vp.get_texture().get_image()
	var path := OUT + "/" + shot_name + ".png"
	var err := image.save_png(path)
	if err != OK:
		printerr("failed to save ", path, ": ", err)
	else:
		_shot_index += 1
		print("SHOT ", path, " ", image.get_width(), "x", image.get_height())
