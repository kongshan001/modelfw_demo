extends RefCounted
## 跨局持久化：回响点、器材柜（仓库）、3 项升级、统计；user:// JSON 存档。

const ItemsScript = preload("res://scripts/items.gd")

const DEFAULT_SAVE_PATH := "user://afterwave_save.json"
const SAVE_VERSION := 1
const STASH_BASE := 20
const STASH_PER_LEVEL := 6
const MEDGEL_BASE := 1
const DAMAGE_BASE := 17
const DAMAGE_PER_LEVEL := 3
const MAX_LEVEL := 3

const UPGRADE_ORDER := ["stash", "medgel", "damage"]
const UPGRADES := {
	"stash": {
		"name": "器材柜扩容", "desc": "器材柜容量 +6 格，带回更多稀有器材。",
		"costs": [110, 210, 350], "max_level": 3,
	},
	"medgel": {
		"name": "急救凝胶配额", "desc": "每次部署多携带 1 支急救凝胶。",
		"costs": [70, 150, 250], "max_level": 3,
	},
	"damage": {
		"name": "发射器校准", "desc": "脉冲发射器伤害 +3 / 级。",
		"costs": [130, 230, 370], "max_level": 3,
	},
}

var save_path := DEFAULT_SAVE_PATH
var credits := 0
var warehouse: Array = []  # [{id, count}]，每个条目占器材柜 1 格
var upgrades: Dictionary = {"stash": 0, "medgel": 0, "damage": 0}
var stats: Dictionary = {"runs": 0, "extractions": 0, "deaths": 0}


func _init(path := DEFAULT_SAVE_PATH) -> void:
	save_path = path
	reset()


func reset() -> void:
	credits = 0
	warehouse = []
	upgrades = {"stash": 0, "medgel": 0, "damage": 0}
	stats = {"runs": 0, "extractions": 0, "deaths": 0}


func stash_capacity() -> int:
	return STASH_BASE + STASH_PER_LEVEL * int(upgrades.get("stash", 0))


func starting_medgels() -> int:
	return MEDGEL_BASE + int(upgrades.get("medgel", 0))


func weapon_damage() -> float:
	return float(DAMAGE_BASE + DAMAGE_PER_LEVEL * int(upgrades.get("damage", 0)))


func upgrade_level(id: String) -> int:
	return int(upgrades.get(id, 0))


func next_upgrade_cost(id: String) -> int:
	if not UPGRADES.has(id):
		return -1
	var def: Dictionary = UPGRADES[id]
	var level := upgrade_level(id)
	var costs: Array = def["costs"]
	if level >= int(def["max_level"]) or level >= costs.size():
		return -1
	return int(costs[level])


func can_buy_upgrade(id: String) -> bool:
	var cost := next_upgrade_cost(id)
	return cost >= 0 and credits >= cost


func buy_upgrade(id: String) -> Dictionary:
	if not UPGRADES.has(id):
		return {"ok": false, "reason": "未知升级"}
	var cost := next_upgrade_cost(id)
	if cost < 0:
		return {"ok": false, "reason": "已满级"}
	if credits < cost:
		return {"ok": false, "reason": "回响点不足"}
	credits -= cost
	upgrades[id] = upgrade_level(id) + 1
	save()
	return {"ok": true, "id": id, "level": upgrade_level(id), "cost": cost}


func record_run(success: bool) -> void:
	stats["runs"] = int(stats.get("runs", 0)) + 1
	if success:
		stats["extractions"] = int(stats.get("extractions", 0)) + 1
	else:
		stats["deaths"] = int(stats.get("deaths", 0)) + 1


func _add_to_warehouse(id: String, count: int) -> int:
	# 返回实际放入数量；每个仓库条目占 1 格，同 id 先补堆叠。
	var item: Dictionary = ItemsScript.get_item(id)
	if item.is_empty() or count <= 0:
		return 0
	var stack_max: int = int(item["stack_max"])
	var remaining := count
	var added := 0
	for e in warehouse:
		if remaining <= 0:
			break
		if str(e["id"]) == id and int(e["count"]) < stack_max:
			var take := mini(stack_max - int(e["count"]), remaining)
			e["count"] = int(e["count"]) + take
			remaining -= take
			added += take
	var cap := stash_capacity()
	while remaining > 0 and warehouse.size() < cap:
		var take := mini(stack_max, remaining)
		warehouse.append({"id": id, "count": take})
		remaining -= take
		added += take
	return added


