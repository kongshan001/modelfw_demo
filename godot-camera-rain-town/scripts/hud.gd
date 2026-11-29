extends CanvasLayer

# 中文参数/统计面板：雨强、密度、风、6s/40s、雨区限定、全景调试、
# 雨幕/水花/热图/相机框、快进 ×6、FPS/draw calls、湿度/积水。

const DESIGN := Vector2(1280.0, 720.0)
const PANEL_W := 330
const SUBTLE := Color(0.74, 0.85, 0.88)
const WARM := Color(0.99, 0.84, 0.52)
const ACCENT := Color(0.55, 0.86, 0.92)
const DIM := Color(0.53, 0.67, 0.70)

var main: Node

var _root: Control
var _overlay_root: Control
var _panel: PanelContainer
var _caption_panel: PanelContainer
var _caption: Label
var _stats_block: VBoxContainer
var _fps_label: Label
var _count_label: Label
var _wet_label: Label
var _puddle_label: Label
var _state_label: Label
var _zone_label: Label
var _wet_bar: ProgressBar
var _puddle_bar: ProgressBar
var _sliders: Dictionary = {}
var _value_labels: Dictionary = {}
var _checks: Dictionary = {}
var _rain_button: Button
var _scope_button: Button
var _debug_button: Button
var _syncing := false
var _accum := 0.0


func _ready() -> void:
	_build_ui()
	set_process(true)


func setup(main_node: Node) -> void:
	main = main_node
	sync_from_main()


func set_ui_visible(value: bool) -> void:
	if _root != null:
		_root.visible = value


func is_ui_visible() -> bool:
	return _root.visible if _root != null else false


func set_stats_visible(value: bool) -> void:
	if _stats_block != null:
		_stats_block.visible = value


func show_caption(text: String) -> void:
	if _caption == null:
		return
	_caption.text = text
	_caption_panel.visible = text != ""


func set_caption_visible(value: bool) -> void:
	if _caption_panel != null:
		_caption_panel.visible = value and _caption.text != ""


func sync_from_main() -> void:
	if main == null:
		return
	_syncing = true
	var d: Dictionary = main.get_hud_data()
	_set_slider("intensity", d["intensity"])
	_set_slider("density", d["density"])
	_set_slider("wind", d["wind"])
	_set_slider("wet", d["wet_seconds"])
	_set_slider("dry", d["dry_seconds"])
	_set_check("veil", d["veil"])
	_set_check("effects", d["effects"])
	_set_check("heatmap", d["heatmap"])
	_set_check("frame", d["frame"])
	_set_check("fast", d["fast"])
	_rain_button.text = "停雨 (R)" if d["rain_on"] else "下雨 (R)"
	_scope_button.text = "雨区：相机限定 (G)" if d["scope"] == "相机限定" else "雨区：全局对比 (G)"
	_debug_button.text = "退出全景 (B)" if d["debug"] else "全景调试 (B)"
	_syncing = false
	_refresh_stats()


func _process(delta: float) -> void:
	_accum += delta
	if _accum < 0.20:
		return
	_accum = 0.0
	_refresh_stats()


func _refresh_stats() -> void:
	if main == null or _fps_label == null:
		return
	var d: Dictionary = main.get_hud_data()
	_fps_label.text = "FPS %d     DRAW %d" % [d["fps"], d["draw_calls"]]
	_count_label.text = "雨丝 %d    水花/涟漪 %d" % [d["drops"], d["splashes"]]
	_wet_label.text = "雨区湿度 %d%%" % int(round(float(d["wet"]) * 100.0))
	_puddle_label.text = "积水覆盖 %d%%" % int(round(float(d["puddle"]) * 100.0))
	_wet_bar.value = float(d["wet"]) * 100.0
	_puddle_bar.value = float(d["puddle"]) * 100.0
	var state: String = d["state"]
	_state_label.text = "模式 %s · %s" % [d["scope"], state]
	_zone_label.text = "雨区 %d×%d px · 相机框 %s" % [
		int(d["zone"].x), int(d["zone"].y), "开" if d["frame"] else "关"]
	if not _root.visible:
		return


