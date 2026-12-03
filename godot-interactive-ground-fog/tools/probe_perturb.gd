extends SceneTree

# 随机扰动探针（T-20261202-003，真实 GPU）：直接读回 256² 仿真纹理。
# 1) 静止 10s：环境时序方差 / 帧差 / 自相关 / 平均风速 / 环境涡团注入；
#    同一场景分别在扰动开/关下量测，证明差异来自随机强迫。
# 2) 5 m/s 尾流：有 mover / 无 mover 同步参考场，量测尾流带内高频空间能量比。
# 3) T-002 回归抽查：静止车下保留率、8 m/s 车下保留率（完整口径由 probe_layers 跑）。
# 末行输出 GROUND_FOG_PERTURB_PROBE_OK。

const FogSimScript = preload("res://scripts/fog_sim.gd")
const DT := 1.0 / 60.0
const STATIC_TIME := 10.0
const SAMPLE_EVERY := 4          # 15 fps
const WAKE_TIME := 3.0
const WAKE_SPEED := 5.0
const MOVER_RADIUS := 2.8
const LANE_Z := 0.0
const START_X := -20.0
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
	_sim = _make_sim("PerturbProbe")
	_ref = _make_sim("PerturbProbeRef")
	_sim.set_quality(2)
	_ref.set_quality(2)
	await _frames(4)

	var on := await _run_static(1.0)
	print("PERTURB_UNIFORM u_perturb=%.2f time=%.2f seed=%.0f sim=%.2f ptime=%.2f" % [
			float(_sim._rect_a.material.get_shader_parameter("u_perturb")),
			float(_sim._rect_a.material.get_shader_parameter("u_perturb_time")),
			float(_sim._rect_a.material.get_shader_parameter("u_perturb_seed")),
			float(_sim.perturb), float(_sim.perturb_time)])
	var off := await _run_static(0.0)
	print("PERTURB_STATIC on std=%.5f pixel_std=%.5f diff=%.5f ac=%.3f ac_local=%.3f flow=%.4f spawned=%d" % [
			on["std"], on["pixel_std"], on["diff"], on["ac"], on["ac_local"], on["flow"], on["spawned"]])
	print("PERTURB_STATIC off std=%.5f pixel_std=%.5f diff=%.5f ac=%.3f ac_local=%.3f flow=%.4f" % [
			off["std"], off["pixel_std"], off["diff"], off["ac"], off["ac_local"], off["flow"]])
	var wake := await _run_wake()
	print("PERTURB_WAKE ratio=%.2f wake_len=%.1f keep=%.3f" % [
			wake["ratio"], wake["wake_len"], wake["keep"]])
	var static_keep: float = await _retention(0.0)
	var fast_keep: float = await _retention(8.0)
	print("PERTURB_RETENTION static=%.3f speed8=%.3f" % [static_keep, fast_keep])

	var fail := false
	# T-20261203-002 / brief P0-3：扰动改为“大而慢的原地翻涌”（dsrc 时间 0.30→0.04），
	# T-20261203-007（M）：扰动幅度从 S 的 0.30→0.10（渲染域带通已在 measure 门禁），
	# 密度域阈值按 M 重标 0.040/0.004；仍要求 on/off 比值 ≥1.5×、ac_local ≤0.75。
	if on["pixel_std"] < 0.040 or on["diff"] < 0.004:
		printerr("GROUND_FOG_PERTURB_PROBE_FAIL static fog is not evolving enough (pixel_std %.4f diff %.4f)"
				% [on["pixel_std"], on["diff"]])
		fail = true
	if on["pixel_std"] < off["pixel_std"] * 1.5 or on["diff"] < off["diff"] * 1.5:
		printerr("GROUND_FOG_PERTURB_PROBE_FAIL perturbation should clearly exceed the off state (%.4f/%.4f vs %.4f/%.4f)"
				% [on["pixel_std"], on["diff"], off["pixel_std"], off["diff"]])
		fail = true
	if on["ac_local"] > 0.75:
		printerr("GROUND_FOG_PERTURB_PROBE_FAIL periodic autocorrelation peak too strong (%.2f)"
				% on["ac_local"])
		fail = true
	if on["flow"] < 0.02:
		printerr("GROUND_FOG_PERTURB_PROBE_FAIL ambient velocity too low (%.3f m/s)" % on["flow"])
		fail = true
	if int(on["spawned"]) < 2:
		printerr("GROUND_FOG_PERTURB_PROBE_FAIL expected >=2 ambient vortices in 10 s (got %d)"
				% int(on["spawned"]))
		fail = true
	if wake["ratio"] < 1.60:
		printerr("GROUND_FOG_PERTURB_PROBE_FAIL wake turbulence should exceed ambient (%.2f)"
				% wake["ratio"])
		fail = true
	if wake["wake_len"] < 20.0:
		printerr("GROUND_FOG_PERTURB_PROBE_FAIL 5 m/s wake too short (%.1f)" % wake["wake_len"])
		fail = true
	if static_keep < 0.35 or static_keep > 0.45:
		printerr("GROUND_FOG_PERTURB_PROBE_FAIL static retention regressed (%.3f)" % static_keep)
		fail = true
	if fast_keep < 0.10 or fast_keep > 0.20:
		printerr("GROUND_FOG_PERTURB_PROBE_FAIL 8 m/s retention regressed (%.3f)" % fast_keep)
		fail = true
	if fail:
		quit(1)
		return
	print("GROUND_FOG_PERTURB_PROBE_OK pixel_std=%.4f (off %.4f) diff=%.4f ac_local=%.2f flow=%.3f wake=%.2f retained=%.2f/%.2f"
			% [on["pixel_std"], off["pixel_std"], on["diff"], on["ac_local"], on["flow"],
			wake["ratio"], static_keep, fast_keep])
	quit(0)


