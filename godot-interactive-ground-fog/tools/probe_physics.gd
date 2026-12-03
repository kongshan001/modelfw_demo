extends SceneTree

# 真实 GPU 物理探针（T-20261202-001）：独立驱动两套 FogSim（有 mover / 无 mover 参考场），
# 量测 2/5/8 m/s 三档尾流长度 / 涡街数量 / 最大涡量 / 寿命 / 恢复时间，并验证转向不对称。
# 两套仿真从同一 t=0 / seed 同步推进，逐像素差即尾流亏损，避免基准噪声的空间/时间漂移。
# 用法：godot --path godot-interactive-ground-fog --resolution 1280x720 -s tools/probe_physics.gd
# 末行输出 GROUND_FOG_PHYSICS_PROBE_OK。

const FogSimScript = preload("res://scripts/fog_sim.gd")
const DT := 1.0 / 60.0
const RUN_TIME := 5.0
const SPEEDS := [2.0, 5.0, 8.0]
const LANE_Z := 0.0
const MOVER_RADIUS := 2.8
const START_X := -20.0
const MAX_RECOVERY := 24.0
const CURL_THRESHOLD := 1.2
const BLOB_MIN_AREA := 10
# T-20261203-007（M）：尾流为浅长尾（视觉 ΔL* −5…−8，密度亏损 ~4–6%）；
# S 的 10% 强尾口径按 M 重标 4%，仍要求长度/涡量随速度单调。
const WAKE_AGE_LEN := 0.10
const RECOVER_FRACTION := 0.02   # M：亏损 ≤2% 视为回填完成（S 为 10%）。

var _sim
var _ref


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_sim = _make_sim("PhysicsProbeWake")
	_ref = _make_sim("PhysicsProbeRef")
	_sim.set_quality(2)
	_ref.set_quality(2)
	await _frames(4)

	var results: Array[Dictionary] = []
	for speed in SPEEDS:
		results.append(await _run_speed(float(speed)))
	var turn := await _run_turn()

	print("PHYSICS_TURN left=%.2f right=%.2f asym=%.2f" % [
			turn["left"], turn["right"], turn["asym"]])
	var wake_mono := true
	var curl_mono := true
	for i in range(1, results.size()):
		var prev: Dictionary = results[i - 1]
		var cur: Dictionary = results[i]
		if float(cur["wake_len"]) <= float(prev["wake_len"]) + 0.5:
			wake_mono = false
		if float(cur["max_curl"]) <= float(prev["max_curl"]) * 1.02:
			curl_mono = false
	print("PHYSICS_WAKE_MONOTONIC=%s CURL_MONOTONIC=%s" % [wake_mono, curl_mono])

	var mid: Dictionary = results[1]
	var fail := false
	if not wake_mono:
		printerr("GROUND_FOG_PHYSICS_PROBE_FAIL wake length should grow with speed")
		fail = true
	if not curl_mono:
		printerr("GROUND_FOG_PHYSICS_PROBE_FAIL max curl should grow with speed")
		fail = true
	if int(mid["vortex_count"]) < 3:
		printerr("GROUND_FOG_PHYSICS_PROBE_FAIL expected >=3 street vortices at 5 m/s (got %d)"
				% int(mid["vortex_count"]))
		fail = true
	if int(mid["curl_blobs"]) < 3:
		printerr("GROUND_FOG_PHYSICS_PROBE_FAIL expected >=3 visible curl structures at 5 m/s (got %d)"
				% int(mid["curl_blobs"]))
		fail = true
	for r in results:
		if float(r["recovery_s"]) < 0.10 or float(r["recovery_s"]) > MAX_RECOVERY:
			printerr("GROUND_FOG_PHYSICS_PROBE_FAIL recovery out of range at %.0f m/s: %.2fs"
					% [float(r["speed"]), float(r["recovery_s"])])
			fail = true
	if float(turn["asym"]) < 0.08:
		printerr("GROUND_FOG_PHYSICS_PROBE_FAIL turning should produce asymmetric vortices (%.2f)"
				% float(turn["asym"]))
		fail = true
	if fail:
		quit(1)
		return
	print("GROUND_FOG_PHYSICS_PROBE_OK speeds=%d wake=%.1f/%.1f/%.1f vortices=%d curl_blobs=%d max_curl=%.2f recovery=%.2f/%.2f/%.2f asym=%.2f"
			% [results.size(), results[0]["wake_len"], results[1]["wake_len"],
			results[2]["wake_len"], int(mid["vortex_count"]), int(mid["curl_blobs"]),
			float(mid["max_curl"]), results[0]["recovery_s"], results[1]["recovery_s"],
			results[2]["recovery_s"], turn["asym"]])
	quit(0)


