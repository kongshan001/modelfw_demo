extends SceneTree

# 滚珠冲刺 smoke：赛道/碰撞/物理/AI/检查点/排名/变种/出界/终点/重开/UI。
# 用法：godot --headless --path godot-marble-race -s tools/smoke_marble_race.gd
# 末行输出 MARBLE_RACE_SMOKE_OK；任何失败输出 FAIL 并以非 0 退出。

var _checks := 0
var _failures: Array[String] = []
var _scene
var _track

func _initialize() -> void:
	Engine.max_fps = 0
	OS.low_processor_usage_mode_sleep_usec = 0
	call_deferred("_run")

func _run() -> void:
	_scene = load("res://scenes/race.tscn").instantiate()
	root.add_child(_scene)
	await process_frame
	await physics_frame
	_track = _scene.track
	print("— 赛道与碰撞 —")
	_test_track()
	print("— 弹珠/物理 —")
	await _test_physics()
	print("— AI / 排名 / 变数 —")
	await _test_ai_events()
	print("— 加速带 / 检查点 / 终点 —")
	await _test_boost_checkpoints_finish()
	print("— 出界 / R 重置 / 重开 / UI —")
	await _test_reset_restart_ui()
	print("checks=%d failures=%d" % [_checks, _failures.size()])
	if _failures.is_empty():
		print("MARBLE_RACE_SMOKE_OK")
		quit(0)
	else:
		for failure in _failures:
			printerr("FAIL " + failure)
		quit(1)

func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("PASS  " + message)
	else:
		_failures.append(message)
		printerr("FAIL  " + message)

func _wait_physics(count: int) -> void:
	for i in count:
		await physics_frame

func _test_track() -> void:
	_check(_track != null, "赛道节点存在")
	_check(_track.positions.size() > 1500, "中心线采样 > 1500（实际 %d）" % _track.positions.size())
	_check(_track.total_length > 1800.0 and _track.total_length < 1950.0, "赛道全长约 1.86 km（实际 %.2f）" % _track.total_length)
	_check(_track.finish_s > 1700.0 and _track.finish_s < 1850.0, "终点 s 合理（实际 %.2f）" % _track.finish_s)
	_check(_track.checkpoints.size() == 3 and _track.checkpoints[0] < _track.checkpoints[1] and _track.checkpoints[1] < _track.checkpoints[2], "3 个检查点升序")
	_check(_track.pads.size() == 8, "8 条加速带")
	_check(_track.boulders.size() == 8, "8 颗摆滚石")
	_check(_track.ramps.size() == 2, "2 个跳台")
	_check(_track.tunnels.size() == 2, "2 段隧道")
	_check(_track.track_body != null and _track.track_body is StaticBody3D, "赛道 StaticBody3D 存在")
	var shape_ok := false
	var faces := 0
	if _track.track_body != null:
		for child in _track.track_body.get_children():
			if child is CollisionShape3D:
				var shape: Shape3D = child.shape
				if shape is ConcavePolygonShape3D:
					shape_ok = true
					faces = (shape as ConcavePolygonShape3D).get_faces().size() / 3
	_check(shape_ok, "碰撞使用 ConcavePolygonShape3D")
	_check(faces > 10000, "碰撞三角面 > 10000（实际 %d）" % faces)
	var ray_ok := 0
	for s in [60.0, 500.0, 1100.0, 1600.0]:
		var p: Vector3 = _track.point_at(s, 0.0, 8.0)
		var space = _scene.get_world_3d().direct_space_state
		var params := PhysicsRayQueryParameters3D.create(p, p - Vector3.UP * 20.0, 1)
		var hit: Dictionary = space.intersect_ray(params)
		if not hit.is_empty():
			ray_ok += 1
	_check(ray_ok == 4, "四个位置向下射线命中赛道（%d/4）" % ray_ok)
	var mesh_instance := _track.get_node_or_null("RoadMesh") as MeshInstance3D
	_check(mesh_instance != null and mesh_instance.mesh is ArrayMesh, "赛道视觉网格 ArrayMesh")
	if mesh_instance != null:
		var mat: Material = mesh_instance.mesh.surface_get_material(0)
		_check(mat is StandardMaterial3D and (mat as StandardMaterial3D).shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED, "赛道材质 unshaded（GL 直射光兼容）")
	_check(_track.get_labels().size() == 5, "起点/3 检查点/终点共 5 个 Label3D")

