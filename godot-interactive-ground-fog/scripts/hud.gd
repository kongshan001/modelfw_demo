extends CanvasLayer
## 参数台：28 个连续参数（含速度驱散/压缩带/三层雾/随机扰动）+ 雾色 + 质量档 +
## 视图切换 + 扰动种子/暂停 + 暂停/重置/相机；右上角实时 FPS / 帧时间 / draw calls / 仿真状态。
## 全中文，只使用系统字体。

const W := 1280.0
const H := 720.0

const C_TEXT := Color(0.84, 0.94, 0.92)
const C_MUTED := Color(0.55, 0.70, 0.68)
const C_ACCENT := Color(0.36, 0.84, 0.76)
const C_AMBER := Color(0.95, 0.66, 0.34)
const C_PANEL := Color(0.030, 0.055, 0.060, 0.90)
const C_PANEL_EDGE := Color(0.16, 0.42, 0.40, 0.75)

const FONT_UI := ["PingFang SC", "Hiragino Sans GB", "Noto Sans CJK SC",
		"Microsoft YaHei", "Sans-Serif"]
const FONT_DISPLAY := ["Songti SC", "STSong", "Noto Serif CJK SC", "Serif"]
const FONT_MONO := ["Menlo", "SF Mono", "Monaco", "Consolas", "Monospace"]

const VIEW_NAMES := ["成片", "密度场", "场景", "雾体", "速度场", "涡量场", "物理叠加",
		"分层", "扰动场", "时差"]
const QUALITY_NAMES := ["低", "中", "高"]

var main: Node
var _font_ui: SystemFont
var _font_display: SystemFont
var _font_mono: SystemFont
var _ui: Control
var _panel: PanelContainer
var _panel_body: VBoxContainer
var _stats_label: Label
var _state_label: Label
var _title_label: Label
var _caption_label: Label
var _panel_hint: Label
var _sliders: Dictionary = {}
var _value_labels: Dictionary = {}
var _quality_option: OptionButton
var _view_button: Button
var _pause_button: Button
var _reset_button: Button
var _camera_button: Button
var _color_button: ColorPickerButton
var _seed_label: Label
var _seed_button: Button
var _perturb_button: Button
var _stat_time := 0.0
var _frame_ms := 16.0
var _ui_visible := true
var _panel_visible := true


func _ready() -> void:
	layer = 10
	_build_fonts()
	_build_ui()
	set_process(true)


func setup(p_main: Node) -> void:
	main = p_main
	sync_from_main()


func _build_fonts() -> void:
	_font_ui = SystemFont.new()
	_font_ui.font_names = PackedStringArray(FONT_UI)
	_font_ui.allow_system_fallback = true
	_font_display = SystemFont.new()
	_font_display.font_names = PackedStringArray(FONT_DISPLAY)
	_font_display.allow_system_fallback = true
	_font_mono = SystemFont.new()
	_font_mono.font_names = PackedStringArray(FONT_MONO)
	_font_mono.allow_system_fallback = true


func _label(text: String, size := 13, color := C_TEXT, font: Font = null) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_override("font", font if font != null else _font_ui)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	return lbl


