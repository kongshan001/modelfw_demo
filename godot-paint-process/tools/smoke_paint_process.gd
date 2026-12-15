extends SceneTree

# Headless functional smoke for Paint Process Lab (T-20261215-006).
# Covers: plan integrity/determinism (both schemes), timeline & transport, speed,
# parameter clamps, density/theme rebuild, view modes, active stroke state, UI wiring,
# geometry builder, coarse CPU coverage at empty/early/final (headless "pixels non-empty").
# Usage: godot --headless --path godot-paint-process -s tools/smoke_paint_process.gd

const TOTAL := 52.0
const STAGE_STARTS := [0.0, 5.0, 15.0, 24.0, 33.0, 49.0]

var scene: Node
var checks := 0
var failures := 0


func _initialize() -> void:
	_run()


func _check(cond: bool, label: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		printerr("FAIL: " + label)


func _approx(a: float, b: float, tol: float = 0.001) -> bool:
	return absf(a - b) <= tol


func _arr_eq(a: PackedInt32Array, b: PackedInt32Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if a[i] != b[i]:
			return false
	return true


func _baseline() -> void:
	scene.restart()
	scene.pause()
	scene.set_speed_mult(1.0)
	scene.set_stroke_speed(1.0)
	scene.set_width_scale(1.0)
	scene.set_density(1.0)
	scene.set_theme(0)
	scene.set_show_cursor(true)
	scene.set_view_mode("split")
	scene.set_time(0.0)
	scene.pause()


func _expected_counts(plan: Dictionary, t: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(5)
	var starts: PackedFloat64Array = plan["stage_starts"]
	var durs: PackedFloat64Array = plan["stage_dur"]
	for k in 5:
		var arr: Array = plan["sts"][k]
		var u: float = (t - starts[k]) / durs[k]
		var c := 0
		if u >= 1.0:
			c = arr.size()
		elif u > 0.0:
			for st in arr:
				if float(st["t1"]) <= u:
					c += 1
		out[k] = c
	return out


func _coverage(plan: Dictionary, t: float) -> float:
	# Coarse 48x48 grid coverage of stroke points completed by time t (headless pixel proxy).
	var grid := PackedByteArray()
	grid.resize(48 * 48)
	grid.fill(0)
	var starts: PackedFloat64Array = plan["stage_starts"]
	var durs: PackedFloat64Array = plan["stage_dur"]
	for k in 5:
		var arr: Array = plan["sts"][k]
		var u: float = (t - starts[k]) / durs[k]
		for st in arr:
			if float(st["t1"]) > minf(u, 1.0):
				continue
			var pts: PackedVector2Array = st["pts"]
			for p in pts:
				var gx := clampi(int(p.x / 1000.0 * 48.0), 0, 47)
				var gy := clampi(int(p.y / 1000.0 * 48.0), 0, 47)
				grid[gy * 48 + gx] = 1
	var occ := 0
	for v in grid:
		occ += v
	return float(occ) / float(48 * 48)


func _run() -> void:
	print("== Paint Process Lab smoke ==")
	scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	var init_playing: bool = scene.playing
	var init_auto: bool = scene.auto_demo
	scene.set_process(false)
	_baseline()

	# --- 1. plans & stage metadata -----------------------------------------
	var pa: Dictionary = scene.plan_a
	var pb: Dictionary = scene.plan_b
	_check(str(pa.get("scheme", "")) == "A", "plan A scheme id")
	_check(str(pb.get("scheme", "")) == "B", "plan B scheme id")
	_check(_approx(float(pa["total_duration"]), TOTAL), "plan A total duration 52s")
	_check(_approx(float(pb["total_duration"]), TOTAL), "plan B total duration 52s")
	_check(pa["sts"].size() == 6 and pb["sts"].size() == 6, "both plans have 6 stage lists")
	_check(PaintPlan.STAGE_NAMES.size() == 6 and PaintPlan.STAGE_NAMES[0] == "构图草稿" and PaintPlan.STAGE_NAMES[1] == "正式线稿" and PaintPlan.STAGE_NAMES[2] == "铺设底色" and PaintPlan.STAGE_NAMES[3] == "明暗塑造" and PaintPlan.STAGE_NAMES[4] == "深入刻画" and PaintPlan.STAGE_NAMES[5] == "终稿对照", "stage names match reference stage order")
	_check(PaintPlan.STAGE_CODES[0] == "01" and PaintPlan.STAGE_CODES[4] == "05", "stage codes 01..05")
	var starts: PackedFloat64Array = pa["stage_starts"]
	var starts_ok := true
	for i in 6:
		if not _approx(starts[i], float(STAGE_STARTS[i])):
			starts_ok = false
	_check(starts_ok, "stage starts are 0,5,15,24,33,49")
	var sum_dur := 0.0
	for d in PaintPlan.STAGE_DUR:
		sum_dur += d
	_check(_approx(sum_dur, TOTAL), "stage durations sum to 52s")

	for scheme in ["A", "B"]:
		var plan: Dictionary = pa if scheme == "A" else pb
		var total: int = int(plan["total_strokes"])
		var stages: Array = plan["sts"]
		if scheme == "A":
			_check(total >= 1500, "A total strokes >= 1500 (got %d)" % total)
		else:
			_check(total >= 2000, "B total strokes >= 2000 (got %d)" % total)
		_check((stages[5] as Array).is_empty(), "%s hold stage has no strokes" % scheme)
		var stage_sum := 0
		for k in 5:
			var arr: Array = stages[k]
			_check(arr.size() > 0, "%s stage %d non-empty" % [scheme, k])
			stage_sum += arr.size()
			var monotonic := true
			var valid := true
			var bounds_ok := true
			var prev_t1 := -1.0
			for st in arr:
				var pts: PackedVector2Array = st["pts"]
				var w: float = float(st["width"])
				var a: float = float(st["alpha"])
				var t0: float = float(st["t0"])
				var t1: float = float(st["t1"])
				if pts.size() < 2 or w <= 0.0 or a <= 0.0 or a > 1.0001 or t0 < 0.0 or t1 > 1.0001 or t1 <= t0:
					valid = false
				if t0 < prev_t1 - 0.00002 or t0 > t1 + 0.00002:
					monotonic = false
				prev_t1 = t1
				for p in pts:
					if not is_finite(p.x) or not is_finite(p.y) or p.x < -5.0 or p.x > 1005.0 or p.y < -5.0 or p.y > 1005.0:
						bounds_ok = false
						break
			_check(valid, "%s stage %d stroke fields valid" % [scheme, k])
			_check(monotonic, "%s stage %d schedule monotonic" % [scheme, k])
			_check(bounds_ok, "%s stage %d points inside design box" % [scheme, k])
			_check(_approx(float(arr[0]["t0"]), 0.0, 0.02), "%s stage %d starts at 0" % [scheme, k])
			_check(float(arr[arr.size() - 1]["t1"]) >= 0.999, "%s stage %d ends at 1" % [scheme, k])
			_check(int(plan["stages"][k]["count"]) == arr.size(), "%s stage %d count matches meta" % [scheme, k])
		_check(stage_sum == total, "%s stage counts sum to total" % scheme)
		_check(_approx(float(plan["stages"][0]["start"]), 0.0) and _approx(float(plan["stages"][5]["start"]), 49.0), "%s stage info starts" % scheme)

	# scheme personality / counts
	var a_counts: Array = []
	var b_counts: Array = []
	for k in 6:
		a_counts.append((pa["sts"][k] as Array).size())
		b_counts.append((pb["sts"][k] as Array).size())
	_check(int(pb["total_strokes"]) > int(pa["total_strokes"]), "B total strokes > A (late detail burst)")
	_check(int(a_counts[4]) > int(a_counts[3]) and int(b_counts[4]) > int(b_counts[3]), "detail stage is the largest for both schemes")
	_check(int(b_counts[4]) > int(a_counts[4]), "B detail stage has more strokes than A")
	_check(float(b_counts[4]) / float(pb["total_strokes"]) > float(a_counts[4]) / float(pa["total_strokes"]), "B detail fraction > A")
	_check(int(a_counts[0]) > int(b_counts[0]), "A sketch has more strokes than B sketch")
	_check(int(a_counts[1]) > int(b_counts[1]), "A lineart has more strokes than B lineart")
	_check(int(b_counts[1]) < int(b_counts[2]) * 2, "B lineart is a light single pass")

	# determinism
	var pa2 := PaintPlan.build("A", 1.0, Color(0.15, 0.14, 0.21), false)
	var pa_first: Dictionary = pa["sts"][0][0]
	var pa2_first: Dictionary = pa2["sts"][0][0]
	var p1: PackedVector2Array = pa_first["pts"]
	var p2: PackedVector2Array = pa2_first["pts"]
	_check(int(pa2["total_strokes"]) == int(pa["total_strokes"]), "plan build deterministic (stroke total)")
	_check(p1[0].distance_to(p2[0]) < 0.0001 and _approx(float(pa_first["width"]), float(pa2_first["width"])), "plan build deterministic (first stroke)")

	# --- 2. initial state / UI inventory ------------------------------------
	_check(init_auto == true, "auto demo flag defaults on")
	_check(init_playing == true, "autoplay starts playing on launch")
	var st0: Dictionary = scene.snapshot_state()
	_check(bool(st0["playing"]) == false and _approx(float(st0["time"]), 0.0), "baseline paused at t=0")
	_check(int(st0["stage_index"]) == 0 and _approx(float(st0["progress"]), 0.0), "baseline stage 0 / progress 0")
	_check(int(st0["count_a"]) == 0 and int(st0["count_b"]) == 0, "baseline zero strokes drawn")
	_check((st0["counts_a"] as PackedInt32Array).size() == 5 and (st0["counts_b"] as PackedInt32Array).size() == 5, "snapshot counts arrays sized 5")
	_check(scene.ui.speed_btns.size() == 4, "4 speed buttons")
	_check(scene.ui.stage_btns.size() == 6, "6 stage chips")
	_check(scene.ui.view_btns.size() == 3, "3 view mode buttons")
	_check(scene.ui.theme_btns.size() == 3, "3 paper theme buttons")
	_check(scene.ui.slider_speed != null and scene.ui.slider_width != null and scene.ui.slider_density != null, "3 parameter sliders present")
	_check(_approx(scene.ui.slider_speed.min_value, 0.5) and _approx(scene.ui.slider_speed.max_value, 2.0), "stroke speed slider range 0.5..2.0")
	_check(_approx(scene.ui.slider_width.min_value, 0.5) and _approx(scene.ui.slider_width.max_value, 2.0), "stroke width slider range 0.5..2.0")
	_check(_approx(scene.ui.slider_density.min_value, 0.5) and _approx(scene.ui.slider_density.max_value, 1.5), "stroke density slider range 0.5..1.5")
	_check(scene.ui.stage_big.text.contains("01") and scene.ui.stage_big.text.contains("构图草稿"), "UI stage label starts at 01 构图草稿")
	_check(scene.ui.time_label.text == "00:00 / 00:52", "UI time label format at start")
	_check(scene.ui.play_btn.text == "播放" and scene.ui.name_a.text == "0 笔" and scene.ui.name_b.text == "0 笔", "UI paused label / zero counts")
	var btns: Array = scene.ui.root.find_children("*", "Button", true, false)
	var labels: Array = scene.ui.root.find_children("*", "Label", true, false)
	var sliders: Array = scene.ui.root.find_children("*", "HSlider", true, false)
	_check(btns.size() >= 19, "UI has >= 19 buttons (got %d)" % btns.size())
	_check(labels.size() >= 16, "UI has >= 16 labels (got %d)" % labels.size())
	_check(sliders.size() == 3, "UI has exactly 3 HSliders")
	var brand_hit := false
	var banned := ["DeepSeek", "deepseek", "GPT", "OpenAI", "Codex", "bilibili", "Bilibili"]
	for n in labels + btns:
		var txt: String = str((n as Object).get("text"))
		for w in banned:
			if txt.contains(w):
				brand_hit = true
	_check(not brand_hit, "no reference brand names in UI text")
	var btn_ok := true
	for n in labels + btns:
		if str((n as Object).get("text")) == "":
			btn_ok = false
	_check(btn_ok, "UI controls all carry text")

	# --- 3. transport / timeline -------------------------------------------
	scene.play()
	var t_before: float = scene.time
	scene.tick(1.0)
	_check(_approx(scene.time, 1.0) and _approx(scene.time - t_before, 1.0), "tick(1s) at 1x advances 1s")
	_check(_approx(scene.get_progress(), 1.0 / 52.0), "progress = time/52")
	var st1: Dictionary = scene.snapshot_state()
	_check(bool(st1["playing"]) and int(st1["stage_index"]) == 0, "still playing in stage 0 at t=1")
	_check(int(st1["count_a"]) > 0 and int(st1["count_b"]) > 0, "strokes completed after 1s")
	_check(_arr_eq(st1["counts_a"] as PackedInt32Array, _expected_counts(pa, scene.time)), "A completed counts match plan at t=1")
	_check(_arr_eq(st1["counts_b"] as PackedInt32Array, _expected_counts(pb, scene.time)), "B completed counts match plan at t=1")

	# monotonic counts over 20 ticks
	var mono := true
	var last_a: int = int(st1["count_a"])
	var last_b: int = int(st1["count_b"])
	for i in 20:
		scene.tick(0.25)
		if int(scene.snapshot_state()["count_a"]) < last_a or int(scene.snapshot_state()["count_b"]) < last_b:
			mono = false
		last_a = int(scene.snapshot_state()["count_a"])
		last_b = int(scene.snapshot_state()["count_b"])
	_check(mono, "stroke counts monotonic non-decreasing")
	_check(_approx(scene.time, 6.0) and scene.get_stage_index() == 1, "reached stage 1 at t=6")

	scene.pause()
	var t_p: float = scene.time
	var c_p: int = int(scene.snapshot_state()["count_a"])
	scene.tick(1.0)
	_check(not scene.playing and _approx(scene.time, t_p), "pause() freezes time")
	_check(int(scene.snapshot_state()["count_a"]) == c_p, "pause() freezes counts")
	_check(scene.ui.play_btn.text == "播放", "UI play button shows 播放 when paused")
	scene.play()
	_check(scene.playing and scene.ui.play_btn.text == "暂停", "play() resumes and UI shows 暂停")
	scene.tick(0.5)
	_check(_approx(scene.time, t_p + 0.5), "play() advances again")
	scene.toggle_play()
	_check(not scene.playing, "toggle_play pauses")
	scene.toggle_play()
	_check(scene.playing, "toggle_play resumes")

	# speeds
	scene.set_time(10.0)
	scene.set_speed_mult(2.0)
	scene.tick(0.5)
	_check(_approx(scene.time, 11.0), "2x: tick(0.5) advances 1.0s")
	scene.set_speed_mult(0.5)
	scene.tick(0.5)
	_check(_approx(scene.time, 11.25), "0.5x: tick(0.5) advances 0.25s")
	scene.set_speed_mult(4.0)
	scene.tick(0.25)
	_check(_approx(scene.time, 12.25), "4x: tick(0.25) advances 1.0s")
	scene.set_speed_mult(99.0)
	_check(_approx(scene.speed_mult, 8.0), "speed clamp max 8.0")
	scene.set_speed_mult(0.0)
	_check(_approx(scene.speed_mult, 0.25), "speed clamp min 0.25")
	scene.set_speed_mult(1.0)
	_check(_approx(scene.speed_mult, 1.0), "speed reset 1.0")

	# stroke speed
	scene.set_stroke_speed(2.0)
	scene.set_time(10.0)
	scene.tick(0.5)
	_check(_approx(scene.time, 11.0), "stroke speed 2x doubles pace")
	scene.set_stroke_speed(0.5)
	scene.tick(0.5)
	_check(_approx(scene.time, 11.25), "stroke speed 0.5x halves pace")
	scene.set_stroke_speed(99.0)
	_check(_approx(scene.stroke_speed, 2.0), "stroke speed clamp max 2.0")
	scene.set_stroke_speed(0.0)
	_check(_approx(scene.stroke_speed, 0.5), "stroke speed clamp min 0.5")
	scene.set_stroke_speed(1.0)

	# width clamp
	scene.set_time(30.0)
	scene.set_width_scale(9.0)
	_check(_approx(scene.width_scale, 2.0) and _approx(scene.canvas_a.width_scale, 2.0), "width scale clamp max 2.0")
	scene.set_width_scale(-3.0)
	_check(_approx(scene.width_scale, 0.5) and _approx(scene.canvas_b.width_scale, 0.5), "width scale clamp min 0.5")
	scene.set_width_scale(1.0)
	_check(_arr_eq(scene.canvas_a.get_counts(), _expected_counts(pa, 30.0)), "width change preserves completed strokes")

	# density clamp + effect
	var base_total_a: int = int(pa["total_strokes"])
	var base_total_b: int = int(pb["total_strokes"])
	var base_detail_b: int = int(((pb["sts"][4]) as Array).size())
	scene.set_time(26.0)
	scene.set_density(9.0)
	_check(_approx(scene.density, 1.5), "density clamp max 1.5")
	_check(int(scene.plan_b["total_strokes"]) > base_total_b and int(scene.plan_a["total_strokes"]) > base_total_a, "density 1.5 increases stroke totals")
	_check(int((scene.plan_b["sts"][4] as Array).size()) > base_detail_b, "density 1.5 increases B detail strokes")
	_check(_arr_eq(scene.canvas_a.get_counts(), _expected_counts(scene.plan_a, 26.0)), "density rebuild keeps A counts consistent at t=26")
	_check(_approx(scene.time, 26.0), "density rebuild preserves time")
	scene.set_density(0.01)
	_check(_approx(scene.density, 0.5), "density clamp min 0.5")
	_check(int(scene.plan_b["total_strokes"]) < base_total_b, "density 0.5 decreases B totals")
	scene.set_density(1.0)
	_check(int(scene.plan_b["total_strokes"]) == base_total_b and int(scene.plan_a["total_strokes"]) == base_total_a, "density 1.0 restores totals")

	# theme
	scene.set_time(26.0)
	var ink_before: Color = scene.plan_a["ink"]
	var cnt_before: int = int(scene.plan_a["total_strokes"])
	scene.set_theme(1)
	_check(scene.theme_index == 1 and scene.plan_a["ink"] != ink_before, "theme switch changes ink colour")
	_check(_approx(scene.time, 26.0) and int(scene.plan_a["total_strokes"]) == cnt_before, "theme switch preserves time & counts")
	_check(_arr_eq(scene.canvas_b.get_counts(), _expected_counts(scene.plan_b, 26.0)), "theme switch recomputes B geometry")
	scene.set_theme(9)
	_check(scene.theme_index == 2 and bool(scene.plan_a["dark_paper"]), "theme clamp max -> night paper (dark)")
	scene.set_theme(-4)
	_check(scene.theme_index == 0 and not bool(scene.plan_a["dark_paper"]), "theme clamp min -> warm paper")
	scene.set_theme(2)
	scene.set_theme(0)

	# cursor
	scene.set_show_cursor(false)
	_check(not scene.show_cursor and not scene.canvas_a.show_cursor and scene.ui.cursor_btn.text == "笔刷指示：关", "cursor toggle off")
	scene.toggle_cursor()
	_check(scene.show_cursor and scene.canvas_b.show_cursor and scene.ui.cursor_btn.text == "笔刷指示：开", "cursor toggle on")

	# --- 4. seek / stage jump / active stroke ------------------------------
	scene.seek_progress(0.5)
	_check(_approx(scene.time, 26.0) and scene.get_stage_index() == 3, "seek_progress(0.5) -> t=26 stage 3")
	_check(_arr_eq(scene.canvas_a.get_counts(), _expected_counts(scene.plan_a, 26.0)), "seek: A counts exact at 26s")
	_check(_arr_eq(scene.canvas_b.get_counts(), _expected_counts(scene.plan_b, 26.0)), "seek: B counts exact at 26s")
	var st26: Dictionary = scene.snapshot_state()
	_check(int(st26["active_a"]) >= 1 and int(st26["active_b"]) >= 1, "active stroke present mid-stage at t=26")
	var ai: Dictionary = scene.canvas_a.get_active_info()
	_check(int(ai.get("stage", -1)) == 3, "A active stroke belongs to stage 3")
	_check(float(ai.get("head", -1.0)) > 0.0 and float(ai.get("head", 2.0)) < 1.0, "A active head in (0,1)")
	var apos: Vector2 = ai.get("pos", Vector2(-1, -1))
	_check(apos.x >= 0.0 and apos.x <= 1000.0 and apos.y >= 0.0 and apos.y <= 1000.0, "A active position inside design box")
	_check((ai.get("tangent", Vector2.ZERO) as Vector2).length() > 0.5, "A active tangent is unit-ish")
	_check(float(ai.get("stroke_width", 0.0)) > 0.0, "A active info carries stroke width")

	scene.seek_progress(0.0)
	_check(_approx(scene.time, 0.0) and int(scene.snapshot_state()["count_a"]) == 0 and int(scene.snapshot_state()["count_b"]) == 0, "seek to 0 clears strokes")
	var st_zero: Dictionary = scene.snapshot_state()
	_check(int(st_zero["active_a"]) == 1 and _approx(float(scene.canvas_a.get_active_info().get("head", -1.0)), 0.0), "t=0 has first active stroke at head 0")

	scene.seek_progress(1.0)
	var st_end: Dictionary = scene.snapshot_state()
	_check(bool(st_end["finished"]) and not bool(st_end["playing"]), "seek(1.0) finishes and stops")
	_check(_approx(scene.time, 52.0) and int(st_end["stage_index"]) == 5, "t=52 stage 5 终稿对照")
	_check(_arr_eq(st_end["counts_a"] as PackedInt32Array, _expected_counts(scene.plan_a, 52.0)), "end: all A strokes completed")
	_check(_arr_eq(st_end["counts_b"] as PackedInt32Array, _expected_counts(scene.plan_b, 52.0)), "end: all B strokes completed")
	_check(int(st_end["active_a"]) == 0 and int(st_end["active_b"]) == 0, "no active stroke at final hold")
	_check(scene.ui.stage_big.text == "终稿对照", "UI stage label shows 终稿对照 at end")
	scene.tick(1.0)
	_check(_approx(scene.time, 52.0), "tick at end is a no-op (final freeze)")
	scene.play()
	_check(_approx(scene.time, 0.0) and scene.playing and not scene.finished, "play() at end restarts")

	# stage jumps
	_baseline()
	scene.jump_to_stage(2)
	_check(_approx(scene.time, 15.0) and scene.get_stage_index() == 2, "jump_to_stage(2) -> t=15")
	var exp15 := _expected_counts(scene.plan_a, 15.0)
	_check(exp15[2] == 0 and exp15[0] > 0 and exp15[1] > 0, "at t=15 sketch+line done, base not started")
	_check(_arr_eq(scene.canvas_a.get_counts(), exp15), "jump counts match plan")
	scene.jump_to_stage(5)
	_check(_approx(scene.time, 49.0) and scene.get_stage_index() == 5, "jump_to_stage(5) -> t=49 hold")
	_check(int(scene.snapshot_state()["count_a"]) == int(scene.plan_a["total_strokes"]), "hold start has all A strokes")
	_check(int(scene.snapshot_state()["active_a"]) == 0, "hold start has no active stroke")
	scene.jump_to_stage(99)
	_check(scene.get_stage_index() == 5, "jump_to_stage clamps high")
	scene.jump_to_stage(-7)
	_check(_approx(scene.time, 0.0) and scene.get_stage_index() == 0, "jump_to_stage clamps low")
	scene.set_time(999.0)
	_check(_approx(scene.time, 52.0) and scene.finished, "set_time clamps high to 52")
	scene.set_time(-5.0)
	_check(_approx(scene.time, 0.0) and not scene.finished, "set_time clamps low to 0")
	scene.set_time(33.0)
	_check(scene.get_stage_index() == 4, "t=33 enters stage 4 深入刻画")
	scene.set_time(32.99)
	_check(scene.get_stage_index() == 3, "t=32.99 still stage 3 明暗塑造")
	scene.set_time(49.0)
	_check(scene.get_stage_index() == 5, "t=49 enters stage 5 hold")

	# active stroke at detail mid
	scene.set_time(40.0)
	_check(int(scene.snapshot_state()["active_a"]) == 1 and int(scene.snapshot_state()["active_b"]) == 1, "detail mid: one active stroke per scheme")
	_check(int(scene.canvas_b.get_active_info().get("stage", -1)) == 4, "B active stroke in detail stage")
	var act_before: int = int(scene.snapshot_state()["count_a"])
	scene.set_view_mode("A")
	scene.set_view_mode("split")
	_check(int(scene.snapshot_state()["count_a"]) == act_before, "view switching keeps stroke counts")

	# --- 5. view modes ------------------------------------------------------
	scene.set_time(26.0)
	scene.pause()
	scene.set_view_mode("A")
	var sv: Dictionary = scene.snapshot_state()
	_check(str(sv["view_mode"]) == "A" and bool(sv["visible_a"]) and not bool(sv["visible_b"]), "view A hides B")
	_check(scene.canvas_a.position.distance_to(Vector2(406, 110)) < 0.01 and _approx(scene.canvas_a.scale.x, 0.468), "view A canvas centred at single rect")
	scene.set_view_mode("B")
	sv = scene.snapshot_state()
	_check(str(sv["view_mode"]) == "B" and not bool(sv["visible_a"]) and bool(sv["visible_b"]), "view B hides A")
	_check(scene.canvas_b.position.distance_to(Vector2(406, 110)) < 0.01, "view B canvas centred at single rect")
	scene.set_view_mode("split")
	sv = scene.snapshot_state()
	_check(str(sv["view_mode"]) == "split" and bool(sv["visible_a"]) and bool(sv["visible_b"]), "view split shows both")
	_check(scene.canvas_a.position.distance_to(Vector2(86, 110)) < 0.01 and scene.canvas_b.position.distance_to(Vector2(726, 110)) < 0.01, "split rects positioned left/right")
	scene.set_view_mode("nope")
	_check(str(scene.snapshot_state()["view_mode"]) == "split", "invalid view mode ignored")

	# --- 6. UI wiring (signal emissions) ------------------------------------
	_baseline()
	scene.ui.play_btn.pressed.emit()
	_check(scene.playing, "UI play button starts playback")
	scene.ui.play_btn.pressed.emit()
	_check(not scene.playing, "UI play button pauses playback")
	scene.set_time(20.0)
	scene.ui.replay_btn.pressed.emit()
	_check(scene.playing and _approx(scene.time, 0.0), "UI replay button restarts from 0")
	scene.pause()
	scene.ui.speed_btns[2.0].pressed.emit()
	_check(_approx(scene.speed_mult, 2.0), "UI speed button 2x wired")
	scene.ui.speed_btns[1.0].pressed.emit()
	scene.ui.stage_btns[4].pressed.emit()
	_check(_approx(scene.time, 33.0) and scene.get_stage_index() == 4, "UI stage chip jump wired")
	scene.ui.view_btns["A"].pressed.emit()
	_check(scene.view_mode == "A", "UI view button wired")
	scene.ui.view_btns["split"].pressed.emit()
	scene.ui.cursor_btn.pressed.emit()
	_check(not scene.show_cursor, "UI cursor button toggles indicator")
	scene.ui.cursor_btn.pressed.emit()
	scene.ui.theme_btns[1].pressed.emit()
	_check(scene.theme_index == 1, "UI theme button wired")
	scene.ui.theme_btns[0].pressed.emit()
	_check(scene.theme_index == 0, "UI theme button back to warm paper")
	scene.ui.slider_speed.value = 1.5
	_check(_approx(scene.stroke_speed, 1.5), "slider stroke speed wired")
	scene.ui.slider_width.value = 1.25
	_check(_approx(scene.width_scale, 1.25), "slider stroke width wired")
	scene.ui.slider_density.value = 1.2
	_check(_approx(scene.density, 1.2), "slider stroke density wired")
	scene.ui._on_scrub(0.25)
	_check(_approx(scene.time, 13.0) and scene.get_stage_index() == 1, "scrubber callback seeks to 25%")
	scene.ui._on_stage(5)
	_check(_approx(scene.time, 49.0), "UI stage callback jumps to hold")
	scene.set_time(28.0)
	_check(scene.ui.stage_big.text == "04 明暗塑造" and scene.ui.time_label.text == "00:28 / 00:52", "UI stage/time labels update at t=28")
	_check(scene.ui.val_speed.text.begins_with("×") and scene.ui.val_width.text.begins_with("×") and scene.ui.val_density.text.begins_with("×"), "slider value labels formatted")
	_baseline()

	# --- 7. geometry builder ------------------------------------------------
	var synth := {
		"pts": PackedVector2Array([Vector2(100, 100), Vector2(300, 100), Vector2(500, 100)]),
		"color": Color(0.8, 0.2, 0.2),
		"width": 8.0,
		"alpha": 1.0,
		"taper": 0.0,
		"kind": "line",
	}
	var g1 := StrokeGeo.build_one(synth, 1.0, 1.0)
	var g2 := StrokeGeo.build_one(synth, 2.0, 1.0)
	var gh := StrokeGeo.build_one(synth, 1.0, 0.5)
	_check(g1.indices.size() > 0 and g1.indices.size() % 3 == 0, "ribbon indices are triangles")
	_check(g1.points.size() == g1.colors.size() and g1.points.size() == g1.uvs.size(), "ribbon arrays parallel")
	_check(gh.indices.size() < g1.indices.size(), "partial stroke has less geometry")
	_check(gh.points.size() > 0, "partial stroke non-empty")
	var mid_i := (g1.points.size() / 4) * 2
	var d1 := g1.points[mid_i].distance_to(g1.points[mid_i + 1])
	var d2 := g2.points[mid_i].distance_to(g2.points[mid_i + 1])
	_check(absf(d1 - 8.0) < 0.05, "taper 0 ribbon width equals stroke width (got %.2f)" % d1)
	_check(absf(d2 - 16.0) < 0.05, "width_scale 2.0 doubles ribbon width (got %.2f)" % d2)
	var ap: Dictionary = StrokeGeo.arc_point(synth["pts"], 0.5)
	_check((ap["pos"] as Vector2).distance_to(Vector2(300, 100)) < 0.5, "arc_point(0.5) lands mid-polyline")
	var grad := synth.duplicate()
	grad["col2"] = Color(0.1, 0.2, 0.9)
	var gg := StrokeGeo.build_one(grad, 1.0, 1.0)
	_check(gg.colors[0] != gg.colors[gg.colors.size() - 1], "col2 gradient changes vertex colours")
	var fill_stroke := {
		"pts": PackedVector2Array([Vector2(100, 100), Vector2(500, 100)]),
		"color": Color(0.5, 0.5, 0.5),
		"width": 40.0,
		"alpha": 1.0,
		"taper": 0.0,
		"kind": "fill",
	}
	var gf := StrokeGeo.build_one(fill_stroke, 1.0, 1.0)
	_check(gf.uvs[0].y < 0.0, "fill ribbons flagged via negative UV.y")
	_check(g1.uvs[0].y >= 0.0, "line ribbons keep positive UV.y")

	# plan-based geometry batch for both schemes
	for scheme in ["A", "B"]:
		var plan: Dictionary = scene.plan_a if scheme == "A" else scene.plan_b
		var arr: Array = plan["sts"][4]
		var gb := StrokeGeo.build_batch(arr, 0, mini(40, arr.size()), 1.0)
		_check(gb.indices.size() > 0 and gb.indices.size() % 3 == 0, "%s detail batch builds triangles" % scheme)
		_check(gb.points.size() == gb.colors.size() and gb.points.size() == gb.uvs.size(), "%s batch arrays parallel" % scheme)

	# --- 8. end state: geometry + coarse CPU pixel coverage -----------------
	scene.set_time(52.0)
	var se: Dictionary = scene.snapshot_state()
	_check(int(se["triangles_a"]) > 10000 and int(se["triangles_b"]) > 10000, "final triangle counts > 10k each (A=%d B=%d)" % [int(se["triangles_a"]), int(se["triangles_b"])])
	_check(int(se["triangles_a"]) < 200000 and int(se["triangles_b"]) < 200000, "final triangle counts within budget")
	var cov_a0 := _coverage(scene.plan_a, 0.0)
	var cov_b0 := _coverage(scene.plan_b, 0.0)
	var cov_a10 := _coverage(scene.plan_a, 10.0)
	var cov_b10 := _coverage(scene.plan_b, 10.0)
	var cov_af := _coverage(scene.plan_a, 52.0)
	var cov_bf := _coverage(scene.plan_b, 52.0)
	_check(_approx(cov_a0, 0.0) and _approx(cov_b0, 0.0), "empty canvas coverage at t=0 is 0")
	_check(cov_a10 > 0.15 and cov_b10 > 0.15, "early (t=10) coverage non-trivial (A=%.3f B=%.3f)" % [cov_a10, cov_b10])
	_check(cov_af > cov_a10 + 0.08 and cov_bf > cov_b10 + 0.08, "final coverage grows over early (A=%.3f B=%.3f)" % [cov_af, cov_bf])
	_check(cov_af > 0.35 and cov_bf > 0.35, "final raster coverage non-empty (A=%.3f B=%.3f)" % [cov_af, cov_bf])
	_check(cov_af < 0.95 and cov_bf < 0.95, "final coverage leaves paper margin (A=%.3f B=%.3f)" % [cov_af, cov_bf])
	_check(scene.ui.name_a.text.ends_with(" 笔") and scene.ui.name_b.text.ends_with(" 笔"), "final UI count labels show 笔")
	_check(scene.ui.name_a.text.replace(",", "") == "%d 笔" % int(se["total_a"]), "final UI count A equals total")
	_check(scene.ui.name_b.text.replace(",", "") == "%d 笔" % int(se["total_b"]), "final UI count B equals total")
	_check(bool(se["finished"]) and not bool(se["playing"]), "final state is frozen")

	# --- 9. determinism of a full rebuild -----------------------------------
	scene.set_density(1.0)
	scene.set_theme(0)
	scene.set_time(26.0)
	var counts_snap_a: PackedInt32Array = scene.canvas_a.get_counts()
	scene.set_density(1.0)
	scene.set_theme(0)
	_check(_arr_eq(scene.canvas_a.get_counts(), counts_snap_a), "rebuild with same params is idempotent")

	print("PAINT_PROCESS_SMOKE_DONE checks=%d failures=%d" % [checks, failures])
	if failures == 0:
		print("PAINT_PROCESS_SMOKE_OK checks=%d failures=0" % checks)
		quit(0)
	else:
		printerr("PAINT_PROCESS_SMOKE_FAIL checks=%d failures=%d" % [checks, failures])
		quit(1)
