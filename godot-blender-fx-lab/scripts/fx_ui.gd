extends CanvasLayer

signal param_changed(key: String, value: float)
signal action(name: String)

const PARAMS := [
	{"key": "hue", "label": "冷暖色调", "min": 0.0, "max": 1.0, "value": 0.0, "step": 0.01},
	{"key": "brightness", "label": "亮度", "min": 0.4, "max": 2.0, "value": 1.0, "step": 0.01},
	{"key": "trail", "label": "拖尾长度", "min": 0.15, "max": 0.6, "value": 0.30, "step": 0.01},
	{"key": "uv", "label": "UV 速度", "min": 0.0, "max": 3.0, "value": 1.0, "step": 0.01},
	{"key": "particles", "label": "粒子数量", "min": 0.0, "max": 160.0, "value": 70.0, "step": 1.0},
	{"key": "opacity", "label": "透明度", "min": 0.15, "max": 1.0, "value": 0.92, "step": 0.01},
	{"key": "dissolve", "label": "溶解", "min": 0.0, "max": 1.0, "value": 0.0, "step": 0.01},
]

var root: Control
var panel: PanelContainer
var source_label: Label
var compare_label: Label
var perf_label: Label
var sliders: Dictionary = {}
var value_labels: Dictionary = {}
var _gold := Color("#f2d29a")
var _muted := Color(0.62, 0.72, 0.80, 1.0)


func _ready() -> void:
	layer = 10
	_build()


func _build() -> void:
	root = Control.new()
	root.name = "UIRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var font := SystemFont.new()
	font.font_names = PackedStringArray(["PingFang SC", "Hiragino Sans GB",
		"Heiti SC", "Noto Sans CJK SC", "Arial Unicode MS"])
	var theme := Theme.new()
	theme.default_font = font
	theme.default_font_size = 14
	root.theme = theme

	_build_title()
	_build_panel()
	_build_hint()


func _panel_style(color: Color, border: Color, radius: int, margin: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(margin)
	return sb


func _build_title() -> void:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel",
		_panel_style(Color(0.025, 0.045, 0.075, 0.82), Color(0.35, 0.55, 0.70, 0.45), 12, 16))
	box.position = Vector2(18, 16)
	box.custom_minimum_size = Vector2(430, 0)
	root.add_child(box)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	box.add_child(vb)
	var title := Label.new()
	title.text = "Blender × Godot 特效实验室"
	title.add_theme_font_size_override("font_size", 23)
	title.add_theme_color_override("font_color", _gold)
	vb.add_child(title)
	var sub := Label.new()
	sub.text = "鲤鱼 · 飘带 · 刀光 / 法阵   |   原创 FX 网格 → GLB → GL Compatibility"
	sub.add_theme_font_size_override("font_size", 12)
	sub.add_theme_color_override("font_color", _muted)
	vb.add_child(sub)


func _build_panel() -> void:
	panel = PanelContainer.new()
	panel.name = "ParamPanel"
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.offset_left = -382
	panel.offset_right = -16
	panel.offset_top = 16
	panel.offset_bottom = 704
	panel.add_theme_stylebox_override("panel",
		_panel_style(Color(0.026, 0.045, 0.072, 0.90), Color(0.42, 0.62, 0.76, 0.42), 14, 16))
	root.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 7)
	panel.add_child(vb)

	var heading := Label.new()
	heading.text = "参数台"
	heading.add_theme_font_size_override("font_size", 17)
	heading.add_theme_color_override("font_color", _gold)
	vb.add_child(heading)

	source_label = Label.new()
	source_label.text = "模型来源：Blender 网格"
	source_label.add_theme_font_size_override("font_size", 13)
	source_label.add_theme_color_override("font_color", Color(0.55, 0.92, 0.85))
	vb.add_child(source_label)

	var source_btn := _button("切换 Blender / 程序化网格  (B)")
	source_btn.pressed.connect(func() -> void: action.emit("source"))
	vb.add_child(source_btn)

	vb.add_child(HSeparator.new())
	for def in PARAMS:
		_add_param_row(vb, def)
	vb.add_child(HSeparator.new())

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	vb.add_child(grid)
	var actions := [
		["刀光  (Q)", "slash"],
		["法阵  (E)", "ring"],
		["相机  (P)", "camera"],
		["自动演示  (A)", "auto"],
		["重置参数  (R)", "reset"],
		["隐藏 UI  (H)", "hide_ui"],
	]
	for entry in actions:
		var b := _button(entry[0])
		var key: String = entry[1]
		b.pressed.connect(func() -> void: action.emit(key))
		grid.add_child(b)

	vb.add_child(HSeparator.new())
	compare_label = Label.new()
	compare_label.text = "Blender: 12 尾 / 12 dc    程序化: 12 尾 / 3 dc"
	compare_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	compare_label.add_theme_font_size_override("font_size", 12)
	compare_label.add_theme_color_override("font_color", _muted)
	vb.add_child(compare_label)

	perf_label = Label.new()
	perf_label.text = "FPS --   DC --"
	perf_label.add_theme_font_size_override("font_size", 12)
	perf_label.add_theme_color_override("font_color", Color(0.7, 0.82, 0.9))
	vb.add_child(perf_label)


