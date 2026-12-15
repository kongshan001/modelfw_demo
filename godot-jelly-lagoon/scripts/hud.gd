class_name JellyHud
extends CanvasLayer
# 中文 HUD：标题 / 方块笔记（4 层色卡 + 计数）/ 水上飞机日程 / 控制面板（开关、机位、时间、滑条）/ 分层图例 / 统计 / 提示。

signal toggle_requested(key: String)
signal action_requested(name: String)
signal slider_changed(key: String, value: float)

const TOGGLE_DEFS := [
	{"key": "jelly", "label": "果冻晃动", "hint": "J"},
	{"key": "waves", "label": "波浪", "hint": "W"},
	{"key": "plane", "label": "水上飞机", "hint": "P"},
	{"key": "cut_view", "label": "切面分层", "hint": "C"},
	{"key": "auto_tour", "label": "自动巡演", "hint": "T"},
]
const SLIDER_DEFS := [
	{"key": "jelly_wobble", "label": "果冻弹性", "min": 0.0, "max": 2.0, "step": 0.05, "default": 1.0},
	{"key": "wave_height", "label": "波浪高度", "min": 0.0, "max": 2.0, "step": 0.05, "default": 1.0},
	{"key": "jelly_opacity", "label": "果冻通透", "min": 0.40, "max": 1.0, "step": 0.01, "default": 0.88},
	{"key": "gloss", "label": "果冻高光", "min": 0.0, "max": 2.0, "step": 0.05, "default": 1.0},
]
const CAMERA_DEFS := [
	["overview", "全景", "1"], ["cut", "切面", "2"], ["island", "沙岛", "3"], ["villas", "别墅", "4"],
	["reef", "珊瑚", "5"], ["plane", "飞机", "6"], ["jelly", "果冻", "7"],
]
const TIME_DEFS := [["白天", "day"], ["黄昏", "sunset"], ["夜晚", "night"]]
const PLANE_ROWS := [
	["00:03", "滑行起飞", "TAKEOFF"],
	["00:09", "绕场巡航", "CRUISE"],
	["00:25", "降落进场", "LANDING"],
	["00:31", "降落停泊", "DOCKED"],
]

var root: Control
var params_panel: Control
var schedule_panel: Control
var notes_panel: Control
var strata_panel: Control
var stats_label: Label
var plane_phase_label: Label
var plane_next_label: Label
var plane_rows: Array[Label] = []
var plane_bar_fill: ColorRect
var plane_bar_track: ColorRect
var toast: Label
var toast_anim := 0.0
var toggle_controls: Dictionary = {}
var slider_controls: Dictionary = {}
var camera_buttons: Dictionary = {}
var time_buttons: Array[Button] = []
var ui_visible := true
var strata_visible := false
var params_visible := true
var _time_of_day := 0

func build() -> void:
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
	theme.default_font_size = 12
	root.theme = theme

	_build_title()
	_build_schedule()
	_build_notes()
	_build_controls()
	_build_strata()
	_build_hint()
	_build_toast()

func _panel_style(alpha: float = 0.82) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.025, 0.10, 0.12, alpha)
	s.border_color = Color(0.50, 0.86, 0.82, 0.42)
	s.set_border_width_all(1)
	s.set_corner_radius_all(8)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 9
	s.content_margin_bottom = 9
	return s

func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

