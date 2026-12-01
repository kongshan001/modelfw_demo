extends SceneTree

# 无头验收：2.5D/第三人称相机、精力/翻滚/完美闪避、格挡/弹反、四段连击、
# 密度与空间哈希、Break 架势/精英霸体/终极镜头、波次/Boss、死亡/检查点、
# HUD、MultiMesh 结构与 hit-stop 恢复。
# Run: godot --headless --path godot-horde-souls -s tools/smoke_horde_souls.gd

var game: HsGame
var player: HsPlayer
var horde: HsHorde
var hud: HsHud
var checks := 0
var fails: Array[String] = []
var done := false


func _initialize() -> void:
	var watchdog := create_timer(180.0)
	watchdog.timeout.connect(func() -> void:
		if not done:
			printerr("HORDE_SOULS_SMOKE_TIMEOUT checks=%d fails=%d" % [checks, fails.size()])
			quit(1))
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	await process_frame
	await process_frame
	game = scene as HsGame
	_check(game != null, "main scene 应为 HsGame")
	if game == null:
		_finish()
		return
	game.hitstop_enabled = false
	game.spawner_enabled = false
	game.set_capture_mode(true)
	game.hud.show_fps = false
	player = game.player
	horde = game.horde
	hud = game.hud
	await create_timer(0.35).timeout
	_check(player != null and horde != null and hud != null, "核心节点齐全")
	if player == null or horde == null or hud == null:
		_finish()
		return
	horde.set_combat_active(false)
	player.hit_invuln = 9999.0

	await _test_scene_and_camera()
	await _test_inputs_and_constants()
	await _test_stamina()
	await _test_dodge_and_block()
	await _test_perfect_dodge()
	await _test_parry()
	await _test_combo4_and_damage_numbers()
	await _test_elite_super_armor_and_break()
	await _test_lock_on()
	await _test_waves_and_boss()
	await _test_death_and_restart()
	await _test_boss_victory()
	await _test_density_and_hitstop_structure()
	_finish()


func _test_scene_and_camera() -> void:
	print("── SCENE / CAMERA ──")
	_check(game.level != null and game.fx != null and game.camera != null, "关卡/特效/相机已构建")
	_check(game.camera is Camera3D and game.camera.get_parent() is SpringArm3D, "相机在 SpringArm3D 上")
	_check(game.cam_pivot != null and game.cam_yaw_node != null, "相机枢轴存在")
	_check(game.camera_mode == HsGame.CameraMode.TOPDOWN, "默认镜头为 2.5D 俯视")
	_check(game.camera.projection == Camera3D.PROJECTION_ORTHOGONAL, "俯视使用正交近似")
	_check(is_equal_approx(game.camera.size, HsGame.TOP_CAMERA_SIZE), "俯视正交 size=%.1f" % game.camera.size)
	_check(is_equal_approx(game.spring.spring_length, HsGame.TOP_CAMERA_DISTANCE), "俯视距离 15m")
	_check(game.spring.collision_mask == 0, "俯视不启用 SpringArm 碰撞")
	_check(game.camera_mode_name() == "top", "镜头模式名 top")
	var view_h := game.get_viewport().get_visible_rect().size.y
	var feet_screen := game.camera.unproject_position(player.global_position)
	var head_screen := game.camera.unproject_position(player.global_position + Vector3.UP * 1.76)
	var player_screen_h := absf(head_screen.y - feet_screen.y) / maxf(view_h, 1.0)
	_check(player_screen_h >= 0.06 and player_screen_h <= 0.12, "2.5D 玩家屏高 6–12%%（实得 %.1f%%）" % (player_screen_h * 100.0))
	game.set_camera_mode(HsGame.CameraMode.THIRD_PERSON)
	_check(game.camera.projection == Camera3D.PROJECTION_PERSPECTIVE and is_equal_approx(game.camera.fov, 66.0), "第三人称恢复 FOV 66")
	_check(game.spring.collision_mask == 1 and is_equal_approx(game.spring.spring_length, 6.3), "第三人称 SpringArm 6.3m + 碰撞")
	game.set_camera_mode(HsGame.CameraMode.TOPDOWN)
	_check(game.camera_mode == HsGame.CameraMode.TOPDOWN, "可切回 2.5D")
	_check(player._uses_model, "玩家应加载 KayKit Knight CC0 模型")
	_check(player.anim != null and player.anim.has_animation("2H_Melee_Attack_Spin"), "玩家回旋斩动画存在")
	_check(player.anim.has_animation("Blocking") and player.anim.has_animation("Dodge_Forward"), "格挡/翻滚动画存在")
	_check(horde._body_mm != null and horde._body_mm.instance_count == HsHorde.MAX_MOBS, "潮骸 MultiMesh 池 192")
	_check(HsHorde.MAX_MOBS == 192, "MultiMesh 池上限 192")
	_check(horde.get_child_count() == 4, "潮骸渲染仅 4 个子节点（两档本体/影/预警）")
	_check(horde._grid_head.size() == HsHorde.GRID_N * HsHorde.GRID_N, "分离力空间哈希已分配")
	_check(horde.alive_count() == 40, "第 1 波开场 40 只潮骸（实得 %d）" % horde.alive_count())
	_check(game.fx != null and game.fx._burst_instance != null, "击杀爆散 MultiMesh 池存在")
	_check(hud.size.x > 0.0 and hud.size.y > 0.0, "HUD 铺满视口")
	_check(hud.font_ui != null, "HUD 中文字体已初始化")
	_check(HsLevel.ARENA_RADIUS >= 20.0, "竞技场半径 ≥ 20m")


