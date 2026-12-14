class_name SideBatch
extends RefCounted

# 2D 三角形批处理器：把矢量图形（多边形/胶囊/圆/线/弧/渐变带）累积到单个 triangle array，
# 每个 CanvasItem 每帧只发 1 次 canvas_item_add_triangle_array → 大幅减少 draw call
# （Intel HD 6000 / GL Compatibility 上逐条 draw_colored_polygon 会产生数百 draw call）。

var points: PackedVector2Array = PackedVector2Array()
var colors: PackedColorArray = PackedColorArray()
var indices: PackedInt32Array = PackedInt32Array()
var offset: Vector2 = Vector2.ZERO


func clear() -> void:
	points = PackedVector2Array()
	colors = PackedColorArray()
	indices = PackedInt32Array()
	offset = Vector2.ZERO


func vertex_count() -> int:
	return points.size()


func _add_vert(p: Vector2, c: Color) -> int:
	points.append(p + offset)
	colors.append(c)
	return points.size() - 1


func tri(a: Vector2, b: Vector2, c: Vector2, ca: Color, cb: Color, cc: Color) -> void:
	var i0: int = _add_vert(a, ca)
	var i1: int = _add_vert(b, cb)
	var i2: int = _add_vert(c, cc)
	indices.append(i0)
	indices.append(i1)
	indices.append(i2)


func quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, ca: Color, cb: Color, cc: Color, cd: Color) -> void:
	var i0: int = _add_vert(a, ca)
	var i1: int = _add_vert(b, cb)
	var i2: int = _add_vert(c, cc)
	var i3: int = _add_vert(d, cd)
	indices.append(i0)
	indices.append(i1)
	indices.append(i2)
	indices.append(i0)
	indices.append(i2)
	indices.append(i3)


func poly(pts: PackedVector2Array, color: Color) -> void:
	var n: int = pts.size()
	if n < 3:
		return
	var tri_idx: PackedInt32Array = Geometry2D.triangulate_polygon(pts)
	if tri_idx.is_empty():
		return
	var base: int = points.size()
	for i in range(n):
		points.append(pts[i] + offset)
		colors.append(color)
	for i in range(tri_idx.size()):
		indices.append(base + tri_idx[i])


func poly_grad(pts: PackedVector2Array, cols: PackedColorArray) -> void:
	var n: int = pts.size()
	if n < 3 or cols.size() != n:
		return
	var tri_idx: PackedInt32Array = Geometry2D.triangulate_polygon(pts)
	if tri_idx.is_empty():
		return
	var base: int = points.size()
	for i in range(n):
		points.append(pts[i] + offset)
		colors.append(cols[i])
	for i in range(tri_idx.size()):
		indices.append(base + tri_idx[i])


func circle(center: Vector2, r: float, color: Color, seg: int = 14) -> void:
	if r <= 0.05:
		return
	var i0: int = _add_vert(center, color)
	var first: int = _add_vert(center + Vector2(r, 0.0), color)
	var prev: int = first
	for i in range(1, seg + 1):
		var a: float = TAU * float(i) / float(seg)
		var cur: int = _add_vert(center + Vector2(cos(a), sin(a)) * r, color)
		if i > 0:
			indices.append(i0)
			indices.append(prev)
			indices.append(cur)
		prev = cur


func arc(center: Vector2, r: float, a0: float, a1: float, color: Color, width: float, seg: int = 18) -> void:
	var hw: float = width * 0.5
	if hw <= 0.05 or r <= 0.05:
		return
	var steps: int = maxi(2, int(ceil(float(seg) * absf(a1 - a0) / TAU)))
	var prev_o: Vector2 = center + Vector2(cos(a0), sin(a0)) * (r + hw)
	var prev_i: Vector2 = center + Vector2(cos(a0), sin(a0)) * maxf(r - hw, 0.0)
	for i in range(1, steps + 1):
		var a: float = lerpf(a0, a1, float(i) / float(steps))
		var dirv := Vector2(cos(a), sin(a))
		var cur_o: Vector2 = center + dirv * (r + hw)
		var cur_i: Vector2 = center + dirv * maxf(r - hw, 0.0)
		quad(prev_o, cur_o, cur_i, prev_i, color, color, color, color)
		prev_o = cur_o
		prev_i = cur_i


func line(a: Vector2, b: Vector2, color: Color, width: float) -> void:
	var d: Vector2 = b - a
	var l: float = d.length()
	if l < 0.001 or width <= 0.05:
		return
	var n: Vector2 = Vector2(-d.y, d.x) / l * (width * 0.5)
	quad(a + n, b + n, b - n, a - n, color, color, color, color)


func polyline(pts: PackedVector2Array, color: Color, width: float, closed: bool = false) -> void:
	var n: int = pts.size()
	if n < 2 or width <= 0.05:
		return
	var count: int = n if closed else n - 1
	for i in range(count):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % n]
		line(a, b, color, width)
	# 关节补角（小菱形）
	var hw: float = width * 0.5
	var jcount: int = n if closed else n - 1
	for i in range(1, jcount + 1):
		if i >= n:
			break
		var p: Vector2 = pts[i]
		quad(p + Vector2(0.0, -hw), p + Vector2(hw, 0.0), p + Vector2(0.0, hw), p + Vector2(-hw, 0.0),
			color, color, color, color)


func flush(ci: CanvasItem) -> void:
	if indices.is_empty():
		return
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), indices, points, colors)


# ---- 常用形状工具 ----

static func rect_pts(x: float, y: float, w: float, h: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h)])


func rect(x: float, y: float, w: float, h: float, color: Color) -> void:
	quad(Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h), color, color, color, color)


func rect_grad(x: float, y0: float, y1: float, w: float, c0: Color, c1: Color) -> void:
	quad(Vector2(x, y0), Vector2(x + w, y0), Vector2(x + w, y1), Vector2(x, y1), c0, c0, c1, c1)


static func ellipse_pts(center: Vector2, rx: float, ry: float, n: int = 14) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(n):
		var a: float = TAU * float(i) / float(n)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


# ---- CanvasItem 兼容适配层（绘图代码可直接把 SideBatch 当 CanvasItem 用） ----

func draw_colored_polygon(points_: PackedVector2Array, color: Color) -> void:
	poly(points_, color)


func draw_polygon(points_: PackedVector2Array, colors_: PackedColorArray) -> void:
	poly_grad(points_, colors_)


func draw_circle(position_: Vector2, radius: float, color: Color, filled: bool = true, _width: float = -1.0, _antialiased: bool = false) -> void:
	if filled:
		circle(position_, radius, color)


func draw_line(from: Vector2, to: Vector2, color: Color, width: float = -1.0, _antialiased: bool = false) -> void:
	line(from, to, color, maxf(width, 1.0))


func draw_polyline(points_: PackedVector2Array, color: Color, width: float = -1.0, _antialiased: bool = false) -> void:
	polyline(points_, color, maxf(width, 1.0), false)


func draw_arc(center: Vector2, radius: float, start_angle: float, end_angle: float, point_count: int, color: Color, width: float = -1.0, _antialiased: bool = false) -> void:
	arc(center, radius, start_angle, end_angle, color, maxf(width, 1.0), point_count)


func draw_rect(rect: Rect2, color: Color) -> void:
	quad(rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y),
		color, color, color, color)


func draw_set_transform(position_: Vector2, _rotation: float = 0.0, _scale: Vector2 = Vector2.ONE) -> void:
	offset = position_
