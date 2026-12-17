extends RefCounted
# 《星火暖屿》纯逻辑模拟（RefCounted，无 Node）—— 逻辑/视图分离：
#   真实场景、headless smoke、autoplay bot、性能探针全部只通过 tick(dt, input) 驱动同一套规则。
# 三条核心小游戏（结构复刻自参考视频，数值为本项目原创实测调校）：
#   生火 5 步：钻孔(按住) → 绑绳(按一下) → 钻木(A/D 交替) → 吹火(火星入干草；按住升风力、松开降温、
#              安全区加热、过猛吹散 37%→6%) → 引火到柴堆
#   钓鱼：等待 → 试探(…) → 咬钩(!) → 在窗口内刺鱼 → 按住收线(张力≤0.95、余距 4.0→0)
#   搭屋：81 件分 6 阶段连续安放；材料 木构件 75 / 石块 5 / 草绳 1；4 色屋顶
# 事件通过 events 数组交给视图层（音效/粒子/切镜），不反向依赖视图。

enum Mode { TITLE, PLAY, FIRE, FISH, BUILD, WIN }

# ── 世界布局（XZ 平面；+Z 朝镜头/南）──────────────────────────────
const PLAYER_START := Vector2(0.0, 6.2)
const CAMPFIRE_POS := Vector2(-3.4, 2.4)
const FISH_POS := Vector2(0.6, 11.8)        # 码头上的钓鱼点
const HOUSE_POS := Vector2(3.6, -1.6)
const DOCK_RECT := Rect2(0.0, 9.2, 1.2, 3.9)  # 栈桥可行走矩形 (x, z, w, h)
const INTERACT_RADIUS := 2.2
const GATHER_RADIUS := 1.5
const BOUNDARY_MARGIN := 0.95
const ISLAND_BASE_R := 11.0

# ── 移动 ──────────────────────────────────────────────────────────
const MOVE_SPEED := 4.6

# ── 生火（5 步）───────────────────────────────────────────────────
const FIRE_STEP_NAMES := ["钻孔", "绑绳", "钻木", "吹火", "引火"]
const HOLE_RATE := 2.2              # 步骤 1：按住时 开木孔 速度 /s（≈0.45s 满）
const BOW_PULL_GAIN := 0.135        # 步骤 3：每次左右交替 +0.135（8 次满）
const BOW_DECAY := 0.04             # 步骤 3：不拉时 摩擦生热 每秒衰减
const WIND_UP := 0.85               # 按住吹气：风力 +0.85/s
const WIND_DOWN := 1.35             # 松开：风力 -1.35/s
const WIND_SAFE_MIN := 0.25         # 安全区下界
const WIND_OVER := 0.86             # 过猛阈值（视频片尾代码 wind <= 0.9 的同量级）
const HEAT_GAIN := 0.516            # 按住且风力在 [0.25,0.86]：吹燃细柴 +0.516/s（→ 过猛时恰好 37%）
const SCATTER_KEEP := 0.165         # 吹散后保留比例（37% → 6.1% → 下限 6%）
const SCATTER_FLOOR := 0.06
const OVER_HOLD := 0.10             # 风力持续 >0.86 超过 0.10s 才吹散
const SCATTER_CD := 0.45            # 吹散后的冷却（期间不加热）
const FIRE_CELEBRATE := 0.7         # 篝火点燃后的展示停留

# ── 钓鱼 ──────────────────────────────────────────────────────────
const FISH_DISTANCE := 3.6          # 收线距离 3.6 m（4.0 → 0）
const FISH_WAIT_MIN := 0.45
const FISH_WAIT_MAX := 1.00
const FISH_NIBBLE_TIME := 0.50      # 试探（…）时长
const FISH_BITE_TIME := 1.10        # 咬钩（!）窗口
const FISH_TENSION_START := 0.15
const FISH_TENSION_UP := 0.55       # 按住收线：张力 +0.55/s（另加挣扎脉冲）
const FISH_TENSION_DOWN := 0.65     # 松开：张力 -0.65/s
const FISH_STRUGGLE := 0.25         # 挣扎：0..0.25/s 的正弦脉冲
const FISH_STRUGGLE_RATE := 3.2
const FISH_TENSION_MAX := 0.95      # ≥0.95 断线
const FISH_REEL_SPEED := 4.0        # 按住收线：余距 -4.0/s
const FISH_CAUGHT_TIME := 0.7