func _test_inputs_and_constants() -> void:
	print("── INPUT / CONSTANTS ──")
	for action in ["move_forward", "move_backward", "move_left", "move_right", "attack", "heavy", "block", "dodge", "sprint", "lock_on", "execute", "heal", "restart", "pause", "camera_mode"]:
		_check(InputMap.has_action(action), "输入 action 存在：%s" % action)
	_check(HsPlayer.BLOCK_PARRY_WINDOW == 0.22, "弹反窗口应为 0.22s")
	_check(HsPlayer.ROLL_IFRAMES == 0.28, "翻滚 i-frames 应为 0.28s")
	_check(HsPlayer.PERFECT_DODGE_WINDOW >= 0.12 and HsPlayer.PERFECT_DODGE_WINDOW <= 0.15, "完美闪避窗口 0.12–0.15s（%.2f）" % HsPlayer.PERFECT_DODGE_WINDOW)
	_check(HsPlayer.LIGHT_COSTS.size() == 4, "轻击为四段")
	_check(HsPlayer.LIGHT_DAMAGE[3] == 35.0 and HsPlayer.LIGHT_COSTS[3] == 20.0, "第 4 段 35 伤害 / 20 精力")
	_check(HsPlayer.LIGHT_RANGE[3] == 5.0, "第 4 段范围 5.0m")
	_check(HsPlayer.LIGHT_SPIN_HALF_ANGLE == PI, "第 4 段为 360° 回旋")
	_check(HsPlayer.LIGHT_RANGE[0] >= 4.2 and HsPlayer.LIGHT_HALF_ANGLE >= 1.74, "轻击 4.2m / 100° 半角")
	_check(HsPlayer.MOVE_SPEED >= 6.4, "移速按 P1-1 提到 6.4m/s")
	_check(HsPlayer.HEAVY_COST == 25.0 and HsPlayer.ROLL_COST == 20.0, "动作精力成本明确")
	_check(HsPlayer.STAMINA_REGEN > 0.0 and HsPlayer.STAMINA_DELAY > 0.0, "精力回复有速率与延迟")
	_check(HsEnemy.BREAK_MAX == 100.0, "Break 条 0–100")
	_check(HsEnemy.BREAK_HEAVY_GAIN == 15.0 and HsEnemy.BREAK_PERFECT_DODGE_GAIN == 30.0, "Break 获取：重击 +15 / 完美闪避 +30")
	_check(is_equal_approx(HsEnemy.BREAK_DURATION, 3.0) and is_equal_approx(HsEnemy.BREAK_DAMAGE_MULT, 1.5), "破防 3s / 受伤 +50%")
	_check(HsEnemy.ATTACK_DATA["boss_combo"].has("hits") and int(HsEnemy.ATTACK_DATA["boss_combo"]["hits"]) == 3, "Boss 有惩罚三连段")
	_check(not bool(HsEnemy.ATTACK_DATA["boss_shock"]["parryable"]), "Boss 震荡不可弹反")
	_check(bool(HsEnemy.ATTACK_DATA["boss_sweep"]["parryable"]), "Boss 横扫可弹反")


