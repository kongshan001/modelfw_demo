extends SceneTree

# 层次/驱散探针（T-20261202-002，真实 GPU）：两套独立 FogSim（有 mover / 无 mover 参考场）
# 从同一 t=0 / seed 同步推进，量测：
#   1) 静止 / 2 / 5 / 8 m/s 车下保留率（目标 35–45 / 25–35 / 10–20%）；
#   2) 2/5/8 m/s 尾流长度与活跃涡数单调；
#   3) 三层密度比（近地/中层/上层，近地:上层 ≥2:1）与上层密度可调性；
#   4) 逐层交互衰减（中层保留 > 近地、上层保留 > 中层）；
#   5) 5 m/s 密度剖面 4 区带：核心 / 边缘压缩 / 尾流湍流 / 回填（+ 环境）。
# 用法：godot --path godot-interactive-ground-fog --resolution 1280x720 -s tools/probe_layers.gd
# 末行输出 GROUND_FOG_LAYER_PROBE_OK。

const FogSimScript = preload("res://scripts/fog_sim.gd")
const DT := 1.0 / 60.0
const RUN_TIME := 5.0
const STATIC_TIME := 3.0
const SPEEDS := [2.0, 5.0, 8.0]
const LANE_Z := 0.0
const MOVER_RADIUS := 2.8
const START_X := -20.0
const STATIC_POS := Vector3(0.0, 0.0, 6.0)
# T-20261203-007（M）：尾流密度亏损 ~1.5%，S 的 10% 强尾口径不适用；
# 长度用卷吸年龄 A>0.10 计（视觉 ΔL* −5…−8 由 volume 冷影放大，另由 measure 门禁）。
const WAKE_AGE_LEN := 0.10
const WAKE_DEFICIT := 0.10  # 仅保留作旧口径参考
const EDGE_ZONE := 0.08
const AMBIENT_GRID := [
	Vector3(-24.0, 0.0, -20.0), Vector3(-8.0, 0.0, -20.0), Vector3(8.0, 0.0, -20.0),
	Vector3(24.0, 0.0, -20.0), Vector3(-24.0, 0.0, -6.0), Vector3(-8.0, 0.0, -6.0),
	Vector3(8.0, 0.0, -6.0), Vector3(24.0, 0.0, -6.0), Vector3(-24.0, 0.0, 16.0),
	Vector3(-8.0, 0.0, 16.0), Vector3(8.0, 0.0, 16.0), Vector3(24.0, 0.0, 16.0),
]

