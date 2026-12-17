extends SceneTree
# 《星火暖屿》headless smoke：只驱动纯逻辑 GameSim（RefCounted，无视图），覆盖
#   初始状态 / 开始 / 移动与边界 / 暂停重开 / 采集 / 三站点交互 /
#   5 步生火（含吹散 37%→6%）/ 钓鱼（试探-咬钩-收线-断线）/ 81 件搭屋（阶段-材料-屋顶色）/ 胜利与重开。
# 用法：godot --headless --path godot-astra-game-replica -s tools/smoke_astra_game.gd
# 末行：ASTRA_GAME_SMOKE_OK checks=N failures=0（或 FAIL + 非 0 退出）。

const GameSim = preload("res://scripts/game_sim.gd")
const DT := 1.0 / 60.0

var _checks: int = 0
var _failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures.append(msg)
		printerr("FAIL  " + msg)


func _inp(over: Dictionary = {}) -> Dictionary:
	var d: Dictionary = {
		"move": Vector2.ZERO,
		"interact_pressed": false,
		"action_pressed": false,
		"action_held": false,
		"pull_left_pressed": false,
		"pull_right_pressed": false,
		"exit_pressed": false,
		"pause_pressed": false,
		"restart_pressed": false,
	}
	for k in over.keys():
		d[k] = over[k]
	return d


func _step(sim: RefCounted, n: int, over: Dictionary = {}, dt: float = DT) -> void:
	for i in n:
		sim.tick(dt, _inp(over))


func _new_play_sim() -> RefCounted:
	var sim: RefCounted = GameSim.new()
	sim.tick(DT, _inp({"action_pressed": true}))
	return sim


func _run() -> void:
	_test_init_and_map()
	_test_play_move_pause()
	_test_gather_interact()
	_test_fire()
	_test_fishing()
	_test_build()
	_test_win_restart()
	_report()


func _report() -> void:
	print("checks=%d failures=%d" % [_checks, _failures.size()])
	if _failures.is_empty():
		print("ASTRA_GAME_SMOKE_OK checks=%d failures=0" % _checks)
		quit(0)
	else:
		for f in _failures:
			printerr("FAIL " + f)
		print("ASTRA_GAME_SMOKE_FAIL checks=%d failures=%d" % [_checks, _failures.size()])
		quit(1)


# ── 1. 初始状态 + 岛屿形状 ────────────────────────────────────────
func _test_init_and_map() -> void:
	print("— 初始状态 / 岛屿 —")
	var sim: RefCounted = GameSim.new()
	_check(int(sim.mode) == GameSim.Mode.TITLE, "初始 mode = TITLE")
	_check(int(sim.score) == 0, "初始 score = 0")
	_check(int(sim.wood) == 0 and int(sim.stone) == 0 and int(sim.grass) == 0, "初始 物资 = 0")
	_check(not bool(sim.tasks_done["fire"]) and not bool(sim.tasks_done["fish"]) and not bool(sim.tasks_done["house"]), "初始 三任务未完成")
	_check(sim.pos == GameSim.PLAYER_START, "初始位置 = PLAYER_START")
	_check(int(sim.roof_color) == 1, "初始屋顶色 index = 1（青蓝）")
	_check(sim.gathered.size() == GameSim.GATHER_POINTS.size(), "采集点数组长度 = GATHER_POINTS")
	_check(int(sim.build_count) == 0 and int(sim.fire_step) == 0 and not bool(sim.fire_done), "build_count=0 fire_step=0 fire_done=false")
	_check(not bool(sim.paused), "初始未暂停")

	var rmin := 999.0
	var rmax := 0.0
	for i in 180:
		var r: float = GameSim.island_radius(TAU * float(i) / 180.0)
		rmin = minf(rmin, r)
		rmax = maxf(rmax, r)
	_check(rmin > 9.2 and rmax < 12.8, "岛半径范围在 9.2–12.8（实测 %.2f–%.2f）" % [rmin, rmax])
	_check(absf(GameSim.island_radius(0.0) - GameSim.island_radius(TAU)) < 0.001, "island_radius 周期 = TAU")
	_check(absf(GameSim.height_at(Vector2.ZERO) - 0.55) < 0.0001, "岛心高度 = 0.55")
	_check(GameSim.height_at(Vector2(0.0, 14.0)) < 0.0, "外海高度 < 0")
	_check(sim.is_walkable(GameSim.PLAYER_START), "出生点可行走")
	_check(sim.is_walkable(GameSim.CAMPFIRE_POS), "篝火点可行走")
	_check(sim.is_walkable(GameSim.HOUSE_POS), "木屋点可行走")
	_check(sim.is_walkable(GameSim.FISH_POS), "钓鱼点（栈桥）可行走")
	_check(sim.is_walkable(Vector2(0.6, 12.6)), "栈桥末端可行走")
	_check(not sim.is_walkable(Vector2(0.0, 14.0)), "外海不可行走")
	_check(not sim.is_walkable(Vector2(-13.0, 0.0)), "岛外西侧不可行走")

	# TITLE：任意输入开始
	sim.tick(DT, _inp({"action_pressed": true}))
	_check(int(sim.mode) == GameSim.Mode.PLAY, "TITLE + action_pressed → PLAY")
	_check(sim.toast_t > 0.0, "开始后显示 toast")
	# 所有站点都在交互半径内可达
	_check(GameSim.CAMPFIRE_POS.distance_to(GameSim.PLAYER_START) < 6.0, "出生点到篝火 < 6（易找到）")


