extends SceneTree
# 真实 GPU 截图矩阵（1280×720 SubViewport）：标题 / 机甲特写 / 无限地形远景 / 环门 /
# 战斗 HUD / 爆炸 / 三种敌机 / 加力残影 / 参数面板 / 机体损毁 / 暂停 / 干净远景。
# 用法：godot --path godot-mecha-infinite --resolution 1280x720 -s tools/screenshot_mecha_infinite.gd
# 末行 MECHA_INFINITE_SHOTS_OK。

const OUT := "res://shots"
const SIZE := Vector2i(1280, 720)

var _vp: SubViewport
var _scene
var _shot_names: Array[String] = []


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	call_deferred("_run")


func _run() -> void:
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.size_2d_override = SIZE
	_vp.size_2d_override_stretch = true
	_vp.own_world_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.msaa_3d = Viewport.MSAA_DISABLED
	root.add_child(_vp)
	_scene = load("res://scenes/main.tscn").instantiate()
	_vp.add_child(_scene)
	await _wait(16)
	_scene.set_process(false)
	print("GPU=", RenderingServer.get_video_adapter_name(), " method=", ProjectSettings.get_setting("rendering/renderer/rendering_method"))

	# 1) 标题
	_adv(100)
	await _shot("01_title")

	# 2) 机甲特写（隐藏 HUD，照片机位，加力姿态）
	_start_clean()
	_scene.hud.visible = false
	_scene.in_move = Vector2(0.0, 1.0)
	_scene.in_boost = true
	_adv(26)
	_scene.cam_yaw = 0.6
	_adv(14)
	_photo_mecha(34.0, 10.2, 1.9, 44.0)
	_adv(3)
	await _shot("02_mecha_closeup")
	_scene.in_boost = false
	_scene.in_move = Vector2.ZERO
	_scene.debug_clear_cam()
	_scene.hud.visible = true

	# 3) 无限地形远景（传送近环门，游戏镜头 + HUD，向前巡航）
	_start_clean()
	var gate: Vector3 = _scenic_gate()
	var p3: Vector3 = gate + Vector3(-26.0, 0.0, 34.0)
	var dg3: Vector3 = gate - p3
	dg3.y = 0.0
	var yaw3: float = atan2(-dg3.x, -dg3.z)
	_teleport(p3, yaw3, 0.14)
	_scene.in_move = Vector2(0.0, 1.0)
	_adv(64)
	_scene.in_move = Vector2.ZERO
	await _shot("03_vista_infinite")

	# 4) 环门近景（照片机位：机甲 + 金环塔）
	_start_clean()
	_scene.hud.visible = false
	var gp: Vector3 = _scenic_gate()
	var gd: Vector3 = Vector3(0.55, 0.0, 0.83).normalized()
	var p4: Vector3 = gp + gd * 24.0
	var yaw4: float = atan2(gd.x, gd.z)
	_teleport(p4, yaw4, 0.02)
	_adv(46)
	var gp2: Vector3 = _scene.world.nearest_gate(_scene.player_pos, 200.0)
	var cam4: Vector3 = _scene.player_pos + gd * 11.5 + Vector3(0.0, 5.2, 0.0) + Vector3(-gd.z, 0.0, gd.x) * 3.5
	_scene.debug_photo_cam(cam4, gp2 + Vector3(0.0, 12.0, 0.0), 62.0)
	_adv(3)
	await _shot("04_ring_gate")
	_scene.debug_clear_cam()
	_scene.hud.visible = true

	# 5) 战斗 HUD（机炮命中 + 伤害数字 + 准星）
	_start_clean()
	_scene.cam_yaw = 0.0
	_scene.cam_pitch = 0.12
	var d1: int = _scene.debug_spawn_enemy(_scene.E_DRONE, Vector3(-3.0, 0.0, -16.0))
	var d2: int = _scene.debug_spawn_enemy(_scene.E_DRONE, Vector3(5.0, 0.0, -20.0))
	var t1: int = _scene.debug_spawn_enemy(_scene.E_TURRET, Vector3(-7.5, 0.0, -21.0))
	var m1: int = _scene.debug_spawn_enemy(_scene.E_MECH, Vector3(7.5, 0.0, -24.0))
	_adv(12)
	_scene.cam_yaw = 0.0
	_scene.cam_pitch = 0.10
	_scene.in_fire = true
	for i in 110:
		_adv(1)
		if _scene.hit_marker_t > 0.08 and _scene.vfx.dmg_spawned_total >= 2 and _scene.heat > 18.0:
			break
	_adv(1)
	await _shot("05_combat_hud")
	_scene.in_fire = false

	# 6) 导弹爆炸（集群无人机 + 导弹）
	_start_clean()
	_scene.cam_yaw = 0.0
	_scene.cam_pitch = 0.14
	for k in 4:
		_scene.debug_spawn_enemy(_scene.E_DRONE, Vector3(-4.0 + k * 2.6, 0.0, -19.0 - absf(k - 1.5) * 2.0))
	_adv(16)
	_scene.cam_yaw = 0.0
	_scene.cam_pitch = 0.12
	_scene.in_missile_edge = true
	_adv(2)
	var guard: int = 0
	while _scene.explosions_total == 0 and guard < 120:
		_adv(1)
		guard += 1
	_adv(3)
	await _shot("06_explosion")

	# 7) 三种敌机阵容（隐藏 HUD，照片机位）
	_start_clean()
	_scene.hud.visible = false
	_scene.cam_yaw = 0.0
	_scene.cam_pitch = 0.12
	_scene.debug_spawn_enemy(_scene.E_DRONE, Vector3(-7.0, 0.0, -10.0))
	_scene.debug_spawn_enemy(_scene.E_TURRET, Vector3(-2.0, 0.0, -14.0))
	_scene.debug_spawn_enemy(_scene.E_MECH, Vector3(7.5, 0.0, -11.0))
	_adv(22)
	var pp: Vector3 = _scene.player_pos
	_scene.debug_photo_cam(pp + Vector3(2.0, 4.8, 9.8), pp + Vector3(0.8, 0.5, -12.0), 60.0)
	_adv(3)
	await _shot("07_enemies_lineup")
	_scene.debug_clear_cam()
	_scene.hud.visible = true

	# 8) 加力残影 + HUD
	_start_clean()
	_scene.in_move = Vector2(0.0, 1.0)
	_scene.in_boost = true
	_adv(30)
	_scene.in_boost_edge = true
	_adv(10)
	_scene.cam_pitch = 0.2
	_adv(2)
	await _shot("08_mecha_boost")
	_scene.in_boost = false
	_scene.in_move = Vector2.ZERO

	# 9) 参数 / 性能面板（F3）
	_start_clean()
	_scene.debug_overlay = true
	_scene.cam_yaw = 0.0
	_scene.cam_pitch = 0.16
	_scene.debug_spawn_enemy(_scene.E_DRONE, Vector3(-4.0, 0.0, -26.0))
	_scene.debug_spawn_enemy(_scene.E_MECH, Vector3(8.0, 0.0, -32.0))
	_adv(30)
	_scene.in_fire = true
	_adv(14)
	_scene.in_fire = false
	_adv(4)
	await _shot("09_params_debug")
	_scene.debug_overlay = false

	# 10) 机体损毁界面
	_start_clean()
	_adv(20)
	_scene.debug_force_game_over()
	_adv(16)
	await _shot("10_gameover")

	# 11) 暂停界面
	_start_clean()
	_adv(30)
	_scene.debug_spawn_enemy(_scene.E_DRONE, Vector3(0.0, 0.0, -24.0))
	_adv(10)
	_scene.pause_game()
	_adv(2)
	await _shot("11_pause")
	_scene.resume_game()

	# 12) 干净远景（无 HUD，高空广角）
	_start_clean()
	_scene.hud.visible = false
	_teleport(gate + Vector3(40.0, 0.0, 46.0), 0.5, 0.2)
	_adv(50)
	var p12: Vector3 = _scene.player_pos
	_scene.debug_photo_cam(p12 + Vector3(-14.0, 17.0, 28.0), p12 + Vector3(2.0, 8.0, -55.0), 68.0)
	_adv(3)
	await _shot("12_vista_clean")
	_scene.debug_clear_cam()
	_scene.hud.visible = true

	var ok: bool = true
	for nm in _shot_names:
		if not FileAccess.file_exists("%s/%s.png" % [OUT, nm]):
			ok = false
			printerr("missing ", nm)
	print("MECHA_INFINITE_SHOTS_OK" if ok else "MECHA_INFINITE_SHOTS_FAIL", " n=", _shot_names.size())
	quit(0 if ok else 1)


