class_name RaceUI
extends CanvasLayer

# 中文 HUD / 开始页 / 结算页。所有控件程序化创建；字体使用系统字体回退，无外部字体/贴图。
# 设计基准 1280×720；1920×1080 截图时通过 SubViewport 的 2D 覆盖等比放大。

signal start_pressed
signal restart_pressed
signal camera_pressed
signal menu_pressed

const GOLD := Color("ffc857")
const CREAM := Color("f6e7c8")
const MUTED := Color("a99f92")
const CORAL := Color("f4735f")
const TEAL := Color("46d6c0")
const INK := Color("171220")

var scene: Node
var _font: SystemFont
var _font_bold: SystemFont
var _root: Control
var _hud: Control
var _menu: Control
var _results: Control
var _countdown: Label
var _banner_panel: PanelContainer
var _banner_label: Label
var _toast_panel: PanelContainer
var _toast_label: Label

var _clock: Label
var _rank_chip: Label
var _cp_label: Label
var _split_label: Label
var _wind_label: Label
var _speed_label: Label
var _boost_fill: ColorRect
var _boost_label: Label
var _rank_row_nodes: Array[Dictionary] = []
var _progress: RaceProgress
var _progress_pct: Label
var _minimap: RaceMiniMap
var _help: Label

var _menu_button: Button
var _results_panel: PanelContainer
var _results_title: Label
var _results_time: Label
var _split_nodes: Array[Label] = []
var _result_row_nodes: Array[Dictionary] = []
var _results_note: Label
var _finalized_note: Label
var _restart_button: Button
var _camera_button: Button

var _state: Dictionary = {}
var _sync_count := 0
var updates_enabled := true
var _countdown_value := -99
var _countdown_tween: Tween
var _map_points := PackedVector2Array()
var _cp_map_points := PackedVector2Array()
var _finish_map_point := Vector2.ZERO

func setup(scene_ref: Node) -> void:
	scene = scene_ref
	layer = 10
	_build_fonts()
	_root = Control.new()
	_root.name = "UIRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_build_hud()
	_build_menu()
	_build_results()
	_prepare_map()
	show_menu()

func _build_fonts() -> void:
	_font = SystemFont.new()
	_font.font_names = PackedStringArray([
		"PingFang SC", "Hiragino Sans GB", "Noto Sans CJK SC",
		"Microsoft YaHei", "Arial Unicode MS",
	])
	_font_bold = SystemFont.new()
	_font_bold.font_names = _font.font_names
	_font_bold.font_weight = 700

func _style(alpha: float = 0.78, border: Color = Color(0.85, 0.72, 0.45, 0.34)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.045, 0.030, 0.075, alpha)
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(10)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 12
	s.content_margin_bottom = 12
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 12
	return s

func _panel(parent: Control, pos: Vector2, panel_size: Vector2, alpha: float = 0.78) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.position = pos
	panel.size = panel_size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _style(alpha))
	parent.add_child(panel)
	return panel

func _label(text: String, font_size: int, color: Color, bold: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", _font_bold if bold else _font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.05, 0.9))
	label.add_theme_constant_override("outline_size", 2)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _button(text: String, font_size: int, primary: bool = false) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_font_override("font", _font_bold)
	button.add_theme_font_size_override("font_size", font_size)
	button.custom_minimum_size = Vector2(180, 44)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.96, 0.78, 0.34, 0.96) if primary else Color(0.07, 0.05, 0.10, 0.92)
	normal.border_color = Color(1.0, 0.86, 0.52, 0.95) if primary else Color(0.85, 0.72, 0.45, 0.35)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(9)
	normal.content_margin_left = 18
	normal.content_margin_right = 18
	normal.content_margin_top = 9
	normal.content_margin_bottom = 9
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(1.0, 0.87, 0.52, 1.0) if primary else Color(0.14, 0.10, 0.18, 0.98)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.84, 0.62, 0.24, 1.0) if primary else Color(0.20, 0.14, 0.10, 1.0)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.add_theme_color_override("font_color", INK if primary else CREAM)
	button.add_theme_color_override("font_hover_color", INK if primary else GOLD)
	return button