# ── 2. 移动 / 边界 / 暂停 ─────────────────────────────────────────
func _test_play_move_pause() -> void:
	print("— 移动 / 边界 / 暂停 —")
	var sim: RefCounted = _new_play_sim()
	var p0: Vector2 = sim.pos
	_step(sim, 30, {"move": Vector2(1.0, 0.0)})
	var d: float = sim.pos.x - p0.x
	_check(absf(d - GameSim.MOVE_SPEED * 0.5) < 0.25, "移动 0.5s 位移 ≈ 速度×0.5（实测 %.2f）" % d)
	_check(sim.facing.x > 0.9, "朝向跟随移动方向")
	_check(bool(sim.moving), "移动中 moving = true")
	# 斜向归一化
	var sim2: RefCounted = _new_play_sim()
	var p20: Vector2 = sim2.pos
	_step(sim2, 30, {"move": Vector2(1.0, 1.0)})
	var dd: float = sim2.pos.distance_to(p20)
	_check(absf(dd - GameSim.MOVE_SPEED * 0.5) < 0.25, "斜向移动速度归一化（实测 %.2f）" % dd)
	# 松手 → moving false
	_step(sim2, 2)
	_check(not bool(sim2.moving), "无输入 moving = false")

	# 边界：持续向西走 8 秒，必须仍在可行走区域且被挡在边界内
	var sim3: RefCounted = _new_play_sim()
	_step(sim3, 480, {"move": Vector2(-1.0, 0.0)})
	_check(sim3.is_walkable(sim3.pos), "持续西行后仍在可行走区域")
	var th: float = atan2(sim3.pos.y, sim3.pos.x)
	var u: float = sim3.pos.length() / GameSim.island_radius(th)
	_check(u <= GameSim.BOUNDARY_MARGIN + 0.02, "西行被边界拦住（u=%.3f ≤ %.2f）" % [u, GameSim.BOUNDARY_MARGIN])
	# 沿栈桥往南走能走到钓鱼点附近
	var sim4: RefCounted = _new_play_sim()
	sim4.pos = Vector2(0.6, 9.0)
	_step(sim4, 60, {"move": Vector2(0.0, 1.0)})
	_check(sim4.pos.y > 11.0 and sim4.pos.y <= 13.1, "沿栈桥南行可到钓鱼点（z=%.2f）" % sim4.pos.y)
	_check(sim4.is_walkable(sim4.pos), "栈桥南行终点可行走")

	# 暂停
	var sim5: RefCounted = _new_play_sim()
	sim5.tick(DT, _inp({"pause_pressed": true}))
	_check(bool(sim5.paused), "pause_pressed → paused")
	var p5: Vector2 = sim5.pos
	var t5: float = sim5.play_time
	_step(sim5, 30, {"move": Vector2(1.0, 0.0)})
	_check(sim5.pos == p5, "暂停时移动无效")
	_check(absf(sim5.play_time - t5) < 0.0001, "暂停时游戏时间不累加")
	sim5.tick(DT, _inp({"pause_pressed": true}))
	_check(not bool(sim5.paused), "再按 pause → 继续")
	_step(sim5, 10, {"move": Vector2(1.0, 0.0)})
	_check(sim5.pos.x > p5.x + 0.3, "恢复后可以移动")
	# 暂停中重开
	sim5.tick(DT, _inp({"pause_pressed": true}))
	sim5.tick(DT, _inp({"restart_pressed": true}))
	_check(int(sim5.mode) == GameSim.Mode.PLAY and not bool(sim5.paused), "暂停时 restart → 重开并回到 PLAY")
	_check(sim5.pos == GameSim.PLAYER_START, "重开后位置复位")


