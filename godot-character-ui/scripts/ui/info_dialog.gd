class_name InfoDialog
extends Control

# Small generic modal used by the secondary entries (官职 / 外观商城 / 时装 /
# 升级好礼 / 称谓说明 / 使用活力说明 / 帮助 / 详细属性). Not part of the 1:1
# reference layout (reference only shows a tooltip); marked as an added
# overlay in docs/fidelity-1to1.md.

signal closed

const CARD := [390.0, 190.0, 500.0, 340.0]

var _title: String = ""
var _lines: Array = []
var _accent: Color = Color("f8d05a")
var _open: bool = false
var _card: Control
var _bg: GradientRect
var _canvas: Control
var _btn: GlossButton
var _x: RoundButton


func setup() -> InfoDialog:
	position = Vector2.ZERO
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.07, 0.17, 0.45)
	dim.position = Vector2.ZERO
	dim.size = Vector2(1280, 720)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	_card = Control.new()
	_card.position = Vector2(CARD[0], CARD[1])
	_card.size = Vector2(CARD[2], CARD[3])
	_card.pivot_offset = _card.size * 0.5
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_card)
	_bg = GradientRect.new()
	_bg.position = Vector2.ZERO
	_card.add_child(_bg)
	_bg.setup(_card.size, 14.0, Color(0.16, 0.25, 0.44, 0.985), Color(0.08, 0.15, 0.31, 0.99), Color("e2bd68"), 2.5, 0.0)
	_canvas = Control.new()
	_canvas.position = Vector2.ZERO
	_canvas.size = _card.size
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_canvas)
	_card.add_child(_canvas)
	_x = RoundButton.new().setup(RoundButton.Style.DARK_X, "", Vector2(40, 40))
	_x.position = Vector2(_card.size.x - 50, 10)
	_x.pressed.connect(close)
	_card.add_child(_x)
	_btn = GlossButton.new().setup("关 闭", GlossButton.Kind.GOLD, Vector2(170, 46), 24, 9.0)
	_btn.position = Vector2((_card.size.x - 170.0) * 0.5, _card.size.y - 62.0)
	_btn.pressed.connect(close)
	_card.add_child(_btn)
	return self


func open_info(title: String, lines: Array, accent: Color = Color("f8d05a")) -> void:
	_title = title
	_lines = lines
	_accent = accent
	_open = true
	visible = true
	_card.scale = Vector2(0.94, 0.94)
	_card.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_card, "scale", Vector2.ONE, 0.16)
	tw.tween_property(_card, "modulate:a", 1.0, 0.14)
	_canvas.queue_redraw()


func close() -> void:
	if not _open:
		return
	_open = false
	visible = false
	closed.emit()


func is_open() -> bool:
	return _open


func get_title() -> String:
	return _title


func press_close() -> void:
	_btn.click_for_test()


func _draw_canvas() -> void:
	var c := _canvas
	# title
	ThemeKit.draw_text_c(c, ThemeKit.bold_font(), Vector2(_card.size.x * 0.5, 40.0), _title, 30, _accent, 4, Color("15294c"))
	c.draw_line(Vector2(40, 68), Vector2(_card.size.x - 40, 68), Color(0.9, 0.78, 0.48, 0.55), 1.5)
	var y: float = 98.0
	for ln in _lines:
		var text: String = str(ln)
		var col := Color("eaf4ff")
		if text.begins_with("#"):
			col = Color("ffe08a")
			text = text.substr(1)
		ThemeKit.draw_text_c(c, ThemeKit.body_font(), Vector2(_card.size.x * 0.5, y), text, 22, col)
		y += 34.0