func _divider(parent: Control) -> void:
	var line := ColorRect.new()
	line.color = Color(0.85, 0.72, 0.45, 0.16)
	line.custom_minimum_size = Vector2(0, 1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)

# ---------------------------------------------------------------- HUD

func _build_hud() -> void:
	_hud = Control.new()
	_hud.name = "HUD"
	_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hud)

	var timer_panel := _panel(_hud, Vector2(24, 24), Vector2(268, 152))
	var timer_box := VBoxContainer.new()
	timer_box.add_theme_constant_override("separation", 2)
	timer_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	timer_panel.add_child(timer_box)
	timer_box.add_child(_label("滚珠冲刺", 20, GOLD, true))
	timer_box.add_child(_label("暮光峡谷 · 下坡竞速", 11, MUTED))
	_divider(timer_box)
	_clock = _label("0:00.0", 32, CREAM, true)
	timer_box.add_child(_clock)
	var cp_row := HBoxContainer.new()
	cp_row.add_theme_constant_override("separation", 12)
	timer_box.add_child(cp_row)
	_cp_label = _label("检查点 0 / 3", 12, TEAL)
	cp_row.add_child(_cp_label)
	_rank_chip = _label("名次 1 / 4", 12, GOLD)
	cp_row.add_child(_rank_chip)
	_split_label = _label("分段 —", 11, MUTED)
	timer_box.add_child(_split_label)
	_wind_label = _label("", 12, CORAL)
	timer_box.add_child(_wind_label)
	_wind_label.visible = false

	var rank_panel := _panel(_hud, Vector2(1008, 24), Vector2(248, 178))
	var rank_box := VBoxContainer.new()
	rank_box.add_theme_constant_override("separation", 3)
	rank_panel.add_child(rank_box)
	rank_box.add_child(_label("实时排名", 12, MUTED))
	for i in 4:
		var row_panel := PanelContainer.new()
		row_panel.custom_minimum_size = Vector2(0, 30)
		row_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var row_style := StyleBoxFlat.new()
		row_style.bg_color = Color(0, 0, 0, 0)
		row_style.set_corner_radius_all(6)
		row_style.content_margin_left = 6
		row_style.content_margin_right = 6
		row_panel.add_theme_stylebox_override("panel", row_style)
		rank_box.add_child(row_panel)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 7)
		row_panel.add_child(row)
		var pos := _label("1", 15, GOLD, true)
		pos.custom_minimum_size = Vector2(16, 0)
		row.add_child(pos)
		var dot := ColorRect.new()
		dot.custom_minimum_size = Vector2(10, 10)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.color = CORAL
		row.add_child(dot)
		var name_label := _label("琥珀", 13, CREAM)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		var gap := _label("", 11, MUTED)
		gap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(gap)
		_rank_row_nodes.append({"panel": row_panel, "style": row_style, "pos": pos, "dot": dot, "name": name_label, "gap": gap})

	var speed_panel := _panel(_hud, Vector2(24, 586), Vector2(250, 110))
	var speed_box := VBoxContainer.new()
	speed_box.add_theme_constant_override("separation", 0)
	speed_panel.add_child(speed_box)
	var speed_head := HBoxContainer.new()
	speed_head.add_child(_label("速度", 11, MUTED))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	speed_head.add_child(spacer)
	speed_head.add_child(_label("km/h", 11, MUTED))
	speed_box.add_child(speed_head)
	_speed_label = _label("0", 46, CREAM, true)
	speed_box.add_child(_speed_label)
	var boost_row := HBoxContainer.new()
	boost_row.add_theme_constant_override("separation", 8)
	boost_row.add_child(_label("加速", 11, MUTED))
	var boost_bg := ColorRect.new()
	boost_bg.color = Color(0.08, 0.06, 0.12, 0.9)
	boost_bg.custom_minimum_size = Vector2(140, 7)
	boost_bg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	boost_row.add_child(boost_bg)
	var boost_fill := ColorRect.new()
	boost_fill.color = Color(0.27, 0.84, 0.75, 0.7)
	boost_fill.position = Vector2(0, 0)
	boost_fill.size = Vector2(35, 7)
	boost_bg.add_child(boost_fill)
	_boost_fill = boost_fill
	_boost_label = _label("", 11, GOLD)
	boost_row.add_child(_boost_label)
	speed_box.add_child(boost_row)

	var progress_panel := _panel(_hud, Vector2(320, 628), Vector2(640, 68))
	var progress_box := VBoxContainer.new()
	progress_box.add_theme_constant_override("separation", 1)
	progress_panel.add_child(progress_box)
	var progress_head := HBoxContainer.new()
	progress_head.add_child(_label("进度", 11, MUTED))
	var pspacer := Control.new()
	pspacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	progress_head.add_child(pspacer)
	_progress_pct = _label("0%", 12, GOLD)
	progress_head.add_child(_progress_pct)
	progress_box.add_child(progress_head)
	_progress = RaceProgress.new()
	_progress.custom_minimum_size = Vector2(608, 26)
	progress_box.add_child(_progress)
	_help = _label("A/D 转向 · W 加速 · S 刹车 · 空格 跳跃 · C 视角 · R 重置", 10, MUTED)
	progress_box.add_child(_help)

	var minimap_panel := _panel(_hud, Vector2(1048, 548), Vector2(208, 148))
	var minimap_box := VBoxContainer.new()
	minimap_box.add_theme_constant_override("separation", 2)
	minimap_panel.add_child(minimap_box)
	minimap_box.add_child(_label("小地图 · 赛道 1.86 km", 10, MUTED))
	_minimap = RaceMiniMap.new()
	_minimap.custom_minimum_size = Vector2(176, 108)
	minimap_box.add_child(_minimap)

	_countdown = _label("3", 108, GOLD, true)
	_countdown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_countdown.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_countdown.position = Vector2(490, 230)
	_countdown.size = Vector2(300, 180)
	_countdown.add_theme_constant_override("outline_size", 10)
	_countdown.visible = false
	_hud.add_child(_countdown)

	_banner_panel = PanelContainer.new()
	_banner_panel.position = Vector2(440, 96)
	_banner_panel.size = Vector2(400, 38)
	_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_panel.add_theme_stylebox_override("panel", _style(0.82, Color(1.0, 0.55, 0.42, 0.5)))
	_hud.add_child(_banner_panel)
	_banner_label = _label("侧风来袭 →", 15, GOLD, true)
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner_panel.add_child(_banner_label)
	_banner_panel.visible = false

	_toast_panel = PanelContainer.new()
	_toast_panel.position = Vector2(450, 536)
	_toast_panel.size = Vector2(380, 36)
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.add_theme_stylebox_override("panel", _style(0.84, Color(0.27, 0.84, 0.75, 0.45)))
	_hud.add_child(_toast_panel)
	_toast_label = _label("检查点 1 · 0:30.1", 14, TEAL, true)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_panel.add_child(_toast_label)
	_toast_panel.visible = false

