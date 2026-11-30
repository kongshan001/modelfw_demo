extends CanvasLayer
## 中文 HUD：模式徽标、分层开关、日光滑杆、实时 FPS / draw calls、快捷键提示。
## 全部代码构建，使用系统字体回退，不打包字体资源。

signal layer_changed(key: String, enabled: bool)
signal time_changed(hours: float)
signal mode_toggle_requested
signal reset_requested

const LAYER_KEYS := ["fog", "beams", "dof", "water", "fire", "dust"]
const LAYER_NAMES := {
	"fog": "雾 FOG",
	"beams": "光束 BEAMS",
	"dof": "景深 DOF",
	"water": "水 WATER",
	"fire": "火 FIRE",
	"dust": "风尘 DUST",
}

var root_control: Control
var title_label: Label
var subtitle_label: Label
var fps_label: Label
var stats_label: Label
var renderer_label: Label
var mode_button: Button
var mode_hint: Label
var layers_note: Label
var sun_slider: HSlider
var sun_value: Label
var reset_button: Button
var checkboxes := {}
var hidden := false

var _font: SystemFont
var _accent := Color(0.94, 0.78, 0.45)
var _cream := Color(0.94, 0.92, 0.84)
var _muted := Color(0.70, 0.75, 0.66, 0.92)
var _panel_bg := Color(0.055, 0.075, 0.058, 0.76)


func _ready() -> void:
	layer = 20
	_build()


func _build() -> void:
	_font = SystemFont.new()
	_font.font_names = PackedStringArray([
		"PingFang SC", "Hiragino Sans GB", "Microsoft YaHei",
		"Noto Sans CJK SC", "Noto Sans SC", "Helvetica Neue", "Arial"
	])

	root_control = Control.new()
	root_control.name = "HUDRoot"
	root_control.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_control)

	_build_title()
	_build_stats()
	_build_layers_panel()
	_build_mode_badge()
	_build_hints()


func _build_title() -> void:
	var panel := PanelContainer.new()
	panel.name = "TitlePanel"
	panel.add_theme_stylebox_override("panel", _panel_style())
	panel.position = Vector2(24, 20)
	panel.custom_minimum_size = Vector2(376, 0)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	root_control.add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	margin.add_child(box)
	title_label = _label("溪湾 · 渲染对照", 23, _cream)
	box.add_child(title_label)
	subtitle_label = _label("FOREST STREAM · 同一片原创低模溪湾，纯模型 → 完整渲染", 12, _muted)
	box.add_child(subtitle_label)
	var line := ColorRect.new()
	line.color = Color(_accent.r, _accent.g, _accent.b, 0.45)
	line.custom_minimum_size = Vector2(0, 1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(line)
	var meta := _label("Godot 4.6 · Mobile/Vulkan · 程序化几何 / 着色器", 11, Color(0.64, 0.72, 0.62, 0.85))
	box.add_child(meta)


func _build_stats() -> void:
	var panel := PanelContainer.new()
	panel.name = "StatsPanel"
	panel.add_theme_stylebox_override("panel", _panel_style())
	panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	panel.position = Vector2(-276, 20)
	panel.custom_minimum_size = Vector2(252, 0)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	root_control.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	margin.add_child(box)
	var caption := _label("性能 · LIVE", 11, _accent)
	box.add_child(caption)
	fps_label = _label("FPS --", 20, Color(0.70, 0.92, 0.68))
	fps_label.name = "FPS"
	box.add_child(fps_label)
	stats_label = _label("DRAW --   TRI --", 12, _muted)
	box.add_child(stats_label)
	renderer_label = _label("Mobile · Vulkan · 1280×720", 11, Color(0.60, 0.68, 0.60, 0.9))
	box.add_child(renderer_label)


func _build_layers_panel() -> void:
	var panel := PanelContainer.new()
	panel.name = "LayersPanel"
	panel.add_theme_stylebox_override("panel", _panel_style())
	panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	panel.position = Vector2(24, -312)
	panel.custom_minimum_size = Vector2(354, 0)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	root_control.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	margin.add_child(box)

	var caption := _label("分层效果 · EFFECT LAYERS", 12, _accent)
	box.add_child(caption)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 0)
	box.add_child(grid)
	for key in LAYER_KEYS:
		var cb := CheckBox.new()
		cb.text = String(LAYER_NAMES[key])
		cb.button_pressed = true
		cb.focus_mode = Control.FOCUS_NONE
		cb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		cb.add_theme_font_override("font", _font)
		cb.add_theme_font_size_override("font_size", 13)
		cb.add_theme_color_override("font_color", _cream)
		cb.add_theme_color_override("font_hover_color", Color(1, 1, 1))
		cb.add_theme_color_override("font_pressed_color", _cream)
		cb.add_theme_color_override("font_disabled_color", Color(0.5, 0.5, 0.5))
		cb.toggled.connect(_on_layer_toggled.bind(key))
		grid.add_child(cb)
		checkboxes[key] = cb

	layers_note = _label("纯模型模式下分层效果暂停；切回完整渲染自动恢复。", 11, Color(0.90, 0.68, 0.42, 0.95))
	layers_note.visible = false
	box.add_child(layers_note)

	var sep := ColorRect.new()
	sep.color = Color(0.86, 0.76, 0.55, 0.20)
	sep.custom_minimum_size = Vector2(0, 1)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(sep)

	var time_row := HBoxContainer.new()
	time_row.add_theme_constant_override("separation", 8)
	box.add_child(time_row)
	var time_caption := _label("日光", 12, _cream)
	time_row.add_child(time_caption)
	sun_slider = HSlider.new()
	sun_slider.min_value = 8.0
	sun_slider.max_value = 18.0
	sun_slider.step = 0.25
	sun_slider.value = 16.25
	sun_slider.custom_minimum_size = Vector2(150, 18)
	sun_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sun_slider.focus_mode = Control.FOCUS_NONE
	sun_slider.tooltip_text = "太阳高度 / 色温"
	sun_slider.value_changed.connect(_on_sun_changed)
	time_row.add_child(sun_slider)
	sun_value = _label("16:15", 12, _accent)
	sun_value.custom_minimum_size = Vector2(52, 0)
	time_row.add_child(sun_value)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	box.add_child(buttons)
	reset_button = _small_button("重置视角  R")
	reset_button.pressed.connect(func(): reset_requested.emit())
	buttons.add_child(reset_button)
	var mode_small := _small_button("切换模式  M")
	mode_small.pressed.connect(func(): mode_toggle_requested.emit())
	buttons.add_child(mode_small)