# ── 搭木屋（81 件）─────────────────────────────────────────────────
const BUILD_TOTAL := 81
const BUILD_PLACE_INTERVAL := 0.024  # 按住时每 0.024s 安放 1 件（81 件 ≈ 1.94s）
const KIT_WOOD := 75
const KIT_STONE := 5
const KIT_ROPE := 1
const BUILD_CELEBRATE := 0.7
const BUILD_STAGES := [
	{"from": 0, "to": 10, "name": "安放基石"},
	{"from": 10, "to": 34, "name": "铺地板"},
	{"from": 34, "to": 48, "name": "立墙壁"},
	{"from": 48, "to": 56, "name": "门边短木"},
	{"from": 56, "to": 71, "name": "铺垫盖"},
	{"from": 71, "to": 81, "name": "封墙面"},
]
const ROOF_COLORS := ["暖橙", "青蓝", "松绿", "莓粉"]

# ── 采集点 + 计分 ──────────────────────────────────────────────────
const GATHER_POINTS := [
	Vector3(-6.8, -3.2, 0), Vector3(6.8, -5.0, 0), Vector3(-1.2, -6.4, 0), Vector3(7.4, 2.6, 0), Vector3(-7.2, 4.8, 0),
	Vector3(-6.0, 0.2, 1), Vector3(2.2, -5.4, 1), Vector3(-0.6, -2.4, 1),
	Vector3(-5.4, 5.6, 2), Vector3(5.2, 4.8, 2), Vector3(2.0, 3.4, 2),
]
const GATHER_KIND_NAMES := ["木构件", "石块", "草绳"]
const SCORE_FIRE := 300
const SCORE_FISH := 200
const SCORE_HOUSE := 500
const SCORE_GATHER := 10
const SCORE_FISH_CAUGHT := 50
const SEED_DEFAULT := 20261217

# ── 对外状态（视图只读）───────────────────────────────────────────
var mode: int = Mode.TITLE
var paused := false
var time := 0.0
var play_time := 0.0
var score := 0
var wood := 0
var stone := 0
var grass := 0
var pos := PLAYER_START
var facing := Vector2(0.0, 1.0)
var moving := false
var bob_phase := 0.0
var tasks_done: Dictionary = {"fire": false, "fish": false, "house": false}
var roof_color := 1
var near_target := ""
var gathered: Array[bool] = []

# 生火
var fire_step := 0
var fire_done := false
var fish_done := false
var house_done := false
var hole := 0.0
var rope_bound := false
var bow_heat := 0.0
var bow_last_dir := 0
var bow_flash := 0.0
var spark_in_tinder := false
var heat := 0.0
var wind := 0.0
var blowing := false
var over_t := 0.0
var scatter_cd := 0.0
var scatter_count := 0
var scatter_flash := 0.0
var fire_lit := false
var fire_celebrate := 0.0

# 钓鱼：fish_state 0 等待 / 1 试探 / 2 咬钩 / 3 收线 / 4 已钓到（展示）
var fish_state := 0
var fish_t := 0.0
var nibble_count := 0
var bite_count := 0
var tension := 0.0
var distance := FISH_DISTANCE
var reeling := false
var struggle_phase := 0.0
var fish_catches := 0
var fish_escapes := 0
var fish_early := 0
var fish_celebrate := 0.0
var fish_rng := RandomNumberGenerator.new()

# 搭屋
var build_count := 0
var build_done := false
var build_place_t := 0.0
var hammering := false
var build_celebrate := 0.0

# 视图反馈
var toast := ""
var toast_t := 0.0
var events: Array = []
var win_time := 0.0


func _init() -> void:
	reset_state()
	mode = Mode.TITLE


