extends SceneTree

# 真实 GPU 交互探针：直接读回 256² 仿真纹理，验证“车体拨开雾 → 移除后回弹”。
# 关闭机器人移动，只让玩家作为唯一扰动源，避免基线漂移。
# 用法：godot --path godot-interactive-ground-fog --resolution 1280x720 -s tools/probe_interaction.gd
# 输出末行 GROUND_FOG_INTERACTION_PROBE_OK cleared=... recovered=...

const TEST_WORLD := Vector3(0.0, 0.0, 6.0)
const AWAY_WORLD := Vector3(18.0, 0.0, -6.0)

var _scene
var _sim


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(_scene)
	await process_frame
	await create_timer(0.8).timeout
	_scene.set_ui_visible(false)
	_scene.set_auto_demo(false)
	_scene.clear_scripted_drive()
	_sim = _scene.get_fog_sim()
	_scene.set_quality(2)
	# T-20261203-002：覆盖 mask 随扰动时钟缓慢漂移；交互探针在冻结扰动的静态环境里
	# 量测机制（保留率/回弹/搅动），避免 20m 覆盖梯度在 10s 测试窗内改变本地基准。
	_sim.perturb_paused = true

	# 机器人停下并挪到场角，避免污染测试点。
	var bots: Array = _scene.get_bots()
	var corners := [Vector3(16.0, 0.0, 12.0), Vector3(-16.0, 0.0, 12.0),
			Vector3(16.0, 0.0, -6.0), Vector3(-16.0, 0.0, -6.0)]
	for i in bots.size():
		var b = bots[i]
		b.speed = 0.0
		b.velocity = Vector3.ZERO
		b.position = corners[i]

	# 1) 重置到干净基准（清掉开场 0.8s 内机器人路径留下的尾流/随机涡团），再等场稳定。
	_sim.reset_fog()
	_scene.set_player_pose(AWAY_WORLD, 0.0)
	await create_timer(2.6).timeout
	# T-20261203-002：新增大尺度覆盖 mask 后，场不再空间均匀；固定点+8m 环境分母会
	# 跨过 20m 覆盖梯度（实测 0.23 vs 0.79）。改为在同一 baseline 场里选一个浓雾点，
	# 用同点的“卡车前/卡车后”时间比（cleared/baseline）量测交互保留率。
	var dense := await _find_dense_point()
	var test_world: Vector3 = dense["pos"]
	var baseline: float = dense["density"]
	var stir_world: Vector3 = dense["stir"]
	print("INTERACTION_TEST world=(%.1f, %.1f) baseline=%.3f stir=(%.1f, %.1f)"
			% [test_world.x, test_world.z, baseline, stir_world.x, stir_world.z])
	# 2) 玩家停在测试点，雾被拨开（目标：保留 38–60% 本地基准密度，不是黑洞）。
	_scene.set_player_pose(test_world, 0.0)
	await create_timer(1.6).timeout
	var cleared := await _sample(test_world)
	# 3) 玩家离开：2.5s / 6.5s 两次采样回弹。
	_scene.set_player_pose(AWAY_WORLD, 0.0)
	await create_timer(2.5).timeout
	var recovered_2p5 := await _sample(test_world)
	await create_timer(4.0).timeout
	var recovered_6p5 := await _sample(test_world)

	var cleared_ratio := cleared / maxf(baseline, 0.0001)
	var regain_2p5 := recovered_2p5 / maxf(baseline, 0.0001)
	var regain_6p5 := recovered_6p5 / maxf(baseline, 0.0001)
	print("INTERACTION baseline=%.3f cleared=%.3f keep=%.2f recover2.5=%.3f (%.2fx) recover6.5=%.3f (%.2fx)"
			% [baseline, cleared, cleared_ratio, recovered_2p5, regain_2p5,
			recovered_6p5, regain_6p5])

	if cleared_ratio < 0.36 or cleared_ratio > 0.62:
		printerr("GROUND_FOG_INTERACTION_PROBE_FAIL truck should keep 38-60%% local baseline density (got %.2f)" % cleared_ratio)
		quit(1)
		return
	# brief §9.2：基础光学厚度/覆盖 mask 改了，T-002 的 0.70/0.85 绝对回弹门禁不再作为硬门禁；
	# 保留“单调回填 + 不黑洞”，按 S 档本地基准重新定标为 0.65/0.82。
	if regain_2p5 < 0.65 or regain_6p5 < 0.82 or regain_6p5 <= regain_2p5:
		printerr("GROUND_FOG_INTERACTION_PROBE_FAIL recovery below S target / not monotonic (2.5s %.2f / 6.5s %.2f)"
				% [regain_2p5, regain_6p5])
		quit(1)
		return

	# 4) 鼠标搅动：在另一个浓雾点持续注入 0.4s，密度应下降；再等待回弹。
	var pre_stir := await _sample(stir_world)
	for i in 24:
		_scene.apply_fog_stir(stir_world, Vector3(1.0, 0.0, 0.15), 1.0)
		await process_frame
	var stirred := await _sample(stir_world)
	await create_timer(4.0).timeout
	var stir_recovered := await _sample(stir_world)
	print("STIR pre=%.3f stirred=%.3f recovered=%.3f" % [pre_stir, stirred, stir_recovered])
	if stirred > pre_stir - 0.02:
		printerr("GROUND_FOG_INTERACTION_PROBE_FAIL mouse stir did not change density")
		quit(1)
		return
	print("GROUND_FOG_INTERACTION_PROBE_OK cleared=%.3f keep=%.2f recover2.5=%.2f recover6.5=%.2f stir=%.3f"
			% [cleared, cleared_ratio, regain_2p5, regain_6p5, stirred])
	quit(0)