func _build_mode_badge() -> void:
	mode_button = Button.new()
	mode_button.name = "ModeBadge"
	mode_button.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	mode_button.position = Vector2(-198, -78)
	mode_button.custom_minimum_size = Vector2(396, 50)
	mode_button.focus_mode = Control.FOCUS_NONE
	mode_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mode_button.text = "完整渲染 · FULL RENDER"
	mode_button.add_theme_font_override("font", _font)
	mode_button.add_theme_font_size_override("font_size", 18)
	mode_button.add_theme_color_override("font_color", Color(0.13, 0.12, 0.08))
	mode_button.add_theme_color_override("font_hover_color", Color(0.08, 0.07, 0.04))
	mode_button.add_theme_color_override("font_pressed_color", Color(0.08, 0.07, 0.04))
	mode_button.add_theme_stylebox_override("normal", _button_style(Color(0.93, 0.79, 0.49), Color(1.0, 0.92, 0.70)))
	mode_button.add_theme_stylebox_override("hover", _button_style(Color(0.98, 0.84, 0.54), Color(1, 0.95, 0.78)))
	mode_button.add_theme_stylebox_override("pressed", _button_style(Color(0.84, 0.70, 0.42), Color(0.95, 0.86, 0.64)))
	mode_button.pressed.connect(func(): mode_toggle_requested.emit())
	root_control.add_child(mode_button)
	mode_hint = _label("点击或按 M 切换 · 纯模型 / 完整渲染", 11, Color(0.84, 0.82, 0.74, 0.9))
	mode_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	mode_hint.position = Vector2(-198, -24)
	mode_hint.custom_minimum_size = Vector2(396, 16)
	mode_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root_control.add_child(mode_hint)


func _build_hints() -> void:
	var hint := _label(
		"左键拖拽旋转 · 滚轮缩放 · R 重置相机\nM 纯模型 / 完整渲染 · C 隐藏界面",
		11, Color(0.78, 0.80, 0.72, 0.88))
	hint.name = "Hints"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	hint.position = Vector2(-330, -62)
	hint.custom_minimum_size = Vector2(306, 40)
	root_control.add_child(hint)


# ---------------------------------------------------------------- 公开 API

