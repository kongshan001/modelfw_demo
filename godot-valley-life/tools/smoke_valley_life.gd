extends SceneTree
# 河谷旅人营地 smoke：纯逻辑（采集/烹饪/客人/灯位/升级/日循环/河灯会/重开）
# + 主场景节点/UI/复用场景/Shader 检查。末行 VALLEY_LIFE_SMOKE_OK。
# 用法：godot --headless --path . -s tools/smoke_valley_life.gd

const SIM = preload("res://scripts/day_sim.gd")
const GD = preload("res://scripts/game_data.gd")

var _checks := 0
var _failures: Array[String] = []
var _scene

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(_scene)
	await process_frame
	await process_frame
	print("— 纯逻辑：初始 / 采集 / 篮子 —")
	_test_initial()
	_test_gather()
	_test_basket()
	print("— 纯逻辑：烹饪 / 升级 —")
	_test_cook()
	_test_upgrades()
	print("— 纯逻辑：灯位 / 客人 —")
	_test_lamps()
	_test_serve()
	print("— 纯逻辑：日循环 / 河灯会 / 重开 —")
	_test_day_cycle()
	_test_festival()
	_test_restart()
	print("— 场景 / UI / 复用 —")
	_test_scene()
	_test_scene_states()
	_test_shaders()
	print("checks=%d failures=%d" % [_checks, _failures.size()])
	if _failures.is_empty():
		print("VALLEY_LIFE_SMOKE_OK")
		quit(0)
	else:
		for f in _failures:
			printerr("FAIL " + f)
		quit(1)

func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures.append(msg)
		printerr("FAIL  " + msg)

func _fresh():
	return SIM.new()

func _gather_node(sim, id: String, n: int) -> int:
	var got := 0
	for i in n:
		if sim.gather(id):
			got += 1
	return got

func _test_initial() -> void:
	var s = _fresh()
	_check(int(s.day) == 1, "初始第 1 天")
	_check(str(s.phase_key()) == "morning", "初始晨")
	_check(int(s.coins) == 10, "初始铜钱 10")
	_check(int(s.oil) == 4, "初始灯油 4")
	_check(int(s.wood) == 2, "初始木柴 2")
	_check(int(s.rep) == 0, "初始口碑 0")
	_check(s.basket_count() == 0, "初始篮子 0/6")
	_check(s.dishes.size() == 6, "6 个菜谱计数槽（MVP 用 5）")
	_check(s.node_charges.size() == 6, "6 个采集节点")
	_check(s.guest_cap() == 2, "客房 L1 每晚 2 位")
	_check(s.cook_capacity() == 1, "灶台 L1 排队 1")
	_check(s.recipe_unlocked("fish_soup") and not s.recipe_unlocked("grilled_fish"), "R1 初始解锁 / R4 锁")
	_check(int(s.node_charge("fish_east")) == 3, "河鱼节点 3 次")
	_check(s.weather()["name"] == "晴", "第 1 天晴")

func _test_gather() -> void:
	var s = _fresh()
	_check(s.gather("fish_east"), "采集河鱼成功")
	_check(int(s.basket["fish"]) == 1, "篮子河鱼 +1")
	_check(s.node_charge("fish_east") == 2, "节点次数 -1")
	_check(int(s.basket_count()) == 1, "篮子计数 1")
	_check(_gather_node(s, "fish_east", 2) == 2, "再采 2 次")
	_check(s.node_charge("fish_east") == 0, "节点耗尽")
	_check(not s.gather("fish_east"), "耗尽后采集失败")
	_check(s.gather("wood_west"), "采木柴成功")
	_check(int(s.wood) == 3 and int(s.basket_count()) == 3, "木柴进材料钱包、不占篮子")
	var good := true
	for n in ["fish_west", "veg_east", "persimmon_west"]:
		good = good and s.gather(n)
	_check(good, "多类型采集")
	_check(s.basket_count() == 6, "篮子装满 6")
	var ko = _fresh()
	for n in ["fish_east", "fish_east", "fish_east", "veg_east", "veg_east", "veg_east"]:
		ko.gather(n)
	_check(ko.basket_count() == 6, "6 格装满")
	_check(not ko.gather("persimmon_west"), "满篮后不能采食材")
	_check(ko.basket_count() == 6, "满篮计数不变")

