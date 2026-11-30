class_name TDData
extends RefCounted

# 「暮苔隘口 · Emberwatch」全部局内数值与文案。
# 净室原创：只复刻参考视频中「3D 环形路径 + 圆台建造位 + 4 塔 + 波次」的抽象结构，
# 不使用参考作品的模型、贴图、UI 版式、文案、音效或名称。

const TITLE := "EMBERWATCH"
const TITLE_CN := "暮苔隘口"
const SUBTITLE := "一盏灯，一条路，六波来客"

# ---- 调色板（UI 与程序化几何共用）-----------------------------------------
const C_TEXT := Color("#F4ECDC")
const C_DIM := Color("#B6AC9C")
const C_FAINT := Color("#7E7668")
const C_PANEL := Color("#121018")
const C_PANEL_2 := Color("#1A1720")
const C_LINE := Color("#3A3342")
const C_GOLD := Color("#F2B95C")
const C_GOLD_DARK := Color("#8C6327")
const C_CYAN := Color("#6FE3D4")
const C_RED := Color("#E2604F")
const C_GREEN := Color("#A8D86E")
const C_VIOLET := Color("#B49CFF")
const C_EMBER := Color("#FF8A45")
const C_ICE := Color("#8FE0FF")

const C_GROUND_A := Color("#3C5C50")
const C_GROUND_B := Color("#476A56")
const C_GROUND_C := Color("#324C46")
const C_GROUND_D := Color("#5A6A48")
const C_PATH_A := Color("#8D8274")
const C_PATH_B := Color("#867B6C")
const C_PATH_CURB := Color("#5F564C")
const C_PATH_D := Color("#9A8E7C")
const C_PATH_E := Color("#766C5F")
const C_CLIFF_A := Color("#3B3A44")
const C_CLIFF_B := Color("#2C2B34")
const C_CLIFF_C := Color("#201F27")
const C_WATER := Color("#2E5860")
const C_TRUNK := Color("#3B3130")
const C_LEAF_A := Color("#B3633A")
const C_LEAF_B := Color("#D08344")
const C_LEAF_C := Color("#7E4B37")
const C_STONE := Color("#6D6A6B")

# ---- 建造位 / 路径 --------------------------------------------------------
const MAP_HALF_X := 28.0
const MAP_HALF_Z := 22.0
const PATH_Y := 0.14
const PATH_WIDTH := 5.2

# 环形路径控制点：西北出生 → 绕中央水洼 → 东南隘口。坐标均为 (x, z)。
const PATH_CONTROL: Array[Vector2] = [
	Vector2(-25.0, -15.0),
	Vector2(-16.0, -16.0),
	Vector2(-8.0, -12.0),
	Vector2(-3.5, -5.0),
	Vector2(-8.5, 0.5),
	Vector2(-10.0, 8.0),
	Vector2(-4.0, 13.5),
	Vector2(5.0, 13.5),
	Vector2(10.5, 7.5),
	Vector2(7.0, 0.5),
	Vector2(11.5, -6.0),
	Vector2(17.5, -3.0),
	Vector2(18.5, 5.0),
]

# 9 个圆台建造位：沿路径内外交错，内侧位能覆盖两段路，外侧位覆盖单段。
const PAD_POSITIONS: Array[Vector2] = [
	Vector2(-15.0, -8.5),
	Vector2(-12.0, -3.0),
	Vector2(-8.5, 4.0),
	Vector2(-2.0, 9.5),
	Vector2(3.5, 7.0),
	Vector2(12.0, 11.0),
	Vector2(14.0, 3.0),
	Vector2(23.0, -2.0),
	Vector2(9.0, -10.0),
]

const PAD_RADIUS := 2.0
const GATE_POS := Vector2(18.5, 6.5)
const SPAWN_POS := Vector2(-25.0, -15.0)

# ---- 塔 -------------------------------------------------------------------
const TOWER_ORDER: Array[String] = ["archer", "cannon", "storm", "frost"]
const TOWER_MAX_LEVEL := 3
const TOWER_SELL_RATE := 0.7

