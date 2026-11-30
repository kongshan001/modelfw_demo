extends CanvasLayer

# 中文控制台：标题、实时状态、六个步骤、六个连续参数、目标组/数量、
# 配色与暂停/重置，以及最近命中时间日志。UI 按 1280×720 设计；
# 1920×1080 截图时由截图工具整体 ×1.5。

const UI_W := 1280.0
const UI_H := 720.0
const FONT_UI := ["PingFang SC", "Hiragino Sans GB", "Noto Sans CJK SC",
		"Microsoft YaHei", "Sans-Serif"]
const FONT_DISPLAY := ["Songti SC", "STSong", "Noto Serif CJK SC", "Serif"]
const FONT_MONO := ["Menlo", "SF Mono", "Monaco", "Consolas", "Monospace"]

const C_TEXT := Color(0.86, 0.96, 0.93)
const C_MUTED := Color(0.56, 0.72, 0.69)
const C_ACCENT := Color(0.50, 1.0, 0.86)
const C_WARM := Color(1.0, 0.82, 0.52)
const C_DIM := Color(0.36, 0.52, 0.50)
const C_PANEL := Color(0.020, 0.050, 0.058, 0.94)
const C_LINE := Color(0.24, 0.58, 0.54, 0.38)
const GROUP_NAMES := ["A", "B", "C"]
const TARGET_COUNTS := [4, 8, 12, 16]

var main

var _ui: Control
var _panel: PanelContainer
var _stats_label: Label
var _toast_label: Label
var _desc_label: Label
var _legend_label: Label
var _hit_log_label: Label
var _pause_button: Button
var _palette_button: Button
var _direction_button: Button
var _step_buttons: Array[Button] = []
var _group_buttons: Array[Button] = []
var _count_buttons: Array[Button] = []
var _sliders: Dictionary = {}
var _value_labels: Dictionary = {}

var _font_ui: SystemFont
var _font_display: SystemFont
var _font_mono: SystemFont
var _syncing := false
var _stats_time := 0.0
var _toast_time := 0.0
var _ui_scale := 1.0


func _ready() -> void:
	layer = 10
	_build_fonts()
	_build_ui()
	set_process(true)


func setup(main_node: Node) -> void:
	main = main_node
	if not main.state_changed.is_connected(_on_state_changed):
		main.state_changed.connect(_on_state_changed)
	sync_from_main()


func _on_state_changed() -> void:
	sync_from_main()


func sync_from_main() -> void:
	if main == null or _ui == null:
		return
	_syncing = true
	var st: Dictionary = main.get_state()
	for key in _sliders:
		var slider: HSlider = _sliders[key]
		slider.set_value_no_signal(float(st["params"][key]))
		_update_value_label(key, float(st["params"][key]))
	for i in _step_buttons.size():
		_step_buttons[i].button_pressed = i == int(st["step"])
	for i in _group_buttons.size():
		_group_buttons[i].button_pressed = i + 1 == int(st["group_count"])
	for i in _count_buttons.size():
		_count_buttons[i].button_pressed = int(TARGET_COUNTS[i]) == int(st["target_count"])
	_desc_label.text = "%s：%s" % [st["step_short"], st["step_desc"]]
	var lifes: Array = st["group_lifetimes"]
	_legend_label.text = "组寿命  A %.1fs · B %.1fs · C %.1fs   ·   活动 %d 个" % [
			lifes[0], lifes[1], lifes[2], int(st["active_count"])]
	_palette_button.text = "配色 · %s" % st["palette_name"]
	_pause_button.text = "继续" if bool(st["paused"]) else "暂停"
	_direction_button.text = "方向·%s" % ("逆" if int(st["direction"]) > 0 else "顺")
	_refresh_hit_log(st)
	_syncing = false


func tick(delta: float) -> void:
	if _ui == null:
		return
	if _toast_time > 0.0:
		_toast_time -= delta
		_toast_label.modulate.a = clampf(_toast_time / 0.4, 0.0, 1.0)
		_toast_label.visible = _toast_time > 0.0
	_stats_time += delta
	if _stats_time >= 0.22 and main != null:
		_stats_time = 0.0
		var st: Dictionary = main.get_state()
		var pause_txt := " · 已暂停" if bool(st["paused"]) else ""
		_stats_label.text = "FPS %02d · 目标 %d/16%s\nθ %05.1f° · 周期 %.1fs · %s" % [
				Engine.get_frames_per_second(),
				int(st["active_count"]), pause_txt,
				float(st["angle_deg"]), float(st["period"]), st["step_short"]]
		_refresh_hit_log(st)