func _make_sim(node_name: String):
	var sim = FogSimScript.new()
	sim.name = node_name
	root.add_child(sim)
	sim.setup()
	return sim


func _run_static(perturb: float) -> Dictionary:
	_sim.time = 0.0
	_sim._accum = 0.0
	_sim.set_param("perturb", perturb)
	_sim.reset_fog()
	for i in 60:
		_sim.step(DT, [])
		await process_frame
	var samples: Array[Image] = []
	var steps := int(STATIC_TIME / DT)
	for i in steps:
		_sim.step(DT, [])
		await process_frame
		if i % SAMPLE_EVERY == SAMPLE_EVERY - 1:
			samples.append(await _read_image(_sim))
	var state: Dictionary = _sim.get_state()
	var metrics := _temporal_metrics(samples)
	metrics["pixel_std"] = _pixel_std(samples)
	metrics["flow"] = _mean_speed(samples[-1], AMBIENT_GRID)
	metrics["spawned"] = int(state.get("ambient_spawned", 0))
	return metrics


## 逐像素时序相对标准差（每 4 texel 采样，8–248 内区）。
func _pixel_std(samples: Array[Image]) -> float:
	if samples.size() < 3:
		return 0.0
	var sum := 0.0
	var lum := 0.0
	var n := 0
	var inv := 1.0 / float(samples.size())
	for y in range(8, 248, 4):
		for x in range(8, 248, 4):
			var s := 0.0
			var s2 := 0.0
			for img in samples:
				var v := img.get_pixel(x, y).b
				s += v
				s2 += v * v
			var m := s * inv
			var varp := maxf(s2 * inv - m * m, 0.0)
			sum += sqrt(varp)
			lum += m
			n += 1
	return (sum / float(n)) / maxf(lum / float(n), 0.001)


## 环境时序统计：12 个采样点均值序列 + 逐像素（每 4 texel）方差/帧差。
func _temporal_metrics(samples: Array[Image]) -> Dictionary:
	if samples.size() < 8:
		return {"std": 0.0, "diff": 0.0, "ac": 0.0}
	var series := PackedFloat32Array()
	for img in samples:
		series.append(_mean_density(img))
	var mean := 0.0
	for v in series:
		mean += v
	mean /= float(series.size())
	var var_sum := 0.0
	for v in series:
		var_sum += (v - mean) * (v - mean)
	var std := sqrt(var_sum / float(series.size())) / maxf(mean, 0.0001)
	var diff := 0.0
	for i in range(1, series.size()):
		diff += absf(series[i] - series[i - 1])
	diff = diff / float(series.size() - 1) / maxf(mean, 0.0001) * 15.0
	var centered := PackedFloat32Array()
	for v in series:
		centered.append(v - mean)
	var ac_peak := 0.0
	var denom := 0.0
	for v in centered:
		denom += v * v
	var corr := PackedFloat32Array()
	corr.resize(mini(60, centered.size()))
	for lag in range(1, corr.size()):
		var num := 0.0
		for i in range(centered.size() - lag):
			num += centered[i] * centered[i + lag]
		corr[lag] = num / maxf(denom, 0.000001)
	for lag in range(15, mini(60, centered.size() - 2)):
		ac_peak = maxf(ac_peak, absf(corr[lag]))
	# 局部峰：真正的周期峰是“滞后方向上的局部最大”，慢漂移的单调尾部不算。
	var ac_local := 0.0
	# T-20261203-007：lag+1 访问需 ≤ corr.size()-1；原上限 60 在序列 ≥63 时会越界。
	for lag in range(15, mini(corr.size() - 1, centered.size() - 2)):
		if corr[lag] > corr[lag - 1] and corr[lag] > corr[lag + 1]:
			ac_local = maxf(ac_local, absf(corr[lag]))
	return {"std": std, "diff": diff, "ac": ac_peak, "ac_local": ac_local}


