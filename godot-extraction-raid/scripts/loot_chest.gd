extends Node2D
## 补给箱：确定性掉落、按住 E 搜索（0.85 秒）、装不下的物资留在箱内可再搜。

const ItemsScript = preload("res://scripts/items.gd")
const UI = preload("res://scripts/ui_theme.gd")
const ItemArt = preload("res://scripts/item_art.gd")

const SEARCH_TIME := 0.85

var index := 0
var tier := 0
var loot: Array = []
var searched := false
var opened_before := false
var progress := 0.0
var pulse_t := 0.0
var _body: StaticBody2D


func configure(p_index: int, p_tier: int, pos: Vector2) -> void:
	index = p_index
	tier = p_tier
	global_position = pos
	var rng := RandomNumberGenerator.new()
	rng.seed = ItemsScript.chest_seed(index + 1, tier)
	loot = ItemsScript.roll_chest(rng, tier)


func _ready() -> void:
	z_index = 0
	_body = StaticBody2D.new()
	_body.collision_layer = 1
	_body.collision_mask = 0
	var shape := RectangleShape2D.new()
	shape.size = Vector2(28, 18)
	var cs := CollisionShape2D.new()
	cs.shape = shape
	_body.add_child(cs)
	add_child(_body)


func has_loot() -> bool:
	return loot.size() > 0


func loot_count() -> int:
	var n := 0
	for e in loot:
		n += int(e["count"])
	return n


func cancel_search() -> void:
	progress = 0.0


func search_tick(delta: float, inventory) -> Dictionary:
	if loot.is_empty():
		progress = 0.0
		return {"progress": 0.0, "ratio": 0.0, "done": false, "added": {}, "added_total": 0, "first": false, "empty": true}
	progress += delta
	if progress < SEARCH_TIME:
		return {"progress": progress, "ratio": progress / SEARCH_TIME, "done": false, "added": {}, "added_total": 0, "first": false, "empty": false}
	progress = 0.0
	var res: Dictionary = inventory.add_loot(loot)
	loot = res["missed"]
	var first := not opened_before
	opened_before = true
	searched = true
	return {
		"progress": SEARCH_TIME, "ratio": 1.0, "done": true,
		"added": res["added"], "added_total": int(res["added_total"]),
		"missed_total": int(res["missed_total"]), "first": first, "empty": false,
	}


func _process(delta: float) -> void:
	pulse_t += delta
	if has_loot():
		queue_redraw()


func _draw() -> void:
	var accent: Color = Color("ffc978") if tier == 1 else Color("5fe3c0")
	var pulse := 0.5 + 0.5 * sin(pulse_t * 3.4 + float(index) * 0.7)
	# 影子
	draw_colored_polygon(UI.chamfer_points(Rect2(-15, -8, 36, 28), 6.0), Color(0, 0, 0, 0.32))
	if has_loot():
		draw_circle(Vector2(0, 4), 26.0 + 3.0 * pulse, Color(accent.r, accent.g, accent.b, 0.07 + 0.05 * pulse))
		draw_arc(Vector2(0, 4), 22.0 + 3.0 * pulse, 0, TAU, 28, Color(accent.r, accent.g, accent.b, 0.4 + 0.25 * pulse), 2.0, true)
	# 箱体（切角）
	var body_rect := Rect2(-17, -13, 34, 24)
	draw_colored_polygon(UI.chamfer_points(Rect2(body_rect.position + Vector2(3, 4), body_rect.size), 5.0), Color("1b1a2c"))
	draw_colored_polygon(UI.chamfer_points(body_rect, 5.0), Color("4a4668") if has_loot() else Color("33314a"))
	draw_polyline(UI.closed_polyline(UI.chamfer_points(body_rect, 5.0)), Color("12111d"), 2.0, true)
	# 箱盖条 + 锁扣
	draw_line(Vector2(-13, -4), Vector2(13, -4), Color(0.08, 0.07, 0.13, 0.55), 2.0, true)
	if has_loot():
		draw_rect(Rect2(-4, -7, 8, 7), accent, true)
		draw_circle(Vector2(0, -3), 1.6, Color("14131f"))
	else:
		draw_line(Vector2(-17, -13), Vector2(17, -13), Color(accent.r, accent.g, accent.b, 0.35), 2.0, true)
		draw_line(Vector2(-8, -13), Vector2(-11, -18), Color("33314a"), 2.5, true)
		draw_line(Vector2(8, -13), Vector2(11, -18), Color("33314a"), 2.5, true)
	if tier == 1:
		UI.draw_text_center(self, Rect2(-30, -34, 60, 16), "精英补给", 11, Color(1.0, 0.79, 0.47, 0.9), true, true)
	# 搜索进度条
	if progress > 0.0:
		draw_rect(Rect2(-22, -26, 44, 8), Color(0.05, 0.05, 0.09, 0.85), true)
		draw_rect(Rect2(-21, -25, 42.0 * clampf(progress / SEARCH_TIME, 0.0, 1.0), 6), accent, true)