const TOWERS := {
	"archer": {
		"name": "穿林弩塔", "role": "单体 · 物理", "icon": "bow",
		"cost": 60, "upgrade": [55, 85],
		"damage": 15.0, "interval": 0.55, "range": 8.6,
		"color": Color("#6E8F5B"), "accent": Color("#D8F29A"),
		"desc": "高射速单体弩箭。便宜可靠，对重甲单位伤害被削减。",
		"tips": "克疾行、唤灵；怕锈壳兽的护甲。",
	},
	"cannon": {
		"name": "鸣火重炮", "role": "范围 · 物理", "icon": "cannon",
		"cost": 95, "upgrade": [80, 120],
		"damage": 36.0, "interval": 1.65, "range": 9.4, "aoe": 2.8,
		"color": Color("#8B5A3C"), "accent": Color("#FFB35C"),
		"desc": "抛射爆裂弹，落点范围伤害。单发高伤，适合清理集群与破甲。",
		"tips": "克集群、锈壳；射速慢，怕高速漏怪。",
	},
	"storm": {
		"name": "引雷尖塔", "role": "链式 · 魔法", "icon": "bolt",
		"cost": 85, "upgrade": [75, 110],
		"damage": 22.0, "interval": 1.2, "range": 8.2,
		"chain": 3, "chain_range": 4.2,
		"color": Color("#5A4B79"), "accent": Color("#B49CFF"),
		"desc": "闪电在 3 个目标间跳跃，魔法伤害无视护甲。",
		"tips": "克锈壳、成排小怪；对分散目标效率低。",
	},
	"frost": {
		"name": "霜苔图腾", "role": "减速 · 魔法", "icon": "frost",
		"cost": 70, "upgrade": [60, 90],
		"damage": 8.0, "interval": 0.95, "range": 7.8,
		"aoe": 2.8, "slow": 0.42, "slow_time": 1.8,
		"color": Color("#4E7078"), "accent": Color("#8FE0FF"),
		"desc": "霜爆在落点扩散，造成少量魔法伤害并减速范围内敌人。",
		"tips": "克疾行与集群；对减速抗性高的目标收益低。",
	},
}

# 每级成长：伤害 / 射程 / 射速（间隔倍率）/ 减速加成 / 链数加成
const TOWER_DMG_MULT: Array[float] = [1.0, 1.55, 2.15]
const TOWER_RANGE_MULT: Array[float] = [1.0, 1.08, 1.16]
const TOWER_INTERVAL_MULT: Array[float] = [1.0, 0.94, 0.88]
const TOWER_SLOW_ADD: Array[float] = [0.0, 0.08, 0.16]
const TOWER_CHAIN_ADD: Array[int] = [0, 1, 2]

# ---- 敌人 -----------------------------------------------------------------
const ENEMY_ORDER: Array[String] = ["walker", "runner", "iron", "summoner"]
const BOSS_KIND := "boss"

const ENEMIES := {
	"walker": {
		"name": "苔甲行者", "role": "基础",
		"hp": 60.0, "speed": 3.1, "armor": 0.0, "magic_resist": 0.0, "slow_resist": 0.0,
		"bounty": 6, "leak": 1, "radius": 0.5, "height": 1.6,
		"color": Color("#93A07C"), "accent": Color("#F4EDC6"),
	},
	"runner": {
		"name": "灰风兽", "role": "疾行",
		"hp": 42.0, "speed": 5.6, "armor": 0.0, "magic_resist": 0.0, "slow_resist": 0.0,
		"bounty": 5, "leak": 1, "radius": 0.45, "height": 1.0,
		"color": Color("#8A715C"), "accent": Color("#F0D09A"),
	},
	"iron": {
		"name": "锈壳兽", "role": "重甲",
		"hp": 200.0, "speed": 2.2, "armor": 5.0, "magic_resist": 0.0, "slow_resist": 0.15,
		"bounty": 12, "leak": 2, "radius": 0.8, "height": 1.5,
		"color": Color("#8A7560"), "accent": Color("#E8B878"),
	},
	"summoner": {
		"name": "唤灵者", "role": "召唤",
		"hp": 130.0, "speed": 2.8, "armor": 0.0, "magic_resist": 0.1, "slow_resist": 0.1,
		"bounty": 14, "leak": 1, "radius": 0.55, "height": 2.0,
		"summon_kind": "spawnling", "summon_interval": 4.5, "summon_max": 3,
		"color": Color("#4E5C72"), "accent": Color("#A8F0D0"),
	},
	"spawnling": {
		"name": "骸尘", "role": "召唤物",
		"hp": 36.0, "speed": 3.7, "armor": 0.0, "magic_resist": 0.0, "slow_resist": 0.0,
		"bounty": 2, "leak": 1, "radius": 0.38, "height": 0.85,
		"color": Color("#6E756B"), "accent": Color("#E3EFD5"),
	},
	"boss": {
		"name": "熔心巨像", "role": "首领",
		"hp": 2400.0, "speed": 1.2, "armor": 6.0, "magic_resist": 0.1, "slow_resist": 0.5,
		"bounty": 150, "leak": 20, "radius": 1.25, "height": 3.4,
		"boss": true,
		"color": Color("#604238"), "accent": Color("#FF8A45"),
	},
}

# 每波基础血量倍率；召唤物继承召唤时的波次倍率。
const WAVE_HP_STEP := 0.10
const WAVE_SPEED_STEP := 0.012