func reset_state() -> void:
	mode = Mode.TITLE
	paused = false
	time = 0.0
	play_time = 0.0
	score = 0
	wood = 0
	stone = 0
	grass = 0
	pos = PLAYER_START
	facing = Vector2(0.0, 1.0)
	moving = false
	bob_phase = 0.0
	tasks_done = {"fire": false, "fish": false, "house": false}
	roof_color = 1
	near_target = ""
	gathered.clear()
	gathered.resize(GATHER_POINTS.size())
	gathered.fill(false)
	fire_step = 0
	fire_done = false
	fish_done = false
	house_done = false
	hole = 0.0
	rope_bound = false
	bow_heat = 0.0
	bow_last_dir = 0
	bow_flash = 0.0
	spark_in_tinder = false
	heat = 0.0
	wind = 0.0
	blowing = false
	over_t = 0.0
	scatter_cd = 0.0
	scatter_count = 0
	scatter_flash = 0.0
	fire_lit = false
	fire_celebrate = 0.0
	fish_state = 0
	fish_t = 0.0
	nibble_count = 0
	bite_count = 0
	tension = 0.0
	distance = FISH_DISTANCE
	reeling = false
	struggle_phase = 0.0
	fish_catches = 0
	fish_escapes = 0
	fish_early = 0
	fish_celebrate = 0.0
	fish_rng.seed = SEED_DEFAULT
	build_count = 0
	build_done = false
	build_place_t = 0.0
	hammering = false
	build_celebrate = 0.0
	toast = ""
	toast_t = 0.0
	events.clear()
	win_time = 0.0


# ── 岛屿形状（与 water shader 共用同一公式）────────────────────────
static func island_radius(theta: float) -> float:
	return ISLAND_BASE_R + 1.05 * sin(3.0 * theta + 0.6) + 0.55 * sin(5.0 * theta - 1.1)


static func height_at(p: Vector2) -> float:
	var r: float = p.length()
	if r < 0.001:
		return 0.55
	var th: float = atan2(p.y, p.x)
	var u: float = r / island_radius(th)
	if u < 0.80:
		return 0.55
	if u < 1.02:
		return lerpf(0.55, 0.0, smoothstep(0.80, 1.02, u))
	return lerpf(0.0, -0.9, clampf((u - 1.02) / 0.3, 0.0, 1.0))


func is_walkable(p: Vector2) -> bool:
	var r: float = p.length()
	if r < 0.001:
		return true
	var u: float = r / island_radius(atan2(p.y, p.x))
	if u <= BOUNDARY_MARGIN:
		return true
	return DOCK_RECT.has_point(p)


func on_dock(p: Vector2 = pos) -> bool:
	return DOCK_RECT.has_point(p) and p.length() > island_radius(atan2(p.y, p.x)) * BOUNDARY_MARGIN


# ── 小工具 ────────────────────────────────────────────────────────
func _emit(type: String, data: Dictionary = {}) -> void:
	var e: Dictionary = {"type": type}
	e.merge(data, true)
	events.append(e)


func set_toast(text: String, t: float = 1.6) -> void:
	toast = text
	toast_t = t


func any_input_pressed(inp: Dictionary) -> bool:
	return bool(inp.get("action_pressed", false)) or bool(inp.get("interact_pressed", false))


# ── 主 tick ───────────────────────────────────────────────────────
func tick(dt: float, inp: Dictionary) -> void:
	dt = clampf(dt, 0.0, 0.1)
	events.clear()
	if toast_t > 0.0:
		toast_t = maxf(0.0, toast_t - dt)
	scatter_flash = maxf(0.0, scatter_flash - dt)
	bow_flash = maxf(0.0, bow_flash - dt)
	time += dt

	if bool(inp.get("restart_pressed", false)):
		if mode == Mode.WIN or paused:
			restart()
			return
	if bool(inp.get("pause_pressed", false)):
		if mode == Mode.PLAY or mode == Mode.FIRE or mode == Mode.FISH or mode == Mode.BUILD:
			paused = not paused
			_emit("pause" if paused else "unpause")
		return
	if paused:
		return
	if mode != Mode.TITLE and mode != Mode.WIN:
		play_time += dt

	match mode:
		Mode.TITLE:
			_tick_title(dt, inp)
		Mode.PLAY:
			_tick_play(dt, inp)
		Mode.FIRE:
			_tick_fire(dt, inp)
		Mode.FISH:
			_tick_fish(dt, inp)
		Mode.BUILD:
			_tick_build(dt, inp)
		Mode.WIN:
			_tick_win(dt, inp)


func _tick_title(_dt: float, inp: Dictionary) -> void:
	if any_input_pressed(inp):
		begin_play()


func begin_play() -> void:
	reset_state()
	mode = Mode.PLAY
	_emit("start")
	set_toast("上岛了！先把篝火点起来吧", 2.2)


