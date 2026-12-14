class_name AddPointDialog
extends Control

# 加点方案 popup. Layout follows the measured reference card:
#   popup card (48.2,71.4) 546.3x614, X tab at top-right, gold title,
#   left column tabs 推荐 / 其他 / 自定义, content column with the three
#   ratio pies (推荐), a scheme list (其他, inferred) and the ratio steppers
#   (自定义), bottom buttons 取消方案 / 确认方案.
# Everything is modal: a dim layer blocks the panel behind.

signal closed
signal scheme_applied(id: String)
signal tab_changed(tab: String)

const TAB_REC := "rec"
const TAB_OTH := "oth"
const TAB_CUS := "cus"

const POPUP_RECT := [48.2, 71.4, 546.3, 614.0]
const PIE_CARD := [
	[238.0, 132.0, 166.0, 176.0],
	[411.0, 132.0, 164.0, 176.0],
	[238.0, 320.0, 166.0, 186.0],
]
const PIE_NAME_Y := [266.0, 266.0, 455.0]
const PIE_PCT_Y := [291.0, 291.0, 480.0]
const OTHER_ROW_RECT := [
	[238.0, 148.0, 338.0, 82.0],
	[238.0, 240.0, 338.0, 82.0],
	[238.0, 332.0, 338.0, 82.0],
]
const CUSTOM_BOX := [352.0, 40.0, 116.0, 40.0]  # x, h, w, (y relative to row centre)
const CUSTOM_BOX_W := 116.0
const CUSTOM_BOX_H := 40.0
const RATIO_LINE_Y := 160.0
const PREVIEW_RECT := [238.0, 560.0, 338.0, 34.0]

var state: CharState
var active_tab: String = TAB_REC
var selected_rec_id: String = "9li1min"
var selected_other_id: String = "8li2min"
var custom_values: Array = [0, 0, 10, 0, 0]
var preview_open: bool = false
var _open: bool = false
var _anim: float = 1.0
var _shake_row: int = -1
var _shake_t: float = 0.0

var _dim: ColorRect
var _card: Control
var _card_bg: GradientRect
var _canvas: Control
var _ribbon_canvas: DrawProxy
var _content: Control
var _close_x: RoundButton
var _tabs: Array = []
var _tab_buttons: Dictionary = {}
var _btn_cancel: GlossButton
var _btn_confirm: GlossButton
var _pies: Array = []
var _other_rows: Array = []
var _other_buttons: Array = []
var _custom_minus: Array = []
var _custom_plus: Array = []
var _custom_boxes: Array = []
var _custom_labels: Array = []
var _custom_values_labels: Array = []
var _custom_panel: Control
var _preview_panel: Control
var _preview_btn: GlossButton


func setup(p_state: CharState) -> AddPointDialog:
	state = p_state
	position = Vector2.ZERO
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_build()
	return self


