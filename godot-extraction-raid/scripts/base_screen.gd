extends Node2D
## 行动大厅：任务简报 + 器材柜（仓库/回收）+ 3 项永久升级 + 部署；全自绘原创矢量 UI。

signal deploy_requested()
signal upgrade_requested(id: String)
signal sell_requested()

const UI = preload("res://scripts/ui_theme.gd")
const ItemsScript = preload("res://scripts/items.gd")
const ItemArt = preload("res://scripts/item_art.gd")
const GameStateScript = preload("res://scripts/game_state.gd")

const DEPLOY_RECT := Rect2(84, 566, 324, 58)
const SELL_RECT := Rect2(484, 584, 364, 46)
const STASH_ORIGIN := Vector2(484, 208)
const STASH_CELL := 42.0
const STASH_GAP := 5.0
const STASH_COLS := 6
const UPGRADE_CARD_X := 912.0
const UPGRADE_CARD_Y0 := 202.0
const UPGRADE_CARD_W := 292.0
const UPGRADE_CARD_H := 128.0
const UPGRADE_CARD_STEP := 140.0

var state = null
var hover_pos := Vector2(-999, -999)
var feedback := ""
var feedback_color := UI.AMBER
var feedback_time := 0.0
var _t := 0.0


func configure(p_state) -> void:
	state = p_state
	queue_redraw()


func refresh() -> void:
	queue_redraw()


func set_feedback(text: String, color := UI.AMBER, duration := 2.2) -> void:
	feedback = text
	feedback_color = color
	feedback_time = duration
	queue_redraw()


func upgrade_button_rect(id: String) -> Rect2:
	var idx := GameStateScript.UPGRADE_ORDER.find(id)
	if idx < 0:
		return Rect2()
	var card_y := UPGRADE_CARD_Y0 + float(idx) * UPGRADE_CARD_STEP
	return Rect2(1072.0, card_y + 80.0, 116.0, 34.0)


func _process(delta: float) -> void:
	_t += delta
	if feedback_time > 0.0:
		feedback_time = maxf(0.0, feedback_time - delta)
	if int(_t * 10.0) % 2 == 0:
		queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if state == null:
		return
	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event
		hover_pos = mm.position
		queue_redraw()
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		hover_pos = mb.position
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if DEPLOY_RECT.has_point(mb.position):
				deploy_requested.emit()
				get_viewport().set_input_as_handled()
				return
			if SELL_RECT.has_point(mb.position):
				if not state.warehouse.is_empty():
					sell_requested.emit()
				get_viewport().set_input_as_handled()
				return
			for id in GameStateScript.UPGRADE_ORDER:
				if upgrade_button_rect(id).has_point(mb.position):
					upgrade_requested.emit(id)
					get_viewport().set_input_as_handled()
					return


