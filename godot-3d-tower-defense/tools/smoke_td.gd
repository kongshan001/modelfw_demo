extends SceneTree

## Emberwatch headless smoke test.
## Run: godot --headless --path godot-3d-tower-defense -s tools/smoke_td.gd
## Last line: TD_SMOKE_OK

const D := preload("res://scripts/td_data.gd")

var game
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, label: String, detail: String = "") -> void:
	checks += 1
	if ok:
		print("PASS  ", label, ("  [" + detail + "]" if detail != "" else ""))
	else:
		failures += 1
		printerr("FAIL  ", label, ("  [" + detail + "]" if detail != "" else ""))


func _run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for i in 4:
		await process_frame
	game.set_process(false)
	await _test_boot()
	await _test_path_and_pads()
	await _test_build_rules()
	await _test_selection_and_range()
	await _test_targeting()
	await _test_damage_rules()
	await _test_archer_projectile()
	await _test_cannon_aoe()
	await _test_frost_slow()
	await _test_storm_chain()
	await _test_waves()
	await _test_leak_and_lose()
	await _test_summoner_and_boss()
	await _test_win_and_restart()
	await _test_input_and_speed()
	print("SMOKE_CHECKS=", checks, " FAILURES=", failures)
	if failures == 0:
		print("TD_SMOKE_OK")
		quit(0)
	else:
		printerr("TD_SMOKE_FAILED checks=%d failures=%d" % [checks, failures])
		quit(1)


func _fresh(seed_value: int = 20261130) -> void:
	game.start_run(seed_value)
	game.debug_tick(0.016)


func _test_boot() -> void:
	_fresh(101)
	check(game.world != null and game.ui != null and game.fx != null, "世界 / HUD / VFX 已创建")
	check(game.state == "prep", "开局为准备阶段", game.state)
	check(game.lives == D.START_LIVES and game.gold == D.START_GOLD, "初始生命 20 / 金币 220",
		"lives=%d gold=%d" % [game.lives, game.gold])
	check(game.occupied.size() == D.PAD_POSITIONS.size(), "占用表与建造位数量一致",
		"occupied=%d pads=%d" % [game.occupied.size(), D.PAD_POSITIONS.size()])
	check(D.PAD_POSITIONS.size() == 9, "9 个圆台建造位")
	check(D.TOWERS.size() == 4 and D.TOWER_ORDER.size() == 4, "4 种塔")
	check(D.WAVES.size() == 6, "6 波配置")
	check(D.ENEMIES.size() >= 5, "敌人种类（含召唤物/Boss）≥5", str(D.ENEMIES.size()))
	check(D.ENEMIES.has(D.BOSS_KIND) and bool(D.enemy_def(D.BOSS_KIND).get("boss", false)), "Boss 数据存在")
	check(D.WAVES[5].has("boss") and bool(D.WAVES[5]["boss"]), "第 6 波为 Boss 波")
	for kind in D.TOWER_ORDER:
		var def: Dictionary = D.tower_def(kind)
		check(def.has("upgrade") and (def["upgrade"] as Array).size() == 2, "塔 %s 有 2 次升级" % kind)
	check(D.tower_damage("archer", 2) > D.tower_damage("archer", 1), "升级提高伤害")
	check(D.tower_range("archer", 3) >= D.tower_range("archer", 1), "升级不降低射程")
	check(D.tower_interval("archer", 3) < D.tower_interval("archer", 1), "升级缩短间隔")