func _build() -> void:
	_dim = ColorRect.new()
	_dim.color = Color(0.02, 0.07, 0.17, 0.0)
	_dim.position = Vector2.ZERO
	_dim.size = Vector2(1280, 720)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_dim)

	_card = Control.new()
	_card.position = Vector2(round(float(POPUP_RECT[0])), round(float(POPUP_RECT[1])))
	_card.size = Vector2(round(float(POPUP_RECT[2])), round(float(POPUP_RECT[3])))
	_card.pivot_offset = _card.size * 0.5
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_card)

	_card_bg = GradientRect.new()
	_card_bg.position = Vector2.ZERO
	_card.add_child(_card_bg)
	_card_bg.setup(_card.size, 12.0, ThemeKit.POPUP_TOP, ThemeKit.POPUP_BOTTOM, ThemeKit.POPUP_BORDER, 2.0, 0.0,
		Color(0.55, 0.85, 1.35, 1.0), 0.55, ThemeKit.POPUP_MID, 0.45)
	# soft outer shadow ring (a slightly larger translucent navy card behind)
	var shadow := GradientRect.new()
	shadow.position = Vector2(-6, -5)
	_card.add_child(shadow)
	_card.move_child(shadow, 0)
	shadow.setup(_card.size + Vector2(12, 14), 16.0, Color(0.02, 0.07, 0.16, 0.45), Color(0.02, 0.07, 0.16, 0.55), Color(0, 0, 0, 0), 0.0)

	_canvas = Control.new()
	_canvas.position = Vector2.ZERO
	_canvas.size = _card.size
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_canvas)
	_card.add_child(_canvas)

	_content = Control.new()
	_content.position = Vector2.ZERO
	_content.size = _card.size
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(_content)

	# popup close X (target: popup_x in global 1280x720 coords)
	var xrect := UILayout.place("popup_x")
	_close_x = RoundButton.new().setup(RoundButton.Style.DARK_X, "", Vector2(xrect.size.x, xrect.size.y))
	_close_x.position = Vector2(xrect.position.x - _card.position.x, xrect.position.y - _card.position.y)
	_close_x.pressed.connect(func() -> void: cancel())
	_card.add_child(_close_x)

	# tabs
	var tab_defs := [["tab_rec", "推荐", TAB_REC], ["tab_oth", "其他", TAB_OTH], ["tab_cus", "自定义", TAB_CUS]]
	for td in tab_defs:
		var r := UILayout.place(td[0])
		var b := GlossButton.new().setup(td[1], GlossButton.Kind.IDLE, r.size, 25, 8.0)
		b.position = Vector2(r.position.x - _card.position.x, r.position.y - _card.position.y)
		var tab_id: String = td[2]
		b.pressed.connect(func() -> void: _on_tab_pressed(tab_id))
		_card.add_child(b)
		_tab_buttons[tab_id] = b
		_tabs.append(tab_id)

	# bottom buttons
	var rc := UILayout.place("btn_cancel")
	_btn_cancel = GlossButton.new().setup("取消方案", GlossButton.Kind.BLUE, rc.size, 28, 10.0)
	_btn_cancel.position = Vector2(rc.position.x - _card.position.x, rc.position.y - _card.position.y)
	_btn_cancel.pressed.connect(func() -> void: _on_cancel_pressed())
	_card.add_child(_btn_cancel)
	var rk := UILayout.place("btn_confirm")
	_btn_confirm = GlossButton.new().setup("确认方案", GlossButton.Kind.GOLD, rk.size, 28, 10.0)
	_btn_confirm.position = Vector2(rk.position.x - _card.position.x, rk.position.y - _card.position.y)
	_btn_confirm.pressed.connect(func() -> void: confirm())
	_card.add_child(_btn_confirm)

	# ---- recommend view
	for i in range(3):
		var s: Dictionary = state.schemes_rec[i]
		var slices: Array = []
		for k in range(5):
			if int(s["ratios"][k]) > 0:
				slices.append({"ratio": float(s["ratios"][k]), "color": _ratio_color(k)})
		var prect := UILayout.place_circle("pie%d" % (i + 1))
		var pie := PieChart.new().setup(slices, prect.size.x)
		pie.position = prect.position - _card.position
		var idx := i
		pie.clicked.connect(func() -> void: select_pie(idx))
		_card.add_child(pie)
		_pies.append(pie)

	_ribbon_canvas = DrawProxy.new()
	_ribbon_canvas.position = Vector2.ZERO
	_ribbon_canvas.size = _card.size
	_ribbon_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ribbon_canvas.draw_requested.connect(_draw_ribbons)
	_card.add_child(_ribbon_canvas)

	# ---- other view (rows are flat clickable controls)
	for i in range(state.schemes_other.size()):
		var row := OtherRow.new()
		var rr: Array = OTHER_ROW_RECT[i]
		row.position = Vector2(rr[0], rr[1]) - _card.position
		row.size = Vector2(rr[2], rr[3])
		row.setup_data(state.schemes_other[i], _ratio_color)
		var oi := i
		row.clicked.connect(func() -> void: select_other(oi))
		row.visible = false
		_card.add_child(row)
		_other_rows.append(row)

	# ---- custom view
	_custom_panel = Control.new()
	_custom_panel.position = Vector2.ZERO
	_custom_panel.size = _card.size
	_custom_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_custom_panel.visible = false
	_card.add_child(_custom_panel)
	for i in range(5):
		var y: float = float(UILayout.CUSTOM_ROW_Y[i])
		var lb := Label.new()
		lb.text = CharState.STAT_NAMES[i]
		lb.position = Vector2(246.0, y - 18.0) - _card.position
		lb.size = Vector2(64.0, 36.0)
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		lb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ls := LabelSettings.new()
		ls.font = ThemeKit.bold_font()
		ls.font_size = 26
		ls.font_color = Color("eef6ff")
		ls.outline_size = 3
		ls.outline_color = Color("16325f")
		lb.label_settings = ls
		_custom_panel.add_child(lb)
		_custom_labels.append(lb)

		var minus := RoundButton.new().setup(RoundButton.Style.TEAL_STEPPER, "−", Vector2(UILayout.STEPPER_D, UILayout.STEPPER_D))
		minus.position = Vector2(UILayout.CUSTOM_MINUS_X - UILayout.STEPPER_D * 0.5, y - UILayout.STEPPER_D * 0.5) - _card.position
		minus.pressed.connect(func() -> void: custom_dec(i))
		_custom_panel.add_child(minus)
		_custom_minus.append(minus)

		var box := GradientRect.new()
		box.position = Vector2(CUSTOM_BOX[0], y - CUSTOM_BOX_H * 0.5) - _card.position
		box.setup(Vector2(CUSTOM_BOX_W, CUSTOM_BOX_H), 8.0, Color("6e9bd2"), Color("3d6aa6"), Color("274c83"), 2.0, 0.55)
		_custom_panel.add_child(box)
		var val := Label.new()
		val.position = box.position
		val.size = Vector2(CUSTOM_BOX_W, CUSTOM_BOX_H)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		val.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ls2 := LabelSettings.new()
		ls2.font = ThemeKit.bold_font()
		ls2.font_size = 26
		ls2.font_color = Color("ffffff")
		ls2.outline_size = 3
		ls2.outline_color = Color("1c3f78")
		val.label_settings = ls2
		_custom_panel.add_child(val)
		_custom_boxes.append(box)
		_custom_values_labels.append(val)

		var plus := RoundButton.new().setup(RoundButton.Style.TEAL_STEPPER, "+", Vector2(UILayout.STEPPER_D, UILayout.STEPPER_D))
		plus.position = Vector2(UILayout.CUSTOM_PLUS_X - UILayout.STEPPER_D * 0.5, y - UILayout.STEPPER_D * 0.5) - _card.position
		plus.pressed.connect(func() -> void: custom_inc(i))
		_custom_panel.add_child(plus)
		_custom_plus.append(plus)

	# preview toggle: reuse the 取消方案 slot? No - reference custom view uses
	# 预览方案 ^ in place of 取消方案, so we swap the button text/kind on tab.
	switch_tab(TAB_REC)


