extends CanvasLayer
# 中文 HUD：标题 / 目标、营地遥测、操作提示、交互提示、调试面板与夜营暗角。
# 所有控件程序化创建，无外部字体/贴图；截图脚本可用 set_capture_scale 模拟 1920 逻辑缩放。

const VIGNETTE_SHADER = preload("res://shaders/vignette.gdshader")

const CYAN := Color(0.44, 0.89, 1.0)
const WARM := Color(1.0, 0.72, 0.38)
const TEXT := Color(0.85, 0.92, 1.0)
const MUTED := Color(0.55, 0.65, 0.78)

var _root: Control
var _title_panel: PanelContainer
var _stats_panel: PanelContainer
var _help_panel: PanelContainer
var _debug_panel: PanelContainer
var _prompt_panel: PanelContainer
var _toast_panel: PanelContainer
var _objective_label: Label
var _fps_value: Label
var _dc_value: Label
var _voxel_value: Label
var _torch_value: Label
var _prompt_label: Label
var _toast_label: Label
var _debug_body: Label
var _toast_tween: Tween


func _ready() -> void:
	layer = 10
	_build_vignette()
	_root = Control.new()
	_root.name = "HudRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_build_title()
	_build_stats()
	_build_help()
	_build_prompt()
	_build_toast()
	_build_debug()
	_set_mouse_ignore(_root)


func _build_vignette() -> void:
	var rect := ColorRect.new()
	rect.name = "Vignette"
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = VIGNETTE_SHADER
	rect.material = mat
	add_child(rect)


func _build_title() -> void:
	_title_panel = _panel(CYAN)
	_title_panel.name = "TitlePanel"
	_title_panel.anchor_left = 0.0
	_title_panel.anchor_right = 0.0
	_title_panel.anchor_top = 0.0
	_title_panel.anchor_bottom = 0.0
	_title_panel.offset_left = 26.0
	_title_panel.offset_top = 22.0
	_title_panel.offset_right = 488.0
	_title_panel.offset_bottom = 126.0
	_root.add_child(_title_panel)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 13)
	_title_panel.add_child(hb)
	var bar := ColorRect.new()
	bar.custom_minimum_size = Vector2(3.0, 68.0)
	bar.color = CYAN
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(bar)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 1)
	hb.add_child(vb)
	vb.add_child(_label("体素夜营", 28, TEXT))
	vb.add_child(_label("VOXEL NIGHT CAMP · Godot 4.6 / GL Compatibility", 11, MUTED))
	_objective_label = _label("目标 · 点亮营地全部 6 支火把", 13, WARM)
	vb.add_child(_objective_label)


func _build_stats() -> void:
	_stats_panel = _panel(CYAN)
	_stats_panel.name = "StatsPanel"
	_stats_panel.anchor_left = 1.0
	_stats_panel.anchor_right = 1.0
	_stats_panel.anchor_top = 0.0
	_stats_panel.anchor_bottom = 0.0
	_stats_panel.offset_left = -298.0
	_stats_panel.offset_right = -26.0
	_stats_panel.offset_top = 22.0
	_stats_panel.offset_bottom = 172.0
	_root.add_child(_stats_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 7)
	_stats_panel.add_child(vb)
	vb.add_child(_label("营地遥测 · TELEMETRY", 12, MUTED))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 5)
	vb.add_child(grid)
	_fps_value = _stat_row(grid, "FPS")
	_dc_value = _stat_row(grid, "绘制调用 DRAW CALLS")
	_voxel_value = _stat_row(grid, "体素实例 VOXELS")
	_torch_value = _stat_row(grid, "火把 TORCHES")
	_torch_value.add_theme_color_override("font_color", WARM)