func _draw() -> void:
	if state == null:
		return
	_draw_backdrop()
	# —— 标题区 ——
	UI.draw_chip(self, Vector2(56, 26), "行动大厅 · LOBBY", UI.MINT, 13)
	UI.draw_text(self, Vector2(56, 96), "残响中继站", 46, UI.TEXT, true)
	UI.draw_text(self, Vector2(330, 94), "AFTERWAVE RELAY", 18, Color(0.37, 0.89, 0.75, 0.9), true)
	UI.draw_text(self, Vector2(58, 124), "第七中继站回收行动 · 蓝调时分潜入，带着器材活着回来", 14, UI.DIM)

	# —— 右上：回响点 ——
	UI.draw_panel(self, Rect2(964, 26, 260, 100), UI.PANEL, UI.BORDER, 12.0, 1.5)
	UI.draw_text(self, Vector2(984, 52), "回响点 · ECHO", 12, UI.DIM, true)
	UI.draw_text(self, Vector2(984, 92), UI.format_num(int(state.credits)), 34, UI.MINT, true)
	var runs := int(state.stats.get("runs", 0))
	UI.draw_text(self, Vector2(984, 114), "行动 %d · 撤离 %d · 阵亡 %d" % [runs, int(state.stats.get("extractions", 0)), int(state.stats.get("deaths", 0))], 12, UI.DIM)

	# —— 左卡：行动简报 ——
	var left := Rect2(56, 148, 380, 504)
	UI.draw_panel_shadow(self, left, 14.0)
	UI.draw_panel(self, left, UI.PANEL, UI.BORDER, 14.0, 1.5)
	UI.draw_text(self, Vector2(84, 186), "行动简报", 15, UI.MINT, true)
	draw_line(Vector2(84, 198), Vector2(408, 198), Color(0.6, 0.58, 0.8, 0.2), 1.5)
	var y_end := UI.draw_wrapped(self, Vector2(84, 224),
		"停播十一年的第七中继站信号正在衰减。带上脉冲发射器潜入站内，趁蓝调时分搜刮器材、避开或击破守卫，在 05:00 截止前从南侧升降台撤离。",
		14, Color(0.86, 0.84, 0.92), 324.0, 6.0)
	var list_y := maxf(318.0, y_end + 18.0)
	UI.draw_text(self, Vector2(84, list_y), "本次行动", 13, UI.AMBER, true)
	var lines := [
		"搜完 2 个补给箱 或 撑到 01:30 → 激活撤离点",
		"站入南侧升降台 3 秒 → 撤离成功，物资入库",
		"阵亡 / 超时 → 随身背包全部遗失",
		"回响晶片自动换回响点；器材柜满则溢出折现",
	]
	for i in range(lines.size()):
		var ly := list_y + 26.0 + float(i) * 25.0
		draw_rect(Rect2(86, ly - 9, 7, 7), UI.MINT, true)
		UI.draw_text(self, Vector2(102, ly), str(lines[i]), 13, Color(0.82, 0.8, 0.9))
	UI.draw_text(self, Vector2(84, 480), "操作", 13, UI.AMBER, true)
	var keys := [
		"WASD 移动 · 鼠标瞄准 · 左键射击",
		"R 换弹 · Shift 冲刺（短暂无敌）",
		"按住 E 搜箱 · TAB / I 背包（暂停）",
	]
	for i in range(keys.size()):
		UI.draw_text(self, Vector2(84, 502 + i * 19), str(keys[i]), 12, UI.DIM)
	_draw_deploy_button()

	# —— 中卡：器材柜 ——
	var mid := Rect2(456, 148, 420, 504)
	UI.draw_panel_shadow(self, mid, 14.0)
	UI.draw_panel(self, mid, UI.PANEL, UI.BORDER, 14.0, 1.5)
	UI.draw_text(self, Vector2(484, 186), "器材柜", 15, UI.MINT, true)
	UI.draw_text_right(self, Rect2(680, 170, 168, 22), "容量 %d / %d 格" % [state.warehouse.size(), state.stash_capacity()], 13, UI.DIM, true)
	draw_line(Vector2(484, 198), Vector2(848, 198), Color(0.6, 0.58, 0.8, 0.2), 1.5)
	_draw_stash_grid()
	# 稀有度图例
	UI.draw_text(self, Vector2(780, 224), "稀有度", 11, UI.DIM, true)
	for i in range(4):
		var rcol := ItemsScript.rarity_color(i)
		draw_rect(Rect2(780, 238 + i * 24, 10, 10), rcol, true)
		UI.draw_text(self, Vector2(796, 248 + i * 24), ItemsScript.rarity_name(i), 12, Color(rcol.r, rcol.g, rcol.b, 0.92))
	UI.draw_text(self, Vector2(484, 572), "器材总价值 %d 回响 · 回收按单价全额结算" % state.warehouse_value(), 12, UI.DIM)
	_draw_sell_button()

	# —— 右卡：器材升级 ——
	var right := Rect2(892, 148, 332, 504)
	UI.draw_panel_shadow(self, right, 14.0)
	UI.draw_panel(self, right, UI.PANEL, UI.BORDER, 14.0, 1.5)
	UI.draw_text(self, Vector2(920, 186), "器材升级", 15, UI.MINT, true)
	UI.draw_text_right(self, Rect2(1060, 170, 140, 22), "永久生效 · 3 级", 12, UI.DIM)
	draw_line(Vector2(920, 198), Vector2(1196, 198), Color(0.6, 0.58, 0.8, 0.2), 1.5)
	for i in range(GameStateScript.UPGRADE_ORDER.size()):
		_draw_upgrade_card(str(GameStateScript.UPGRADE_ORDER[i]), i)
	UI.draw_text_center(self, Rect2(912, 622, 292, 20), "进度自动保存至 user://afterwave_save.json", 11, Color(0.5, 0.48, 0.66))

	# —— 底部反馈 ——
	if feedback != "" and feedback_time > 0.0:
		var fa := clampf(feedback_time / 0.4, 0.0, 1.0)
		var fc: Color = feedback_color
		UI.draw_panel(self, Rect2(460, 660, 360, 34), Color(0.07, 0.065, 0.12, 0.92 * fa), Color(fc.r, fc.g, fc.b, 0.7 * fa), 8.0, 1.5)
		UI.draw_text_center(self, Rect2(460, 660, 360, 34), feedback, 14, Color(fc.r, fc.g, fc.b, fa), true)


