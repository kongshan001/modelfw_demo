extends CanvasLayer

# 全分辨率 HUD（内部世界 640×360 → 整数 2× 放大；HUD 不经过低分辨率视口）。
# 只负责参数台/状态显示/互动模式，不直接改模拟。

signal param_changed(key: String, value: float)
signal debug_changed(mode: int)
signal mode_changed(mode: int)
signal reset_pressed

const FONT_PATH := "res://assets/fonts/noto_sans_sc_700.ttf"

var _stats_label: Label
var _panel: PanelContainer
var _help: PanelContainer
var _value_labels := {}
var _sliders := {}
var _mode_buttons: Array = []
var _debug_option: OptionButton


func _ready() -> void:
	layer = 10
	_build()
	set_stats(60.0, 12, 0.0, 0)


func _build() -> void:
	var font: Font = load(FONT_PATH)
	var theme := Theme.new()
	theme.default_font = font
	theme.default_font_size = 15

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = theme
	add_child(root)

	# 左上：标题 + 状态
	var stats_panel := PanelContainer.new()
	stats_panel.position = Vector2(16, 14)
	stats_panel.custom_minimum_size = Vector2(392, 0)
	stats_panel.add_theme_stylebox_override("panel", _panel_style())
	stats_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(stats_panel)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 2)
	stats_panel.add_child(sv)
	var title := Label.new()
	title.text = "像素鱼 · 流体与脊柱波"
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_color_override("font_color", Color(0.90, 1.0, 0.96))
	sv.add_child(title)
	var sub := Label.new()
	sub.text = "64×36 半拉格朗日流体 · 7 节脊柱正弦波 · boids 群游"
	sub.add_theme_font_size_override("font_size", 12)
	sub.add_theme_color_override("font_color", Color(0.60, 0.84, 0.80))
	sv.add_child(sub)
	_stats_label = Label.new()
	_stats_label.add_theme_font_size_override("font_size", 13)
	_stats_label.add_theme_color_override("font_color", Color(0.78, 0.96, 0.88))
	sv.add_child(_stats_label)

	# 右上：参数台
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_panel.offset_left = -352
	_panel.offset_right = -16
	_panel.offset_top = 14
	_panel.add_theme_stylebox_override("panel", _panel_style())
	root.add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_panel.add_child(v)

	var ph := Label.new()
	ph.text = "参数台"
	ph.add_theme_font_size_override("font_size", 17)
	ph.add_theme_color_override("font_color", Color(0.92, 1.0, 0.96))
	v.add_child(ph)

	_add_slider(v, "fish_count", "鱼群数量", 8.0, 20.0, 1.0, 12.0, 0)
	_add_slider(v, "speed", "游速 px/s", 12.0, 60.0, 1.0, 30.0, 0)
	_add_slider(v, "wavelength", "波长 px", 18.0, 48.0, 1.0, 38.0, 0)
	_add_slider(v, "amplitude", "摆幅 px", 0.0, 9.0, 0.2, 3.8, 1)
	_add_slider(v, "viscosity", "流体粘度", 0.0, 1.0, 0.01, 0.18, 2)
	_add_slider(v, "vorticity", "涡量约束", 0.0, 1.0, 0.01, 0.45, 2)

	var mode_label := Label.new()
	mode_label.text = "互动模式（1/2/3）"
	mode_label.add_theme_font_size_override("font_size", 13)
	mode_label.add_theme_color_override("font_color", Color(0.65, 0.88, 0.83))
	v.add_child(mode_label)
	var modes := HBoxContainer.new()
	modes.add_theme_constant_override("separation", 6)
	v.add_child(modes)
	var group := ButtonGroup.new()
	var names := ["水流", "食物", "惊吓"]
	for i in range(names.size()):
		var b := Button.new()
		b.text = names[i]
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(92, 30)
		b.pressed.connect(func() -> void: _on_mode_pressed(i))
		modes.add_child(b)
		_mode_buttons.append(b)
	_mode_buttons[0].button_pressed = true

	var debug_label := Label.new()
	debug_label.text = "调试视图（F1 循环）"
	debug_label.add_theme_font_size_override("font_size", 13)
	debug_label.add_theme_color_override("font_color", Color(0.65, 0.88, 0.83))
	v.add_child(debug_label)
	_debug_option = OptionButton.new()
	_debug_option.add_item("正常画面", 0)
	_debug_option.add_item("速度场", 1)
	_debug_option.add_item("涡量场", 2)
	_debug_option.add_item("染料 / 扰动", 3)
	_debug_option.item_selected.connect(func(idx: int) -> void: debug_changed.emit(idx))
	v.add_child(_debug_option)

	var reset_btn := Button.new()
	reset_btn.text = "重置（R）"
	reset_btn.custom_minimum_size = Vector2(0, 32)
	reset_btn.pressed.connect(func() -> void: reset_pressed.emit())
	v.add_child(reset_btn)

	# 左下：操作说明
	_help = PanelContainer.new()
	_help.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_help.offset_left = 16
	_help.offset_top = -78
	_help.offset_right = 560
	_help.offset_bottom = -14
	_help.add_theme_stylebox_override("panel", _panel_style())
	_help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_help)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 2)
	_help.add_child(hv)
	var h1 := Label.new()
	h1.text = "鼠标移动 = 水流扰动 · 左键 = 当前互动 · 1/2/3 = 水流/食物/惊吓"
	h1.add_theme_font_size_override("font_size", 13)
	h1.add_theme_color_override("font_color", Color(0.85, 0.97, 0.92))
	hv.add_child(h1)
	var h2 := Label.new()
	h2.text = "R 重置 · F1 调试视图 · F2 性能 · H 隐藏 HUD · 演示：PIXEL_FISH_AUTOPLAY=1"
	h2.add_theme_font_size_override("font_size", 12)
	h2.add_theme_color_override("font_color", Color(0.58, 0.82, 0.78))
	hv.add_child(h2)