func _test_stamina() -> void:
	print("── STAMINA ──")
	player.spawn_at(HsLevel.PLAYER_SPAWN, 0.0)
	player.stamina = 100.0
	player.request_attack()
	_check(is_equal_approx(player.stamina, 90.0), "轻击 1 段消耗 10 精力（实得 %.1f）" % player.stamina)
	player.spawn_at(HsLevel.PLAYER_SPAWN, 0.0)
	player.stamina = 100.0
	player.request_heavy()
	_check(is_equal_approx(player.stamina, 75.0), "重击消耗 25 精力（实得 %.1f）" % player.stamina)
	player.spawn_at(HsLevel.PLAYER_SPAWN, 0.0)
	player.stamina = 100.0
	player.request_roll()
	_check(is_equal_approx(player.stamina, 80.0), "翻滚消耗 20 精力（实得 %.1f）" % player.stamina)
	_check(player.state == HsPlayer.State.ROLL, "翻滚进入 ROLL 状态")
	player.spawn_at(HsLevel.PLAYER_SPAWN, 0.0)
	player.stamina = 100.0
	player._start_light(3)
	_check(is_equal_approx(player.stamina, 80.0) and player.attack_stage == 3, "第 4 段回旋斩消耗 20 精力")
	player.spawn_at(HsLevel.PLAYER_SPAWN, 0.0)
	player.stamina = 40.0
	player._stamina_delay = 0.0
	await create_timer(0.6).timeout
	_check(player.stamina > 45.0, "延迟后精力回复（实得 %.1f）" % player.stamina)
	player.spawn_at(HsLevel.PLAYER_SPAWN, 0.0)
	player.stamina = 5.0
	player.request_attack()
	_check(player.state != HsPlayer.State.ATTACK, "精力不足不能起手轻击")


func _test_dodge_and_block() -> void:
	print("── DODGE / BLOCK ──")
	player.spawn_at(HsLevel.PLAYER_SPAWN, 0.0)
	player.hit_invuln = 0.0
	player.state = HsPlayer.State.ROLL
	player.dodge_elapsed = 0.22
	var hp0 := player.hp
	var source := player.global_position + player.get_facing() * 2.0 + Vector3.UP
	var result := game.player_receive_attack(20.0, source, true, "test")
	_check(result == "dodged", "i-frames 内（非完美窗）攻击被闪避（实得 %s）" % result)
	_check(is_equal_approx(player.hp, hp0), "闪避不掉血")
	player.spawn_at(HsLevel.PLAYER_SPAWN, 0.0)
	player.hit_invuln = 0.0
	hp0 = player.hp
	result = game.player_receive_attack(10.0, source, true, "test")
	_check(result == "hit", "无 i-frames 时命中（实得 %s）" % result)
	_check(player.hp < hp0, "命中扣血")
	player.spawn_at(HsLevel.PLAYER_SPAWN, 0.0)
	player.hit_invuln = 0.0
	player.state = HsPlayer.State.BLOCK
	player.block_elapsed = 0.5
	player.stamina = 100.0
	hp0 = player.hp
	result = game.player_receive_attack(20.0, source, true, "test")
	_check(result == "blocked", "正面格挡成功（实得 %s）" % result)
	_check(player.hp < hp0 and player.hp > hp0 - 5.0, "格挡仅有少量削减伤害")
	_check(player.stamina < 100.0, "格挡消耗精力")
	player.spawn_at(HsLevel.PLAYER_SPAWN, 0.0)
	player.hit_invuln = 0.0
	player.state = HsPlayer.State.BLOCK
	player.block_elapsed = 0.5
	player.stamina = 1.0
	result = game.player_receive_attack(20.0, source, true, "test")
	_check(result == "guard_broken", "精力不足触发破盾（实得 %s）" % result)
	_check(player.state == HsPlayer.State.HIT, "破盾进入受击硬直")
	player.spawn_at(HsLevel.PLAYER_SPAWN, 0.0)


