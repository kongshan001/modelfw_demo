extends Node2D
## 行动结算：撤离成功（物资入库 / 回响入账）或失败（随身遗失，仓库/升级保留）。

signal deploy_requested()
signal base_requested()

const UI = preload("res://scripts/ui_theme.gd")
const ItemsScript = preload("res://scripts/items.gd")
const ItemArt = preload("res://scripts/item_art.gd")

const CARD_RECT := Rect2(210, 64, 860, 592)
const DEPLOY_RECT := Rect2(238, 568, 292, 58)
const BASE_RECT := Rect2(550, 568, 236, 58)

var info: Dictionary = {}
var state = null
var hover_pos := Vector2(-999, -999)
var _t := 0.0


func configure(p_info: Dictionary, p_state) -> void:
	info = p_info
	state = p_state
	_t = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	if _t < 0.5:
		_t += delta
		queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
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
			elif BASE_RECT.has_point(mb.position):
				base_requested.emit()
				get_viewport().set_input_as_handled()
	elif event is InputEventKey:
		var ke: InputEventKey = event
		if ke.pressed and not ke.echo:
			if ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER or ke.keycode == KEY_SPACE:
				deploy_requested.emit()
				get_viewport().set_input_as_handled()
			elif ke.keycode == KEY_ESCAPE or ke.keycode == KEY_TAB:
				base_requested.emit()
				get_viewport().set_input_as_handled()


