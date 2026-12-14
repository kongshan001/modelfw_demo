extends Node2D
## 6×4 网格背包面板：方向键/WASD 或鼠标选中，U/Enter 使用，X/Delete 丢弃；打开时暂停世界。

signal use_requested(entry_index: int)
signal drop_requested(entry_index: int)
signal closed()

const UI = preload("res://scripts/ui_theme.gd")
const ItemsScript = preload("res://scripts/items.gd")
const ItemArt = preload("res://scripts/item_art.gd")

const PANEL_RECT := Rect2(250, 86, 780, 548)
const GRID_ORIGIN := Vector2(282, 174)
const CELL := 68.0
const GAP := 6.0
const DETAIL_RECT := Rect2(744, 168, 268, 380)
const USE_RECT := Rect2(760, 494, 112, 40)
const DROP_RECT := Rect2(884, 494, 112, 40)

var inventory = null
var selected_index := 0
var hover_pos := Vector2(-999, -999)
var feedback := ""
var feedback_color := UI.AMBER
var feedback_time := 0.0
var _pulse := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 10


func configure(inv) -> void:
	inventory = inv


func open() -> void:
	visible = true
	feedback = ""
	selected_index = _first_occupied_cell()
	queue_redraw()


func close() -> void:
	visible = false


func _first_occupied_cell() -> int:
	if inventory == null:
		return 0
	for e in inventory.entries:
		return int(e["y"]) * 6 + int(e["x"])
	return 0


func refresh() -> void:
	queue_redraw()


func set_feedback(text: String, color := UI.AMBER, duration := 1.8) -> void:
	feedback = text
	feedback_color = color
	feedback_time = duration
	queue_redraw()


func _process(delta: float) -> void:
	if not visible:
		return
	_pulse += delta
	if feedback_time > 0.0:
		feedback_time = maxf(0.0, feedback_time - delta)
	queue_redraw()


func _cell_rect(cx: int, cy: int) -> Rect2:
	return Rect2(GRID_ORIGIN + Vector2(float(cx), float(cy)) * (CELL + GAP), Vector2(CELL, CELL))


func _entry_cell_rect(entry: Dictionary) -> Rect2:
	var d: Vector2i = ItemsScript.dims(str(entry["id"]))
	var x0 := GRID_ORIGIN.x + float(int(entry["x"])) * (CELL + GAP)
	var y0 := GRID_ORIGIN.y + float(int(entry["y"])) * (CELL + GAP)
	return Rect2(Vector2(x0, y0), Vector2(float(d.x) * (CELL + GAP) - GAP, float(d.y) * (CELL + GAP) - GAP))


func _cell_from_pos(pos: Vector2) -> int:
	for cy in range(4):
		for cx in range(6):
			if _cell_rect(cx, cy).has_point(pos):
				return cy * 6 + cx
	return -1


func selected_entry_index() -> int:
	if inventory == null:
		return -1
	return int(inventory.entry_index_at_cell(selected_index % 6, selected_index / 6))


func move_selection(dir: Vector2i) -> void:
	var cx := selected_index % 6
	var cy := selected_index / 6
	cx = clampi(cx + dir.x, 0, 5)
	cy = clampi(cy + dir.y, 0, 3)
	selected_index = cy * 6 + cx
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event
		hover_pos = mm.position
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		hover_pos = mb.position
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if USE_RECT.has_point(mb.position):
				_emit_use()
			elif DROP_RECT.has_point(mb.position):
				_emit_drop()
			else:
				var cell := _cell_from_pos(mb.position)
				if cell >= 0:
					selected_index = cell
					queue_redraw()
			get_viewport().set_input_as_handled()
	elif event is InputEventKey:
		var ke: InputEventKey = event
		if not ke.pressed or ke.echo:
			return
		match ke.keycode:
			KEY_TAB, KEY_I, KEY_ESCAPE:
				emit_signal("closed")
			KEY_LEFT, KEY_A:
				move_selection(Vector2i(-1, 0))
			KEY_RIGHT, KEY_D:
				move_selection(Vector2i(1, 0))
			KEY_UP, KEY_W:
				move_selection(Vector2i(0, -1))
			KEY_DOWN, KEY_S:
				move_selection(Vector2i(0, 1))
			KEY_U, KEY_ENTER, KEY_KP_ENTER:
				_emit_use()
			KEY_X, KEY_DELETE, KEY_BACKSPACE:
				_emit_drop()
			_:
				return
		get_viewport().set_input_as_handled()


