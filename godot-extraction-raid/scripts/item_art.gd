extends RefCounted
## 9 个原创矢量小图标：全部按单位坐标在给定矩形内程序化绘制。

const ItemsScript = preload("res://scripts/items.gd")


static func _pt(c: Vector2, k: float, x: float, y: float) -> Vector2:
	return c + Vector2(x, y) * k


static func draw_icon(canvas: CanvasItem, id: String, rect: Rect2, alpha := 1.0) -> void:
	var c := rect.get_center()
	var k := minf(rect.size.x, rect.size.y) * 0.5
	var ink := Color(0.08, 0.075, 0.13, alpha)
	match id:
		"echo_chip":
			canvas.draw_colored_polygon(PackedVector2Array([
				_pt(c, k, 0, -0.86), _pt(c, k, 0.78, 0), _pt(c, k, 0, 0.86), _pt(c, k, -0.78, 0),
			]), Color(0.37, 0.89, 0.75, alpha))
			canvas.draw_polyline(PackedVector2Array([
				_pt(c, k, 0, -0.86), _pt(c, k, 0.78, 0), _pt(c, k, 0, 0.86), _pt(c, k, -0.78, 0), _pt(c, k, 0, -0.86),
			]), ink, maxf(1.5, k * 0.12), true)
			canvas.draw_colored_polygon(PackedVector2Array([
				_pt(c, k, 0, -0.42), _pt(c, k, 0.38, 0), _pt(c, k, 0, 0.42), _pt(c, k, -0.38, 0),
			]), Color(0.1, 0.38, 0.34, alpha))
			canvas.draw_circle(c, k * 0.14, Color(0.96, 0.92, 0.85, alpha))
		"medgel":
			canvas.draw_colored_polygon(PackedVector2Array([
				_pt(c, k, -0.62, -0.78), _pt(c, k, 0.62, -0.78), _pt(c, k, 0.74, -0.62),
				_pt(c, k, 0.74, 0.78), _pt(c, k, -0.74, 0.78), _pt(c, k, -0.74, -0.62),
			]), Color(0.95, 0.92, 0.85, alpha))
			canvas.draw_polyline(PackedVector2Array([
				_pt(c, k, -0.62, -0.78), _pt(c, k, 0.62, -0.78), _pt(c, k, 0.74, -0.62),
				_pt(c, k, 0.74, 0.78), _pt(c, k, -0.74, 0.78), _pt(c, k, -0.74, -0.62), _pt(c, k, -0.62, -0.78),
			]), ink, maxf(1.5, k * 0.11), true)
			canvas.draw_rect(Rect2(_pt(c, k, -0.17, -0.5), Vector2(k * 0.34, k * 1.0)), Color(0.37, 0.89, 0.75, alpha), true)
			canvas.draw_rect(Rect2(_pt(c, k, -0.5, -0.17), Vector2(k * 1.0, k * 0.34)), Color(0.37, 0.89, 0.75, alpha), true)
		"copper_coil":
			for i in range(3):
				var r := k * (0.62 - float(i) * 0.18)
				canvas.draw_arc(_pt(c, k, -0.08, 0.0), r, -2.4, 2.4, 20, Color(0.88, 0.54, 0.35, alpha), maxf(2.0, k * 0.16), true)
			canvas.draw_line(_pt(c, k, 0.05, 0.55), _pt(c, k, 0.62, 0.82), Color(0.88, 0.54, 0.35, alpha), maxf(2.0, k * 0.14), true)
			canvas.draw_circle(_pt(c, k, -0.08, 0.0), k * 0.13, Color(0.25, 0.18, 0.2, alpha))
		"vacuum_tube":
			canvas.draw_circle(_pt(c, k, 0.0, -0.18), k * 0.52, Color(1.0, 0.79, 0.47, alpha * 0.9))
			canvas.draw_arc(_pt(c, k, 0.0, -0.18), k * 0.52, 0, TAU, 24, ink, maxf(1.5, k * 0.1), true)
			canvas.draw_polyline(PackedVector2Array([
				_pt(c, k, -0.22, 0.1), _pt(c, k, 0.0, -0.34), _pt(c, k, 0.22, 0.1),
			]), Color(0.55, 0.28, 0.16, alpha), maxf(1.5, k * 0.08), true)
			canvas.draw_rect(Rect2(_pt(c, k, -0.34, 0.36), Vector2(k * 0.68, k * 0.4)), Color(0.24, 0.25, 0.38, alpha), true)
			canvas.draw_line(_pt(c, k, -0.18, 0.78), _pt(c, k, -0.18, 0.88), ink, maxf(1.5, k * 0.08))
			canvas.draw_line(_pt(c, k, 0.18, 0.78), _pt(c, k, 0.18, 0.88), ink, maxf(1.5, k * 0.08))
		"cell_pack":
			canvas.draw_colored_polygon(PackedVector2Array([
				_pt(c, k, -0.74, -0.42), _pt(c, k, 0.62, -0.42), _pt(c, k, 0.74, -0.3),
				_pt(c, k, 0.74, 0.62), _pt(c, k, -0.74, 0.62),
			]), Color(0.31, 0.47, 0.56, alpha))
			canvas.draw_polyline(PackedVector2Array([
				_pt(c, k, -0.74, -0.42), _pt(c, k, 0.62, -0.42), _pt(c, k, 0.74, -0.3),
				_pt(c, k, 0.74, 0.62), _pt(c, k, -0.74, 0.62), _pt(c, k, -0.74, -0.42),
			]), ink, maxf(1.5, k * 0.11), true)
			canvas.draw_rect(Rect2(_pt(c, k, -0.42, -0.68), Vector2(k * 0.26, k * 0.26)), Color(0.95, 0.92, 0.85, alpha), true)
			canvas.draw_rect(Rect2(_pt(c, k, 0.16, -0.68), Vector2(k * 0.26, k * 0.26)), Color(0.95, 0.92, 0.85, alpha), true)
			canvas.draw_colored_polygon(PackedVector2Array([
				_pt(c, k, 0.06, -0.26), _pt(c, k, -0.26, 0.12), _pt(c, k, -0.02, 0.12),
				_pt(c, k, -0.12, 0.48), _pt(c, k, 0.3, 0.02), _pt(c, k, 0.04, 0.02),
			]), Color(1.0, 0.79, 0.47, alpha))
		"tape_reel":
			canvas.draw_circle(c, k * 0.78, Color(0.23, 0.23, 0.36, alpha))
			canvas.draw_arc(c, k * 0.78, 0, TAU, 28, ink, maxf(1.5, k * 0.1), true)
			canvas.draw_circle(c, k * 0.56, Color(0.93, 0.9, 0.83, alpha))
			canvas.draw_circle(_pt(c, k, -0.24, -0.08), k * 0.16, Color(0.23, 0.23, 0.36, alpha))
			canvas.draw_circle(_pt(c, k, 0.24, -0.08), k * 0.16, Color(0.23, 0.23, 0.36, alpha))
			canvas.draw_circle(c, k * 0.1, Color(0.37, 0.89, 0.75, alpha))
			canvas.draw_line(_pt(c, k, 0.42, 0.56), _pt(c, k, 0.86, 0.82), Color(0.72, 0.55, 0.38, alpha), maxf(2.0, k * 0.14), true)
		"scope_mini":
			canvas.draw_colored_polygon(PackedVector2Array([
				_pt(c, k, -0.82, -0.5), _pt(c, k, 0.72, -0.5), _pt(c, k, 0.82, -0.4),
				_pt(c, k, 0.82, 0.5), _pt(c, k, -0.82, 0.5),
			]), Color(0.25, 0.3, 0.45, alpha))
			canvas.draw_polyline(PackedVector2Array([
				_pt(c, k, -0.82, -0.5), _pt(c, k, 0.72, -0.5), _pt(c, k, 0.82, -0.4),
				_pt(c, k, 0.82, 0.5), _pt(c, k, -0.82, 0.5), _pt(c, k, -0.82, -0.5),
			]), Color(0.37, 0.89, 0.75, alpha), maxf(1.5, k * 0.1), true)
			canvas.draw_rect(Rect2(_pt(c, k, -0.62, -0.3), Vector2(k * 1.24, k * 0.6)), Color(0.06, 0.09, 0.14, alpha), true)
			canvas.draw_polyline(PackedVector2Array([
				_pt(c, k, -0.54, 0.04), _pt(c, k, -0.3, 0.04), _pt(c, k, -0.18, -0.2),
				_pt(c, k, -0.02, 0.2), _pt(c, k, 0.14, -0.08), _pt(c, k, 0.3, 0.04), _pt(c, k, 0.52, 0.04),
			]), Color(0.37, 0.89, 0.75, alpha), maxf(1.5, k * 0.09), true)
		"signal_core":
			canvas.draw_circle(c, k * 0.86, Color(0.37, 0.89, 0.75, alpha * 0.16))
			canvas.draw_arc(c, k * 0.78, -0.6, 2.2, 20, Color(0.37, 0.89, 0.75, alpha * 0.7), maxf(1.5, k * 0.08), true)
			canvas.draw_colored_polygon(PackedVector2Array([
				_pt(c, k, 0, -0.62), _pt(c, k, 0.5, 0), _pt(c, k, 0, 0.62), _pt(c, k, -0.5, 0),
			]), Color(0.37, 0.89, 0.75, alpha))
			canvas.draw_colored_polygon(PackedVector2Array([
				_pt(c, k, 0, -0.32), _pt(c, k, 0.26, 0), _pt(c, k, 0, 0.32), _pt(c, k, -0.26, 0),
			]), Color(0.85, 1.0, 0.95, alpha))
			canvas.draw_polyline(PackedVector2Array([
				_pt(c, k, 0, -0.62), _pt(c, k, 0.5, 0), _pt(c, k, 0, 0.62), _pt(c, k, -0.5, 0), _pt(c, k, 0, -0.62),
			]), Color(0.08, 0.3, 0.27, alpha), maxf(1.5, k * 0.09), true)
		"master_plate":
			canvas.draw_circle(c, k * 0.78, Color(0.8, 0.64, 0.3, alpha))
			canvas.draw_arc(c, k * 0.78, 0, TAU, 28, ink, maxf(1.5, k * 0.11), true)
			canvas.draw_arc(c, k * 0.5, 0, TAU, 24, Color(0.36, 0.27, 0.14, alpha), maxf(1.5, k * 0.1), true)
			canvas.draw_circle(c, k * 0.16, Color(0.96, 0.92, 0.85, alpha))
			canvas.draw_rect(Rect2(_pt(c, k, -0.42, -0.1), Vector2(k * 0.84, k * 0.2)), Color(1.0, 0.54, 0.68, alpha * 0.85), true)
		_:
			canvas.draw_circle(c, k * 0.5, Color(0.6, 0.6, 0.7, alpha))