# ── 构建 ────────────────────────────────────────────────────────────────
func _build_ui() -> void:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["PingFang SC", "Hiragino Sans GB", "STHeiti",
			"Noto Sans CJK SC", "Source Han Sans SC", "Sans-Serif"])
	font.allow_system_fallback = true
	var theme := Theme.new()
	theme.default_font = font
	theme.default_font_size = 12
	theme.set_color("font_color", "Label", SUBTLE)
	theme.set_color("font_color", "CheckBox", SUBTLE)
	theme.set_color("font_color", "Button", Color(0.91, 0.95, 0.93))

	_root = Control.new()
	_root.name = "HUDRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = theme
	add_child(_root)

	# 字幕层独立于参数面板：隐藏 UI 时仍可显示截图/视频字幕。
	_overlay_root = Control.new()
	_overlay_root.name = "CaptionRoot"
	_overlay_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_root.theme = theme
	add_child(_overlay_root)

	_panel = PanelContainer.new()
	_panel.position = Vector2(18, 18)
	_panel.custom_minimum_size = Vector2(PANEL_W, 0)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.030, 0.058, 0.070, 0.93)
	style.border_color = Color(0.58, 0.52, 0.30, 0.85)
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	_panel.add_theme_stylebox_override("panel", style)
	_root.add_child(_panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 5)
	_panel.add_child(col)

	var title_row := HBoxContainer.new()
	col.add_child(title_row)
	var title := Label.new()
	title.text = "镜中雨"
	title.add_theme_font_size_override("font_size", 23)
	title.add_theme_color_override("font_color", WARM)
	title_row.add_child(title)
	var tag := Label.new()
	tag.text = "CAMERA RAIN TOWN"
	tag.add_theme_font_size_override("font_size", 9)
	tag.add_theme_color_override("font_color", DIM)
	tag.size_flags_vertical = Control.SIZE_SHRINK_END
	title_row.add_child(tag)

	var sub := Label.new()
	sub.text = "雨只下在镜头里 · 6s 淋湿 / 40s 晾干"
	sub.add_theme_font_size_override("font_size", 10)
	sub.add_theme_color_override("font_color", Color(0.82, 0.88, 0.84))
	col.add_child(sub)

	# 统计块
	var stats := PanelContainer.new()
	stats.add_theme_stylebox_override("panel", _flat_style(Color(0.016, 0.035, 0.042, 0.78),
			Color(0.22, 0.36, 0.38, 0.8), 1, 3, 8, 6))
	col.add_child(stats)
	_stats_block = VBoxContainer.new()
	_stats_block.add_theme_constant_override("separation", 2)
	stats.add_child(_stats_block)
	_fps_label = _mk_label("FPS --   DRAW --", 12, ACCENT)
	_count_label = _mk_label("雨丝 --  水花 --", 11, SUBTLE)
	_stats_block.add_child(_fps_label)
	_stats_block.add_child(_count_label)
	var bars := HBoxContainer.new()
	bars.add_theme_constant_override("separation", 8)
	_stats_block.add_child(bars)
	var wet_col := VBoxContainer.new()
	wet_col.add_theme_constant_override("separation", 1)
	wet_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wet_label = _mk_label("雨区湿度 --", 10, SUBTLE)
	_wet_bar = _mk_bar(Color(0.34, 0.68, 0.92, 0.95))
	wet_col.add_child(_wet_label)
	wet_col.add_child(_wet_bar)
	bars.add_child(wet_col)
	var pud_col := VBoxContainer.new()
	pud_col.add_theme_constant_override("separation", 1)
	pud_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_puddle_label = _mk_label("积水覆盖 --", 10, SUBTLE)
	_puddle_bar = _mk_bar(Color(0.30, 0.82, 0.78, 0.95))
	pud_col.add_child(_puddle_label)
	pud_col.add_child(_puddle_bar)
	bars.add_child(pud_col)
	_state_label = _mk_label("模式 --", 10, Color(0.87, 0.82, 0.65))
	_zone_label = _mk_label("雨区 --", 10, DIM)
	_stats_block.add_child(_state_label)
	_stats_block.add_child(_zone_label)

	col.add_child(_separator())

	# 按钮行 1
	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 6)
	col.add_child(row1)
	_rain_button = _mk_button("停雨 (R)", row1, true)
	_rain_button.pressed.connect(func() -> void:
		main.toggle_rain()
		sync_from_main())
	var reset_button := _mk_button("重置 (T)", row1, false)
	reset_button.pressed.connect(func() -> void:
		main.reset_demo()
		sync_from_main())

	# 按钮行 2
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 6)
	col.add_child(row2)
	_scope_button = _mk_button("雨区：相机限定 (G)", row2, true)
	_scope_button.pressed.connect(func() -> void:
		main.toggle_rain_scope()
		sync_from_main())
	_debug_button = _mk_button("全景调试 (B)", row2, false)
	_debug_button.pressed.connect(func() -> void:
		main.toggle_debug()
		sync_from_main())

	col.add_child(_separator())
	_add_slider(col, "intensity", "强度", 0.0, 1.2, 0.05, "%.2f")
	_add_slider(col, "density", "密度", 120.0, 900.0, 20.0, "%d")
	_add_slider(col, "wind", "风力", -1.0, 1.0, 0.05, "%+.2f")
	_add_slider(col, "wet", "淋湿", 2.0, 20.0, 0.5, "%.1fs")
	_add_slider(col, "dry", "晾干", 5.0, 120.0, 1.0, "%.0fs")

	var checks1 := HBoxContainer.new()
	checks1.add_theme_constant_override("separation", 10)
	col.add_child(checks1)
	_add_check(checks1, "veil", "雨幕 V")
	_add_check(checks1, "effects", "水花 F")
	_add_check(checks1, "heatmap", "热图 H")
	var checks2 := HBoxContainer.new()
	checks2.add_theme_constant_override("separation", 10)
	col.add_child(checks2)
	_add_check(checks2, "frame", "相机框")
	_add_check(checks2, "fast", "快进 ×6 K")

	var tip := Label.new()
	tip.text = "WASD/拖拽 平移 · 滚轮 缩放 · G 相机/全局雨\n全景里 WASD 移动镜头框 · F1 隐藏 UI"
	tip.add_theme_font_size_override("font_size", 11)
	tip.add_theme_color_override("font_color", Color(0.66, 0.78, 0.80, 0.92))
	col.add_child(tip)

	# 字幕（截图/视频用；隐藏 UI 时仍保留）
	_caption_panel = PanelContainer.new()
	_caption_panel.position = Vector2(320, 640)
	_caption_panel.custom_minimum_size = Vector2(640, 34)
	_caption_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption_panel.add_theme_stylebox_override("panel", _flat_style(
			Color(0.02, 0.035, 0.045, 0.86), Color(0.56, 0.50, 0.28, 0.9), 1, 3, 10, 5))
	_caption_panel.visible = false
	_overlay_root.add_child(_caption_panel)
	_caption = Label.new()
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.add_theme_font_size_override("font_size", 16)
	_caption.add_theme_color_override("font_color", Color(0.96, 0.93, 0.78))
	_caption_panel.add_child(_caption)


