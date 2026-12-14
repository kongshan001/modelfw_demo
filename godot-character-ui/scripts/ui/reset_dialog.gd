class_name ResetDialog
extends Control

# 重置属性 confirmation. Mirrors the reference button (gold, bottom-right)
# with an original confirm card; the reference does not show this dialog.

signal confirmed
signal cancelled

const CARD := [420.0, 226.0, 440.0, 268.0]

var _open: bool = false
var _allocated: int = 0
var _card: Control
var _canvas: Control
var _btn_cancel: GlossButton
var _btn_ok: GlossButton


func setup() -> ResetDialog:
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
	var bg := GradientRect.new()
	bg.position = Vector2.ZERO
	_card.add_child(bg)
	bg.setup(_card.size, 14.0, Color(0.16, 0.25, 0.44, 0.985), Color(0.08, 0.15, 0.31, 0.99), Color("e2bd68"), 2.5, 0.0)
	_canvas = Control.new()
	_canvas.position = Vector2.ZERO
	_canvas.size = _card.size
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_canvas)
	_card.add_child(_canvas)
	_btn_cancel = GlossButton.new().setup("取 消", GlossButton.Kind.BLUE, Vector2(160, 50), 25, 9.0)
	_btn_cancel.position = Vector2(44, _card.size.y - 72.0)
	_btn_cancel.pressed.connect(cancel)
	_card.add_child(_btn_cancel)
	_btn_ok = GlossButton.new().setup("确认重置", GlossButton.Kind.GOLD, Vector2(170, 50), 25, 9.0)
	_btn_ok.position = Vector2(_card.size.x - 214.0, _card.size.y - 72.0)
	_btn_ok.pressed.connect(_on_ok)
	_card.add_child(_btn_ok)
	return self


func open(allocated: int) -> void:
	_allocated = allocated
	_open = true
	visible = true
	_card.scale = Vector2(0.94, 0.94)
	_card.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_card, "scale", Vector2.ONE, 0.16)
	tw.tween_property(_card, "modulate:a", 1.0, 0.14)
	_canvas.queue_redraw()


func is_open() -> bool:
	return _open


func cancel() -> void:
	if not _open:
		return
	_open = false
	visible = false
	cancelled.emit()


func _on_ok() -> void:
	if not _open:
		return
	_open = false
	visible = false
	confirmed.emit()


func confirm_for_test() -> void:
	_btn_ok.click_for_test()


func cancel_for_test() -> void:
	_btn_cancel.click_for_test()


func _draw_canvas() -> void:
	var c := _canvas
	ThemeKit.draw_text_c(c, ThemeKit.bold_font(), Vector2(_card.size.x * 0.5, 44.0), "重置属性", 32, Color("f8d05a"), 4, Color("15294c"))
	c.draw_line(Vector2(40, 74), Vector2(_card.size.x - 40, 74), Color(0.9, 0.78, 0.48, 0.55), 1.5)
	ThemeKit.draw_text_c(c, ThemeKit.body_font(), Vector2(_card.size.x * 0.5, 108.0), "将已分配的潜力点全部返还？", 24, Color("eaf4ff"))
	ThemeKit.draw_text_c(c, ThemeKit.bold_font(), Vector2(_card.size.x * 0.5, 146.0),
		"本次可返还潜力：%d 点" % _allocated, 24, Color("ffd76a"))
	ThemeKit.draw_text_c(c, ThemeKit.body_font(), Vector2(_card.size.x * 0.5, 180.0),
		"（演示环境不消耗洗点丹 / 人参果）", 18, Color(0.82, 0.9, 1.0, 0.8))