func _draw_backdrop() -> void:
	# 竖向暮色渐变
	var top := Color("151428")
	var bottom := Color("2a1d36")
	var bands := 12
	for i in range(bands):
		var t := float(i) / float(bands - 1)
		var col := top.lerp(bottom, t)
		draw_rect(Rect2(0.0, float(i) * (720.0 / float(bands)), 1280.0, 720.0 / float(bands) + 1.0), col, true)
	# 星点
	var rng := RandomNumberGenerator.new()
	rng.seed = 707
	for _i in range(70):
		var p := Vector2(rng.randf_range(0, 1280), rng.randf_range(0, 400))
		var a := rng.randf_range(0.12, 0.45)
		draw_circle(p, rng.randf_range(0.8, 1.9), Color(0.92, 0.9, 1.0, a))
	# 远山剪影
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, 620), Vector2(180, 560), Vector2(380, 600), Vector2(560, 540),
		Vector2(800, 600), Vector2(1030, 520), Vector2(1280, 590), Vector2(1280, 720), Vector2(0, 720),
	]), Color("100f1c"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, 670), Vector2(260, 630), Vector2(520, 660), Vector2(760, 610),
		Vector2(1000, 660), Vector2(1280, 630), Vector2(1280, 720), Vector2(0, 720),
	]), Color("0b0a14"))
	# 信号塔与同心信号弧
	var mast_x := 1108.0
	draw_line(Vector2(mast_x, 640), Vector2(mast_x, 250), Color(0.12, 0.11, 0.2), 5.0, true)
	draw_line(Vector2(mast_x - 30, 640), Vector2(mast_x, 250), Color(0.12, 0.11, 0.2), 3.0, true)
	draw_line(Vector2(mast_x + 30, 640), Vector2(mast_x, 250), Color(0.12, 0.11, 0.2), 3.0, true)
	for k in range(4):
		var cy := 300.0 + float(k) * 70.0
		var half := 12.0 + float(k) * 5.0
		draw_line(Vector2(mast_x - half, cy), Vector2(mast_x + half, cy), Color(0.12, 0.11, 0.2), 3.0, true)
	var pulse := 0.5 + 0.5 * sin(_t * 2.2)
	var beacon := Vector2(mast_x, 244)
	draw_circle(beacon, 16.0 + 4.0 * pulse, Color(1.0, 0.42, 0.36, 0.10 + 0.08 * pulse))
	draw_circle(beacon, 5.0, Color(1.0, 0.45, 0.38, 0.9))
	for k in range(4):
		var rr := 54.0 + float(k) * 58.0 + pulse * 6.0
		draw_arc(beacon, rr, -2.5, -0.65, 28, Color(0.37, 0.89, 0.75, 0.10 - float(k) * 0.018), 2.0, true)
	# 底部暗角条
	draw_rect(Rect2(0, 690, 1280, 30), Color(0.05, 0.04, 0.08, 0.55), true)