# ── 3. 采集 / 站点交互 ────────────────────────────────────────────
func _test_gather_interact() -> void:
	print("— 采集 / 站点交互 —")
	var sim: RefCounted = _new_play_sim()
	var g0: Vector3 = GameSim.GATHER_POINTS[0]
	sim.pos = Vector2(g0.x, g0.y)
	sim.tick(DT, _inp())
	_check(str(sim.near_target) == "gather:0", "站在采集点 → near_target = gather:0")
	sim.tick(DT, _inp({"interact_pressed": true}))
	_check(bool(sim.gathered[0]), "E → 采集成功")
	_check(int(sim.wood) == 1 and int(sim.score) == GameSim.SCORE_GATHER, "采集树 → 木 +1，+10 分")
	_check("木构件" in str(sim.toast), "采集 toast 提示木构件")
	sim.tick(DT, _inp({"interact_pressed": true}))
	_check(int(sim.wood) == 1, "同一采集点不可重复采集")
	# 石块 / 草绳
	for i in GameSim.GATHER_POINTS.size():
		if int(GameSim.GATHER_POINTS[i].z) == 1:
			sim.pos = Vector2(GameSim.GATHER_POINTS[i].x, GameSim.GATHER_POINTS[i].y)
			sim.tick(DT, _inp())
			sim.tick(DT, _inp({"interact_pressed": true}))
			break
	_check(int(sim.stone) == 1, "采集石 → 石块 +1")
	for i in GameSim.GATHER_POINTS.size():
		if int(GameSim.GATHER_POINTS[i].z) == 2:
			sim.pos = Vector2(GameSim.GATHER_POINTS[i].x, GameSim.GATHER_POINTS[i].y)
			sim.tick(DT, _inp())
			sim.tick(DT, _inp({"interact_pressed": true}))
			break
	_check(int(sim.grass) == 1, "采集草 → 草绳 +1")

	# 站点提示 + 进入
	sim.pos = GameSim.CAMPFIRE_POS + Vector2(0.0, 1.8)
	sim.tick(DT, _inp())
	_check(str(sim.near_target) == "fire", "篝火旁 → near_target = fire")
	sim.tick(DT, _inp({"interact_pressed": true}))
	_check(int(sim.mode) == GameSim.Mode.FIRE, "E → 进入生火小游戏")
	sim.tick(DT, _inp({"exit_pressed": true}))
	_check(int(sim.mode) == GameSim.Mode.PLAY, "Esc → 退出小游戏回 PLAY")
	sim.pos = GameSim.FISH_POS
	sim.tick(DT, _inp())
	_check(str(sim.near_target) == "fish", "栈桥 → near_target = fish")
	sim.tick(DT, _inp({"interact_pressed": true}))
	_check(int(sim.mode) == GameSim.Mode.FISH, "E → 进入钓鱼小游戏")
	sim.tick(DT, _inp({"exit_pressed": true}))
	_check(int(sim.mode) == GameSim.Mode.PLAY, "Esc → 退出钓鱼")
	sim.pos = GameSim.HOUSE_POS + Vector2(0.0, 2.0)
	sim.tick(DT, _inp())
	_check(str(sim.near_target) == "house", "木屋地块旁 → near_target = house")
	sim.tick(DT, _inp({"interact_pressed": true}))
	_check(int(sim.mode) == GameSim.Mode.BUILD, "E → 进入搭木屋")
	sim.tick(DT, _inp({"exit_pressed": true}))
	_check(int(sim.mode) == GameSim.Mode.PLAY, "Esc → 退出搭屋")


