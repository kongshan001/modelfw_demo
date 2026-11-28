extends SceneTree

## QA-only probe (T-20261127-021). Test tool only; not used at runtime.
## A) HUD button hit sizes at 1280x720 design scale
## B) per-unit visual node / MeshInstance counts (P0-5 "no per-unit Node")
## C) walk foot-slide measurement at d=56m (brief: support foot <=2px)
## Run: godot --headless --path godot-legion-td -s tools/qa_t021_anim_ui.gd

var game
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, label: String, detail: String = "") -> void:
	checks += 1
	if ok:
		print("PASS  ", label, (("  [" + detail + "]") if detail != "" else ""))
	else:
		failures += 1
		printerr("FAIL  ", label, (("  [" + detail + "]") if detail != "" else ""))


func count_nodes(n: Node, out: Dictionary) -> void:
	out["nodes"] += 1
	if n is MeshInstance3D:
		out["mesh_instances"] += 1
	if n is Label3D:
		out["labels"] += 1
	for c in n.get_children():
		count_nodes(c, out)


func _run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for i in 6:
		await process_frame
	game.start_run(20261127)
	game.simulate(0.1)
	game.ui.queue_redraw()
	await process_frame
	await process_frame

	# A) buttons
	var min_w := 9999.0
	var min_h := 9999.0
	var below32 := 0
	var below44 := 0
	var total := 0
	var small: Array[String] = []
	var below44_ids: Array[String] = []
	for b in game.ui._buttons:
		var r: Rect2 = b.rect
		total += 1
		min_w = minf(min_w, r.size.x)
		min_h = minf(min_h, r.size.y)
		if r.size.x < 32.0 or r.size.y < 32.0:
			below32 += 1
			small.append("%s=%.0fx%.0f" % [b.id, r.size.x, r.size.y])
		if r.size.x < 44.0 or r.size.y < 44.0:
			below44 += 1
			below44_ids.append("%s=%.0fx%.0f" % [b.id, r.size.x, r.size.y])
	check(total > 0, "HUD 按钮可枚举", "n=%d" % total)
	check(below32 == 0, "720p 点击区 ≥32px（设计坐标 = 720 物理）",
		"min=%.1fx%.1f below32=%d below44=%d" % [min_w, min_h, below32, below44])
	print("BUTTONS total=%d min_w=%.1f min_h=%.1f below32=%d below44=%d" % [
		total, min_w, min_h, below32, below44])
	print("BUTTONS_SMALL32 ", ", ".join(small))
	print("BUTTONS_SMALL44 ", ", ".join(below44_ids))

	# B) per-unit visual node counts
	var counts := {}
	for unit in game.units:
		var c := {"nodes": 0, "mesh_instances": 0, "labels": 0}
		count_nodes(unit.model, c)
		counts["unit_" + unit.kind] = c
	var enemy = game.debug_spawn_enemy("crawler", 0, Vector3(0, 0, 20), 1.0, 0.0, 0.0)
	var ec := {"nodes": 0, "mesh_instances": 0, "labels": 0}
	count_nodes(enemy.model, ec)
	counts["enemy_crawler"] = ec
	print("NODE_COUNTS ", JSON.stringify(counts))
	check(int(counts["unit_guard"]["mesh_instances"]) > 1,
		"单位视觉仍是多 MeshInstance 子节点（P0-5 硬约束）",
		"guard nodes=%d meshes=%d" % [counts["unit_guard"]["nodes"], counts["unit_guard"]["mesh_instances"]])

	# C) walk foot slide at 56m, isolated unit on open ground, only moving frames
	game.start_run(20261127)
	game.simulate(0.05)
	game.debug_lock_camera = true
	var guard = game.debug_spawn_unit("guard", Vector3(-10, 0, 12))
	game.world.set_camera(Vector3(0, 0, 12), 56.0)
	game.clear_selection()
	game.selected_units.append(guard)
	guard.set_selected(true)
	guard.command_move(Vector3(10, 0, 12))
	var leg: Node3D = guard.model.get_node_or_null("Hips/LegL")
	check(leg != null, "找到左腿节点", str(leg))
	if leg != null:
		var prev_foot: Vector2 = Vector2.INF
		var prev_body: Vector2 = Vector2.INF
		var step := 1.0 / 60.0
		var foot_px: Array[float] = []
		var body_px: Array[float] = []
		var foot_speeds: Array[float] = []
		var body_speeds: Array[float] = []
		var prev_world: Vector3 = Vector3.INF
		var prev_body_world: Vector3 = Vector3.INF
		var frames := 0
		while frames < 120:
			game.simulate(step)
			frames += 1
			# foot bottom in world (leg pivot at hip, foot ~1.0m below in local Y)
			var fw: Vector3 = leg.to_global(Vector3(0, -0.95, 0.14))
			var bw: Vector3 = guard.global_position
			var fs: Vector2 = game.world.world_to_screen(fw)
			var bs: Vector2 = game.world.world_to_screen(bw + Vector3(0, 0.8, 0))
			if prev_foot != Vector2.INF:
				foot_px.append(fs.distance_to(prev_foot))
				body_px.append(bs.distance_to(prev_body))
			if prev_world != Vector3.INF:
				var d: Vector2 = Vector2(fw.x - prev_world.x, fw.z - prev_world.z)
				foot_speeds.append(d.length() / step)
			if prev_body_world != Vector3.INF:
				var db: Vector2 = Vector2(bw.x - prev_body_world.x, bw.z - prev_body_world.z)
				body_speeds.append(db.length() / step)
			prev_foot = fs
			prev_body = bs
			prev_world = fw
			prev_body_world = bw
		var min_fs := 9999.0
		var max_fs := 0.0
		var sum_fs := 0.0
		for v in foot_speeds:
			min_fs = minf(min_fs, v)
			max_fs = maxf(max_fs, v)
			sum_fs += v
		var min_px := 9999.0
		var max_px := 0.0
		for v in foot_px:
			min_px = minf(min_px, v)
			max_px = maxf(max_px, v)
		var min_bpx := 9999.0
		var max_bpx := 0.0
		for v in body_px:
			min_bpx = minf(min_bpx, v)
			max_bpx = maxf(max_bpx, v)
		print("FOOT_SLIDE foot_world_speed min=%.3f max=%.3f avg=%.3f m/s" % [
			min_fs, max_fs, sum_fs / maxf(1.0, foot_speeds.size())])
		print("FOOT_SLIDE foot_screen_delta min=%.3f max=%.3f px/frame" % [min_px, max_px])
		print("FOOT_SLIDE body_screen_delta min=%.3f max=%.3f px/frame" % [min_bpx, max_bpx])
		# A planted support foot should stay near 0 m/s for ~0.2s (12 frames @60fps).
		var run := 0
		var best_run := 0
		var best_start := -1
		var best_start_i := -1
		var moving_avg := 0.0
		var moving_n := 0
		for i in foot_speeds.size():
			if body_speeds[i] > 1.0:
				moving_avg += body_speeds[i]
				moving_n += 1
			if foot_speeds[i] < 0.35 and body_speeds[i] > 1.0:
				if run == 0:
					best_start_i = i
				run += 1
				if run > best_run:
					best_run = run
					best_start = best_start_i
			else:
				run = 0
		print("FOOT_SLIDE body_world_speed avg_moving=%.3f m/s moving_frames=%d/%d" % [
			moving_avg / maxf(1.0, moving_n), moving_n, body_speeds.size()])
		print("FOOT_SLIDE near_zero_runs longest=%d frames (%.3fs) start=%d" % [
			best_run, best_run / 60.0, best_start])
		var stance_px := 0.0
		if best_run > 0 and best_start >= 0:
			for i in range(best_start, mini(best_start + best_run, foot_px.size())):
				stance_px += foot_px[i]
		print("FOOT_SLIDE stance_window_total_px=%.3f" % stance_px)
		check(best_run >= 6, "行走存在持续支撑脚相位（≥0.1s 世界速度≈0）",
			"longest=%d frames (%.3fs)" % [best_run, best_run / 60.0])
		check(stance_px <= 2.0,
			"支撑脚窗口屏幕位移 ≤2px（brief P1-2）",
			"stance_px=%.3f run=%d" % [stance_px, best_run])

	print("QA_ANIM_UI_CHECKS=%d FAILURES=%d" % [checks, failures])
	if failures == 0:
		print("LEGION_TD_QA_ANIM_UI_OK")
		quit(0)
	else:
		printerr("LEGION_TD_QA_ANIM_UI_FAILED")
		quit(1)