func _panel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.025, 0.075, 0.085, 0.86)
	sb.border_color = Color(0.28, 0.63, 0.60, 0.55)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(7)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 9
	sb.content_margin_bottom = 9
	return sb


func _add_slider(parent: VBoxContainer, key: String, text: String, minv: float, maxv: float, step: float, value: float, decimals: int) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	var lab := Label.new()
	lab.text = text
	lab.custom_minimum_size = Vector2(86, 0)
	lab.add_theme_font_size_override("font_size", 13)
	lab.add_theme_color_override("font_color", Color(0.78, 0.94, 0.89))
	row.add_child(lab)
	var slider := HSlider.new()
	slider.min_value = minv
	slider.max_value = maxv
	slider.step = step
	slider.value = value
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size = Vector2(0, 22)
	row.add_child(slider)
	var val := Label.new()
	val.custom_minimum_size = Vector2(42, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.add_theme_font_size_override("font_size", 12)
	val.add_theme_color_override("font_color", Color(0.65, 0.90, 0.84))
	row.add_child(val)
	_value_labels[key] = {"label": val, "decimals": decimals}
	_sliders[key] = slider
	_update_value_label(key, value)
	slider.value_changed.connect(func(v: float) -> void:
		_update_value_label(key, v)
		param_changed.emit(key, v)
	)


func _update_value_label(key: String, value: float) -> void:
	var entry: Dictionary = _value_labels[key]
	var dec: int = int(entry["decimals"])
	var lab: Label = entry["label"]
	lab.text = ("%." + str(dec) + "f") % value if dec > 0 else str(int(round(value)))


func _on_mode_pressed(idx: int) -> void:
	mode_changed.emit(idx)


func set_stats(fps: float, fish_count: int, step_ms: float, draw_calls: int) -> void:
	if _stats_label == null:
		return
	_stats_label.text = "FPS %.0f · 鱼 %d · 流体 64×36 · 步进 %.2f ms · DC %d" % [fps, fish_count, step_ms, draw_calls]


func set_stats_text(text: String) -> void:
	if _stats_label != null:
		_stats_label.text = text


func set_param_value(key: String, value: float) -> void:
	if not _sliders.has(key):
		return
	var slider: HSlider = _sliders[key]
	slider.set_value_no_signal(value)
	_update_value_label(key, value)


func set_debug_option(mode: int) -> void:
	if _debug_option != null:
		_debug_option.select(mode)


func set_mode_button(idx: int) -> void:
	if idx >= 0 and idx < _mode_buttons.size():
		_mode_buttons[idx].button_pressed = true


func set_hud_visible(v: bool) -> void:
	visible = v


func blocks_point(p: Vector2) -> bool:
	return _panel != null and _panel.get_global_rect().has_point(p)