# ---------------------------------------------------------------- menu

func _build_menu() -> void:
	_menu = Control.new()
	_menu.name = "Menu"
	_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_menu)

	var dim := ColorRect.new()
	dim.color = Color(0.015, 0.010, 0.03, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu.add_child(dim)

	var panel := PanelContainer.new()
	panel.position = Vector2(298, 86)
	panel.size = Vector2(684, 548)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.add_theme_stylebox_override("panel", _style(0.90, Color(0.95, 0.78, 0.42, 0.4)))
	_menu.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 9)
	panel.add_child(box)

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 12)
	box.add_child(title_row)
	title_row.add_child(_label("滚珠冲刺", 52, GOLD, true))
	var title_sub := _label("ROLLING RUSH", 14, TEAL, true)
	title_sub.size_flags_vertical = Control.SIZE_SHRINK_END
	title_row.add_child(title_sub)
	box.add_child(_label("暮光峡谷 · 原创低模弹珠下坡竞速", 15, CREAM, true))
	_divider(box)
	var desc := _label("4 颗弹珠沿一条 1.86 km 的蛇形峡谷赛道冲下：压加速带、躲滚石、顶住侧风，穿过 3 个检查点，先到终点者胜。", 13, MUTED)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(620, 38)
	box.add_child(desc)
	var controls := GridContainer.new()
	controls.columns = 2
	controls.add_theme_constant_override("h_separation", 28)
	controls.add_theme_constant_override("v_separation", 6)
	box.add_child(controls)
	for pair in [
		["A / D", "左右转向"], ["W", "加速 / 俯冲"],
		["S", "刹车"], ["空格", "跳跃"],
		["C", "追尾 / 高空视角"], ["R", "回到检查点"],
	]:
		var cell := HBoxContainer.new()
		cell.add_theme_constant_override("separation", 8)
		cell.add_child(_label(pair[0], 14, GOLD, true))
		var key_label := _label(pair[1], 13, CREAM)
		key_label.custom_minimum_size = Vector2(178, 0)
		cell.add_child(key_label)
		controls.add_child(cell)
	var tip := _label("变数：8 条加速带 · 8 颗摆滚石 · 随机侧风 · AI 间歇冲刺。领先也要守住线路。", 12, CORAL)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size = Vector2(620, 34)
	box.add_child(tip)
	var start_center := CenterContainer.new()
	start_center.custom_minimum_size = Vector2(0, 58)
	box.add_child(start_center)
	_menu_button = _button("开始比赛 · Enter", 19, true)
	_menu_button.custom_minimum_size = Vector2(300, 50)
	_menu_button.pressed.connect(func() -> void: start_pressed.emit())
	start_center.add_child(_menu_button)
	var footer := _label("按 Enter / 空格 开始 · 原创程序化赛道与 UI · Godot 4.6", 11, MUTED)
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(footer)