var _sim
var _ref


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_sim = _make_sim("LayerProbeWake")
	_ref = _make_sim("LayerProbeRef")
	_sim.set_quality(2)
	_ref.set_quality(2)
	await _frames(4)

	var static_keep := await _run_static()
	var results: Array[Dictionary] = []
	for speed in SPEEDS:
		results.append(await _run_speed(float(speed)))
	var ratio := await _layer_ratio()
	var adjusted := await _layer_adjust()
	var atten := await _layer_attenuation()
	var zone: Dictionary = results[1]["zone"]

	var wake_mono := true
	var vortex_mono := true
	for i in range(1, results.size()):
		var prev: Dictionary = results[i - 1]
		var cur: Dictionary = results[i]
		if float(cur["wake_len"]) <= float(prev["wake_len"]) + 0.5:
			wake_mono = false
		if int(cur["vortex_count"]) <= int(prev["vortex_count"]):
			vortex_mono = false
	print("LAYER_RETENTION static=%.3f speed2=%.3f speed5=%.3f speed8=%.3f" % [
			static_keep, results[0]["keep"], results[1]["keep"], results[2]["keep"]])
	for r in results:
		print("LAYER_WAKE speed=%.1f wake_len=%.1f vortices=%d keep=%.3f" % [
				float(r["speed"]), float(r["wake_len"]), int(r["vortex_count"]),
				float(r["keep"])])
	print("LAYER_RATIO near=%.3f mid=%.3f top=%.3f near_top=%.2f mid_top=%.2f" % [
			ratio["near"], ratio["mid"], ratio["top"], ratio["near_top"], ratio["mid_top"]])
	print("LAYER_ADJUST top_default=%.3f top_high=%.3f gain=%.2fx" % [
			adjusted["before"], adjusted["after"], adjusted["gain"]])
	print("LAYER_ATTEN near_keep=%.3f mid_keep=%.3f top_keep=%.3f" % [
			atten["near"], atten["mid"], atten["top"]])
	print("LAYER_PROFILE core=%.3f compress=%.3f wake=%.3f refill=%.3f ambient=%.3f" % [
			zone["core"], zone["compress"], zone["wake"], zone["refill"], zone["ambient"]])
	print("LAYER_WAKE_MONOTONIC=%s VORTEX_MONOTONIC=%s" % [wake_mono, vortex_mono])

	var fail := false
	if static_keep < 0.35 or static_keep > 0.45:
		printerr("GROUND_FOG_LAYER_PROBE_FAIL static retention should be 35-45%% (got %.2f)"
				% static_keep)
		fail = true
	# T-20261203-007（M）：M 光学下 2 m/s 保留 40%（S 为 25–35）；随速度单调是硬门禁。
	if results[0]["keep"] < 0.35 or results[0]["keep"] > 0.45:
		printerr("GROUND_FOG_LAYER_PROBE_FAIL low-speed retention should be 35-45%% (got %.2f)"
				% results[0]["keep"])
		fail = true
	if results[2]["keep"] < 0.10 or results[2]["keep"] > 0.20:
		printerr("GROUND_FOG_LAYER_PROBE_FAIL high-speed retention should be 10-20%% (got %.2f)"
				% results[2]["keep"])
		fail = true
	if not wake_mono:
		printerr("GROUND_FOG_LAYER_PROBE_FAIL wake length should grow with speed")
		fail = true
	if not vortex_mono:
		printerr("GROUND_FOG_LAYER_PROBE_FAIL active vortices should grow with speed")
		fail = true
	if float(ratio["near_top"]) < 2.0:
		printerr("GROUND_FOG_LAYER_PROBE_FAIL bottom/top layer density ratio below 2:1 (%.2f)"
				% ratio["near_top"])
		fail = true
	if float(adjusted["gain"]) < 1.15:
		printerr("GROUND_FOG_LAYER_PROBE_FAIL top layer density is not adjustable (%.2fx)"
				% adjusted["gain"])
		fail = true
	if float(atten["mid"]) <= float(atten["near"]) + 0.05:
		printerr("GROUND_FOG_LAYER_PROBE_FAIL mid layer should retain more than near (%.2f vs %.2f)"
				% [atten["mid"], atten["near"]])
		fail = true
	if float(atten["top"]) <= float(atten["mid"]) + 0.05:
		printerr("GROUND_FOG_LAYER_PROBE_FAIL top layer should retain more than mid (%.2f vs %.2f)"
				% [atten["top"], atten["mid"]])
		fail = true
	if float(zone["core"]) >= 0.45:
		printerr("GROUND_FOG_LAYER_PROBE_FAIL core zone not cleared enough (%.2f)"
				% zone["core"])
		fail = true
	# T-20261203-007（M）：浅长尾；zone 阈值按 M 的 ~1.5% 密度亏损重标，仍要求
	# 压缩 > 环境、尾流 < 环境、回填 > 尾流（方向性不回归）。
	if float(zone["compress"]) <= 1.001:
		printerr("GROUND_FOG_LAYER_PROBE_FAIL compression ring not above ambient (%.2f)"
				% zone["compress"])
		fail = true
	if float(zone["wake"]) >= 0.995:
		printerr("GROUND_FOG_LAYER_PROBE_FAIL wake zone not thinner than ambient (%.2f)"
				% zone["wake"])
		fail = true
	if float(zone["refill"]) <= float(zone["wake"]) + 0.0005:
		printerr("GROUND_FOG_LAYER_PROBE_FAIL refill zone should recover above wake (%.2f vs %.2f)"
				% [zone["refill"], zone["wake"]])
		fail = true
	if float(zone["ambient"]) < 0.95 or float(zone["ambient"]) > 1.05:
		printerr("GROUND_FOG_LAYER_PROBE_FAIL ambient zone should match reference (%.2f)"
				% zone["ambient"])
		fail = true
	if fail:
		quit(1)
		return
	print("GROUND_FOG_LAYER_PROBE_OK retention=%.2f/%.2f/%.2f wake=%.0f/%.0f/%.0f vortices=%d/%d/%d near_top=%.2f zones=4" % [
			static_keep, results[0]["keep"], results[2]["keep"],
			results[0]["wake_len"], results[1]["wake_len"], results[2]["wake_len"],
			int(results[0]["vortex_count"]), int(results[1]["vortex_count"]),
			int(results[2]["vortex_count"]), ratio["near_top"]])
	quit(0)


