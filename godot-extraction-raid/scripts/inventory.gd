extends RefCounted
## 6×4 网格背包（纯逻辑，可 headless 测试）。
## entries: [{id, count, x, y}]，x/y 为物品左上角格坐标。
## 支持 1×1 / 2×1 / 2×2 占格、堆叠拆分、首格搜索、使用、丢弃与部分放入。

const ItemsScript = preload("res://scripts/items.gd")
const COLS := 6
const ROWS := 4
const CAPACITY := 24

var entries: Array = []


func clear() -> void:
	entries.clear()


func cells_used() -> int:
	var used := 0
	for e in entries:
		var d: Vector2i = ItemsScript.dims(str(e["id"]))
		used += d.x * d.y
	return used


func cells_free() -> int:
	return CAPACITY - cells_used()


func total_count() -> int:
	var total := 0
	for e in entries:
		total += int(e["count"])
	return total


func count_of(id: String) -> int:
	var total := 0
	for e in entries:
		if str(e["id"]) == id:
			total += int(e["count"])
	return total


func value_total() -> int:
	var total := 0
	for e in entries:
		var item: Dictionary = ItemsScript.get_item(str(e["id"]))
		if not item.is_empty():
			total += int(item["value"]) * int(e["count"])
	return total


func summary() -> Dictionary:
	# 按 id 汇总 {id: count}，用于结算/展示
	var out: Dictionary = {}
	for e in entries:
		out[str(e["id"])] = int(out.get(str(e["id"]), 0)) + int(e["count"])
	return out


func snapshot() -> Array:
	var out: Array = []
	for e in entries:
		out.append({"id": str(e["id"]), "count": int(e["count"]), "x": int(e["x"]), "y": int(e["y"])})
	return out


func _entry_rect(e: Dictionary) -> Rect2i:
	var d: Vector2i = ItemsScript.dims(str(e["id"]))
	return Rect2i(int(e["x"]), int(e["y"]), d.x, d.y)


func _rect_free(x: int, y: int, w: int, h: int, ignore_index := -1) -> bool:
	if x < 0 or y < 0 or x + w > COLS or y + h > ROWS:
		return false
	var r := Rect2i(x, y, w, h)
	for i in range(entries.size()):
		if i == ignore_index:
			continue
		if r.intersects(_entry_rect(entries[i])):
			return false
	return true


func _find_spot(w: int, h: int) -> Vector2i:
	for y in range(ROWS - h + 1):
		for x in range(COLS - w + 1):
			if _rect_free(x, y, w, h):
				return Vector2i(x, y)
	return Vector2i(-1, -1)


func entry_index_at_cell(cx: int, cy: int) -> int:
	if cx < 0 or cy < 0 or cx >= COLS or cy >= ROWS:
		return -1
	for i in range(entries.size()):
		if _entry_rect(entries[i]).has_point(Vector2i(cx, cy)):
			return i
	return -1


func add_item(id: String, count: int) -> int:
	var item: Dictionary = ItemsScript.get_item(id)
	if item.is_empty() or count <= 0:
		return 0
	var stack_max: int = int(item["stack_max"])
	var grid: Vector2i = item["grid"]
	var remaining := count
	var added := 0
	# 1) 先补已有未满堆叠
	for e in entries:
		if remaining <= 0:
			break
		if str(e["id"]) == id and int(e["count"]) < stack_max:
			var room := stack_max - int(e["count"])
			var take := mini(room, remaining)
			e["count"] = int(e["count"]) + take
			remaining -= take
			added += take
	# 2) 再找空位新开堆叠
	while remaining > 0:
		var spot := _find_spot(grid.x, grid.y)
		if spot.x < 0:
			break
		var take := mini(stack_max, remaining)
		entries.append({"id": id, "count": take, "x": spot.x, "y": spot.y})
		remaining -= take
		added += take
	return added


func add_loot(loot: Array) -> Dictionary:
	var added_map: Dictionary = {}
	var missed: Array = []
	var added_total := 0
	var missed_total := 0
	for raw in loot:
		if not (raw is Dictionary):
			continue
		var entry: Dictionary = raw
		var id := str(entry.get("id", ""))
		var count := int(entry.get("count", 0))
		if count <= 0 or not ItemsScript.has_item(id):
			continue
		var got := add_item(id, count)
		if got > 0:
			added_map[id] = int(added_map.get(id, 0)) + got
			added_total += got
		if got < count:
			missed.append({"id": id, "count": count - got})
			missed_total += count - got
	return {
		"added": added_map,
		"missed": missed,
		"added_total": added_total,
		"missed_total": missed_total,
	}


func remove_at(index: int, count := 0) -> Dictionary:
	if index < 0 or index >= entries.size():
		return {"ok": false}
	var e: Dictionary = entries[index]
	var have := int(e["count"])
	var take := have if (count <= 0 or count >= have) else count
	if take >= have:
		entries.remove_at(index)
	else:
		e["count"] = have - take
	return {"ok": true, "id": str(e["id"]), "count": take}


func use_at(index: int) -> Dictionary:
	if index < 0 or index >= entries.size():
		return {"ok": false, "message": "没有选中物品"}
	var e: Dictionary = entries[index]
	var id := str(e["id"])
	var item: Dictionary = ItemsScript.get_item(id)
	if str(item.get("kind", "")) != "consumable":
		return {"ok": false, "id": id, "message": "该物品无法直接使用"}
	var heal := int(item.get("heal", 0))
	e["count"] = int(e["count"]) - 1
	if int(e["count"]) <= 0:
		entries.remove_at(index)
	return {"ok": true, "id": id, "heal": heal, "message": "%s：回复 %d 生命" % [str(item["name"]), heal]}


func drop_at(index: int) -> Dictionary:
	if index < 0 or index >= entries.size():
		return {"ok": false}
	var e: Dictionary = entries[index]
	entries.remove_at(index)
	return {"ok": true, "id": str(e["id"]), "count": int(e["count"])}