func _start_clean() -> void:
	_scene.in_move = Vector2.ZERO
	_scene.in_fire = false
	_scene.in_boost = false
	_scene.in_boost_edge = false
	_scene.in_jump_edge = false
	_scene.in_missile_edge = false
	_scene.debug_clear_cam()
	_scene.debug_clear_enemies()
	_scene.heat = 0.0
	_scene.overheated = false
	_scene.hp = 100.0
	_scene.shield = 60.0
	_scene.energy = 100.0
	_scene.ammo = 8
	_scene.wave_state = 0
	_scene.wave_clear_t = 99999.0
	_scene.wave_queue_pos = 0
	_scene.wave_spawn_left = 0
	_scene.kills = 0
	_scene.score = 0
	_scene.explosions_total = 0
	_scene.hitstop_t = 0.0
	_scene.start_game()
	_scene.vfx.reset()
	_scene.debug_clear_enemies()
	_scene.wave_state = 0
	_scene.wave_clear_t = 99999.0
	_scene.wave_queue_pos = 0
	_scene.wave_spawn_left = 0
	_scene.score = 0
	_scene.kills = 0
	_scene.explosions_total = 0
	_scene.wave = 1
	_scene.wave_clear_t = 99999.0
	_scene.cam_shake = 0.0
	_scene.cam_yaw = 0.0
	_scene.cam_pitch = 0.22
	_scene._init_cam_snap()
	_scene.hud.visible = true
	_scene.debug_overlay = false
	_scene.state = _scene.STATE_PLAYING
	_scene._update_camera(0.016)
	_scene._update_mecha_pose(0.016)


