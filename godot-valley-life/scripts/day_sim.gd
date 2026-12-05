extends RefCounted
# 纯逻辑层：资源/篮子/烹饪/客人/灯位/设施/日程/河灯会。
# 无 Node、无渲染依赖，供主场景、headless smoke 与 balance_sim 共用同一套规则。

const GD = preload("res://scripts/game_data.gd")

var day := 1
var phase := 0
var phase_time_left := 100.0
var phase_duration := 100.0
var coins := 10
var oil := 4
var wood := 2
var rep := 0
var basket: Dictionary = {}
var dishes: Dictionary = {}
var node_charges: Dictionary = {}
var upgrades: Dictionary = {"stove": 1, "room": 1, "ferry": 1}
var guests: Array[Dictionary] = []
var cook_queue: Array[Dictionary] = []
var cook_time_left := 0.0
var cook_total := 0.0
var lamp_spot := ""
var lamp_chosen := false
var lamp_none := false
var oil_shop_unlocked := false
var next_day_fish_bonus := 0
var fish_bonus_today := 0
var day_income := 0
var day_served := 0
var day_perfect := 0
var day_missed := 0
var day_tips := 0
var upgrades_bought_tonight := 0
var day_summary: Dictionary = {}
var festival_result := ""     # "" | "win" | "fail"
var run_state := "playing"    # "playing" | "won"
var events: Array[Dictionary] = []

func _init() -> void:
	reset()

func reset() -> void:
	day = 1
	phase = 0
	phase_duration = float(GD.PHASES[0]["duration"])
	phase_time_left = phase_duration
	coins = GD.COINS_START
	oil = GD.OIL_START
	wood = GD.WOOD_START
	rep = 0
	basket = {}
	for k in GD.FOOD_KEYS:
		basket[k] = 0
	dishes = {}
	for r in GD.RECIPES:
		dishes[str(r["id"])] = 0
	node_charges = {}
	upgrades = {"stove": 1, "room": 1, "ferry": 1}
	guests.clear()
	cook_queue.clear()
	cook_time_left = 0.0
	cook_total = 0.0
	lamp_spot = ""
	lamp_chosen = false
	lamp_none = false
	oil_shop_unlocked = false
	next_day_fish_bonus = 0
	fish_bonus_today = 0
	day_income = 0
	day_served = 0
	day_perfect = 0
	day_missed = 0
	day_tips = 0
	upgrades_bought_tonight = 0
	day_summary = {}
	festival_result = ""
	run_state = "playing"
	events.clear()
	_reset_nodes()

func restart() -> void:
	reset()
	_push_event({"type": "restart", "text": "重新开张 · 第 1 天"})

# ---------------------------------------------------------------- 查询

func phase_key() -> String:
	return str((GD.PHASES[phase] as Dictionary)["key"])

func phase_name() -> String:
	return str((GD.PHASES[phase] as Dictionary)["name"])

func weather() -> Dictionary:
	return GD.weather_for(day)

func clock_text() -> String:
	return GD.phase_clock(phase_key(), phase_time_left, phase_duration)

func basket_count() -> int:
	var n := 0
	for k in GD.FOOD_KEYS:
		n += int(basket.get(k, 0))
	return n

func guest_cap() -> int:
	return GD.guest_cap(upgrades)

func can_gather(res: String) -> bool:
	if GD.FOOD_KEYS.has(res) and basket_count() >= GD.BASKET_CAP:
		return false
	return true

func node_charge(id: String) -> int:
	return int(node_charges.get(id, 0))

func recipe_unlocked(id: String) -> bool:
	var r := GD.recipe(id)
	return not r.is_empty() and int(upgrades.get("stove", 1)) >= int(r["stove"])

func can_cook(id: String) -> bool:
	var r := GD.recipe(id)
	if r.is_empty() or not recipe_unlocked(id):
		return false
	if cook_queue.size() >= cook_capacity():
		return false
	var inputs: Dictionary = r["inputs"]
	for k in inputs.keys():
		if int(basket.get(k, 0)) < int(inputs[k]):
			return false
	return true

func cook_capacity() -> int:
	return GD.cook_capacity(upgrades)

func lamp_pos() -> Vector2:
	if lamp_spot == "" or lamp_spot == GD.LAMP_NONE:
		return Vector2.ZERO
	return (GD.LAMP_SPOTS[lamp_spot] as Dictionary)["pos"]