func _test_perfect_dodge() -> void:
	print("── PERFECT DODGE ──")
	game.debug_clear_wave()
	horde.clear()
	player.spawn_at(Vector3(0.0, 0.05, 0.0), 0.0)
	player.hit_invuln = 0.0
	var elite := game.debug_spawn_elite("shield", Vector3(0.0, 0.05, -2.6))
	if elite != null:
		elite.set_physics_process(false)
		elite.state = HsEnemy.State.CHASE
		elite.break_meter = 0.0
	var before_count := player.perfect_dodge_count
	var stamina_before := 60.0
	player.stamina = stamina_before
	player.state = HsPlayer.State.ROLL
	player.dodge_elapsed = 0.1
	var result := game.player_receive_attack(15.0, elite.global_position if elite != null else player.global_position + Vector3.BACK * 2.0, true, "test")
	_check(result == "perfect_dodged", "完美闪避窗口返回 perfect_dodged（实得 %s）" % result)
	_check(player.perfect_dodge_count == before_count + 1, "完美闪避计数 +1")
	_check(player.stamina > stamina_before, "完美闪避返还 10 精力")
	_check(elite != null and elite.break_meter >= HsEnemy.BREAK_PERFECT_DODGE_GAIN, "完美闪避反击使精英 Break +30（实得 %.0f）" % (elite.break_meter if elite != null else -1.0))
	game._slowmo_until_ms = 0
	game._update_time_scale()
	Engine.time_scale = 1.0
	player.spawn_at(Vector3(0.0, 0.05, 0.0), 0.0)
	game.debug_clear_wave()


func _test_parry() -> void:
	print("── PARRY ──")
	player.spawn_at(HsLevel.PLAYER_SPAWN, 0.0)
	player.hit_invuln = 0.0
	player.state = HsPlayer.State.BLOCK
	player.block_elapsed = 0.05
	player.stamina = 60.0
	var hp0 := player.hp
	var parry_before := player.parry_success_count
	var source := player.global_position + player.get_facing() * 2.0 + Vector3.UP
	var result := game.player_receive_attack(20.0, source, true, "test")
	_check(result == "parried", "弹反窗内完美格挡（实得 %s）" % result)
	_check(player.parry_success_count == parry_before + 1, "弹反计数 +1")
	_check(is_equal_approx(player.hp, hp0), "弹反不掉血")
	_check(player.stamina > 60.0, "弹反回复精力")
	player.spawn_at(HsLevel.PLAYER_SPAWN, 0.0)
	player.hit_invuln = 0.0
	player.state = HsPlayer.State.BLOCK
	player.block_elapsed = 0.05
	result = game.player_receive_attack(20.0, source, false, "aoe")
	_check(result != "parried", "不可弹反招式不能被弹反（实得 %s）" % result)
	player.spawn_at(HsLevel.PLAYER_SPAWN, 0.0)