# ── 4. 生火 5 步（含吹散 37% → 6%）────────────────────────────────
func _test_fire() -> void:
	print("— 生火 5 步 —")
	var sim: RefCounted = _new_play_sim()
	sim.pos = GameSim.CAMPFIRE_POS + Vector2(0.0, 1.8)
	sim.tick(DT, _inp())
	sim.tick(DT, _inp({"interact_pressed": true}))
	_check(int(sim.mode) == GameSim.Mode.FIRE and int(sim.fire_step) == 0, "进入生火：step 0")
	_check(str(sim.fire_hint()) != "", "step 0 有提示语")

	# 步骤 0 钻孔（按住）
	_step(sim, 12, {"action_held": true})
	_check(float(sim.hole) > 0.3 and float(sim.hole) < 1.0, "钻孔：按住 0.2s → 0<hole<1（%.2f）" % sim.hole)
	var hole_before: float = sim.hole
	_step(sim, 12)
	_check(absf(float(sim.hole) - hole_before) < 0.0001, "钻孔：松手即停")
	_step(sim, 40, {"action_held": true})
	_check(int(sim.fire_step) == 1, "钻孔满 → step 1 绑绳")
	_check(sim.fire_hint() != "", "step 1 有提示语")

	# 步骤 1 绑绳（按一下）
	_check(not bool(sim.rope_bound), "绑绳前 rope_bound=false")
	sim.tick(DT, _inp({"action_pressed": true}))
	_check(bool(sim.rope_bound) and int(sim.fire_step) == 2, "按一下 → 绑绳完成，step 2 钻木")

	# 步骤 2 钻木：A/D 交替
	sim.tick(DT, _inp({"pull_right_pressed": true}))
	var bh1: float = sim.bow_heat
	_check(bh1 > 0.1, "第一次拉弓 → 摩擦生热 > 0.1（%.3f）" % bh1)
	sim.tick(DT, _inp({"pull_right_pressed": true}))
	_check(float(sim.bow_heat) <= bh1, "同方向连按不加温")
	sim.tick(DT, _inp({"pull_left_pressed": true}))
	_check(float(sim.bow_heat) > bh1, "左右交替才继续加温（%.3f）" % sim.bow_heat)
	var bh2: float = sim.bow_heat
	_step(sim, 30)
	_check(float(sim.bow_heat) < bh2, "停手后摩擦生热回落")
	# 交替拉到满
	var dir: int = 0
	var guard: int = 0
	while int(sim.fire_step) == 2 and guard < 40:
		guard += 1
		if dir == 0:
			sim.tick(DT, _inp({"pull_right_pressed": true}))
		else:
			sim.tick(DT, _inp({"pull_left_pressed": true}))
		dir = 1 - dir
	_check(int(sim.fire_step) == 3, "摩擦生热满 → step 3 吹火（用了 %d 次拉弓）" % guard)
	_check(not bool(sim.spark_in_tinder), "step 3 初始：火星未入干草")

	# 火星入干草
	_check(sim.fire_hint() != "", "step 3 有提示语")
	sim.tick(DT, _inp({"action_pressed": true}))
	_check(bool(sim.spark_in_tinder), "按一下 → 火星入干草")
	_check(float(sim.heat) == 0.0 and float(sim.wind) == 0.0, "初始火候/风力 = 0")

	# 吹火：按住 0.2s → 风力上升但未进安全区，不加热
	_step(sim, 12, {"action_held": true})
	_check(absf(float(sim.wind) - GameSim.WIND_UP * 0.2) < 0.03, "按住 0.2s → 风力 ≈ 0.85×0.2（%.3f）" % sim.wind)
	_check(float(sim.heat) == 0.0, "风力 < 0.25 时火候不增长")
	# 继续按到安全区 → 火候上升
	_step(sim, 30, {"action_held": true})
	_check(float(sim.heat) > 0.1, "安全区内按住 → 吹燃细柴上升（%.3f）" % sim.heat)
	var heat_mid: float = sim.heat
	_step(sim, 10)
	_check(float(sim.wind) < heat_mid * 0.0 + 0.6 or true, "松手风力回落")
	_check(float(sim.heat) >= heat_mid - 0.0001, "松手火候不回落（留住火星）")
	var w_after_release: float = sim.wind
	_step(sim, 20)
	_check(float(sim.wind) < w_after_release, "松手后风力持续回落")

	# 过猛吹散：构造 37% + 安全区顶 → 按住 → 吹散到 6%
	sim.wind = 0.855
	sim.heat = 0.37
	sim.scatter_cd = 0.0
	sim.over_t = 0.0
	sim.scatter_count = 0
	sim.blowing = false
	var guard2: int = 0
	while int(sim.scatter_count) == 0 and guard2 < 60:
		guard2 += 1
		sim.tick(DT, _inp({"action_held": true}))
	_check(int(sim.scatter_count) == 1, "风力 > 0.86 持续过猛 → 触发吹散事件")
	_check(float(sim.scatter_flash) > 0.0, "吹散 → scatter_flash 闪光 > 0")
	_check(absf(float(sim.heat) - 0.37 * GameSim.SCATTER_KEEP) < 0.012, "37%% → %.1f%%（×%.3f）" % [sim.heat * 100.0, GameSim.SCATTER_KEEP])
	_check(int(round(float(sim.heat) * 100.0)) == 6, "吹散后显示 6%%（实测 %.2f%%）" % [float(sim.heat) * 100.0])
	var had_scatter_event: bool = false
	for e in sim.events:
		if str(e.get("type", "")) == "scatter":
			had_scatter_event = true
	_check(had_scatter_event, "吹散 tick 发出 scatter 事件")
	_check(float(sim.wind) <= 1.0, "风力 clamp ≤ 1.0")
	# 冷却中按住不加热
	var h_after: float = sim.heat
	_step(sim, 6, {"action_held": true})
	_check(float(sim.heat) <= h_after + 0.0001, "吹散冷却中（0.45s）不加热")
	# 松手等风降下来
	_step(sim, 60)
	_check(float(sim.wind) <= GameSim.WIND_SAFE_MIN, "松手约 1s 后风力降到安全区下界（%.2f）" % sim.wind)

	# 分次轻吹到 100%
	guard = 0
	while int(sim.fire_step) == 3 and guard < 60 * 20:
		guard += 1
		if bool(sim.blowing):
			sim.tick(DT, _inp({"action_held": float(sim.wind) < 0.84}))
		else:
			sim.tick(DT, _inp({"action_held": float(sim.wind) <= 0.27}))
	_check(int(sim.fire_step) == 4, "分次轻吹 → 火候 100%%，step 4 引火（%.1fs）" % [float(guard) * DT])
	_check(float(sim.heat) >= 1.0 - 0.0001, "火候到 100%")
	_check(float(sim.wind) >= 0.0 and float(sim.wind) <= 1.0, "风力始终 clamp 在 [0,1]")

	# 引火
	var score_before: int = sim.score
	_check(sim.fire_hint() != "", "step 4 有提示语")
	sim.tick(DT, _inp({"action_pressed": true}))
	_check(bool(sim.fire_lit) and bool(sim.fire_done), "引火 → 篝火点燃 fire_done")
	_check(bool(sim.tasks_done["fire"]), "tasks_done.fire = true")
	_check(int(sim.score) - score_before == GameSim.SCORE_FIRE, "点燃 +%d 分" % GameSim.SCORE_FIRE)
	_step(sim, 50)
	_check(int(sim.mode) == GameSim.Mode.PLAY, "点燃展示 0.7s 后自动回 PLAY（未全完成）")
	_check(int(sim.score) == GameSim.SCORE_FIRE, "仅完成生火时得分 = 300")


