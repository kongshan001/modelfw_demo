extends RefCounted
# 《河谷旅人营地 · 灯下渡口》可调数值表（T-20261205-003 vertical slice）。
# 所有玩法数值集中在此文件：资源/节点/食谱/客人/灯位/设施/日程/时段/光照。
# 设计依据：docs/养成玩法brief.md；MVP 只做 3 菜 × 3 客人 × 3 灯位 × 3 设施 × L2。
# 与本 brief 的差异（在 TECH 记录）：
#   1) 木柴按“材料钱包”计，不占 6 格篮子；篮子只装 4 种食材（与 brief §4.9 Day1 手算一致）。
#   2) 季节/天气为 P2，未实现；本轮固定“秋 · 晴/薄雾”，昼夜四时段。
#   3) 客人到访池按日固定（brief §6.4 可复现原则），灯位按偏好排序 + 价格/小费修正。

const TITLE := "河谷旅人营地 · 灯下渡口"
const VERSION := "T-20261205-003 vertical slice"

# ---------------------------------------------------------------- 基础规则
const BASKET_CAP := 6          # 篮子：4 种食材合计上限
const OIL_MAX := 6
const OIL_PRICE := 2
const OIL_START := 4
const COINS_START := 10
const WOOD_START := 2
const REP_MAX := 40
const FESTIVAL_REP := 30
const FESTIVAL_DAY := 7
const GUEST_BASE_CAP := 2
const GUEST_ROOM_CAP := 3
const ROOM_PATIENCE_BONUS := 5.0

const FOOD_KEYS := ["fish", "persimmon", "mushroom", "veg"]
const RES_KEYS := ["fish", "persimmon", "mushroom", "veg", "wood"]

const RESOURCES := {
	"fish": {"name": "河鱼", "short": "鱼", "color": "#8fd3e0", "kind": "food"},
	"persimmon": {"name": "柿子", "short": "柿", "color": "#e89a4e", "kind": "food"},
	"mushroom": {"name": "香菇", "short": "菇", "color": "#d9c49a", "kind": "food"},
	"veg": {"name": "野菜", "short": "菜", "color": "#9cc06a", "kind": "food"},
	"wood": {"name": "木柴", "short": "柴", "color": "#b3875a", "kind": "material"},
}

# ---------------------------------------------------------------- 采集节点（MVP 6 个）
const NODES := [
	{"id": "fish_east", "name": "河湾鱼篓", "res": "fish", "pos": Vector2(2.95, 4.55), "charges": 3, "route": "河湾"},
	{"id": "fish_west", "name": "渡口鱼梁", "res": "fish", "pos": Vector2(-2.95, 6.35), "charges": 3, "route": "河湾"},
	{"id": "veg_east", "name": "草地野菜", "res": "veg", "pos": Vector2(2.9, 14.4), "charges": 3, "route": "河湾"},
	{"id": "persimmon_west", "name": "老柿子树", "res": "persimmon", "pos": Vector2(-5.25, 4.05), "charges": 3, "route": "果园"},
	{"id": "mushroom_west", "name": "石滩香菇", "res": "mushroom", "pos": Vector2(-4.55, 9.15), "charges": 3, "route": "石滩"},
	{"id": "wood_west", "name": "柴堆", "res": "wood", "pos": Vector2(-6.55, 11.85), "charges": 3, "route": "果园"},
]

# ---------------------------------------------------------------- 食谱（R1–R5；R6 为 P1）
const RECIPES := [
	{"id": "fish_soup", "name": "清汤鱼", "inputs": {"fish": 1, "veg": 1}, "price": 8, "stove": 1},
	{"id": "mushroom_soup", "name": "山菌汤", "inputs": {"mushroom": 1, "veg": 1}, "price": 7, "stove": 1},
	{"id": "sweet_fruit", "name": "蜜渍山果", "inputs": {"persimmon": 1, "veg": 1}, "price": 6, "stove": 1},
	{"id": "grilled_fish", "name": "果香烤鱼", "inputs": {"fish": 1, "persimmon": 1}, "price": 10, "stove": 2},
	{"id": "persimmon_mushroom", "name": "柿香菌煲", "inputs": {"persimmon": 1, "mushroom": 1}, "price": 9, "stove": 2},
	{"id": "fish_roll", "name": "菌香鱼卷", "inputs": {"fish": 1, "mushroom": 1}, "price": 11, "stove": 3},
]

