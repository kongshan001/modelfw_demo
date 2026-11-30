extends SceneTree
## 真实 GPU 帧率采样：SubViewport 离屏渲染（真实 OpenGL 设备），full render @720p / 1080p 与纯模型 @720p。
## 用法：godot --path . --disable-vsync -s tools/probe_forest_stream.gd
## 输出：docs/fps.txt；末行 FOREST_STREAM_FPS_OK / FOREST_STREAM_FPS_LOW

const OUT := "res://docs/fps.txt"
const SIZES := [Vector2i(1280, 720), Vector2i(1920, 1080)]

var _report: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	for size in SIZES:
		await _measure("%dx%d" % [size.x, size.y], size, true)
		if size == Vector2i(1280, 720):
			await _measure("1280x720_base_mesh", size, false)
	_write_report()
	for line in _report:
		print(line)
	var ok := false
	for line in _report:
		if line.begins_with("full_1280x720") and line.contains("avg_fps="):
			var idx := line.find("avg_fps=")
			var fps := float(line.substr(idx + 8).split(" ")[0])
			ok = fps >= 30.0
	print("FOREST_STREAM_FPS_OK" if ok else "FOREST_STREAM_FPS_LOW")
	quit(0 if ok else 1)


func _measure(label: String, size: Vector2i, full: bool) -> void:
	var vp := SubViewport.new()
	vp.size = size
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	root.add_child(vp)
	var main = load("res://scenes/main.tscn").instantiate()
	vp.add_child(main)
	await _wait(45)
	main.demo_set_hud_visible(false)
	main.demo_set_overlay("", false)
	main.demo_set_mode(full)
	main.demo_set_layers_all(true)
	main.demo_set_time(15.5)
	main.demo_set_view(33.0, 25.0, 24.0, Vector3(0.4, 1.45, 1.6))
	await _wait(30)
	var times: Array[float] = []
	var last := Time.get_ticks_usec()
	for i in 150:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		if i >= 20:
			times.append(float(now - last) / 1000.0)
		last = now
	var total := 0.0
	var mn := 1e9
	var mx := 0.0
	for t in times:
		total += t
		mn = minf(mn, t)
		mx = maxf(mx, t)
	var sorted: Array[float] = times.duplicate()
	sorted.sort()
	var avg_ms := total / maxf(1.0, float(times.size()))
	var median: float = sorted[sorted.size() / 2]
	var p95: float = sorted[int(float(sorted.size()) * 0.95)]
	var draws := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var tris := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var line := "full_%s: avg_fps=%.1f avg_ms=%.2f median_ms=%.2f p95_ms=%.2f min_ms=%.2f max_ms=%.2f draws=%d tris=%d" % [
		label, 1000.0 / maxf(0.001, avg_ms), avg_ms, median, p95, mn, mx, draws, tris
	]
	if not full:
		line = line.replace("full_", "base_")
	_report.append(line)
	print("SAMPLE ", line)
	vp.queue_free()
	await _wait(4)


func _wait(frames: int) -> void:
	for _i in range(frames):
		await process_frame


func _write_report() -> void:
	var f := FileAccess.open(ProjectSettings.globalize_path(OUT), FileAccess.WRITE)
	if f == null:
		return
	f.store_line("溪湾 · 渲染对照 — 真实 GPU 帧率")
	f.store_line("renderer: Mobile / Vulkan (Forward Mobile)")
	f.store_line("gpu: %s" % RenderingServer.get_video_adapter_name())
	f.store_line("cpu: %s" % OS.get_processor_name())
	f.store_line("vsync: off / Engine.max_fps=0 / SubViewport UPDATE_ALWAYS")
	f.store_line("quality: MSAA 2x @<1600px width, disabled @>=1600px; shadow map 1024; post DOF 4 taps")
	for line in _report:
		f.store_line(line)
	f.close()
