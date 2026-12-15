class_name CreekHud
extends CanvasLayer
# 中文 HUD（第二轮 T-20261215-011 瘦身，原创样式）：
#   左上：标题卡（26px 标题 + 12px 副标题 + 12px 统计）；
#   右上：默认折叠的 280×36 标题条（点击 / Tab 展开全部开关/滑条/动作）；
#   底部：1280×42 横向章节条（8 段，≥32px 高，14px 字）；
#   章节条上方：13px 提示条（α0.55 暗底，对比 ≥7:1）；模式 8 左上水位面板；选型表浮层；编辑提示。

signal mode_requested(index: int)
signal toggle_requested(key: String, on: bool)
signal slider_changed(key: String, value: float)
signal action_requested(action: String)

const TOGGLE_DEFS := [
	{"key": "refraction", "label": "折射"},
	{"key": "reflection", "label": "倒影"},
	{"key": "caustics", "label": "焦散"},
	{"key": "sparkle", "label": "波光"},
	{"key": "rain", "label": "雨"},
	{"key": "grid", "label": "网格线"},
	{"key": "flow_arrows", "label": "流场箭头"},
	{"key": "flow_heat", "label": "速度热图"},
]
const SLIDER_DEFS := [
	{"key": "wave_speed", "label": "波速", "min": 0.2, "max": 3.0, "step": 0.05, "default": 1.0, "fmt": "%.2f"},
	{"key": "scale", "label": "尺度", "min": 0.4, "max": 2.5, "step": 0.05, "default": 1.0, "fmt": "%.2f"},
	{"key": "strength", "label": "强度", "min": 0.0, "max": 2.0, "step": 0.05, "default": 1.0, "fmt": "%.2f"},
	{"key": "flow_dir", "label": "流向 °", "min": 0.0, "max": 360.0, "step": 1.0, "default": 0.0, "fmt": "%.0f"},
	{"key": "opacity", "label": "透明度", "min": 0.3, "max": 1.0, "step": 0.01, "default": 0.92, "fmt": "%.2f"},
	{"key": "rain", "label": "雨量", "min": 0.0, "max": 1.0, "step": 0.05, "default": 0.65, "fmt": "%.2f"},
]
const ACTION_DEFS := [
	["pause", "暂停", "Space"],
	["tour", "自动巡演", "T"],
	["gate", "闸门", "G"],
	["selection", "选型表", "V"],
	["edit", "河道编辑", "E"],
	["reset", "重置", "R"],
]
const HINT_TEXT := "1–8 切换 · 点击水面涟漪 · 空格 暂停 · T 巡演 · G 闸门 · V 选型表 · E 编辑 · Q 雨 · R 重置 · H 隐藏 · Tab 面板"

var main
var root: Control
var title_card: PanelContainer
var compact_label: Label
var chapter_bar: PanelContainer
var hint_panel: PanelContainer
var right_panel: PanelContainer
var right_header: Button
var right_body: VBoxContainer
var mode_card_title: Label
var mode_card_principle: Label
var mode_card_cost: Label
var mode_card_use: Label
var stats_label: Label
var toast_label: Label
var edit_tip: PanelContainer
var level_panel: PanelContainer
var level_up_label: Label
var level_dn_label: Label
var level_gate_label: Label
var selection_root: Control
var res_button: Button
var mode_btns: Array[Button] = []
var toggle_btns: Dictionary = {}
var slider_nodes: Dictionary = {}
var slider_labels: Dictionary = {}
var slider_fmts: Dictionary = {}
var action_btns: Dictionary = {}
var _slider_dragging: Dictionary = {}
var _syncing := false
var _last_mode := -1
var _last_ui := true
var _toast_t := 0.0
var _mode_normal_sb: StyleBoxFlat
var _mode_sel_sb: StyleBoxFlat

var ui_visible := true
var expanded := false
var compact_mode := false