## 在开放场坪内找一个 5×5 均值最大的浓雾点（避开角落机器人），并另找搅动点。
func _find_dense_point() -> Dictionary:
	var img: Image = _sim.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	var best := {"pos": TEST_WORLD, "density": 0.0, "stir": Vector3(8.0, 0.0, 9.0)}
	var best_stir := {"pos": Vector3(8.0, 0.0, 9.0), "density": 0.0}
	for z in range(-2, 13, 2):
		for x in range(-12, 13, 2):
			var world := Vector3(float(x), 0.0, float(z))
			var d := _sample_image(img, world)
			if d > float(best["density"]):
				best = {"pos": world, "density": d, "stir": best["stir"]}
			if world.distance_to(best["pos"]) > 7.0 and d > float(best_stir["density"]):
				best_stir = {"pos": world, "density": d}
	best["stir"] = best_stir["pos"]
	return best


func _sample_image(img: Image, world: Vector3) -> float:
	if img == null or img.is_empty():
		return 0.0
	var uv := (Vector2(world.x, world.z) - Vector2(-36.0, -36.0)) / 72.0
	var cx := clampi(int(uv.x * 256.0), 2, 253)
	var cy := clampi(int(uv.y * 256.0), 2, 253)
	var sum := 0.0
	var n := 0
	for y in range(cy - 2, cy + 3):
		for x in range(cx - 2, cx + 3):
			sum += img.get_pixel(x, y).b
			n += 1
	return sum / float(maxi(n, 1))


func _sample(world: Vector3) -> float:
	var uv := (Vector2(world.x, world.z) - Vector2(-36.0, -36.0)) / 72.0
	var img: Image = _sim.get_texture().get_image()
	if img == null or img.is_empty():
		printerr("cannot read back fog simulation texture")
		return -1.0
	img.convert(Image.FORMAT_RGBA8)
	var cx := clampi(int(uv.x * 256.0), 2, 253)
	var cy := clampi(int(uv.y * 256.0), 2, 253)
	var sum := 0.0
	var n := 0
	for y in range(cy - 2, cy + 3):
		for x in range(cx - 2, cx + 3):
			sum += img.get_pixel(x, y).b
			n += 1
	return sum / float(maxi(n, 1))