const COOK_TIME := {1: 10.0, 2: 7.0, 3: 5.0}
const COOK_QUEUE := {1: 1, 2: 2, 3: 3}

# ---------------------------------------------------------------- 客人（MVP 6 类；D1–D6 用前 5，D7 节日 3 位）
const GUESTS := {
	"achuan": {
		"name": "行脚旅人 阿川", "short": "阿川", "want": ["fish_soup"],
		"pay": 8, "tip": 2, "patience": 35.0, "rep": 2,
		"coat": "#d6a63f", "scarf": "#4f8f8a", "hat": "#6d8a4f", "pack": "#9d5a3a",
	},
	"liudan": {
		"name": "货郎 柳担", "short": "柳担", "want": ["sweet_fruit"],
		"pay": 6, "tip": 3, "patience": 30.0, "rep": 2,
		"coat": "#b56a43", "scarf": "#e0c27a", "hat": "#7b5a3a", "pack": "#4f6b52",
	},
	"shenlou": {
		"name": "渔夫 沈篓", "short": "沈篓", "want": ["fish_soup", "grilled_fish"],
		"pay": 10, "tip": 3, "patience": 30.0, "rep": 2,
		"coat": "#5f8f86", "scarf": "#d9c07a", "hat": "#4f6f62", "pack": "#8a5f3a",
	},
	"qingxian": {
		"name": "琴师 青弦", "short": "青弦", "want": ["mushroom_soup"],
		"pay": 7, "tip": 5, "patience": 40.0, "rep": 3,
		"coat": "#6f7fa8", "scarf": "#d8e0e8", "hat": "#4d5c7a", "pack": "#7a5c46",
	},
	"lufeng": {
		"name": "商队掌柜 陆丰", "short": "陆丰", "want": ["grilled_fish"],
		"pay": 11, "tip": 4, "patience": 35.0, "rep": 2,
		"coat": "#8d5f8c", "scarf": "#e8d8a8", "hat": "#5c3f5e", "pack": "#b07a3a",
	},
	"popo": {
		"name": "河灯婆婆", "short": "河灯婆婆", "want": ["persimmon_mushroom"],
		"pay": 9, "tip": 8, "patience": 45.0, "rep": 2,
		"coat": "#9a6b4a", "scarf": "#f0d8a0", "hat": "#6a4a2f", "pack": "#7a3f2f",
	},
}

# ---------------------------------------------------------------- 灯位（核心机制）
const LAMP_SPOTS := {
	"bridge": {
		"name": "桥头", "pos": Vector2(4.45, 2.45),
		"desc": "商旅先来；商旅类小费 +1",
		"priority": ["liudan", "achuan", "lufeng", "qingxian", "shenlou", "popo"],
		"tip_types": ["liudan", "achuan", "lufeng"], "tip": 1,
	},
	"ferry": {
		"name": "渡口", "pos": Vector2(3.25, 6.2),
		"desc": "渔夫先来；鱼料理 +2",
		"priority": ["shenlou", "achuan", "qingxian", "liudan", "lufeng", "popo"],
		"fish_bonus": 2,
	},
	"camp": {
		"name": "营地", "pos": Vector2(4.8, 12.0),
		"desc": "客人不挑；每位小费 +1",
		"priority": ["achuan", "liudan", "shenlou", "qingxian", "lufeng", "popo"],
		"all_tip": 1,
	},
}
const LAMP_NONE := "none"

# ---------------------------------------------------------------- 营地空间布局（与 world.gd 程序化道具一致）
const CAMP_POS := Vector2(4.2, 12.6)       # 营地中心
const STOVE_POS := Vector2(3.3, 13.45)     # 灶台/锅
const PLAYER_START := Vector2(5.8, 14.4)  # 玩家出生点
const SIGN_POS := Vector2(2.35, 12.05)     # 木招牌（路边，避开营地中心）
const GUEST_SEATS := [Vector2(3.55, 13.95), Vector2(4.85, 14.15), Vector2(5.70, 13.95)]
const GUEST_SPAWN := Vector2(-4.85, 0.95)  # 桥西头
const GUEST_PATH := [Vector2(-4.85, 0.95), Vector2(0.0, 0.95), Vector2(4.45, 1.05),
	Vector2(4.25, 4.6), Vector2(4.15, 8.6), Vector2(4.15, 11.2), Vector2(4.2, 13.0)]
