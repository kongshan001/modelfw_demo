class_name WaterHud
extends CanvasLayer

# 原生 1280×720 参数台：三层 / 四步开关、逐步对比、滑块、调试视图、重置、雨、昼夜。
# 世界视口固定 640×360，UI 不经过世界 RT，保持中文与数值清晰。
# 复用 game-ui-ux 的“锚点 + 容器 + 事件驱动”原则；这里分辨率固定 16:9，用固定像素布局。

const PANEL_WIDTH := 318
const SUBTLE := Color(0.74, 0.87, 0.82)
const WARM := Color(0.99, 0.84, 0.52)
const ACCENT := Color(0.55, 0.92, 0.79)
const DIM := Color(0.55, 0.69, 0.64)

signal layer_toggled(index: int, on: bool)
signal step_toggled(index: int, on: bool)
signal step_preview_selected(index: int)
signal param_changed(key: String, value: float)
signal debug_changed(mode: int)
signal reset_pressed
signal rain_toggled(on: bool)
signal night_toggled(on: bool)
signal hide_pressed

var _root: Control
var _panel: PanelContainer
var _layer_checks: Array[CheckButton] = []
var _step_checks: Array[CheckButton] = []
var _preview_option: OptionButton
var _debug_option: OptionButton
var _sliders: Dictionary = {}
var _value_labels: Dictionary = {}
var _fps_label: Label
var _scene_label: Label
var _caption: Label
var _rain_button: Button
var _night_button: Button
var _rt_panel: PanelContainer
var _rt_rect: TextureRect


func _ready() -> void:
	_build_ui()


func set_ui_visible(value: bool) -> void:
	if _root != null:
		_root.visible = value


func toggle_ui() -> void:
	set_ui_visible(not _root.visible)


func set_stats_visible(value: bool) -> void:
	if _fps_label != null:
		_fps_label.visible = value
	if _scene_label != null:
		_scene_label.visible = value


func set_stats(fps: int, draw_calls: int, ripples: int, reflection_on: bool) -> void:
	if _fps_label == null:
		return
	_fps_label.text = "FPS %d    DRAW %d" % [fps, draw_calls]
	if _scene_label != null:
		_scene_label.text = "涟漪 %d   RT 320×180   倒影 %s" % [
			ripples, "开" if reflection_on else "关"]


func set_caption(text: String) -> void:
	if _caption != null:
		_caption.text = text


func set_rt_texture(tex: Texture2D) -> void:
	if _rt_rect != null:
		_rt_rect.texture = tex


func set_rt_visible(value: bool) -> void:
	if _rt_panel != null:
		_rt_panel.visible = value


func is_rt_visible() -> bool:
	return _rt_panel != null and _rt_panel.visible


func set_rain_state(on: bool) -> void:
	if _rain_button != null:
		_rain_button.text = "雨：开" if on else "雨：关"


func set_night_state(on: bool) -> void:
	if _night_button != null:
		_night_button.text = "昼：夜" if on else "昼：日"


func sync_state(state: Dictionary) -> void:
	_sync_check(_layer_checks, state.get("layers", []))
	_sync_check(_step_checks, state.get("steps", []))
	if _preview_option != null:
		_preview_option.select(int(state.get("step_preview", 0)))
	var p: Dictionary = state.get("params", {})
	for key in ["wave_speed", "distort", "refl_opacity", "ripple_scale"]:
		if _sliders.has(key):
			var sl: HSlider = _sliders[key]
			sl.set_value_no_signal(float(p.get(key, sl.value)))
	_update_value_labels()
	if _debug_option != null:
		_debug_option.select(int(state.get("debug", 0)))
	var rain_on := bool(state.get("rain_on", false))
	var night_on := bool(state.get("night_on", false))
	set_rain_state(rain_on)
	set_night_state(night_on)
	if _rain_button != null:
		_rain_button.set_pressed_no_signal(rain_on)
	if _night_button != null:
		_night_button.set_pressed_no_signal(night_on)
	if _caption != null:
		_caption.text = String(state.get("caption", ""))