func _ratio_color(k: int) -> Color:
	match k:
		0:
			return ThemeKit.PIE_RED
		1:
			return Color("5aaaf7")
		2:
			return ThemeKit.PIE_YELLOW
		3:
			return ThemeKit.PIE_ORANGE
	return ThemeKit.PIE_TEAL


func _on_tab_pressed(tab: String) -> void:
	switch_tab(tab)


func _on_cancel_pressed() -> void:
	if active_tab == TAB_CUS:
		toggle_preview()
	else:
		cancel()


func open(tab: String = TAB_REC) -> void:
	_open = true
	visible = true
	selected_rec_id = state.active_scheme_id if _in_rec(state.active_scheme_id) else state.schemes_rec[0]["id"]
	selected_other_id = state.schemes_other[0]["id"]
	for i in range(5):
		custom_values[i] = int(state.custom_ratio[i])
	preview_open = false
	switch_tab(tab)
	_anim = 0.0
	_card.scale = Vector2(0.94, 0.94)
	_card.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_card, "scale", Vector2.ONE, 0.2)
	tw.tween_property(_card, "modulate:a", 1.0, 0.16)
	_play_pie_intro()


func close() -> void:
	_open = false
	visible = false
	closed.emit()


func is_open() -> bool:
	return _open


func cancel() -> void:
	if _open:
		close()