func set_mode(full: bool) -> void:
	if mode_button == null:
		return
	if full:
		mode_button.text = "完整渲染 · FULL RENDER"
		mode_button.add_theme_color_override("font_color", Color(0.13, 0.12, 0.08))
		mode_button.add_theme_color_override("font_hover_color", Color(0.08, 0.07, 0.04))
		mode_button.add_theme_stylebox_override("normal", _button_style(Color(0.93, 0.79, 0.49), Color(1.0, 0.92, 0.70)))
		mode_button.add_theme_stylebox_override("hover", _button_style(Color(0.98, 0.84, 0.54), Color(1, 0.95, 0.78)))
		mode_hint.text = "完整渲染：材质 / 暖阳 / 树影 / 雾 / 光束 / 景深 / 水火 / 风尘"
	else:
		mode_button.text = "纯模型 · BASE MESH"
		mode_button.add_theme_color_override("font_color", Color(0.88, 0.88, 0.84))
		mode_button.add_theme_color_override("font_hover_color", Color(1, 1, 1))
		mode_button.add_theme_stylebox_override("normal", _button_style(Color(0.46, 0.48, 0.45), Color(0.70, 0.72, 0.68)))
		mode_button.add_theme_stylebox_override("hover", _button_style(Color(0.54, 0.56, 0.53), Color(0.82, 0.84, 0.80)))
		mode_hint.text = "纯模型：基础材质 / 无阴影 / 无雾光束 / 无景深 / 水火力关闭"
	layers_note.visible = not full


func set_layers(state: Dictionary) -> void:
	for key in checkboxes:
		var cb: CheckBox = checkboxes[key]
		cb.set_pressed_no_signal(bool(state.get(key, true)))


func set_time(hours: float) -> void:
	var h := int(floor(hours))
	var m := int(round((hours - float(h)) * 60.0))
	if m >= 60:
		m = 0
		h += 1
	if sun_value != null:
		sun_value.text = "%02d:%02d" % [h, m]
	if sun_slider != null:
		sun_slider.set_value_no_signal(hours)


func update_stats(fps: int, frame_ms: float, draw_calls: int, triangles: int) -> void:
	if fps_label == null:
		return
	var col := Color(0.70, 0.92, 0.68)
	if fps < 30:
		col = Color(0.98, 0.74, 0.38)
	if fps < 20:
		col = Color(0.98, 0.45, 0.38)
	fps_label.text = "FPS %d · %.1f ms" % [fps, frame_ms]
	fps_label.add_theme_color_override("font_color", col)
	stats_label.text = "DRAW %d   TRI %s" % [draw_calls, _format_count(triangles)]


func set_hud_visible(value: bool) -> void:
	hidden = not value
	root_control.visible = value


func toggle_visible() -> void:
	set_hud_visible(hidden)


func set_layers_enabled(value: bool) -> void:
	for key in checkboxes:
		var cb: CheckBox = checkboxes[key]
		cb.disabled = not value


# ---------------------------------------------------------------- 内部

func _on_layer_toggled(pressed: bool, key: String) -> void:
	layer_changed.emit(key, pressed)


func _on_sun_changed(value: float) -> void:
	if sun_value != null:
		var h := int(floor(value))
		var m := int(round((value - float(h)) * 60.0))
		if m >= 60:
			m = 0
			h += 1
		sun_value.text = "%02d:%02d" % [h, m]
	time_changed.emit(value)


func _format_count(value: int) -> String:
	if value >= 1000000:
		return "%.1fM" % (float(value) / 1000000.0)
	if value >= 1000:
		return "%.1fK" % (float(value) / 1000.0)
	return str(value)


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", _font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.55))
	label.add_theme_constant_override("outline_size", 4)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _small_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", _font)
	button.add_theme_font_size_override("font_size", 12)
	button.add_theme_color_override("font_color", _cream)
	button.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	button.add_theme_stylebox_override("normal", _button_style(Color(0.16, 0.20, 0.16, 0.9), Color(0.55, 0.60, 0.50, 0.7), 5))
	button.add_theme_stylebox_override("hover", _button_style(Color(0.22, 0.27, 0.21, 0.95), Color(0.80, 0.74, 0.52, 0.8), 5))
	button.add_theme_stylebox_override("pressed", _button_style(Color(0.10, 0.13, 0.10, 0.95), Color(0.85, 0.76, 0.50, 0.9), 5))
	return button


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = _panel_bg
	style.border_color = Color(0.86, 0.74, 0.48, 0.32)
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.28)
	style.shadow_size = 6
	return style


func _button_style(bg: Color, border: Color, radius := 9) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 7
	style.content_margin_bottom = 7
	return style