func _sync_check(checks: Array[CheckButton], values: Array) -> void:
	for i in checks.size():
		if i < values.size():
			checks[i].set_pressed_no_signal(bool(values[i]))


func _update_value_labels() -> void:
	for key in _sliders:
		var sl: HSlider = _sliders[key]
		if _value_labels.has(key):
			var lbl: Label = _value_labels[key]
			lbl.text = _format_value(key, sl.value)


func _format_value(key: String, value: float) -> String:
	match key:
		"wave_speed":
			return "%.2f×" % value
		"distort":
			return "%.2f" % value
		"refl_opacity":
			return "%d%%" % int(round(value * 100.0))
		"ripple_scale":
			return "%.2f×" % value
	return "%.2f" % value


# ── 构建 ─────────────────────────────────────────────────────────────────
func _build_ui() -> void:
	var font := SystemFont.new()
	font.font_names = PackedStringArray([
		"PingFang SC", "Hiragino Sans GB", "STHeiti",
		"Noto Sans CJK SC", "Sans-Serif"])
	font.allow_system_fallback = true

	var theme := Theme.new()
	theme.default_font = font
	theme.default_font_size = 13
	theme.set_color("font_color", "Label", SUBTLE)
	theme.set_color("font_color", "CheckBox", SUBTLE)
	theme.set_color("font_color", "CheckButton", SUBTLE)
	theme.set_color("font_color", "Button", Color(0.90, 0.95, 0.88))
	theme.set_color("font_color", "OptionButton", SUBTLE)
	theme.set_color("font_color", "HSlider", SUBTLE)

	_root = Control.new()
	_root.name = "HUDRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = theme
	add_child(_root)

	# 标题卡（左上）
	var title_card := PanelContainer.new()
	title_card.position = Vector2(16, 14)
	var tstyle := StyleBoxFlat.new()
	tstyle.bg_color = Color(0.035, 0.075, 0.075, 0.78)
	tstyle.border_color = Color(0.36, 0.68, 0.62, 0.55)
	tstyle.set_border_width_all(1)
	tstyle.set_corner_radius_all(5)
	tstyle.content_margin_left = 12
	tstyle.content_margin_right = 12
	tstyle.content_margin_top = 8
	tstyle.content_margin_bottom = 7
	title_card.add_theme_stylebox_override("panel", tstyle)
	title_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(title_card)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 1)
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_card.add_child(tv)
	var title := Label.new()
	title.text = "水和倒影 · Water Reflection Lab"
	title.add_theme_font_size_override("font_size", 19)
	title.add_theme_color_override("font_color", WARM)
	tv.add_child(title)
	var sub := Label.new()
	sub.text = "水面三层（深浅漂移 / 22×11 波纹 / 泡沫闪片） · 倒影四步（镜像 RT / 扰动 / 遮罩 / 染色）"
	sub.add_theme_font_size_override("font_size", 10)
	sub.add_theme_color_override("font_color", DIM)
	tv.add_child(sub)

	# 右上参数台
	_panel = PanelContainer.new()
	_panel.position = Vector2(1280 - PANEL_WIDTH - 14, 14)
	_panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.032, 0.070, 0.075, 0.90)
	style.border_color = Color(0.36, 0.70, 0.66, 0.85)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	_panel.add_theme_stylebox_override("panel", style)
	_root.add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	_panel.add_child(v)

	var head := Label.new()
	head.text = "水面三层 · 逐层开关"
	head.add_theme_font_size_override("font_size", 12)
	head.add_theme_color_override("font_color", ACCENT)
	v.add_child(head)
	var layer_names := ["① 底色 + 深度渐变（-12% 双层漂移）", "② 波纹（22×11 格 · 4s 生灭）", "③ 高光 / 岸边泡沫 / 闪片"]
	for i in layer_names.size():
		var cb := CheckButton.new()
		cb.text = layer_names[i]
		cb.add_theme_font_size_override("font_size", 11)
		cb.button_pressed = true
		cb.toggled.connect(_on_layer_check.bind(i))
		v.add_child(cb)
		_layer_checks.append(cb)

	var sep := HSeparator.new()
	sep.add_theme_constant_override("separation", 4)
	v.add_child(sep)

	var head2 := Label.new()
	head2.text = "倒影四步 · 逐步对比"
	head2.add_theme_font_size_override("font_size", 12)
	head2.add_theme_color_override("font_color", ACCENT)
	v.add_child(head2)
	var step_names := [
		"1 镜像 RT（脚底轴 / 320×180）",
		"2 波纹扰动 UV（0.6+0.4 sin ≤2.4px）",
		"3 岸线 / 深度遮罩",
		"4 水色 12% + 不透明度 + 菲涅尔",
	]
	for i in step_names.size():
		var cb := CheckButton.new()
		cb.text = step_names[i]
		cb.add_theme_font_size_override("font_size", 11)
		cb.button_pressed = true
		cb.toggled.connect(_on_step_check.bind(i))
		v.add_child(cb)
		_step_checks.append(cb)

	var preview_row := HBoxContainer.new()
	preview_row.add_theme_constant_override("separation", 6)
	v.add_child(preview_row)
	var pl := Label.new()
	pl.text = "对比"
	pl.add_theme_font_size_override("font_size", 11)
	pl.add_theme_color_override("font_color", DIM)
	preview_row.add_child(pl)
	_preview_option = OptionButton.new()
	_preview_option.add_item("最终合成", 0)
	_preview_option.add_item("只到 ① 镜像", 1)
	_preview_option.add_item("只到 ② 扰动", 2)
	_preview_option.add_item("只到 ③ 遮罩", 3)
	_preview_option.add_item("只到 ④ 染色", 4)
	_preview_option.add_theme_font_size_override("font_size", 11)
	_preview_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview_option.item_selected.connect(func(idx: int) -> void: step_preview_selected.emit(idx))
	preview_row.add_child(_preview_option)

	_caption = Label.new()
	_caption.text = "最终合成：三层 + 四步"
	_caption.add_theme_font_size_override("font_size", 10)
	_caption.add_theme_color_override("font_color", WARM)
	v.add_child(_caption)

	var sep2 := HSeparator.new()
	v.add_child(sep2)

	_add_slider(v, "wave_speed", "波速", 0.2, 2.0, 0.01, 1.0)
	_add_slider(v, "distort", "扰动强度", 0.0, 2.0, 0.01, 1.0)
	_add_slider(v, "refl_opacity", "倒影不透明度", 0.0, 1.0, 0.01, 0.72)
	_add_slider(v, "ripple_scale", "波纹尺度", 0.5, 2.0, 0.01, 1.0)

	var dbg_row := HBoxContainer.new()
	dbg_row.add_theme_constant_override("separation", 6)
	v.add_child(dbg_row)
	var dl := Label.new()
	dl.text = "调试视图"
	dl.add_theme_font_size_override("font_size", 11)
	dl.add_theme_color_override("font_color", DIM)
	dbg_row.add_child(dl)
	_debug_option = OptionButton.new()
	_debug_option.add_item("关", 0)
	_debug_option.add_item("水掩码", 1)
	_debug_option.add_item("深度", 2)
	_debug_option.add_item("扰动法线", 3)
	_debug_option.add_item("倒影 RT", 4)
	_debug_option.add_theme_font_size_override("font_size", 11)
	_debug_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_debug_option.item_selected.connect(func(idx: int) -> void: debug_changed.emit(idx))
	dbg_row.add_child(_debug_option)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 4)
	v.add_child(btn_row)
	var reset_btn := Button.new()
	reset_btn.text = "重置 R"
	reset_btn.add_theme_font_size_override("font_size", 11)
	reset_btn.pressed.connect(func() -> void: reset_pressed.emit())
	btn_row.add_child(reset_btn)
	_rain_button = Button.new()
	_rain_button.text = "雨：关"
	_rain_button.add_theme_font_size_override("font_size", 11)
	_rain_button.toggle_mode = true
	_rain_button.toggled.connect(func(on: bool) -> void: rain_toggled.emit(on))
	btn_row.add_child(_rain_button)
	_night_button = Button.new()
	_night_button.text = "昼：日"
	_night_button.add_theme_font_size_override("font_size", 11)
	_night_button.toggle_mode = true
	_night_button.toggled.connect(func(on: bool) -> void: night_toggled.emit(on))
	btn_row.add_child(_night_button)
	var hide_btn := Button.new()
	hide_btn.text = "隐藏 Tab"
	hide_btn.add_theme_font_size_override("font_size", 11)
	hide_btn.pressed.connect(func() -> void: hide_pressed.emit())
	btn_row.add_child(hide_btn)

	var sep3 := HSeparator.new()
	v.add_child(sep3)
	var stats_box := VBoxContainer.new()
	stats_box.add_theme_constant_override("separation", 0)
	v.add_child(stats_box)
	_fps_label = Label.new()
	_fps_label.text = "FPS --    DRAW --"
	_fps_label.add_theme_font_size_override("font_size", 10)
	_fps_label.add_theme_color_override("font_color", ACCENT)
	stats_box.add_child(_fps_label)
	_scene_label = Label.new()
	_scene_label.text = "涟漪 0   RT 320×180   倒影 开"
	_scene_label.add_theme_font_size_override("font_size", 10)
	_scene_label.add_theme_color_override("font_color", DIM)
	stats_box.add_child(_scene_label)
	var hint := Label.new()
	hint.text = "左键涟漪 · 拖拽 / WASD 平移 · 滚轮缩放"
	hint.add_theme_font_size_override("font_size", 9)
	hint.add_theme_color_override("font_color", DIM)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stats_box.add_child(hint)

	# 倒影 RT 预览（左下，仅调试 4 时显示）
	_rt_panel = PanelContainer.new()
	_rt_panel.position = Vector2(16, 548)
	_rt_panel.custom_minimum_size = Vector2(280, 0)
	_rt_panel.visible = false
	var rstyle := StyleBoxFlat.new()
	rstyle.bg_color = Color(0.03, 0.06, 0.07, 0.92)
	rstyle.border_color = Color(0.42, 0.72, 0.66, 0.9)
	rstyle.set_border_width_all(1)
	rstyle.set_corner_radius_all(4)
	rstyle.content_margin_left = 6
	rstyle.content_margin_right = 6
	rstyle.content_margin_top = 6
	rstyle.content_margin_bottom = 6
	_rt_panel.add_theme_stylebox_override("panel", rstyle)
	_root.add_child(_rt_panel)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 2)
	_rt_panel.add_child(rv)
	var rl := Label.new()
	rl.text = "倒影 RT 原图 · 320×180（镜像世界）"
	rl.add_theme_font_size_override("font_size", 10)
	rl.add_theme_color_override("font_color", ACCENT)
	rv.add_child(rl)
	_rt_rect = TextureRect.new()
	_rt_rect.custom_minimum_size = Vector2(268, 151)
	_rt_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_rt_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_rt_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rv.add_child(_rt_rect)


func _add_slider(parent: VBoxContainer, key: String, label_text: String,
		min_v: float, max_v: float, step: float, default_v: float) -> void:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	parent.add_child(row)
	var top := HBoxContainer.new()
	row.add_child(top)
	var lbl := Label.new()
	lbl.text = label_text
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", SUBTLE)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(lbl)
	var val := Label.new()
	val.text = _format_value(key, default_v)
	val.add_theme_font_size_override("font_size", 10)
	val.add_theme_color_override("font_color", ACCENT)
	top.add_child(val)
	_value_labels[key] = val
	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step
	slider.value = default_v
	slider.custom_minimum_size = Vector2(0, 16)
	slider.value_changed.connect(_on_slider_changed.bind(key, val))
	row.add_child(slider)
	_sliders[key] = slider


func _on_layer_check(on: bool, index: int) -> void:
	layer_toggled.emit(index, on)


func _on_step_check(on: bool, index: int) -> void:
	step_toggled.emit(index, on)


func _on_slider_changed(value: float, key: String, value_label: Label) -> void:
	value_label.text = _format_value(key, value)
	param_changed.emit(key, value)
