extends CanvasLayer

# Chinese VFX-lab UI (original layout): left effect list + info, right parameter
# bench (8 sliders, transport buttons, toggles), top status pill, FPS/DC readout.
# Built in code so no theme/font files are shipped; uses SystemFont fallback.

const C := preload("res://scripts/fx_catalog.gd")

const COL_TEXT := Color(0.91, 0.93, 0.96)
const COL_DIM := Color(0.55, 0.59, 0.66)
const COL_PANEL := Color(0.035, 0.043, 0.060, 0.88)
const COL_PANEL_EDGE := Color(0.20, 0.24, 0.30, 0.85)
const COL_ROW := Color(0.085, 0.10, 0.13, 0.65)
const COL_ROW_HOVER := Color(0.12, 0.145, 0.19, 0.85)
const COL_ROW_SEL := Color(0.13, 0.17, 0.23, 0.95)
const COL_BTN := Color(0.10, 0.12, 0.155, 0.92)
const COL_BTN_HOVER := Color(0.15, 0.18, 0.23, 0.95)
const COL_BTN_ON := Color(0.18, 0.24, 0.32, 0.98)

var lab: Node
var font: SystemFont
var root_ui: Control
var rows: Array = []
var sliders: Dictionary = {}
var value_labels: Dictionary = {}
var buttons: Dictionary = {}
var info_name: Label
var info_desc: Label
var info_meta: Label
var status_label: Label
var perf_label: Label
var pill_label: Label
var pill_panel: Panel
var left_panel: Panel
var right_panel: Panel
var _sel_index: int = -1
var _pill_timer: float = 0.0


func setup(lab_node: Node) -> void:
	lab = lab_node
	layer = 10
	font = SystemFont.new()
	font.font_names = PackedStringArray([
		"PingFang SC", "Hiragino Sans GB", "Heiti SC", "Microsoft YaHei",
		"Noto Sans CJK SC", "Arial Unicode MS", "sans-serif",
	])
	font.allow_system_fallback = true
	_build_root()
	_build_left()
	_build_right()
	_build_pill()


func _style(bg: Color, edge: Color = Color(0, 0, 0, 0), bw: int = 0, radius: int = 5) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	if bw > 0:
		s.border_color = edge
		s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.content_margin_top = 2
	s.content_margin_bottom = 2
	return s


func _mk_label(text: String, fsize: int, color: Color, pos: Vector2, width: float, parent: Control) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", fsize)
	l.add_theme_color_override("font_color", color)
	l.position = pos
	l.size = Vector2(width, fsize + 8)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _mk_button(text: String, pos: Vector2, sz: Vector2, parent: Control, accent: Color = Color(0.35, 0.45, 0.60)) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_color", COL_TEXT)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.position = pos
	b.custom_minimum_size = sz
	b.size = sz
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_stylebox_override("normal", _style(COL_BTN, Color(accent.r, accent.g, accent.b, 0.45), 1))
	b.add_theme_stylebox_override("hover", _style(COL_BTN_HOVER, accent, 1))
	b.add_theme_stylebox_override("pressed", _style(COL_BTN_ON, accent, 1))
	parent.add_child(b)
	return b


func _build_root() -> void:
	var th := Theme.new()
	th.default_font = font
	th.default_font_size = 13
	root_ui = Control.new()
	root_ui.name = "UIRoot"
	root_ui.theme = th
	root_ui.position = Vector2.ZERO
	root_ui.size = Vector2(1280, 720)
	root_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_ui)