func _draw_deploy_button() -> void:
	var hovered := DEPLOY_RECT.has_point(hover_pos)
	var fill := UI.MINT.lightened(0.14) if hovered else UI.MINT
	UI.draw_panel_shadow(self, DEPLOY_RECT, 10.0, Vector2(0, 5), 0.4)
	UI.draw_panel(self, DEPLOY_RECT, fill, fill.lightened(0.25), 10.0, 0.0)
	UI.draw_text(self, Vector2(DEPLOY_RECT.position.x + 28, DEPLOY_RECT.position.y + 38), "部署行动  →", 24, UI.INK, true, false)
	UI.draw_text_right(self, Rect2(DEPLOY_RECT.position.x + 210, DEPLOY_RECT.position.y + 16, 96, 26), "ENTER", 12, Color(0.07, 0.2, 0.18, 0.8), true)


func _draw_sell_button() -> void:
	var has_items: bool = not state.warehouse.is_empty()
	var hovered := has_items and SELL_RECT.has_point(hover_pos)
	var accent := Color("ffc978")
	var fill := Color("2a2942")
	var border := UI.BORDER_SOFT
	var text_col := UI.DIM
	var text := "器材柜为空"
	if has_items:
		fill = Color(accent.r, accent.g, accent.b, 0.18 if not hovered else 0.3)
		border = Color(accent.r, accent.g, accent.b, 0.85)
		text_col = accent
		text = "回收全部器材  →  +%d 回响" % state.warehouse_value()
	UI.draw_panel(self, SELL_RECT, fill, border, 9.0, 1.5)
	UI.draw_text_center(self, SELL_RECT, text, 15, text_col, true, has_items)


func _stash_cell_rect(index: int) -> Rect2:
	var cx := index % STASH_COLS
	var cy := index / STASH_COLS
	return Rect2(STASH_ORIGIN + Vector2(float(cx), float(cy)) * (STASH_CELL + STASH_GAP), Vector2(STASH_CELL, STASH_CELL))


func _draw_stash_grid() -> void:
	var cap: int = state.stash_capacity()
	var rows := int(ceil(float(cap) / float(STASH_COLS)))
	for r in range(rows):
		for c in range(STASH_COLS):
			var idx := r * STASH_COLS + c
			if idx >= cap:
				continue
			var cell := _stash_cell_rect(idx)
			UI.draw_panel(self, cell, Color("202036"), UI.BORDER_SOFT, 7.0, 1.2)
	for i in range(state.warehouse.size()):
		var e: Dictionary = state.warehouse[i]
		var item: Dictionary = ItemsScript.get_item(str(e["id"]))
		if item.is_empty():
			continue
		var rarity := int(item["rarity"])
		var rcol: Color = ItemsScript.rarity_color(rarity)
		var cr := _stash_cell_rect(i)
		var hovered := cr.has_point(hover_pos)
		draw_colored_polygon(UI.chamfer_points(cr, 7.0), Color(rcol.r, rcol.g, rcol.b, 0.2 if hovered else 0.1))
		draw_polyline(UI.closed_polyline(UI.chamfer_points(cr, 7.0)), Color(rcol.r, rcol.g, rcol.b, 0.85 if hovered else 0.5), 1.5 if hovered else 1.0, true)
		ItemArt.draw_icon(self, str(e["id"]), cr.grow(-4.5))
		if int(e["count"]) > 1:
			UI.draw_text_right(self, Rect2(cr.end.x - 22, cr.end.y - 16, 20, 14), "×%d" % int(e["count"]), 11, UI.TEXT, true)
	# 悬停详情
	var hover_idx := -1
	for i in range(state.warehouse.size()):
		if i < state.stash_capacity() and _stash_cell_rect(i).has_point(hover_pos):
			hover_idx = i
			break
	if hover_idx >= 0:
		var he: Dictionary = state.warehouse[hover_idx]
		var hi: Dictionary = ItemsScript.get_item(str(he["id"]))
		if not hi.is_empty():
			var hc: Color = ItemsScript.rarity_color(int(hi["rarity"]))
			var tip := "%s ×%d · %s · 单价 %d" % [str(hi["name"]), int(he["count"]), ItemsScript.rarity_name(int(hi["rarity"])), int(hi["value"])]
			var tw := UI.text_size(tip, 12, true).x + 20.0
			var tr := Rect2(minf(hover_pos.x + 12.0, 1224.0 - tw), hover_pos.y - 30.0, tw, 26.0)
			UI.draw_panel(self, tr, Color(0.06, 0.055, 0.11, 0.96), Color(hc.r, hc.g, hc.b, 0.7), 6.0, 1.2)
			UI.draw_text(self, Vector2(tr.position.x + 10, tr.position.y + 18), tip, 12, UI.TEXT, true, false)


