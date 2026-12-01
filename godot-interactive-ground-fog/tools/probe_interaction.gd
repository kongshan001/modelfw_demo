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

	# 机器人停下并挪到场角，避免污染测试点。
	var bots: Array = _scene.get_bots()
	var corners := [Vector3(16.0, 0.0, 12.0), Vector3(-16.0, 0.0, 12.0),
			Vector3(16.0, 0.0, -6.0), Vector3(-16.0, 0.0, -6.0)]
	for i in bots.size():
		var b = bots[i]
		b.speed = 0.0
		b.velocity = Vector3.ZERO
		b.position = corners[i]

	# 1) 玩家远离，等待基准密度。
	_scene.set_player_pose(AWAY_WORLD, 0.0)
	await create_timer(2.6).timeout
	var baseline := await _sample(TEST_WORLD)
	# 2) 玩家停在测试点，雾被拨开。
	_scene.set_player_pose(TEST_WORLD, 0.0)
	await create_timer(1.6).timeout
	var cleared := await _sample(TEST_WORLD)
	# 3) 玩家离开，等待回弹。
	_scene.set_player_pose(AWAY_WORLD, 0.0)
	await create_timer(4.5).timeout
	var recovered := await _sample(TEST_WORLD)

	var drop := baseline - cleared
	var regain := recovered - cleared
	var fraction := regain / maxf(drop, 0.0001)
	print("INTERACTION baseline=%.3f cleared=%.3f recovered=%.3f drop=%.3f regain=%.3f fraction=%.2f"
			% [baseline, cleared, recovered, drop, regain, fraction])

	if drop < 0.06:
		printerr("GROUND_FOG_INTERACTION_PROBE_FAIL density did not clear under the truck")
		quit(1)
		return
	if regain < 0.04 or fraction < 0.55:
		printerr("GROUND_FOG_INTERACTION_PROBE_FAIL density did not recover after the truck left")
		quit(1)
		return

	# 4) 鼠标搅动：持续注入 0.4s，测试点密度应下降；再等待回弹。
	var stir_world := Vector3(8.0, 0.0, 9.0)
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
	print("GROUND_FOG_INTERACTION_PROBE_OK cleared=%.3f recovered=%.3f fraction=%.2f stir=%.3f"
			% [cleared, recovered, fraction, stirred])
	quit(0)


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