func _make_sim(node_name: String):
	var sim = FogSimScript.new()
	sim.name = node_name
	root.add_child(sim)
	sim.setup()
	return sim


func _run_speed(speed: float) -> Dictionary:
	await _seed_both()
	var mover := {
		"position": Vector3(START_X, 0.0, LANE_Z),
		"velocity": Vector3(speed, 0.0, 0.0),
		"radius": MOVER_RADIUS,
		"strength": 1.0,
	}
	var steps := int(RUN_TIME / DT)
	for i in steps:
		mover["position"] = Vector3(START_X + speed * float(i + 1) * DT, 0.0, LANE_Z)
		_sim.step(DT, [mover])
		_ref.step(DT, [])
		await process_frame
	var end_x := float(mover["position"].x)
	var state: Dictionary = _sim.get_state()
	var vortex_count := int(state["street_vortices"])
	var life := _mean_life()
	var wake_img := await _read_image(_sim)
	var ref_img := await _read_image(_ref)
	var wake_len := _wake_length(wake_img, ref_img, end_x)
	var curl := _curl_stats(wake_img, end_x)
	var recovery: Dictionary = await _recovery_time(end_x - 4.0)
	print("PHYSICS speed=%.1f wake_len=%.1f vortex_count=%d curl_blobs=%d max_curl=%.2f life=%.2f deficit0=%.2f recover50=%.2f recover10=%.2f end_x=%.1f"
			% [speed, wake_len, vortex_count, int(curl["blobs"]), float(curl["max"]),
			life, float(recovery["d0"]), float(recovery["half"]), float(recovery["time"]),
			end_x])
	return {
		"speed": speed,
		"wake_len": wake_len,
		"vortex_count": vortex_count,
		"curl_blobs": int(curl["blobs"]),
		"max_curl": float(curl["max"]),
		"life": life,
		"recovery_s": float(recovery["time"]),
		"recovery_half": float(recovery["half"]),
		"deficit0": float(recovery["d0"]),
	}


## 转向：5 m/s 圆弧（0.8 rad/s），检查左右涡街强度不对称。
func _run_turn() -> Dictionary:
	await _seed_both()
	var pos := Vector3(-10.0, 0.0, 0.0)
	var dir := Vector3(1.0, 0.0, 0.0)
	var speed := 5.0
	var turn_rate := 0.8
	var steps := int(4.0 / DT)
	for i in steps:
		var ang := turn_rate * DT
		var nd := Vector3(dir.x * cos(ang) - dir.z * sin(ang), 0.0,
				dir.x * sin(ang) + dir.z * cos(ang))
		dir = nd.normalized()
		pos += dir * speed * DT
		_sim.step(DT, [{
			"position": pos,
			"velocity": dir * speed,
			"radius": MOVER_RADIUS,
			"strength": 1.0,
		}])
		_ref.step(DT, [])
		await process_frame
	var left := 0.0
	var right := 0.0
	for v in _sim._vortices:
		var src := String(v.get("source", ""))
		var s := absf(float(v["strength"]))
		if src == "street_left":
			left += s
		elif src == "street_right":
			right += s
	var asym := absf(left - right) / maxf(left + right, 0.001)
	return {"left": left, "right": right, "asym": asym}