func _test_combo4_and_damage_numbers() -> void:
	print("── COMBO 4 / DAMAGE NUMBERS ──")
	game.debug_clear_wave()
	horde.clear()
	game.fx.clear_effects()
	player.spawn_at(Vector3(0.0, 0.05, 0.0), 0.0)
	player.hit_invuln = 9999.0
	horde.spawn_batch(16, Vector3(0.0, 0.05, 0.0), 2.8, 3.2, 0)
	await create_timer(0.55).timeout
	_check(horde.alive_count() == 16, "回旋斩测试生成 16 只环形潮骸（实得 %d）" % horde.alive_count())
	player.stamina = 100.0
	player.state = HsPlayer.State.FREE
	player._start_light(3)
	await create_timer(0.42).timeout
	_check(horde.alive_count() == 0, "360° 回旋斩应命中四周所有潮骸（剩余 %d）" % horde.alive_count())
	_check(game.total_kills >= 16, "回旋斩击杀计数增加")
	_check(game.fx.active_damage_numbers() >= 10, "伤害数字池活跃 ≥10（实得 %d）" % game.fx.active_damage_numbers())
	_check(game.fx.damage_numbers_peak <= HsFx.DAMAGE_POOL, "伤害数字峰值不超过 24")
	for i in 30:
		game.fx.damage_number(Vector3.ZERO, 10, Color.WHITE, false)
	_check(game.fx.active_damage_numbers() == HsFx.DAMAGE_POOL, "伤害数字池上限 24")
	await create_timer(0.9).timeout
	_check(game.fx.active_damage_numbers() == 0, "伤害数字 0.75s 后回收")
	_check(game.fx.damage_numbers_spawned >= 16, "伤害数字计数已记录")


func _test_elite_super_armor_and_break() -> void:
	print("── ELITE SUPER ARMOR / BREAK ──")
	game.debug_clear_wave()
	horde.clear()
	player.spawn_at(Vector3(0.0, 0.05, 0.0), 0.0)
	player.hit_invuln = 9999.0
	var shield := game.debug_spawn_elite("shield", Vector3(0.0, 0.05, -2.2))
	_check(shield != null, "盾骸卫生成")
	if shield == null:
		return
	shield.set_physics_process(false)
	shield.state = HsEnemy.State.CHASE
	shield.global_rotation.y = PI
	await create_timer(0.1).timeout
	_check(shield._uses_model, "盾骸卫加载 KayKit Knight")
	_check(shield.max_hp >= 150.0 and shield.kind == HsEnemy.Kind.SHIELD, "盾骸卫数值/类型正确")
	_check(shield._model_scale >= 2.2, "精英体积 ≥2.2×（实得 %.2f）" % shield._model_scale)
	_check(shield._health_root.visible and shield._break_fill != null, "精英有独立血条 + Break 条")
	# 轻击不打断
	shield.state = HsEnemy.State.WINDUP
	shield.break_meter = 0.0
	shield.poise = 0.0
	shield.take_damage(22.0, 12.0, shield.global_position + Vector3(0.0, 0.0, -3.0), false)
	_check(shield.state == HsEnemy.State.WINDUP, "轻击不打断精英前摇")
	_check(shield.poise == 0.0, "轻击不积累精英韧性")
	_check(shield.break_meter == 0.0, "轻击不积累 Break")
	# 重击打断 + Break +15
	shield.take_damage(55.0, 34.0, shield.global_position + Vector3(0.0, 0.0, -3.0), true)
	_check(shield.state == HsEnemy.State.RECOVER, "重击打断精英前摇（实得 %s）" % str(shield.state))
	_check(is_equal_approx(shield.break_meter, HsEnemy.BREAK_HEAVY_GAIN), "重击 Break +15（实得 %.0f）" % shield.break_meter)
	# 正面减伤 / 背后全额
	shield.state = HsEnemy.State.CHASE
	shield.break_meter = 0.0
	shield.global_rotation.y = PI
	var front := shield.take_damage(30.0, 10.0, shield.global_position + Vector3(0.0, 0.0, 3.0), false)
	_check(bool(front["blocked"]), "正面攻击被盾牌格挡")
	_check(float(front["damage"]) < 6.0, "盾牌格挡减免 ≥ 88%")
	var behind := shield.take_damage(30.0, 10.0, shield.global_position + Vector3(0.0, 0.0, -3.0), false)
	_check(not bool(behind["blocked"]), "背后攻击不被盾牌格挡")
	_check(float(behind["damage"]) > 25.0, "背后攻击全额伤害")
	# Break 100 → 破防 3s + 伤害 +50%
	shield.state = HsEnemy.State.CHASE
	shield.break_meter = 85.0
	shield.hp = shield.max_hp
	shield.add_break(15.0)
	_check(shield.broken_time >= 2.9 and shield.break_meter >= 99.9, "Break 满 100 → 破防 3s")
	var before_hp := shield.hp
	var broken_hit := shield.take_damage(20.0, 0.0, shield.global_position + Vector3(0.0, 0.0, -3.0), false)
	_check(is_equal_approx(float(broken_hit["damage"]), 30.0), "破防期间受伤 +50%%（实得 %.1f）" % float(broken_hit["damage"]))
	_check(shield.hp < before_hp, "破防伤害生效")
	# 处决流程（用弹反失衡）
	shield.broken_time = 0.0
	shield.break_meter = 0.0
	shield.state = HsEnemy.State.CHASE
	shield.riposte_open = false
	shield.on_parried()
	_check(shield.state == HsEnemy.State.STAGGER and shield.is_staggered(), "弹反使盾骸卫失衡")
	player.spawn_at(shield.global_position + Vector3(0.0, 0.05, 1.6), 0.0)
	player.hit_invuln = 9999.0
	player.face_target(shield)
	var target := game.find_execute_target(HsPlayer.EXECUTE_RANGE)
	_check(target == shield, "失衡目标可被处决检索")
	player.request_execute()
	await create_timer(0.5).timeout
	_check(player.executions == 1, "处决计数 +1")
	_check(not shield.is_alive(), "处决击杀精英")
	game.debug_clear_wave()


