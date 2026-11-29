class_name CameraFrameOverlay
extends Node2D

# 全景调试里的黄色虚线“镜头框”。它和 rain_field.limit_rect 是同一个矩形，
# 框内下雨、框外干；普通模式下整个 overlay 不显示。

const COL := Color(1.0, 0.85, 0.30, 0.96)
const DARK := Color(0.13, 0.10, 0.03, 0.72)
const DASH := 13.0
const GAP := 8.0

var frame := Rect2()
var active := false
var show_label := true
var global_mode := false

var _phase := 0.0
var _label: Label


func _ready() -> void:
	z_index = 70
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["PingFang SC", "Hiragino Sans GB", "STHeiti",
			"Noto Sans CJK SC", "Sans-Serif"])
	font.allow_system_fallback = true
	_label = Label.new()
	_label.text = "镜头 · 雨区\n框内雨 / 框外干"
	_label.add_theme_font_override("font", font)
	_label.add_theme_font_size_override("font_size", 22)
	_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.55, 1.0))
	_label.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.02, 1.0))
	_label.add_theme_constant_override("outline_size", 6)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.04, 0.045, 0.035, 0.72)
	box.border_color = Color(0.85, 0.70, 0.28, 0.65)
	box.set_border_width_all(2)
	box.set_corner_radius_all(3)
	box.content_margin_left = 8
	box.content_margin_right = 8
	box.content_margin_top = 4
	box.content_margin_bottom = 4
	_label.add_theme_stylebox_override("normal", box)
	_label.visible = false
	add_child(_label)


func set_frame(rect: Rect2, is_active: bool) -> void:
	if rect != frame or is_active != active:
		frame = rect
		active = is_active
		_update_label()
		queue_redraw()


func set_label_visible(value: bool) -> void:
	show_label = value
	_update_label()


func set_global_mode(value: bool) -> void:
	if global_mode == value:
		return
	global_mode = value
	_update_label()


func _update_label() -> void:
	if _label == null:
		return
	_label.visible = active and show_label
	if global_mode:
		_label.text = "镜头 · 雨区\n全局雨：框外也在下"
	else:
		_label.text = "镜头 · 雨区\n框内雨 / 框外干"
	if active:
		_label.position = frame.position + Vector2(10.0, 9.0)


func _process(delta: float) -> void:
	if active:
		_phase = fmod(_phase + delta * 16.0, DASH + GAP)
		queue_redraw()


func _draw() -> void:
	if not active or frame.size.x < 2.0 or frame.size.y < 2.0:
		return
	var a := frame.position
	var b := Vector2(frame.end.x, frame.position.y)
	var c := frame.end
	var d := Vector2(frame.position.x, frame.end.y)
	for pair in [[a, b], [b, c], [c, d], [d, a]]:
		_dashed(pair[0], pair[1], DARK, 6.0)
		_dashed(pair[0], pair[1], COL, 3.2)
	# corner brackets
	var L := 26.0
	for corner in [
		[Vector2(a.x, a.y), Vector2(1, 1)],
		[Vector2(b.x, b.y), Vector2(-1, 1)],
		[Vector2(c.x, c.y), Vector2(-1, -1)],
		[Vector2(d.x, d.y), Vector2(1, -1)],
	]:
		var p: Vector2 = corner[0]
		var s: Vector2 = corner[1]
		draw_line(p, p + Vector2(L * s.x, 0), COL, 5.0)
		draw_line(p, p + Vector2(0, L * s.y), COL, 5.0)


func _dashed(a: Vector2, b: Vector2, color: Color, width: float) -> void:
	var total := a.distance_to(b)
	if total < 1.0:
		return
	var dir := (b - a) / total
	var t := -_phase
	while t < total:
		var s := maxf(t, 0.0)
		var e := minf(t + DASH, total)
		if e > s:
			draw_line(a + dir * s, a + dir * e, color, width)
		t += DASH + GAP
