extends SceneTree

# 灯湾旅店 smoke：启动 / 状态机 / 移动 / 采集 / 种菜 / 钓鱼 / 烹饪 / 客人上菜·结账·擦桌 /
# 生气离场 / 打烊 / 第 2 天 / 胜负 / 重开 / UI 接线。末行 LANTERN_BAY_SMOKE_OK。
# 用法：godot --headless --path godot-launch-replica -s tools/smoke_launch.gd

var checks := 0
var failures: Array[String] = []
var scene
var ui
var sim


func _initialize() -> void:
	OS.low_processor_usage_mode_sleep_usec = 0
	call_deferred("_run")


func _check(cond: bool, msg: String) -> void:
	checks += 1
	if cond:
		print("PASS  ", msg)
	else:
		failures.append(msg)
		printerr("FAIL  ", msg)


func _run() -> void:
	scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	ui = scene.ui
	sim = scene.sim

	print("— 启动 —")
	_check(scene.world != null and scene.player != null and scene.vfx != null and ui != null, "主场景节点齐全")
	_check(sim.state == "title", "初始为标题状态")
	_check(ui.title_panel.visible and not ui.hud.visible, "标题层可见、HUD 隐藏")
	_check(scene.world.tables.size() == 3, "3 张餐桌")
	_check(scene.world.plots.size() == 6, "6 块菜地")
	_check(scene.world.herbs.size() == 2, "2 处香草丛")
	_check(scene.world.fish_spots.size() == 3, "3 处鱼群")
	_check(scene.world.cooking != null and scene.world.coop != null, "灶台与鸡舍存在")

	print("— 开始营业 —")
	scene.start_run(20261201)
	await process_frame
	_check(sim.state == "playing", "开始后进入 playing")
	_check(ui.hud.visible and not ui.title_panel.visible, "HUD 显示、标题隐藏")
	_check(sim.gold == 0 and sim.day == 1, "初始金币 0、第 1 天")
	_check(sim.ingredient_count("radish") == 4, "初始萝卜 4")
	_check(sim.hunger > 99.0, "初始饱食接近 100（%.1f）" % sim.hunger)

	print("— 移动 / 冲刺 / 精力 —")
	var start_pos: Vector3 = scene.player.global_position
	scene.player.bot_move_to(Vector3(1.5, 0.34, 2.0))
	for i in 90:
		await physics_frame
	var moved: float = start_pos.distance_to(scene.player.global_position)
	_check(moved > 0.5, "玩家可移动（位移 %.2f）" % moved)
	scene.player.bot_stop()
	sim.energy = 100.0
	sim.update_energy(1.0, true)
	_check(is_equal_approx(sim.energy, 80.0), "冲刺消耗精力 20/s")
	sim.update_energy(1.0, false)
	_check(is_equal_approx(sim.energy, 89.0), "停下恢复精力 9/s")

	print("— 种菜 / 采集 —")
	var plot = scene.world.plots[0]
	_check(plot.is_ready(), "0 号菜地开局成熟")
	var radish_before: int = sim.ingredient_count("radish")
	scene.debug_teleport(plot.global_position + Vector3(0.9, 0, 0.6))
	await process_frame
	plot.interact(scene.player)
	_check(sim.ingredient_count("radish") == radish_before + 2, "收获萝卜 +2")
	_check(plot.state == "growing" and not plot.watered, "收获后回到未浇水生长")
	plot.interact(scene.player)
	_check(plot.watered, "浇水成功")
	plot._process(30.0)
	_check(plot.is_ready(), "浇水后 30s 生长完成")

	var herb = scene.world.herbs[0]
	var herb_before: int = sim.ingredient_count("herb")
	herb.interact(scene.player)
	_check(sim.ingredient_count("herb") > herb_before, "采集香草")
	_check(not herb.is_available(), "香草进入冷却")
	herb.reset_patch()

	var coop = scene.world.coop
	var egg_before: int = sim.ingredient_count("egg")
	coop.interact(scene.player)
	_check(sim.ingredient_count("egg") == egg_before + 1, "收集鸡蛋 +1")
	coop._process(13.0)
	_check(coop.is_available(), "鸡舍 13s 后重新下蛋")

	print("— 湖边射鱼 —")
	var fish = scene.world.fish_spots[0]
	_check(fish.is_alive(), "鱼群存活")
	var fish_before: int = sim.ingredient_count("fish")
	var caught: bool = fish.try_catch(fish.get_fish_position())
	_check(caught, "箭矢命中湖鱼")
	_check(sim.ingredient_count("fish") == fish_before + 1, "获得湖鱼 +1")
	fish._process(9.0)
	_check(fish.is_alive(), "鱼群 8s 后刷新")

	print("— 烹饪（人类路径） —")
	scene.debug_teleport(Vector3(2.9, 0.34, -1.6))
	await process_frame
	var soup_before: int = sim.dish_count("soup")
	var radish_cook_before: int = sim.ingredient_count("radish")
	scene.open_cooking()
	_check(sim.state == "cooking" and ui.cooking_panel.visible, "打开烹饪面板")
	ui.select_recipe(0)
	scene.request_cook()
	for i in 4:
		if scene.cooking_recipe != "":
			scene._process_cooking(0.4)
		await process_frame
	_check(sim.dish_count("soup") == soup_before + 1, "做好一份蔬菜汤")
	_check(sim.ingredient_count("radish") == radish_cook_before - 2, "消耗萝卜×2")
	scene.close_cooking()
	_check(sim.state == "playing", "关闭烹饪回到营业")

	print("— 客人：点单 / 上菜 / 结账 / 擦桌 —")
	scene.debug_teleport(Vector3(0.3, 0.34, -1.2))
	var guest = scene.debug_spawn_ordering_guest("soup", 0)
	_check(guest != null and guest.state == "ordering", "客人入座点单")
	_check(guest.table.state == "occupied", "餐桌被占用")
	sim.dishes["soup"] = 1
	var gold_before: int = sim.gold
	guest.table.interact(scene.player)
	_check(guest.state == "eating", "上菜后开始吃饭")
	_check(sim.dish_count("soup") == 0, "上菜消耗菜品")
	guest.eat_timer = 0.05
	for i in 12:
		await process_frame
	_check(sim.gold > gold_before, "客人结账加金币（%d → %d）" % [gold_before, sim.gold])
	_check(sim.served == 1, "服务计数 +1")
	_check(guest.table.state == "dirty", "客人离开后桌面变脏")
	var clean_ok: bool = guest.table.is_available()
	_check(clean_ok, "脏桌可清理")
	guest.table.interact(scene.player)
	_check(guest.table.state == "free", "擦桌后恢复空闲")

	print("— 生气离场 / 心情 —")
	var guest2 = scene.debug_spawn_ordering_guest("fish", 1)
	_check(guest2 != null, "第二位客人入座")
	var mood_before: int = sim.mood
	var unhappy_before: int = sim.unhappy
	guest2.patience = 0.01
	for i in 10:
		await process_frame
	_check(sim.unhappy == unhappy_before + 1, "超时客人计入流失")
	_check(sim.mood < mood_before, "心情下降")
	_check(guest2.table.state == "free", "未上菜的桌子保持干净")

	print("— 进食 / 饱食 —")
	sim.dishes["platter"] = 1
	sim.hunger = 30.0
	var eaten: String = scene.player.eat_now()
	_check(eaten == "platter", "优先吃更饱腹的菜")
	_check(sim.hunger > 60.0, "饱食恢复（%.0f）" % sim.hunger)
	_check(sim.dish_count("platter") == 0, "消耗一份菜")

	print("— 打烊 / 第 2 天 —")
	sim.day_time = InnSim.DAY_LENGTH
	await process_frame
	await process_frame
	_check(sim.state == "day_end", "第 1 天结束进入打烊")
	_check(ui.day_end_panel.visible, "打烊面板显示")
	scene.continue_day()
	await process_frame
	_check(sim.state == "playing" and sim.day == 2, "进入第 2 天")
	_check(sim.day_time < 1.0, "第 2 天时间重置")
	_check(ui.hud.visible and not ui.day_end_panel.visible, "HUD 恢复")

	print("— 目标达成 / 结算 / 重开 —")
	sim.gold = InnSim.GOAL_GOLD
	sim.health = 80
	sim.day_time = InnSim.DAY_LENGTH
	await process_frame
	await process_frame
	_check(sim.state == "result", "第 2 天结束进入结算")
	_check(sim.win, "金币达标判定胜利")
	_check(ui.result_panel.visible, "结算面板显示")
	scene.start_run(4242)
	await process_frame
	_check(sim.state == "playing" and sim.day == 1 and sim.gold == 0, "重开回到第 1 天")
	_check(scene.guests.is_empty(), "重开清空客人")
	_check(scene.world.tables[0].state == "free", "重开重置餐桌")
	_check(scene.world.plots[0].is_ready(), "重开重置菜地")
	_check(scene.world.coop.is_available(), "重开重置鸡舍")

	print("— 失败条件 —")
	sim.health = 0.0
	sim.day_time = InnSim.DAY_LENGTH
	await process_frame
	await process_frame
	_check(sim.state == "result" and not sim.win, "健康归零判负")
	scene.start_run(99)
	await process_frame

	print("— UI 关键文本 —")
	scene.ui.update_hud(sim)
	_check(scene.ui.day_label.text.contains("第 1 天"), "天数文本更新")
	_check(scene.ui.gold_label.text.contains("150"), "金币目标文本")
	_check(scene.ui.meters.size() == 4, "四项状态徽章")
	_check(scene.ui.minimap != null, "小地图存在")
	_check(scene.ui.toast_label.visible, "提示条存在")
	_check(scene.ui.bubbles.size() == 3, "客人气泡池 3 个")

	print("checks=%d failures=%d" % [checks, failures.size()])
	if failures.is_empty():
		print("LANTERN_BAY_SMOKE_OK")
		print("LAUNCH_SMOKE_OK")
		quit(0)
	else:
		for f in failures:
			printerr("FAIL ", f)
		quit(1)
