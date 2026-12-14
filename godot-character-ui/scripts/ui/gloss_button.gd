class_name GlossButton
extends Control

# Glossy rounded button used for 官职 / 升级 / 使用 / 重置属性 / popup tabs and
# the 取消方案 / 确认方案 buttons. Visuals: GradientRect (rounded shader) +
# outlined Label. Hover only brightens (no scale) so the F1 geometry report
# reads the same rect in every state.

signal pressed
signal hover_changed(hovered: bool)

enum Kind { BLUE, GOLD, CYAN, IDLE, DARK }

var kind: int = Kind.BLUE
var disabled: bool = false
var _hovered: bool = false
var _down: bool = false
var _bg: GradientRect
var _label: Label
var _glow: TextureRect
var _font_size: int = 22
var _radius: float = 9.0
var _outline: int = 3


func setup(text: String, p_kind: int, size_px: Vector2, font_size: int = 22, radius: float = 9.0) -> GlossButton:
	kind = p_kind
	_font_size = font_size
	_radius = radius
	size = size_px
	custom_minimum_size = size_px
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_glow = TextureRect.new()
	_glow.texture = ThemeKit.ui_tex("glow")
	_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_glow.stretch_mode = TextureRect.STRETCH_SCALE
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_glow)
	_bg = GradientRect.new()
	add_child(_bg)
	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_label)
	_apply(text)
	_sync()
	mouse_entered.connect(_on_enter)
	mouse_exited.connect(_on_exit)
	return self


func set_text(text: String) -> void:
	_label.text = text


func get_text() -> String:
	return _label.text


func set_kind(p_kind: int) -> void:
	kind = p_kind
	_apply(_label.text)


func set_disabled(v: bool) -> void:
	disabled = v
	mouse_default_cursor_shape = Control.CURSOR_ARROW if v else Control.CURSOR_POINTING_HAND
	_apply(_label.text)


func _sync() -> void:
	_bg.position = Vector2.ZERO
	_glow.position = -Vector2(10, 10)
	_glow.size = size + Vector2(20, 20)
	_label.position = Vector2.ZERO
	_label.size = size


func _apply(text: String) -> void:
	var top := ThemeKit.BLUE_TOP
	var bottom := ThemeKit.BLUE_BOTTOM
	var border := ThemeKit.BLUE_BORDER
	var tcol := Color("ffffff")
	var outline := ThemeKit.TEXT_OUTLINE
	var gloss := 0.72
	var outline_w := _outline
	match kind:
		Kind.GOLD:
			top = ThemeKit.GOLD_TOP
			bottom = ThemeKit.GOLD_BOTTOM
			border = ThemeKit.GOLD_BORDER
			tcol = ThemeKit.GOLD_TEXT
			outline = Color(1, 0.95, 0.8, 0.0)
			gloss = 0.5
			outline_w = _outline
		Kind.CYAN:
			top = ThemeKit.CYAN_TOP
			bottom = ThemeKit.CYAN_BOTTOM
			border = ThemeKit.CYAN_BORDER
			tcol = Color("ffffff")
			outline = Color("13606e")
			gloss = 0.7
		Kind.IDLE:
			top = ThemeKit.IDLE_TOP
			bottom = ThemeKit.IDLE_BOTTOM
			border = ThemeKit.IDLE_BORDER
			tcol = Color("eef8ff")
			outline = Color("1d4a86")
			gloss = 0.6
		Kind.DARK:
			top = Color("41629c")
			bottom = Color("223a68")
			border = Color("86a9da")
			tcol = Color("ffffff")
			outline = Color("10254a")
			gloss = 0.35
	if disabled:
		top = ThemeKit.DISABLED_TOP
		bottom = ThemeKit.DISABLED_BOTTOM
		border = ThemeKit.DISABLED_BORDER
		tcol = Color("eef3fa")
		outline = Color(0.25, 0.32, 0.45, 0.9)
	if _hovered and not disabled:
		top = top.lightened(0.14)
		bottom = bottom.lightened(0.12)
	_bg.setup(size, _radius, top, bottom, border, 2.0, gloss)
	_bg.material.set_shader_parameter("sheen", 0.35)
	_label.text = text
	var ls := LabelSettings.new()
	ls.font = ThemeKit.bold_font()
	ls.font_size = _font_size
	ls.font_color = tcol
	if kind == Kind.GOLD and not disabled:
		# gold buttons in the reference use a dark ink label with a light emboss
		ls.outline_size = 2
		ls.outline_color = Color(1.0, 0.93, 0.68, 0.75)
		ls.shadow_size = 1
		ls.shadow_color = Color(0.45, 0.28, 0.05, 0.35)
		ls.shadow_offset = Vector2(0, 1.5)
	else:
		ls.outline_size = outline_w
		ls.outline_color = outline
	_label.label_settings = ls
	_glow.modulate = Color(1.0, 0.9, 0.62, 0.30 if (_hovered and not disabled) else 0.0)


func _on_enter() -> void:
	if disabled:
		return
	_hovered = true
	_apply(_label.text)
	hover_changed.emit(true)


func _on_exit() -> void:
	_hovered = false
	_down = false
	_apply(_label.text)
	hover_changed.emit(false)


func _gui_input(event: InputEvent) -> void:
	if disabled:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_down = true
		else:
			if _down and Rect2(Vector2.ZERO, size).has_point(event.position):
				_down = false
				pressed.emit()
			_down = false
		accept_event()


func click_for_test() -> void:
	if not disabled:
		pressed.emit()


func api_press() -> bool:
	if disabled:
		return false
	pressed.emit()
	return true