func confirm() -> bool:
	if not _open:
		return false
	match active_tab:
		TAB_REC:
			if not state.apply_scheme(selected_rec_id):
				return false
			scheme_applied.emit(selected_rec_id)
		TAB_OTH:
			if not state.apply_scheme(selected_other_id):
				return false
			scheme_applied.emit(selected_other_id)
		TAB_CUS:
			if CharState.ratio_sum(custom_values) != 10:
				_deny_confirm()
				return false
			state.set_custom_ratio(custom_values)
			state.apply_scheme("custom")
			scheme_applied.emit("custom")
	close()
	return true


func _deny_confirm() -> void:
	var tw := create_tween()
	tw.tween_property(_card, "position:x", _card.position.x + 8.0, 0.04)
	tw.tween_property(_card, "position:x", _card.position.x - 6.0, 0.05)
	tw.tween_property(_card, "position:x", float(POPUP_RECT[0]), 0.05)


func _in_rec(id: String) -> bool:
	for s in state.schemes_rec:
		if s["id"] == id:
			return true
	return false


func switch_tab(tab: String) -> void:
	if not [TAB_REC, TAB_OTH, TAB_CUS].has(tab):
		return
	active_tab = tab
	for k in _tab_buttons.keys():
		var b: GlossButton = _tab_buttons[k]
		b.set_kind(GlossButton.Kind.CYAN if k == tab else GlossButton.Kind.IDLE)
	for i in range(_pies.size()):
		_pies[i].visible = (tab == TAB_REC)
		_pies[i].set_selected(_pie_scheme_id(i) == selected_rec_id)
	for row in _other_rows:
		row.visible = (tab == TAB_OTH)
	_custom_panel.visible = (tab == TAB_CUS)
	# bottom-left button: 取消方案 (rec/oth) or 预览方案 ^ (custom)
	if tab == TAB_CUS:
		_btn_cancel.set_kind(GlossButton.Kind.BLUE)
		_btn_cancel.set_text("预览方案 ︿" if not preview_open else "收起预览 ﹀")
		_btn_confirm.set_disabled(CharState.ratio_sum(custom_values) != 10)
		_refresh_custom()
	else:
		_btn_cancel.set_kind(GlossButton.Kind.BLUE)
		_btn_cancel.set_text("取消方案")
		_btn_confirm.set_disabled(false)
	if tab == TAB_REC:
		_play_pie_intro()
	_canvas.queue_redraw()
	if _ribbon_canvas != null:
		_ribbon_canvas.queue_redraw()
	_content.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_content, "modulate:a", 1.0, 0.14)
	tab_changed.emit(tab)


func _pie_scheme_id(i: int) -> String:
	return state.schemes_rec[i]["id"]


func _play_pie_intro() -> void:
	if active_tab != TAB_REC:
		return
	for i in range(_pies.size()):
		_pies[i].animate_in(0.04 * i)


func select_pie(i: int) -> void:
	if i < 0 or i >= state.schemes_rec.size():
		return
	selected_rec_id = _pie_scheme_id(i)
	for k in range(_pies.size()):
		_pies[k].set_selected(_pie_scheme_id(k) == selected_rec_id)
		if k == i:
			_pies[k].pulse()
	_canvas.queue_redraw()
	if _ribbon_canvas != null:
		_ribbon_canvas.queue_redraw()


func get_selected_rec() -> String:
	return selected_rec_id


func select_other(i: int) -> void:
	if i < 0 or i >= state.schemes_other.size():
		return
	selected_other_id = state.schemes_other[i]["id"]
	for k in range(_other_rows.size()):
		_other_rows[k].set_selected(k == i)
	_canvas.queue_redraw()


func get_selected_other() -> String:
	return selected_other_id


func custom_inc(i: int) -> bool:
	if i < 0 or i >= 5:
		return false
	var s: int = CharState.ratio_sum(custom_values)
	if s >= 10 or int(custom_values[i]) >= 10:
		return false
	custom_values[i] = int(custom_values[i]) + 1
	_refresh_custom()
	return true