func _build_left() -> void:
	left_panel = Panel.new()
	left_panel.name = "LeftPanel"
	left_panel.position = Vector2(0, 0)
	left_panel.size = Vector2(326, 720)
	left_panel.add_theme_stylebox_override("panel", _style(COL_PANEL, COL_PANEL_EDGE, 1, 0))
	left_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	root_ui.add_child(left_panel)

	_mk_label("星蚀 VFX Lab", 24, COL_TEXT, Vector2(14, 8), 300, left_panel)
	_mk_label("原创程序化特效 · Godot 4.6 GL Compatibility", 11, COL_DIM, Vector2(15, 42), 300, left_panel)
	_mk_label("特效列表 · 17 条目（点击或 ↑↓ 切换）", 11, COL_DIM, Vector2(15, 62), 300, left_panel)

	var y0 := 82.0
	var rh := 25.0
	for i in C.EFFECTS.size():
		var e: Dictionary = C.EFFECTS[i]
		var accent: Color = e["accent"]
		var b := Button.new()
		b.name = "Row%02d" % i
		b.text = "%02d  %s" % [i + 1, str(e["name"])]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_override("font", font)
		b.add_theme_font_size_override("font_size", 13)
		b.add_theme_color_override("font_color", Color(0.80, 0.84, 0.90))
		b.add_theme_color_override("font_hover_color", Color.WHITE)
		b.add_theme_color_override("font_pressed_color", Color.WHITE)
		b.position = Vector2(12, y0 + float(i) * rh)
		b.custom_minimum_size = Vector2(302, rh - 2.0)
		b.size = Vector2(302, rh - 2.0)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_stylebox_override("normal", _style(COL_ROW, Color(0, 0, 0, 0), 0, 4))
		b.add_theme_stylebox_override("hover", _style(COL_ROW_HOVER, Color(accent.r, accent.g, accent.b, 0.55), 1, 4))
		b.add_theme_stylebox_override("pressed", _style(COL_ROW_SEL, Color(accent.r, accent.g, accent.b, 0.9), 1, 4))
		b.pressed.connect(_on_row_pressed.bind(i))
		left_panel.add_child(b)
		rows.append(b)

	var yb := y0 + float(C.EFFECTS.size()) * rh + 6.0  # ~513
	var sep := ColorRect.new()
	sep.color = Color(0.22, 0.26, 0.32, 0.8)
	sep.position = Vector2(14, yb)
	sep.size = Vector2(298, 1)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_panel.add_child(sep)
	info_name = _mk_label("", 16, COL_TEXT, Vector2(14, yb + 6.0), 300, left_panel)
	info_desc = _mk_label("", 12, Color(0.78, 0.82, 0.88), Vector2(14, yb + 32.0), 298, left_panel)
	info_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_desc.size = Vector2(298, 40)
	info_meta = _mk_label("", 11, COL_DIM, Vector2(14, yb + 76.0), 300, left_panel)
	_mk_label("空格 试放/重播 · Esc 停止 · ↑↓/←→ 切换", 11, COL_DIM, Vector2(14, 632), 302, left_panel)
	_mk_label("A 自动演示 · L 循环预览 · F 全屏/隐藏面板", 11, COL_DIM, Vector2(14, 650), 302, left_panel)
	_mk_label("R 重置参数 · 鼠标点击画面也可试放", 11, COL_DIM, Vector2(14, 668), 302, left_panel)
	_mk_label("原创程序化资产 · 无外部贴图/模型/字体文件", 10, Color(0.42, 0.46, 0.53), Vector2(14, 694), 302, left_panel)