func _mk_label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _mk_button(text: String, parent: HBoxContainer, expand: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 11)
	b.add_theme_stylebox_override("normal", _flat_style(Color(0.055, 0.10, 0.115, 0.95),
			Color(0.30, 0.52, 0.52, 0.9), 1, 3, 7, 4))
	b.add_theme_stylebox_override("hover", _flat_style(Color(0.08, 0.15, 0.16, 0.98),
			Color(0.48, 0.72, 0.66, 0.95), 1, 3, 7, 4))
	b.add_theme_stylebox_override("pressed", _flat_style(Color(0.035, 0.07, 0.08, 1.0),
			Color(0.70, 0.60, 0.33, 0.95), 1, 3, 7, 4))
	if expand:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(b)
	return b


func _mk_bar(fill_color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value = 100.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 7)
	bar.add_theme_stylebox_override("background", _flat_style(
			Color(0.02, 0.05, 0.06, 0.9), Color(0.18, 0.30, 0.32, 0.8), 1, 2, 0, 0))
	bar.add_theme_stylebox_override("fill", _flat_style(fill_color,
			fill_color, 0, 2, 0, 0))
	return bar


func _add_slider(col: VBoxContainer, key: String, label: String,
		lo: float, hi: float, step: float, fmt: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	col.add_child(row)
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(40, 0)
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", SUBTLE)
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.custom_minimum_size = Vector2(0, 16)
	row.add_child(s)
	var v := Label.new()
	v.text = "--"
	v.custom_minimum_size = Vector2(46, 0)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_theme_font_size_override("font_size", 11)
	v.add_theme_color_override("font_color", ACCENT)
	row.add_child(v)
	_sliders[key] = s
	_value_labels[key] = {"label": v, "fmt": fmt}
	s.value_changed.connect(func(value: float) -> void:
		v.text = fmt % (int(value) if fmt == "%d" else value)
		if not _syncing and main != null:
			main.set_param(key, value))


func _add_check(parent: HBoxContainer, key: String, text: String) -> void:
	var c := CheckBox.new()
	c.text = text
	c.add_theme_font_size_override("font_size", 10)
	c.add_theme_color_override("font_color", SUBTLE)
	c.add_theme_color_override("font_pressed_color", ACCENT)
	c.add_theme_color_override("font_hover_color", WARM)
	parent.add_child(c)
	_checks[key] = c
	c.toggled.connect(func(value: bool) -> void:
		if not _syncing and main != null:
			main.set_toggle(key, value))


func _set_slider(key: String, value: float) -> void:
	var s: HSlider = _sliders.get(key)
	if s == null:
		return
	s.set_value_no_signal(value)
	var info: Dictionary = _value_labels[key]
	info["label"].text = info["fmt"] % (int(value) if info["fmt"] == "%d" else value)


func _set_check(key: String, value: bool) -> void:
	var c: CheckBox = _checks.get(key)
	if c != null:
		c.set_pressed_no_signal(value)


func _separator() -> HSeparator:
	var sep := HSeparator.new()
	sep.add_theme_constant_override("separation", 4)
	sep.add_theme_stylebox_override("separator", _flat_style(
			Color(0, 0, 0, 0), Color(0.22, 0.36, 0.36, 0.7), 1, 0, 0, 0))
	return sep


func _flat_style(bg: Color, border: Color, bw: int, radius: int,
		pad_h: int, pad_v: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad_h
	s.content_margin_right = pad_h
	s.content_margin_top = pad_v
	s.content_margin_bottom = pad_v
	return s