func all_guests_resolved() -> bool:
	for g in guests:
		if str(g.get("state", "")) != "leaving":
			return false
	return true

func festival_day() -> bool:
	return GD.is_festival(day)

func festival_progress() -> Dictionary:
	var need := GD.FESTIVAL_POOL.size()
	var ok := day_perfect
	if not guests.is_empty():
		ok = 0
		for g in guests:
			if bool(g.get("satisfied", false)):
				ok += 1
	return {"satisfied": ok, "need": need, "rep": rep, "rep_need": GD.FESTIVAL_REP}

# ---------------------------------------------------------------- 每日重置

func _reset_nodes() -> void:
	fish_bonus_today = 0
	if int(upgrades.get("ferry", 1)) >= 2:
		fish_bonus_today += 1
	if next_day_fish_bonus > 0:
		fish_bonus_today += next_day_fish_bonus
		next_day_fish_bonus = 0
	for n in GD.NODES:
		var base := int(n["charges"])
		if str(n["res"]) == "fish":
			base += fish_bonus_today
		node_charges[str(n["id"])] = base

# ---------------------------------------------------------------- 采集 / 烹饪

func gather(node_id: String) -> bool:
	var node := _node(node_id)
	if node.is_empty():
		_push_event({"type": "no_node", "text": "这里没有可采的东西"})
		return false
	if node_charge(node_id) <= 0:
		_push_event({"type": "depleted", "text": "%s 今天采完了，明天再来" % str(node["name"])})
		return false
	var res := str(node["res"])
	if not can_gather(res):
		_push_event({"type": "basket_full", "text": "篮子满了（6/6）：先做菜或留到明天"})
		return false
	node_charges[node_id] = node_charge(node_id) - 1
	if GD.FOOD_KEYS.has(res):
		basket[res] = int(basket.get(res, 0)) + 1
	else:
		wood += 1
	_push_event({
		"type": "gather", "res": res, "node": node_id,
		"text": "+1 %s（篮子 %d/%d）" % [str((GD.RESOURCES[res] as Dictionary)["name"]), basket_count(), GD.BASKET_CAP],
	})
	return true

func start_cook(id: String) -> bool:
	if not can_cook(id):
		var r := GD.recipe(id)
		var why := "现在做不了这道菜"
		if r.is_empty():
			why = "未知菜谱"
		elif not recipe_unlocked(id):
			why = "需要先把灶台升到 L2"
		elif cook_queue.size() >= cook_capacity():
			why = "锅还占着（排队 %d/%d）" % [cook_queue.size(), cook_capacity()]
		else:
			why = "食材不够：%s" % _inputs_text(GD.recipe(id)["inputs"])
		_push_event({"type": "cook_fail", "text": why})
		return false
	var rec := GD.recipe(id)
	var inputs: Dictionary = rec["inputs"]
	for k in inputs.keys():
		basket[k] = int(basket.get(k, 0)) - int(inputs[k])
	cook_queue.append({"id": id, "time": GD.cook_time(upgrades)})
	if cook_queue.size() == 1:
		cook_time_left = float(cook_queue[0]["time"])
		cook_total = cook_time_left
	_push_event({
		"type": "cook_start", "id": id,
		"text": "开火：%s（%d 秒）" % [str(rec["name"]), int(round(GD.cook_time(upgrades)))],
	})
	return true

func _tick_cook(dt: float) -> void:
	if cook_queue.is_empty():
		return
	cook_time_left -= dt
	if cook_time_left > 0.0:
		return
	var done: Dictionary = cook_queue.pop_front()
	var id := str(done["id"])
	dishes[id] = int(dishes.get(id, 0)) + 1
	_push_event({
		"type": "cook_done", "id": id,
		"text": "%s 出锅了" % str(GD.recipe(id)["name"]),
	})
	if not cook_queue.is_empty():
		cook_time_left = float(cook_queue[0]["time"])
		cook_total = cook_time_left
	else:
		cook_time_left = 0.0
		cook_total = 0.0

# ---------------------------------------------------------------- 灯位 / 客人

