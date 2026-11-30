extends SceneTree

const D = preload("res://scripts/chicken_data.gd")

## 咯咯农场 · headless 验收
## godot --headless --path godot-chicken-farm-battle -s tools/smoke_chicken.gd
## 覆盖：数据表 / 孵化 / 喂养 / 卖出 / 编队 / 阵型 / 羁绊 / 自动战斗 / 波次 /
##       击杀奖励 / 漏怪扣血 / 首领召唤与重砸 / 胜负 / 重开 / 主场景 UI。
## 末行打印 CHICKEN_SMOKE_OK checks=N。

var checks := 0
var fails := 0


func ok(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FAIL ", msg)


func eq(a, b, msg: String) -> void:
	checks += 1
	if a != b:
		fails += 1
		print("FAIL %s (got %s expected %s)" % [msg, str(a), str(b)])


func approx(a: float, b: float, eps: float, msg: String) -> void:
	checks += 1
	if absf(a - b) > eps:
		fails += 1
		print("FAIL %s (got %.4f expected %.4f ±%.4f)" % [msg, a, b, eps])


func has_kind(events: Array, kind: String) -> bool:
	for e in events:
		if String(e.get("kind", "")) == kind:
			return true
	return false


func count_kind(events: Array, kind: String) -> int:
	var n := 0
	for e in events:
		if String(e.get("kind", "")) == kind:
			n += 1
	return n


func collect(sim: ChickenSim, seconds: float) -> Array:
	var out: Array = []
	var left := seconds
	while left > 0.0001:
		sim.advance(minf(left, 1.0 / 30.0))
		out.append_array(sim.take_events())
		left -= 1.0 / 30.0
		if sim.phase != ChickenSim.PHASE_BATTLE:
			break
	return out


func make_sim(nests: Array, deploy_all: bool = true, pseed: int = 777) -> ChickenSim:
	var sim := ChickenSim.new(pseed)
	sim.roster.clear()
	sim.deployed_uids.clear()
	var grain_backup := sim.grain
	sim.grain = 9999
	for n in nests:
		sim.debug_add_nest(String(n[0]), int(n[1]), String(n[2]))
	sim.grain = grain_backup
	if deploy_all:
		for nest in sim.roster:
			sim.deploy(int(nest["uid"]))
	return sim


func _initialize() -> void:
	print("CHICKEN_SMOKE_START")
	_test_data()
	_test_new_run()
	_test_hatch()
	_test_feed()
	_test_sell()
	_test_deploy()
	_test_formation()
	_test_synergy_traits()
	_test_battle_basics()
	_test_waves_and_rewards()
	_test_leaks_and_lose()
	_test_win_and_boss()
	_test_speed_pause_restart()
	await _test_main_scene()
	if fails == 0:
		print("CHICKEN_SMOKE_OK checks=", checks)
		quit(0)
	else:
		print("CHICKEN_SMOKE_FAIL checks=", checks, " fails=", fails)
		quit(1)


func _test_data() -> void:
	eq(D.TYPES.size(), 5, "5 种鸡")
	eq(D.MONSTERS.size(), 4, "4 种魔物")
	eq(D.WAVES.size(), 6, "6 波")
	eq(D.TRAITS.size(), 6, "6 个词条")
	eq(D.FORMATIONS.size(), 3, "3 种阵型")
	eq(D.SYNERGIES.size(), 4, "4 种羁绊")
	eq(D.PATH.size(), 12, "路径 12 节点")
	eq(D.SQUAD_SIZE, 4, "每窝 4 只")
	eq(D.CHICKEN_MAX, 24, "鸡上限 24")
	eq(D.DEPLOY_MAX, 6, "上阵上限 6")
	eq(D.ROSTER_MAX, 8, "鸡窝上限 8")
	var total_monsters := 0
	for w in D.WAVES:
		var groups: Array = w["groups"]
		for g in groups:
			total_monsters += int(g["count"])
	eq(total_monsters, 96, "6 波共 96 个基础刷怪")
	var boss_in_wave := false
	for g in D.WAVES[5]["groups"]:
		if String(g["type"]) == "boss":
			boss_in_wave = true
	ok(boss_in_wave, "第 6 波包含首领")
	for t in D.TYPES:
		ok(float(t["hp"]) > 0.0, "类型 %s 有 HP" % String(t["id"]))
		ok(float(t["atk"]) > 0.0, "类型 %s 有攻击" % String(t["id"]))
		ok(float(t["range"]) > 0.0, "类型 %s 有射程" % String(t["id"]))
		ok(String(t["skill"]) != "", "类型 %s 有技能" % String(t["id"]))
	eq(D.feed_cost(1), 12, "喂食 L1 费用")
	eq(D.feed_cost(4), 36, "喂食 L4 费用")
	eq(D.sell_value(1), 8, "卖出 L1 返还")
	eq(D.sell_value(5), 32, "卖出 L5 返还")


func _test_new_run() -> void:
	var sim := ChickenSim.new(42)
	eq(sim.phase, ChickenSim.PHASE_FARM, "初始在农场")
	eq(sim.grain, D.START_GRAIN, "初始谷粒")
	eq(sim.roster.size(), 4, "起手 4 窝")
	eq(sim.deployed_uids.size(), 4, "起手自动上阵 4 窝")
	eq(sim.coop_hp, D.COOP_MAX_HP, "鸡舍满耐久")
	eq(sim.formation, 0, "默认锋矢阵")
	var types := {}
	for nest in sim.roster:
		types[String(nest["type"])] = true
	eq(types.size(), 4, "起手 4 种不同鸡")
	for uid in sim.deployed_uids:
		ok(sim.is_deployed(uid), "起手窝已上阵")


func _test_hatch() -> void:
	var sim := ChickenSim.new(20261201)
	var before := sim.grain
	var r := sim.hatch()
	eq(before - sim.grain, D.HATCH_COST, "孵化扣 14 谷")
	ok(bool(r.get("ok", false)), "孵化成功")
	eq(sim.roster.size(), 5, "孵化后 5 窝")
	var nest: Dictionary = r.get("nest", {})
	ok(nest.has("type"), "新窝有类型")
	ok(nest.has("trait"), "新窝有词条")
	ok(nest.has("name"), "新窝有名字")
	eq(int(nest.get("level", 0)), 1, "新窝 Lv1")
	var events := sim.take_events()
	ok(has_kind(events, "hatch"), "孵化事件")
	ok(has_kind(events, "toast"), "孵化提示")
	# 种子可复现
	var a := ChickenSim.new(999)
	var b := ChickenSim.new(999)
	var ha := a.hatch()
	var hb := b.hatch()
	var na: Dictionary = ha.get("nest", {})
	var nb: Dictionary = hb.get("nest", {})
	eq(String(na.get("type", "")), String(nb.get("type", "")), "同种子孵化同类型")
	eq(String(na.get("trait", "")), String(nb.get("trait", "")), "同种子孵化同词条")
	eq(String(na.get("name", "")), String(nb.get("name", "")), "同种子孵化同名字")
	# 谷粒不足
	var poor := ChickenSim.new(5)
	poor.grain = D.HATCH_COST - 1
	var r2 := poor.hatch()
	ok(not bool(r2.get("ok", false)), "谷粒不足孵化失败")
	eq(poor.roster.size(), 4, "失败不加窝")
	# 鸡窝满
	var full := ChickenSim.new(6)
	full.grain = 999
	for i in 4:
		full.debug_add_nest("pecker", 1, "swift")
	eq(full.roster.size(), 8, "填满 8 窝")
	var r3 := full.hatch()
	ok(not bool(r3.get("ok", false)), "鸡窝满孵化失败")
	eq(String(r3.get("reason", "")), "鸡窝满了，先卖一只", "鸡窝满原因")


func _test_feed() -> void:
	var sim := ChickenSim.new(7)
	var uid := int(sim.roster[0]["uid"])
	var g0 := sim.grain
	var r := sim.feed(uid)
	ok(bool(r.get("ok", false)), "喂食成功")
	eq(g0 - sim.grain, 12, "喂食 L1 扣 12")
	eq(int(sim.roster_entry(uid)["level"]), 2, "Lv 升到 2")
	var ev := sim.take_events()
	ok(has_kind(ev, "feed"), "喂食事件")
	# 升到 5 级
	sim.debug_grant(200)
	for i in 3:
		sim.feed(uid)
	eq(int(sim.roster_entry(uid)["level"]), 5, "升到 Lv5")
	var rmax := sim.feed(uid)
	ok(not bool(rmax.get("ok", false)), "满级不能喂")
	# 属性成长
	var s1 := make_sim([["iron", 1, "farsight"]])
	s1.start_battle()
	var hp1: float = s1.chicken_max_hp[0]
	var atk1: float = s1.chicken_atk[0]
	s1.return_to_farm()
	s1.debug_grant(500)
	for i in 4:
		s1.feed(int(s1.roster[0]["uid"]))
	s1.start_battle()
	var hp5: float = s1.chicken_max_hp[0]
	var atk5: float = s1.chicken_atk[0]
	approx(hp5 / hp1, 1.88, 0.01, "Lv5 HP ×1.88")
	approx(atk5 / atk1, 1.80, 0.01, "Lv5 ATK ×1.80")


func _test_sell() -> void:
	var sim := ChickenSim.new(8)
	var uid := int(sim.roster[0]["uid"])
	var g0 := sim.grain
	var r := sim.sell(uid)
	ok(bool(r.get("ok", false)), "卖出成功")
	eq(sim.roster.size(), 3, "卖出后 3 窝")
	ok(not sim.is_deployed(uid), "卖出自动撤下")
	eq(sim.grain - g0, 8, "卖出返还 8")
	var r2 := sim.sell(99999)
	ok(not bool(r2.get("ok", false)), "卖不存在失败")


func _test_deploy() -> void:
	var sim := ChickenSim.new(9)
	sim.grain = 999
	for i in 4:
		sim.debug_add_nest("bomber", 1, "sharp")
	eq(sim.roster.size(), 8, "8 窝可上阵")
	# 起手已上阵 4 窝，再加 2 窝
	sim.deploy(int(sim.roster[4]["uid"]))
	sim.deploy(int(sim.roster[5]["uid"]))
	eq(sim.deployed_uids.size(), 6, "上阵 6 窝")
	var r := sim.deploy(int(sim.roster[6]["uid"]))
	ok(not bool(r.get("ok", false)), "第 7 窝被拒绝")
	eq(String(r.get("reason", "")), "上阵已满，先撤下一窝", "上阵满原因")
	sim.undeploy(int(sim.roster[4]["uid"]))
	eq(sim.deployed_uids.size(), 5, "撤下后 5 窝")
	var r2 := sim.deploy(int(sim.roster[6]["uid"]))
	ok(bool(r2.get("ok", false)), "空位可再上阵")
	var r3 := sim.deploy(999999)
	ok(not bool(r3.get("ok", false)), "上阵不存在失败")


func _test_formation() -> void:
	var nests := [
		["iron", 1, "farsight"], ["slinger", 1, "farsight"], ["pecker", 1, "farsight"],
		["healer", 1, "farsight"], ["bomber", 1, "farsight"], ["iron", 1, "farsight"]
	]
	var sim := make_sim(nests, true, 11)
	sim.deployed_uids.clear()
	for nest in sim.roster:
		sim.deploy(int(nest["uid"]))
	eq(sim.deployed_uids.size(), 6, "阵型测试 6 窝")
	sim.set_formation(0)
	sim.start_battle()
	var spear_hp: float = sim.chicken_max_hp[0]
	var slinger_range: float = sim.chicken_range[4]
	sim.return_to_farm()
	sim.set_formation(1)
	sim.start_battle()
	var square_hp: float = sim.chicken_max_hp[0]
	approx(square_hp / spear_hp, 1.2 / 0.92, 0.02, "方圆/锋矢 生命比")
	sim.return_to_farm()
	sim.set_formation(2)
	sim.start_battle()
	var wing_range: float = sim.chicken_range[4]
	approx(wing_range - slinger_range, 60.0, 0.5, "雁行远程射程 +60")
	sim.return_to_farm()


func _test_synergy_traits() -> void:
	var base := [["healer", 1, "farsight"], ["pecker", 1, "farsight"],
		["bomber", 1, "farsight"], ["slinger", 1, "farsight"]]
	var s1 := make_sim([["iron", 1, "farsight"]] + base, true, 12)
	s1.start_battle()
	var hp_one: float = s1.chicken_max_hp[0]
	# 2 铁羽
	var s2 := make_sim([["iron", 1, "farsight"], ["iron", 1, "farsight"]] + base.slice(0, 3),
		true, 12)
	s2.start_battle()
	var hp_two: float = s2.chicken_max_hp[0]
	approx(hp_two / hp_one, 1.10, 0.01, "铁壁同心 全队生命 +10%")
	var syn2 := s2.synergy_status()
	var iron_active := false
	for s in syn2:
		if String(s["id"]) == "iron2":
			iron_active = bool(s["active"])
	ok(iron_active, "铁壁同心已激活")
	# 弹弓羁绊
	var sa := make_sim([["slinger", 1, "farsight"], ["healer", 1, "farsight"],
		["pecker", 1, "farsight"], ["bomber", 1, "farsight"]], true, 13)
	sa.start_battle()
	var atk_one: float = sa.chicken_atk[0]
	var sb := make_sim([["slinger", 1, "farsight"], ["slinger", 1, "farsight"],
		["pecker", 1, "farsight"], ["bomber", 1, "farsight"]], true, 13)
	sb.start_battle()
	var atk_two: float = sb.chicken_atk[0]
	approx(atk_two / atk_one, 1.18, 0.02, "万箭齐发 远程攻击 +18%")
	# 三种鸡攻速
	var sc := make_sim([["iron", 1, "farsight"], ["iron", 1, "farsight"],
		["pecker", 1, "farsight"]], true, 14)
	sc.start_battle()
	var int_two: float = sc.chicken_interval[0]
	var sd := make_sim([["iron", 1, "farsight"], ["iron", 1, "farsight"],
		["pecker", 1, "farsight"], ["slinger", 1, "farsight"]], true, 14)
	sd.start_battle()
	var int_three: float = sd.chicken_interval[0]
	approx(int_three / int_two, 0.92, 0.01, "百鸡争鸣 攻速 +8%")
	var mixed_active := false
	for s in sd.synergy_status():
		if String(s["id"]) == "mixed3":
			mixed_active = bool(s["active"])
	ok(mixed_active, "百鸡争鸣已激活")
	# 群胆光环：一个勇敢词条让全队 +8% 攻击
	var ea := make_sim([["pecker", 1, "sharp"], ["iron", 1, "farsight"],
		["slinger", 1, "farsight"]], true, 15)
	ea.start_battle()
	var atk_no_brave: float = ea.chicken_atk[0]
	var eb := make_sim([["pecker", 1, "sharp"], ["iron", 1, "brave"],
		["slinger", 1, "farsight"]], true, 15)
	eb.start_battle()
	var atk_brave: float = eb.chicken_atk[0]
	approx(atk_brave / atk_no_brave, 1.08, 0.01, "群胆光环 全队攻击 +8%")


func _test_battle_basics() -> void:
	var sim := ChickenSim.new(21)
	sim.debug_setup_demo_roster()
	eq(sim.roster.size(), 8, "演示名册 8 窝")
	eq(sim.deployed_uids.size(), 6, "演示上阵 6 窝")
	var r := sim.start_battle()
	ok(bool(r.get("ok", false)), "开始战斗")
	eq(sim.phase, ChickenSim.PHASE_BATTLE, "进入战斗")
	eq(sim.alive_chickens(), 24, "上阵 24 只鸡")
	eq(sim.coop_hp, D.COOP_MAX_HP, "战斗鸡舍满耐久")
	eq(sim.wave_number(), 0, "开战前 0 波")
	sim.advance(3.2)
	eq(sim.wave_number(), 1, "3.2s 进入第 1 波")
	ok(sim.wave_active, "第 1 波激活")
	sim.advance(4.0)
	ok(sim.alive_monsters() > 0, "第 1 波有魔物")
	var ev := collect(sim, 12.0)
	ok(sim.kills > 0, "自动战斗产生击杀")
	ok(sim.grain_earned > 0, "击杀产生谷粒")
	ok(has_kind(ev, "hit"), "命中事件")
	ok(has_kind(ev, "monster_dead"), "魔物死亡事件")
	var slinger_attacks := 0
	var skills := 0
	for e in ev:
		if String(e.get("kind", "")) == "attack" and int(e.get("type", -1)) == D.type_index("slinger"):
			slinger_attacks += 1
		if String(e.get("kind", "")) == "skill":
			skills += 1
	ok(slinger_attacks > 0, "弹弓手自动远程攻击")
	ok(skills > 0, "技能自动释放")
	ok(sim.alive_chickens() > 0, "鸡群存活")
	sim.return_to_farm()
	eq(sim.phase, ChickenSim.PHASE_FARM, "返回农场")


func _test_waves_and_rewards() -> void:
	var sim := ChickenSim.new(22)
	sim.debug_setup_demo_roster()
	sim.start_battle()
	sim.take_events()
	sim.debug_start_wave(2)
	eq(sim.wave_number(), 2, "跳转到第 2 波")
	sim.debug_kill_all_monsters()
	var ev := collect(sim, 0.4)
	ok(has_kind(ev, "wave_clear"), "清波事件")
	eq(sim.kills, 0, "直接清空没有击杀奖励")
	# 击杀奖励
	var sim2 := ChickenSim.new(23)
	sim2.debug_setup_demo_roster()
	sim2.start_battle()
	sim2.debug_start_wave(1)
	sim2.take_events()
	var idx := sim2.debug_spawn_monster("slime", Vector2(800, 380))
	ok(idx >= 0, "测试魔物生成")
	eq(sim2.alive_monsters(), 1, "场上 1 只测试魔物")
	var g0 := sim2.grain_earned
	var k0 := sim2.kills
	sim2.debug_damage_monster(idx, 99999.0)
	eq(sim2.kills, k0 + 1, "击杀数 +1")
	eq(sim2.grain_earned, g0 + 1, "黏黏怪奖励 +1 谷")
	var ev2 := sim2.take_events()
	ok(has_kind(ev2, "monster_dead"), "击杀事件")
	ok(has_kind(ev2, "hit"), "伤害事件")
	sim2.return_to_farm()
	sim.return_to_farm()


func _test_leaks_and_lose() -> void:
	var sim := ChickenSim.new(24)
	sim.debug_setup_demo_roster()
	sim.start_battle()
	sim.debug_start_wave(1)
	sim.take_events()
	var idx := sim.debug_spawn_monster("golem", Vector2(190, 360))
	ok(idx >= 0, "生成偷家独眼岩")
	var coop0 := sim.coop_hp
	sim.advance(1.2)
	eq(sim.coop_hp, coop0 - 4, "偷家扣 4 耐久")
	eq(sim.leaked, 1, "漏怪计数 1")
	var ev := sim.take_events()
	ok(has_kind(ev, "leak"), "漏怪事件")
	# 失败
	var sim2 := ChickenSim.new(25)
	sim2.debug_setup_demo_roster()
	sim2.start_battle()
	sim2.debug_start_wave(1)
	sim2.debug_set_coop_hp(1)
	sim2.debug_spawn_monster("golem", Vector2(190, 360))
	sim2.advance(1.2)
	eq(sim2.phase, ChickenSim.PHASE_RESULT, "耐久归零进入结算")
	eq(sim2.result, "lose", "判负")
	var ev2 := sim2.take_events()
	ok(has_kind(ev2, "result"), "失败结算事件")
	sim.return_to_farm()


func _test_win_and_boss() -> void:
	var sim := ChickenSim.new(26)
	sim.debug_setup_demo_roster()
	sim.start_battle()
	sim.debug_start_wave(6)
	sim.take_events()
	sim.debug_kill_all_monsters()
	var ev := collect(sim, 0.2)
	eq(sim.phase, ChickenSim.PHASE_RESULT, "首领波清空进入结算")
	eq(sim.result, "win", "判胜")
	ok(has_kind(ev, "wave_clear"), "首领波清空事件")
	ok(has_kind(ev, "result"), "胜利结算事件")
	ok(sim.battle_bonus > 0, "胜利奖励 > 0")
	# 首领召唤与重砸
	var sim2 := ChickenSim.new(27)
	sim2.debug_setup_demo_roster()
	sim2.start_battle()
	sim2.debug_start_wave(6)
	sim2.take_events()
	var bidx := sim2.debug_spawn_monster("boss", sim2.chicken_pos[0] + Vector2(90, 0))
	ok(bidx >= 0, "生成首领")
	var alive_before := sim2.alive_monsters()
	sim2.monster_hp[bidx] = sim2.monster_max_hp[bidx] * 0.49
	sim2.advance(0.2)
	ok(sim2.alive_monsters() >= alive_before + 4, "首领 50% 召唤 4 只帮手")
	var ev2 := sim2.take_events()
	ok(has_kind(ev2, "boss_summon"), "召唤事件")
	sim2.monster_slam_cd[bidx] = 0.0
	var hp0: float = sim2.chicken_hp[0]
	var ev_tele := collect(sim2, 0.08)
	ok(has_kind(ev_tele, "boss_telegraph"), "首领重砸预警")
	var ev_slam := collect(sim2, 1.2)
	ok(has_kind(ev_slam, "boss_slam"), "首领重砸事件")
	ok(sim2.chicken_hp[0] < hp0 or sim2.chicken_alive[0] == 0, "重砸造成鸡群伤害")
	sim2.return_to_farm()
	sim.return_to_farm()


func _test_speed_pause_restart() -> void:
	var sim := ChickenSim.new(28)
	sim.debug_setup_demo_roster()
	sim.start_battle()
	var t0 := sim.battle_time
	for i in 60:
		sim.tick(1.0 / 60.0)
	var d1 := sim.battle_time - t0
	approx(d1, 1.0, 0.02, "×1 一秒推进 1s")
	sim.speed = 3.0
	t0 = sim.battle_time
	for i in 60:
		sim.tick(1.0 / 60.0)
	var d3 := sim.battle_time - t0
	approx(d3, 3.0, 0.06, "×3 一秒推进 3s")
	sim.paused = true
	t0 = sim.battle_time
	for i in 60:
		sim.tick(1.0 / 60.0)
	approx(sim.battle_time, t0, 0.001, "暂停冻结时间")
	sim.paused = false
	var grain_before := sim.grain
	sim.return_to_farm()
	eq(sim.phase, ChickenSim.PHASE_FARM, "撤退回农场")
	ok(sim.grain >= grain_before, "撤退保留已赚谷粒")
	sim.restart_run()
	eq(sim.grain, D.START_GRAIN, "重开谷粒重置")
	eq(sim.roster.size(), 4, "重开 4 窝")
	eq(sim.deployed_uids.size(), 4, "重开自动上阵 4 窝")
	eq(sim.phase, ChickenSim.PHASE_FARM, "重开在农场")


func _test_main_scene() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.set_capture_mode(true)
	ok(scene.sim != null, "主场景创建 sim")
	if scene.sim == null:
		return
	ok(scene.farm_root.visible, "农场可见")
	ok(not scene.battle_root.visible, "战斗默认隐藏")
	var cards := 0
	for c in scene.roster_grid.get_children():
		if c.visible:
			cards += 1
	eq(cards, 8, "名册 8 个卡位")
	var rows := 0
	for c in scene.deploy_list.get_children():
		if c.visible:
			rows += 1
	eq(rows, 6, "出战列表 6 行")
	eq(scene.formation_buttons.size(), 3, "阵型 3 按钮")
	scene.tool_demo_farm()
	eq(scene.sim.roster.size(), 8, "演示农场 8 窝")
	# 实际 UI 信号：卖一窝 → 孵化按钮 → 换阵型
	var sell_uid := int(scene.sim.roster[7]["uid"])
	scene.sim.sell(sell_uid)
	scene._consume_events()
	scene._rebuild_farm_ui()
	var g_hatch: int = scene.sim.grain
	scene.hatch_button.pressed.emit()
	eq(scene.sim.roster.size(), 8, "UI 孵化按钮补满名册")
	eq(scene.sim.grain, g_hatch - D.HATCH_COST, "UI 孵化扣 14 谷")
	scene.formation_buttons[1].pressed.emit()
	eq(scene.sim.formation, 1, "UI 阵型按钮切到方圆阵")
	eq(scene.formation_desc.text, String(D.FORMATIONS[1]["desc"]), "阵型说明同步")
	# 实际 UI 信号：出发 → 暂停 → 倍速
	scene.start_button.pressed.emit()
	ok(scene.sim.phase == ChickenSim.PHASE_BATTLE, "UI 出发按钮进入战斗")
	ok(scene.battle_root.visible, "战斗可见")
	ok(not scene.farm_root.visible, "战斗时农场隐藏")
	eq(scene.squad_chips.size(), 6, "战斗底部 6 个鸡群 chip")
	eq(scene.sim.alive_chickens(), 24, "战斗 24 只鸡")
	scene.battle_pause_button.pressed.emit()
	ok(scene.sim.paused, "UI 暂停按钮暂停")
	ok(scene.pause_overlay.visible, "暂停覆盖层显示")
	scene.battle_pause_button.pressed.emit()
	ok(not scene.sim.paused, "UI 暂停按钮继续")
	scene.battle_speed_button.pressed.emit()
	eq(scene.sim.speed, 2.0, "UI 倍速 ×2")
	scene.battle_speed_button.pressed.emit()
	eq(scene.sim.speed, 3.0, "UI 倍速 ×3")
	scene.tool_set_wave(3)
	eq(scene.sim.wave_number(), 3, "工具跳波")
	scene.tool_finish(true)
	ok(scene.result_overlay.visible, "胜利结算显示")
	var result_labels := 0
	for c in scene.result_content.get_children():
		if c.visible:
			result_labels += 1
	ok(result_labels >= 6, "结算面板内容")
	scene.tool_return_farm()
	ok(scene.farm_root.visible, "结算后回农场")
	ok(not scene.result_overlay.visible, "结算层关闭")
	scene.queue_free()
	await process_frame