func custom_dec(i: int) -> bool:
	if i < 0 or i >= 5:
		return false
	if int(custom_values[i]) <= 0:
		return false
	custom_values[i] = int(custom_values[i]) - 1
	_refresh_custom()
	return true


func get_ratio_sum() -> int:
	return CharState.ratio_sum(custom_values)


func get_custom_values() -> Array:
	return custom_values.duplicate()


func toggle_preview() -> void:
	preview_open = not preview_open
	switch_tab(TAB_CUS)


func _refresh_custom() -> void:
	var s: int = CharState.ratio_sum(custom_values)
	for i in range(5):
		var lbl: Label = _custom_values_labels[i]
		lbl.text = str(int(custom_values[i]))
		_custom_minus[i].set_disabled(int(custom_values[i]) <= 0)
		_custom_plus[i].set_disabled(s >= 10)
	_btn_confirm.set_disabled(s != 10)
	_btn_confirm.modulate.a = 1.0 if s == 10 else 0.86
	if active_tab == TAB_CUS:
		_btn_cancel.set_text("收起预览 ﹀" if preview_open else "预览方案 ︿")
	_canvas.queue_redraw()


func _process(delta: float) -> void:
	if _anim < 1.0:
		_anim = minf(1.0, _anim + delta)
		_canvas.queue_redraw()


func _row_global_rect(key: String) -> Rect2:
	var r := UILayout.place(key)
	return Rect2(r.position.x - _card.position.x, r.position.y - _card.position.y, r.size.x, r.size.y)


func _circle_global_rect(key: String) -> Rect2:
	var r := UILayout.place_circle(key)
	return Rect2(r.position.x - _card.position.x, r.position.y - _card.position.y, r.size.x, r.size.y)


# ---------------------------------------------------------------- drawing
func _draw_canvas() -> void:
	var c := _canvas
	# All canvas drawing below uses global 1280x720 coordinates; shift the
	# canvas origin (popup top-left) so the same numbers as UILayout apply.
	c.draw_set_transform(-_card.position, 0.0, Vector2.ONE)
	# title 加点方案 (gold, dark outline) centred on the measured title block
	var tr := UILayout.place("popup_title")
	ThemeKit.draw_text_c(c, ThemeKit.bold_font(), tr.get_center() + Vector2(0, 1), "加点方案", 33,
		Color("f8d05a"), 5, Color("1a2f58"))
	# tab separators / content divider
	if active_tab == TAB_REC:
		_draw_rec(c)
	elif active_tab == TAB_OTH:
		_draw_oth(c)
	else:
		_draw_cus(c)


func _draw_card_bg(c: CanvasItem, r: Array, selected: bool) -> void:
	var rect := Rect2(r[0], r[1], r[2], r[3])
	c.draw_style_box(_sb(Color(0.15, 0.24, 0.43, 0.62), Color(0.36, 0.52, 0.78, 0.55) if not selected else Color(1.0, 0.86, 0.5, 0.95), 10, 2 if selected else 1), rect)


var _sb_cache: Dictionary = {}


func _sb(bg: Color, border: Color, rad: int, bw: int) -> StyleBoxFlat:
	var key := "%s|%s|%d|%d" % [bg.to_html(), border.to_html(), rad, bw]
	if not _sb_cache.has(key):
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg
		sb.corner_radius_top_left = rad
		sb.corner_radius_top_right = rad
		sb.corner_radius_bottom_left = rad
		sb.corner_radius_bottom_right = rad
		sb.border_color = border
		sb.set_border_width_all(bw)
		_sb_cache[key] = sb
	return _sb_cache[key]


func _draw_rec(c: CanvasItem) -> void:
	for i in range(3):
		var s: Dictionary = state.schemes_rec[i]
		var sel: bool = s["id"] == selected_rec_id
		_draw_card_bg(c, PIE_CARD[i], sel)
		var cx: float = float(PIE_CARD[i][0]) + float(PIE_CARD[i][2]) * 0.5
		ThemeKit.draw_text_c(c, ThemeKit.bold_font(), Vector2(cx, PIE_NAME_Y[i]), s["label"], 24, Color("f4fbff"), 3, Color("16325f"))
		ThemeKit.draw_text_c(c, ThemeKit.body_font(), Vector2(cx, PIE_PCT_Y[i]), s["pct"], 19, Color("2adcf4"), 3, Color("123a5e"))
	# hint under the cards
	ThemeKit.draw_text_c(c, ThemeKit.body_font(), Vector2(400, 540), "每升 1 级获得 5 点潜力，按方案比例自动分配", 17, Color(0.84, 0.93, 1.0, 0.9), 2, Color(0.08, 0.2, 0.4, 0.7))