func restart() -> void:
	reset_state()
	mode = Mode.PLAY
	_emit("restart")
	set_toast("新的一局，上岛！", 2.0)


func _tick_win(_dt: float, inp: Dictionary) -> void:
	if any_input_pressed(inp) or bool(inp.get("restart_pressed", false)):
		restart()


# ── PLAY：自由走动 + 交互 ─────────────────────────────────────────
func _tick_play(dt: float, inp: Dictionary) -> void:
	var move: Vector2 = inp.get("move", Vector2.ZERO)
	if move.length() > 1.0:
		move = move.normalized()
	moving = move.length() > 0.15
	if moving:
		facing = move.normalized()
		bob_phase += dt * 9.5
		var cand: Vector2 = pos + move * MOVE_SPEED * dt
		if is_walkable(cand):
			pos = cand
		elif is_walkable(Vector2(cand.x, pos.y)):
			pos = Vector2(cand.x, pos.y)
		elif is_walkable(Vector2(pos.x, cand.y)):
			pos = Vector2(pos.x, cand.y)
	else:
		bob_phase = 0.0

	_update_near()
	if bool(inp.get("interact_pressed", false)) and near_target != "":
		if near_target == "fire":
			enter_fire()
		elif near_target == "fish":
			enter_fish()
		elif near_target == "house":
			enter_build()
		elif near_target.begins_with("gather:"):
			_do_gather(int(near_target.substr(7)))


func _update_near() -> void:
	near_target = ""
	var best_d: float = 999.0
	var stations: Array = [
		["fire", CAMPFIRE_POS, fire_done, INTERACT_RADIUS],
		["fish", FISH_POS, fish_done, INTERACT_RADIUS],
		["house", HOUSE_POS, house_done, INTERACT_RADIUS],
	]
	for s in stations:
		if bool(s[2]):
			continue
		var d: float = pos.distance_to(s[1])
		if d <= float(s[3]) and d < best_d:
			best_d = d
			near_target = str(s[0])
	for i in GATHER_POINTS.size():
		if gathered[i]:
			continue
		var gp: Vector2 = Vector2(GATHER_POINTS[i].x, GATHER_POINTS[i].y)
		var d: float = pos.distance_to(gp)
		if d <= GATHER_RADIUS and d < best_d:
			best_d = d
			near_target = "gather:%d" % i


func _do_gather(i: int) -> void:
	if i < 0 or i >= GATHER_POINTS.size() or gathered[i]:
		return
	gathered[i] = true
	var kind: int = int(GATHER_POINTS[i].z)
	if kind == 0:
		wood += 1
	elif kind == 1:
		stone += 1
	else:
		grass += 1
	score += SCORE_GATHER
	set_toast("+1 %s（+%d 分）" % [GATHER_KIND_NAMES[kind], SCORE_GATHER])
	_emit("gather", {"index": i, "kind": kind})
	_update_near()


# ── 生火：5 步 ────────────────────────────────────────────────────
func enter_fire() -> void:
	if fire_done or mode != Mode.PLAY:
		return
	mode = Mode.FIRE
	paused = false
	blowing = false
	wind = 0.0
	near_target = ""
	toast_t = 0.0
	_emit("enter_fire")


func _tick_fire(dt: float, inp: Dictionary) -> void:
	if bool(inp.get("exit_pressed", false)):
		exit_minigame()
		return
	var action_pressed: bool = bool(inp.get("action_pressed", false))
	var action_held: bool = bool(inp.get("action_held", false))

	if fire_lit:
		fire_celebrate -= dt
		if fire_celebrate <= 0.0:
			_finish_celebrate("fire")
		return

	match fire_step:
		0:
			if action_held:
				hole = minf(1.0, hole + HOLE_RATE * dt)
			if hole >= 1.0:
				fire_step = 1
				_emit("fire_step", {"step": 1})
		1:
			if action_pressed:
				rope_bound = true
				fire_step = 2
				bow_last_dir = 0
				_emit("fire_step", {"step": 2})
		2:
			if bool(inp.get("pull_left_pressed", false)):
				_bow_pull(-1)
			if bool(inp.get("pull_right_pressed", false)):
				_bow_pull(1)
			bow_heat = maxf(0.0, bow_heat - BOW_DECAY * dt)
			if bow_heat >= 1.0:
				bow_heat = 1.0
				fire_step = 3
				spark_in_tinder = false
				heat = 0.0
				wind = 0.0
				blowing = false
				over_t = 0.0
				scatter_cd = 0.0
				_emit("fire_step", {"step": 3})
		3:
			if not spark_in_tinder:
				if action_pressed:
					spark_in_tinder = true
					_emit("spark_in_tinder")
			else:
				_tick_blow(dt, inp)
				if heat >= 1.0:
					heat = 1.0
					blowing = false
					fire_step = 4
					_emit("fire_step", {"step": 4})
		4:
			if action_pressed:
				_light_fire()


