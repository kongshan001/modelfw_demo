class_name ChickenData
extends RefCounted

## 咯咯农场 · 数据表
## 所有单位/词条/阵型/羁绊/波次均为本项目原创数值；参考视频只研究抽象循环。

const SQUAD_SIZE := 4            # 每窝鸡出 4 只
const CHICKEN_MAX := 6 * SQUAD_SIZE
const DEPLOY_MAX := 6
const ROSTER_MAX := 8
const START_GRAIN := 60
const HATCH_COST := 14
const FEED_BASE := 12
const FEED_STEP := 8
const LEVEL_MAX := 5
const COOP_MAX_HP := 20
const MONSTER_MAX := 64
const PROJECTILE_MAX := 48
const MAX_WAVES := 6
const WAVE_GAP := 2.6            # 清波后的整备时间
const FIRST_WAVE_DELAY := 3.0

const SPEED_STEPS := [1.0, 2.0, 3.0]

const TYPES := [
	{
		"id": "iron", "name": "铁羽卫", "role": "前排", "tag": "坦克 · 护盾",
		"hp": 190.0, "atk": 9.0, "interval": 1.15, "range": 80.0, "heal": 0.0,
		"skill": "铁壁", "skill_cd": 10.0,
		"desc": "厚甲顶在前排。技能「铁壁」为整窝铁羽卫套上护盾。",
		"prefer_x": 40.0, "color": "#cfd6d9", "accent": "#7d8b92"
	},
	{
		"id": "pecker", "name": "啄啄兵", "role": "近战", "tag": "输出 · 连击",
		"hp": 95.0, "atk": 13.0, "interval": 0.55, "range": 66.0, "heal": 0.0,
		"skill": "三连啄", "skill_cd": 8.0,
		"desc": "贴脸猛啄，攻速极快。技能「三连啄」瞬发三次重啄。",
		"prefer_x": 22.0, "color": "#f4d7a1", "accent": "#c4783a"
	},
	{
		"id": "slinger", "name": "弹弓手", "role": "远程", "tag": "远程 · 单体",
		"hp": 70.0, "atk": 17.0, "interval": 1.2, "range": 300.0, "heal": 0.0,
		"skill": "穿云箭", "skill_cd": 9.0,
		"desc": "站在后排弹石子。技能「穿云箭」贯穿一条线上的敌人。",
		"prefer_x": -26.0, "color": "#f7e9b8", "accent": "#b98b2e"
	},
	{
		"id": "healer", "name": "药草鸡", "role": "辅助", "tag": "治疗 · 鼓舞",
		"hp": 80.0, "atk": 4.0, "interval": 1.8, "range": 240.0, "heal": 10.0,
		"skill": "咕咕鼓舞", "skill_cd": 11.0,
		"desc": "不啄怪物，只给同伴回血。技能「咕咕鼓舞」群疗并提升攻速。",
		"prefer_x": -46.0, "color": "#e9f0d0", "accent": "#5f9a45"
	},
	{
		"id": "bomber", "name": "爆竹鸡", "role": "特殊", "tag": "范围 · 眩晕",
		"hp": 90.0, "atk": 20.0, "interval": 1.9, "range": 270.0, "heal": 0.0,
		"skill": "轰天大爆", "skill_cd": 9.0,
		"desc": "往怪堆里扔蛋。技能「轰天大爆」大范围爆炸并短暂眩晕。",
		"prefer_x": 0.0, "color": "#f3c2a0", "accent": "#c4472f"
	}
]

const TRAITS := [
	{"id": "sturdy", "name": "健壮", "desc": "生命 +25%", "hp": 1.25},
	{"id": "swift", "name": "快啄", "desc": "攻速 +15%", "interval": 0.85},
	{"id": "sharp", "name": "锐喙", "desc": "攻击 +18%", "atk": 1.18},
	{"id": "farsight", "name": "远眺", "desc": "射程 +22%", "range": 1.22},
	{"id": "brave", "name": "群胆", "desc": "全队攻击 +8%（光环）", "aura_atk": 0.08},
	{"id": "leech", "name": "嗜血", "desc": "造成伤害回复 18%", "leech": 0.18}
]

const NAMES := {
	"iron": ["铁盔", "墩墩", "石蛋", "铠甲"],
	"pecker": ["豆豆", "快嘴", "三啄", "小豆"],
	"slinger": ["黄米", "弹弹", "弓弓", "石粒"],
	"healer": ["青芽", "薄荷", "咕咕", "草草"],
	"bomber": ["红炮", "霹雳", "爆爆", "火苗"]
}

const FORMATIONS := [
	{
		"id": "spear", "name": "锋矢阵", "desc": "攻击 +15%，生命 -8%",
		"atk": 1.15, "hp": 0.92, "range_add": 0.0, "ranged_atk": 1.0,
		"anchors": [
			Vector2(736, 270), Vector2(736, 352), Vector2(736, 434),
			Vector2(618, 306), Vector2(618, 388), Vector2(618, 470)
		]
	},
	{
		"id": "square", "name": "方圆阵", "desc": "生命 +20%，攻击 -8%",
		"atk": 0.92, "hp": 1.20, "range_add": 0.0, "ranged_atk": 1.0,
		"anchors": [
			Vector2(700, 280), Vector2(712, 360), Vector2(700, 440),
			Vector2(592, 296), Vector2(592, 376), Vector2(592, 456)
		]
	},
	{
		"id": "wing", "name": "雁行阵", "desc": "远程射程 +60，远程攻击 +10%",
		"atk": 1.0, "hp": 1.05, "range_add": 60.0, "ranged_atk": 1.10,
		"anchors": [
			Vector2(760, 246), Vector2(760, 342), Vector2(760, 438),
			Vector2(668, 294), Vector2(668, 390), Vector2(668, 486)
		]
	}
]