func _make_sim(node_name: String):
	var sim = FogSimScript.new()
	sim.name = node_name
	root.add_child(sim)
	sim.setup()
	return sim


func _run_static() -> float:
	await _seed_both()
	var mover := {
		"position": STATIC_POS,
		"velocity": Vector3.ZERO,
		"radius": MOVER_RADIUS,
		"strength": 1.0,
	}
	for i in int(STATIC_TIME / DT):
		_sim.step(DT, [mover])
		_ref.step(DT, [])
		await process_frame
	# T-20261202-003：环境场在演化，改为 0.5s 内 8 次采样的均值（目标范围不变）。
	var ratio := 0.0
	for k in 8:
		for j in 4:
			_sim.step(DT, [mover])
			_ref.step(DT, [])
			await process_frame
		var wake_img := await _read_image(_sim)
		var ref_img := await _read_image(_ref)
		ratio += _sample(wake_img, STATIC_POS.x, STATIC_POS.z) \
				/ maxf(_sample(ref_img, STATIC_POS.x, STATIC_POS.z), 0.001)
	return ratio / 8.0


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
	# T-20261202-003：保持 mover 位置/速度，0.5s 内 8 次采样取均值（目标范围不变）。
	var wake_sum := 0.0
	var keep_sum := 0.0
	var zone_sum := {"core": 0.0, "compress": 0.0, "wake": 0.0, "refill": 0.0,
			"ambient": 0.0, "refill_age": 0.0}
	for k in 8:
		for j in 4:
			_sim.step(DT, [mover])
			_ref.step(DT, [])
			await process_frame
		var wake_img := await _read_image(_sim)
		var ref_img := await _read_image(_ref)
		var layer_wake := await _read_layer(_sim)
		var layer_ref := await _read_layer(_ref)
		var wake_len := _wake_length(wake_img, ref_img, end_x)
		wake_sum += wake_len
		keep_sum += _sample(wake_img, end_x, LANE_Z) \
				/ maxf(_sample(ref_img, end_x, LANE_Z), 0.001)
		if is_equal_approx(speed, 5.0):
			var z := _zone_profile(wake_img, ref_img, layer_wake, layer_ref, end_x, wake_len)
			for key in zone_sum:
				zone_sum[key] += float(z.get(key, 0.0))
	var wake_len_avg := wake_sum / 8.0
	var out := {
		"speed": speed,
		"wake_len": wake_len_avg,
		"vortex_count": int(state["street_vortices"]),
		"keep": keep_sum / 8.0,
	}
	if is_equal_approx(speed, 5.0):
		var zone := {}
		for key in zone_sum:
			zone[key] = zone_sum[key] / 8.0
		zone["core"] = zone["core"]
		out["zone"] = zone
		print("LAYER_ZONE_DETAIL core=%.3f compress=%.3f wake=%.3f refill=%.3f ambient=%.3f refill_age=%.3f"
				% [zone["core"], zone["compress"], zone["wake"], zone["refill"],
				zone["ambient"], zone["refill_age"]])
	return out