func _button(text: String, min_width := 0.0) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_override("font", _font_ui)
	btn.add_theme_font_size_override("font_size", 13)
	btn.add_theme_color_override("font_color", C_TEXT)
	btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0))
	btn.add_theme_color_override("font_pressed_color", C_ACCENT)
	for state in ["normal", "hover", "pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.075, 0.125, 0.125, 0.95) if state == "normal" else Color(0.11, 0.20, 0.19, 0.98)
		if state == "pressed":
			sb.bg_color = Color(0.10, 0.28, 0.26, 0.98)
		sb.corner_radius_top_left = 4
		sb.corner_radius_top_right = 4
		sb.corner_radius_bottom_left = 4
		sb.corner_radius_bottom_right = 4
		sb.border_width_left = 1
		sb.border_width_top = 1
		sb.border_width_right = 1
		sb.border_width_bottom = 1
		sb.border_color = Color(0.18, 0.40, 0.38, 0.8)
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
		btn.add_theme_stylebox_override(state, sb)
	if min_width > 0.0:
		btn.custom_minimum_size.x = min_width
	return btn


func _build_ui() -> void:
	var theme := Theme.new()
	theme.default_font = _font_ui
	theme.default_font_size = 13
	_ui = Control.new()
	_ui.name = "UI"
	_ui.size = Vector2(W, H)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.theme = theme
	add_child(_ui)

	# 顶部压暗条：保证雾/天空很亮时标题与状态仍可读。
	var top_bar := ColorRect.new()
	top_bar.color = Color(0.018, 0.030, 0.034, 0.42)
	top_bar.position = Vector2(0.0, 0.0)
	top_bar.size = Vector2(W, 66.0)
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(top_bar)

	# 标题（左上）。
	_title_label = _label("贴地交互雾", 27, C_TEXT, _font_display)
	_title_label.position = Vector2(26.0, 18.0)
	_ui.add_child(_title_label)
	var sub := _label("GROUND FOG LAB · 2.5D 平流仿真 / 俯视纹理 / 体积合成", 11, C_MUTED)
	sub.position = Vector2(28.0, 52.0)
	_ui.add_child(sub)
	var accent := ColorRect.new()
	accent.color = C_ACCENT
	accent.position = Vector2(26.0, 44.0)
	accent.size = Vector2(42.0, 2.0)
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(accent)

	# 状态（右上，面板上方）。
	_stats_label = _label("FPS --   --.- ms   DC --", 13, C_ACCENT, _font_mono)
	_stats_label.position = Vector2(W - 338.0, 18.0)
	_stats_label.size = Vector2(320.0, 20.0)
	_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_ui.add_child(_stats_label)
	_state_label = _label("仿真 256² · 60 Hz · 24 步", 12, C_MUTED, _font_mono)
	_state_label.position = Vector2(W - 338.0, 42.0)
	_state_label.size = Vector2(320.0, 18.0)
	_state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_ui.add_child(_state_label)

	# 参数面板。
	_panel = PanelContainer.new()
	_panel.name = "ParamPanel"
	_panel.position = Vector2(W - 338.0, 62.0)
	_panel.size = Vector2(320.0, 646.0)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = C_PANEL
	style.border_color = C_PANEL_EDGE
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	_panel.add_theme_stylebox_override("panel", style)
	_ui.add_child(_panel)

	# 28 个滑杆 + 行控件超过 646px：放进纵向滚动容器（T-20261202-003）。
	var scroll := ScrollContainer.new()
	scroll.name = "ParamScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_panel.add_child(scroll)
	_panel_body = VBoxContainer.new()
	# 行距 3、滑杆高 16（T-20261202-002）；内容超出时滚动。
	_panel_body.add_theme_constant_override("separation", 3)
	_panel_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_panel_body)

	var head := HBoxContainer.new()
	_panel_body.add_child(head)
	var head_label := _label("参数台", 15, C_TEXT, _font_display)
	head.add_child(head_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	var tag := _label("实时 · 可拖动", 11, C_MUTED)
	head.add_child(tag)

	_add_slider("height", "雾高度", 0.4, 6.0, 0.1, 5.2, "m")
	_add_slider("density", "密度", 0.10, 2.0, 0.01, 0.65, "")
	_add_slider("extinction", "消光", 0.40, 1.80, 0.01, 0.65, "")
	_add_slider("noise_scale", "噪声尺度", 0.5, 3.5, 0.05, 0.9, "")
	_add_slider("detail", "细节量", 0.0, 0.60, 0.01, 0.30, "")
	_add_slider("interact_radius", "交互半径", 0.6, 6.0, 0.1, 2.8, "m")
	_add_slider("recovery", "恢复速度", 0.05, 1.5, 0.01, 0.30, "/s")
	_add_slider("wind", "风强度", 0.0, 1.2, 0.01, 0.35, "")
	# T-20261202-001 物理交互参数。
	_add_slider("momentum", "动量强度", 0.0, 3.0, 0.05, 1.0, "")
	_add_slider("street_gain", "涡街强度", 0.0, 2.0, 0.05, 1.0, "")
	_add_slider("strouhal", "涡街频率", 0.10, 0.80, 0.01, 0.35, "St")
	_add_slider("turbulence", "湍流", 0.0, 1.5, 0.05, 0.45, "")
	_add_slider("refill", "回填速度", 0.0, 1.5, 0.01, 0.45, "/s")
	# T-20261202-002 分层 / 驱散参数。
	_add_slider("disperse", "速度驱散", 0.0, 2.0, 0.05, 1.0, "")
	_add_slider("compress", "压缩带", 0.0, 2.0, 0.05, 1.0, "")
	_add_slider("layer_mid_h", "中层高度", 0.8, 3.2, 0.1, 1.9, "m")
	_add_slider("layer_top_h", "顶层高度", 2.0, 5.0, 0.1, 3.5, "m")
	_add_slider("layer_mid_density", "中层密度", 0.20, 1.0, 0.01, 0.70, "")
	_add_slider("layer_top_density", "上层密度", 0.06, 0.42, 0.01, 0.28, "")
	_add_slider("layer_interact", "分层交互", 0.0, 1.2, 0.05, 1.0, "")
	_add_slider("layer_noise", "分层噪声", 0.4, 2.5, 0.05, 1.0, "")
	# T-20261202-003 随机扰动参数（TECH §3.6）。
	_add_slider("perturb", "扰动强度", 0.0, 2.0, 0.05, 1.0, "")
	_add_slider("perturb_scale", "扰动尺度", 0.4, 2.5, 0.05, 1.0, "")
	_add_slider("perturb_freq", "扰动频率", 0.0, 2.0, 0.05, 1.0, "")
	_add_slider("gust", "阵风强度", 0.0, 2.0, 0.05, 1.0, "")
	_add_slider("inject_rate", "涡团注入", 0.0, 1.5, 0.05, 0.55, "/s")
	_add_slider("inject_life", "涡团寿命", 1.0, 8.0, 0.1, 3.5, "s")
	_add_slider("layer_perturb", "分层扰动", 0.0, 1.5, 0.05, 1.0, "")

	var perturb_row := HBoxContainer.new()
	perturb_row.add_theme_constant_override("separation", 8)
	_panel_body.add_child(perturb_row)
	_seed_label = _label("种子 20261202", 11, C_MUTED, _font_mono)
	_seed_label.custom_minimum_size.x = 110.0
	perturb_row.add_child(_seed_label)
	_seed_button = _button("换种子", 0.0)
	_seed_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seed_button.pressed.connect(_on_seed_pressed)
	perturb_row.add_child(_seed_button)
	_perturb_button = _button("扰动暂停", 0.0)
	_perturb_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_perturb_button.pressed.connect(_on_perturb_pressed)
	perturb_row.add_child(_perturb_button)

	var color_row := HBoxContainer.new()
	_panel_body.add_child(color_row)
	var color_label := _label("雾色", 12, C_MUTED)
	color_label.custom_minimum_size.x = 84.0
	color_row.add_child(color_label)
	_color_button = ColorPickerButton.new()
	_color_button.name = "FogColor"
	_color_button.color = Color(0.682, 0.725, 0.718)
	_color_button.custom_minimum_size = Vector2(0.0, 26.0)
	_color_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_color_button.edit_alpha = false
	_color_button.color_changed.connect(_on_color_changed)
	color_row.add_child(_color_button)

	var quality_row := HBoxContainer.new()
	_panel_body.add_child(quality_row)
	var q_label := _label("质量档", 12, C_MUTED)
	q_label.custom_minimum_size.x = 84.0
	quality_row.add_child(q_label)
	_quality_option = OptionButton.new()
	_quality_option.name = "Quality"
	_quality_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quality_option.add_theme_font_override("font", _font_ui)
	_quality_option.add_theme_font_size_override("font_size", 12)
	for q in QUALITY_NAMES:
		_quality_option.add_item("低 / 12 步" if q == "低" else ("中 / 24 步" if q == "中" else "高 / 24 步"))
	_quality_option.item_selected.connect(_on_quality_selected)
	quality_row.add_child(_quality_option)

	var view_row := HBoxContainer.new()
	_panel_body.add_child(view_row)
	var v_label := _label("视图", 12, C_MUTED)
	v_label.custom_minimum_size.x = 84.0
	view_row.add_child(v_label)
	_view_button = _button("成片", 0.0)
	_view_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_view_button.pressed.connect(_on_view_pressed)
	view_row.add_child(_view_button)

	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 8)
	_panel_body.add_child(row1)
	_pause_button = _button("暂停雾场", 0.0)
	_pause_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pause_button.pressed.connect(_on_pause_pressed)
	row1.add_child(_pause_button)
	_reset_button = _button("重置雾场", 0.0)
	_reset_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_reset_button.pressed.connect(_on_reset_pressed)
	row1.add_child(_reset_button)

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 8)
	_panel_body.add_child(row2)
	_camera_button = _button("切换视角", 0.0)
	_camera_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_camera_button.pressed.connect(_on_camera_pressed)
	row2.add_child(_camera_button)
	var hide_btn := _button("隐藏面板", 0.0)
	hide_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hide_btn.pressed.connect(func() -> void: set_panel_visible(false))
	row2.add_child(hide_btn)

	# 参数已扩到 21 个：去掉面板底部说明行，避免 646px 高度下被裁切；
	# 分层/驱散说明放在 README 与 TECH §3.5。

	# 底部操作提示。
	_caption_label = _label("WASD 驾驶  ·  左键拖拽推雾  ·  C 切换视角（5 档）  ·  空格 暂停雾场  ·  R 重置  ·  H 隐藏面板",
			12, C_MUTED)
	_caption_label.position = Vector2(0.0, H - 34.0)
	_caption_label.size = Vector2(W, 20.0)
	_caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ui.add_child(_caption_label)