func _build_help() -> void:
	_help_panel = _panel(CYAN)
	_help_panel.name = "HelpPanel"
	_help_panel.anchor_left = 0.0
	_help_panel.anchor_right = 0.0
	_help_panel.anchor_top = 1.0
	_help_panel.anchor_bottom = 1.0
	_help_panel.offset_left = 26.0
	_help_panel.offset_right = 414.0
	_help_panel.offset_top = -178.0
	_help_panel.offset_bottom = -26.0
	_root.add_child(_help_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	_help_panel.add_child(vb)
	vb.add_child(_label("操作 · CONTROLS", 12, MUTED))
	vb.add_child(_label("WASD / 方向键   移动", 13, TEXT))
	vb.add_child(_label("Shift 冲刺    Space 跳跃", 13, TEXT))
	vb.add_child(_label("右键拖动 旋转视角    滚轮 缩放", 13, TEXT))
	vb.add_child(_label("F 点亮 / 熄灭火把    R 回到营地", 13, TEXT))
	vb.add_child(_label("H 隐藏界面    F3 调试数据", 13, TEXT))


func _build_prompt() -> void:
	_prompt_panel = _panel(WARM)
	_prompt_panel.name = "PromptPanel"
	_prompt_panel.anchor_left = 0.5
	_prompt_panel.anchor_right = 0.5
	_prompt_panel.anchor_top = 1.0
	_prompt_panel.anchor_bottom = 1.0
	_prompt_panel.offset_left = -185.0
	_prompt_panel.offset_right = 185.0
	_prompt_panel.offset_top = -164.0
	_prompt_panel.offset_bottom = -116.0
	_prompt_panel.visible = false
	_root.add_child(_prompt_panel)
	var center := CenterContainer.new()
	_prompt_panel.add_child(center)
	_prompt_label = _label("[F] 点亮火把", 18, WARM)
	center.add_child(_prompt_label)


func _build_toast() -> void:
	_toast_panel = _panel(CYAN)
	_toast_panel.name = "ToastPanel"
	_toast_panel.anchor_left = 0.5
	_toast_panel.anchor_right = 0.5
	_toast_panel.anchor_top = 0.0
	_toast_panel.anchor_bottom = 0.0
	_toast_panel.offset_left = -260.0
	_toast_panel.offset_right = 260.0
	_toast_panel.offset_top = 24.0
	_toast_panel.offset_bottom = 66.0
	_toast_panel.modulate.a = 0.0
	_toast_panel.visible = false
	_root.add_child(_toast_panel)
	var center := CenterContainer.new()
	_toast_panel.add_child(center)
	_toast_label = _label("", 16, WARM)
	center.add_child(_toast_label)


func _build_debug() -> void:
	_debug_panel = _panel(CYAN)
	_debug_panel.name = "DebugPanel"
	_debug_panel.anchor_left = 1.0
	_debug_panel.anchor_right = 1.0
	_debug_panel.anchor_top = 1.0
	_debug_panel.anchor_bottom = 1.0
	_debug_panel.offset_left = -358.0
	_debug_panel.offset_right = -26.0
	_debug_panel.offset_top = -238.0
	_debug_panel.offset_bottom = -26.0
	_debug_panel.visible = false
	_root.add_child(_debug_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	_debug_panel.add_child(vb)
	vb.add_child(_label("调试 · F3", 12, MUTED))
	_debug_body = _label("", 12, TEXT)
	vb.add_child(_debug_body)


func _panel(border: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.012, 0.027, 0.052, 0.80)
	sb.border_color = Color(border.r, border.g, border.b, 0.28)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(7)
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	sb.content_margin_top = 10.0
	sb.content_margin_bottom = 10.0
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.38)
	sb.shadow_size = 8
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.55))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _stat_row(grid: GridContainer, title: String) -> Label:
	var key := _label(title, 12, MUTED)
	key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(key)
	var value := _label("—", 15, TEXT)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(value)
	return value


func _set_mouse_ignore(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_set_mouse_ignore(child)


# ── 外部接口 ────────────────────────────────────────────────────────────────

func update_stats(fps: int, draw_calls: int, instances: int, lit: int, total: int) -> void:
	_fps_value.text = "%d" % fps
	_dc_value.text = "%d" % draw_calls
	_voxel_value.text = "%.1fk" % (float(instances) / 1000.0) if instances >= 1000 else str(instances)
	_torch_value.text = "%d / %d" % [lit, total]
	if lit >= total:
		_torch_value.add_theme_color_override("font_color", CYAN)
	else:
		_torch_value.add_theme_color_override("font_color", WARM)
	set_objective_done(lit >= total)


func set_objective_done(done: bool) -> void:
	if done:
		_objective_label.text = "目标达成 · 营地已全部点亮 ✓"
		_objective_label.add_theme_color_override("font_color", CYAN)
	else:
		_objective_label.text = "目标 · 点亮营地全部 6 支火把"
		_objective_label.add_theme_color_override("font_color", WARM)


func set_prompt(text: String) -> void:
	_prompt_label.text = text
	_prompt_panel.visible = not text.is_empty()


func toast(text: String) -> void:
	_toast_label.text = text
	_toast_panel.visible = true
	_toast_panel.modulate.a = 1.0
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(1.3)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.5)
	_toast_tween.tween_callback(func() -> void: _toast_panel.visible = false)


func update_debug(text: String) -> void:
	_debug_body.text = text


func set_debug_visible(v: bool) -> void:
	_debug_panel.visible = v


func set_stats_visible(v: bool) -> void:
	_stats_panel.visible = v


func set_ui_visible(v: bool) -> void:
	_root.visible = v


func is_ui_visible() -> bool:
	return _root.visible


func set_capture_scale(s: float) -> void:
	# 截图用：把 HUD 当作 1280×720 设计稿整体放大，避免 1920 下 UI 偏小。
	_root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_root.position = Vector2.ZERO
	_root.size = Vector2(1280.0, 720.0)
	_root.scale = Vector2(s, s)