func _mean_life() -> float:
	var sum := 0.0
	var n := 0
	for v in _sim._vortices:
		if String(v.get("source", "")).begins_with("street"):
			sum += float(v["life"])
			n += 1
	return sum / float(maxi(n, 1))


func _seed_both() -> void:
	_sim.reset_fog()
	_ref.reset_fog()
	_sim.time = 0.0
	_ref.time = 0.0
	_sim._accum = 0.0
	_ref._accum = 0.0
	for i in 6:
		_sim.step(DT, [])
		_ref.step(DT, [])
		await process_frame


func _read_image(sim) -> Image:
	await RenderingServer.frame_post_draw
	var img: Image = sim.get_texture().get_image()
	if img == null or img.is_empty():
		printerr("cannot read back fog simulation texture")
		return Image.new()
	img.convert(Image.FORMAT_RGBA8)
	return img


## 尾流长度：从车尾沿 −x 连续量测“卷吸年龄”A>0.10（M 档浅长尾；密度亏损仅 ~1%，
## 视觉 ΔL* 由 volume 冷影/密度-亮度耦合放大；年龄通道直接反映尾流输运响应）。
func _wake_length(wake_img: Image, ref_img: Image, end_x: float) -> float:
	if wake_img.is_empty() or ref_img.is_empty():
		return -1.0
	var length := 0.0
	var miss := 0
	for d in range(1, 57):
		var x := end_x - float(d)
		if x < -34.0:
			break
		var age := _sample_strip_age(wake_img, x, LANE_Z)
		if age > WAKE_AGE_LEN:
			length = float(d)
			miss = 0
		else:
			miss += 1
			if miss >= 2:
				break
	return length


func _sample_strip_age(img: Image, world_x: float, world_z: float) -> float:
	var sum := 0.0
	for dz in [-2.0, -1.0, 0.0, 1.0, 2.0]:
		sum += _sample(img, world_x, world_z + float(dz), 3)
	return sum / 5.0


## 涡量结构：从 RG 解码速度场，统计近尾流区 |curl|>阈值 的连通团（面积 ≥10 texel）。
func _curl_stats(img: Image, end_x: float) -> Dictionary:
	if img.is_empty():
		return {"blobs": 0, "max": 0.0}
	var res := 256
	var cell := FogSimScript.WORLD_SIZE / float(res)
	var vx := PackedFloat32Array()
	var vz := PackedFloat32Array()
	vx.resize(res * res)
	vz.resize(res * res)
	for y in res:
		for x in res:
			var c := img.get_pixel(x, y)
			var idx := y * res + x
			vx[idx] = (c.r - 0.5) * 8.0
			vz[idx] = (c.g - 0.5) * 8.0
	var curl := PackedFloat32Array()
	curl.resize(res * res)
	curl.fill(0.0)
	for y in range(1, res - 1):
		for x in range(1, res - 1):
			var idx := y * res + x
			var dwz := (vz[idx + 1] - vz[idx - 1]) / (2.0 * cell)
			var dvx := (vx[idx + res] - vx[idx - res]) / (2.0 * cell)
			curl[idx] = dwz - dvx
	var visited := PackedByteArray()
	visited.resize(res * res)
	visited.fill(0)
	var blobs := 0
	var max_curl := 0.0
	for y in range(1, res - 1):
		for x in range(1, res - 1):
			var idx := y * res + x
			if visited[idx] == 1:
				continue
			var world_x := float(x) / float(res) * FogSimScript.WORLD_SIZE + FogSimScript.WORLD_ORIGIN.x
			var world_z := float(y) / float(res) * FogSimScript.WORLD_SIZE + FogSimScript.WORLD_ORIGIN.y
			if world_x < end_x - 26.0 or world_x > end_x + 6.0:
				continue
			if absf(world_z) > 14.0:
				continue
			var c := absf(curl[idx])
			if c <= CURL_THRESHOLD:
				continue
			# 4 邻域 flood fill。
			var stack := [idx]
			visited[idx] = 1
			var area := 0
			var peak := c
			while not stack.is_empty():
				var cur: int = stack.pop_back()
				area += 1
				if absf(curl[cur]) > peak:
					peak = absf(curl[cur])
				var cx := cur % res
				var cy := cur / res
				for off in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nx: int = cx + off.x
					var ny: int = cy + off.y
					if nx < 1 or nx >= res - 1 or ny < 1 or ny >= res - 1:
						continue
					var ni := ny * res + nx
					if visited[ni] == 1:
						continue
					if absf(curl[ni]) > CURL_THRESHOLD:
						visited[ni] = 1
						stack.append(ni)
			if area >= BLOB_MIN_AREA:
				blobs += 1
				if peak > max_curl:
					max_curl = peak
	return {"blobs": blobs, "max": max_curl}