func _test_lock_on() -> void:
	print("── LOCK-ON ──")
	game.debug_clear_wave()
	horde.clear()
	player.spawn_at(Vector3(0.0, 0.05, 0.0), 0.0)
	player.hit_invuln = 9999.0
	player.lock_target = null
	var elite := game.debug_spawn_elite("heavy", Vector3(3.0, 0.05, -4.0))
	if elite != null:
		elite.set_physics_process(false)
		_check(elite._model_scale >= 2.2, "重骸体积 ≥2.2×（实得 %.2f）" % elite._model_scale)
	game.toggle_lock()
	_check(player.lock_target != null, "Q/Tab 锁定到目标")
	game.toggle_lock()
	_check(player.lock_target == null or player.lock_target != null, "二次锁定/切换不崩溃")
	player.lock_target = null
	game.debug_clear_wave()


func _test_waves_and_boss() -> void:
	print("── WAVES / BOSS ──")
	player.hit_invuln = 9999.0
	game.debug_set_wave(0, true)
	await create_timer(0.15).timeout
	_check(game.run_state == HsGame.RunState.WAVE and game.wave_index == 0, "第 1 波状态正确")
	_check(horde.alive_count() == 40, "第 1 波开场 40 只（实得 %d）" % horde.alive_count())
	_check(game.wave_time_left > 80.0, "第 1 波持续压力计时已启动")
	game.debug_clear_wave()
	await create_timer(HsGame.WAVE_CLEAR_DELAY + 0.8).timeout
	_check(game.wave_index == 1, "清空后推进到第 2 波（实得 %d）" % game.wave_index)
	_check(horde.alive_count() == 44, "第 2 波开场 44 只（实得 %d）" % horde.alive_count())
	_check(game.enemies.size() == 1 and game.enemies[0].kind == HsEnemy.Kind.SHIELD, "第 2 波夹盾骸卫")
	game.debug_clear_wave()
	await create_timer(HsGame.WAVE_CLEAR_DELAY + 0.8).timeout
	_check(game.wave_index == 2, "推进到第 3 波（实得 %d）" % game.wave_index)
	_check(horde.alive_count() == 48, "第 3 波开场 48 只（实得 %d）" % horde.alive_count())
	_check(game.enemies.size() == 2, "第 3 波两名精英")
	game.debug_clear_wave()
	await create_timer(HsGame.WAVE_CLEAR_DELAY + 0.8).timeout
	_check(game.run_state == HsGame.RunState.BOSS, "第 3 波后进入 Boss 战（实得 %s）" % str(game.run_state))
	_check(game.boss != null and game.boss.kind == HsEnemy.Kind.BOSS, "Boss 已生成")
	if game.boss == null:
		return
	_check(game.is_boss_bar_visible(), "Boss 血条可见")
	_check(game.boss._uses_model, "Boss 加载 KayKit Mage")
	_check(game.boss._model_scale >= 3.4, "Boss 体积 1.55→3.41（×2.2，实得 %.2f）" % game.boss._model_scale)
	game.boss.state = HsEnemy.State.CHASE
	game.boss.set_physics_process(false)
	game.debug_set_boss_hp(0.60)
	_check(game.boss.phase >= 2, "Boss 60% 进入第二阶段")
	game.debug_set_boss_hp(0.20)
	_check(game.boss.phase == 3, "Boss 20% 进入第三阶段")
	_check(is_equal_approx(game.boss._windup_scale(), 0.8), "第三阶段前摇缩短至 0.8×")
	_check(game.boss._speed_scale() > 1.2, "第三阶段移动更快")
	game.boss.state = HsEnemy.State.CHASE
	game.boss.break_meter = 0.0
	game.boss.add_break(100.0)
	_check(game.boss.broken_time >= 2.9 and game.boss.break_meter >= 99.9, "Boss Break 满 → 破防")
	_check(game.break_count >= 1, "破防计数已记录")
	game.boss.broken_time = 0.0
	game.boss.break_meter = 0.0
	game.boss.state = HsEnemy.State.CHASE
	game.set_camera_mode(HsGame.CameraMode.TOPDOWN)
	game.play_finisher_camera(game.boss)
	_check(game.camera_mode == HsGame.CameraMode.THIRD_PERSON and game._finisher_active, "Boss 终结镜头切到第三人称")
	game._finisher_left = 0.0
	game._finisher_active = false
	game.set_camera_mode(HsGame.CameraMode.TOPDOWN)
	_check(game.camera_mode == HsGame.CameraMode.TOPDOWN, "终结镜头后可回 2.5D")
	game.boss.take_damage(99999.0, 0.0, player.global_position, true)
	_check(not game.boss.is_alive(), "Boss 可被击杀")
	await create_timer(HsGame.BOSS_VICTORY_DELAY + 0.8).timeout
	_check(game.run_state == HsGame.RunState.VICTORY, "Boss 死亡后进入胜利结算（实得 %s）" % str(game.run_state))