func _test_path_and_pads() -> void:
	check(game.world.path_total > 85.0 and game.world.path_total < 150.0, "路径总长在 85–150m",
		"%.1f" % game.world.path_total)
	check(game.world.path_points.size() > 80, "路径采样点 >80", str(game.world.path_points.size()))
	var p0: Vector3 = game.world.pos_at(0.0)
	var p1: Vector3 = game.world.pos_at(game.world.path_total)
	check(Vector2(p0.x, p0.z).distance_to(D.SPAWN_POS) < 1.6, "起点贴合出生门")
	check(Vector2(p1.x, p1.z).distance_to(D.GATE_POS) < 3.2, "终点贴合隘口")
	var overlapping := 0
	for i in range(D.PAD_POSITIONS.size()):
		var p: Vector3 = game.world.pad_world_pos(i)
		if game.world.distance_to_path_xz(p) > 9.0:
			overlapping += 1
		for j in range(i + 1, D.PAD_POSITIONS.size()):
			if D.PAD_POSITIONS[i].distance_to(D.PAD_POSITIONS[j]) < 3.6:
				overlapping += 1
	check(overlapping == 0, "建造位均靠近路径且互不重叠", "violations=%d" % overlapping)
	check(game.world.pad_nodes.size() == 9 and game.world.pad_markers.size() == 9, "圆台节点 9+9")
	check(game.world.braziers.size() >= 10, "路旁 + 隘口火盆 ≥10", str(game.world.braziers.size()))
	check(game.world.gate != null and game.world.portal != null, "隘口与出生门已构建")


func _test_build_rules() -> void:
	_fresh(102)
	check(game.select_pad(0) == null and game.selected_pad == 0, "选中 0 号建造位")
	check(game.build_tower_at_selected("archer") == true, "空圆台可建弩塔")
	check(game.gold == D.START_GOLD - 60, "建塔扣 60 金", str(game.gold))
	check(game.towers.size() == 1 and game.occupied[0] != null, "塔入表且占用圆台")
	check(game.world.pad_markers[0].visible == false, "已建圆台隐藏标记")
	check(game.build_tower_at_selected("archer") == false, "同一圆台重复建造被拒")
	check(game.towers.size() == 1, "重复建造不新增塔")
	game.clear_selection()
	check(game.build_tower_at_selected("archer") == false, "未选圆台不能建造")
	game.gold = 10
	game.select_pad(1)
	check(game.build_tower_at_selected("cannon") == false and game.gold == 10, "金币不足不能建造")
	check(game.occupied[1] == null, "失败建造不占用圆台")
	# 升级 / 出售
	_fresh(103)
	game.debug_add_gold(1000)
	game.select_pad(2)
	game.build_tower_at_selected("archer")
	var t = game.selected_tower
	var spent: int = t.total_spent
	var dmg1: float = t.effective_damage()
	var gold_before: int = game.gold
	check(game.upgrade_selected() == true, "升级到 Lv2 成功")
	check(t.level == 2 and game.gold == gold_before - 55, "Lv2 扣 55 金", str(game.gold))
	check(t.effective_damage() > dmg1, "Lv2 伤害提升", "%.1f → %.1f" % [dmg1, t.effective_damage()])
	spent += 55
	check(game.upgrade_selected() == true and t.level == 3, "升级到 Lv3 成功")
	spent += 85
	var sell_value: int = t.sell_value()
	check(sell_value == int(round(float(spent) * D.TOWER_SELL_RATE)), "出售返还 70%%",
		"spent=%d sell=%d" % [spent, sell_value])
	check(game.upgrade_selected() == false, "满级后升级被拒")
	var gold_before_sell: int = game.gold
	check(game.sell_selected() == true, "出售成功")
	check(game.gold == gold_before_sell + sell_value, "出售返还金币")
	check(game.occupied[2] == null and game.towers.is_empty(), "出售后圆台空出")
	check(game.world.pad_markers[2].visible == true, "出售后标记恢复")


func _test_selection_and_range() -> void:
	_fresh(104)
	game.debug_add_gold(500)
	game.select_pad(4)
	check(game.world.target_ring.visible, "选中空圆台显示金圈")
	game.build_tower_at_selected("cannon")
	var t = game.selected_tower
	check(game.world.range_ring.visible, "选中塔显示射程圈")
	check(absf(game.world.range_ring.scale.x - t.effective_range()) < 0.05, "射程圈半径等于塔射程",
		"ring=%.2f range=%.2f" % [game.world.range_ring.scale.x, t.effective_range()])
	check(t.selected == true, "塔标记为选中")
	game.clear_selection()
	check(not game.world.range_ring.visible and not game.world.target_ring.visible, "取消选择隐藏圈")
	check(t.selected == false, "塔取消选中")