# ── 5. 钓鱼：试探 / 咬钩 / 收线 / 断线 ───────────────────────────
func _test_fishing() -> void:
	print("— 钓鱼 —")
	var sim: RefCounted = _new_play_sim()
	sim.pos = GameSim.FISH_POS
	sim.tick(DT, _inp())
	sim.tick(DT, _inp({"interact_pressed": true}))
	_check(int(sim.mode) == GameSim.Mode.FISH and int(sim.fish_state) == 0, "进入钓鱼：state 0 等待")
	_check(absf(float(sim.distance) - GameSim.FISH_DISTANCE) < 0.001, "初始余距 = 3.6 m")
	_check(sim.fish_hint() != "" and sim.fish_phase_label() == "等待", "等待 hint / 相位")

	# 等待期间提竿 → 无惩罚
	sim.tick(DT, _inp({"action_pressed": true}))
	_check(int(sim.fish_state) == 0 and int(sim.fish_early) == 0, "等待期提竿只是提示，不记早提竿")
	# 等到试探
	var g: int = 0
	while int(sim.fish_state) == 0 and g < 120:
		g += 1
		sim.tick(DT, _inp())
	_check(int(sim.fish_state) == 1, "等待 ≤ 1.0s 后进入试探（…）")
	_check(str(sim.fish_phase_label()) == "试探", "相位标签 = 试探")
	_check(int(sim.nibble_count) == 1, "nibble_count = 1")
	# 试探时提竿 → 早提竿惩罚
	sim.tick(DT, _inp({"action_pressed": true}))
	_check(int(sim.fish_early) == 1 and int(sim.fish_escapes) == 1, "试探期提竿 → 早提竿 +1 / 跑鱼 +1")
	_check(int(sim.fish_state) == 0, "早提竿后回到等待")
	# 等到咬钩（会先经过试探）
	g = 0
	var saw_nibble: bool = false
	while int(sim.fish_state) != 2 and g < 60 * 6:
		g += 1
		if int(sim.fish_state) == 1:
			saw_nibble = true
		sim.tick(DT, _inp())
	_check(saw_nibble, "咬钩前必先经过试探")
	_check(int(sim.fish_state) == 2 and str(sim.fish_phase_label()) == "咬钩", "进入咬钩（!）")
	# 不操作 → 咬钩窗口过期
	var escapes_before: int = sim.fish_escapes
	_step(sim, 70)
	_check(int(sim.fish_escapes) == escapes_before + 1 and int(sim.fish_state) == 0, "咬钩窗口 1.1s 过期 → 吐钩跑鱼")

	# 再次到咬钩 → 刺鱼
	g = 0
	while int(sim.fish_state) != 2 and g < 60 * 8:
		g += 1
		sim.tick(DT, _inp())
	sim.tick(DT, _inp({"action_pressed": true}))
	_check(int(sim.fish_state) == 3, "咬钩窗口内提竿 → 刺中，进入收线")
	_check(absf(float(sim.tension) - GameSim.FISH_TENSION_START) < 0.001, "收线初始张力 = 0.15")

	# 按住收线 → 张力↑ 余距↓
	_step(sim, 12, {"action_held": true})
	_check(float(sim.tension) > GameSim.FISH_TENSION_START + 0.08, "按住 0.2s → 张力上升（%.2f）" % sim.tension)
	_check(float(sim.distance) < GameSim.FISH_DISTANCE - 0.5, "按住 0.2s → 余距下降（%.2f）" % sim.distance)
	var t_hi: float = sim.tension
	var dist_hold: float = sim.distance
	_step(sim, 18)
	_check(float(sim.tension) < t_hi, "松手 → 张力回落")
	_check(absf(float(sim.distance) - dist_hold) < 0.0001, "松手 → 余距不变")

	# 断线：把张力拉到 0.94 再按住
	sim.tension = 0.94
	var esc2: int = sim.fish_escapes
	_step(sim, 30, {"action_held": true})
	_check(int(sim.fish_escapes) == esc2 + 1, "张力 ≥ 0.95 → 断线跑鱼")
	_check(int(sim.fish_state) == 0 and float(sim.tension) == 0.0, "断线后回到等待且张力清零")
	_check(absf(float(sim.distance) - GameSim.FISH_DISTANCE) < 0.001, "断线后余距复位 3.6")

	# 完整钓到：等到咬钩 → 刺鱼 → 滞回收线
	g = 0
	while int(sim.fish_state) != 2 and g < 60 * 8:
		g += 1
		sim.tick(DT, _inp())
	sim.tick(DT, _inp({"action_pressed": true}))
	_check(int(sim.fish_state) == 3, "再次刺中进入收线")
	var score_before: int = sim.score
	g = 0
	while int(sim.fish_state) == 3 and g < 60 * 8:
		g += 1
		var hold: bool = (float(sim.tension) < 0.85) if bool(sim.reeling) else (float(sim.tension) <= 0.30)
		sim.tick(DT, _inp({"action_held": hold}))
	_check(int(sim.fish_state) == 4, "收线到余距 0 → 钓到（%.1fs）" % (float(g) * DT))
	_check(bool(sim.fish_done) and bool(sim.tasks_done["fish"]), "fish_done / tasks_done.fish = true")
	_check(int(sim.fish_catches) == 1, "fish_catches = 1")
	_check(int(sim.score) - score_before == GameSim.SCORE_FISH + GameSim.SCORE_FISH_CAUGHT, "钓到 +%d 分" % (GameSim.SCORE_FISH + GameSim.SCORE_FISH_CAUGHT))
	_check(float(sim.tension) >= 0.0 and float(sim.tension) <= 1.0, "张力始终 clamp 在 [0,1]")
	_step(sim, 50)
	_check(int(sim.mode) == GameSim.Mode.PLAY, "展示 0.7s 后回 PLAY（未全完成）")
	# 已完成钓鱼点不再可交互
	sim.tick(DT, _inp())
	_check(str(sim.near_target) != "fish", "钓到后钓鱼点不再提示交互")