func setup(main_ref) -> void:
	main = main_ref
	layer = 2
	root = Control.new()
	root.name = "UIRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var font := SystemFont.new()
	font.font_names = PackedStringArray(["PingFang SC", "Hiragino Sans GB", "Heiti SC", "Microsoft YaHei", "Noto Sans CJK SC", "sans-serif"])
	font.allow_system_fallback = true
	var theme := Theme.new()
	theme.default_font = font
	theme.default_font_size = 13
	root.theme = theme

	_build_title()
	_build_compact_title()
	_build_chapter_bar()
	_build_hint()
	_build_right_panel()
	_build_level_panel()
	_build_toast()
	_build_edit_tip()
	_build_selection()
	_apply_compact()
	_refresh(true)


func _sb(bg: Color, border: Color, bw: int = 1, radius: int = 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	return s


func _panel_sb(alpha: float = 0.84) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.025, 0.095, 0.11, alpha)
	s.border_color = Color(0.42, 0.78, 0.76, 0.42)
	s.set_border_width_all(1)
	s.set_corner_radius_all(9)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _style_button(b: Button, font_size: int = 12, accent: Color = Color(0.56, 0.96, 0.9)) -> void:
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", Color(0.88, 0.96, 0.94))
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_color_override("font_pressed_color", Color(1.0, 1.0, 0.94))
	b.add_theme_stylebox_override("normal", _sb(Color(0.06, 0.16, 0.18, 0.88), Color(0.34, 0.58, 0.58, 0.6)))
	b.add_theme_stylebox_override("hover", _sb(Color(0.10, 0.25, 0.27, 0.94), Color(0.55, 0.86, 0.83, 0.85)))
	b.add_theme_stylebox_override("pressed", _sb(Color(0.15, 0.40, 0.42, 0.96), accent, 2))
	b.add_theme_stylebox_override("focus", _sb(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0))


func _build_title() -> void:
	title_card = PanelContainer.new()
	title_card.name = "TitleCard"
	title_card.position = Vector2(14, 10)
	title_card.custom_minimum_size = Vector2(380, 0)
	title_card.add_theme_stylebox_override("panel", _panel_sb(0.80))
	title_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(title_card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", -4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_card.add_child(box)
	var t := _label("同一条河 · 8 种 2D 水面做法", 26, Color(0.98, 0.96, 0.88))
	t.add_theme_constant_override("outline_size", 5)
	t.add_theme_color_override("font_outline_color", Color(0.02, 0.12, 0.14, 0.5))
	box.add_child(t)
	var sub := _label("Godot 4.6 · GL 1280×720 · 原创程序化 · 机制研究 BV16zCRzjEaP", 12, Color(0.83, 0.95, 0.93))
	box.add_child(sub)
	stats_label = _label("FPS -- · dc -- · t 0.0 s", 12, Color(0.88, 0.96, 0.94))
	box.add_child(stats_label)


func _build_compact_title() -> void:
	compact_label = _label("01 · 序列帧平铺", 26, Color(0.98, 0.96, 0.88))
	compact_label.position = Vector2(18, 12)
	compact_label.add_theme_constant_override("outline_size", 6)
	compact_label.add_theme_color_override("font_outline_color", Color(0.02, 0.10, 0.12, 0.75))
	compact_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	compact_label.visible = false
	root.add_child(compact_label)


func _build_chapter_bar() -> void:
	chapter_bar = PanelContainer.new()
	chapter_bar.name = "ChapterBar"
	chapter_bar.position = Vector2(0, 678)
	chapter_bar.custom_minimum_size = Vector2(1280, 42)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.020, 0.070, 0.085, 0.86)
	sb.border_color = Color(0.42, 0.78, 0.76, 0.35)
	sb.border_width_top = 1
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	chapter_bar.add_theme_stylebox_override("panel", sb)
	chapter_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(chapter_bar)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 4)
	chapter_bar.add_child(hb)
	_mode_normal_sb = _sb(Color(0.07, 0.17, 0.19, 0.88), Color(0.30, 0.52, 0.52, 0.5), 1, 5)
	_mode_sel_sb = _sb(Color(0.16, 0.42, 0.43, 0.97), Color(0.72, 1.0, 0.92, 0.95), 2, 5)
	for i in ModeInfo.COUNT:
		var b := Button.new()
		b.text = "%d  %s" % [i + 1, str(ModeInfo.LIST[i]["short"])]
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size = Vector2(150, 34)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 14)
		b.add_theme_color_override("font_color", Color(0.86, 0.95, 0.93))
		b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
		b.add_theme_stylebox_override("normal", _mode_normal_sb)
		b.add_theme_stylebox_override("hover", _sb(Color(0.11, 0.26, 0.28, 0.94), Color(0.55, 0.86, 0.83, 0.85), 1, 5))
		b.add_theme_stylebox_override("pressed", _mode_sel_sb)
		b.add_theme_stylebox_override("focus", _sb(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0))
		var idx := i
		b.pressed.connect(func() -> void: mode_requested.emit(idx))
		hb.add_child(b)
		mode_btns.append(b)


