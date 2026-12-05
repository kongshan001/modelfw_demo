extends SceneTree
# 纯逻辑平衡模拟：两条可行流派各跑 7 天，检查河灯会可达。
# 用法：godot --headless --path . -s tools/balance_sim.gd
# 末行 BALANCE_SIM_OK；JSON 写到 docs/balance_sim.json。

const SIM = preload("res://scripts/day_sim.gd")
const GD = preload("res://scripts/game_data.gd")

var _failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var routes := [
		{"name": "渡口鱼宴（桥头灯 + 渡口 L2）", "lamp": "bridge", "plan": {2: "ferry", 4: "room", 5: "stove"}},
		{"name": "营地甜点（营地灯 + 灶台/客房）", "lamp": "camp", "plan": {4: "room", 5: "stove"}},
	]
	var out: Array = []
	for r in routes:
		var res: Dictionary = _run_route(str(r["name"]), str(r["lamp"]), r["plan"])
		out.append(res)
		print("ROUTE %s -> festival=%s coins=%d rep=%d pass=%s" % [
			str(r["name"]), str(res["festival_result"]), int(res["coins"]), int(res["rep"]), str(res["pass"])])
		if not bool(res["pass"]):
			_failures.append(str(r["name"]))
	var report := {
		"generated": "2026-12-05",
		"task": "T-20261205-003",
		"rules": {"days": 7, "festival_rep": GD.FESTIVAL_REP, "festival_guests": GD.FESTIVAL_POOL},
		"routes": out,
		"pass": _failures.is_empty(),
	}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs"))
	var f := FileAccess.open("res://docs/balance_sim.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(report, "  "))
		f.close()
	if _failures.is_empty():
		print("BALANCE_SIM_OK")
		quit(0)
	else:
		for x in _failures:
			printerr("FAIL route ", x)
		quit(1)

func _run_route(name: String, lamp: String, plan: Dictionary) -> Dictionary:
	var sim = SIM.new()
	var days: Array = []
	for day in range(1, 8):
		var day_log: Dictionary = {"day": day, "upgrade": "", "served": 0, "income": 0}
		var guests: Array = _predicted_guests(sim, day, lamp)
		var dishes_needed: Array = []
		for gid in guests:
			var g: Dictionary = GD.guest(str(gid))
			var pick := ""
			for wid in g["want"]:
				if sim.recipe_unlocked(str(wid)):
					pick = str(wid)
					break
			if pick == "":
				pick = str(g["want"][0])
			dishes_needed.append(pick)
		# 先备菜：一道一道做，篮子自然腾空
		for rid in dishes_needed:
			if not _prepare_dish(sim, str(rid)):
				day_log["error"] = "dish " + str(rid)
		# 每天顺手备 3 柴（材料钱包，不占篮子）；灯油不足就向柳担补一份
		_gather_wood_to(sim, sim.wood + 3)
		if sim.oil_shop_unlocked and sim.oil <= 1:
			sim.buy_oil()
		# 黄昏挂灯，客人落座
		sim.phase = 2
		sim.phase_duration = 90.0
		sim.phase_time_left = 90.0
		if not sim.choose_lamp(lamp):
			day_log["error"] = "lamp"
		for g in sim.guests:
			g["state"] = "waiting"
			g["arrive_left"] = 0.0
		for i in range(sim.guests.size() - 1, -1, -1):
			if str(sim.guests[i]["state"]) == "waiting":
				sim.serve_guest(i)
		sim.end_dusk()
		day_log["served"] = sim.day_served
		day_log["income"] = sim.day_income
		day_log["rep"] = sim.rep
		day_log["coins"] = sim.coins
		day_log["wood"] = sim.wood
		if plan.has(day):
			var key2 := str(plan[day])
			if sim.buy_upgrade(key2):
				day_log["upgrade"] = key2
			else:
				day_log["error"] = "upgrade " + key2
		days.append(day_log)
		if day < 7:
			if not sim.start_next_day():
				day_log["error"] = "next_day"
				break
	var pass_ok: bool = sim.festival_result == "win" and sim.run_state == "won"
	if not pass_ok:
		printerr("route %s festival=%s rep=%d coins=%d" % [name, sim.festival_result, sim.rep, sim.coins])
	return {
		"name": name, "lamp": lamp, "plan": plan,
		"festival_result": sim.festival_result, "coins": sim.coins, "rep": sim.rep,
		"upgrades": sim.upgrades.duplicate(true), "days": days, "pass": pass_ok,
	}

func _predicted_guests(sim, day: int, lamp: String) -> Array:
	var pool: Array = GD.day_pool(day)
	if GD.is_festival(day) and not GD.FESTIVAL_LAMPS.has(lamp):
		pool = pool.filter(func(x): return str(x) != "popo")
	var cap: int = GD.guest_cap(sim.upgrades)
	if pool.size() > cap:
		var prio: Array = (GD.LAMP_SPOTS[lamp] as Dictionary).get("priority", [])
		pool.sort_custom(func(a, b):
			var ia: int = prio.find(str(a))
			var ib: int = prio.find(str(b))
			if ia < 0: ia = 99
			if ib < 0: ib = 99
			return ia < ib
		)
		pool = pool.slice(0, cap)
	return pool

func _prepare_dish(sim, rid: String) -> bool:
	var rec: Dictionary = GD.recipe(rid)
	var inputs: Dictionary = rec["inputs"]
	for k in inputs.keys():
		var need: int = int(inputs[k])
		var have: int = int(sim.basket.get(k, 0))
		if have < need:
			if not _gather_res(sim, str(k), need - have):
				return false
	if not sim.start_cook(rid):
		return false
	sim._tick_cook(60.0)
	return int(sim.dishes.get(rid, 0)) >= 1

func _gather_res(sim, res: String, count: int) -> bool:
	var got := 0
	for n in GD.NODES:
		if str(n["res"]) != res:
			continue
		var id := str(n["id"])
		while sim.node_charge(id) > 0 and got < count:
			if not sim.gather(id):
				return false
			got += 1
	return got >= count

func _gather_wood_to(sim, target: int) -> void:
	if sim.wood >= target:
		return
	for n in GD.NODES:
		if str(n["res"]) != "wood":
			continue
		var id := str(n["id"])
		while sim.node_charge(id) > 0 and sim.wood < target:
			sim.gather(id)