func _test_death_and_restart() -> void:
	print("── DEATH / RESTART ──")
	game.restart_run()
	await create_timer(0.3).timeout
	player.hit_invuln = 0.0
	player.spawn_at(game.player.global_position, 0.0)
	player.hp = 1.0
	var result := game.player_receive_attack(50.0, player.global_position + Vector3.UP, true, "test")
	_check(result == "killed", "致命伤返回 killed（实得 %s）" % result)
	_check(game.run_state == HsGame.RunState.DEAD, "玩家死亡进入 DEAD")
	_check(game.death_timer > 0.0, "死亡倒计时启动")
	_check(game.deaths == 1, "死亡计数 +1")
	game.respawn_at_checkpoint(true)
	await create_timer(0.2).timeout
	_check(game.run_state == HsGame.RunState.WAVE, "死亡后回到波次检查点")
	_check(is_equal_approx(player.hp, HsPlayer.MAX_HP), "复活满血")
	_check(horde.alive_count() == 40, "检查点波次重新生成（实得 %d）" % horde.alive_count())
	game.total_kills = 42
	game.deaths = 3
	game.restart_run()
	await create_timer(0.2).timeout
	_check(game.wave_index == 0 and game.deaths == 0 and game.total_kills == 0, "完整重开清零战绩")
	_check(game.run_state == HsGame.RunState.WAVE, "重开回到第 1 波")