func choose_lamp(spot: String) -> bool:
	if phase != 2:
		_push_event({"type": "lamp_wrong_time", "text": "灯要等黄昏再挂"})
		return false
	if lamp_chosen:
		_push_event({"type": "lamp_already", "text": "今晚的灯已经挂好了"})
		return false
	if spot == GD.LAMP_NONE:
		lamp_none = true
		lamp_chosen = true
		lamp_spot = GD.LAMP_NONE
		rep = clampi(rep - 1, 0, GD.REP_MAX)
		_push_event({"type": "lamp_none", "text": "今晚不挂灯：省下灯油，但只来 1 位客人，口碑 −1"})
		_spawn_guests()
		return true
	if not GD.LAMP_SPOTS.has(spot):
		return false
	if oil <= 0:
		_push_event({"type": "no_oil", "text": "灯油空了：找柳担买油，或今晚不挂灯"})
		return false
	oil -= 1
	lamp_spot = spot
	lamp_chosen = true
	var def: Dictionary = GD.LAMP_SPOTS[spot]
	_push_event({
		"type": "lamp_lit", "spot": spot,
		"text": "挂灯 · %s（灯油 −1）：%s" % [str(def["name"]), str(def["desc"])],
	})
	_spawn_guests()
	return true

func _spawn_guests() -> void:
	guests.clear()
	var pool: Array = GD.day_pool(day)
	if lamp_spot == GD.LAMP_NONE:
		pool = [pool[0]]
	elif GD.is_festival(day):
		if not GD.FESTIVAL_LAMPS.has(lamp_spot):
			pool = pool.filter(func(x): return str(x) != "popo")
	var cap := guest_cap()
	if pool.size() > cap:
		var prio: Array = (GD.LAMP_SPOTS.get(lamp_spot, {}) as Dictionary).get("priority", [])
		pool.sort_custom(func(a, b):
			var ia: int = prio.find(str(a))
			var ib: int = prio.find(str(b))
			if ia < 0: ia = 99
			if ib < 0: ib = 99
			return ia < ib
		)
		pool = pool.slice(0, cap)
	var delays := [2.0, 6.5, 11.0]
	for i in pool.size():
		var gid := str(pool[i])
		var gd := GD.guest(gid).duplicate(true)
		var patience := float(gd["patience"])
		if int(upgrades.get("room", 1)) >= 2:
			patience += GD.ROOM_PATIENCE_BONUS
		var delay := float(delays[mini(i, delays.size() - 1)])
		var g := {
			"id": gid, "name": str(gd["name"]), "short": str(gd["short"]),
			"want": (gd["want"] as Array).duplicate(), "pay": int(gd["pay"]), "tip": int(gd["tip"]),
			"rep": int(gd["rep"]), "coat": str(gd["coat"]), "scarf": str(gd["scarf"]),
			"hat": str(gd["hat"]), "pack": str(gd["pack"]),
			"patience_max": patience, "patience": patience,
			"arrive_total": delay, "arrive_left": delay,
			"state": "walking", "leave_left": 0.0, "seat": i,
			"satisfied": false, "served_dish": "", "paid": 0,
		}
		guests.append(g)
	_push_event({"type": "guests_spawn", "count": guests.size(), "text": "今晚 %d 位客人过桥而来" % guests.size()})

func _tick_guests(dt: float) -> void:
	if phase != 2:
		return
	for i in range(guests.size() - 1, -1, -1):
		var g: Dictionary = guests[i]
		var st := str(g["state"])
		if st == "walking":
			g["arrive_left"] = maxf(0.0, float(g["arrive_left"]) - dt)
			if float(g["arrive_left"]) <= 0.0:
				g["state"] = "waiting"
				_push_event({"type": "guest_arrive", "index": i, "id": str(g["id"]), "text": "%s 坐下了：想吃 %s" % [str(g["short"]), _want_text(g)]})
		elif st == "waiting":
			g["patience"] = maxf(0.0, float(g["patience"]) - dt)
			if float(g["patience"]) <= 0.0:
				_timeout_guest(i)
		elif st == "leaving":
			g["leave_left"] = maxf(0.0, float(g["leave_left"]) - dt)
			if float(g["leave_left"]) <= 0.0:
				guests.remove_at(i)

func _timeout_guest(i: int) -> void:
	var g: Dictionary = guests[i]
	if str(g["state"]) == "leaving":
		return
	g["state"] = "leaving"
	g["leave_left"] = 2.6
	g["satisfied"] = false
	rep = clampi(rep - 2, 0, GD.REP_MAX)
	day_missed += 1
	_push_event({"type": "guest_timeout", "index": i, "id": str(g["id"]), "text": "%s 等太久，走了：口碑 −2" % str(g["short"])})