func _build_hint() -> void:
	hint_panel = PanelContainer.new()
	hint_panel.name = "HintBar"
	hint_panel.position = Vector2(300, 648)
	hint_panel.custom_minimum_size = Vector2(680, 22)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.020, 0.055, 0.070, 0.55)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	hint_panel.add_theme_stylebox_override("panel", sb)
	hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hint_panel)
	var l := _label(HINT_TEXT, 13, Color(0.95, 0.99, 0.97))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_panel.add_child(l)


func _build_right_panel() -> void:
	right_panel = PanelContainer.new()
	right_panel.name = "RightPanel"
	right_panel.position = Vector2(986, 8)
	right_panel.custom_minimum_size = Vector2(280, 0)
	right_panel.add_theme_stylebox_override("panel", _panel_sb(0.84))
	right_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(right_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	right_panel.add_child(vb)

	right_header = Button.new()
	right_header.text = "01 · 序列帧平铺 ▾"
	right_header.alignment = HORIZONTAL_ALIGNMENT_LEFT
	right_header.custom_minimum_size = Vector2(256, 36)
	right_header.focus_mode = Control.FOCUS_NONE
	right_header.add_theme_font_size_override("font_size", 14)
	right_header.add_theme_color_override("font_color", Color(0.98, 0.95, 0.80))
	right_header.add_theme_stylebox_override("normal", _sb(Color(0.08, 0.20, 0.22, 0.90), Color(0.42, 0.78, 0.76, 0.5), 1, 6))
	right_header.add_theme_stylebox_override("hover", _sb(Color(0.12, 0.30, 0.32, 0.95), Color(0.62, 0.92, 0.88, 0.9), 1, 6))
	right_header.add_theme_stylebox_override("pressed", _sb(Color(0.16, 0.40, 0.42, 0.97), Color(0.72, 1.0, 0.92, 0.95), 2, 6))
	right_header.add_theme_stylebox_override("focus", _sb(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0))
	right_header.pressed.connect(func() -> void: toggle_expand())
	vb.add_child(right_header)

	right_body = VBoxContainer.new()
	right_body.add_theme_constant_override("separation", 4)
	right_body.visible = false
	vb.add_child(right_body)
	var body := right_body

	mode_card_title = _label("01 · 序列帧动画与平铺", 18, Color(0.98, 0.95, 0.80))
	body.add_child(mode_card_title)
	mode_card_principle = _label("", 13, Color(0.86, 0.95, 0.93))
	mode_card_principle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mode_card_principle.custom_minimum_size = Vector2(254, 0)
	body.add_child(mode_card_principle)
	mode_card_cost = _label("", 13, Color(0.98, 0.86, 0.52))
	body.add_child(mode_card_cost)
	mode_card_use = _label("", 13, Color(0.72, 0.90, 0.92))
	mode_card_use.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mode_card_use.custom_minimum_size = Vector2(254, 0)
	body.add_child(mode_card_use)

	var sep := HSeparator.new()
	body.add_child(sep)
	body.add_child(_label("分层开关", 13, Color(0.65, 0.92, 0.88)))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 5)
	body.add_child(grid)
	for def in TOGGLE_DEFS:
		var key: String = str(def["key"])
		var b := Button.new()
		b.text = str(def["label"])
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(78, 28)
		_style_button(b, 12)
		b.toggled.connect(func(on: bool) -> void:
			if _syncing:
				return
			toggle_requested.emit(key, on)
		)
		grid.add_child(b)
		toggle_btns[key] = b
		if key == "grid" or key == "flow_arrows" or key == "flow_heat":
			b.visible = false

	var res_row := HBoxContainer.new()
	res_row.add_theme_constant_override("separation", 6)
	body.add_child(res_row)
	res_button = Button.new()
	res_button.focus_mode = Control.FOCUS_NONE
	res_button.custom_minimum_size = Vector2(254, 30)
	res_button.text = "模拟分辨率：中 128×72"
	res_button.visible = false
	_style_button(res_button, 12, Color(0.98, 0.86, 0.52))
	res_button.pressed.connect(func() -> void: action_requested.emit("cycle_res"))
	res_row.add_child(res_button)

	body.add_child(_label("参数", 13, Color(0.65, 0.92, 0.88)))
	for def in SLIDER_DEFS:
		_build_slider_row(def, body)

	var grid2 := GridContainer.new()
	grid2.columns = 3
	grid2.add_theme_constant_override("h_separation", 5)
	grid2.add_theme_constant_override("v_separation", 5)
	body.add_child(grid2)
	for ad in ACTION_DEFS:
		var key2: String = str(ad[0])
		var b2 := Button.new()
		b2.text = "%s %s" % [str(ad[1]), str(ad[2])]
		b2.toggle_mode = (key2 != "reset")
		b2.custom_minimum_size = Vector2(82, 32)
		b2.focus_mode = Control.FOCUS_NONE
		_style_button(b2, 12)
		b2.pressed.connect(func() -> void: action_requested.emit(key2))
		grid2.add_child(b2)
		action_btns[key2] = b2

	var note := _label("分层开关在模式 6 全部生效、模式 7 部分生效；雨层全模式生效。", 12, Color(0.66, 0.84, 0.84))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(254, 0)
	body.add_child(note)