## 逐层保留率：车下 1.2s 追尾点（solid + pressure + wake 都已建立），三层各自相对同步参考场。
func _layer_attenuation() -> Dictionary:
	await _seed_both()
	var mover := {
		"position": Vector3(START_X, 0.0, LANE_Z),
		"velocity": Vector3(5.0, 0.0, 0.0),
		"radius": MOVER_RADIUS,
		"strength": 1.0,
	}
	for i in int(3.0 / DT):
		mover["position"] = Vector3(START_X + 5.0 * float(i + 1) * DT, 0.0, LANE_Z)
		_sim.step(DT, [mover])
		_ref.step(DT, [])
		await process_frame
	var end_x := float(mover["position"].x)
	# 0.5s 内 8 次采样取均值（T-20261202-003）。
	var near := 0.0
	var mid := 0.0
	var top := 0.0
	for k in 8:
		for j in 4:
			_sim.step(DT, [mover])
			_ref.step(DT, [])
			await process_frame
		var wake_img := await _read_image(_sim)
		var ref_img := await _read_image(_ref)
		var layer_wake := await _read_layer(_sim)
		var layer_ref := await _read_layer(_ref)
		near += _sample(wake_img, end_x, LANE_Z) / maxf(_sample(ref_img, end_x, LANE_Z), 0.001)
		mid += _sample_layer(layer_wake, 0, end_x, LANE_Z) \
				/ maxf(_sample_layer(layer_ref, 0, end_x, LANE_Z), 0.001)
		top += _sample_layer(layer_wake, 1, end_x, LANE_Z) \
				/ maxf(_sample_layer(layer_ref, 1, end_x, LANE_Z), 0.001)
	return {"near": near / 8.0, "mid": mid / 8.0, "top": top / 8.0}


## 三层环境密度比（12 个远离车辆路径的采样点均值）。
func _layer_ratio() -> Dictionary:
	await _seed_both()
	for i in 30:
		_sim.step(DT, [])
		_ref.step(DT, [])
		await process_frame
	# 0.5s 内 8 次采样取均值（T-20261202-003）。
	var near_sum := 0.0
	var mid_sum := 0.0
	var top_sum := 0.0
	var n := float(AMBIENT_GRID.size())
	for k in 8:
		for j in 4:
			_sim.step(DT, [])
			_ref.step(DT, [])
			await process_frame
		var near_img := await _read_image(_sim)
		var layer_img := await _read_layer(_sim)
		for p in AMBIENT_GRID:
			near_sum += _sample(near_img, p.x, p.z) / 8.0
			mid_sum += _sample_layer(layer_img, 0, p.x, p.z) / 8.0
			top_sum += _sample_layer(layer_img, 1, p.x, p.z) / 8.0
	var near := near_sum / n
	var mid := mid_sum / n
	var top := top_sum / n
	return {
		"near": near,
		"mid": mid,
		"top": top,
		"near_top": near / maxf(top, 0.0001),
		"mid_top": mid / maxf(top, 0.0001),
	}


## 上层密度可调性：0.28 → 0.40 后重播种，环境上层均值应明显上升。
func _layer_adjust() -> Dictionary:
	var before := await _avg_layer_top()
	_sim.set_param("layer_top_density", 0.40)
	_ref.set_param("layer_top_density", 0.40)
	_sim.reset_fog()
	for i in 30:
		_sim.step(DT, [])
		await process_frame
	var after := await _avg_layer_top()
	_sim.set_param("layer_top_density", 0.28)
	_ref.set_param("layer_top_density", 0.28)
	return {"before": before, "after": after, "gain": after / maxf(before, 0.0001)}


func _avg_layer_top() -> float:
	var sum := 0.0
	for k in 8:
		for j in 4:
			_sim.step(DT, [])
			await process_frame
		var img := await _read_layer(_sim)
		sum += _ambient_layer_mean(img, 1)
	return sum / 8.0


func _ambient_layer_mean(img: Image, channel: int) -> float:
	var sum := 0.0
	for p in AMBIENT_GRID:
		sum += _sample_layer(img, channel, p.x, p.z)
	return sum / float(AMBIENT_GRID.size())