func _test_targeting() -> void:
	_fresh(105)
	game.debug_add_gold(500)
	game.select_pad(0)
	game.build_tower_at_selected("archer")
	var t = game.selected_tower
	var d0: float = game.world.nearest_path_distance(game.world.pad_world_pos(0))
	var e1 = game.debug_spawn_enemy("walker", d0 - 2.0, 1.0, 1.0)
	var e2 = game.debug_spawn_enemy("walker", d0, 1.0, 1.0)
	var e3 = game.debug_spawn_enemy("walker", d0 + 2.0, 1.0, 1.0)
	e1.speed = 0.0
	e2.speed = 0.0
	e3.speed = 0.0
	check(t.targeting == "first", "默认索敌为最前")
	var pick = t.acquire()
	check(pick == e3, "最前：选路径进度最大的敌人")
	t.targeting = "closest"
	pick = t.acquire()
	var exp_close = e1
	var best := 1e9
	for e in [e1, e2, e3]:
		var dd: float = Vector2(e.global_position.x - t.global_position.x, e.global_position.z - t.global_position.z).length()
		if dd < best:
			best = dd
			exp_close = e
	check(pick == exp_close, "最近：选直线距离最近的敌人")
	t.targeting = "strongest"
	e2.hp = 200.0
	e3.hp = 60.0
	e1.hp = 42.0
	pick = t.acquire()
	check(pick == e2, "最强：选当前血量最高的敌人")
	var mode: String = t.cycle_targeting()
	check(mode == "first", "索敌循环回最前")
	check(t.upgrade_cost() == 55, "Lv1 升级费用读取正确")


func _test_damage_rules() -> void:
	_fresh(106)
	var iron = game.debug_spawn_enemy("iron", 20.0, 1.0, 1.0)
	iron.speed = 0.0
	var hp0: float = iron.hp
	var dealt: float = iron.take_damage(20.0, false)
	check(absf(dealt - 15.0) < 0.01, "锈壳兽护甲 5：物理 20 → 15", "dealt=%.2f" % dealt)
	check(absf(iron.hp - (hp0 - 15.0)) < 0.01, "物理伤害正确扣除")
	var hp1: float = iron.hp
	var dealt_magic: float = iron.take_damage(20.0, true)
	check(absf(dealt_magic - 20.0) < 0.01, "魔法伤害无视护甲", "dealt=%.2f" % dealt_magic)
	check(absf(iron.hp - (hp1 - 20.0)) < 0.01, "魔法伤害正确扣除")
	var walker = game.debug_spawn_enemy("walker", 30.0, 1.0, 1.0)
	var gold0: int = game.gold
	var kills0: int = game.kills
	walker.take_damage(9999.0, true, null)
	check(game.gold == gold0 + 6, "击杀苔甲行者奖励 6 金")
	check(game.kills == kills0 + 1, "击杀计数 +1")
	check(game.enemies.find(walker) == -1, "死亡敌人移出列表")
	# Boss 暴怒
	var boss = game.debug_spawn_enemy("boss", 40.0, 1.0, 1.0)
	boss.speed = 0.0
	boss.hp = boss.max_hp * 0.29
	boss.tick(0.016)
	check(boss.enraged == true, "Boss 低血量暴怒")
	check(boss.speed > boss.base_speed, "暴怒提高移动速度")
	var gold_boss: int = game.gold
	boss.take_damage(99999.0, true, null)
	check(game.gold == gold_boss + 150, "Boss 击杀奖励 150 金")
	check(game.boss == null, "Boss 死亡后引用清空")


func _test_archer_projectile() -> void:
	_fresh(107)
	game.debug_add_gold(500)
	game.select_pad(0)
	game.build_tower_at_selected("archer")
	var d0: float = game.world.nearest_path_distance(game.world.pad_world_pos(0))
	var e = game.debug_spawn_enemy("walker", d0, 1.0, 1.0)
	e.speed = 0.0
	e.hp = 500.0
	e.max_hp = 500.0
	for i in range(50):
		game.debug_tick(0.05)
	check(e.hp < 500.0, "弩塔弹丸命中并造成伤害", "hp=%.1f" % e.hp)
	check(game.towers[0].total_damage > 0.0, "塔记录总伤害", "%.1f" % game.towers[0].total_damage)