func _bow_pull(dir: int) -> void:
	if bow_last_dir == 0 or dir != bow_last_dir:
		# 允许略微超过 1.0（随后 tick 会先扣衰减再判 >=1.0）
		bow_heat = minf(1.05, bow_heat + BOW_PULL_GAIN)
		bow_last_dir = dir
		bow_flash = 1.0
		_emit("bow_pull", {"dir": dir})
	else:
		_emit("bow_fumble")


func _tick_blow(dt: float, inp: Dictionary) -> void:
	blowing = bool(inp.get("action_held", false))
	if blowing:
		wind = minf(1.0, wind + WIND_UP * dt)
	else:
		wind = maxf(0.0, wind - WIND_DOWN * dt)
	scatter_cd = maxf(0.0, scatter_cd - dt)
	if wind > WIND_OVER:
		over_t += dt
		if over_t >= OVER_HOLD and scatter_cd <= 0.0:
			heat = maxf(SCATTER_FLOOR, heat * SCATTER_KEEP)
			scatter_count += 1
			scatter_flash = 1.0
			scatter_cd = SCATTER_CD
			over_t = 0.0
			_emit("scatter", {"heat": heat, "count": scatter_count, "wind": wind})
			set_toast("火星被吹散了！", 1.4)
	else:
		over_t = 0.0
	if scatter_cd <= 0.0 and blowing and wind >= WIND_SAFE_MIN and wind <= WIND_OVER:
		heat = minf(1.0, heat + HEAT_GAIN * dt)


func _light_fire() -> void:
	fire_lit = true
	fire_done = true
	tasks_done["fire"] = true
	score += SCORE_FIRE
	heat = 1.0
	blowing = false
	fire_celebrate = FIRE_CELEBRATE
	set_toast("篝火点燃了！", 1.8)
	_emit("fire_lit")


func fire_hint() -> String:
	if fire_lit:
		return "篝火点燃了，火苗引燃了木柴"
	match fire_step:
		0:
			return "按住 空格 / 点击：围着钻尖刻深木孔"
		1:
			return "按 空格：把弓弦绕紧木杆"
		2:
			return "左右交替按 A / D 拉动弓杆"
		3:
			if not spark_in_tinder:
				return "把火星移到干草里（按 E / 空格 / 点击）"
			if scatter_flash > 0.0 or wind > WIND_OVER:
				return "等风力降下来，再轻轻吹"
			if not blowing and wind > 0.35:
				return "松开换气，留住火星"
			if scatter_cd > 0.0:
				return "松开换气，留住火星"
			return "继续轻吹"
		4:
			return "按 空格 / E：把燃起的干草放进石圈柴堆"
	return ""


func fire_body_text() -> String:
	# 吹火阶段的气泡提示用语（与视频同结构，文案原创）
	if fire_step == 3 and spark_in_tinder:
		if scatter_flash > 0.0 or wind > WIND_OVER:
			return "等风力降下来，再轻轻吹"
		if not blowing and wind > 0.35:
			return "松开换气，留住火星"
		return "继续轻吹"
	return fire_hint()


# ── 钓鱼 ──────────────────────────────────────────────────────────
func enter_fish() -> void:
	if fish_done or mode != Mode.PLAY:
		return
	mode = Mode.FISH
	paused = false
	fish_state = 0
	fish_t = fish_rng.randf_range(FISH_WAIT_MIN, FISH_WAIT_MAX)
	tension = 0.0
	distance = FISH_DISTANCE
	reeling = false
	struggle_phase = 0.0
	fish_celebrate = 0.0
	near_target = ""
	toast_t = 0.0
	_emit("enter_fish")