func _build_title() -> void:
	var box := VBoxContainer.new()
	box.name = "TitleBox"
	box.position = Vector2(18, 14)
	box.add_theme_constant_override("separation", 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(box)
	var t := _label("果冻泻湖岛", 34, Color(0.98, 0.95, 0.86))
	t.add_theme_constant_override("outline_size", 6)
	t.add_theme_color_override("font_outline_color", Color(0.02, 0.16, 0.18, 0.55))
	box.add_child(t)
	var sub := _label("Atoll Jelly · 果冻切块微缩场景", 13, Color(0.86, 0.96, 0.94))
	sub.add_theme_constant_override("outline_size", 4)
	sub.add_theme_color_override("font_outline_color", Color(0.02, 0.16, 0.18, 0.5))
	box.add_child(sub)
	var sub2 := _label("5.2 × 5.2 × 1.3 · Godot 4.6 · 原创程序化复刻", 11, Color(0.70, 0.86, 0.86))
	sub2.add_theme_constant_override("outline_size", 4)
	sub2.add_theme_color_override("font_outline_color", Color(0.02, 0.16, 0.18, 0.5))
	box.add_child(sub2)

func _build_schedule() -> void:
	var p := PanelContainer.new()
	p.name = "SchedulePanel"
	p.position = Vector2(958, 14)
	p.custom_minimum_size = Vector2(306, 0)
	p.add_theme_stylebox_override("panel", _panel_style(0.86))
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(p)
	schedule_panel = p
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	p.add_child(v)
	var head := HBoxContainer.new()
	head.add_child(_label("水上飞机日程", 14, Color(0.96, 0.92, 0.78)))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	head.add_child(_label("SEAPLANE SCHEDULE", 9, Color(0.55, 0.76, 0.76)))
	v.add_child(head)
	var hline := HSeparator.new()
	v.add_child(hline)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	plane_phase_label = _label("停泊", 22, Color(0.62, 1.0, 0.92))
	row.add_child(plane_phase_label)
	var sp2 := Control.new()
	sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sp2)
	plane_next_label = _label("下次起飞 00:03", 11, Color(0.78, 0.90, 0.88))
	plane_next_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(plane_next_label)
	v.add_child(row)
	# 进度条
	plane_bar_track = ColorRect.new()
	plane_bar_track.color = Color(0.14, 0.30, 0.32, 0.9)
	plane_bar_track.custom_minimum_size = Vector2(0, 4)
	v.add_child(plane_bar_track)
	plane_bar_fill = ColorRect.new()
	plane_bar_fill.color = Color(0.55, 0.98, 0.90)
	plane_bar_fill.position = Vector2.ZERO
	plane_bar_fill.size = Vector2(0, 4)
	plane_bar_track.add_child(plane_bar_fill)
	for r in PLANE_ROWS:
		var l := _label("%s  %s  %s" % [r[0], r[1], r[2]], 11, Color(0.66, 0.80, 0.80))
		v.add_child(l)
		plane_rows.append(l)
	var hline2 := HSeparator.new()
	v.add_child(hline2)
	stats_label = _label("FPS -- · DC -- · 三角面 --", 11, Color(0.70, 0.88, 0.86))
	v.add_child(stats_label)

func _build_notes() -> void:
	var p := PanelContainer.new()
	p.name = "NotesPanel"
	p.position = Vector2(16, 548)
	p.custom_minimum_size = Vector2(430, 0)
	p.add_theme_stylebox_override("panel", _panel_style(0.82))
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(p)
	notes_panel = p
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	p.add_child(v)
	var head := HBoxContainer.new()
	head.add_child(_label("方块笔记 · CUT-CUBE NOTES", 13, Color(0.96, 0.92, 0.78)))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	head.add_child(_label("5.2 × 5.2 × 1.3", 11, Color(0.66, 0.86, 0.84)))
	v.add_child(head)
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 10)
	v.add_child(chips)
	for def in TerrainField.STRATA:
		var c := VBoxContainer.new()
		c.add_theme_constant_override("separation", 1)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bar := ColorRect.new()
		bar.color = Pal.srgb(int(def["color"]))
		bar.custom_minimum_size = Vector2(0, 8)
		c.add_child(bar)
		c.add_child(_label(str(def["name"]).replace("层", ""), 12, Color(0.92, 0.95, 0.92)))
		var note := _label(str(def["note"]), 9, Color(0.58, 0.74, 0.74))
		note.clip_text = true
		c.add_child(note)
		chips.add_child(c)
	v.add_child(_label("8 珊瑚礁 · 8 棕榈 · 5+1 别墅 · 1 蓝洞 · 46 条鱼", 11, Color(0.82, 0.92, 0.88)))
	v.add_child(_label("白沙泻湖深 0.30，向前角蓝洞倾斜；切面 4 层糖果分层（沙 / 贝壳 / 焦糖 / 巧克力）。", 10, Color(0.64, 0.80, 0.80)))