# ---- 波次 -----------------------------------------------------------------
# groups: 相对波次开始的出现时间 at、数量 count、间隔 spacing。
const WAVES := [
	{
		"name": "苔径初醒", "bonus": 25, "preview": ["walker"],
		"groups": [
			{"kind": "walker", "count": 8, "at": 0.0, "spacing": 0.9},
		],
	},
	{
		"name": "风影疾行", "bonus": 30, "preview": ["walker", "runner"],
		"groups": [
			{"kind": "walker", "count": 10, "at": 0.0, "spacing": 0.7},
			{"kind": "runner", "count": 4, "at": 8.0, "spacing": 0.8},
		],
	},
	{
		"name": "铁壳推进", "bonus": 35, "preview": ["iron"],
		"groups": [
			{"kind": "walker", "count": 6, "at": 0.0, "spacing": 0.8},
			{"kind": "iron", "count": 4, "at": 6.0, "spacing": 2.4},
		],
	},
	{
		"name": "亡语回响", "bonus": 40, "preview": ["summoner", "runner"],
		"groups": [
			{"kind": "runner", "count": 8, "at": 0.0, "spacing": 0.5},
			{"kind": "summoner", "count": 2, "at": 6.0, "spacing": 4.0},
			{"kind": "walker", "count": 6, "at": 10.0, "spacing": 0.8},
		],
	},
	{
		"name": "暮色合围", "bonus": 50, "preview": ["iron", "summoner", "runner"],
		"groups": [
			{"kind": "iron", "count": 7, "at": 0.0, "spacing": 2.0},
			{"kind": "summoner", "count": 2, "at": 5.0, "spacing": 5.0},
			{"kind": "runner", "count": 12, "at": 9.0, "spacing": 0.45},
			{"kind": "walker", "count": 8, "at": 14.0, "spacing": 0.7},
		],
	},
	{
		"name": "熔心降临", "bonus": 80, "preview": ["boss", "summoner"],
		"boss": true,
		"groups": [
			{"kind": "walker", "count": 10, "at": 0.0, "spacing": 0.8},
			{"kind": "runner", "count": 8, "at": 5.0, "spacing": 0.6},
			{"kind": "boss", "count": 1, "at": 10.0, "spacing": 1.0},
			{"kind": "summoner", "count": 3, "at": 16.0, "spacing": 5.0},
		],
	},
]

# ---- 经济 / 节奏 ----------------------------------------------------------
const START_GOLD := 220
const START_LIVES := 20
const FIRST_PREP := 18.0
const PREP_TIME := 15.0
const EARLY_CALL_RATE := 0.7
const EARLY_CALL_CAP := 18
const SPEEDS: Array[float] = [1.0, 2.0, 3.0]

# ---- 新敌人提示 -----------------------------------------------------------
const INTRO_TEXT := {
	"iron": "新敌人：锈壳兽 / 重甲，物理伤害被削减",
	"summoner": "新敌人：唤灵者 / 行进时召唤骸尘",
	"boss": "终局：熔心巨像 / 重甲 · 减速抗性 50%",
}

# ---- 工具函数 -------------------------------------------------------------
static func tower_def(kind: String) -> Dictionary:
	return TOWERS.get(kind, TOWERS["archer"])

static func enemy_def(kind: String) -> Dictionary:
	return ENEMIES.get(kind, ENEMIES["walker"])

static func wave_def(index_1based: int) -> Dictionary:
	var i := clampi(index_1based - 1, 0, WAVES.size() - 1)
	return WAVES[i]

static func wave_hp_scale(wave_1based: int) -> float:
	return 1.0 + WAVE_HP_STEP * float(maxi(0, wave_1based - 1))

static func wave_speed_scale(wave_1based: int) -> float:
	return 1.0 + WAVE_SPEED_STEP * float(maxi(0, wave_1based - 1))

static func tower_damage(kind: String, level: int) -> float:
	var def := tower_def(kind)
	return float(def["damage"]) * TOWER_DMG_MULT[clampi(level - 1, 0, 2)]

static func tower_range(kind: String, level: int) -> float:
	var def := tower_def(kind)
	return float(def["range"]) * TOWER_RANGE_MULT[clampi(level - 1, 0, 2)]

static func tower_interval(kind: String, level: int) -> float:
	var def := tower_def(kind)
	return float(def["interval"]) * TOWER_INTERVAL_MULT[clampi(level - 1, 0, 2)]

static func tower_aoe(kind: String, level: int) -> float:
	var def := tower_def(kind)
	var base := float(def.get("aoe", 0.0))
	return base * (1.0 + 0.12 * float(level - 1))

static func tower_slow(kind: String, level: int) -> float:
	var def := tower_def(kind)
	var base := float(def.get("slow", 0.0))
	if base <= 0.0:
		return 0.0
	return minf(0.7, base + TOWER_SLOW_ADD[clampi(level - 1, 0, 2)])

static func tower_chain(kind: String, level: int) -> int:
	var def := tower_def(kind)
	var base := int(def.get("chain", 0))
	if base <= 0:
		return 0
	return base + TOWER_CHAIN_ADD[clampi(level - 1, 0, 2)]

static func tower_upgrade_cost(kind: String, level: int) -> int:
	var def := tower_def(kind)
	var costs: Array = def["upgrade"]
	if level - 1 < 0 or level - 1 >= costs.size():
		return -1
	return int(costs[level - 1])

static func fmt_gold(v: int) -> String:
	return str(v)