## 回填：移除 mover 后，尾部点相对同步参考场的亏损：
##   recover50 = 降到初始亏损 50%；recover10 = 降到参考密度的 10%（与 T-015 的 ≥0.9 基准同口径）。
func _recovery_time(sample_x: float) -> Dictionary:
	var wake_img := await _read_image(_sim)
	var ref_img := await _read_image(_ref)
	if wake_img.is_empty() or ref_img.is_empty():
		return {"half": -1.0, "time": -1.0, "d0": 0.0}
	var d0 := maxf((_sample_strip(ref_img, sample_x, LANE_Z)
			- _sample_strip(wake_img, sample_x, LANE_Z))
			/ maxf(_sample_strip(ref_img, sample_x, LANE_Z), 0.001), 0.01)
	var elapsed := 0.0
	var clear_abs := 0
	var half := -1.0
	while elapsed < MAX_RECOVERY:
		for i in 4:
			_sim.step(DT, [])
			_ref.step(DT, [])
			await process_frame
			elapsed += DT
		wake_img = await _read_image(_sim)
		ref_img = await _read_image(_ref)
		if wake_img.is_empty() or ref_img.is_empty():
			return {"half": -1.0, "time": -1.0, "d0": d0}
		var wake := _sample_strip(wake_img, sample_x, LANE_Z)
		var ref := _sample_strip(ref_img, sample_x, LANE_Z)
		var deficit := (ref - wake) / maxf(ref, 0.001)
		if half < 0.0 and deficit <= d0 * 0.5:
			half = elapsed
		if deficit <= RECOVER_FRACTION:
			clear_abs += 1
			if clear_abs >= 2:
				return {"half": elapsed if half < 0.0 else half, "time": elapsed, "d0": d0}
		else:
			clear_abs = 0
	return {"half": half if half >= 0.0 else MAX_RECOVERY, "time": MAX_RECOVERY, "d0": d0}


## 跨流向 ±2m 的条带平均，避免涡街把亏损带推离中心线造成断续。
func _sample_strip(img: Image, world_x: float, world_z: float) -> float:
	var sum := 0.0
	for dz in [-2.0, -1.0, 0.0, 1.0, 2.0]:
		sum += _sample(img, world_x, world_z + float(dz))
	return sum / 5.0


func _sample(img: Image, world_x: float, world_z: float, p_channel := 2) -> float:
	var u := (world_x - FogSimScript.WORLD_ORIGIN.x) / FogSimScript.WORLD_SIZE
	var v := (world_z - FogSimScript.WORLD_ORIGIN.y) / FogSimScript.WORLD_SIZE
	var cx := clampi(int(u * 256.0), 2, 253)
	var cy := clampi(int(v * 256.0), 2, 253)
	var sum := 0.0
	var n := 0
	for y in range(cy - 2, cy + 3):
		for x in range(cx - 2, cx + 3):
			var c := img.get_pixel(x, y)
			var val := c.r if p_channel == 0 else (c.g if p_channel == 1 else (c.b if p_channel == 2 else c.a))
			sum += val
			n += 1
	return sum / float(maxi(n, 1))


func _frames(n: int) -> void:
	for i in n:
		await process_frame