func _build_right() -> void:
	right_panel = Panel.new()
	right_panel.name = "RightPanel"
	right_panel.position = Vector2(1016, 8)
	right_panel.size = Vector2(256, 704)
	right_panel.add_theme_stylebox_override("panel", _style(COL_PANEL, COL_PANEL_EDGE, 1, 8))
	right_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	root_ui.add_child(right_panel)

	_mk_label("参数调节", 16, COL_TEXT, Vector2(14, 8), 220, right_panel)
	_mk_label("实时作用于当前特效", 10, COL_DIM, Vector2(14, 30), 220, right_panel)

	var y := 48.0
	for key: String in C.PARAM_KEYS:
		var info: Dictionary = C.PARAM_INFO[key]
		var lbl := _mk_label(str(info["label"]), 12, Color(0.82, 0.86, 0.92), Vector2(14, y), 120, right_panel)
		lbl.name = "Lbl_" + key
		var val := _mk_label("", 11, COL_DIM, Vector2(166, y + 1.0), 76, right_panel)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value_labels[key] = val
		var sl := HSlider.new()
		sl.name = "Slider_" + key
		sl.min_value = float(info["min"])
		sl.max_value = float(info["max"])
		sl.step = 0.01
		sl.value = float(info["def"])
		sl.position = Vector2(14, y + 18.0)
		sl.size = Vector2(228, 16)
		sl.focus_mode = Control.FOCUS_NONE
		sl.value_changed.connect(_on_slider_changed.bind(key))
		right_panel.add_child(sl)
		sliders[key] = sl
		y += 45.0
	# transport buttons
	var by := 414.0
	var bw := 110.0
	var bh := 28.0
	var gx := 14.0
	var gap := 8.0
	buttons["replay"] = _mk_button("重播", Vector2(gx, by), Vector2(bw, bh), right_panel, Color(0.95, 0.75, 0.35))
	buttons["stop"] = _mk_button("停止", Vector2(gx + bw + gap, by), Vector2(bw, bh), right_panel, Color(0.95, 0.45, 0.35))
	buttons["prev"] = _mk_button("上一个", Vector2(gx, by + 34.0), Vector2(bw, bh), right_panel)
	buttons["next"] = _mk_button("下一个", Vector2(gx + bw + gap, by + 34.0), Vector2(bw, bh), right_panel)
	buttons["loop"] = _mk_button("循环预览: 关", Vector2(gx, by + 68.0), Vector2(bw, bh), right_panel, Color(0.45, 0.8, 0.65))
	buttons["auto"] = _mk_button("自动演示: 开", Vector2(gx + bw + gap, by + 68.0), Vector2(bw, bh), right_panel, Color(0.45, 0.8, 0.65))
	buttons["fullscreen"] = _mk_button("全屏演示 F", Vector2(gx, by + 102.0), Vector2(bw, bh), right_panel, Color(0.55, 0.65, 0.95))
	buttons["reset"] = _mk_button("重置参数 R", Vector2(gx + bw + gap, by + 102.0), Vector2(bw, bh), right_panel, Color(0.85, 0.70, 0.45))

	buttons["replay"].pressed.connect(_on_replay)
	buttons["stop"].pressed.connect(_on_stop)
	buttons["prev"].pressed.connect(_on_prev)
	buttons["next"].pressed.connect(_on_next)
	buttons["loop"].pressed.connect(_on_loop)
	buttons["auto"].pressed.connect(_on_auto)
	buttons["fullscreen"].pressed.connect(_on_fullscreen)
	buttons["reset"].pressed.connect(_on_reset)

	var sep := ColorRect.new()
	sep.color = Color(0.22, 0.26, 0.32, 0.8)
	sep.position = Vector2(14, 592)
	sep.size = Vector2(228, 1)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_panel.add_child(sep)
	status_label = _mk_label("状态: 待机", 12, COL_TEXT, Vector2(14, 602), 232, right_panel)
	perf_label = _mk_label("FPS -- · DC --", 11, COL_DIM, Vector2(14, 624), 232, right_panel)
	_mk_label("快捷键  1–9 快选 · F 隐藏面板", 10, Color(0.42, 0.46, 0.53), Vector2(14, 676), 232, right_panel)


func _build_pill() -> void:
	pill_panel = Panel.new()
	pill_panel.name = "Pill"
	pill_panel.position = Vector2(340, 10)
	pill_panel.size = Vector2(360, 30)
	pill_panel.add_theme_stylebox_override("panel", _style(Color(0.035, 0.043, 0.06, 0.72), Color(0.25, 0.3, 0.38, 0.7), 1, 15))
	pill_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ui.add_child(pill_panel)
	pill_label = _mk_label("", 13, COL_TEXT, Vector2(14, 4), 330, pill_panel)
	pill_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


# --- callbacks -------------------------------------------------------------

func _on_row_pressed(i: int) -> void:
	lab.select_effect(i, true)


func _on_slider_changed(value: float, key: String) -> void:
	lab.set_param(key, value)
	_update_value_label(key, value)


func _on_replay() -> void:
	lab.trigger_current()


func _on_stop() -> void:
	lab.stop_current()


func _on_prev() -> void:
	lab.prev_effect()


func _on_next() -> void:
	lab.next_effect()


func _on_loop() -> void:
	lab.set_loop_preview(not bool(lab.loop_preview))


func _on_auto() -> void:
	lab.set_auto(not bool(lab.auto_demo))


func _on_fullscreen() -> void:
	lab.set_fullscreen(not bool(lab.fullscreen))


func _on_reset() -> void:
	lab.reset_params()


# --- state sync ------------------------------------------------------------