func _mean_density(img: Image) -> float:
	var sum := 0.0
	for p in AMBIENT_GRID:
		sum += _sample(img, p.x, p.z)
	return sum / float(AMBIENT_GRID.size())


func _mean_speed(img: Image, points: Array) -> float:
	var sum := 0.0
	for p in points:
		var uv := (Vector2(p.x, p.z) - FogSimScript.WORLD_ORIGIN) / FogSimScript.WORLD_SIZE
		var cx := clampi(int(uv.x * 256.0), 2, 253)
		var cy := clampi(int(uv.y * 256.0), 2, 253)
		var c: Color = img.get_pixel(cx, cy)
		sum += Vector2((c.r - 0.5) * 8.0, (c.g - 0.5) * 8.0).length()
	return sum / float(points.size())


## 5 m/s 尾流：同步参考场，量测尾流带内的拉普拉斯高频能量与环境带比值。
func _run_wake() -> Dictionary:
	_sim.set_param("perturb", 1.0)
	_ref.set_param("perturb", 1.0)
	await _seed_both()
	var mover := {
		"position": Vector3(START_X, 0.0, LANE_Z),
		"velocity": Vector3(WAKE_SPEED, 0.0, 0.0),
		"radius": MOVER_RADIUS,
		"strength": 1.0,
	}
	for i in int(WAKE_TIME / DT):
		mover["position"] = Vector3(START_X + WAKE_SPEED * float(i + 1) * DT, 0.0, LANE_Z)
		_sim.step(DT, [mover])
		_ref.step(DT, [])
		await process_frame
	var end_x := float(mover["position"].x)
	var wake_img := await _read_image(_sim)
	var ref_img := await _read_image(_ref)
	var wake_hf := _laplacian_energy(wake_img, end_x - 10.0, end_x - 3.0, -4.0, 4.0) \
			/ maxf(_region_mean(wake_img, end_x - 10.0, end_x - 3.0, -4.0, 4.0), 0.01)
	var amb_hf := _laplacian_energy(wake_img, end_x + 5.0, end_x + 12.0, -4.0, 4.0) \
			/ maxf(_region_mean(wake_img, end_x + 5.0, end_x + 12.0, -4.0, 4.0), 0.01)
	var wake_len := _wake_length(wake_img, ref_img, end_x)
	var keep := _sample(wake_img, end_x, LANE_Z) / maxf(_sample(ref_img, end_x, LANE_Z), 0.001)
	return {"ratio": wake_hf / maxf(amb_hf, 0.000001), "wake_hf": wake_hf,
			"amb_hf": amb_hf, "wake_len": wake_len, "keep": keep}


## 车下保留率：静止 3s / 8 m/s 直行 5s（相对同步参考场）。
## T-20261202-003：环境场在演化，单帧比值有噪声；保持 mover 位置/速度再推进 0.5s，
## 取 8 个采样的均值（目标范围不变，口径从“单帧”改为“0.5s 均值”）。
func _retention(speed: float) -> float:
	_sim.set_param("perturb", 1.0)
	_ref.set_param("perturb", 1.0)
	await _seed_both()
	var sample_pos := Vector3(0.0, 0.0, 6.0)
	var mover := {"position": sample_pos, "velocity": Vector3.ZERO,
			"radius": MOVER_RADIUS, "strength": 1.0}
	var run := 3.0
	if speed >= 0.1:
		run = 5.0
		mover = {"position": Vector3(START_X, 0.0, LANE_Z),
				"velocity": Vector3(speed, 0.0, 0.0), "radius": MOVER_RADIUS, "strength": 1.0}
		for i in int(run / DT):
			mover["position"] = Vector3(START_X + speed * float(i + 1) * DT, 0.0, LANE_Z)
			_sim.step(DT, [mover])
			_ref.step(DT, [])
			await process_frame
		sample_pos = Vector3(mover["position"].x, 0.0, LANE_Z)
	# 保持位置/速度 0.5s，8 次采样取均值（固体排除/动态压力/尾流源不中断）。
	var ratios := 0.0
	var n := 0
	for k in 8:
		for j in 4:
			_sim.step(DT, [mover])
			_ref.step(DT, [])
			await process_frame
		var wi := await _read_image(_sim)
		var ri := await _read_image(_ref)
		ratios += _sample(wi, sample_pos.x, sample_pos.z) \
				/ maxf(_sample(ri, sample_pos.x, sample_pos.z), 0.001)
		n += 1
	return ratios / float(n)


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


