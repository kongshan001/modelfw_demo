extends SceneTree

# Real-GPU 1280x720 screenshots for README / QA (T-20261215-006).
# Usage: godot --path godot-paint-process --resolution 1280x720 -s tools/screenshot_paint_process.gd

const OUT := "res://docs/shots"
const PAPER := [Color(0.978, 0.973, 0.957), Color(0.902, 0.941, 0.936), Color(0.086, 0.100, 0.133)]
const SPLIT_A := Rect2(86, 110, 468, 468)
const SPLIT_B := Rect2(726, 110, 468, 468)
const SINGLE := Rect2(406, 110, 468, 468)

var scene: Node
var shots := 0
var failures := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	await create_timer(0.25).timeout
	scene.pause()

	# 01–11: progressive stages (split compare)
	await _at(0.0, "01_start_empty.png", 0.0001, 0.0001)
	await _at(2.0, "02_sketch_early.png", 0.002, 0.002)
	await _at(4.6, "03_sketch_late.png", 0.002, 0.002)
	await _at(9.0, "04_lineart_mid.png", 0.004, 0.004)
	await _at(13.8, "05_lineart_late.png", 0.005, 0.005)
	await _at(19.0, "06_base_mid.png", 0.01, 0.01)
	await _at(23.5, "07_base_late.png", 0.015, 0.015)
	await _at(28.0, "08_shade_mid.png", 0.02, 0.02)
	await _at(32.3, "09_shade_late.png", 0.02, 0.02)
	await _at(40.0, "10_detail_mid.png", 0.02, 0.02)
	await _at(47.0, "11_detail_late.png", 0.02, 0.02)

	# 12: final compare (finished state)
	scene.set_time(52.0)
	await _frame_settle()
	await _shot("12_final_compare.png", 0.02, 0.02)

	# 13/14: single-scheme final views
	scene.set_view_mode("A")
	await _frame_settle()
	await _shot("13_final_A_single.png", 0.02, -1.0)
	scene.set_view_mode("B")
	await _frame_settle()
	await _shot("14_final_B_single.png", -1.0, 0.02)
	scene.set_view_mode("split")
	await _frame_settle()

	# 15: tuned parameter bench (density / width / stroke speed; mid detail)
	scene.set_time(40.0)
	scene.set_width_scale(1.35)
	scene.set_density(1.35)
	scene.set_stroke_speed(1.5)
	await _frame_settle()
	await _shot("15_param_panel_tuned.png", 0.02, 0.02)
	scene.set_width_scale(1.0)
	scene.set_density(1.0)
	scene.set_stroke_speed(1.0)

	# 16/17: paper themes
	scene.set_theme(1)
	await _frame_settle()
	await _shot("16_theme_mist.png", 0.02, 0.02)
	scene.set_theme(2)
	await _frame_settle()
	await _shot("17_theme_night.png", 0.02, 0.02)
	scene.set_theme(0)

	# 18: brush indicator hidden
	scene.set_time(31.0)
	scene.set_show_cursor(false)
	await _frame_settle()
	await _shot("18_cursor_off.png", 0.02, 0.02)
	scene.set_show_cursor(true)

	# 19: single A mid-detail (bigger canvas)
	scene.set_time(36.0)
	scene.set_view_mode("A")
	await _frame_settle()
	await _shot("19_view_A_mid.png", 0.02, -1.0)
	scene.set_view_mode("split")

	print("SHOTS_DONE n=%d failures=%d" % [shots, failures])
	if failures == 0:
		print("PAINT_PROCESS_SHOTS_OK n=%d" % shots)
		quit(0)
	else:
		printerr("PAINT_PROCESS_SHOTS_FAIL failures=%d" % failures)
		quit(1)


func _at(t: float, name: String, cov_a: float, cov_b: float) -> void:
	scene.set_time(t)
	await _frame_settle()
	await _shot(name, cov_a, cov_b)


func _frame_settle() -> void:
	await process_frame
	await process_frame
	await create_timer(1.0).timeout
	await process_frame
	await RenderingServer.frame_post_draw


func _shot(name: String, cov_a: float, cov_b: float) -> void:
	var img: Image = root.get_texture().get_image()
	if img.get_size() != Vector2i(1280, 720):
		failures += 1
		printerr("SHOT bad size %s: %s" % [name, str(img.get_size())])
		return
	var path := OUT.path_join(name)
	var err := img.save_png(path)
	if err != OK:
		failures += 1
		printerr("SHOT save failed: %s" % path)
		return
	var th: int = int(scene.snapshot_state()["theme_index"])
	var paper: Color = PAPER[th]
	var va := -1.0
	var vb := -1.0
	if scene.view_mode == "split":
		va = _coverage(img, SPLIT_A, paper)
		vb = _coverage(img, SPLIT_B, paper)
	elif scene.view_mode == "A":
		va = _coverage(img, SINGLE, paper)
	else:
		vb = _coverage(img, SINGLE, paper)
	if cov_a >= 0.0 and va >= 0.0 and va < cov_a:
		failures += 1
		printerr("SHOT coverage A too low %s: %.4f < %.4f" % [name, va, cov_a])
	if cov_b >= 0.0 and vb >= 0.0 and vb < cov_b:
		failures += 1
		printerr("SHOT coverage B too low %s: %.4f < %.4f" % [name, vb, cov_b])
	shots += 1
	print("SHOT %-28s %dx%d  covA=%.3f covB=%.3f" % [name, img.get_width(), img.get_height(), va, vb])


func _coverage(img: Image, rect: Rect2, paper: Color) -> float:
	# fraction of pixels inside rect that differ from the paper colour (ink / paint).
	# Uses the raw RGBA8 buffer (fast, keeps screenshot timing clean).
	var data: PackedByteArray = img.get_data()
	var w := img.get_width()
	var x0 := int(rect.position.x)
	var y0 := int(rect.position.y)
	var x1 := int(rect.end.x)
	var y1 := int(rect.end.y)
	var hit := 0
	var total := 0
	var pr := int(round(paper.r * 255.0))
	var pg := int(round(paper.g * 255.0))
	var pb := int(round(paper.b * 255.0))
	for y in range(y0, y1, 2):
		var row := y * w
		for x in range(x0, x1, 2):
			var i := (row + x) * 4
			var d: int = absi(int(data[i]) - pr) + absi(int(data[i + 1]) - pg) + absi(int(data[i + 2]) - pb)
			if d > 36:
				hit += 1
			total += 1
	return float(hit) / maxf(1.0, float(total))
