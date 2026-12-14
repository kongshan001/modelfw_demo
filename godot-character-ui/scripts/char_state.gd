class_name CharState
extends RefCounted

# Data model for the character-attribute UI. Pure logic (no nodes), so the
# headless smoke can drive it directly.
#
# Initial numbers mirror the measured reference frame (level 95, 五维 136 /
# 105 / 678 / 105 / 203, 潜力 0, 战斗属性 2541 / 2313 / 1563 / 832 / 433 /
# 637) so the default view is a 1:1 layout match. Derived-stat coefficients
# follow the published attribute rules of the reference genre (体质 +10
# 气血, 魔力 +0.7 灵力, 力量 +0.7 攻击, 耐力 +1.5 防御, 敏捷 +0.7 速度 plus
# the small 0.1/0.4 cross terms); the flat "equipment" part is solved from the
# initial numbers.

signal changed

const STAT_KEYS := ["ti", "mo", "li", "nai", "min"]
const STAT_NAMES := ["体质", "魔力", "力量", "耐力", "敏捷"]
const COMBAT_NAMES := ["气血", "魔法", "攻击", "防御", "速度", "灵力"]

# flat part of the derived-stat formulas (solved from the reference frame)
const F_HP := 1181.0
const F_MP := 1578.0
const F_ATK := 1088.4
const F_DEF := 674.5
const F_SPD := 199.0
const F_SPI := 268.2

var name_text := "云璃"
var sect := "灵汐谷"
var title := "云璃仙子"
var clan := "青岚阁"
var level := 95
var rank := "正六品灵羽卫"
var fame := 800
var exp_now := 6155324
var exp_max := 11897021
var vigor := 1910
var vigor_max := 1930

var origin := [136, 105, 678, 105, 203]
var base := [136, 105, 678, 105, 203]
var allocated := [0, 0, 0, 0, 0]
var potential := 0

# add-point schemes; ratios are per 10 potential points -> [体, 魔, 力, 耐, 敏]
var schemes_rec: Array = [
	{"id": "9li1min", "label": "9力1敏", "ratios": [0, 0, 9, 0, 1], "pct": "36.1%选择"},
	{"id": "10li", "label": "10力", "ratios": [0, 0, 10, 0, 0], "pct": "27.6%选择"},
	{"id": "1ti8li1nai", "label": "1体8力1耐", "ratios": [1, 0, 8, 1, 0], "pct": "6.9%选择"},
]
var schemes_other: Array = [
	{"id": "8li2min", "label": "8力2敏", "ratios": [0, 0, 8, 0, 2], "pct": "5.2%选择"},
	{"id": "1ti7li2nai", "label": "1体7力2耐", "ratios": [1, 0, 7, 2, 0], "pct": "4.4%选择"},
	{"id": "2ti6li2nai", "label": "2体6力2耐", "ratios": [2, 0, 6, 2, 0], "pct": "2.1%选择"},
]
var custom_ratio := [0, 0, 10, 0, 0]
var active_scheme_id := "9li1min"
# 0/1/2 quick-scheme buttons on the character stage
var slot_scheme_ids := ["9li1min", "10li", "1ti7li2nai"]
var active_slot := 0
var scheme_switch_count := 0
var level_up_count := 0
var reset_count := 0


func all_schemes() -> Array:
	var out: Array = []
	out.append_array(schemes_rec)
	out.append_array(schemes_other)
	return out


func scheme_by_id(id: String) -> Dictionary:
	if id == "custom":
		return {"id": "custom", "label": ratio_label(custom_ratio), "ratios": custom_ratio.duplicate(), "pct": "自定义"}
	for s in all_schemes():
		if s["id"] == id:
			return s
	return schemes_rec[0]


func active_scheme() -> Dictionary:
	return scheme_by_id(active_scheme_id)


static func ratio_label(ratios: Array) -> String:
	var parts: Array = []
	var chars := ["体", "魔", "力", "耐", "敏"]
	var all_zero := true
	for i in range(5):
		if int(ratios[i]) > 0:
			parts.append("%d%s" % [int(ratios[i]), chars[i]])
			all_zero = false
	if all_zero:
		return "未分配"
	return "".join(parts)


func combat() -> Dictionary:
	var ti: float = float(base[0])
	var mo: float = float(base[1])
	var li: float = float(base[2])
	var nai: float = float(base[3])
	var mn: float = float(base[4])
	return {
		"气血": int(round(F_HP + ti * 10.0)),
		"魔法": int(round(F_MP + mo * 7.0)),
		"攻击": int(round(F_ATK + li * 0.7)),
		"防御": int(round(F_DEF + nai * 1.5)),
		"速度": int(round(F_SPD + mn * 0.7 + (ti + li + nai) * 0.1)),
		"灵力": int(round(F_SPI + mo * 0.7 + ti * 0.1 + li * 0.4 + nai * 0.1)),
	}