func _test_basket() -> void:
	var s = _fresh()
	_gather_node(s, "fish_east", 2)
	_gather_node(s, "veg_east", 2)
	_gather_node(s, "persimmon_west", 2)
	_check(s.basket_count() == 6, "篮子 6 格")
	_check(int(s.node_charge("mushroom_west")) == 3, "未采节点仍 3")
	# 做一道菜腾出 2 格
	_check(s.start_cook("fish_soup"), "满篮也能开火")
	_check(s.basket_count() == 4, "开火扣食材腾出格子")
	_check(s.gather("mushroom_west"), "腾格后可采香菇")

func _test_cook() -> void:
	var s = _fresh()
	_check(not s.start_cook("fish_soup"), "无食材不能开火")
	_gather_node(s, "fish_east", 2)
	_gather_node(s, "veg_east", 2)
	_check(s.start_cook("fish_soup"), "有食材开火")
	_check(s.cook_queue.size() == 1, "队列 1")
	_check(not s.start_cook("fish_soup"), "L1 队列满不能再开")
	s._tick_cook(10.1)
	_check(int(s.dishes["fish_soup"]) == 1, "10s 后清汤鱼出锅")
	_check(s.cook_queue.is_empty(), "锅空")
	_check(s.start_cook("fish_soup"), "第二道开火")
	s._tick_cook(10.1)
	_check(int(s.dishes["fish_soup"]) == 2, "两道清汤鱼")

func _test_upgrades() -> void:
	var s = _fresh()
	s.phase = 3
	s.coins = 140
	s.wood = 20
	_check(s.buy_upgrade("stove"), "灶台升 L2")
	_check(int(s.upgrades["stove"]) == 2, "灶台 L2")
	_check(int(s.coins) == 105 and int(s.wood) == 16, "灶台扣 35 钱 + 4 柴")
	_check(s.recipe_unlocked("grilled_fish") and s.recipe_unlocked("persimmon_mushroom"), "灶台 L2 解锁 R4/R5")
	_check(abs(float(s.cook_capacity()) - 2.0) < 0.01, "灶台 L2 排队 2")
	_check(abs(GD.cook_time(s.upgrades) - 7.0) < 0.01, "灶台 L2 烹饪 7s")
	_check(not s.buy_upgrade("room"), "每晚只能升一条线")
	s.upgrades_bought_tonight = 0
	_check(s.buy_upgrade("room"), "客房升 L2")
	_check(s.guest_cap() == 3, "客房 L2 客容量 3")
	s.upgrades_bought_tonight = 0
	_check(s.buy_upgrade("ferry"), "渡口升 L2")
	_check(s.fish_bonus_today == 0, "当日鱼次数不追溯（次日生效）")
	s.start_next_day()
	_check(s.node_charge("fish_east") == 4, "渡口 L2 次日河鱼 4 次")
	var s2 = _fresh()
	s2.phase = 3
	s2.coins = 0
	s2.wood = 0
	_check(not s2.buy_upgrade("stove"), "资源不足不能升级")
	var s3 = _fresh()
	_check(not s3.buy_upgrade("stove"), "白天不能升级")

func _test_lamps() -> void:
	var s = _fresh()
	_check(not s.choose_lamp("bridge"), "白天不能挂灯")
	s.phase = 2
	s.phase_time_left = 90.0
	s.phase_duration = 90.0
	_check(s.choose_lamp("bridge"), "黄昏挂桥头灯")
	_check(int(s.oil) == 3, "灯油 -1")
	_check(s.guests.size() == 2, "桥头灯来 2 位")
	_check(int(s.guests[0]["state"] == "walking"), "客人过桥中")
	_check(not s.choose_lamp("camp"), "一晚只能挂一次")
	var s2 = _fresh()
	s2.phase = 2
	s2.oil = 0
	_check(not s2.choose_lamp("bridge"), "无灯油不能挂")
	var s3 = _fresh()
	s3.phase = 2
	_check(s3.choose_lamp(GD.LAMP_NONE), "选择不挂灯")
	_check(int(s3.rep) == 0, "不挂灯口碑 clamp≥0")
	_check(s3.guests.size() == 1, "不挂灯只来 1 位")
	_check(str(s3.lamp_spot) == GD.LAMP_NONE, "lamp_spot=none")