func _refresh_hit_log(st: Dictionary) -> void:
	if _hit_log_label == null:
		return
	var hits: Array[Dictionary] = []
	for i in st["active_indices"]:
		var t: Dictionary = st["targets"][i]
		if float(t["hit_time"]) >= 0.0:
			hits.append(t)
	hits.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["hit_time"]) > float(b["hit_time"]))
	var now := float(st["time"])
	var lines: Array[String] = []
	for k in mini(4, hits.size()):
		var t: Dictionary = hits[k]
		var age := maxf(now - float(t["hit_time"]), 0.0)
		lines.append("%s %s组  命中 %6.2fs · %4.2fs前 · 亮 %.2f" % [
				t["name"], GROUP_NAMES[int(t["group"])], float(t["hit_time"]),
				age, float(t["glow"])])
	if lines.is_empty():
		lines.append("尚无命中 · 等待扫描束扫过目标")
	_hit_log_label.text = "\n".join(lines)


func set_ui_visible(value: bool) -> void:
	if _ui != null:
		_ui.visible = value


func set_ui_scale(scale: float) -> void:
	_ui_scale = scale
	if _ui != null:
		_ui.scale = Vector2(scale, scale)


func set_stats_visible(value: bool) -> void:
	if _stats_label != null:
		_stats_label.visible = value


func show_toast(text: String) -> void:
	if _toast_label == null:
		return
	_toast_label.text = text
	_toast_label.visible = true
	_toast_label.modulate.a = 1.0
	_toast_time = 2.0


# ── UI 构建 ──────────────────────────────────────────────────────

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


func _build_ui() -> void:
	var theme := Theme.new()
	theme.default_font = _font_ui
	theme.default_font_size = 12
	theme.set_color("font_color", "Label", C_TEXT)
	theme.set_color("font_color", "Button", C_TEXT)
	theme.set_color("font_hover_color", "Button", C_ACCENT)
	theme.set_color("font_pressed_color", "Button", Color(0.9, 1.0, 0.96))
	theme.set_color("font_hover_pressed_color", "Button", Color(0.9, 1.0, 0.96))
	var normal := _button_style(Color(0.028, 0.070, 0.080, 0.92), C_LINE)
	var hover := _button_style(Color(0.050, 0.130, 0.140, 0.96), C_ACCENT)
	var pressed := _button_style(Color(0.080, 0.260, 0.235, 0.98), C_ACCENT)
	var focus := _button_style(Color(0.050, 0.130, 0.140, 0.96), C_ACCENT)
	theme.set_stylebox("normal", "Button", normal)
	theme.set_stylebox("hover", "Button", hover)
	theme.set_stylebox("pressed", "Button", pressed)
	theme.set_stylebox("hover_pressed", "Button", pressed)
	theme.set_stylebox("focus", "Button", focus)
	theme.set_stylebox("disabled", "Button", normal)
	theme.set_color("font_color", "HSlider", C_TEXT)

	_ui = Control.new()
	_ui.name = "UI"
	_ui.size = Vector2(UI_W, UI_H)
	_ui.position = Vector2.ZERO
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.theme = theme
	add_child(_ui)

	_build_title()
	_build_stats()
	_build_panel()
	_build_toast()


func _button_style(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(4)
	s.content_margin_left = 6.0
	s.content_margin_right = 6.0
	s.content_margin_top = 2.0
	s.content_margin_bottom = 2.0
	return s


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _mono_label(text: String, size: int, color: Color) -> Label:
	var l := _label(text, size, color)
	l.add_theme_font_override("font", _font_mono)
	return l


func _build_title() -> void:
	var block := VBoxContainer.new()
	block.position = Vector2(28.0, 22.0)
	block.add_theme_constant_override("separation", 2)
	block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(block)

	var over := HBoxContainer.new()
	over.add_theme_constant_override("separation", 8)
	block.add_child(over)
	var bar := ColorRect.new()
	bar.color = C_ACCENT
	bar.custom_minimum_size = Vector2(24.0, 2.0)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	over.add_child(bar)
	var kicker := _mono_label("GODOT 4.6 / CANVAS_ITEM", 10, C_ACCENT)
	over.add_child(kicker)

	var title := _label("扫描与余辉", 34, Color(0.91, 1.0, 0.96))
	title.add_theme_font_override("font", _font_display)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	title.add_theme_constant_override("shadow_offset_x", 2)
	title.add_theme_constant_override("shadow_offset_y", 2)
	block.add_child(title)

	var subtitle := _label("雷达 UV 旋转 · 角度窗口 · 命中时间 · 指数衰减", 12,
			Color(0.68, 0.86, 0.82))
	subtitle.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.65))
	subtitle.add_theme_constant_override("shadow_offset_x", 1)
	subtitle.add_theme_constant_override("shadow_offset_y", 1)
	block.add_child(subtitle)