func _test_cannon_aoe() -> void:
	_fresh(108)
	game.debug_add_gold(500)
	game.select_pad(1)
	game.build_tower_at_selected("cannon")
	var d1: float = game.world.nearest_path_distance(game.world.pad_world_pos(1))
	var a = game.debug_spawn_enemy("iron", d1, 1.0, 1.0)
	var b = game.debug_spawn_enemy("iron", d1 + 0.7, 1.0, 1.0)
	a.speed = 0.0
	b.speed = 0.0
	a.hp = 500.0
	b.hp = 500.0
	a.max_hp = 500.0
	b.max_hp = 500.0
	for i in range(70):
		game.debug_tick(0.05)
	check(a.hp < 500.0 and b.hp < 500.0, "重炮范围伤害命中两个目标",
		"a=%.1f b=%.1f" % [a.hp, b.hp])


func _test_frost_slow() -> void:
	_fresh(109)
	game.debug_add_gold(500)
	game.select_pad(2)
	game.build_tower_at_selected("frost")
	var d2: float = game.world.nearest_path_distance(game.world.pad_world_pos(2))
	var e = game.debug_spawn_enemy("walker", d2, 1.0, 1.0)
	e.speed = 0.0
	e.hp = 500.0
	e.max_hp = 500.0
	for i in range(30):
		game.debug_tick(0.05)
	check(e.slow_timer > 0.0 and e.slow_factor > 0.0, "霜爆施加减速", "slow=%.2f t=%.2f" % [e.slow_factor, e.slow_timer])
	check(e.hp < 500.0, "霜爆造成魔法伤害")


func _test_storm_chain() -> void:
	_fresh(110)
	game.debug_add_gold(500)
	game.select_pad(3)
	game.build_tower_at_selected("storm")
	var d3: float = game.world.nearest_path_distance(game.world.pad_world_pos(3))
	var a = game.debug_spawn_enemy("walker", d3, 1.0, 1.0)
	var b = game.debug_spawn_enemy("walker", d3 + 1.0, 1.0, 1.0)
	var c = game.debug_spawn_enemy("walker", d3 + 2.0, 1.0, 1.0)
	a.speed = 0.0
	b.speed = 0.0
	c.speed = 0.0
	a.hp = 500.0
	b.hp = 500.0
	c.hp = 500.0
	a.max_hp = 500.0
	b.max_hp = 500.0
	c.max_hp = 500.0
	for i in range(40):
		game.debug_tick(0.05)
	var hit := 0
	for e in [a, b, c]:
		if e.hp < 500.0:
			hit += 1
	check(hit >= 2, "链雷命中至少两个目标", "hits=%d" % hit)


func _test_waves() -> void:
	_fresh(111)
	game.debug_start_wave(1)
	check(game.state == "wave" and game.wave_index == 0, "手动开始第 1 波")
	check(game.wave_total == 8, "第 1 波共 8 只", str(game.wave_total))
	for i in range(44):
		game.debug_tick(0.25)
	check(game.wave_spawned == 8, "第 1 波全部出完", "spawned=%d" % game.wave_spawned)
	check(game.enemies.size() == 8, "场上 8 只敌人", str(game.enemies.size()))
	var gold_before: int = game.gold
	game.debug_clear_spawn_queue()
	game.debug_kill_all_enemies()
	game.debug_tick(1.0)
	check(game.state == "prep", "清空后回到准备阶段", game.state)
	check(game.wave_index == 1, "波次推进到第 2 波")
	check(game.gold >= gold_before + 25, "波次清除奖励到账")
	# 自动开波
	_fresh(112)
	game.debug_tick(D.FIRST_PREP + 0.2)
	check(game.state == "wave", "准备倒计时结束自动开波")
	# 提前开波
	_fresh(113)
	game.prep_timer = 10.0
	var bonus: int = game.early_call_bonus()
	check(bonus > 0, "提前开波有金币奖励", str(bonus))
	var g0: int = game.gold
	game.early_call()
	check(game.gold == g0 + bonus and game.state == "wave", "提前开波立即开波并加钱")
	# Boss 波
	_fresh(114)
	game.debug_start_wave(6)
	for i in range(46):
		game.debug_tick(0.25)
	check(game.boss != null and is_instance_valid(game.boss) and game.boss.is_boss, "第 6 波 Boss 已出现")
	check(game.wave_total == 22, "第 6 波总数为 22", str(game.wave_total))
	game.debug_clear_spawn_queue()
	game.debug_kill_all_enemies()
	game.debug_tick(1.0)
	check(game.state == "won", "击杀 Boss 并清场后胜利", game.state)