func _build_hint() -> void:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel",
		_panel_style(Color(0.02, 0.035, 0.055, 0.72), Color(0.30, 0.45, 0.55, 0.35), 10, 10))
	box.anchor_top = 1.0
	box.anchor_bottom = 1.0
	box.offset_left = 18
	box.offset_top = -48
	box.offset_right = 800
	box.offset_bottom = -16
	root.add_child(box)
	var label := Label.new()
	label.text = "左键 刀光 · 右键 法阵 · B 模型来源 · P 相机 · A 自动演示 · H 隐藏 UI"
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", Color(0.68, 0.80, 0.86))
	box.add_child(label)


func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 30)
	b.add_theme_font_size_override("font_size", 12)
	b.add_theme_color_override("font_color", Color(0.86, 0.92, 0.96))
	var normal := _panel_style(Color(0.055, 0.090, 0.125, 0.95), Color(0.30, 0.48, 0.60, 0.55), 7, 6)
	var hover := _panel_style(Color(0.085, 0.140, 0.185, 0.98), Color(0.55, 0.80, 0.88, 0.75), 7, 6)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	return b


func _add_param_row(parent: VBoxContainer, def: Dictionary) -> void:
	var key: String = def["key"]
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 1)
	parent.add_child(row)
	var head := HBoxContainer.new()
	row.add_child(head)
	var label := Label.new()
	label.text = def["label"]
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", Color(0.78, 0.86, 0.92))
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(label)
	var value_label := Label.new()
	value_label.add_theme_font_size_override("font_size", 12)
	value_label.add_theme_color_override("font_color", _gold)
	value_label.text = _format_value(float(def["value"]), float(def["step"]))
	head.add_child(value_label)
	value_labels[key] = value_label
	var slider := HSlider.new()
	slider.min_value = float(def["min"])
	slider.max_value = float(def["max"])
	slider.step = float(def["step"])
	slider.value = float(def["value"])
	slider.custom_minimum_size = Vector2(0, 16)
	slider.focus_mode = Control.FOCUS_NONE
	slider.value_changed.connect(_on_slider_changed.bind(key))
	row.add_child(slider)
	sliders[key] = slider


func _format_value(value: float, step: float) -> String:
	if step >= 1.0:
		return "%d" % int(round(value))
	return "%.2f" % value


func _on_slider_changed(value: float, key: String) -> void:
	var def: Dictionary = {}
	for d in PARAMS:
		if d["key"] == key:
			def = d
			break
	var label: Label = value_labels[key]
	if def.is_empty():
		label.text = "%.2f" % value
	else:
		label.text = _format_value(value, float(def["step"]))
	param_changed.emit(key, value)


func set_source_text(mode: int) -> void:
	if source_label == null:
		return
	if mode == 0:
		source_label.text = "模型来源：Blender 网格"
		source_label.add_theme_color_override("font_color", Color(0.55, 0.92, 0.85))
	else:
		source_label.text = "模型来源：纯程序化网格"
		source_label.add_theme_color_override("font_color", Color(1.0, 0.80, 0.52))


func set_compare_text(text: String) -> void:
	if compare_label:
		compare_label.text = text


func set_perf_text(text: String) -> void:
	if perf_label:
		perf_label.text = text


func set_param_value(key: String, value: float) -> void:
	var slider: HSlider = sliders.get(key)
	if slider:
		slider.set_value_no_signal(value)
	var def: Dictionary = {}
	for d in PARAMS:
		if d["key"] == key:
			def = d
			break
	if value_labels.has(key) and not def.is_empty():
		(value_labels[key] as Label).text = _format_value(value, float(def["step"]))


func get_slider_count() -> int:
	return sliders.size()


func set_ui_visible(value: bool) -> void:
	if root:
		root.visible = value