func serve_guest(i: int) -> Dictionary:
	if i < 0 or i >= guests.size():
		return {"ok": false, "reason": "no_guest"}
	var g: Dictionary = guests[i]
	if str(g["state"]) != "waiting":
		_push_event({"type": "serve_fail", "text": "%s 还没坐下或已经离开" % str(g["short"])})
		return {"ok": false, "reason": "not_waiting"}
	var match_id := ""
	for wid in g["want"]:
		if int(dishes.get(str(wid), 0)) > 0:
			match_id = str(wid)
			break
	var any_id := ""
	if match_id == "":
		for r in GD.RECIPES:
			var rid := str(r["id"])
			if int(dishes.get(rid, 0)) > 0:
				any_id = rid
				break
	if match_id == "" and any_id == "":
		_push_event({"type": "no_dish", "text": "没有成品菜：先去灶台做一道"})
		return {"ok": false, "reason": "no_dish"}
	var perfect := match_id != ""
	var served := match_id if perfect else any_id
	dishes[served] = int(dishes.get(served, 0)) - 1
	var rec := GD.recipe(served)
	var pay := int(g["pay"])
	var tip := 0
	var price_note: Array[String] = []
	if perfect:
		tip = int(g["tip"])
		if lamp_spot != "" and lamp_spot != GD.LAMP_NONE:
			var lamp: Dictionary = GD.LAMP_SPOTS.get(lamp_spot, {})
			if bool(lamp.has("all_tip")):
				tip += int(lamp["all_tip"])
				price_note.append("营地小费 +%d" % int(lamp["all_tip"]))
			if lamp.has("tip_types") and (lamp["tip_types"] as Array).has(str(g["id"])):
				tip += int(lamp["tip"])
				price_note.append("商旅小费 +%d" % int(lamp["tip"]))
			if lamp.has("fish_bonus") and _recipe_has_fish(served):
				pay += int(lamp["fish_bonus"])
				price_note.append("渡口鱼价 +%d" % int(lamp["fish_bonus"]))
				if int(upgrades.get("ferry", 1)) >= 2:
					pay += 1
					price_note.append("渡口 L2 +1")
		elif lamp_spot == GD.LAMP_NONE:
			pass
	else:
		pay = int(round(float(g["pay"]) * 0.6))
		price_note.append("不是想吃的菜：60% 价")
	if int(upgrades.get("ferry", 1)) >= 2 and _recipe_has_fish(served) and lamp_spot != "ferry":
		pay += 1
		price_note.append("渡口 L2 鱼价 +1")
	coins += pay + tip
	day_income += pay + tip
	day_tips += tip
	day_served += 1
	if perfect:
		day_perfect += 1
	g["satisfied"] = perfect
	g["served_dish"] = served
	g["paid"] = pay + tip
	g["state"] = "leaving"
	g["leave_left"] = 3.0
	if perfect:
		rep = clampi(rep + int(g["rep"]), 0, GD.REP_MAX)
	if str(g["id"]) == "liudan" and perfect:
		oil_shop_unlocked = true
	if str(g["id"]) == "shenlou" and perfect:
		next_day_fish_bonus = 1
	var txt := "%s 吃了 %s：+%d 钱" % [str(g["short"]), str(rec["name"]), pay + tip]
	if tip > 0:
		txt += "（小费 %d）" % tip
	if perfect:
		txt += " · 口碑 +%d" % int(g["rep"])
	if not price_note.is_empty():
		txt += " · " + " / ".join(price_note)
	_push_event({"type": "serve", "index": i, "id": str(g["id"]), "perfect": perfect, "paid": pay + tip, "text": txt})
	return {"ok": true, "perfect": perfect, "paid": pay + tip, "dish": served}

func _want_text(g: Dictionary) -> String:
	var names: Array[String] = []
	for wid in g["want"]:
		names.append(str(GD.recipe(str(wid)).get("name", wid)))
	return " / ".join(names)

func _recipe_has_fish(id: String) -> bool:
	var r := GD.recipe(id)
	if r.is_empty():
		return false
	return (r["inputs"] as Dictionary).has("fish")

# ---------------------------------------------------------------- 设施 / 灯油

