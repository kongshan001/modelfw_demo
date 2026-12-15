class_name CreekEditOverlay
extends Control
# 河道编辑叠加层（原创）：Path2D 式控制点拖动改道 + 两侧青色圆点拖动改河宽。
# 只负责画与命中测试；拖动/重建由 main.gd 处理。

var model: RiverModel
var active := false
var selected_point := -1
var dragging_width := false

const WIDTH_POINT_INDEX := 3


func setup(m: RiverModel) -> void:
	model = m
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


func set_active(on: bool) -> void:
	active = on
	selected_point = -1
	dragging_width = false
	queue_redraw()


func _sample_index_for_point(i: int) -> int:
	if model.points.size() <= 1:
		return 0
	return int(round(float(i) / float(model.points.size() - 1) * float(RiverModel.SAMPLE_N)))


func width_center() -> Vector2:
	return model.points[WIDTH_POINT_INDEX]


func width_dir() -> Vector2:
	var k := _sample_index_for_point(WIDTH_POINT_INDEX)
	var tan: Vector2 = model.s_tan[k]
	var nrm := Vector2(-tan.y, tan.x)
	if nrm.y < 0.0:
		nrm = -nrm
	return nrm.normalized()


func width_half() -> float:
	var k := _sample_index_for_point(WIDTH_POINT_INDEX)
	return model.s_w[k]


func width_handles() -> Array[Vector2]:
	var c := width_center()
	var d := width_dir()
	var hw := width_half()
	return [c + d * hw, c - d * hw]


func hit(pos: Vector2) -> Dictionary:
	if not active:
		return {}
	for i in model.points.size():
		if pos.distance_to(model.points[i]) <= 15.0:
			return {"kind": "point", "index": i}
	var wh := width_handles()
	for p in wh:
		if pos.distance_to(p) <= 13.0:
			return {"kind": "width"}
	return {}


func _draw() -> void:
	if not active or model == null:
		return
	var n := RiverModel.SAMPLE_N + 1
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var mid := PackedVector2Array()
	left.resize(n)
	right.resize(n)
	mid.resize(n)
	for k in n:
		var c: Vector2 = model.s_pos[k]
		var tan: Vector2 = model.s_tan[k]
		var nrm := Vector2(-tan.y, tan.x)
		var w: float = model.s_w[k]
		mid[k] = c
		left[k] = c - nrm * w
		right[k] = c + nrm * w
	draw_polyline(left, Color(0.55, 0.95, 0.92, 0.78), 1.5, true)
	draw_polyline(right, Color(0.55, 0.95, 0.92, 0.78), 1.5, true)
	draw_polyline(mid, Color(1.0, 0.93, 0.55, 0.95), 2.6, true)
	# 横向切线（显示河道宽度方向）
	for k in range(0, n, 16):
		draw_line(left[k], right[k], Color(0.55, 0.95, 0.92, 0.28), 1.0, true)
	# 宽度手柄
	var wh := width_handles()
	var wc := width_center()
	draw_line(wc, wh[0], Color(0.45, 1.0, 0.95, 0.75), 2.0, true)
	draw_line(wc, wh[1], Color(0.45, 1.0, 0.95, 0.75), 2.0, true)
	for p in wh:
		draw_circle(p, 10.0, Color(0.03, 0.14, 0.16, 0.88))
		draw_circle(p, 7.0, Color(0.45, 1.0, 0.95))
		draw_arc(p, 10.0, 0.0, TAU, 24, Color(0.9, 1.0, 1.0, 0.9), 1.5, true)
	if dragging_width:
		draw_arc(wh[0], 14.0, 0.0, TAU, 24, Color(1.0, 0.85, 0.4), 2.2, true)
	# 控制点
	for i in model.points.size():
		var p: Vector2 = model.points[i]
		if i == selected_point:
			draw_circle(p, 14.0, Color(1.0, 0.82, 0.35, 0.9))
		draw_circle(p, 10.5, Color(0.03, 0.12, 0.14, 0.9))
		draw_circle(p, 7.5, Color(1.0, 1.0, 0.96))
		draw_arc(p, 10.5, 0.0, TAU, 24, Color(0.2, 0.45, 0.48, 0.95), 1.5, true)
