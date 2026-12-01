extends SceneTree

# T-20261201-012 第一步探针：先验证交互雾的仿真管线在本机 GL Compatibility 可行，再定架构。
# 验证项：
#   1) 两个 SubViewport 乒乓（A↔B，每帧只渲染一个，避免同帧读写反馈）；
#   2) vec4 数组 uniform（PackedVector4Array）可设置并被着色器读到；
#   3) 半拉格朗日回溯 + 交互推力会改变密度；移除交互后密度向基准噪声回弹；
#   4) headless 下 viewport 读回能力（dummy renderer 预期不可读）。
# 用法：
#   godot --path godot-interactive-ground-fog --resolution 1280x720 -s tools/probe_sim_pipeline.gd
#   godot --headless --path godot-interactive-ground-fog -s tools/probe_sim_pipeline.gd

const RES := 128
const WORLD := 48.0
const STEPS_READ := 45
const STEPS_RECOVER := 150

var _vps: Array[SubViewport] = []
var _rects: Array[ColorRect] = []
var _current := 0
var _frame := 0


func _initialize() -> void:
	_run()


func _make_vp(index: int) -> void:
	var vp := SubViewport.new()
	vp.name = "SimProbe%d" % index
	vp.size = Vector2i(RES, RES)
	vp.disable_3d = true
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.msaa_2d = Viewport.MSAA_DISABLED
	root.add_child(vp)
	var rect := ColorRect.new()
	rect.size = Vector2(RES, RES)
	rect.position = Vector2.ZERO
	var mat := ShaderMaterial.new()
	mat.shader = load("res://tools/probe_sim.gdshader")
	rect.material = mat
	vp.add_child(rect)
	_vps.append(vp)
	_rects.append(rect)


func _step(movers: PackedVector4Array, mover_count: int, dt: float, relax: float,
		seed: bool) -> void:
	var target := 1 - _current
	var mat: ShaderMaterial = _rects[target].material
	mat.set_shader_parameter("u_prev", _vps[_current].get_texture())
	mat.set_shader_parameter("u_dt", dt)
	mat.set_shader_parameter("u_time", float(_frame) * dt)
	mat.set_shader_parameter("u_relax", relax)
	mat.set_shader_parameter("u_seed", 1.0 if seed else 0.0)
	mat.set_shader_parameter("u_movers", movers)
	mat.set_shader_parameter("u_mover_count", mover_count)
	_vps[target].render_target_update_mode = SubViewport.UPDATE_ONCE
	await process_frame
	await process_frame
	_vps[target].render_target_update_mode = SubViewport.UPDATE_DISABLED
	_current = target
	_frame += 1


func _read_mean() -> Array:
	if DisplayServer.get_name() == "headless":
		return []
	var img := _vps[_current].get_texture().get_image()
	if img == null or img.is_empty():
		return []
	img.convert(Image.FORMAT_RGBA8)
	var center_sum := 0.0
	var center_n := 0
	var corner_sum := 0.0
	var corner_n := 0
	for y in RES:
		for x in RES:
			var b := img.get_pixel(x, y).b
			var dx := float(x) / RES - 0.5
			var dy := float(y) / RES - 0.5
			if dx * dx + dy * dy < 0.015:
				center_sum += b
				center_n += 1
			elif dx * dx + dy * dy > 0.14:
				corner_sum += b
				corner_n += 1
	return [center_sum / max(center_n, 1), corner_sum / max(corner_n, 1)]


func _run() -> void:
	_make_vp(0)
	_make_vp(1)
	var movers := PackedVector4Array()
	movers.resize(4)
	var headless := DisplayServer.get_name() == "headless"
	var dt := 1.0 / 60.0

	# 种子帧：直接把基准噪声写入两张贴图，避免首帧黑屏/长收敛。
	for i in 3:
		await _step(movers, 0, dt, 0.5, true)
		await _step(movers, 0, dt, 0.5, true)

	# 无交互基线。
	for i in 30:
		await _step(movers, 0, dt, 0.5, false)

	var base_read := await _read_mean()
	var readback := not base_read.is_empty()

	# 中心放一个半径 6m、强度 2.5 的推动体，持续 45 帧。
	movers[0] = Vector4(0.5, 0.5, 6.0, 2.5)
	for i in STEPS_READ:
		await _step(movers, 1, dt, 0.5, false)
	var pushed_read := await _read_mean()

	# 移除推动体，恢复速度 1.2/s，观察中心是否回到基准附近。
	movers[0] = Vector4(0.5, 0.5, 0.0, 0.0)
	for i in STEPS_RECOVER:
		await _step(movers, 0, dt, 1.2, false)
	var recovered_read := await _read_mean()

	var shader: Shader = load("res://tools/probe_sim.gdshader")
	var code := shader.code
	var has_movers := code.contains("u_movers")
	var has_prev := code.contains("u_prev")
	print("SIM_PROBE headless=%s readback=%s frame=%d mover_array=%s prev_sampler=%s" % [
			str(headless), str(readback), _frame, str(has_movers), str(has_prev)])
	if readback:
		var base_c := float(base_read[0])
		var push_c := float(pushed_read[0])
		var rec_c := float(recovered_read[0])
		var base_edge := float(base_read[1])
		var push_edge := float(pushed_read[1])
		print("SIM_PROBE density center base=%.3f pushed=%.3f recovered=%.3f edge base=%.3f pushed=%.3f" % [
				base_c, push_c, rec_c, base_edge, push_edge])
		var interacted := absf(push_c - base_c) > 0.01 or absf(push_edge - base_edge) > 0.01
		var recovered := absf(rec_c - base_c) < absf(push_c - base_c) + 0.001
		if not interacted:
			printerr("SIM_PIPELINE_PROBE_FAIL interaction did not change density")
			quit(1)
			return
		if not recovered:
			printerr("SIM_PIPELINE_PROBE_FAIL density did not recover")
			quit(1)
			return
		print("SIM_PIPELINE_PROBE_OK readback=%s center_push_delta=%.3f recovered=%.3f" % [
				str(readback), push_c - base_c, rec_c])
	else:
		# Headless/dummy renderer 不能读回像素；这里只证明管线与 uniform 接线没有错误。
		if headless:
			print("SIM_PIPELINE_PROBE_OK readback=false (headless dummy renderer, pixel checks skipped)")
			quit(0)
			return
		printerr("SIM_PIPELINE_PROBE_FAIL readback unavailable on real GPU")
		quit(1)
		return
	quit(0)