func transfer_loot(entries: Array) -> Dictionary:
	var stored: Array = []
	var stored_slots := 0
	var currency_credits := 0
	var overflow: Array = []
	var overflow_credits := 0
	var items_value := 0
	var snap: Array = []
	for raw in entries:
		snap.append({"id": str(raw["id"]), "count": int(raw["count"])})
	for e in snap:
		var id := str(e["id"])
		var count := int(e["count"])
		var item: Dictionary = ItemsScript.get_item(id)
		if item.is_empty() or count <= 0:
			continue
		items_value += int(item["value"]) * count
		if str(item.get("kind", "")) == "currency":
			currency_credits += int(item["value"]) * count
			continue
		var got := _add_to_warehouse(id, count)
		if got > 0:
			stored.append({"id": id, "count": got})
			stored_slots += got
		if got < count:
			var left := count - got
			overflow.append({"id": id, "count": left})
			overflow_credits += int(item["value"]) * left
	var credits_gained := currency_credits + overflow_credits
	credits += credits_gained
	record_run(true)
	save()
	return {
		"stored": stored,
		"stored_count": stored_slots,
		"currency_credits": currency_credits,
		"overflow": overflow,
		"overflow_credits": overflow_credits,
		"items_value": items_value,
		"credits_gained": credits_gained,
	}


func lose_run(entries: Array) -> Dictionary:
	var lost: Array = []
	var lost_count := 0
	var lost_value := 0
	for raw in entries:
		var id := str(raw["id"])
		var count := int(raw["count"])
		var item: Dictionary = ItemsScript.get_item(id)
		if item.is_empty() or count <= 0:
			continue
		lost.append({"id": id, "count": count})
		lost_count += count
		lost_value += int(item["value"]) * count
	record_run(false)
	save()
	return {"lost": lost, "lost_count": lost_count, "lost_value": lost_value}


func sell_warehouse() -> Dictionary:
	var total := 0
	var count := 0
	for e in warehouse:
		var item: Dictionary = ItemsScript.get_item(str(e["id"]))
		if item.is_empty():
			continue
		total += int(item["value"]) * int(e["count"])
		count += int(e["count"])
	warehouse.clear()
	credits += total
	save()
	return {"count": count, "credits": total}


func warehouse_value() -> int:
	var total := 0
	for e in warehouse:
		var item: Dictionary = ItemsScript.get_item(str(e["id"]))
		if not item.is_empty():
			total += int(item["value"]) * int(e["count"])
	return total


func to_dict() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"credits": credits,
		"warehouse": warehouse.duplicate(true),
		"upgrades": upgrades.duplicate(true),
		"stats": stats.duplicate(true),
	}


func save() -> bool:
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(to_dict(), "\t"))
	file.close()
	return true


func load_save() -> bool:
	if not FileAccess.file_exists(save_path):
		reset()
		return false
	var file := FileAccess.open(save_path, FileAccess.READ)
	if file == null:
		reset()
		return false
	var text := file.get_as_text()
	file.close()
	var json := JSON.new()
	if json.parse(text) != OK:
		reset()
		return false
	var parsed = json.data
	if not (parsed is Dictionary):
		reset()
		return false
	var data: Dictionary = parsed
	credits = maxi(0, int(data.get("credits", 0)))
	var up_raw = data.get("upgrades", {})
	upgrades = {"stash": 0, "medgel": 0, "damage": 0}
	if up_raw is Dictionary:
		for id in UPGRADE_ORDER:
			upgrades[id] = clampi(int(up_raw.get(id, 0)), 0, MAX_LEVEL)
	var st_raw = data.get("stats", {})
	stats = {"runs": 0, "extractions": 0, "deaths": 0}
	if st_raw is Dictionary:
		for k in stats.keys():
			stats[k] = maxi(0, int(st_raw.get(k, 0)))
	warehouse = []
	var wh_raw = data.get("warehouse", [])
	if wh_raw is Array:
		for raw in wh_raw:
			if not (raw is Dictionary):
				continue
			var e: Dictionary = raw
			var id := str(e.get("id", ""))
			if not ItemsScript.has_item(id):
				continue
			var item: Dictionary = ItemsScript.get_item(id)
			var smax: int = int(item["stack_max"])
			var cnt := clampi(int(e.get("count", 0)), 1, smax)
			_add_to_warehouse(id, cnt)
	return true