# ---------------------------------------------------------------- results

func _build_results() -> void:
	_results = Control.new()
	_results.name = "Results"
	_results.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_results.mouse_filter = Control.MOUSE_FILTER_STOP
	_results.visible = false
	_root.add_child(_results)
	var dim := ColorRect.new()
	dim.color = Color(0.010, 0.006, 0.02, 0.60)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_results.add_child(dim)
	_results_panel = PanelContainer.new()
	_results_panel.position = Vector2(310, 100)
	_results_panel.size = Vector2(660, 520)
	_results_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_results_panel.add_theme_stylebox_override("panel", _style(0.94, Color(0.95, 0.78, 0.42, 0.45)))
	_results.add_child(_results_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_results_panel.add_child(box)
	_results_title = _label("第 1 名", 44, GOLD, true)
	_results_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_results_title)
	_results_time = _label("完赛 · 0:00.0", 18, CREAM)
	_results_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_results_time)
	var splits_row := HBoxContainer.new()
	splits_row.add_theme_constant_override("separation", 8)
	splits_row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(splits_row)
	for i in 3:
		var chip := PanelContainer.new()
		var chip_style := StyleBoxFlat.new()
		chip_style.bg_color = Color(0.08, 0.06, 0.12, 0.85)
		chip_style.border_color = Color(0.27, 0.84, 0.75, 0.35)
		chip_style.set_border_width_all(1)
		chip_style.set_corner_radius_all(7)
		chip_style.content_margin_left = 12
		chip_style.content_margin_right = 12
		chip_style.content_margin_top = 5
		chip_style.content_margin_bottom = 5
		chip.add_theme_stylebox_override("panel", chip_style)
		splits_row.add_child(chip)
		var sl := _label("CP%d —" % (i + 1), 12, TEAL)
		chip.add_child(sl)
		_split_nodes.append(sl)
	_divider(box)
	for i in 4:
		var row_panel := PanelContainer.new()
		row_panel.custom_minimum_size = Vector2(0, 34)
		row_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rs := StyleBoxFlat.new()
		rs.bg_color = Color(0, 0, 0, 0)
		rs.set_corner_radius_all(6)
		rs.content_margin_left = 8
		rs.content_margin_right = 8
		row_panel.add_theme_stylebox_override("panel", rs)
		box.add_child(row_panel)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 9)
		row_panel.add_child(row)
		var pos := _label("1", 17, GOLD, true)
		pos.custom_minimum_size = Vector2(22, 0)
		row.add_child(pos)
		var dot := ColorRect.new()
		dot.custom_minimum_size = Vector2(11, 11)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(dot)
		var name_label := _label("你", 14, CREAM)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		var time_label := _label("0:00.0", 14, CREAM)
		time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(time_label)
		_result_row_nodes.append({"panel": row_panel, "style": rs, "pos": pos, "dot": dot, "name": name_label, "time": time_label})
	_results_note = _label("未完赛的选手按完成百分比结算", 11, MUTED)
	_results_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_results_note)
	_finalized_note = _label("", 11, TEAL)
	_finalized_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_finalized_note)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 14)
	box.add_child(buttons)
	_restart_button = _button("再来一局 · Enter", 16, true)
	_restart_button.custom_minimum_size = Vector2(220, 44)
	_restart_button.pressed.connect(func() -> void: restart_pressed.emit())
	buttons.add_child(_restart_button)
	_camera_button = _button("返回起点", 15, false)
	_camera_button.custom_minimum_size = Vector2(160, 44)
	_camera_button.pressed.connect(func() -> void: menu_pressed.emit())
	buttons.add_child(_camera_button)
	var footer := _label("本局变数：8 加速带 · 8 摆滚石 · 侧风 · AI 冲刺", 11, MUTED)
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(footer)