func _test_serve() -> void:
	var s = _fresh()
	s.phase = 2
	s.choose_lamp("camp")
	for g in s.guests:
		g["state"] = "waiting"
		g["arrive_left"] = 0.0
	s.dishes["fish_soup"] = 1
	s.dishes["sweet_fruit"] = 1
	var r1: Dictionary = s.serve_guest(0)
	_check(bool(r1["ok"]) and bool(r1["perfect"]), "阿川吃到清汤鱼")
	_check(int(s.rep) == 2, "口碑 +2")
	_check(int(s.coins) == 10 + 8 + 2 + 1, "营地灯小费 +1")
	var r2: Dictionary = s.serve_guest(1)
	_check(bool(r2["ok"]) and bool(r2["perfect"]), "柳担吃到蜜渍山果")
	_check(s.oil_shop_unlocked, "柳担满意后解锁买油")
	var before := int(s.coins)
	_check(s.buy_oil(), "向柳担买油")
	_check(int(s.coins) == before - 2 and int(s.oil) == 4, "油价 2 / 油 +1")
	# 不匹配菜 60%
	var m = _fresh()
	m.phase = 2
	m.choose_lamp("bridge")
	for g in m.guests:
		g["state"] = "waiting"
	m.dishes["sweet_fruit"] = 1
	var mm: Dictionary = m.serve_guest(0)
	_check(bool(mm["ok"]) and not bool(mm["perfect"]), "阿川不匹配菜")
	_check(int(m.rep) == 0, "不匹配口碑 +0")
	_check(int(m.coins) == 10 + int(round(8.0 * 0.6)), "不匹配 60% 价")
	# 无菜
	var n = _fresh()
	n.phase = 2
	n.choose_lamp("bridge")
	for g in n.guests:
		g["state"] = "waiting"
	_check(not bool(n.serve_guest(0)["ok"]), "无成品菜不能上菜")
	# 超时
	var t = _fresh()
	t.phase = 2
	t.choose_lamp("bridge")
	for g in t.guests:
		g["state"] = "waiting"
		g["patience"] = 0.05
	t.update(0.1)
	_check(int(t.rep) == 0, "超时口碑 clamp≥0")
	_check(int(t.day_missed) == 2, "超时计入错过（2 位）")
	# 沈篓次日鱼 +1
	var f = _fresh()
	f.day = 2
	f.phase = 2
	f.choose_lamp("ferry")
	for g in f.guests:
		g["state"] = "waiting"
	f.dishes["fish_soup"] = 2
	for i in f.guests.size():
		f.serve_guest(i)
	f.end_dusk()
	f.start_next_day()
	_check(int(f.node_charge("fish_east")) >= 4, "沈篓满意次日鱼节点 +1")

func _test_day_cycle() -> void:
	var s = _fresh()
	_gather_node(s, "fish_east", 2)
	_gather_node(s, "veg_east", 2)
	s.start_cook("fish_soup")
	s._tick_cook(10.1)
	s.start_cook("fish_soup")
	s._tick_cook(10.1)
	s.phase = 2
	s.choose_lamp("bridge")
	for g in s.guests:
		g["state"] = "waiting"
	s.serve_guest(0)
	s.serve_guest(1)
	s.end_dusk()
	_check(int(s.phase) == 3, "暮→夜")
	_check(s.day_summary.has("income"), "夜间生成结算")
	_check(int(s.day_summary["served"]) == 2, "结算招待 2 位")
	_check(s.start_next_day(), "开始第 2 天")
	_check(int(s.day) == 2 and int(s.phase) == 0, "第 2 天晨")
	_check(s.node_charge("fish_east") == 3, "次日节点恢复")
	_check(not s.lamp_chosen and int(s.oil) == 3, "次日灯位重置 / 灯油保留")
	_check(int(s.dishes["fish_soup"]) == 0, "菜已消费")
	_check(s.guests.is_empty(), "次日无残留客人")