func _add_slider(key: String, title: String, min_v: float, max_v: float, step_v: float,
		value: float, suffix: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_panel_body.add_child(row)
	var lbl := _label(title, 13, C_MUTED)
	lbl.custom_minimum_size.x = 84.0
	row.add_child(lbl)
	var slider := HSlider.new()
	slider.name = "Slider_" + key
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step_v
	slider.value = value
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.custom_minimum_size.y = 16.0
	slider.focus_mode = Control.FOCUS_NONE
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.08, 0.15, 0.15, 0.95)
	track.set_corner_radius_all(2)
	track.content_margin_top = 3.0
	track.content_margin_bottom = 3.0
	slider.add_theme_stylebox_override("slider", track)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.20, 0.55, 0.50, 0.95)
	fill.set_corner_radius_all(2)
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill)
	row.add_child(slider)
	var value_lbl := _label(_format_value(value, suffix), 12, C_ACCENT, _font_mono)
	value_lbl.custom_minimum_size.x = 62.0
	value_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value_lbl)
	slider.value_changed.connect(_on_slider_changed.bind(key, suffix))
	_sliders[key] = slider
	_value_labels[key] = value_lbl


func _format_value(value: float, suffix: String) -> String:
	if suffix == "m" or suffix == "/s":
		return "%.2f %s" % [value, suffix]
	if suffix == "":
		return "%.2f" % value
	return "%.2f %s" % [value, suffix]