func _emit_use() -> void:
	var idx := selected_entry_index()
	if idx >= 0:
		use_requested.emit(idx)
	else:
		set_feedback("这个格子是空的", UI.DIM)


func _emit_drop() -> void:
	var idx := selected_entry_index()
	if idx >= 0:
		drop_requested.emit(idx)
	else:
		set_feedback("这个格子是空的", UI.DIM)


func _draw() -> void:
	if not visible or inventory == null:
		return
	# 背景压暗
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.03, 0.025, 0.06, 0.68), true)
	UI.draw_panel_shadow(self, PANEL_RECT, 16.0, Vector2(0, 10), 0.45)
	UI.draw_panel(self, PANEL_RECT, Color(0.08, 0.075, 0.135, 0.97), Color(0.37, 0.89, 0.75, 0.55), 16.0, 1.8)
	# 标题
	UI.draw_text(self, Vector2(282, 130), "随身背包", 28, UI.TEXT, true)
	UI.draw_text(self, Vector2(424, 128), "行动中 · 世界已暂停", 13, UI.DIM)
	UI.draw_text_right(self, Rect2(700, 110, 310, 24), "TAB / I / ESC 关闭", 13, UI.DIM)
	draw_line(Vector2(282, 148), Vector2(1012, 148), Color(0.5, 0.48, 0.7, 0.28), 1.5)

	# 网格
	var hover_cell := _cell_from_pos(hover_pos)
	var sel_entry := selected_entry_index()
	for cy in range(4):
		for cx in range(6):
			var cr := _cell_rect(cx, cy)
			var is_sel := cy * 6 + cx == selected_index
			var is_hover := cy * 6 + cx == hover_cell
			UI.draw_panel(self, cr, Color("222136") if not is_hover else Color("2a2944"), UI.BORDER_SOFT, 8.0, 1.5)
	# 已占用物品
	for i in range(inventory.entries.size()):
		var e: Dictionary = inventory.entries[i]
		var item: Dictionary = ItemsScript.get_item(str(e["id"]))
		var rarity := int(item.get("rarity", 0))
		var rcol := ItemsScript.rarity_color(rarity)
		var rect := _entry_cell_rect(e)
		var d: Vector2i = item["grid"]
		# 每个占用格底色/细边
		for oy in range(d.y):
			for ox in range(d.x):
				var ccr := _cell_rect(int(e["x"]) + ox, int(e["y"]) + oy)
				var is_sel_cell := (int(e["y"]) + oy) * 6 + int(e["x"]) + ox == selected_index
				var fill := Color(rcol.r, rcol.g, rcol.b, 0.20 if is_sel_cell else 0.10)
				var border := Color(rcol.r, rcol.g, rcol.b, 0.85 if is_sel_cell else 0.42)
				draw_colored_polygon(UI.chamfer_points(ccr, 8.0), fill)
				draw_polyline(UI.closed_polyline(UI.chamfer_points(ccr, 8.0)), border, 2.0 if is_sel_cell else 1.0, true)
		# 图标与数量
		ItemArt.draw_icon(self, str(e["id"]), rect.grow(-10.0))
		if int(e["count"]) > 1:
			UI.draw_text_right(self, Rect2(rect.end.x - 34, rect.end.y - 22, 28, 18), "×%d" % int(e["count"]), 14, UI.TEXT, true)
		if i == sel_entry:
			UI.draw_corner_ticks(self, rect.grow(2.0), UI.MINT, 12.0, 2.5)
	# 选中格（空格也显示）
	if sel_entry < 0:
		var scx := selected_index % 6
		var scy := selected_index / 6
		var sr := _cell_rect(scx, scy)
		draw_polyline(UI.closed_polyline(UI.chamfer_points(sr, 8.0)), UI.MINT, 2.5, true)

	# 底部信息
	var cells_used: int = inventory.cells_used()
	var val: int = inventory.value_total()
	UI.draw_text(self, Vector2(282, 508), "已用 %d / %d 格 · 携带价值 %d 回响" % [cells_used, inventory.CAPACITY, val], 16, UI.TEXT, true)
	UI.draw_text(self, Vector2(282, 536), "方向键 / WASD 或鼠标选中 · U / Enter 使用 · X / Delete 丢弃", 13, UI.DIM)
	UI.draw_text(self, Vector2(282, 572), "小提示：打开背包时世界暂停，但撤离倒计时也会停住。", 12, Color(0.62, 0.6, 0.76, 0.9))
	if feedback != "" and feedback_time > 0.0:
		var fa := clampf(feedback_time / 0.3, 0.0, 1.0)
		var fc: Color = feedback_color
		UI.draw_text(self, Vector2(282, 604), feedback, 15, Color(fc.r, fc.g, fc.b, fa), true)

	# 右侧详情面板
	UI.draw_panel(self, DETAIL_RECT, Color("1b1a2e"), UI.BORDER_SOFT, 12.0, 1.5)
	if sel_entry >= 0:
		var se: Dictionary = inventory.entries[sel_entry]
		var item2: Dictionary = ItemsScript.get_item(str(se["id"]))
		var rarity2 := int(item2.get("rarity", 0))
		var rcol2 := ItemsScript.rarity_color(rarity2)
		var grid2: Vector2i = item2["grid"]
		# 大图标
		UI.draw_panel(self, Rect2(760, 186, 96, 96), Color(rcol2.r, rcol2.g, rcol2.b, 0.12), Color(rcol2.r, rcol2.g, rcol2.b, 0.6), 10.0, 1.5)
		ItemArt.draw_icon(self, str(se["id"]), Rect2(768, 194, 80, 80))
		UI.draw_text(self, Vector2(870, 212), str(item2["name"]), 20 if str(item2["name"]).length() <= 5 else 17, rcol2, true)
		UI.draw_text(self, Vector2(870, 238), "%s · 占格 %d×%d" % [ItemsScript.rarity_name(rarity2), grid2.x, grid2.y], 12, UI.DIM)
		UI.draw_text(self, Vector2(870, 260), "单价 %d 回响" % int(item2["value"]), 15, UI.TEXT, true)
		UI.draw_text(self, Vector2(870, 280), "持有 ×%d / 堆叠 %d" % [int(se["count"]), int(item2["stack_max"])], 12, UI.DIM)
		draw_line(Vector2(760, 300), Vector2(996, 300), Color(0.5, 0.48, 0.7, 0.25), 1.5)
		UI.draw_text(self, Vector2(760, 324), "说明", 12, UI.MINT, true)
		UI.draw_wrapped(self, Vector2(760, 346), str(item2["desc"]), 13, Color(0.82, 0.8, 0.9), 234.0, 6.0)
		var kind := str(item2.get("kind", "material"))
		var use_txt := "使用 (U)" if kind == "consumable" else "不可使用"
		var can_use := kind == "consumable"
		_draw_button(USE_RECT, use_txt, UI.MINT, can_use)
		_draw_button(DROP_RECT, "丢弃 (X)", UI.CORAL, true)
	else:
		UI.draw_text_center(self, Rect2(760, 280, 236, 60), "选择一件物品\n查看详情与操作", 15, UI.DIM)

	# 鼠标悬停提示（底部）
	if hover_cell >= 0:
		var he := int(inventory.entry_index_at_cell(hover_cell % 6, hover_cell / 6))
		if he >= 0:
			var hi: Dictionary = ItemsScript.get_item(str(inventory.entries[he]["id"]))
			UI.draw_text_right(self, Rect2(600, 500, 412, 22), "%s · %s" % [str(hi["name"]), ItemsScript.rarity_name(int(hi["rarity"]))], 14, ItemsScript.rarity_color(int(hi["rarity"])), true)


func _draw_button(rect: Rect2, text: String, accent: Color, enabled: bool) -> void:
	var hovered := enabled and rect.has_point(hover_pos)
	var fill := accent if enabled else Color("2a2942")
	if hovered:
		fill = accent.lightened(0.18)
	var border := accent if enabled else UI.BORDER_SOFT
	UI.draw_panel(self, rect, fill, border, 8.0, 1.5)
	UI.draw_text_center(self, rect, text, 14, UI.INK if enabled else UI.DIM, true, not enabled)