func _draw() -> void:
	if info.is_empty():
		return
	var success := bool(info.get("success", false))
	var accent := UI.MINT if success else UI.CORAL
	var summary: Dictionary = info.get("summary", {})
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.025, 0.02, 0.055, 0.68), true)
	UI.draw_panel_shadow(self, CARD_RECT, 18.0, Vector2(0, 12), 0.5)
	UI.draw_panel(self, CARD_RECT, Color(0.075, 0.07, 0.13, 0.98), Color(accent.r, accent.g, accent.b, 0.75), 18.0, 2.0)
	# 顶部强调条
	draw_line(Vector2(250, 96), Vector2(250 + 780.0, 96), Color(accent.r, accent.g, accent.b, 0.35), 2.0)
	UI.draw_text(self, Vector2(250, 122), "行动结算 · AFTER ACTION", 13, accent, true)
	UI.draw_text(self, Vector2(250, 172), "撤离成功" if success else "行动失败", 44, accent, true)
	var reason_txt := "已带着物资离开第七中继站" if success else ("信号中断 · 回收员倒在了站内" if str(info.get("reason", "")) == "阵亡" else "中继站封锁 · 行动超时")
	UI.draw_text(self, Vector2(252, 198), reason_txt, 14, UI.DIM)
	UI.draw_text_right(self, Rect2(700, 138, 334, 30), "行动用时 %s · 搜刮 %d 箱 · 击破 %d" % [UI.fmt_time(float(info.get("elapsed", 0.0))), int(info.get("chests", 0)), int(info.get("kills", 0))], 14, UI.TEXT, true)
	draw_line(Vector2(250, 214), Vector2(1030, 214), Color(0.6, 0.58, 0.8, 0.22), 1.5)

	# 左列：物资清单
	var left_x := 250.0
	UI.draw_text(self, Vector2(left_x, 246), "带出物资" if success else "遗失物资", 16, accent, true)
	var list: Array = []
	if success:
		list = summary.get("stored", [])
	else:
		list = summary.get("lost", [])
	if list.is_empty():
		UI.draw_text(self, Vector2(left_x, 284), "空手而归，但人还活着。" if success else "背包里空空如也。", 14, UI.DIM)
	var max_rows := 7
	for i in range(mini(list.size(), max_rows)):
		var e: Dictionary = list[i]
		var item: Dictionary = ItemsScript.get_item(str(e["id"]))
		if item.is_empty():
			continue
		var rarity := int(item["rarity"])
		var rcol: Color = ItemsScript.rarity_color(rarity)
		var row_y := 262.0 + float(i) * 38.0
		UI.draw_panel(self, Rect2(left_x, row_y, 412, 32), Color(rcol.r, rcol.g, rcol.b, 0.08), Color(rcol.r, rcol.g, rcol.b, 0.35), 6.0, 1.0)
		ItemArt.draw_icon(self, str(e["id"]), Rect2(left_x + 6, row_y + 3, 26, 26))
		UI.draw_text(self, Vector2(left_x + 42, row_y + 22), str(item["name"]), 15, UI.TEXT, true)
		UI.draw_text(self, Vector2(left_x + 190, row_y + 22), "%s ×%d" % [ItemsScript.rarity_name(rarity), int(e["count"])], 13, rcol)
		UI.draw_text_right(self, Rect2(left_x + 292, row_y + 4, 108, 24), "%d 回响" % (int(item["value"]) * int(e["count"])), 13, UI.DIM, true)
	if list.size() > max_rows:
		UI.draw_text(self, Vector2(left_x, 262.0 + float(max_rows) * 38.0 + 10.0), "…… 另有 %d 项" % (list.size() - max_rows), 12, UI.DIM)

	# 右列：回响结算
	var rx := 692.0
	var right_panel := Rect2(rx, 232, 338, 320)
	UI.draw_panel(self, right_panel, Color("1b1a2f"), UI.BORDER_SOFT, 12.0, 1.5)
	UI.draw_text(self, Vector2(rx + 20, 262), "回响结算", 15, UI.AMBER, true)
	var ly := 298.0
	if success:
		UI.draw_text(self, Vector2(rx + 20, ly), "回响晶片兑换", 14, UI.DIM)
		UI.draw_text_right(self, Rect2(rx + 180, ly - 18, 138, 24), "+%d" % int(summary.get("currency_credits", 0)), 15, UI.TEXT, true)
		ly += 30.0
		UI.draw_text(self, Vector2(rx + 20, ly), "器材入库", 14, UI.DIM)
		UI.draw_text_right(self, Rect2(rx + 180, ly - 18, 138, 24), "%d 件" % int(summary.get("stored_count", 0)), 15, UI.TEXT, true)
		ly += 30.0
		UI.draw_text(self, Vector2(rx + 20, ly), "器材柜溢出折现", 14, UI.DIM)
		UI.draw_text_right(self, Rect2(rx + 180, ly - 18, 138, 24), "+%d" % int(summary.get("overflow_credits", 0)), 15, UI.TEXT, true)
		ly += 34.0
		draw_line(Vector2(rx + 20, ly - 12), Vector2(rx + 318, ly - 12), Color(0.6, 0.58, 0.8, 0.25), 1.5)
		UI.draw_text(self, Vector2(rx + 20, ly + 14), "本次入账", 15, UI.TEXT, true)
		UI.draw_text_right(self, Rect2(rx + 160, ly - 6, 158, 32), "+%d" % int(summary.get("credits_gained", 0)), 24, UI.MINT, true)
		ly += 54.0
		UI.draw_text(self, Vector2(rx + 20, ly + 4), "当前回响点", 13, UI.DIM)
		UI.draw_text_right(self, Rect2(rx + 150, ly - 10, 168, 26), UI.format_num(int(info.get("credits_after", 0))), 17, UI.MINT, true)
		UI.draw_text(self, Vector2(rx + 20, ly + 38), "器材柜 %d / %d 格 · 背包已清空" % [int(info.get("stash_used", 0)), int(info.get("stash_cap", 0))], 12, UI.DIM)
	else:
		UI.draw_text(self, Vector2(rx + 20, ly), "遗失物资", 14, UI.DIM)
		UI.draw_text_right(self, Rect2(rx + 180, ly - 18, 138, 24), "%d 件" % int(summary.get("lost_count", 0)), 15, UI.TEXT, true)
		ly += 30.0
		UI.draw_text(self, Vector2(rx + 20, ly), "遗失价值", 14, UI.DIM)
		UI.draw_text_right(self, Rect2(rx + 180, ly - 18, 138, 24), "%d 回响" % int(summary.get("lost_value", 0)), 15, UI.CORAL, true)
		ly += 34.0
		draw_line(Vector2(rx + 20, ly - 12), Vector2(rx + 318, ly - 12), Color(0.6, 0.58, 0.8, 0.25), 1.5)
		UI.draw_text(self, Vector2(rx + 20, ly + 16), "随身背包已清空", 16, UI.CORAL, true)
		UI.draw_text(self, Vector2(rx + 20, ly + 46), "器材柜、回响点与升级完整保留。", 13, UI.DIM)
		UI.draw_text(self, Vector2(rx + 20, ly + 84), "当前回响点", 13, UI.DIM)
		UI.draw_text_right(self, Rect2(rx + 150, ly + 70, 168, 26), UI.format_num(int(info.get("credits_after", 0))), 17, UI.MINT, true)
		UI.draw_text(self, Vector2(rx + 20, ly + 122), "器材柜 %d / %d 格" % [int(info.get("stash_used", 0)), int(info.get("stash_cap", 0))], 12, UI.DIM)

	# 底部按钮
	_draw_button(DEPLOY_RECT, "再次部署  →", UI.MINT, true)
	_draw_button(BASE_RECT, "返回基地", Color("2a2942"), false)
	UI.draw_text_right(self, Rect2(810, 584, 224, 24), "ENTER 再次部署 · ESC 返回基地", 11, UI.DIM)


func _draw_button(rect: Rect2, text: String, color: Color, primary: bool) -> void:
	var hovered := rect.has_point(hover_pos)
	if primary:
		var fill := color.lightened(0.14) if hovered else color
		UI.draw_panel(self, rect, fill, fill.lightened(0.22), 10.0, 0.0)
		UI.draw_text_center(self, rect, text, 22, UI.INK, true, false)
	else:
		var fill2 := Color("34335a") if hovered else color
		UI.draw_panel(self, rect, fill2, UI.BORDER, 10.0, 1.5)
		UI.draw_text_center(self, rect, text, 19, UI.TEXT, true)