const GUEST_WALK_TIME := 7.0
const FESTIVAL_LAMPS := ["bridge", "camp"]  # brief §4.5：河灯婆婆只认桥头/营地

# ---------------------------------------------------------------- 设施（MVP 3 条 × L2）
const UPGRADES := {
	"stove": {
		"name": "灶台", "desc": "烹饪 10s → 7s，排队 1 → 2，解锁果香烤鱼/柿香菌煲",
		"cost": {"coins": 35, "wood": 4},
	},
	"room": {
		"name": "客房", "desc": "每晚客人 2 → 3，客人耐心 +5s",
		"cost": {"coins": 40, "wood": 5},
	},
	"ferry": {
		"name": "渡口", "desc": "河鱼节点每天 +1 次，鱼料理 +1 钱",
		"cost": {"coins": 30, "wood": 4},
	},
}
const UPGRADE_ORDER := ["stove", "room", "ferry"]

# ---------------------------------------------------------------- 7 天日程（D5 起需客房 L2 才坐满 3 位）
const DAY_POOLS := {
	1: ["achuan", "liudan"],
	2: ["achuan", "shenlou"],
	3: ["qingxian", "liudan"],
	4: ["shenlou", "achuan"],
	5: ["qingxian", "liudan", "shenlou"],
	6: ["lufeng", "qingxian", "achuan"],
	7: ["qingxian", "lufeng", "popo"],
}
const DAY_TEXT := {
	1: {"title": "开张", "goal": "先采一篮，再做一道菜，黄昏挂灯待客。", "hint": "河湾鱼篓离营地最近；篮子只有 6 格。"},
	2: {"title": "渔夫的早晨", "goal": "攒够 30 钱 + 4 柴，夜里可以考虑升级渡口。", "hint": "渡口升级后河鱼节点每天多 1 次。"},
	3: {"title": "琴师过桥", "goal": "青弦爱喝山菌汤；香菇在石滩。", "hint": "灯位决定谁先来：桥头偏商旅，渡口偏渔夫。"},
	4: {"title": "客房扩建", "goal": "攒 40 钱 + 5 柴，升级客房到 L2。", "hint": "客房 L2 后每晚 3 位客人，耐心也多 5 秒。"},
	5: {"title": "满座", "goal": "三张凳子坐满；留意每位客人想吃什么。", "hint": "灶台 L2 解锁果香烤鱼与柿香菌煲。"},
	6: {"title": "商队到了", "goal": "陆丰只认果香烤鱼；今晚把菜备好。", "hint": "河灯会明天开，先看看灯油和食材够不够。"},
	7: {"title": "河灯会", "goal": "挂桥头或营地的灯，让三位客人全满意；口碑 ≥30。", "hint": "河灯婆婆只去桥头或营地。渡口灯留不住她。"},
}
const FESTIVAL_POOL := ["qingxian", "lufeng", "popo"]

# ---------------------------------------------------------------- 时段（一天 3–5 分钟）
const PHASES := [
	{"key": "morning", "name": "晨", "clock": "08:00", "duration": 100.0},
	{"key": "noon", "name": "午", "clock": "11:00", "duration": 70.0},
	{"key": "dusk", "name": "暮", "clock": "17:30", "duration": 90.0},
	{"key": "night", "name": "夜", "clock": "20:30", "duration": 0.0},
]
const PHASE_CLOCKS := {
	"morning": [480.0, 660.0],   # 08:00–11:00
	"noon": [660.0, 960.0],      # 11:00–16:00（显示偏快）
	"dusk": [1050.0, 1230.0],    # 17:30–20:30
	"night": [1260.0, 1320.0],   # 21:00–22:00
}