# ---------------------------------------------------------------- map & sync

func _prepare_map() -> void:
	if scene == null or scene.track == null:
		return
	var track: RaceTrack = scene.track
	var pts := PackedVector2Array()
	var step := maxi(int(track.positions.size() / 220), 1)
	var i := 0
	while i < track.positions.size():
		var p: Vector3 = track.positions[i]
		pts.append(Vector2(-p.z, p.x))
		i += step
	var cps := PackedVector2Array()
	for cp in track.checkpoints:
		var p := track.point_at(cp, 0.0)
		cps.append(Vector2(-p.z, p.x))
	var fin_p := track.point_at(track.finish_s, 0.0)
	_map_points = pts
	_cp_map_points = cps
	_finish_map_point = Vector2(-fin_p.z, fin_p.x)
	_minimap.set_track(_map_points, _cp_map_points, _finish_map_point)

func show_menu() -> void:
	_menu.visible = true
	_results.visible = false
	_hud.visible = false
	_countdown.visible = false
	if _menu_button != null:
		_menu_button.grab_focus()

func on_race_started() -> void:
	_menu.visible = false
	_results.visible = false
	_hud.visible = true
	_countdown_value = -99
	_countdown.visible = false
	_banner_panel.visible = false
	_toast_panel.visible = false
	if _menu_button != null:
		_menu_button.release_focus()

func show_results() -> void:
	_results.visible = true
	_hud.visible = true
	_countdown.visible = false
	_finalized_note.text = ""

func on_countdown(remaining: float) -> void:
	var value := int(ceil(remaining))
	if value == _countdown_value:
		return
	_countdown_value = value
	_hud.visible = true
	_countdown.visible = value > 0
	_countdown.text = str(maxi(value, 1))
	_pop_countdown()

func on_countdown_finished() -> void:
	_countdown.visible = true
	_countdown.text = "冲！"
	_pop_countdown()
	if _countdown_tween != null:
		_countdown_tween.kill()
	_countdown_tween = create_tween()
	_countdown_tween.tween_interval(0.75)
	_countdown_tween.tween_callback(func() -> void: _countdown.visible = false)

