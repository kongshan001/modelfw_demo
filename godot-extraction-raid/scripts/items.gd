extends RefCounted
## 残响中继站 · 9 类原创战利品数据表（纯逻辑，可 headless 测试）。
## 字段：id / name / rarity(0-3) / value(回响点) / stack_max / grid(占格) / kind / desc。
## 稀有度：0 普通、1 精良、2 稀有、3 绝密。

const RARITY_NAMES := ["普通", "精良", "稀有", "绝密"]
const RARITY_COLORS := [
	Color("9aa6c4"),
	Color("5fe3c0"),
	Color("ffb86b"),
	Color("ff7aa8"),
]

const ITEM_LIST := [
	{
		"id": "echo_chip", "name": "回响晶片", "rarity": 0, "value": 22,
		"stack_max": 8, "grid": Vector2i(1, 1), "kind": "currency",
		"desc": "旧中继站的检修代币，边缘还留着频段编号。撤离后自动换算成回响点。",
	},
	{
		"id": "medgel", "name": "急救凝胶", "rarity": 0, "value": 26,
		"stack_max": 3, "grid": Vector2i(1, 1), "kind": "consumable", "heal": 45,
		"desc": "停播那年封存的急救凝胶。在背包中选中后按 U 使用，回复 45 点生命。",
	},
	{
		"id": "copper_coil", "name": "漆包铜线", "rarity": 0, "value": 36,
		"stack_max": 5, "grid": Vector2i(1, 1), "kind": "material",
		"desc": "成卷的漆包铜线，绝缘皮已经发脆，回收商照单全收。",
	},
	{
		"id": "vacuum_tube", "name": "真空管", "rarity": 1, "value": 78,
		"stack_max": 3, "grid": Vector2i(1, 1), "kind": "material",
		"desc": "老式发射机的玻璃真空管，灯丝在暗处泛着暖光。",
	},
	{
		"id": "cell_pack", "name": "镉镍电池组", "rarity": 1, "value": 88,
		"stack_max": 2, "grid": Vector2i(1, 1), "kind": "material",
		"desc": "还有余电的加固电池组，接口规格早已停产。",
	},
	{
		"id": "tape_reel", "name": "母带磁带", "rarity": 1, "value": 96,
		"stack_max": 3, "grid": Vector2i(1, 1), "kind": "material",
		"desc": "缠绕着停播前最后一段广播的磁带，收藏家愿意出价。",
	},
	{
		"id": "scope_mini", "name": "便携示波器", "rarity": 2, "value": 168,
		"stack_max": 1, "grid": Vector2i(2, 1), "kind": "material",
		"desc": "带防震外壳的手持示波器，占两个背包格，屏幕仍有波形。",
	},
	{
		"id": "signal_core", "name": "蓝色信号芯", "rarity": 2, "value": 232,
		"stack_max": 2, "grid": Vector2i(1, 1), "kind": "material",
		"desc": "在机柜深处缓慢脉动的青色晶芯，贴近能听见细弱的嗡鸣。",
	},
	{
		"id": "master_plate", "name": "主控母盘", "rarity": 3, "value": 470,
		"stack_max": 1, "grid": Vector2i(2, 2), "kind": "material",
		"desc": "镀金主控母盘，四角占满背包。主控守夜人会为它拼命。",
	},
]

# 箱子掉落权重：[普通箱, 精英箱]
const ROLL_WEIGHTS := {
	"echo_chip": [26, 16],
	"medgel": [15, 10],
	"copper_coil": [24, 15],
	"vacuum_tube": [14, 17],
	"cell_pack": [10, 14],
	"tape_reel": [8, 13],
	"scope_mini": [4, 10],
	"signal_core": [2, 8],
	"master_plate": [1, 5],
}

# 单次掉落数量：[min, max]
const ROLL_AMOUNTS := {
	"echo_chip": [2, 5],
	"medgel": [1, 2],
	"copper_coil": [1, 3],
	"vacuum_tube": [1, 2],
	"cell_pack": [1, 1],
	"tape_reel": [1, 2],
	"scope_mini": [1, 1],
	"signal_core": [1, 1],
	"master_plate": [1, 1],
}

static var _by_id: Dictionary = {}


static func _ensure() -> void:
	if not _by_id.is_empty():
		return
	for item in ITEM_LIST:
		_by_id[item["id"]] = item


static func all_ids() -> Array:
	return ROLL_WEIGHTS.keys()


static func get_item(id: String) -> Dictionary:
	_ensure()
	if _by_id.has(id):
		return _by_id[id]
	return {}


static func has_item(id: String) -> bool:
	_ensure()
	return _by_id.has(id)


static func dims(id: String) -> Vector2i:
	var item: Dictionary = get_item(id)
	if item.is_empty():
		return Vector2i.ZERO
	var grid: Vector2i = item["grid"]
	return grid


static func rarity_name(rarity: int) -> String:
	return RARITY_NAMES[clampi(rarity, 0, RARITY_NAMES.size() - 1)]


static func rarity_color(rarity: int) -> Color:
	var c: Color = RARITY_COLORS[clampi(rarity, 0, RARITY_COLORS.size() - 1)]
	return c


static func chest_seed(index: int, tier: int) -> int:
	return index * 6151 + tier * 257 + 43


static func roll_chest(rng: RandomNumberGenerator, tier: int) -> Array:
	_ensure()
	var tier_col := clampi(tier, 0, 1)
	var rolls := 2 + (rng.randi() % 2)  # 2–3 次抽取
	var merged: Dictionary = {}
	var best_rarity := -1
	for _i in range(rolls):
		var total := 0
		for id in ROLL_WEIGHTS:
			var w: Array = ROLL_WEIGHTS[id]
			total += int(w[tier_col])
		var pick := rng.randi() % total
		var chosen := ""
		for id in ROLL_WEIGHTS:
			var w: Array = ROLL_WEIGHTS[id]
			pick -= int(w[tier_col])
			if pick < 0:
				chosen = id
				break
		if chosen == "":
			chosen = "echo_chip"
		var amounts: Array = ROLL_AMOUNTS[chosen]
		var lo: int = int(amounts[0])
		var hi: int = int(amounts[1])
		var count := lo + (rng.randi() % (hi - lo + 1))
		merged[chosen] = int(merged.get(chosen, 0)) + count
		var item: Dictionary = get_item(chosen)
		best_rarity = maxi(best_rarity, int(item["rarity"]))
	# 精英箱保底：最高稀有度不足 2 时补 1 个蓝色信号芯
	if tier_col == 1 and best_rarity < 2:
		merged["signal_core"] = int(merged.get("signal_core", 0)) + 1
	var out: Array = []
	for id in merged:
		out.append({"id": id, "count": int(merged[id])})
	return out