func _draw_upgrade_card(id: String, idx: int) -> void:
	var def: Dictionary = GameStateScript.UPGRADES[id]
	var card := Rect2(UPGRADE_CARD_X, UPGRADE_CARD_Y0 + float(idx) * UPGRADE_CARD_STEP, UPGRADE_CARD_W, UPGRADE_CARD_H)
	var level: int = state.upgrade_level(id)
	var cost: int = state.next_upgrade_cost(id)
	var max_level := int(def["max_level"])
	UI.draw_panel(self, card, Color("1e1d33"), UI.BORDER_SOFT, 10.0, 1.5)
	UI.draw_text(self, Vector2(card.position.x + 16, card.position.y + 30), str(def["name"]), 18, UI.TEXT, true)
	# 等级菱形
	for i in range(max_level):
		var dx := card.position.x + 218.0 + float(i) * 20.0
		var dy := card.position.y + 20.0
		var pts := PackedVector2Array([
			Vector2(dx + 7, dy), Vector2(dx + 14, dy + 8), Vector2(dx + 7, dy + 16), Vector2(dx, dy + 8),
		])
		if i < level:
			draw_colored_polygon(pts, UI.MINT)
		else:
			draw_polyline(UI.closed_polyline(pts), Color(0.5, 0.48, 0.7, 0.6), 1.5, true)
	UI.draw_wrapped(self, Vector2(card.position.x + 16, card.position.y + 54), str(def["desc"]), 12, UI.DIM, 256.0, 4.0)
	UI.draw_text(self, Vector2(card.position.x + 16, card.position.y + 104), "Lv.%d / %d" % [level, max_level], 12, Color(0.62, 0.6, 0.78), true)
	var brect := upgrade_button_rect(id)
	var hovered := brect.has_point(hover_pos)
	var can_buy: bool = cost >= 0 and int(state.credits) >= cost
	var fill := Color("2a2942")
	var border := UI.BORDER_SOFT
	var text := "已满级"
	var text_col := UI.AMBER
	var btn_size := 12
	if cost >= 0:
		if can_buy:
			text = "升级 %d" % cost
			fill = UI.MINT if not hovered else UI.MINT.lightened(0.16)
			border = fill.lightened(0.2)
			text_col = UI.INK
			btn_size = 14
		else:
			text = "回响不足"
			text_col = UI.DIM
	UI.draw_panel(self, brect, fill, border, 7.0, 1.2)
	UI.draw_text_center(self, brect, text, btn_size, text_col, true, can_buy)
	if can_buy:
		# 可购买时外角提示
		UI.draw_corner_ticks(self, card.grow(1.0), Color(0.37, 0.89, 0.75, 0.35), 10.0, 2.0)