func _build_controls() -> void:
	var p := PanelContainer.new()
	p.name = "ControlPanel"
	p.position = Vector2(958, 200)
	p.custom_minimum_size = Vector2(306, 0)
	p.add_theme_stylebox_override("panel", _panel_style(0.84))
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(p)
	params_panel = p
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	var head := HBoxContainer.new()
	head.add_child(_label("控制面板", 14, Color(0.96, 0.92, 0.78)))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	head.add_child(_label("U 收起 · H 隐藏界面", 9, Color(0.55, 0.74, 0.74)))
	v.add_child(head)
	v.add_child(HSeparator.new())
	# 机位
	v.add_child(_label("机位（1–7）", 11, Color(0.70, 0.86, 0.84)))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	v.add_child(grid)
	for cd in CAMERA_DEFS:
		var b := Button.new()
		b.text = "%s %s" % [cd[1], cd[2]]
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 11)
		b.pressed.connect(_on_camera_pressed.bind(str(cd[0])))
		grid.add_child(b)
		camera_buttons[str(cd[0])] = b
	# 开关
	v.add_child(_label("开关", 11, Color(0.70, 0.86, 0.84)))
	for td in TOGGLE_DEFS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var l := _label(str(td["label"]), 12, Color(0.90, 0.94, 0.92))
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		row.add_child(_label("[%s]" % td["hint"], 10, Color(0.55, 0.74, 0.74)))
		var cb := CheckButton.new()
		cb.button_pressed = true
		cb.focus_mode = Control.FOCUS_NONE
		cb.toggled.connect(_on_toggle_toggled.bind(str(td["key"])))
		row.add_child(cb)
		v.add_child(row)
		toggle_controls[str(td["key"])] = cb
	# 时间
	v.add_child(_label("时间 / 光照（L 切换）", 11, Color(0.70, 0.86, 0.84)))
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 4)
	v.add_child(trow)
	for i in TIME_DEFS.size():
		var b := Button.new()
		b.text = str(TIME_DEFS[i][0])
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 11)
		b.pressed.connect(_on_time_pressed.bind(i))
		trow.add_child(b)
		time_buttons.append(b)
	time_buttons[0].button_pressed = true
	# 滑条
	v.add_child(_label("参数", 11, Color(0.70, 0.86, 0.84)))
	for sd in SLIDER_DEFS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var l := _label(str(sd["label"]), 12, Color(0.90, 0.94, 0.92))
		l.custom_minimum_size = Vector2(76, 0)
		row.add_child(l)
		var hs := HSlider.new()
		hs.min_value = float(sd["min"])
		hs.max_value = float(sd["max"])
		hs.step = float(sd["step"])
		hs.value = float(sd["default"])
		hs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hs.focus_mode = Control.FOCUS_NONE
		hs.value_changed.connect(_on_slider_changed.bind(str(sd["key"])))
		row.add_child(hs)
		var val := _label("%.2f" % float(sd["default"]), 11, Color(0.72, 0.90, 0.86))
		val.custom_minimum_size = Vector2(34, 0)
		row.add_child(val)
		v.add_child(row)
		slider_controls[str(sd["key"])] = {"slider": hs, "value": val}
	# 重置
	var brow := HBoxContainer.new()
	v.add_child(brow)
	var rb := Button.new()
	rb.text = "重置默认（R）"
	rb.focus_mode = Control.FOCUS_NONE
	rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rb.pressed.connect(func(): action_requested.emit("reset"))
	brow.add_child(rb)

func _build_strata() -> void:
	var p := PanelContainer.new()
	p.name = "StrataPanel"
	p.position = Vector2(16, 150)
	p.custom_minimum_size = Vector2(320, 0)
	p.add_theme_stylebox_override("panel", _panel_style(0.84))
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.visible = false
	root.add_child(p)
	strata_panel = p
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	v.add_child(_label("切面分层 · 自上而下", 14, Color(0.96, 0.92, 0.78)))
	v.add_child(_label("方块切面展示糖果色分层（沙 / 贝壳层 / 焦糖 / 巧克力）", 10, Color(0.64, 0.80, 0.80)))
	v.add_child(HSeparator.new())
	for def in TerrainField.STRATA:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var sw := ColorRect.new()
		sw.color = Pal.srgb(int(def["color"]))
		sw.custom_minimum_size = Vector2(26, 20)
		row.add_child(sw)
		var vv := VBoxContainer.new()
		vv.add_theme_constant_override("separation", 0)
		vv.add_child(_label("%s   y %.2f–%.2f" % [def["name"], float(def["bottom"]), float(def["top"])], 12, Color(0.92, 0.95, 0.92)))
		vv.add_child(_label(str(def["note"]), 10, Color(0.62, 0.78, 0.78)))
		row.add_child(vv)
		v.add_child(row)
	v.add_child(HSeparator.new())
	v.add_child(_label("上层青绿水层 y 1.00–1.30（果冻切面亮边）", 10, Color(0.68, 0.90, 0.88)))

func _build_hint() -> void:
	var l := _label("左键拖拽旋转 · 滚轮缩放 · 右键平移 · 点击水面晃果冻 · H 隐藏界面", 11, Color(0.80, 0.92, 0.90))
	l.add_theme_constant_override("outline_size", 4)
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.14, 0.16, 0.65))
	l.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	l.position = Vector2(-290, -30)
	l.size = Vector2(580, 20)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(l)