func _on_slider_changed(value: float, key: String, suffix: String) -> void:
	if _value_labels.has(key):
		(_value_labels[key] as Label).text = _format_value(value, suffix)
	if main != null and main.has_method("set_param"):
		main.set_param(key, value)


func _on_color_changed(color: Color) -> void:
	if main != null and main.has_method("set_fog_color"):
		main.set_fog_color(color)


func _on_quality_selected(index: int) -> void:
	if main != null and main.has_method("set_quality"):
		main.set_quality(index)


func _on_view_pressed() -> void:
	if main != null and main.has_method("cycle_view_mode"):
		var mode: int = main.cycle_view_mode()
		_view_button.text = VIEW_NAMES[clampi(mode, 0, VIEW_NAMES.size() - 1)]


func _on_pause_pressed() -> void:
	if main != null and main.has_method("toggle_pause"):
		main.toggle_pause()
		sync_pause(main.is_paused())


func _on_reset_pressed() -> void:
	if main != null and main.has_method("reset_fog"):
		main.reset_fog()


func _on_camera_pressed() -> void:
	if main != null and main.has_method("cycle_camera"):
		main.cycle_camera()


func _on_seed_pressed() -> void:
	if main != null and main.has_method("reroll_perturb_seed"):
		var next: int = main.reroll_perturb_seed()
		_seed_label.text = "种子 %d" % next


