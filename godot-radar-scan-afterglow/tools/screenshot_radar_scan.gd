extends SceneTree

# 真实 GPU 截图：1920×1080 SubViewport，HUD ×1.5。
# 覆盖全景 / 光束拖尾 / 命中闪光 / 余辉衰减 / 局部坐标 / 静止束 / 琥珀配色 / 目标组。
# 用法：godot --path godot-radar-scan-afterglow -s tools/screenshot_radar_scan.gd

const OUT := "res://docs/screenshots"
const SIZE := Vector2i(1920, 1080)

var _vp: SubViewport
var _scene
var _hud


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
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
	await create_timer(0.8).timeout
	_hud = _scene.get_hud()
	_scene.set_ui_scale(1.5)
	_hud.set_stats_visible(true)
	await create_timer(2.2).timeout

	# 1 · 全功能总览（中文控制台 + 拖尾 + 余辉）
	_scene.set_ui_visible(true)
	_scene.set_palette(0)
	_scene.set_group_count(3)
	_scene.set_target_count(12)
	_scene.set_step(5)
	await _warm()
	_scene.set_time_override(4.90)
	await _snapshot("01_overview_full")

	# 2 · 扫描束与扇形拖尾（隐藏 UI，强调光束）
	_scene.set_ui_visible(false)
	_scene.set_param("beam_width", 0.060)
	_scene.set_param("tail_len", 1.35)
	_scene.set_param("tail_width", 0.52)
	_scene.set_param("tail_softness", 0.70)
	await _warm()
	_scene.set_time_override(4.90)
	await _snapshot("02_beam_and_tail")

	# 3 · 命中瞬间：T02 刚被扫到，闪光环 + 保持亮
	_scene.set_ui_visible(true)
	_scene.set_param("beam_width", 0.05)
	_scene.set_param("tail_len", 1.05)
	_scene.set_param("tail_width", 0.42)
	_scene.set_param("tail_softness", 0.55)
	_scene.set_step(3)
	await _warm()
	_scene.set_time_override(_time_for_hit(1, 2, 0.06))
	await _snapshot("03_hit_flash")

	# 4 · 指数衰减：不同目标组留下不同余辉
	_scene.set_step(4)
	await _warm()
	_scene.set_time_override(8.40)
	await _snapshot("04_afterglow_decay")

	# 5 · 局部坐标：旋转网格与 q 轴
	_scene.set_step(2)
	await _warm()
	_scene.set_time_override(3.30)
	await _snapshot("05_local_coords")

	# 6 · 静止束
	_scene.set_step(0)
	await _warm()
	_scene.set_time_override(0.0)
	await _snapshot("06_static_beam")

	# 7 · 琥珀配色
	_scene.set_step(5)
	_scene.set_palette(1)
	_scene.set_target_count(16)
	await _warm()
	_scene.set_time_override(4.90)
	await _snapshot("07_amber_palette")

	# 8 · 三组目标 / 16 个 blip
	_scene.set_ui_visible(false)
	_scene.set_palette(0)
	_scene.set_group_count(3)
	_scene.set_target_count(16)
	await _warm()
	_scene.set_time_override(6.00)
	await _snapshot("08_target_groups")

	# 9 · 顺时针扫描：拖尾应翻到光束另一侧
	_scene.set_ui_visible(true)
	_scene.set_palette(0)
	_scene.set_group_count(3)
	_scene.set_target_count(12)
	_scene.set_step(5)
	_scene.set_direction(-1)
	await _warm()
	_scene.set_time_override(4.90)
	await _snapshot("09_clockwise")
	_scene.set_direction(1)

	print("RADAR_SCAN_SHOTS_OK")
	quit(0)


func _time_for_hit(index: int, rev: int, age: float) -> float:
	var st: Dictionary = _scene.get_state()
	var t: Dictionary = st["targets"][index]
	var ang := fposmod(float(t["angle"]), TAU)
	var speed := float(st["params"]["speed"])
	return (ang / TAU + float(rev)) / speed + age


func _warm() -> void:
	await create_timer(2.2).timeout


func _snapshot_prepare() -> void:
	_hud.tick(0.5)
	await process_frame


func _snapshot(file_name: String) -> void:
	await _snapshot_prepare()
	await RenderingServer.frame_post_draw
	var image := _vp.get_texture().get_image()
	var path := "%s/%s.png" % [OUT, file_name]
	var err := image.save_png(path)
	if err != OK:
		printerr("save failed ", path, " err=", err)
	print("SHOT %s size=%dx%d" % [file_name, image.get_width(), image.get_height()])
