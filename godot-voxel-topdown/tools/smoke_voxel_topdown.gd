extends SceneTree

# 无头验收：地形 / MultiMesh 批次 / 渲染设置 / 机器人物理与移动 /
# 火把交互与计数 / HUD / 相机 / 重置。
# 末行必须为 VOXEL_TOPDOWN_SMOKE_OK。
# 用法：godot --headless --path godot-voxel-topdown -s tools/smoke_voxel_topdown.gd

var _fails: Array[String] = []
var _checks := 0


func _initialize() -> void:
	_run()


func _check(cond: bool, message: String) -> void:
	_checks += 1
	if cond:
		print("PASS ", message)
	else:
		print("FAIL ", message)
		_fails.append(message)


func _run() -> void:
	var scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await physics_frame
	await create_timer(0.25).timeout

	var world = scene.get_world()
	var robot = scene.get_robot()
	var camera = scene.get_camera()
	var hud = scene.get_hud()
	_check(world != null, "voxel world exists")
	_check(robot != null, "robot exists")
	_check(camera != null, "follow camera exists")
	_check(hud != null, "Chinese HUD exists")

	# ── 世界 / MultiMesh 设计 ──────────────────────────────────
	var st: Dictionary = world.stats()
	_check(int(st["voxel_instances"]) > 1500, "voxel instances > 1500 (%d)" % int(st["voxel_instances"]))
	_check(int(st["multimesh_count"]) == 9, "9 MultiMesh batches (%d)" % int(st["multimesh_count"]))
	_check(int(st["tree_count"]) >= 12, "at least 12 trees (%d)" % int(st["tree_count"]))
	_check(int(st["rock_count"]) >= 10, "at least 10 rock clusters (%d)" % int(st["rock_count"]))
	_check(int(st["prop_colliders"]) >= 40, "prop colliders >= 40 (%d)" % int(st["prop_colliders"]))
	_check(int(st["torch_total"]) == 6, "six torches")
	_check(int(st["torch_lit"]) == 2, "default two torches lit")
	_check(world.find_children("*", "MultiMeshInstance3D", true, false).size() == 9,
			"nine MultiMeshInstance3D nodes")
	_check(world.find_children("*", "MeshInstance3D", true, false).size() <= 48,
			"no per-voxel MeshInstance nodes (<=48 mesh nodes)")
	_check(world.get_node_or_null("BatchContactShadows") != null, "contact shadow batch exists")
	_check(world.get_node_or_null("TerrainCollision") != null, "terrain trimesh collision exists")
	_check(world.get_node_or_null("BoundaryWalls") != null, "boundary walls exist")
	_check(world.get_node_or_null("PropCollision") != null, "prop collision exists")

	# ── 渲染设置 ───────────────────────────────────────────────
	var we := scene.get_node_or_null("NightEnvironment") as WorldEnvironment
	_check(we != null and we.environment != null, "WorldEnvironment present")
	if we != null and we.environment != null:
		_check(we.environment.fog_enabled, "night fog enabled")
		_check(we.environment.glow_enabled, "glow enabled")
		_check(we.environment.tonemap_mode == Environment.TONE_MAPPER_FILMIC, "filmic tonemap")
	var moon := scene.get_node_or_null("Moonlight") as DirectionalLight3D
	_check(moon != null and moon.shadow_enabled, "moonlight with shadows")
	var omnis: Array = scene.find_children("*", "OmniLight3D", true, false)
	_check(omnis.size() == 8, "eight omni lights: six torches + campfire + robot (%d)" % omnis.size())
	_check(camera.projection == Camera3D.PROJECTION_ORTHOGONAL, "camera is orthographic")
	_check(camera.current, "camera is current")
	_check(camera.size > 5.0 and camera.size < 33.0, "orthographic view size in range")

	# ── HUD ────────────────────────────────────────────────────
	_check(hud._torch_value.text == "2 / 6", "HUD shows 2 / 6 torches")
	_check(not hud._prompt_panel.visible, "interaction prompt hidden at spawn")
	_check(hud._help_panel.visible, "controls panel visible")
	_check(hud._objective_label.text.contains("点亮"), "objective label wired")
	hud.toast("测试提示")
	_check(hud._toast_panel.visible, "toast shows")
	hud.set_debug_visible(true)
	_check(hud._debug_panel.visible, "debug panel toggles")
	hud.set_debug_visible(false)

	# ── 物理 / 移动 ────────────────────────────────────────────
	var spawn: Vector3 = scene.get_spawn_point()
	_check(robot.global_position.distance_to(spawn) < 0.5, "robot spawns at camp entrance")
	await _wait_physics(50)
	_check(robot.is_on_floor(), "robot lands on terrain")
	_check(absf(robot.global_position.y - spawn.y) < 0.15,
			"robot rests on camp surface y=%.2f" % robot.global_position.y)
	var p0: Vector3 = robot.global_position
	Input.action_press("move_forward")
	await _wait_physics(24)
	Input.action_release("move_forward")
	var moved: float = robot.global_position.distance_to(p0)
	_check(moved > 0.25, "WASD moves robot (%.2f m)" % moved)

	# ── 火把交互 ───────────────────────────────────────────────
	var torch0: Vector3 = world.torch_position(0)
	scene.teleport_robot(torch0 + Vector3(1.4, 0.0, -0.6))
	await process_frame
	await process_frame
	_check(scene.current_torch_index() == 0, "nearest torch is torch 0")
	_check(hud._prompt_panel.visible, "prompt appears near torch")
	_check(hud._prompt_label.text.contains("熄灭"), "prompt reads extinguish for lit torch")
	var lit: bool = scene.interact()
	_check(lit == false, "interacting with lit torch extinguishes it")
	_check(world.lit_torch_count() == 1, "torch count down to 1")
	lit = scene.interact()
	_check(lit == true, "interacting again lights torch")
	_check(world.lit_torch_count() == 2, "torch count back to 2")
	_check(world.is_torch_lit(0), "torch 0 lit state stored")
	var light0 := world.find_child("Torch0Light", true, false) as OmniLight3D
	_check(light0 != null and light0.visible, "torch 0 light visible")
	_check(light0 != null and light0.light_energy > 1.0, "torch 0 light energy > 1")
	await create_timer(0.3).timeout
	_check(hud._torch_value.text == "2 / 6", "HUD torch counter refreshed")

	# 远离火把时不可交互
	scene.teleport_robot(Vector3(0.0, 3.0, 3.0))
	await process_frame
	_check(scene.current_torch_index() == -1, "no torch in range at camp center")
	_check(scene.interact() == false, "interact returns false without torch")

	# ── 全部点亮 / HUD 目标 ────────────────────────────────────
	scene.light_all_torches(true)
	await create_timer(0.3).timeout
	_check(world.lit_torch_count() == 6, "all six torches lit")
	_check(hud._torch_value.text == "6 / 6", "HUD shows 6 / 6")
	_check(hud._objective_label.text.contains("达成"), "objective marked complete")
	scene.light_all_torches(false)
	_check(world.lit_torch_count() == 0, "all torches can be extinguished")

	# ── 冻结姿态 / 相机 / 重置 / UI ────────────────────────────
	scene.freeze_robot(1.1, 1.0)
	_check(robot.is_frozen(), "robot freeze pose for screenshots")
	scene.unfreeze_robot()
	_check(not robot.is_frozen(), "robot unfreezes")
	var cam_to_robot: float = camera.global_position.distance_to(robot.global_position)
	_check(cam_to_robot > 20.0, "camera sits at a distance (%.1f)" % cam_to_robot)
	scene.set_view(45.0, 60.0, 12.0)
	await process_frame
	_check(is_equal_approx(camera.view_size, 12.0), "set_view updates ortho size")
	_check(is_equal_approx(camera.yaw, 45.0), "set_view updates yaw")
	scene.set_ui_visible(false)
	_check(not hud.is_ui_visible(), "UI can be hidden")
	scene.set_ui_visible(true)
	_check(hud.is_ui_visible(), "UI can be shown")
	# 高处掉落：应落在营地地形上而不是穿透。
	scene.teleport_robot(spawn + Vector3(3.0, 4.0, 1.0))
	await _wait_physics(90)
	_check(robot.global_position.y > 0.0, "robot stays above sea after fall")
	_check(robot.is_on_floor(), "robot lands after high drop")
	scene.get_robot().respawn()
	await _wait_physics(10)
	_check(robot.global_position.distance_to(spawn) < 0.6, "respawn returns to camp entrance")
	await _wait_physics(30)
	_check(robot.is_on_floor(), "robot settles on floor after respawn")

	print("SMOKE_RESULTS checks=%d failed=%d" % [_checks, _fails.size()])
	if _fails.is_empty():
		print("VOXEL_TOPDOWN_SMOKE_OK")
		quit(0)
	else:
		for f in _fails:
			printerr("FAILED: " + f)
		quit(1)


func _wait_physics(n: int) -> void:
	for i in n:
		await physics_frame