func _build_stats() -> void:
	_stats_label = _mono_label("FPS -- · 目标 --/16\nθ ---.-° · 周期 --.-s · --",
			10, Color(0.66, 0.86, 0.82))
	_stats_label.position = Vector2(884.0, 28.0)
	_stats_label.size = Vector2(372.0, 36.0)
	_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_stats_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_stats_label.add_theme_constant_override("shadow_offset_x", 1)
	_stats_label.add_theme_constant_override("shadow_offset_y", 1)
	_ui.add_child(_stats_label)


func _build_panel() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = C_PANEL
	style.border_color = C_LINE
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.shadow_color = Color(0, 0, 0, 0.45)
	style.shadow_size = 8
	_panel = PanelContainer.new()
	_panel.position = Vector2(884.0, 84.0)
	_panel.size = Vector2(372.0, 620.0)
	_panel.add_theme_stylebox_override("panel", style)
	_ui.add_child(_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 15)
	margin.add_theme_constant_override("margin_right", 15)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 10)
	_panel.add_child(margin)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	margin.add_child(vb)

	# 标题行
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 7)
	var dot := ColorRect.new()
	dot.color = C_ACCENT
	dot.custom_minimum_size = Vector2(5.0, 5.0)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(dot)
	head.add_child(_mono_label("控制台 / CONSOLE", 10, C_ACCENT))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	head.add_child(_mono_label("SWEEP · DECAY", 9, C_DIM))
	vb.add_child(head)

	# 步骤
	vb.add_child(_section("步骤 / STEP"))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	vb.add_child(grid)
	var group := ButtonGroup.new()
	for i in 6:
		var b := Button.new()
		b.text = ["① 静止", "② 旋转", "③ 局部", "④ 命中", "⑤ 衰减", "⑥ 拖尾"][i]
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(0.0, 25.0)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 11)
		b.pressed.connect(_on_step_pressed.bind(i))
		grid.add_child(b)
		_step_buttons.append(b)

	_desc_label = _label("", 11, C_MUTED)
	_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_label.custom_minimum_size = Vector2(0.0, 44.0)
	_desc_label.add_theme_constant_override("line_spacing", 1)
	vb.add_child(_desc_label)

	vb.add_child(_divider())

	# 连续参数
	vb.add_child(_section("参数 / PARAM"))
	_add_slider(vb, "speed", "扫描速度", 0.05, 0.60, 0.01)
	_add_slider(vb, "lifetime", "余辉寿命", 0.4, 6.0, 0.1)
	_add_slider(vb, "tail_len", "拖尾长度", 0.0, 2.6, 0.05)
	_add_slider(vb, "tail_width", "拖尾宽度", 0.05, 2.5, 0.05)
	_add_slider(vb, "tail_softness", "拖尾软度", 0.1, 1.0, 0.05)
	_add_slider(vb, "beam_width", "扫描束宽", 0.015, 0.14, 0.005)

	vb.add_child(_divider())

	# 目标组 / 数量
	vb.add_child(_section("目标 / TARGET"))
	var grow := HBoxContainer.new()
	grow.add_theme_constant_override("separation", 4)
	var glabel := _label("目标组", 11, C_MUTED)
	glabel.custom_minimum_size = Vector2(52.0, 0.0)
	grow.add_child(glabel)
	var ggroup := ButtonGroup.new()
	for n in [1, 2, 3]:
		var b := Button.new()
		b.text = "%d 组" % n
		b.toggle_mode = true
		b.button_group = ggroup
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0.0, 22.0)
		b.add_theme_font_size_override("font_size", 10)
		b.pressed.connect(_on_group_pressed.bind(n))
		grow.add_child(b)
		_group_buttons.append(b)
	vb.add_child(grow)

	var crow := HBoxContainer.new()
	crow.add_theme_constant_override("separation", 4)
	var clabel := _label("目标数", 11, C_MUTED)
	clabel.custom_minimum_size = Vector2(52.0, 0.0)
	crow.add_child(clabel)
	var cgroup := ButtonGroup.new()
	for n in [4, 8, 12, 16]:
		var b := Button.new()
		b.text = str(n)
		b.toggle_mode = true
		b.button_group = cgroup
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0.0, 22.0)
		b.add_theme_font_size_override("font_size", 10)
		b.pressed.connect(_on_count_pressed.bind(n))
		crow.add_child(b)
		_count_buttons.append(b)
	vb.add_child(crow)

	_legend_label = _mono_label("组寿命  A -- · B -- · C --", 9, C_DIM)
	vb.add_child(_legend_label)

	# 配色 / 暂停 / 重置
	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 5)
	_direction_button = Button.new()
	_direction_button.text = "方向·逆"
	_direction_button.tooltip_text = "扫描方向（D）"
	_direction_button.custom_minimum_size = Vector2(70.0, 25.0)
	_direction_button.add_theme_font_size_override("font_size", 10)
	_direction_button.pressed.connect(_on_direction_pressed)
	brow.add_child(_direction_button)
	_palette_button = Button.new()
	_palette_button.text = "配色 · 青绿"
	_palette_button.custom_minimum_size = Vector2(0.0, 25.0)
	_palette_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_palette_button.add_theme_font_size_override("font_size", 10)
	_palette_button.pressed.connect(_on_palette_pressed)
	brow.add_child(_palette_button)
	_pause_button = Button.new()
	_pause_button.text = "暂停"
	_pause_button.custom_minimum_size = Vector2(62.0, 25.0)
	_pause_button.add_theme_font_size_override("font_size", 10)
	_pause_button.pressed.connect(_on_pause_pressed)
	brow.add_child(_pause_button)
	var reset_button := Button.new()
	reset_button.text = "重置"
	reset_button.custom_minimum_size = Vector2(62.0, 25.0)
	reset_button.add_theme_font_size_override("font_size", 10)
	reset_button.pressed.connect(_on_reset_pressed)
	brow.add_child(reset_button)
	vb.add_child(brow)

	vb.add_child(_divider())

	# 命中日志
	vb.add_child(_section("命中日志 / HITS"))
	_hit_log_label = _mono_label("尚无命中 · 等待扫描束扫过目标", 9, C_TEXT)
	_hit_log_label.custom_minimum_size = Vector2(0.0, 52.0)
	_hit_log_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_hit_log_label.add_theme_constant_override("line_spacing", 1)
	vb.add_child(_hit_log_label)

	var filler := Control.new()
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(filler)

	var hint := _label("空格 暂停 · R 重置 · C 配色 · D 方向 · 1–6 步骤 · H 隐藏 UI", 9, C_DIM)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(hint)