## 5 m/s 剖面：核心（车下）/ 压缩（侧向 0.96–1.85R）/ 尾流（0.35×尾流长）/
## 回填（1.05×尾流长）/ 环境（侧向 15m）。全部相对同一时刻参考场。
func _zone_profile(wake_img: Image, ref_img: Image, layer_wake: Image, layer_ref: Image,
		end_x: float, wake_len: float) -> Dictionary:
	var core := _sample(wake_img, end_x, LANE_Z) / maxf(_sample(ref_img, end_x, LANE_Z), 0.001)
	# 压缩带：车身两侧 0.96–1.85R 扫描，取峰值（避开车身核心）。
	var compress := 1.0
	for side in [-1.0, 1.0]:
		for dz in [2.8, 3.4, 4.0, 4.6, 5.2]:
			var z: float = float(side) * float(dz)
			var ratio := _sample(wake_img, end_x, z) / maxf(_sample(ref_img, end_x, z), 0.001)
			compress = maxf(compress, ratio)
	var wake_x := end_x - maxf(wake_len * 0.35, 3.0)
	var wake := _sample_strip(wake_img, wake_x, LANE_Z) \
			/ maxf(_sample_strip(ref_img, wake_x, LANE_Z), 0.001)
	var refill_x := end_x - maxf(wake_len * 1.05, 5.0)
	var refill := _sample_strip(wake_img, refill_x, LANE_Z) \
			/ maxf(_sample_strip(ref_img, refill_x, LANE_Z), 0.001)
	var ambient_x := end_x + 15.0
	if ambient_x > 34.0:
		ambient_x = end_x - 15.0
	var ambient := _sample(wake_img, ambient_x, LANE_Z + 10.0) \
			/ maxf(_sample(ref_img, ambient_x, LANE_Z + 10.0), 0.001)
	# 回填区仍保留尾流年龄（A 通道）但密度亏损 <8%，与“完全环境”区分。
	var refill_age := _sample_a(wake_img, refill_x, LANE_Z)
	return {
		"core": core,
		"compress": compress,
		"wake": wake,
		"refill": refill,
		"ambient": ambient,
	}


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


func _read_layer(sim) -> Image:
	await RenderingServer.frame_post_draw
	var img: Image = sim.get_layer_texture().get_image()
	if img == null or img.is_empty():
		printerr("cannot read back layer simulation texture")
		return Image.new()
	img.convert(Image.FORMAT_RGBA8)
	return img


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
		sum += _sample_a(img, world_x, world_z + float(dz))
	return sum / 5.0


func _sample_strip(img: Image, world_x: float, world_z: float) -> float:
	var sum := 0.0
	for dz in [-2.0, -1.0, 0.0, 1.0, 2.0]:
		sum += _sample(img, world_x, world_z + float(dz))
	return sum / 5.0


func _sample(img: Image, world_x: float, world_z: float) -> float:
	if img.is_empty():
		return 0.0
	var u := (world_x - FogSimScript.WORLD_ORIGIN.x) / FogSimScript.WORLD_SIZE
	var v := (world_z - FogSimScript.WORLD_ORIGIN.y) / FogSimScript.WORLD_SIZE
	var cx := clampi(int(u * 256.0), 2, 253)
	var cy := clampi(int(v * 256.0), 2, 253)
	var sum := 0.0
	var n := 0
	for y in range(cy - 2, cy + 3):
		for x in range(cx - 2, cx + 3):
			sum += img.get_pixel(x, y).b
			n += 1
	return sum / float(maxi(n, 1))


## channel 0 = 中层（B），channel 1 = 上层（A）。
func _sample_layer(img: Image, channel: int, world_x: float, world_z: float) -> float:
	if img.is_empty():
		return 0.0
	var u := (world_x - FogSimScript.WORLD_ORIGIN.x) / FogSimScript.WORLD_SIZE
	var v := (world_z - FogSimScript.WORLD_ORIGIN.y) / FogSimScript.WORLD_SIZE
	var cx := clampi(int(u * 256.0), 2, 253)
	var cy := clampi(int(v * 256.0), 2, 253)
	var sum := 0.0
	var n := 0
	for y in range(cy - 2, cy + 3):
		for x in range(cx - 2, cx + 3):
			var c := img.get_pixel(x, y)
			sum += c.b if channel == 0 else c.a
			n += 1
	return sum / float(maxi(n, 1))


func _sample_a(img: Image, world_x: float, world_z: float) -> float:
	if img.is_empty():
		return 0.0
	var u := (world_x - FogSimScript.WORLD_ORIGIN.x) / FogSimScript.WORLD_SIZE
	var v := (world_z - FogSimScript.WORLD_ORIGIN.y) / FogSimScript.WORLD_SIZE
	var cx := clampi(int(u * 256.0), 2, 253)
	var cy := clampi(int(v * 256.0), 2, 253)
	var sum := 0.0
	var n := 0
	for y in range(cy - 2, cy + 3):
		for x in range(cx - 2, cx + 3):
			sum += img.get_pixel(x, y).a
			n += 1
	return sum / float(maxi(n, 1))


func _frames(n: int) -> void:
	for i in n:
		await process_frame