func _pop_countdown() -> void:
	_countdown.pivot_offset = _countdown.size * 0.5
	_countdown.scale = Vector2(1.45, 1.45)
	if _countdown_tween != null:
		_countdown_tween.kill()
	_countdown_tween = create_tween()
	_countdown_tween.tween_property(_countdown, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func banner(text: String, _duration: float) -> void:
	if text.is_empty():
		_banner_panel.visible = false
		return
	_banner_label.text = text
	_banner_panel.visible = true

func toast(text: String, _duration: float) -> void:
	if text.is_empty():
		_toast_panel.visible = false
		return
	_toast_label.text = text
	_toast_panel.visible = true

func on_wind(_dir: float) -> void:
	pass

func on_burst(_name: String) -> void:
	pass

func on_checkpoint(_index: int, _split: float) -> void:
	pass

func on_oob(_racer) -> void:
	pass

func on_racer_finished(_racer) -> void:
	pass

func set_results_finalized(value: bool) -> void:
	if _finalized_note != null:
		_finalized_note.text = "成绩已结算" if value else ""

func _set_label(label: Label, text: String) -> void:
	if label.text != text:
		label.text = text

func _set_color(label: Label, color: Color) -> void:
	if label.get_theme_color("font_color") != color:
		label.add_theme_color_override("font_color", color)

func sync_state(data: Dictionary) -> void:
	_state = data
	if _hud == null or not updates_enabled:
		return
	_sync_count += 1
	var phase: int = int(data.get("phase", 0))
	_hud.visible = phase != 0
	if phase == 0:
		return
	var rt: float = float(data.get("race_time", 0.0))
	var show_time := rt
	if bool(data.get("player_finished", false)):
		show_time = float(data.get("player_finish_time", rt))
	_set_label(_clock, _fmt(show_time))
	var cp: int = int(data.get("player_checkpoint", 0))
	_set_label(_cp_label, "检查点 %d / 3" % cp)
	var rank: int = int(data.get("player_rank", 1))
	_set_label(_rank_chip, "名次 %d / 4" % rank)
	var splits: Array = data.get("player_splits", [])
	if splits.is_empty():
		_set_label(_split_label, "分段 —")
	else:
		_set_label(_split_label, "最后分段 · " + _fmt(float(splits[splits.size() - 1])))
	var wind: float = float(data.get("wind", 0.0))
	if absf(wind) > 0.1:
		_wind_label.visible = true
		_set_label(_wind_label, "侧风 " + ("→" if wind > 0.0 else "←"))
	else:
		_wind_label.visible = false
	_set_label(_speed_label, str(int(round(float(data.get("player_speed", 0.0))))))
	var boosting := bool(data.get("player_boost", false))
	var boost_col := GOLD if boosting else Color(0.27, 0.84, 0.75, 0.6)
	if _boost_fill.color != boost_col:
		_boost_fill.color = boost_col
	var boost_size := Vector2(140.0 if boosting else 34.0, 7.0)
	if _boost_fill.size != boost_size:
		_boost_fill.size = boost_size
	_set_label(_boost_label, "加速中" if boosting else "")
	var frac: float = float(data.get("player_fraction", 0.0))
	_set_label(_progress_pct, "%d%%" % int(round(frac * 100.0)))
	var cps: Array = data.get("checkpoints", [])
	var fin_s: float = maxf(float(data.get("finish_s", 1.0)), 1.0)
	var cp_fracs: Array[float] = []
	for c in cps:
		cp_fracs.append(float(c) / fin_s)
	var rows: Array = data.get("rows", [])
	var progress_rows: Array[Dictionary] = []
	var map_rows: Array[Dictionary] = []
	for row in rows:
		progress_rows.append({
			"fraction": float(row.get("fraction", 0.0)),
			"color": row.get("color", CREAM),
			"player": bool(row.get("player", false)),
		})
		map_rows.append({
			"map": row.get("map", Vector2.ZERO),
			"color": row.get("color", CREAM),
			"player": bool(row.get("player", false)),
		})
	# 错峰更新：进度/排名 5 Hz，小地图/横幅 5 Hz，计时/速度 10 Hz。
	var even := _sync_count % 2 == 0
	if even:
		_progress.set_data(frac, cp_fracs, progress_rows)
		_update_rank_rows(rows)
	else:
		_minimap.set_markers(map_rows)
		var banner_text: String = String(data.get("banner", ""))
		var banner_visible := not banner_text.is_empty()
		if _banner_panel.visible != banner_visible:
			_banner_panel.visible = banner_visible
		if banner_visible:
			_set_label(_banner_label, banner_text)
		var toast_text: String = String(data.get("toast", ""))
		var toast_visible := not toast_text.is_empty()
		if _toast_panel.visible != toast_visible:
			_toast_panel.visible = toast_visible
		if toast_visible:
			_set_label(_toast_label, toast_text)
	if phase == 3 and _results.visible:
		_update_results(data, rows)

func _update_rank_rows(rows: Array) -> void:
	for i in _rank_row_nodes.size():
		var nodes: Dictionary = _rank_row_nodes[i]
		if i >= rows.size():
			(nodes["panel"] as Control).visible = false
			continue
		var row: Dictionary = rows[i]
		(nodes["panel"] as Control).visible = true
		_set_label(nodes["pos"] as Label, str(int(row.get("rank", i + 1))))
		var dot_col: Color = row.get("color", CREAM)
		if (nodes["dot"] as ColorRect).color != dot_col:
			(nodes["dot"] as ColorRect).color = dot_col
		_set_label(nodes["name"] as Label, String(row.get("name", "?")))
		var is_player := bool(row.get("player", false))
		var style: StyleBoxFlat = nodes["style"]
		var bg := Color(1.0, 0.78, 0.34, 0.14) if is_player else Color(0, 0, 0, 0)
		if style.bg_color != bg:
			style.bg_color = bg
		var font_col := GOLD if is_player else CREAM
		if nodes.get("last_font", Color(-1, 0, 0, 0)) != font_col:
			(nodes["name"] as Label).add_theme_color_override("font_color", font_col)
			nodes["last_font"] = font_col
		var gap: Label = nodes["gap"]
		if is_player:
			_set_label(gap, "你")
			if nodes.get("last_gap_font", Color(-1, 0, 0, 0)) != GOLD:
				gap.add_theme_color_override("font_color", GOLD)
				nodes["last_gap_font"] = GOLD
		elif bool(row.get("finished", false)):
			_set_label(gap, _fmt(float(row.get("time", 0.0))))
			if nodes.get("last_gap_font", Color(-1, 0, 0, 0)) != MUTED:
				gap.add_theme_color_override("font_color", MUTED)
				nodes["last_gap_font"] = MUTED
		else:
			var delta := float(row.get("progress", 0.0)) - float(_state.get("player_s", 0.0))
			_set_label(gap, "%+d m" % int(delta))
			var gap_col := CORAL if delta > 0.0 else MUTED
			if nodes.get("last_gap_font", Color(-1, 0, 0, 0)) != gap_col:
				gap.add_theme_color_override("font_color", gap_col)
				nodes["last_gap_font"] = gap_col

func _update_results(data: Dictionary, rows: Array) -> void:
	var rank: int = int(data.get("player_rank", 4))
	_results_title.text = "冠军！" if rank == 1 else "第 %d 名" % rank
	_results_title.add_theme_color_override("font_color", GOLD if rank == 1 else CREAM)
	_results_time.text = "完赛 · " + _fmt(float(data.get("player_finish_time", 0.0)))
	var splits: Array = data.get("player_splits", [])
	for i in _split_nodes.size():
		if i < splits.size():
			_split_nodes[i].text = "CP%d %s" % [i + 1, _fmt(float(splits[i]))]
		else:
			_split_nodes[i].text = "CP%d —" % (i + 1)
	for i in _result_row_nodes.size():
		var nodes: Dictionary = _result_row_nodes[i]
		if i >= rows.size():
			(nodes["panel"] as Control).visible = false
			continue
		var row: Dictionary = rows[i]
		(nodes["panel"] as Control).visible = true
		(nodes["pos"] as Label).text = str(int(row.get("rank", i + 1)))
		(nodes["dot"] as ColorRect).color = row.get("color", CREAM)
		(nodes["name"] as Label).text = String(row.get("name", "?"))
		var is_player := bool(row.get("player", false))
		var style: StyleBoxFlat = nodes["style"]
		style.bg_color = Color(1.0, 0.78, 0.34, 0.14) if is_player else Color(0, 0, 0, 0)
		(nodes["name"] as Label).add_theme_color_override("font_color", GOLD if is_player else CREAM)
		var time_label: Label = nodes["time"]
		if bool(row.get("finished", false)):
			time_label.text = _fmt(float(row.get("time", 0.0)))
			time_label.add_theme_color_override("font_color", CREAM if not is_player else GOLD)
		else:
			time_label.text = "未完赛 · %d%%" % int(round(float(row.get("fraction", 0.0)) * 100.0))
			time_label.add_theme_color_override("font_color", MUTED)
	_finalized_note.text = "成绩已结算" if bool(data.get("finalized", false)) else "等待其他选手冲线…"

func _fmt(seconds: float) -> String:
	if scene != null and scene.has_method("format_time"):
		return String(scene.call("format_time", seconds))
	var t := maxf(seconds, 0.0)
	return "%d:%02d.%d" % [int(t / 60.0), int(t) % 60, int((t - floor(t)) * 10.0)]

func set_capture_scale(scale: float) -> void:
	if _root != null:
		_root.scale = Vector2(scale, scale)