func combat_value(name_key: String) -> int:
	return int(combat()[name_key])


func power() -> int:
	var c := combat()
	var p: float = c["气血"] * 0.8 + c["魔法"] * 0.3 + c["攻击"] * 3.0 + c["防御"] * 2.0 + c["速度"] * 1.5 + c["灵力"] * 1.2
	return int(round(p))


func hp_pair() -> String:
	var c := combat()
	return "%d/%d" % [c["气血"], c["气血"]]


func mp_pair() -> String:
	var c := combat()
	return "%d/%d" % [c["魔法"], c["魔法"]]


func allocated_total() -> int:
	var t := 0
	for v in allocated:
		t += int(v)
	return t


func can_alloc(i: int) -> bool:
	return potential > 0 and i >= 0 and i < 5


func can_dealloc(i: int) -> bool:
	return i >= 0 and i < 5 and int(allocated[i]) > 0


func add_point(i: int) -> bool:
	if not can_alloc(i):
		return false
	base[i] = int(base[i]) + 1
	potential -= 1
	allocated[i] = int(allocated[i]) + 1
	changed.emit()
	return true


func remove_point(i: int) -> bool:
	if not can_dealloc(i):
		return false
	base[i] = int(base[i]) - 1
	allocated[i] = int(allocated[i]) - 1
	potential += 1
	changed.emit()
	return true


func reset_allocated() -> int:
	var total := allocated_total()
	if total > 0:
		for i in range(5):
			base[i] = int(base[i]) - int(allocated[i])
			allocated[i] = 0
		potential += total
		reset_count += 1
		changed.emit()
	return total


func level_up() -> Dictionary:
	var before := level
	level += 1
	for i in range(5):
		base[i] = int(base[i]) + 1
	potential += 5
	exp_now = max(0, exp_now - exp_max)
	exp_max = int(round(exp_max * 1.05))
	level_up_count += 1
	changed.emit()
	return {"before": before, "after": level, "potential_gain": 5, "stat_gain": 1}


func use_vigor(cost: int = 10) -> int:
	if vigor < cost:
		return -1
	vigor -= cost
	changed.emit()
	return vigor


func apply_scheme(id: String) -> bool:
	if id == "custom":
		if ratio_sum(custom_ratio) != 10:
			return false
	else:
		if scheme_by_id(id).is_empty() or scheme_by_id(id)["id"] != id:
			return false
	active_scheme_id = id
	for k in range(slot_scheme_ids.size()):
		if slot_scheme_ids[k] == id:
			active_slot = k
	scheme_switch_count += 1
	changed.emit()
	return true


func switch_slot(slot: int) -> bool:
	if slot < 0 or slot >= slot_scheme_ids.size():
		return false
	var id: String = slot_scheme_ids[slot]
	active_scheme_id = id
	active_slot = slot
	scheme_switch_count += 1
	changed.emit()
	return true


func set_custom_ratio(ratios: Array) -> void:
	for i in range(5):
		custom_ratio[i] = int(ratios[i])


static func ratio_sum(ratios: Array) -> int:
	var s := 0
	for v in ratios:
		s += int(v)
	return s


func ratio_preview(ratios: Array) -> String:
	# preview of how 5 potential points would be split under this ratio
	var parts: Array = []
	for i in range(5):
		var v: float = float(ratios[i]) * 5.0 / 10.0
		if v >= 0.5:
			parts.append("%s +%d" % [STAT_NAMES[i], int(round(v))])
	if parts.is_empty():
		return "每 5 点潜力：未分配"
	return "每 5 点潜力：" + "、".join(parts)


func tooltip_for(key: String) -> String:
	match key:
		"气血":
			return "1点体质增加10点气血"
		"魔法":
			return "1点魔力增加7点魔法"
		"攻击":
			return "1点力量增加0.7点攻击"
		"防御":
			return "1点耐力增加1.5点防御"
		"速度":
			return "1点敏捷增加0.7点速度"
		"灵力":
			return "1点魔力增加0.7点灵力"
		"体质":
			return "增加体质可提高气血上限、速度与灵力"
		"魔力":
			return "增加魔力可提高灵力"
		"力量":
			return "增加力量可提高攻击、速度与灵力"
		"耐力":
			return "增加耐力可提高防御、速度与灵力"
		"敏捷":
			return "增加敏捷可提高速度"
		"潜力":
			return "升级获得潜力点；点击此处打开加点方案，用 +/− 分配"
	return ""