func _draw_ribbons(c: DrawProxy) -> void:
	if active_tab != TAB_REC:
		return
	c.draw_set_transform(-_card.position, 0.0, Vector2.ONE)
	for i in range(3):
		var s: Dictionary = state.schemes_rec[i]
		if s["id"] != selected_rec_id:
			continue
		var bx: float = float(PIE_CARD[i][0]) + 8.0
		var by: float = float(PIE_CARD[i][1]) + 6.0
		var pts := PackedVector2Array([Vector2(bx, by + 4), Vector2(bx + 62, by), Vector2(bx + 64, by + 22), Vector2(bx + 2, by + 26)])
		c.draw_colored_polygon(pts, Color("f6cf55"))
		c.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color("8a5a16"), 2.0, true)
		ThemeKit.draw_text_c(c, ThemeKit.bold_font(), Vector2(bx + 32, by + 13.0), "使用中", 15, Color("6b420c"))


func _draw_oth(c: CanvasItem) -> void:
	ThemeKit.draw_text_c(c, ThemeKit.body_font(), Vector2(400, 127), "其他少侠分享的加点方案（演示数据）", 17, Color(0.85, 0.94, 1.0, 0.92), 2, Color(0.08, 0.2, 0.4, 0.7))
	for i in range(_other_rows.size()):
		var r: Array = OTHER_ROW_RECT[i]
		var sel: bool = state.schemes_other[i]["id"] == selected_other_id
		_draw_card_bg(c, r, sel)
		var cy: float = float(r[1]) + float(r[3]) * 0.5
		# radio
		var rc := Vector2(float(r[0]) + float(r[2]) - 30.0, cy)
		c.draw_circle(rc, 12.0, Color("243f70"))
		c.draw_arc(rc, 12.0, 0, TAU, 24, Color("8fb4e4"), 2.0, true)
		if sel:
			c.draw_circle(rc, 6.5, Color("f6cf55"))
	# tip line under rows
	ThemeKit.draw_text_c(c, ThemeKit.body_font(), Vector2(400, 438), "选择后点击「确认方案」切换当前加点方案", 17, Color(0.84, 0.93, 1.0, 0.88), 2, Color(0.08, 0.2, 0.4, 0.7))


func _draw_cus(c: CanvasItem) -> void:
	var s: int = CharState.ratio_sum(custom_values)
	var txt := "可分配比例：%d" % s
	var col := Color("f4fbff") if s == 10 else Color("ffd27a")
	ThemeKit.draw_text_c(c, ThemeKit.bold_font(), Vector2(412, RATIO_LINE_Y), txt, 28, col, 3, Color("16325f"))
	# little info icon right of the ratio line
	var ic := Vector2(560, RATIO_LINE_Y)
	c.draw_circle(ic, 11.0, Color("4b7fc4") if s == 10 else Color("e09a3a"))
	c.draw_arc(ic, 11.0, 0, TAU, 24, Color("d7eaff"), 2.0, true)
	ThemeKit.draw_text_c(c, ThemeKit.bold_font(), ic + Vector2(0, -0.5), "i", 16, Color("ffffff"))
	c.draw_line(Vector2(238, 186), Vector2(576, 186), Color(0.6, 0.78, 1.0, 0.35), 1.5)
	if s != 10:
		ThemeKit.draw_text_c(c, ThemeKit.body_font(), Vector2(412, 205), "比例合计需等于 10（当前 %d）" % s, 17, Color("ffd27a"), 2, Color("16325f"))
	# preview box
	if preview_open:
		var pr := Rect2(PREVIEW_RECT[0], PREVIEW_RECT[1], PREVIEW_RECT[2], PREVIEW_RECT[3])
		c.draw_style_box(_sb(Color(0.12, 0.24, 0.45, 0.92), Color("4fb9d6"), 8, 1), pr)
		ThemeKit.draw_text_c(c, ThemeKit.bold_font(), pr.get_center(), state.ratio_preview(custom_values), 18, Color("a9f4ff"))