func _section(text: String) -> Label:
	var l := _mono_label(text, 9, C_ACCENT)
	l.modulate = Color(1.0, 1.0, 1.0, 0.85)
	return l


func _divider() -> ColorRect:
	var line := ColorRect.new()
	line.color = C_LINE
	line.custom_minimum_size = Vector2(0.0, 1.0)
	return line


func _add_slider(parent: VBoxContainer, key: String, label_text: String,
		minv: float, maxv: float, stepv: float) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	var l := _label(label_text, 11, C_MUTED)
	l.custom_minimum_size = Vector2(60.0, 0.0)
	row.add_child(l)
	var slider := HSlider.new()
	slider.min_value = minv
	slider.max_value = maxv
	slider.step = stepv
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size = Vector2(0.0, 18.0)
	row.add_child(slider)
	var value_label := _mono_label("", 9, C_TEXT)
	value_label.custom_minimum_size = Vector2(50.0, 0.0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value_label)
	parent.add_child(row)
	_sliders[key] = slider
	_value_labels[key] = value_label
	slider.value_changed.connect(_on_slider_changed.bind(key))


func _build_toast() -> void:
	_toast_label = _mono_label("", 11, C_ACCENT)
	_toast_label.position = Vector2(28.0, 128.0)
	_toast_label.visible = false
	_toast_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_toast_label.add_theme_constant_override("shadow_offset_x", 1)
	_toast_label.add_theme_constant_override("shadow_offset_y", 1)
	_ui.add_child(_toast_label)


# ── 回调 ────────────────────────────────────────────────────────

func _on_slider_changed(value: float, key: String) -> void:
	if _syncing or main == null:
		return
	main.set_param(key, value)
	_update_value_label(key, value)


func _update_value_label(key: String, value: float) -> void:
	var l: Label = _value_labels.get(key)
	if l == null:
		return
	match key:
		"speed":
			l.text = "%.2f/s" % value
		"lifetime":
			l.text = "%.1fs" % value
		"tail_len":
			l.text = "%.2f" % value
		"tail_width":
			l.text = "%.2f" % value
		"tail_softness":
			l.text = "%.2f" % value
		"beam_width":
			l.text = "%.1f°" % rad_to_deg(value * 2.0)


func _on_step_pressed(index: int) -> void:
	if _syncing or main == null:
		return
	main.set_step(index)


func _on_group_pressed(n: int) -> void:
	if _syncing or main == null:
		return
	main.set_group_count(n)


func _on_count_pressed(n: int) -> void:
	if _syncing or main == null:
		return
	main.set_target_count(n)


func _on_direction_pressed() -> void:
	if main == null:
		return
	main.toggle_direction()


func _on_palette_pressed() -> void:
	if main == null:
		return
	main.cycle_palette()


func _on_pause_pressed() -> void:
	if main == null:
		return
	main.toggle_pause()


func _on_reset_pressed() -> void:
	if main == null:
		return
	main.reset_demo()
	show_toast("已重置扫描、命中时间与余辉")