func _build_toast() -> void:
	toast = _label("", 16, Color(0.98, 0.96, 0.82))
	toast.add_theme_constant_override("outline_size", 6)
	toast.add_theme_color_override("font_outline_color", Color(0.02, 0.14, 0.16, 0.75))
	toast.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	toast.position = Vector2(-200, -84)
	toast.size = Vector2(400, 26)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.modulate.a = 0.0
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toast)

func _on_toggle_toggled(on: bool, key: String) -> void:
	toggle_requested.emit(key, on)

func _on_slider_changed(v: float, key: String) -> void:
	var row: Dictionary = slider_controls[key]
	(row["value"] as Label).text = "%.2f" % v
	slider_changed.emit(key, v)

func _on_camera_pressed(name: String) -> void:
	action_requested.emit("camera:" + name)

func _on_time_pressed(idx: int) -> void:
	action_requested.emit("time:%d" % idx)

func _process(delta: float) -> void:
	if toast_anim > 0.0:
		toast_anim -= delta
		toast.modulate.a = clampf(toast_anim / 0.35, 0.0, 1.0)

func show_toast(text: String) -> void:
	toast.text = text
	toast_anim = 1.5
	toast.modulate.a = 1.0

func toggle_ui() -> void:
	ui_visible = not ui_visible
	visible = ui_visible

func set_toggle(key: String, on: bool) -> void:
	if toggle_controls.has(key):
		(toggle_controls[key] as CheckButton).set_pressed_no_signal(on)

func set_slider_value(key: String, v: float) -> void:
	if slider_controls.has(key):
		var row: Dictionary = slider_controls[key]
		(row["slider"] as HSlider).set_value_no_signal(v)
		(row["value"] as Label).text = "%.2f" % v

func set_camera_active(name: String) -> void:
	for k in camera_buttons.keys():
		(camera_buttons[k] as Button).set_pressed_no_signal(k == name)

func set_time_active(idx: int) -> void:
	for i in time_buttons.size():
		time_buttons[i].set_pressed_no_signal(i == idx)
	_time_of_day = idx

func set_strata_visible(v: bool) -> void:
	strata_visible = v
	strata_panel.visible = v

func set_params_visible(v: bool) -> void:
	params_visible = v
	params_panel.visible = v
	schedule_panel.visible = v
	notes_panel.visible = v

func set_stats(fps: float, dc: int, tris: int) -> void:
	stats_label.text = "FPS %.0f · DC %d · 三角面 %s" % [fps, dc, _fmt_k(tris)]

func _fmt_k(v: int) -> String:
	if v >= 1000:
		return "%.1fk" % (float(v) / 1000.0)
	return str(v)

func set_plane_info(info: Dictionary) -> void:
	var phase: String = str(info.get("phase", ""))
	plane_phase_label.text = phase
	var running: bool = bool(info.get("running", true))
	var next: float = float(info.get("next_departure", 0.0))
	if not running:
		plane_next_label.text = "日程暂停"
	elif phase == "绕场巡航" or phase == "滑行起飞" or phase == "降落进场":
		plane_next_label.text = "飞行中 · %.0f s" % float(info.get("schedule_time", 0.0))
	elif next > 0.0:
		plane_next_label.text = "下次起飞 00:%02d" % int(ceil(next))
	else:
		plane_next_label.text = "已降落"
	var tt: float = float(info.get("schedule_time", 0.0))
	var cyc: float = maxf(float(info.get("cycle", 34.0)), 1.0)
	var frac := clampf(tt / cyc, 0.0, 1.0)
	plane_bar_track.custom_minimum_size = Vector2(280, 4)
	plane_bar_fill.size = Vector2(280.0 * frac, 4.0)
	var active := -1
	match phase:
		"滑行起飞": active = 0
		"绕场巡航": active = 1
		"降落进场": active = 2
		"停泊", "已降落", "日程暂停": active = 3
	for i in plane_rows.size():
		if i == active:
			plane_rows[i].add_theme_color_override("font_color", Color(0.62, 1.0, 0.92))
		else:
			plane_rows[i].add_theme_color_override("font_color", Color(0.58, 0.74, 0.74))

func get_state() -> Dictionary:
	return {
		"ui_visible": visible,
		"strata_visible": strata_visible,
		"params_visible": params_visible,
		"toggle_count": toggle_controls.size(),
		"slider_count": slider_controls.size(),
		"camera_button_count": camera_buttons.size(),
		"time_button_count": time_buttons.size(),
		"plane_rows": plane_rows.size(),
		"toast_text": toast.text,
		"stats_text": stats_label.text,
		"plane_phase_text": plane_phase_label.text,
		"title_has_cn": schedule_panel != null,
	}