const MONSTERS := [
	{
		"id": "slime", "name": "黏黏怪", "tier": "小怪",
		"hp": 62.0, "atk": 7.0, "interval": 1.2, "range": 38.0, "speed": 44.0,
		"leak": 1, "reward": 1, "radius": 16.0
	},
	{
		"id": "fang", "name": "牙牙兽", "tier": "小怪",
		"hp": 100.0, "atk": 11.0, "interval": 0.9, "range": 44.0, "speed": 82.0,
		"leak": 1, "reward": 2, "radius": 19.0
	},
	{
		"id": "golem", "name": "独眼岩", "tier": "精英",
		"hp": 560.0, "atk": 26.0, "interval": 1.6, "range": 52.0, "speed": 36.0,
		"leak": 4, "reward": 5, "radius": 27.0
	},
	{
		"id": "boss", "name": "荒原角王", "tier": "首领",
		"hp": 3400.0, "atk": 44.0, "interval": 2.0, "range": 120.0, "speed": 28.0,
		"leak": 10, "reward": 30, "radius": 50.0
	}
]

const WAVES := [
	{
		"label": "第一波", "groups": [
			{"type": "slime", "count": 8, "gap": 0.9, "start": 0.5}
		]
	},
	{
		"label": "第二波", "groups": [
			{"type": "slime", "count": 10, "gap": 0.8, "start": 0.0},
			{"type": "fang", "count": 3, "gap": 1.2, "start": 3.0}
		]
	},
	{
		"label": "第三波", "groups": [
			{"type": "slime", "count": 8, "gap": 0.7, "start": 0.0},
			{"type": "fang", "count": 6, "gap": 0.9, "start": 1.5},
			{"type": "golem", "count": 1, "gap": 1.0, "start": 5.0}
		]
	},
	{
		"label": "第四波", "groups": [
			{"type": "slime", "count": 10, "gap": 0.6, "start": 0.0},
			{"type": "fang", "count": 8, "gap": 0.7, "start": 1.0},
			{"type": "golem", "count": 2, "gap": 4.0, "start": 3.0}
		]
	},
	{
		"label": "第五波", "groups": [
			{"type": "slime", "count": 12, "gap": 0.55, "start": 0.0},
			{"type": "fang", "count": 10, "gap": 0.6, "start": 1.0},
			{"type": "golem", "count": 3, "gap": 3.0, "start": 2.0}
		]
	},
	{
		"label": "首领波", "groups": [
			{"type": "boss", "count": 1, "gap": 1.0, "start": 1.0},
			{"type": "slime", "count": 8, "gap": 1.0, "start": 2.0},
			{"type": "fang", "count": 4, "gap": 1.5, "start": 5.0},
			{"type": "golem", "count": 2, "gap": 5.0, "start": 8.0}
		]
	}
]

## 魔物沿这条小路从右侧林子涌向左侧鸡舍。
const PATH := [
	Vector2(1250, 356), Vector2(1148, 322), Vector2(1032, 398),
	Vector2(918, 352), Vector2(806, 410), Vector2(696, 366),
	Vector2(596, 412), Vector2(500, 376), Vector2(404, 402),
	Vector2(306, 362), Vector2(214, 358), Vector2(168, 360)
]

const SYNERGIES := [
	{"id": "iron2", "name": "铁壁同心", "desc": "≥2 窝铁羽卫：全队生命 +10%"},
	{"id": "slinger2", "name": "万箭齐发", "desc": "≥2 窝弹弓手：远程攻击 +18%"},
	{"id": "healer2", "name": "妙手回春", "desc": "≥2 窝药草鸡：治疗量 +35%"},
	{"id": "mixed3", "name": "百鸡争鸣", "desc": "≥3 种鸡：全队攻速 +8%"}
]

const HELP_TEXT := "孵化 → 喂食 → 编队 → 出发。\n" \
	+ "每窝鸡 4 只，最多上阵 6 窝（24 只）。\n" \
	+ "词条与羁绊会改变整窝属性；阵型影响站位和攻防。\n" \
	+ "战斗全自动：挡住魔物，别让它们摸到鸡舍。\n" \
	+ "快捷键：空格 开战/暂停，1/2/3 换阵，M 倍速，R 重开。"


static func type_by_id(id: String) -> Dictionary:
	for t in TYPES:
		if String(t["id"]) == id:
			return t
	return {}


static func type_index(id: String) -> int:
	for i in TYPES.size():
		if String(TYPES[i]["id"]) == id:
			return i
	return 0


static func monster_by_id(id: String) -> Dictionary:
	for m in MONSTERS:
		if String(m["id"]) == id:
			return m
	return {}


static func monster_index(id: String) -> int:
	for i in MONSTERS.size():
		if String(MONSTERS[i]["id"]) == id:
			return i
	return 0


static func trait_by_id(id: String) -> Dictionary:
	for tr in TRAITS:
		if String(tr["id"]) == id:
			return tr
	return {}


static func formation_at(index: int) -> Dictionary:
	return FORMATIONS[clampi(index, 0, FORMATIONS.size() - 1)]


static func feed_cost(level: int) -> int:
	return FEED_BASE + FEED_STEP * maxi(0, level - 1)


static func sell_value(level: int) -> int:
	return 8 + 6 * maxi(0, level - 1)