func buy_upgrade(key: String) -> bool:
	if phase != 3 or run_state != "playing":
		_push_event({"type": "upgrade_wrong_time", "text": "设施只能在夜里升级"})
		return false
	if not GD.UPGRADES.has(key):
		return false
	if int(upgrades.get(key, 1)) >= 2:
		_push_event({"type": "upgrade_max", "text": "%s 已经是 L2（MVP 上限）" % str(GD.UPGRADES[key]["name"])})
		return false
	if upgrades_bought_tonight >= 1:
		_push_event({"type": "upgrade_limit", "text": "今晚已经升过一次了，留点钱明天用"})
		return false
	var cost: Dictionary = GD.UPGRADES[key]["cost"]
	if coins < int(cost["coins"]) or wood < int(cost["wood"]):
		_push_event({"type": "upgrade_poor", "text": "资源不够：%s" % GD.fmt_cost(cost)})
		return false
	coins -= int(cost["coins"])
	wood -= int(cost["wood"])
	upgrades[key] = 2
	upgrades_bought_tonight += 1
	_push_event({"type": "upgrade", "key": key, "text": "%s 升到 L2：%s" % [str(GD.UPGRADES[key]["name"]), str(GD.UPGRADES[key]["desc"])]})
	if key == "room":
		_push_event({"type": "room_unlock", "text": "明晚开始可坐 3 位客人（耐心 +5s）"})
	return true

func buy_oil() -> bool:
	if not oil_shop_unlocked:
		_push_event({"type": "oil_locked", "text": "柳担还没来过：先招待她一次"})
		return false
	if oil >= GD.OIL_MAX:
		_push_event({"type": "oil_full", "text": "灯油已经到上限（%d）" % GD.OIL_MAX})
		return false
	if coins < GD.OIL_PRICE:
		_push_event({"type": "oil_poor", "text": "铜钱不够：灯油 %d 钱/份" % GD.OIL_PRICE})
		return false
	coins -= GD.OIL_PRICE
	oil += 1
	_push_event({"type": "oil_buy", "text": "向柳担买灯油：−%d 钱，油 %d/%d" % [GD.OIL_PRICE, oil, GD.OIL_MAX]})
	return true

# ---------------------------------------------------------------- 时间 / 日程

func update(dt: float) -> void:
	if run_state == "won":
		return
	_tick_cook(dt)
	_tick_guests(dt)
	if phase >= 3:
		return
	phase_time_left -= dt
	if phase_time_left <= 0.0:
		advance_phase()

func advance_phase() -> void:
	if run_state == "won":
		return
	if phase == 0:
		_enter_phase(1)
	elif phase == 1:
		_enter_phase(2)
	elif phase == 2:
		_finish_dusk()
		_enter_phase(3)
		_evaluate_festival()

func skip_to_dusk() -> void:
	if run_state != "playing":
		return
	if phase == 0 or phase == 1:
		_enter_phase(2)
		_push_event({"type": "skip_dusk", "text": "收工：天快黑了，先挂灯待客"})

func end_dusk() -> void:
	if phase == 2:
		_finish_dusk()
		_enter_phase(3)
		_evaluate_festival()

func _enter_phase(p: int) -> void:
	phase = clampi(p, 0, 3)
	phase_duration = float((GD.PHASES[phase] as Dictionary)["duration"])
	phase_time_left = phase_duration
	_push_event({"type": "phase", "phase": phase_key(), "name": phase_name(), "text": "进入%s · %s" % [phase_name(), clock_text()]})
	if phase == 3:
		upgrades_bought_tonight = 0
		_build_summary()

func _finish_dusk() -> void:
	if phase != 2:
		return
	if not lamp_chosen:
		rep = clampi(rep - 1, 0, GD.REP_MAX)
		_push_event({"type": "dark_night", "text": "整晚没挂灯：只留一盏灶火，口碑 −1"})
	for i in range(guests.size() - 1, -1, -1):
		var g: Dictionary = guests[i]
		var st := str(g["state"])
		if st == "waiting" or st == "walking":
			_timeout_guest(i)
	guests.clear()

func _build_summary() -> void:
	day_summary = {
		"day": day, "income": day_income, "served": day_served, "perfect": day_perfect, "missed": day_missed,
		"tips": day_tips, "rep": rep, "coins": coins, "oil": oil, "wood": wood,
		"festival": GD.is_festival(day), "festival_result": festival_result,
	}
	_push_event({"type": "night", "text": "第 %d 天收摊：今日 +%d 钱，口碑 %d" % [day, day_income, rep]})