func _on_perturb_pressed() -> void:
	if main != null and main.has_method("toggle_perturb_pause"):
		var paused: bool = main.toggle_perturb_pause()
		sync_perturb(paused)


func sync_from_main() -> void:
	if main == null:
		return
	var params: Dictionary = main.get_params()
	for key in _sliders:
		if params.has(key):
			(_sliders[key] as HSlider).set_value_no_signal(float(params[key]))
			var suffix := ""
			if key == "height" or key == "interact_radius" \
					or key == "layer_mid_h" or key == "layer_top_h":
				suffix = "m"
			elif key == "recovery" or key == "refill" or key == "inject_rate":
				suffix = "/s"
			elif key == "inject_life":
				suffix = "s"
			elif key == "strouhal":
				suffix = "St"
			(_value_labels[key] as Label).text = _format_value(float(params[key]), suffix)
	if params.has("fog_color"):
		_color_button.color = params["fog_color"]
	if params.has("quality"):
		_quality_option.select(clampi(int(params["quality"]), 0, 2))
	if params.has("view_mode"):
		_view_button.text = VIEW_NAMES[clampi(int(params["view_mode"]), 0, VIEW_NAMES.size() - 1)]
	if params.has("perturb_seed"):
		_seed_label.text = "种子 %d" % int(params["perturb_seed"])
	if main.has_method("is_perturb_paused"):
		sync_perturb(main.is_perturb_paused())
	sync_pause(main.is_paused())


func sync_pause(paused: bool) -> void:
	_pause_button.text = "继续雾场" if paused else "暂停雾场"


func sync_perturb(paused: bool) -> void:
	_perturb_button.text = "扰动继续" if paused else "扰动暂停"


func set_panel_visible(v: bool) -> void:
	_panel_visible = v
	_panel.visible = v
	_stats_label.visible = v
	_state_label.visible = v
	_caption_label.visible = v
	if _panel_hint == null:
		_panel_hint = _label("H 恢复面板", 11, C_MUTED)
		_panel_hint.name = "PanelHint"
		_panel_hint.position = Vector2(W - 150.0, 20.0)
		_ui.add_child(_panel_hint)
	_panel_hint.visible = not v


func is_panel_visible() -> bool:
	return _panel_visible


func set_ui_visible(v: bool) -> void:
	_ui_visible = v
	_ui.visible = v


func is_ui_visible() -> bool:
	return _ui_visible


func _process(delta: float) -> void:
	if not _ui_visible:
		return
	_frame_ms = lerpf(_frame_ms, delta * 1000.0, 0.08)
	_stat_time += delta
	if _stat_time < 0.25:
		return
	_stat_time = 0.0
	var fps := Engine.get_frames_per_second()
	var dc := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	_stats_label.text = "FPS %02d   %5.1f ms   DC %03d" % [fps, _frame_ms, dc]
	if main != null and main.has_method("get_render_state"):
		var st: Dictionary = main.get_render_state()
		var pstate := "暂停" if bool(st.get("perturb_paused", false)) \
				else str(int(st.get("perturb_vortices", 0)))
		_state_label.text = "仿真 %s · %d Hz · %d 步 · %s · 涡 %d / 扰动 %s" % [
			st.get("sim_res", "256²"), int(st.get("sim_hz", 60)),
			int(st.get("steps", 16)), st.get("quality", "中"),
			int(st.get("vortices", 0)), pstate]


func get_state() -> Dictionary:
	return {
		"sliders": _sliders.keys(),
		"panel_visible": _panel_visible,
		"ui_visible": _ui_visible,
		"stats_text": _stats_label.text,
	}