func _test_physics() -> void:
	_check(_scene.racers.size() == 4, "4 颗弹珠")
	_check(_scene.player != null and _scene.racers[0] == _scene.player, "玩家是第 0 颗弹珠")
	var shape_ok := true
	for racer in _scene.racers:
		var found := false
		for child in racer.get_children():
			if child is CollisionShape3D and (child as CollisionShape3D).shape is SphereShape3D:
				var sphere := (child as CollisionShape3D).shape as SphereShape3D
				if absf(sphere.radius - MarbleRacer.RADIUS) < 0.001:
					found = true
		shape_ok = shape_ok and found
	_check(shape_ok, "每颗弹珠 SphereShape3D 半径 0.55")
	_scene.set_seed(12345)
	_scene.set_player_autopilot(true)
	_scene.start_race()
	_scene.skip_countdown()
	_check(_scene.phase == 2, "跳过倒计时后进入比赛")
	var start_s: float = _scene.player.progress_s
	await _wait_physics(300)
	var s_after: float = _scene.player.progress_s
	_check(s_after > start_s + 40.0, "5 s 后玩家前进 > 40 m（实际 %.1f）" % (s_after - start_s))
	_check(_scene.player.linear_velocity.length() > 5.0, "弹珠速度 > 5 m/s")
	_check(_scene.player.last_height < MarbleRacer.RADIUS + 1.2, "弹珠贴地行驶")
	var ai_ok := true
	for i in range(1, 4):
		if _scene.racers[i].progress_s < 10.0:
			ai_ok = false
	_check(ai_ok, "3 名 AI 都在前进")
	# 跳跃
	_scene.player.request_jump()
	await _wait_physics(4)
	var airborne: bool = _scene.player.last_height > MarbleRacer.RADIUS + 0.15
	_check(airborne, "空格/request_jump 使弹珠离地（h=%.2f）" % _scene.player.last_height)
	await _wait_physics(40)
	# 转向：左右各给 0.5 s，比较横向速度
	_scene.set_player_autopilot(false)
	_scene.set_control_override({"steer": 1.0, "throttle": 0.6, "brake": 0.0, "jump": false})
	await _wait_physics(30)
	var lat_right: float = _scene.player.lateral_speed()
	_check(lat_right > 0.5, "向右转向产生正横向速度（%.2f）" % lat_right)
	_scene.set_control_override({"steer": -1.0, "throttle": 0.6, "brake": 0.0, "jump": false})
	await _wait_physics(30)
	var lat_left: float = _scene.player.lateral_speed()
	_check(lat_left < lat_right, "向左转向改变横向速度（%.2f -> %.2f）" % [lat_right, lat_left])
	_scene.clear_control_override()
	_scene.set_player_autopilot(true)
	# 物理插值与固定 tick
	_check(Engine.physics_ticks_per_second == 60, "物理 tick = 60 Hz")
	_check(ProjectSettings.get_setting("physics/common/physics_interpolation") == true, "物理插值已开启")

func _test_ai_events() -> void:
	var ranks := {}
	for racer in _scene.racers:
		ranks[racer.rank] = true
	_check(ranks.size() == 4, "4 个不同名次（实际 %d）" % ranks.size())
	var states: Array = _scene.get_boulder_states()
	_check(states.size() == 8, "滚石状态 8 条")
	var u0: float = states[0]["u"]
	await _wait_physics(60)
	var u1: float = _scene.get_boulder_states()[0]["u"]
	_check(absf(u1 - u0) > 0.02, "滚石在横向摆动（Δu=%.3f）" % absf(u1 - u0))
	_scene.debug_trigger_burst(1)
	_check(_scene.racers[1].burst_timer > 0.0, "AI 冲刺计时器生效")
	_scene.debug_trigger_wind(-1.0)
	_check(_scene.wind_strength < 0.0, "侧风已触发（向左）")
	_check(_scene.racers[0].wind_strength < 0.0, "侧风传递到弹珠")
	await _wait_physics(200)
	_check(absf(_scene.wind_strength) < 0.01, "3.2 s 后侧风停止")
	_scene.toggle_camera()
	_check(_scene.camera_mode == 1, "C 切换到高空视角")
	_scene.snap_camera()
	await process_frame
	_scene.toggle_camera()
	_check(_scene.camera_mode == 0, "再按 C 回到追尾视角")

