extends CanvasLayer

## 纸感中文 HUD：左上标题卡、底部视角胶囊、右下操作/性能卡、可隐藏。
## 全部 UI 由代码绘制，无外部字体/图片（中文走系统字体回退）。

signal view_selected(index: int)
signal auto_toggled(enabled: bool)

const C_INK := Color("453a32")
const C_INK_SOFT := Color("6b5a4c")
const C_PAPER := Color("f5ead5")
const C_PAPER_DARK := Color("ebdcc0")
const C_ACCENT := Color("c16a52")

var root: Control
var _stats_label: Label
var _caption_panel: PanelContainer
var _caption_label: Label
var _auto_button: Button
var _view_buttons: Array[Button] = []


func _ready() -> void:
	layer = 10
	root = Control.new()
	root.name = "HUDRoot"
	root.position = Vector2.ZERO
	root.size = Vector2(1280, 720)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_build_title()
	_build_views()
	_build_help()
	_build_caption()
	set_caption("")


func _panel_style(bg: Color, border: Color, radius: int = 14, shadow := true) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	if shadow:
		sb.shadow_color = Color(0.27, 0.21, 0.17, 0.16)
		sb.shadow_size = 7
		sb.shadow_offset = Vector2(2, 4)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 9
	sb.content_margin_bottom = 9
	return sb


func _btn_style(bg: Color, border: Color, radius := 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 13
	sb.content_margin_right = 13
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _build_title() -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(22, 20)
	panel.add_theme_stylebox_override("panel", _panel_style(Color(0.96, 0.92, 0.84, 0.96), Color(0.27, 0.21, 0.17, 0.85)))
	root.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)
	var logo := TownLogo.new()
	logo.custom_minimum_size = Vector2(50, 50)
	row.add_child(logo)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", -1)
	row.add_child(col)
	col.add_child(_label("纸屿钟楼", 24, C_INK))
	col.add_child(_label("PAPER ISLE TOWN", 10, C_INK_SOFT))
	col.add_child(_label("手绘低模小镇 · 原创程序化", 11, C_INK_SOFT))


func _build_views() -> void:
	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -300
	panel.offset_right = 300
	panel.offset_top = -78
	panel.offset_bottom = -22
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.add_theme_stylebox_override("panel", _panel_style(Color(0.96, 0.92, 0.84, 0.96), Color(0.27, 0.21, 0.17, 0.85)))
	root.add_child(panel)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 7)
	panel.add_child(row)
	var names := ["全景", "钟楼", "喷泉", "溪桥"]
	for i in names.size():
		var b := Button.new()
		b.text = names[i]
		b.custom_minimum_size = Vector2(74, 32)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 15)
		b.add_theme_color_override("font_color", C_INK)
		b.add_theme_color_override("font_hover_color", C_INK)
		b.add_theme_color_override("font_pressed_color", C_PAPER)
		b.add_theme_stylebox_override("normal", _btn_style(Color(0.93, 0.88, 0.78), Color(0.27, 0.21, 0.17, 0.55)))
		b.add_theme_stylebox_override("hover", _btn_style(Color(0.98, 0.94, 0.86), Color(0.27, 0.21, 0.17, 0.85)))
		b.add_theme_stylebox_override("pressed", _btn_style(C_ACCENT, C_INK))
		b.add_theme_stylebox_override("focus", _btn_style(Color(0, 0, 0, 0), Color(0, 0, 0, 0)))
		b.pressed.connect(_on_view.bind(i))
		row.add_child(b)
		_view_buttons.append(b)
	var sep := VSeparator.new()
	sep.add_theme_constant_override("separation", 2)
	row.add_child(sep)
	_auto_button = Button.new()
	_auto_button.text = "自动环绕"
	_auto_button.toggle_mode = true
	_auto_button.custom_minimum_size = Vector2(96, 32)
	_auto_button.focus_mode = Control.FOCUS_NONE
	_auto_button.add_theme_font_size_override("font_size", 14)
	_auto_button.add_theme_color_override("font_color", C_INK)
	_auto_button.add_theme_color_override("font_hover_color", C_INK)
	_auto_button.add_theme_color_override("font_pressed_color", C_PAPER)
	_auto_button.add_theme_stylebox_override("normal", _btn_style(Color(0.93, 0.88, 0.78), Color(0.27, 0.21, 0.17, 0.55)))
	_auto_button.add_theme_stylebox_override("hover", _btn_style(Color(0.98, 0.94, 0.86), Color(0.27, 0.21, 0.17, 0.85)))
	_auto_button.add_theme_stylebox_override("pressed", _btn_style(C_ACCENT, C_INK))
	_auto_button.toggled.connect(_on_auto)
	row.add_child(_auto_button)


func _build_help() -> void:
	var panel := PanelContainer.new()
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -246
	panel.offset_right = -22
	panel.offset_top = -252
	panel.offset_bottom = -100
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.add_theme_stylebox_override("panel", _panel_style(Color(0.96, 0.92, 0.84, 0.92), Color(0.27, 0.21, 0.17, 0.5), 12))
	root.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	panel.add_child(col)
	col.add_child(_label("操作", 12, C_INK))
	for line in ["拖拽 · 环绕 / 俯仰", "滚轮 · 缩放", "右键拖拽 · 平移", "空格 · 自动环绕", "1–4 · 视角预设", "H · 隐藏界面　R · 复位"]:
		col.add_child(_label(line, 11, C_INK_SOFT))
	_stats_label = _label("FPS -- · -- draws", 11, C_INK_SOFT)
	col.add_child(_stats_label)