func _build_slider_row(def: Dictionary, parent: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.custom_minimum_size = Vector2(0, 22)
	var name_l := _label(str(def["label"]), 13, Color(0.80, 0.92, 0.90))
	name_l.custom_minimum_size = Vector2(56, 0)
	row.add_child(name_l)
	var sl := HSlider.new()
	sl.min_value = float(def["min"])
	sl.max_value = float(def["max"])
	sl.step = float(def["step"])
	sl.value = float(def["default"])
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.custom_minimum_size = Vector2(116, 18)
	sl.focus_mode = Control.FOCUS_NONE
	row.add_child(sl)
	var val_l := _label("", 13, Color(0.96, 0.98, 0.88))
	val_l.custom_minimum_size = Vector2(42, 0)
	val_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(val_l)
	parent.add_child(row)
	var key: String = str(def["key"])
	var fmt: String = str(def["fmt"])
	slider_nodes[key] = sl
	slider_labels[key] = val_l
	slider_fmts[key] = fmt
	val_l.text = fmt % float(sl.value)
	_slider_dragging[key] = false
	sl.value_changed.connect(func(v: float) -> void:
		if _syncing:
			return
		val_l.text = fmt % v
		slider_changed.emit(key, v)
	)
	sl.drag_started.connect(func() -> void: _slider_dragging[key] = true)
	sl.drag_ended.connect(func(_changed: bool) -> void: _slider_dragging[key] = false)


func _build_level_panel() -> void:
	level_panel = PanelContainer.new()
	level_panel.position = Vector2(14, 532)
	level_panel.custom_minimum_size = Vector2(208, 0)
	level_panel.add_theme_stylebox_override("panel", _panel_sb(0.84))
	level_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	level_panel.visible = false
	root.add_child(level_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	level_panel.add_child(vb)
	vb.add_child(_label("闸门水位（相对初始）", 13, Color(0.65, 0.92, 0.88)))
	level_up_label = _label("上游水位  +0.0 cm", 13, Color(0.98, 0.90, 0.62))
	vb.add_child(level_up_label)
	level_dn_label = _label("下游水位  +0.0 cm", 13, Color(0.70, 0.90, 0.95))
	vb.add_child(level_dn_label)
	level_gate_label = _label("闸门：开启", 13, Color(0.88, 0.96, 0.94))
	vb.add_child(level_gate_label)


func _build_toast() -> void:
	toast_label = _label("", 24, Color(1.0, 0.97, 0.82))
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.position = Vector2(440, 18)
	toast_label.size = Vector2(520, 36)
	toast_label.add_theme_constant_override("outline_size", 6)
	toast_label.add_theme_color_override("font_outline_color", Color(0.02, 0.10, 0.12, 0.8))
	toast_label.modulate.a = 0.0
	toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toast_label)


func _build_edit_tip() -> void:
	edit_tip = PanelContainer.new()
	edit_tip.position = Vector2(300, 92)
	edit_tip.add_theme_stylebox_override("panel", _panel_sb(0.86))
	edit_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	edit_tip.visible = false
	root.add_child(edit_tip)
	var l := _label("河道编辑：拖动白色圆点改道 · 拖动两侧青色圆点改河宽 · 点击水面起涟漪 · 再按 E 退出", 13, Color(0.96, 0.95, 0.80))
	edit_tip.add_child(l)


func _build_selection() -> void:
	selection_root = Control.new()
	selection_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	selection_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	selection_root.visible = false
	root.add_child(selection_root)
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.05, 0.07, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	selection_root.add_child(dim)
	var p := PanelContainer.new()
	p.position = Vector2(120, 84)
	p.custom_minimum_size = Vector2(1040, 0)
	p.add_theme_stylebox_override("panel", _panel_sb(0.95))
	selection_root.add_child(p)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	p.add_child(vb)
	vb.add_child(_label("09:35 · 如何选择？8 种 2D 水面做法选型表", 24, Color(0.98, 0.95, 0.82)))
	vb.add_child(_label("按「观察距离 + 交互需求」挑做法（对应视频第 10 章）", 13, Color(0.75, 0.92, 0.92)))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 8)
	vb.add_child(grid)
	var widths := [176, 330, 76, 380]
	var heads := ["做法", "核心 / 原理", "成本", "适用场景"]
	for c in 4:
		var hl := _label(heads[c], 14, Color(0.98, 0.86, 0.52))
		hl.custom_minimum_size = Vector2(widths[c], 0)
		grid.add_child(hl)
	for ri in ModeInfo.SELECTION.size():
		var row: Array = ModeInfo.SELECTION[ri]
		for c in 4:
			var cell := _label(str(row[c]), 13, Color(0.90, 0.97, 0.95) if c != 2 else Color(0.98, 0.88, 0.58))
			cell.custom_minimum_size = Vector2(widths[c], 0)
			if c == 1 or c == 3:
				cell.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			grid.add_child(cell)
	var note := _label(ModeInfo.SELECTION_NOTE, 13, Color(0.84, 0.95, 0.90))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(980, 0)
	vb.add_child(note)
	vb.add_child(_label("按 V 或点「选型表」关闭", 12, Color(0.70, 0.86, 0.86)))