func _test_leak_and_lose() -> void:
	_fresh(115)
	game.debug_force_lives(3)
	var e = game.debug_spawn_enemy("walker", game.world.path_total - 0.4, 1.0, 1.0)
	game.debug_tick(0.3)
	check(game.lives == 2, "普通敌人漏怪扣 1 生命", str(game.lives))
	check(game.leaks_total == 1, "漏怪计数 +1")
	check(game.enemies.find(e) == -1, "漏怪移出列表")
	var iron = game.debug_spawn_enemy("iron", game.world.path_total - 0.4, 1.0, 1.0)
	game.debug_tick(0.3)
	check(game.lives == 0 and game.state == "lost", "生命归零判负", "lives=%d state=%s" % [game.lives, game.state])
	_fresh(116)
	check(game.state == "prep" and game.lives == D.START_LIVES and game.towers.is_empty(), "重开恢复初始状态")


func _test_summoner_and_boss() -> void:
	_fresh(117)
	var s = game.debug_spawn_enemy("summoner", 25.0, 1.0, 1.0)
	s.speed = 0.0
	for i in range(110):
		game.debug_tick(0.05)
	var spawnlings := 0
	for e in game.enemies:
		if e != null and is_instance_valid(e) and e.kind == "spawnling":
			spawnlings += 1
	check(spawnlings >= 1, "唤灵者行进时召唤骸尘", "spawnlings=%d" % spawnlings)
	var boss = game.debug_spawn_enemy("boss", 30.0, 1.0, 1.0)
	boss.speed = 0.0
	boss.apply_slow(0.6, 2.0)
	check(absf(boss.slow_factor - 0.3) < 0.03, "Boss 减速抗性 50%%", "slow=%.2f" % boss.slow_factor)
	boss.tick(2.2)
	check(boss.slow_timer <= 0.0 and boss.slow_factor == 0.0, "减速到期恢复")


func _test_win_and_restart() -> void:
	_fresh(118)
	game.debug_start_wave(1)
	game.debug_clear_spawn_queue()
	var e = game.debug_spawn_enemy("walker", 20.0, 1.0, 1.0)
	e.take_damage(9999.0, true, null)
	game.debug_tick(1.0)
	check(game.wave_index == 1 and game.state == "prep", "清波后进入下一波准备")
	var best: int = game.best_wave
	game.state = "won"
	game.best_wave = maxi(best, 6)
	game.start_run(119)
	check(game.state == "prep" and game.wave_index == 0 and game.lives == 20 and game.gold == 220, "重开重置全部局内状态")
	check(game.towers.is_empty() and game.enemies.is_empty(), "重开清空塔与敌人")
	check(game.best_wave >= 1, "最佳波次跨局保留")


func _test_input_and_speed() -> void:
	_fresh(120)
	game._do_action("speed")
	check(game.speed_index == 1 and D.SPEEDS[game.speed_index] == 2.0, "倍速切到 2×")
	game._do_action("speed")
	check(game.speed_index == 2 and D.SPEEDS[game.speed_index] == 3.0, "倍速切到 3×")
	game._do_action("speed")
	check(game.speed_index == 0, "倍速循环回 1×")
	game._do_action("pause")
	check(game.paused == true, "暂停生效")
	game._do_action("resume")
	check(game.paused == false, "继续生效")
	var runner = game.debug_spawn_enemy("runner", 0.0, 1.0, 1.0)
	runner.speed = 5.6
	runner.base_speed = 5.6
	game.debug_tick(1.0)
	check(absf(runner.dist - 5.6) < 0.25, "敌人按速度沿弧长前进", "dist=%.2f" % runner.dist)
	check(game.ui.game == game, "HUD 绑定主控")
	check(game.audio.available == false, "headless 下音频关闭")