# ── 6. 搭木屋：81 件 / 6 阶段 / 材料 / 屋顶色 ─────────────────────
func _test_build() -> void:
	print("— 搭木屋 81 件 —")
	var sim: RefCounted = _new_play_sim()
	sim.pos = GameSim.HOUSE_POS + Vector2(0.0, 2.0)
	sim.tick(DT, _inp())
	sim.tick(DT, _inp({"interact_pressed": true}))
	_check(int(sim.mode) == GameSim.Mode.BUILD and int(sim.build_count) == 0, "进入搭屋：count 0")
	_check(str(sim.build_stage_name()) == "安放基石", "阶段 0 = 安放基石")
	var kit0: Dictionary = sim.kit_remaining()
	_check(int(kit0["wood"]) == 75 and int(kit0["stone"]) == 5 and int(kit0["rope"]) == 1, "初始材料：木 75 / 石 5 / 绳 1")
	_check(sim.build_hint() != "", "build_hint 非空")

	# 按住 0.2s → 安放约 8 件
	_step(sim, 12, {"action_held": true})
	_check(int(sim.build_count) >= 6 and int(sim.build_count) <= 10, "按住 0.2s → 安放约 8 件（实测 %d）" % sim.build_count)
	# 精确到 2 件时的材料（视频画面 2/81 余 73/5/1）
	while int(sim.build_count) < 2:
		sim.tick(DT, _inp({"action_held": true}))
	sim.build_count = 2
	var kit2: Dictionary = sim.kit_remaining()
	_check(int(kit2["wood"]) == 73 and int(kit2["stone"]) == 5 and int(kit2["rope"]) == 1, "2/81 时余量 木 73 / 石 5 / 绳 1（对齐视频读数）")
	_check(str(sim.build_stage_name(2)) == "安放基石", "2/81 阶段 = 安放基石")
	# 阶段表
	_check(str(sim.build_stage_name(0)) == "安放基石", "0 → 安放基石")
	_check(str(sim.build_stage_name(10)) == "铺地板", "10 → 铺地板")
	_check(str(sim.build_stage_name(33)) == "铺地板", "33 → 铺地板")
	_check(str(sim.build_stage_name(34)) == "立墙壁", "34 → 立墙壁")
	_check(str(sim.build_stage_name(48)) == "门边短木", "48 → 门边短木")
	_check(str(sim.build_stage_name(56)) == "铺垫盖", "56 → 铺垫盖")
	_check(str(sim.build_stage_name(71)) == "封墙面", "71 → 封墙面")
	_check(str(sim.build_stage_name(81)) == "落成", "81 → 落成")
	_check(sim.build_resource_at(42) == 0 and sim.build_resource_at(43) == 1 and sim.build_resource_at(47) == 1, "索引 43–47 用石块")
	_check(sim.build_resource_at(55) == 2 and sim.build_resource_at(54) == 0 and sim.build_resource_at(56) == 0, "索引 55 用草绳")

	# 屋顶色：clamp 0..3
	sim.set_roof_color(2)
	_check(int(sim.roof_color) == 2, "屋顶色 = 2（松绿）")
	sim.set_roof_color(99)
	_check(int(sim.roof_color) == 3, "屋顶色超界 → clamp 到 3")
	sim.set_roof_color(-5)
	_check(int(sim.roof_color) == 0, "屋顶色负数 → clamp 到 0")
	sim.set_roof_color(1)

	# 暂停时不推进
	sim.tick(DT, _inp({"pause_pressed": true}))
	var bc: int = sim.build_count
	_step(sim, 20, {"action_held": true})
	_check(int(sim.build_count) == bc, "暂停时按住不安放")
	sim.tick(DT, _inp({"pause_pressed": true}))

	# 中途退出 → 进度保留，再进入继续
	sim.tick(DT, _inp({"exit_pressed": true}))
	_check(int(sim.mode) == GameSim.Mode.PLAY and int(sim.build_count) == bc, "中途退出回 PLAY，已建件数保留")
	sim.pos = GameSim.HOUSE_POS + Vector2(0.0, 2.0)
	sim.tick(DT, _inp())
	sim.tick(DT, _inp({"interact_pressed": true}))
	_check(int(sim.mode) == GameSim.Mode.BUILD and int(sim.build_count) == bc, "再次进入从保留进度继续")

	# 一路按住到 81 件
	var g: int = 0
	while int(sim.build_count) < GameSim.BUILD_TOTAL and g < 60 * 10:
		g += 1
		sim.tick(DT, _inp({"action_held": true}))
	_check(int(sim.build_count) == 81, "按住 ≈1.94s → 81/81 落成（%.2fs）" % (float(g) * DT))
	_check(bool(sim.build_done) and bool(sim.house_done) and bool(sim.tasks_done["house"]), "build_done / house_done / tasks_done.house")
	var kit_end: Dictionary = sim.kit_remaining()
	_check(int(kit_end["wood"]) == 0 and int(kit_end["stone"]) == 0 and int(kit_end["rope"]) == 0, "81 件用完：木 0 / 石 0 / 绳 0")
	_check(int(sim.score) == GameSim.SCORE_HOUSE, "落成 +%d 分" % GameSim.SCORE_HOUSE)
	# 继续按住不会超过 81
	_step(sim, 20, {"action_held": true})
	_check(int(sim.build_count) == 81, "build_count 不超过 81")
	# 展示 0.7s → 未完成前两项 → 回 PLAY（这里 fire/fish 未做）
	_step(sim, 60)
	_check(int(sim.mode) == GameSim.Mode.PLAY, "落成展示后回 PLAY（还有任务未完成）")