func _build_caption() -> void:
	_caption_panel = PanelContainer.new()
	_caption_panel.anchor_left = 0.5
	_caption_panel.anchor_right = 0.5
	_caption_panel.anchor_top = 1.0
	_caption_panel.anchor_bottom = 1.0
	_caption_panel.offset_left = -330
	_caption_panel.offset_right = 330
	_caption_panel.offset_top = -128
	_caption_panel.offset_bottom = -92
	_caption_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_caption_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_caption_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.96, 0.92, 0.84, 0.92), Color(0.27, 0.21, 0.17, 0.35), 16))
	root.add_child(_caption_panel)
	_caption_label = _label("", 14, C_INK)
	_caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption_panel.add_child(_caption_label)
	_caption_panel.visible = false


func _on_view(index: int) -> void:
	view_selected.emit(index)


func _on_auto(pressed: bool) -> void:
	auto_toggled.emit(pressed)


func set_auto_state(value: bool) -> void:
	if _auto_button:
		_auto_button.set_pressed_no_signal(value)


func set_stats(fps: int, draws: int, tris: int) -> void:
	if _stats_label:
		_stats_label.text = "FPS %d · %d draws · %dk tris" % [fps, draws, int(tris / 1000.0)]


func set_caption(text: String) -> void:
	if _caption_panel == null:
		return
	_caption_label.text = text
	_caption_panel.visible = text != ""


func set_hud_scale(s: float) -> void:
	if root:
		root.scale = Vector2(s, s)


func set_ui_visible(v: bool) -> void:
	if root:
		root.visible = v


class TownLogo extends Control:
	func _draw() -> void:
		var ink := Color("453a32")
		var accent := Color("c16a52")
		var paper := Color("f5ead5")
		var w := size.x
		var h := size.y
		draw_rect(Rect2(1, 1, w - 2, h - 2), paper, true)
		draw_rect(Rect2(1, 1, w - 2, h - 2), ink, false, 1.6)
		# 太阳
		draw_circle(Vector2(w * 0.78, h * 0.26), w * 0.075, accent)
		draw_arc(Vector2(w * 0.78, h * 0.26), w * 0.10, 0.0, TAU, 20, ink, 1.0)
		# 岛
		var island := PackedVector2Array([
			Vector2(w * 0.12, h * 0.72), Vector2(w * 0.24, h * 0.66), Vector2(w * 0.50, h * 0.64),
			Vector2(w * 0.76, h * 0.68), Vector2(w * 0.88, h * 0.75), Vector2(w * 0.62, h * 0.84),
			Vector2(w * 0.34, h * 0.84),
		])
		draw_colored_polygon(island, Color("a9c083"))
		var outline := island.duplicate()
		outline.append(island[0])
		draw_polyline(outline, ink, 1.6)
		# 钟楼
		draw_rect(Rect2(w * 0.42, h * 0.30, w * 0.14, h * 0.34), Color("f0e0c2"), true)
		draw_rect(Rect2(w * 0.42, h * 0.30, w * 0.14, h * 0.34), ink, false, 1.4)
		draw_colored_polygon(PackedVector2Array([
			Vector2(w * 0.38, h * 0.30), Vector2(w * 0.49, h * 0.16), Vector2(w * 0.60, h * 0.30),
		]), Color("7b90a5"))
		draw_polyline(PackedVector2Array([
			Vector2(w * 0.38, h * 0.30), Vector2(w * 0.49, h * 0.16), Vector2(w * 0.60, h * 0.30), Vector2(w * 0.38, h * 0.30),
		]), ink, 1.4)
		draw_circle(Vector2(w * 0.49, h * 0.40), w * 0.025, accent)
		# 小屋
		draw_rect(Rect2(w * 0.18, h * 0.55, w * 0.13, h * 0.10), Color("efcdaa"), true)
		draw_colored_polygon(PackedVector2Array([
			Vector2(w * 0.16, h * 0.55), Vector2(w * 0.245, h * 0.48), Vector2(w * 0.33, h * 0.55),
		]), accent)
		draw_line(Vector2(w * 0.16, h * 0.55), Vector2(w * 0.245, h * 0.48), ink, 1.2)
		draw_line(Vector2(w * 0.245, h * 0.48), Vector2(w * 0.33, h * 0.55), ink, 1.2)
		draw_rect(Rect2(w * 0.18, h * 0.55, w * 0.13, h * 0.10), ink, false, 1.1)
		draw_rect(Rect2(w * 0.225, h * 0.59, w * 0.035, h * 0.06), ink, true)
		# 树
		draw_line(Vector2(w * 0.74, h * 0.72), Vector2(w * 0.74, h * 0.62), ink, 1.4)
		draw_circle(Vector2(w * 0.74, h * 0.58), w * 0.065, Color("86a866"))
		draw_arc(Vector2(w * 0.74, h * 0.58), w * 0.065, 0.0, TAU, 22, ink, 1.0)