func _tick_fish(dt: float, inp: Dictionary) -> void:
	if bool(inp.get("exit_pressed", false)):
		exit_minigame()
		return
	var action_pressed: bool = bool(inp.get("action_pressed", false))
	var action_held: bool = bool(inp.get("action_held", false))

	if fish_state == 4:
		fish_celebrate -= dt
		if fish_celebrate <= 0.0:
			_finish_celebrate("fish")
		return

	match fish_state:
		0:  # 等待
			fish_t -= dt
			if action_pressed:
				set_toast("浮漂还没动，别急", 1.2)
				_emit("fish_early_wait")
			elif fish_t <= 0.0:
				fish_state = 1
				fish_t = FISH_NIBBLE_TIME
				nibble_count += 1
				_emit("fish_nibble")
		1:  # 试探（…）
			fish_t -= dt
			if action_pressed:
				fish_early += 1
				fish_escapes += 1
				fish_state = 0
				fish_t = fish_rng.randf_range(FISH_WAIT_MIN, FISH_WAIT_MAX) + 0.35
				set_toast("太早了！鱼还在试探", 1.5)
				_emit("fish_early")
				return
			if fish_t <= 0.0:
				fish_state = 2
				fish_t = FISH_BITE_TIME
				bite_count += 1
				_emit("fish_bite")
		2:  # 咬钩（!）
			fish_t -= dt
			if action_pressed:
				fish_state = 3
				reeling = false
				tension = FISH_TENSION_START
				distance = FISH_DISTANCE
				struggle_phase = 0.0
				set_toast("刺中了！按住收线", 1.4)
				_emit("fish_strike")
				return
			if fish_t <= 0.0:
				fish_escapes += 1
				fish_state = 0
				fish_t = fish_rng.randf_range(FISH_WAIT_MIN, FISH_WAIT_MAX)
				set_toast("鱼吐钩了…", 1.4)
				_emit("fish_lost")
		3:  # 收线
			reeling = action_held
			struggle_phase += dt * FISH_STRUGGLE_RATE
			var struggle: float = FISH_STRUGGLE * maxf(0.0, sin(struggle_phase))
			if reeling:
				tension += (FISH_TENSION_UP + struggle) * dt
				distance -= FISH_REEL_SPEED * dt
			else:
				tension -= FISH_TENSION_DOWN * dt
			tension = clampf(tension, 0.0, 1.0)
			distance = maxf(0.0, distance)
			if tension >= FISH_TENSION_MAX:
				fish_escapes += 1
				fish_state = 0
				fish_t = fish_rng.randf_range(FISH_WAIT_MIN, FISH_WAIT_MAX)
				tension = 0.0
				distance = FISH_DISTANCE
				reeling = false
				set_toast("线绷断了！鱼跑了", 1.5)
				_emit("fish_snap")
			elif distance <= 0.0:
				fish_state = 4
				fish_celebrate = FISH_CAUGHT_TIME
				reeling = false
				fish_catches += 1
				fish_done = true
				tasks_done["fish"] = true
				score += SCORE_FISH + SCORE_FISH_CAUGHT
				set_toast("钓到了！今晚加餐（+%d 分）" % (SCORE_FISH + SCORE_FISH_CAUGHT), 1.8)
				_emit("fish_caught")


func fish_hint() -> String:
	match fish_state:
		0:
			return "鱼在回游 · 等浮漂有动静"
		1:
			return "鱼在试探…别急"
		2:
			return "咬钩了！快提竿"
		3:
			return "按住收线 · 松手放线" if reeling else "鱼在回游 · 按住收线"
		4:
			return "钓到了！"
	return ""


func fish_phase_label() -> String:
	match fish_state:
		0:
			return "等待"
		1:
			return "试探"
		2:
			return "咬钩"
		3:
			return "收线"
		4:
			return "收获"
	return ""


# ── 搭木屋（81 件）────────────────────────────────────────────────
func enter_build() -> void:
	if build_done or mode != Mode.PLAY:
		return
	mode = Mode.BUILD
	paused = false
	hammering = false
	build_place_t = 0.0
	near_target = ""
	toast_t = 0.0
	_emit("enter_build")