func _sample(img: Image, world_x: float, world_z: float, p_channel := 2) -> float:
	if img.is_empty():
		return 0.0
	var uv := (Vector2(world_x, world_z) - FogSimScript.WORLD_ORIGIN) / FogSimScript.WORLD_SIZE
	var cx := clampi(int(uv.x * 256.0), 2, 253)
	var cy := clampi(int(uv.y * 256.0), 2, 253)
	var sum := 0.0
	var n := 0
	for y in range(cy - 2, cy + 3):
		for x in range(cx - 2, cx + 3):
			var c := img.get_pixel(x, y)
			var val := c.r if p_channel == 0 else (c.g if p_channel == 1 else (c.b if p_channel == 2 else c.a))
			sum += val
			n += 1
	return sum / float(maxi(n, 1))


func _wake_length(wake_img: Image, ref_img: Image, end_x: float) -> float:
	# T-20261203-007（M）：浅长尾用卷吸年龄 A>0.10 计长（密度亏损 ~1.5%）。
	var length := 0.0
	var miss := 0
	for d in range(1, 57):
		var x := end_x - float(d)
		if x < -34.0:
			break
		var age := _sample_strip_age(wake_img, x, LANE_Z)
		if age > 0.10:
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


func _sample_strip(img: Image, world_x: float, world_z: float) -> float:
	var sum := 0.0
	for dz in [-2.0, -1.0, 0.0, 1.0, 2.0]:
		sum += _sample(img, world_x, world_z + float(dz))
	return sum / 5.0


func _region_mean(img: Image, x0: float, x1: float, z0: float, z1: float) -> float:
	if img.is_empty():
		return 0.0
	var ax := clampi(int((minf(x0, x1) - FogSimScript.WORLD_ORIGIN.x) / FogSimScript.WORLD_SIZE * 256.0), 1, 254)
	var bx := clampi(int((maxf(x0, x1) - FogSimScript.WORLD_ORIGIN.x) / FogSimScript.WORLD_SIZE * 256.0), 1, 254)
	var az := clampi(int((minf(z0, z1) - FogSimScript.WORLD_ORIGIN.y) / FogSimScript.WORLD_SIZE * 256.0), 1, 254)
	var bz := clampi(int((maxf(z0, z1) - FogSimScript.WORLD_ORIGIN.y) / FogSimScript.WORLD_SIZE * 256.0), 1, 254)
	var sum := 0.0
	var n := 0
	for y in range(az, bz):
		for x in range(ax, bx):
			sum += img.get_pixel(x, y).b
			n += 1
	return sum / float(maxi(n, 1))


## 高频空间能量：4 邻域拉普拉斯绝对值的均值（密度场），区域按世界米。
func _laplacian_energy(img: Image, x0: float, x1: float, z0: float, z1: float) -> float:
	if img.is_empty():
		return 0.0
	var ax := int((minf(x0, x1) - FogSimScript.WORLD_ORIGIN.x) / FogSimScript.WORLD_SIZE * 256.0)
	var bx := int((maxf(x0, x1) - FogSimScript.WORLD_ORIGIN.x) / FogSimScript.WORLD_SIZE * 256.0)
	var az := int((minf(z0, z1) - FogSimScript.WORLD_ORIGIN.y) / FogSimScript.WORLD_SIZE * 256.0)
	var bz := int((maxf(z0, z1) - FogSimScript.WORLD_ORIGIN.y) / FogSimScript.WORLD_SIZE * 256.0)
	ax = clampi(ax, 1, 254)
	bx = clampi(bx, 1, 254)
	az = clampi(az, 1, 254)
	bz = clampi(bz, 1, 254)
	var sum := 0.0
	var n := 0
	for y in range(az, bz):
		for x in range(ax, bx):
			var c := img.get_pixel(x, y).b
			var lap := absf(4.0 * c - img.get_pixel(x - 1, y).b - img.get_pixel(x + 1, y).b
					- img.get_pixel(x, y - 1).b - img.get_pixel(x, y + 1).b)
			sum += lap
			n += 1
	return sum / float(maxi(n, 1))


func _frames(n: int) -> void:
	for i in n:
		await process_frame