func set_expanded(on: bool) -> void:
	expanded = on
	if right_body != null:
		right_body.visible = expanded
	if right_header != null and main != null:
		_update_header(int(main.mode))


func toggle_expand() -> void:
	set_expanded(not expanded)


func set_compact(on: bool) -> void:
	compact_mode = on
	_apply_compact()


func _apply_compact() -> void:
	if title_card == null:
		return
	title_card.visible = not compact_mode and ui_visible
	compact_label.visible = compact_mode and ui_visible
	right_panel.visible = not compact_mode and ui_visible
	hint_panel.visible = not compact_mode and ui_visible
	chapter_bar.visible = ui_visible


func show_toast(text: String) -> void:
	toast_label.text = text
	_toast_t = 1.6


func set_stats(fps: float, dc: int, time_s: float, paused: bool) -> void:
	stats_label.text = "FPS %.0f · dc %d · t %.1f s · %s" % [fps, dc, time_s, "已暂停" if paused else "运行中"]


func set_levels(up_cm: float, down_cm: float, gate_closed: bool, vis: bool) -> void:
	level_panel.visible = vis and ui_visible and not compact_mode
	if not vis:
		return
	level_up_label.text = "上游水位  %+.1f cm" % up_cm
	level_dn_label.text = "下游水位  %+.1f cm" % down_cm
	level_gate_label.text = "闸门：%s（G 切换）" % ("关闭" if gate_closed else "开启")