func _update_value_label(key: String, value: float) -> void:
	if value_labels.has(key):
		(value_labels[key] as Label).text = "%0.2f" % value


func sync_param(key: String, value: float) -> void:
	if sliders.has(key):
		var sl := sliders[key] as HSlider
		if absf(sl.value - value) > 0.0005:
			sl.set_value_no_signal(value)
	_update_value_label(key, value)


func sync_all_params(p: Dictionary) -> void:
	for key: String in C.PARAM_KEYS:
		sync_param(key, float(p.get(key, 0.0)))


func select(idx: int) -> void:
	_sel_index = idx
	for i in rows.size():
		var b := rows[i] as Button
		var e: Dictionary = C.EFFECTS[i]
		var sel := i == idx
		var accent: Color = e["accent"]
		if sel:
			b.add_theme_color_override("font_color", Color.WHITE)
			b.add_theme_stylebox_override("normal", _style(COL_ROW_SEL, Color(accent.r, accent.g, accent.b, 0.9), 1, 4))
		else:
			b.add_theme_color_override("font_color", Color(0.80, 0.84, 0.90))
			b.add_theme_stylebox_override("normal", _style(COL_ROW, Color(0, 0, 0, 0), 0, 4))
	var e2: Dictionary = C.EFFECTS[idx]
	info_name.text = "%02d  %s" % [idx + 1, str(e2["name"])]
	info_name.add_theme_color_override("font_color", (e2["accent"] as Color).lerp(Color.WHITE, 0.25))
	info_desc.text = str(e2["desc"])
	info_desc.add_theme_color_override("font_color", Color(0.80, 0.84, 0.90))
	info_meta.text = "家族 %s · 时长 %.1fs · 地面 %s" % [str(e2["family"]), float(e2["dur"]), "开" if bool(e2["floor"]) else "关"]
	pill_label.text = "%02d / %d · %s" % [idx + 1, C.EFFECTS.size(), str(e2["name"])]
	if pill_panel != null:
		var ac: Color = e2["accent"]
		pill_panel.add_theme_stylebox_override("panel", _style(Color(0.035, 0.043, 0.06, 0.74), Color(ac.r, ac.g, ac.b, 0.8), 1, 15))


func set_flags(auto_on: bool, loop_on: bool, full_on: bool) -> void:
	(buttons["auto"] as Button).text = "自动演示: %s" % ("开" if auto_on else "关")
	(buttons["loop"] as Button).text = "循环预览: %s" % ("开" if loop_on else "关")
	(buttons["fullscreen"] as Button).text = "面板: 隐藏" if full_on else "全屏演示 F"
	var auto_b := buttons["auto"] as Button
	if auto_on:
		auto_b.add_theme_stylebox_override("normal", _style(COL_BTN_ON, Color(0.45, 0.8, 0.65, 0.9), 1))
	else:
		auto_b.add_theme_stylebox_override("normal", _style(COL_BTN, Color(0.45, 0.8, 0.65, 0.45), 1))
	var loop_b := buttons["loop"] as Button
	if loop_on:
		loop_b.add_theme_stylebox_override("normal", _style(COL_BTN_ON, Color(0.45, 0.8, 0.65, 0.9), 1))
	else:
		loop_b.add_theme_stylebox_override("normal", _style(COL_BTN, Color(0.45, 0.8, 0.65, 0.45), 1))


func set_ui_visible(v: bool) -> void:
	root_ui.visible = v


func ui_visible() -> bool:
	return root_ui.visible


func update_status(st: Dictionary) -> void:
	status_label.text = "状态: %s · 进度 %d%%" % [str(st.get("state_text", "待机")), int(round(float(st.get("progress", 0.0)) * 100.0))]
	if bool(st.get("recording", false)):
		perf_label.text = "REC · DC %d · 粒子场 %d" % [int(st.get("dc", 0)), int(st.get("pfields", 0))]
	elif bool(st.get("capture", false)):
		perf_label.text = "STILL · DC %d · 粒子场 %d" % [int(st.get("dc", 0)), int(st.get("pfields", 0))]
	else:
		perf_label.text = "FPS %d · DC %d · 粒子场 %d" % [int(st.get("fps", 0)), int(st.get("dc", 0)), int(st.get("pfields", 0))]