func _test_festival() -> void:
	var s = _fresh()
	s.day = 7
	s.upgrades = {"stove": 2, "room": 2, "ferry": 2}
	s.rep = 30
	s.coins = 100
	s.wood = 20
	s.phase = 2
	s.choose_lamp("camp")
	_check(s.guests.size() == 3, "河灯会 3 位客人")
	for g in s.guests:
		g["state"] = "waiting"
	s.dishes["mushroom_soup"] = 1
	s.dishes["grilled_fish"] = 1
	s.dishes["persimmon_mushroom"] = 1
	for i in range(s.guests.size() - 1, -1, -1):
		s.serve_guest(i)
	s.end_dusk()
	_check(str(s.festival_result) == "win", "3 位全满意 + 口碑≥30 → 河灯会成")
	_check(str(s.run_state) == "won", "通关状态")
	# 失败前进
	var f = _fresh()
	f.day = 7
	f.upgrades = {"stove": 2, "room": 2, "ferry": 2}
	f.rep = 30
	f.phase = 2
	f.choose_lamp("ferry")
	for g in f.guests:
		g["state"] = "waiting"
	f.dishes["mushroom_soup"] = 1
	f.dishes["grilled_fish"] = 1
	for i in range(f.guests.size() - 1, -1, -1):
		f.serve_guest(i)
	f.end_dusk()
	_check(str(f.festival_result) == "fail", "渡口灯留不住河灯婆婆 → 失败")
	_check(str(f.run_state) == "playing", "失败不结束游戏")
	_check(f.start_next_day(), "失败可进第 8 天")
	_check(int(f.day) == 8 and f.festival_day(), "第 8 天补办河灯会")
	_check(f.upgrades["room"] == 2 and f.rep >= 0, "失败保留设施与口碑")
	# 口碑不足
	var r = _fresh()
	r.day = 7
	r.upgrades = {"stove": 2, "room": 2, "ferry": 2}
	r.rep = 20
	r.phase = 2
	r.choose_lamp("camp")
	for g in r.guests:
		g["state"] = "waiting"
	r.dishes["mushroom_soup"] = 1
	r.dishes["grilled_fish"] = 1
	r.dishes["persimmon_mushroom"] = 1
	for i in range(r.guests.size() - 1, -1, -1):
		r.serve_guest(i)
	r.end_dusk()
	_check(str(r.festival_result) == "fail", "口碑 <30 河灯会失败")

func _test_restart() -> void:
	var s = _fresh()
	s.day = 5
	s.coins = 99
	s.rep = 30
	s.upgrades = {"stove": 2, "room": 2, "ferry": 2}
	s.restart()
	_check(int(s.day) == 1 and int(s.coins) == 10 and int(s.rep) == 0, "重开回到第 1 天/初始资源")
	_check(s.upgrades == {"stove": 1, "room": 1, "ferry": 1}, "重开设施回 L1")
	_check(s.dishes.size() == 6 and s.guests.is_empty(), "重开清空客人")

func _test_scene() -> void:
	var st: Dictionary = _scene.get_state()
	_check(st.has("sim") and st.has("perf"), "主场景 get_state")
	_check(_scene.sim != null, "DaySim 已接入")
	_check(_scene.world != null, "河谷 world 已构建")
	_check(_scene.node_visuals.size() == 6, "6 个采集点可视化")
	_check(_scene.world.lamps.size() == 3, "3 个灯位")
	_check(_scene.world.lamps.has("bridge") and _scene.world.lamps.has("ferry") and _scene.world.lamps.has("camp"), "桥头/渡口/营地灯位")
	_check(_scene.guest_visuals.is_empty(), "初始无客人")
	_check(_scene.ui_layer.visible, "UI 默认可见")
	_check(_scene.day_label.text.contains("第 1 天"), "日/时段标签")
	_check(_scene.basket_slots.size() == 6, "6 格篮子 UI")
	_check(_scene.recipe_buttons.size() == 5, "5 道 MVP 菜按钮")
	_check(_scene.upgrade_buttons.size() == 3, "3 条设施升级按钮")
	_check(_scene.cook_panel.visible == false and _scene.night_panel.visible == false, "面板默认关闭")
	_check(_scene.world.get_node_or_null("Water") != null, "复用：水")
	_check(_scene.world.get_node_or_null("Waterfall") != null, "复用：瀑布")
	_check(_scene.world.get_node_or_null("bridge-wood") != null, "复用：木桥")
	_check(_scene.world.get_node_or_null("stepping-stones") != null, "复用：踏脚石")
	_check(_scene.world.get_node_or_null("Grass") != null, "复用：草")
	_check(_scene.world.get_node_or_null("Flowers") != null, "复用：花")
	_check(_scene.world.get_node_or_null("Traveler") != null, "玩家小旅人")
	_check(_scene.world.get_node_or_null("Lantern") != null, "复用：渡口吊灯")
	_check(_scene.world.get_node_or_null("Lantern_bridge") != null, "新增：桥头灯")
	_check(_scene.world.get_node_or_null("Lantern_camp") != null, "新增：营地灯")
	_check(_scene.world.get_node_or_null("Camp") != null, "新增：营地")
	_check(_scene.world.get_node_or_null("Stove") != null, "新增：灶台")
	_check(_scene.world.get_node_or_null("Camp/SignLabel") != null, "新增：灯下渡口招牌")
	_check(_scene.world.steam != null and _scene.world.stove_glow != null, "灶台蒸汽/火光")
	_scene.set_quality("low")
	_check(_scene.quality == "low" and _scene.world.quality_name == "low", "画质低档")
	_scene.set_quality("high")
	_check(_scene.quality == "high", "画质恢复高档")

