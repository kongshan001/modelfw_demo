extends SceneTree
# 真实 GPU 截图矩阵（1280×720）：
#   概念三选一（同 blockout，A 晴昼 / B 夜蓝 / C 暮色，wide 机位）+ 白模 r00 +
#   r01 初版（火塘近景 / 眠岳骨廊 / 脊谷远景）+ r02 整改后（火塘近景 / 眠岳骨廊 / 脊谷远景 / 断崖回望）+
#   r02 跟随机位带 HUD。
# 用法：godot --path godot-giant-back-trial --resolution 1280x720 --fixed-fps 60 -s tools/screenshot_giant_back.gd
# 末行 GIANT_BACK_SHOTS_OK count=N / GIANT_BACK_SHOTS_FAIL。

const OUT := "res://docs/shots"
const SIZE := Vector2i(1280, 720)

var _vp: SubViewport
var _scene
var _names: Array[String] = []


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	call_deferred("_run")


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _reset_player() -> void:
	_scene.player.reset_to(Vector3(0.45, 0.35, 5.85))
	_scene.stop_autoplay()
	await _wait(2)


func _place_player(x: float, z: float) -> void:
	_scene.player.reset_to(Vector3(x, 0.2, z))
	await _wait(14)


func _run() -> void:
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.size_2d_override = SIZE
	_vp.size_2d_override_stretch = true
	_vp.own_world_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.msaa_3d = Viewport.MSAA_DISABLED
	root.add_child(_vp)
	_scene = load("res://scenes/main.tscn").instantiate()
	_vp.add_child(_scene)
	await _wait(24)
	print("GPU=", RenderingServer.get_video_adapter_name(), " method=", str(ProjectSettings.get_setting("rendering/renderer/rendering_method")))

	# 1) 概念三选一：同一 blockout（无贴图/无叶卡）在 wide 机位的三套光照 grade
	await _place_player(0.2, -4.6)
	_scene.set_ui_visible(false)
	_scene.apply_iteration(0)
	_scene.set_camera("wide", true)
	for g in ["A", "B", "C"]:
		_scene.apply_grade(g)
		await _wait(16)
		var tag: String = {"A": "day", "B": "night", "C": "dusk"}[g]
		await _shot("concept_%s_%s" % [g, tag])
	# r00 白模参考（B 光照）
	_scene.apply_iteration(0)
	_scene.apply_grade("B")
	await _wait(12)
	await _shot("r00_wide")

	# 2) r01 初版：贴图/叶卡/光照第一版
	_scene.apply_iteration(1)
	for c in ["fire", "ribs", "wide"]:
		if c == "fire":
			await _place_player(0.45, 5.85)
		elif c == "ribs":
			await _place_player(0.05, -7.0)
		else:
			await _place_player(0.2, -4.6)
		_scene.set_camera(c, true)
		await _wait(18)
		await _shot("r01_%s" % c)

	# 3) r02 整改后
	_scene.apply_iteration(2)
	for c in ["fire", "ribs", "wide"]:
		if c == "fire":
			await _place_player(0.45, 5.85)
		elif c == "ribs":
			await _place_player(0.05, -7.0)
		else:
			await _place_player(0.2, -4.6)
		_scene.set_camera(c, true)
		await _wait(18)
		await _shot("r02_%s" % c)
	# 断崖回望：把主角放到崖边，看瀑布与云海
	await _place_player(0.45, -9.3)
	_scene.set_camera("ledge", true)
	await _wait(18)
	await _shot("r02_ledge")

	# 4) 跟随机位 + HUD（默认游玩视图）
	_scene.apply_iteration(2)
	await _reset_player()
	_scene.set_ui_visible(true)
	_scene.set_camera("follow", true)
	await _wait(20)
	await _shot("r02_follow_hud")

	# 校验
	var ok := true
	for n in _names:
		var p: String = "%s/%s.png" % [OUT, n]
		if not FileAccess.file_exists(p):
			ok = false
			printerr("missing ", p)
			continue
		var img := Image.new()
		var err: int = img.load(ProjectSettings.globalize_path(p))
		if err != OK or img.get_width() != SIZE.x or img.get_height() != SIZE.y:
			ok = false
			printerr("bad image ", p, " err=", err)
	var f := FileAccess.open(ProjectSettings.globalize_path("%s/%s.png" % [OUT, _names[-1]]), FileAccess.READ)
	if f != null:
		var sz: int = f.get_length()
		f.close()
		if sz < 20000:
			ok = false
			printerr("too small ", _names[-1], " ", sz)
	print("GIANT_BACK_SHOTS_OK count=%d" % _names.size() if ok else "GIANT_BACK_SHOTS_FAIL")
	quit(0 if ok else 1)


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = _vp.get_texture().get_image()
	var path: String = "%s/%s.png" % [OUT, name]
	var err: int = image.save_png(ProjectSettings.globalize_path(path))
	if err != OK:
		printerr("FAILED save ", path, " err=", err)
	else:
		_names.append(name)
		print("SHOT ", path, " ", image.get_width(), "x", image.get_height())