# ---------------------------------------------------------------- 四时段光照（brief §5.2，参数已按玩法读数微调）
const LIGHTING := {
	"morning": {
		"sun_angle": 35.0, "sun_energy": 1.55, "warmth": 0.55, "fill": 0.42,
		"ambient": 0.58, "fog": 0.024, "exposure": 0.95, "bloom": 0.50,
		"sat": 0.90, "vignette": 0.45, "sky_top": "#4f8fc9", "sky_horizon": "#e9cfa4",
		"grade_shadow": Color(-0.010, 0.010, 0.024, 0.0),
	},
	"noon": {
		"sun_angle": 33.0, "sun_energy": 1.80, "warmth": 0.60, "fill": 0.38,
		"ambient": 0.64, "fog": 0.012, "exposure": 0.90, "bloom": 0.35,
		"sat": 0.92, "vignette": 0.40, "sky_top": "#3f86c8", "sky_horizon": "#f4d2a2",
		"grade_shadow": Color(-0.010, 0.010, 0.022, 0.0),
	},
	"dusk": {
		"sun_angle": 155.0, "sun_energy": 1.35, "warmth": 0.90, "fill": 0.55,
		"ambient": 0.50, "fog": 0.020, "exposure": 1.00, "bloom": 1.10,
		"sat": 0.88, "vignette": 0.60, "sky_top": "#5d6f9f", "sky_horizon": "#f0b070",
		"grade_shadow": Color(-0.014, 0.012, 0.030, 0.0),
	},
	"night": {
		"sun_angle": 155.0, "sun_energy": 0.30, "warmth": 0.95, "fill": 0.38,
		"ambient": 0.42, "fog": 0.026, "exposure": 1.12, "bloom": 1.45,
		"sat": 0.84, "vignette": 0.68, "sky_top": "#24365a", "sky_horizon": "#4a5874",
		"grade_shadow": Color(-0.016, 0.014, 0.034, 0.0),
	},
}
const WEATHER := {
	"clear": {"name": "晴", "fog_add": 0.0},
	"mist": {"name": "薄雾", "fog_add": 0.005},
}
const MIST_DAYS := [2, 5]

static func recipe(id: String) -> Dictionary:
	for r in RECIPES:
		if str(r["id"]) == id:
			return r
	return {}

static func guest(id: String) -> Dictionary:
	return GUESTS.get(id, {})

static func day_pool(day: int) -> Array:
	if day >= FESTIVAL_DAY:
		return FESTIVAL_POOL.duplicate()
	return (DAY_POOLS.get(day, DAY_POOLS[1]) as Array).duplicate()

static func is_festival(day: int) -> bool:
	return day >= FESTIVAL_DAY

static func weather_for(day: int) -> Dictionary:
	return WEATHER["mist"] if MIST_DAYS.has(day) else WEATHER["clear"]

static func day_info(day: int) -> Dictionary:
	return DAY_TEXT.get(mini(day, FESTIVAL_DAY), DAY_TEXT[FESTIVAL_DAY])

static func guest_cap(upgrades: Dictionary) -> int:
	return GUEST_ROOM_CAP if int(upgrades.get("room", 1)) >= 2 else GUEST_BASE_CAP

static func cook_time(upgrades: Dictionary) -> float:
	return float(COOK_TIME.get(int(upgrades.get("stove", 1)), 10.0))

static func cook_capacity(upgrades: Dictionary) -> int:
	return int(COOK_QUEUE.get(int(upgrades.get("stove", 1)), 1))

static func phase_clock(phase_key: String, t_left: float, duration: float) -> String:
	var span: Array = PHASE_CLOCKS.get(phase_key, [480.0, 660.0])
	var f: float = 1.0
	if duration > 0.0:
		f = clampf(1.0 - t_left / duration, 0.0, 1.0)
	var mins: float = lerpf(float(span[0]), float(span[1]), f)
	var h: int = int(mins) / 60
	var m: int = int(mins) % 60
	return "%02d:%02d" % [h, m]

static func fmt_cost(cost: Dictionary) -> String:
	var parts: Array[String] = []
	if cost.has("coins") and int(cost["coins"]) > 0:
		parts.append("%d 钱" % int(cost["coins"]))
	if cost.has("wood") and int(cost["wood"]) > 0:
		parts.append("%d 柴" % int(cost["wood"]))
	for k in cost.keys():
		if k == "coins" or k == "wood":
			continue
		if int(cost[k]) > 0:
			parts.append("%d %s" % [int(cost[k]), str((RESOURCES.get(k, {}) as Dictionary).get("name", k))])
	return " + ".join(parts)