func _scenic_gate() -> Vector3:
	var g: Vector3 = _scene.world.nearest_gate(_scene.spawn_pos, 100000.0)
	if g.x > 1e8:
		return _scene.spawn_pos + Vector3(0, 0, -60)
	return g


func _teleport(pos: Vector3, yaw: float, pitch: float) -> void:
	var p: Vector3 = pos
	p.y = _scene.world.height_at(p.x, p.z) + _scene.HOVER_BASE
	_scene.player_pos = p
	_scene.player_vel = Vector3.ZERO
	_scene.player_yaw = yaw
	_scene.cam_yaw = yaw
	_scene.cam_pitch = pitch
	_scene._init_cam_snap()
	_scene._update_camera(0.016)


func _photo_mecha(angle_deg: float, dist: float, height: float, fov: float) -> void:
	var p: Vector3 = _scene.player_pos
	var yaw: float = _scene.player_yaw
	var back: Vector3 = Vector3(sin(yaw), 0.0, cos(yaw))
	var right: Vector3 = Vector3(cos(yaw), 0.0, -sin(yaw))
	var ang: float = deg_to_rad(angle_deg)
	var dir: Vector3 = (back * cos(ang) + right * sin(ang)).normalized()
	_scene.debug_photo_cam(p + dir * dist + Vector3(0.0, height, 0.0), p + Vector3(0.0, 0.45, 0.0), fov)


func _adv(n: int, dt: float = 1.0 / 60.0) -> void:
	for i in n:
		_scene.advance(dt)


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _shot(shot_name: String) -> void:
	await _wait(2)
	await RenderingServer.frame_post_draw
	var image: Image = _vp.get_texture().get_image()
	var path: String = "%s/%s.png" % [OUT, shot_name]
	var err: int = image.save_png(ProjectSettings.globalize_path(path))
	if err != OK:
		printerr("FAILED save ", path, " err=", err)
	else:
		_shot_names.append(shot_name)
		print("SHOT ", path, " ", image.get_width(), "x", image.get_height())