func _evaluate_festival() -> void:
	if not GD.is_festival(day):
		return
	var ok := day_perfect
	var all_satisfied := ok >= GD.FESTIVAL_POOL.size()
	var rep_ok := rep >= GD.FESTIVAL_REP
	festival_result = "win" if (all_satisfied and rep_ok) else "fail"
	if festival_result == "win":
		run_state = "won"
		_push_event({"type": "festival_win", "text": "河灯会成了！口碑 %d · 三位客人都满意" % rep})
	else:
		_push_event({"type": "festival_fail", "text": "河灯会没过：满意 %d/%d，口碑 %d/%d；明天补办" % [ok, GD.FESTIVAL_POOL.size(), rep, GD.FESTIVAL_REP]})
	day_summary["festival_result"] = festival_result

func start_next_day() -> bool:
	if phase != 3 or run_state == "won":
		return false
	# 锅里还没出锅的菜：跨夜完成，避免损失已投入的食材
	while not cook_queue.is_empty():
		var done: Dictionary = cook_queue.pop_front()
		var id := str(done["id"])
		dishes[id] = int(dishes.get(id, 0)) + 1
		_push_event({"type": "cook_done", "id": id, "text": "%s 出锅了（隔夜）" % str(GD.recipe(id)["name"])})
	cook_time_left = 0.0
	cook_total = 0.0
	day += 1
	phase = 0
	phase_duration = float(GD.PHASES[0]["duration"])
	phase_time_left = phase_duration
	guests.clear()
	lamp_spot = ""
	lamp_chosen = false
	lamp_none = false
	day_income = 0
	day_served = 0
	day_perfect = 0
	day_missed = 0
	day_tips = 0
	upgrades_bought_tonight = 0
	day_summary = {}
	festival_result = ""
	_reset_nodes()
	_push_event({"type": "day", "day": day, "text": "第 %d 天 · %s" % [day, GD.day_info(day)["title"]]})
	return true

# ---------------------------------------------------------------- 事件 / 状态

func _push_event(e: Dictionary) -> void:
	events.append(e)

func take_events() -> Array:
	var out := events.duplicate(true)
	events.clear()
	return out

func _node(id: String) -> Dictionary:
	for n in GD.NODES:
		if str(n["id"]) == id:
			return n
	return {}

func _inputs_text(inputs: Dictionary) -> String:
	var parts: Array[String] = []
	for k in inputs.keys():
		parts.append("%s×%d" % [str((GD.RESOURCES[k] as Dictionary)["name"]), int(inputs[k])])
	return "、".join(parts)

func info_text() -> String:
	var info: Dictionary = GD.day_info(day)
	return str(info.get("goal", ""))

func get_state() -> Dictionary:
	var guest_state: Array = []
	for g in guests:
		guest_state.append(g.duplicate(true))
	return {
		"day": day, "phase": phase, "phase_key": phase_key(), "phase_name": phase_name(),
		"time_left": phase_time_left, "duration": phase_duration, "clock": clock_text(),
		"weather": weather(), "goal": info_text(), "hint": str(GD.day_info(day).get("hint", "")),
		"coins": coins, "oil": oil, "wood": wood, "rep": rep,
		"basket": basket.duplicate(true), "basket_count": basket_count(), "basket_cap": GD.BASKET_CAP,
		"dishes": dishes.duplicate(true), "node_charges": node_charges.duplicate(true),
		"upgrades": upgrades.duplicate(true), "guests": guest_state,
		"guests_resolved": all_guests_resolved(),
		"lamp_spot": lamp_spot, "lamp_chosen": lamp_chosen, "lamp_none": lamp_none,
		"cook_queue": cook_queue.duplicate(true), "cook_time_left": cook_time_left, "cook_total": cook_total,
		"cook_capacity": cook_capacity(), "cook_time": GD.cook_time(upgrades),
		"oil_shop_unlocked": oil_shop_unlocked, "oil_price": GD.OIL_PRICE, "oil_max": GD.OIL_MAX,
		"day_income": day_income, "day_served": day_served, "day_perfect": day_perfect, "day_missed": day_missed, "day_tips": day_tips,
		"upgrades_bought_tonight": upgrades_bought_tonight,
		"day_summary": day_summary.duplicate(true),
		"festival": GD.is_festival(day), "festival_result": festival_result,
		"festival_progress": festival_progress(),
		"run_state": run_state,
		"fish_bonus_today": fish_bonus_today,
	}