func _test_boost_checkpoints_finish() -> void:
	# 把玩家放到第一条加速带前，关闭自驾，让它直接滚过。
	var pad: Dictionary = _track.pads[0]
	var pad_s: float = pad["s"]
	var pad_u: float = pad["lane"]
	_scene.set_player_autopilot(false)
	_scene.debug_place_player(pad_s - 8.0, pad_u)
	var frame: Dictionary = _track.frame_at(pad_s - 8.0)
	_scene.player.linear_velocity = (frame["tangent"] as Vector3) * 12.0
	_scene.set_control_override({"steer": 0.0, "throttle": 1.0, "brake": 0.0, "jump": false})
	await _wait_physics(80)
	_check(_scene.player.boost_timer > 0.0 or _scene.player.pad_cooldown > 0.0, "压过加速带触发加速")
	_scene.clear_control_override()
	_scene.set_player_autopilot(true)
	# 检查点：设置比赛时间后依次传送到检查点之后
	var cp_times := [21.0, 43.0, 65.0]
	for i in _track.checkpoints.size():
		_scene.debug_set_race_time(cp_times[i])
		_scene.debug_place_player(float(_track.checkpoints[i]) + 3.0, 0.0)
		await _wait_physics(3)
	_check(_scene.player.checkpoint_index == 3, "依次通过 3 个检查点（实际 %d）" % _scene.player.checkpoint_index)
	_check(_scene.player.splits.size() == 3, "记录 3 个分段")
	_check(absf(_scene.player.splits[0] - 21.0) < 0.5, "CP1 分段时间正确（%.1f）" % _scene.player.splits[0])
	# 终点：设置时间、放到终点前并给向前的速度
	_scene.debug_set_race_time(86.0)
	var fin_s: float = _track.finish_s
	_scene.debug_place_player(fin_s - 6.0, 0.0)
	var fframe: Dictionary = _track.frame_at(fin_s - 6.0)
	_scene.player.linear_velocity = (fframe["tangent"] as Vector3) * 16.0
	_scene.set_control_override({"steer": 0.0, "throttle": 1.0, "brake": 0.0, "jump": false})
	await _wait_physics(60)
	_check(_scene.player.finished, "玩家冲过终点")
	_check(_scene.phase == 3, "状态机进入结算")
	_check(_scene.player.finish_time > 85.5 and _scene.player.finish_time < 90.0, "完赛时间记录（%.1f s）" % _scene.player.finish_time)
	var st: Dictionary = _scene.get_state()
	var rows: Array = st["racers"]
	_check(rows.size() == 4, "结算包含 4 名选手")
	var finished_count := 0
	for r in rows:
		if bool(r["finished"]):
			finished_count += 1
	_check(finished_count >= 1, "至少 1 名选手有完成时间")
	_check(_scene.player.rank >= 1 and _scene.player.rank <= 4, "玩家名次有效（%d）" % _scene.player.rank)
	await process_frame
	_check(_scene.ui._results.visible, "结算 UI 显示")
	_check(not _scene.ui._clock.text.is_empty(), "HUD 计时文本非空")

func _test_reset_restart_ui() -> void:
	# 重开
	_scene.restart_race()
	_check(_scene.phase == 1, "重开后进入倒计时")
	_check(_scene.race_time < 0.1, "重开后比赛时间归零")
	_check(_scene.player.checkpoint_index == 0 and _scene.player.splits.is_empty(), "重开后检查点/分段清零")
	_check(not _scene.player.finished, "重开后完赛标记清零")
	_check(not _scene.ui._results.visible, "重开后结算 UI 隐藏")
	_scene.skip_countdown()
	await _wait_physics(80)
	_check(_scene.phase == 2, "重开后可再次发车")
	# 出界：直接把玩家丢到赛道下方
	var oob_before: int = _scene.player.oob_count
	_scene.debug_place_player(200.0, 0.0)
	_scene.player.global_position += Vector3(0, -40.0, 0)
	await _wait_physics(4)
	_check(_scene.player.oob_count == oob_before + 1, "出界计数 +1")
	_check(_scene.player.progress_s < 230.0, "出界后回到检查点/起点附近（s=%.1f）" % _scene.player.progress_s)
	# R 回检查点：先过一个检查点
	_scene.debug_set_race_time(30.0)
	_scene.debug_place_player(float(_track.checkpoints[0]) + 3.0, 0.0)
	await _wait_physics(3)
	var respawn_expect: float = _track.checkpoints[0]
	_scene.player.reset_to_checkpoint(true)
	await _wait_physics(2)
	_check(absf(_scene.player.progress_s - (respawn_expect + 1.0)) < 3.0, "R 回到最近检查点（s=%.1f）" % _scene.player.progress_s)
	# UI 数据与地图
	var st: Dictionary = _scene.get_state()
	_check(int(st["phase"]) == 2, "state 快照在比赛中")
	_check(float(st["finish_s"]) > 1700.0, "state.finish_s 正确")
	_check(_scene.ui._progress != null, "进度条控件存在")
	_check(_scene.ui._minimap != null, "小地图控件存在")
	_check(_scene.ui._speed_label.text.is_valid_int(), "速度文本是整数")
	_scene.return_to_menu()
	_check(_scene.phase == 0, "返回标题")
	_check(_scene.ui._menu.visible, "标题 UI 显示")
	await process_frame
	# 资源/绘制信息接口
	_check(_scene.get_draw_calls() >= 0, "draw call 查询接口可用")
	_check(_scene.world.get_stats()["trees"] > 50, "崖顶树木 > 50（%d）" % int(_scene.world.get_stats()["trees"]))