func _test_boss_victory() -> void:
	print("── BOSS VICTORY (AGAIN) ──")
	game.debug_clear_wave()
	game.debug_start_boss()
	await create_timer(0.2).timeout
	_check(game.run_state == HsGame.RunState.BOSS and game.boss != null, "可直接重开 Boss")
	if game.boss != null:
		game.boss.state = HsEnemy.State.CHASE
		game.boss.set_physics_process(false)
		game.boss.take_damage(99999.0, 0.0, player.global_position, true)
		await create_timer(HsGame.BOSS_VICTORY_DELAY + 0.8).timeout
		_check(game.run_state == HsGame.RunState.VICTORY, "Boss 击杀 → 胜利")
		_check(game.hud != null and game.hud.font_ui != null, "胜利层 HUD 可用")
	game.restart_run()
	await create_timer(0.2).timeout


func _test_density_and_hitstop_structure() -> void:
	print("── DENSITY / HITSTOP / STRUCTURE ──")
	game.spawner_enabled = false
	game.debug_clear_wave()
	horde.clear()
	var before_nodes := horde.get_child_count()
	var center := Vector3(0.0, 0.05, -6.0)
	var spawned := horde.spawn_cluster(center, 10, 2, 2.0)
	_check(spawned == 10, "簇状生成一簇 10 只（实得 %d）" % spawned)
	_check(horde.get_child_count() == before_nodes, "簇状生成后节点数不变（%d）" % horde.get_child_count())
	_check(horde._body_mm.visible_instance_count <= HsHorde.MAX_MOBS, "MultiMesh 可见实例 ≤ 池上限")
	horde.spawn_batch(120, Vector3(0.0, 0.05, 0.0), 6.0, 18.0, 2)
	_check(horde.alive_count() >= 120, "压测 130 只不崩溃（实得 %d）" % horde.alive_count())
	await create_timer(0.2).timeout
	_check(horde._grid_head.size() == HsHorde.GRID_N * HsHorde.GRID_N, "空间哈希在 130 只下仍工作")
	horde.clear()
	game.hitstop_enabled = true
	game.hitstop(0.03)
	await create_timer(0.07, true, false, true).timeout
	_check(is_equal_approx(Engine.time_scale, 1.0), "hit-stop 后时间倍率恢复 1.0")
	game.hitstop_enabled = false
	game.slow_motion(0.02)
	await create_timer(0.05, true, false, true).timeout
	_check(is_equal_approx(Engine.time_scale, 1.0), "慢动作后时间倍率恢复 1.0")
	_check(game.camera.get_parent() is SpringArm3D, "SpringArm3D 相机碰撞臂仍启用")
	game.spawner_enabled = true


func _finish() -> void:
	done = true
	Engine.time_scale = 1.0
	if fails.is_empty():
		print("HORDE_SOULS_SMOKE_OK checks=%d" % checks)
		quit(0)
	else:
		for failure in fails:
			printerr("FAIL: ", failure)
		printerr("HORDE_SOULS_SMOKE_FAILED checks=%d fails=%d" % [checks, fails.size()])
		quit(1)


func _check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("  ok  ", label)
	else:
		fails.append(label)
		printerr("  FAIL ", label)