func _tick_build(dt: float, inp: Dictionary) -> void:
	if bool(inp.get("exit_pressed", false)):
		exit_minigame()
		return
	if build_count >= BUILD_TOTAL:
		build_celebrate -= dt
		if build_celebrate <= 0.0:
			_finish_celebrate("build")
		return
	var held: bool = bool(inp.get("action_held", false)) or bool(inp.get("action_pressed", false))
	hammering = held and build_count < BUILD_TOTAL
	if hammering:
		build_place_t += dt
		while build_place_t >= BUILD_PLACE_INTERVAL and build_count < BUILD_TOTAL:
			build_place_t -= BUILD_PLACE_INTERVAL
			build_count += 1
			_emit("build_piece", {"count": build_count, "stage": build_stage_name()})
			if build_count >= BUILD_TOTAL:
				_complete_build()
				break
	else:
		build_place_t = 0.0


func _complete_build() -> void:
	build_done = true
	house_done = true
	tasks_done["house"] = true
	score += SCORE_HOUSE
	hammering = false
	build_celebrate = BUILD_CELEBRATE
	set_toast("木屋落成！烟囱冒烟了", 2.0)
	_emit("build_done")


func build_stage_index(count: int = -1) -> int:
	if count < 0:
		count = build_count
	for i in BUILD_STAGES.size():
		var st: Dictionary = BUILD_STAGES[i]
		if count >= int(st["from"]) and count < int(st["to"]):
			return i
	return BUILD_STAGES.size() - 1


func build_stage_name(count: int = -1) -> String:
	if count < 0:
		count = build_count
	if count >= BUILD_TOTAL:
		return "落成"
	return str(BUILD_STAGES[build_stage_index(count)]["name"])


func build_stage_range() -> Vector2i:
	var st: Dictionary = BUILD_STAGES[build_stage_index()]
	return Vector2i(int(st["from"]), int(st["to"]))


# 索引 → 材料：0–42 木、43–47 石（5）、48–54 木、55 草绳（1）、56–80 木（25）＝ 木 75 / 石 5 / 绳 1
func build_resource_at(i: int) -> int:
	if i >= 43 and i <= 47:
		return 1
	if i == 55:
		return 2
	return 0


func kit_remaining() -> Dictionary:
	var rem: Array[int] = [KIT_WOOD, KIT_STONE, KIT_ROPE]
	for i in mini(build_count, BUILD_TOTAL):
		rem[build_resource_at(i)] -= 1
	return {"wood": rem[0], "stone": rem[1], "rope": rem[2]}


func build_hint() -> String:
	if build_count >= BUILD_TOTAL:
		return "木屋落成！"
	return "按住 空格 / 点击：连续安放木屋零件"


func set_roof_color(i: int) -> void:
	roof_color = clampi(i, 0, ROOF_COLORS.size() - 1)
	_emit("roof_color", {"index": roof_color})


# ── 收尾 / 退出 / 胜利 ────────────────────────────────────────────
func _finish_celebrate(from: String) -> void:
	var all_done: bool = bool(tasks_done["fire"]) and bool(tasks_done["fish"]) and bool(tasks_done["house"])
	if all_done:
		mode = Mode.WIN
		win_time = play_time
		toast_t = 0.0
		_emit("win")
	else:
		mode = Mode.PLAY
		_emit("exit_minigame", {"from": from})


func exit_minigame() -> void:
	if mode == Mode.FIRE:
		blowing = false
		wind = 0.0
		mode = Mode.PLAY
		_emit("exit_minigame", {"from": "fire"})
	elif mode == Mode.FISH:
		reeling = false
		fish_state = 0
		tension = 0.0
		mode = Mode.PLAY
		_emit("exit_minigame", {"from": "fish"})
	elif mode == Mode.BUILD:
		hammering = false
		mode = Mode.PLAY
		_emit("exit_minigame", {"from": "build"})


func tasks_count() -> int:
	var n := 0
	if bool(tasks_done["fire"]):
		n += 1
	if bool(tasks_done["fish"]):
		n += 1
	if bool(tasks_done["house"]):
		n += 1
	return n


# ── autoplay / 工具用的传送（不改变任何规则；只把玩家放到站点并进入）──
func debug_warp(station: String) -> void:
	if mode != Mode.PLAY:
		return
	match station:
		"fire":
			pos = CAMPFIRE_POS + Vector2(0.0, 1.7)
			enter_fire()
		"fish":
			pos = FISH_POS
			enter_fish()
		"house":
			pos = HOUSE_POS + Vector2(0.0, 2.0)
			enter_build()