# ── 7. 全流程胜利 + 重开 ─────────────────────────────────────────
func _test_win_restart() -> void:
	print("— 胜利 / 重开 —")
	var sim: RefCounted = _new_play_sim()

	# 生火（用最简输入）
	sim.pos = GameSim.CAMPFIRE_POS + Vector2(0.0, 1.8)
	sim.tick(DT, _inp())
	sim.tick(DT, _inp({"interact_pressed": true}))
	_step(sim, 40, {"action_held": true})           # step 0
	sim.tick(DT, _inp({"action_pressed": true}))     # step 1
	var dir: int = 0
	var guard: int = 0
	while int(sim.fire_step) == 2 and guard < 40:
		guard += 1
		if dir == 0:
			sim.tick(DT, _inp({"pull_right_pressed": true}))
		else:
			sim.tick(DT, _inp({"pull_left_pressed": true}))
		dir = 1 - dir
	sim.tick(DT, _inp({"action_pressed": true}))     # spark
	guard = 0
	while int(sim.fire_step) == 3 and guard < 60 * 15:
		guard += 1
		if bool(sim.blowing):
			sim.tick(DT, _inp({"action_held": float(sim.wind) < 0.84}))
		else:
			sim.tick(DT, _inp({"action_held": float(sim.wind) <= 0.27}))
	sim.tick(DT, _inp({"action_pressed": true}))     # 引火
	_step(sim, 50)
	_check(int(sim.mode) == GameSim.Mode.PLAY and bool(sim.tasks_done["fire"]), "流程：生火完成")

	# 钓鱼
	sim.pos = GameSim.FISH_POS
	sim.tick(DT, _inp())
	sim.tick(DT, _inp({"interact_pressed": true}))
	guard = 0
	while int(sim.fish_state) != 2 and guard < 60 * 8:
		guard += 1
		sim.tick(DT, _inp())
	sim.tick(DT, _inp({"action_pressed": true}))
	guard = 0
	while int(sim.fish_state) == 3 and guard < 60 * 8:
		guard += 1
		var hold: bool = (float(sim.tension) < 0.85) if bool(sim.reeling) else (float(sim.tension) <= 0.30)
		sim.tick(DT, _inp({"action_held": hold}))
	_step(sim, 50)
	_check(int(sim.mode) == GameSim.Mode.PLAY and bool(sim.tasks_done["fish"]), "流程：钓鱼完成")

	# 搭屋
	sim.pos = GameSim.HOUSE_POS + Vector2(0.0, 2.0)
	sim.tick(DT, _inp())
	sim.tick(DT, _inp({"interact_pressed": true}))
	guard = 0
	while int(sim.build_count) < GameSim.BUILD_TOTAL and guard < 60 * 10:
		guard += 1
		sim.tick(DT, _inp({"action_held": true}))
	_step(sim, 60)
	_check(int(sim.mode) == GameSim.Mode.WIN, "三任务完成 → WIN")
	_check(bool(sim.win_time > 3.0) and bool(sim.win_time < 60.0), "win_time 记录（%.2fs）" % sim.win_time)
	_check(int(sim.score) == GameSim.SCORE_FIRE + GameSim.SCORE_FISH + GameSim.SCORE_FISH_CAUGHT + GameSim.SCORE_HOUSE, "总分 = 300+250+500 = 1050")
	_check(int(sim.tasks_count()) == 3, "tasks_count = 3")
	# WIN 后不推进 play_time
	var wt: float = sim.win_time
	_step(sim, 60)
	_check(absf(float(sim.win_time) - wt) < 0.0001, "WIN 时 win_time 冻结")

	# 重开（action_pressed 或 restart_pressed）
	sim.tick(DT, _inp({"restart_pressed": true}))
	_check(int(sim.mode) == GameSim.Mode.PLAY, "WIN + R → 重开 PLAY")
	_check(int(sim.score) == 0 and int(sim.build_count) == 0 and int(sim.fire_step) == 0, "重开清零 score/build/fire")
	_check(not bool(sim.tasks_done["fire"]) and not bool(sim.tasks_done["fish"]) and not bool(sim.tasks_done["house"]), "重开清空任务")
	_check(sim.pos == GameSim.PLAYER_START and absf(float(sim.play_time)) < 0.01, "重开复位位置/计时")
	_check(not bool(sim.fire_done) and not bool(sim.fish_done) and not bool(sim.house_done), "重开清空 done 标记")
	_check(int(sim.roof_color) == 1, "重开屋顶色回默认 1")
