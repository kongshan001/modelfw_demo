extends SceneTree

# Real-GPU autoplay check: run the default 1x autoplay from 0 to the final frame.
# Usage: godot --path godot-paint-process --resolution 1280x720 -s tools/autoplay_check.gd

func _initialize() -> void:
	_run()


func _run() -> void:
	var scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	var t0 := Time.get_ticks_msec()
	while not scene.finished and Time.get_ticks_msec() - t0 < 90000:
		await process_frame
	var wall := float(Time.get_ticks_msec() - t0) / 1000.0
	var pa: int = scene.canvas_a.get_total_completed()
	var pb: int = scene.canvas_b.get_total_completed()
	print("AUTOPLAY finished=%s time=%.2f wall=%.1fs counts=%d/%d totals=%d/%d" % [
		str(scene.finished), float(scene.time), wall, pa, pb,
		int(scene.plan_a["total_strokes"]), int(scene.plan_b["total_strokes"])])
	var ok: bool = scene.finished and pa == int(scene.plan_a["total_strokes"]) and pb == int(scene.plan_b["total_strokes"])
	if ok:
		print("PAINT_PROCESS_AUTOPLAY_OK")
		quit(0)
	else:
		printerr("PAINT_PROCESS_AUTOPLAY_FAIL")
		quit(1)