# ---------------------------------------------------------------- other row widget
class OtherRow extends Control:
	signal clicked
	var _scheme: Dictionary
	var _color_fn: Callable
	var _selected: bool = false
	var _hovered: bool = false

	func setup_data(scheme: Dictionary, color_fn: Callable) -> void:
		_scheme = scheme
		_color_fn = color_fn
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(func() -> void:
			_hovered = true
			queue_redraw())
		mouse_exited.connect(func() -> void:
			_hovered = false
			queue_redraw())

	func set_selected(v: bool) -> void:
		_selected = v
		queue_redraw()

	func click_for_test() -> void:
		clicked.emit()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			clicked.emit()
			accept_event()

	func _draw() -> void:
		# mini pie + texts
		var c := Vector2(46, size.y * 0.5)
		var r: float = 29.0
		draw_circle(c, r, Color("25406e"))
		draw_circle(c, r - 3.0, Color("9fb9e6"))
		draw_circle(c, r - 5.0, Color("eef5ff"))
		var total := 0.0
		for v in _scheme["ratios"]:
			total += float(v)
		var a0: float = -PI * 0.5
		for k in range(5):
			var rv: float = float(_scheme["ratios"][k])
			if rv <= 0.0:
				continue
			var sweep: float = rv / maxf(1.0, total) * TAU
			var pts := PackedVector2Array([c])
			var steps: int = maxi(3, int(ceil(sweep / 0.1)))
			for i in range(steps + 1):
				var a: float = a0 + sweep * float(i) / float(steps)
				pts.append(c + Vector2(cos(a), sin(a)) * (r - 5.0))
			draw_colored_polygon(pts, _color_fn.call(k))
			a0 += sweep
		var tcol := Color("fff3c2") if _hovered or _selected else Color("f4fbff")
		var label: String = _scheme["label"]
		ThemeKit.draw_text_c(self, ThemeKit.bold_font(), Vector2(180, size.y * 0.5 - 12.0), label, 27, tcol, 3, Color("16325f"))
		ThemeKit.draw_text_c(self, ThemeKit.body_font(), Vector2(180, size.y * 0.5 + 17.0), _scheme["pct"], 18, Color("2adcf4"), 2, Color("123a5e"))


# ---------------------------------------------------------------- F1 entries
func get_popup_entries() -> Array:
	# Live geometry of the popup controls in global 1280x720 coords (unscaled
	# card size; read after the 0.2s open animation has settled).
	var out: Array = []
	var origin: Vector2 = _card.global_position
	out.append({"name": "popup", "actual": Rect2(origin, _card.size), "anchor": false})
	out.append({"name": "popup_x", "actual": _close_x.get_global_rect(), "anchor": false})
	var tr := UILayout.place("popup_title")
	var local := Vector2(tr.position.x - float(POPUP_RECT[0]), tr.position.y - float(POPUP_RECT[1]))
	out.append({"name": "popup_title", "actual": Rect2(origin + local, tr.size), "anchor": false})
	for pair in [["tab_rec", TAB_REC], ["tab_oth", TAB_OTH], ["tab_cus", TAB_CUS]]:
		var b: GlossButton = _tab_buttons[pair[1]]
		out.append({"name": pair[0], "actual": b.get_global_rect(), "anchor": false})
	for i in range(_pies.size()):
		var pie: PieChart = _pies[i]
		var pr := UILayout.place_circle("pie%d" % (i + 1))
		out.append({"name": "pie%d" % (i + 1), "actual": Rect2(pie.global_position + pie.size * 0.5 - pr.size * 0.5, pr.size), "anchor": true})
	out.append({"name": "btn_cancel", "actual": _btn_cancel.get_global_rect(), "anchor": false})
	out.append({"name": "btn_confirm", "actual": _btn_confirm.get_global_rect(), "anchor": false})
	return out