func get_state() -> Dictionary:
	return {
		"ui_visible": ui_visible,
		"expanded": expanded,
		"compact": compact_mode,
		"mode_buttons": mode_btns.size(),
		"sliders": slider_nodes.size(),
		"toggles": toggle_btns.size(),
		"selection_visible": selection_root.visible,
		"edit_tip_visible": edit_tip.visible,
		"level_panel_visible": level_panel.visible,
		"stats_text": stats_label.text,
		"card_title": mode_card_title.text,
	}


func _process(delta: float) -> void:
	if main == null:
		return
	if _toast_t > 0.0:
		_toast_t -= delta
		toast_label.modulate.a = clampf(_toast_t / 0.5, 0.0, 1.0)
	else:
		toast_label.modulate.a = 0.0
	_refresh(false)


func _refresh(force: bool) -> void:
	if main == null:
		return
	var m: int = int(main.mode)
	if force or m != _last_mode:
		_last_mode = m
		_apply_mode_ui(m)
	if main.ui_visible != _last_ui:
		_last_ui = main.ui_visible
		ui_visible = main.ui_visible
		root.visible = main.ui_visible
		_apply_compact()
	_syncing = true
	for def in TOGGLE_DEFS:
		var key: String = str(def["key"])
		var b: Button = toggle_btns[key]
		b.set_pressed_no_signal(bool(main.toggles.get(key, false)))
	for def in SLIDER_DEFS:
		var key: String = str(def["key"])
		var v: float = float(main.params.get(key, 0.0))
		var sl: HSlider = slider_nodes[key]
		if not bool(_slider_dragging.get(key, false)):
			if absf(sl.value - v) > sl.step * 0.49:
				sl.value = v
		var lbl: Label = slider_labels[key]
		lbl.text = str(slider_fmts[key]) % v
	mi_set_pressed("pause", bool(main.time_paused))
	mi_set_pressed("tour", bool(main.auto_tour))
	mi_set_pressed("gate", bool(main.gate_closed))
	mi_set_pressed("selection", bool(main.show_selection))
	mi_set_pressed("edit", bool(main.edit_mode))
	_syncing = false
	selection_root.visible = bool(main.show_selection)
	edit_tip.visible = bool(main.edit_mode) and bool(main.ui_visible) and not compact_mode
	# 分辨率按钮文字
	if res_button.visible:
		var is_shallow: bool = m == 7
		var lbl2: String = ShallowSim.RES_LABELS[main.shallow_res_index] if is_shallow else WaveSim.RES_LABELS[main.wave_res_index]
		res_button.text = "模拟分辨率：%s（点击切换）" % lbl2


func mi_set_pressed(key: String, on: bool) -> void:
	if action_btns.has(key):
		var b: Button = action_btns[key]
		b.set_pressed_no_signal(on)


func _update_header(m: int) -> void:
	var info: Dictionary = ModeInfo.LIST[m]
	right_header.text = "%02d · %s  %s" % [m + 1, str(info["short"]), "▴" if expanded else "▾"]
	compact_label.text = "%02d · %s" % [m + 1, str(info["short"])]


func _apply_mode_ui(m: int) -> void:
	for i in mode_btns.size():
		var b: Button = mode_btns[i]
		var selected := i == m
		b.add_theme_stylebox_override("normal", _mode_sel_sb if selected else _mode_normal_sb)
		b.add_theme_color_override("font_color", Color(1.0, 0.98, 0.82) if selected else Color(0.86, 0.95, 0.93))
	var info: Dictionary = ModeInfo.LIST[m]
	mode_card_title.text = "%02d · %s" % [m + 1, str(info["short"])]
	mode_card_principle.text = str(info["principle"])
	mode_card_cost.text = "成本：" + str(info["cost"])
	mode_card_use.text = "适用：" + str(info["use"])
	_update_header(m)
	toggle_btns["grid"].visible = (m == 3)
	toggle_btns["flow_arrows"].visible = (m == 4 or m == 7)
	toggle_btns["flow_heat"].visible = (m == 4)
	res_button.visible = (m == 6 or m == 7)
	level_panel.visible = (m == 7) and bool(main.ui_visible) and not compact_mode if main else false
