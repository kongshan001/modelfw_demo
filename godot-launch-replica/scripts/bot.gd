extends Node
## 自动试玩机器人：与玩家共用同一套交互 API（走位 + E 互动 + 射鱼 + 烹饪），
## 用于真实 GPU 全程 autoplay 验收与演示。优先级：上菜 > 补做客人要的菜 > 擦桌 > 备货 > 采集。

var main
var player
var sim
var world

var _decide := 0.0
var _wait := 0.0
var _pending := {}
var _move_time := 0.0
var _target_pos := Vector3.ZERO


func setup(p_main) -> void:
	main = p_main
	player = main.player
	sim = main.sim
	world = main.world


func _process(dt: float) -> void:
	if sim == null or sim.state != "playing":
		return
	_wait -= dt
	if player.bot_has_target:
		_move_time += dt
		if player.bot_arrived():
			player.bot_stop()
			_move_time = 0.0
			_perform_pending()
		elif _move_time > 9.0:
			# 自动演示防卡死：直接落到目标附近（仅 bot 路径使用）
			player.position = _target_pos + Vector3(0.6, 0, 0.6)
			player.bot_stop()
			_move_time = 0.0
			_perform_pending()
		return
	if _wait > 0.0:
		return
	_decide -= dt
	if _decide > 0.0:
		return
	_decide = 0.3
	_plan()


func _waiting_guests() -> Array:
	var out: Array = []
	for g in main.guests:
		if is_instance_valid(g) and g.state == "ordering":
			out.append(g)
	out.sort_custom(func(a, b): return a.patience < b.patience)
	return out


func _plan() -> void:
	if sim.hunger < 34.0 and sim.total_dishes() > 0:
		player.eat_now()
		_wait = 0.5
		return

	var waiting := _waiting_guests()
	# 1) 有现成菜 → 上菜
	for g in waiting:
		if sim.dish_count(g.order_id) > 0:
			_go_to(g.table, {"kind": "serve"})
			return
	# 2) 擦桌
	for t in world.tables:
		if t.state == "dirty" and waiting.is_empty():
			_go_to(t, {"kind": "clean"})
			return
	# 3) 客人要的菜缺食材 → 烹饪或采集
	for g in waiting:
		if sim.dish_count(g.order_id) > 0:
			continue
		if sim.can_cook(g.order_id):
			_go_to(world.cooking, {"kind": "cook", "recipe": g.order_id})
			return
		if _gather_for(g.order_id):
			return
	# 4) 有可做的菜就备着
	if sim.total_dishes() < 2:
		for id in ["fish", "platter", "soup"]:
			if sim.can_cook(id):
				_go_to(world.cooking, {"kind": "cook", "recipe": id})
				return
	# 5) 采集/浇水/收蛋/钓鱼
	if _gather_loose():
		return
	# 6) 无事可做 → 回露台
	if player.bot_arrived() or not player.bot_has_target:
		_go_to_point(Vector3(0.4, 0.34, 0.8), {"kind": "idle"})
		_wait = 0.8


func _gather_for(order_id: String) -> bool:
	var need: Dictionary = InnSim.RECIPES[order_id]["ingredients"]
	for ing in need:
		if sim.ingredient_count(ing) >= int(need[ing]):
			continue
		if _find_source(ing):
			return true
	return false


func _gather_loose() -> bool:
	var priority := ["egg", "fish", "herb", "radish", "tomato"]
	for ing in priority:
		if sim.ingredient_count(ing) <= 2:
			if _find_source(ing):
				return true
	# 收所有成熟作物 / 给未浇水的菜地浇水
	for p in world.plots:
		if p.is_ready():
			_go_to(p, {"kind": "plot"})
			return true
	for p in world.plots:
		if p.needs_water():
			_go_to(p, {"kind": "plot"})
			return true
	if world.coop.is_available():
		_go_to(world.coop, {"kind": "coop"})
		return true
	for h in world.herbs:
		if h.is_available():
			_go_to(h, {"kind": "herb"})
			return true
	for f in world.fish_spots:
		if f.is_alive():
			_go_fish(f)
			return true
	return false


func _find_source(ing: String) -> bool:
	match ing:
		"radish", "tomato":
			for p in world.plots:
				if p.crop_kind == ing and p.is_ready():
					_go_to(p, {"kind": "plot"})
					return true
			for p in world.plots:
				if p.crop_kind == ing and p.needs_water():
					_go_to(p, {"kind": "plot"})
					return true
		"herb":
			for h in world.herbs:
				if h.is_available():
					_go_to(h, {"kind": "herb"})
					return true
		"egg":
			if world.coop.is_available():
				_go_to(world.coop, {"kind": "coop"})
				return true
		"fish":
			for f in world.fish_spots:
				if f.is_alive():
					_go_fish(f)
					return true
	return false


func _go_to(node, pending: Dictionary) -> void:
	if node == null:
		return
	var target: Vector3 = node.global_position
	var toward := Vector3(0.3, player.position.y, 0.6) - target
	toward.y = 0.0
	if toward.length() < 0.01:
		toward = Vector3(0, 0, 1)
	var stop := target + toward.normalized() * 1.15
	stop.y = player.position.y
	_target_pos = stop
	_pending = pending
	_pending["node"] = node
	player.bot_move_to(stop)


func _go_to_point(pos: Vector3, pending: Dictionary) -> void:
	_target_pos = pos
	_pending = pending
	player.bot_move_to(pos)


func _go_fish(spot) -> void:
	var fish_pos: Vector3 = spot.get_fish_position()
	var flat := Vector2(fish_pos.x, fish_pos.z)
	var shore := flat.normalized() * 5.9
	var stop := Vector3(shore.x, player.position.y, shore.y)
	_target_pos = stop
	_pending = {"kind": "fish", "node": spot}
	player.bot_move_to(stop)


func _perform_pending() -> void:
	if _pending.is_empty():
		return
	var kind: String = _pending.get("kind", "idle")
	var node = _pending.get("node", null)
	match kind:
		"serve", "clean", "plot", "herb", "coop":
			if node != null and is_instance_valid(node) and node.is_available():
				node.interact(player)
			_wait = 0.5
		"cook":
			main.bot_cook(_pending.get("recipe", "soup"))
			_wait = 0.6
		"fish":
			if node != null and is_instance_valid(node) and node.is_alive():
				player.bot_shoot_at(node.get_fish_position())
			_wait = 0.9
		_:
			_wait = 1.0
	_pending = {}