func _test_scene_states() -> void:
	_scene.debug_setup(1, "dusk", {
		"lamp": "bridge", "waiting": true, "photo": "bridge_dusk",
		"dishes": {"fish_soup": 1, "sweet_fruit": 1},
		"basket": {"fish": 2, "veg": 1},
	})
	_check(_scene.guest_visuals.size() == 2, "黄昏场景生成 2 个客人模型")
	_check(bool(_scene.world.lamps["bridge"]["lit"]), "桥头灯点亮")
	_check(not bool(_scene.world.lamps["camp"]["lit"]), "未挂的营地灯熄灭")
	_check(_scene.guest_panel.visible, "客人卡面板显示")
	_check(_scene.guest_cards.size() == 2, "2 张客人卡")
	_check(_scene.photo_mode == "bridge_dusk", "照片机位")
	_scene.debug_serve_waiting()
	_check(int(_scene.sim.day_perfect) >= 1, "场景内上菜成功")
	_scene.debug_end_dusk()
	_check(int(_scene.sim.phase) == 3, "场景进入夜晚")
	_check(_scene.night_panel.visible, "夜间结算面板显示")
	_scene.debug_next_day()
	_check(int(_scene.sim.day) == 2 and _scene.night_panel.visible == false, "场景进入第 2 天")
	_scene.debug_setup(3, "night", {"coins": 96, "wood": 9, "rep": 20, "room": 2, "ferry": 2})
	_check(_scene.night_panel.visible, "第 3 夜面板")
	_check(_scene.upgrade_buttons.size() == 3, "夜间 3 个升级选项")
	_scene.debug_setup(7, "dusk", {
		"lamp": "camp", "waiting": true, "room": 2, "stove": 2, "ferry": 2,
		"rep": 31, "coins": 120, "wood": 10,
		"dishes": {"mushroom_soup": 1, "grilled_fish": 1, "persimmon_mushroom": 1},
	})
	_check(_scene.guest_visuals.size() == 3, "河灯会 3 位客人可视化")
	_check(_scene.day_label.text.contains("河灯会"), "河灯会 UI 提示")
	_scene.debug_serve_waiting()
	_scene.debug_end_dusk()
	_check(str(_scene.sim.festival_result) == "win", "场景河灯会成功")
	_check(_scene.result_panel.visible, "结算/重开面板显示")
	_scene._on_restart_pressed()
	_check(int(_scene.sim.day) == 1 and not _scene.result_panel.visible, "场景重开回第 1 天")
	_check(_scene.guest_visuals.is_empty(), "重开清空客人模型")
	_check(not bool(_scene.world.lamps["camp"]["lit"]), "重开熄灯")

func _test_shaders() -> void:
	var files := _find_shaders("res://shaders")
	_check(files.size() >= 11, "shader 文件 ≥11（实际 %d）" % files.size())
	for path in files:
		var sh: Shader = load(path) as Shader
		if sh == null:
			_check(false, "shader 加载 " + path)
			continue
		var uniforms: Array = sh.get_shader_uniform_list()
		_check(uniforms.size() > 0, "shader 编译 " + path)

func _find_shaders(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for f in DirAccess.get_files_at(dir):
		if f.get_extension() == "gdshader":
			out.append(dir.path_join(f))
	for sub in DirAccess.get_directories_at(dir):
		out.append_array(_find_shaders(dir.path_join(sub)))
	return out
