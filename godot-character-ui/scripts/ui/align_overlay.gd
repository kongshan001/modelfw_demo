class_name AlignOverlay
extends Control

# F1 alignment checker. Gold dashed = measured reference target (numeric spec
# only, no reference image is loaded); cyan = live implementation control;
# magenta = added interactive controls that do not exist in the reference and
# are excluded from the max-deviation figure. Same measurement model as
# godot-inventory-ui/scripts/ui/align_overlay.gd, new target table
# (UILayout, 1280x720 from the 902x625 + 829x553 reference frames).

const OUT := Vector2(1280, 720)

var entries: Array = []
var _style: StyleBoxFlat


func setup() -> void:
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 90
	visible = false
	_style = StyleBoxFlat.new()
	_style.bg_color = Color(0.03, 0.10, 0.18, 0.86)
	_style.border_color = Color(0.95, 0.80, 0.47, 0.8)
	_style.set_border_width_all(1)
	_style.corner_radius_top_left = 6
	_style.corner_radius_top_right = 6
	_style.corner_radius_bottom_left = 6
	_style.corner_radius_bottom_right = 6


func set_entries(list: Array) -> void:
	entries = list
	queue_redraw()


static func deviation(t: Rect2, a: Rect2, anchor: bool = false) -> float:
	if anchor:
		var dc := a.get_center() - t.get_center()
		return maxf(absf(dc.x) / OUT.x, absf(dc.y) / OUT.y) * 100.0
	var pos_dev := maxf(absf(a.position.x - t.position.x) / OUT.x, absf(a.position.y - t.position.y) / OUT.y)
	var size_dev := maxf(absf(a.size.x - t.size.x) / maxf(1.0, t.size.x), absf(a.size.y - t.size.y) / maxf(1.0, t.size.y))
	return maxf(pos_dev, size_dev) * 100.0


func report() -> Dictionary:
	var rows: Array = []
	var max_dev := 0.0
	var counted := 0
	for e in entries:
		var t: Rect2 = e["target"]
		var a: Rect2 = e["actual"]
		var dev := deviation(t, a, bool(e.get("anchor", false)))
		if bool(e.get("counted", true)):
			max_dev = maxf(max_dev, dev)
			counted += 1
		rows.append({
			"name": e["name"],
			"target": t,
			"actual": a,
			"dev_pct": dev,
			"counted": bool(e.get("counted", true)),
			"added": bool(e.get("added", false)),
			"anchor": bool(e.get("anchor", false)),
		})
	return {"rows": rows, "max_dev_pct": max_dev, "count": rows.size(), "counted": counted}


func _draw() -> void:
	draw_style_box(_style, Rect2(330, 3, 800, 24))
	var legend := "F1 对齐检查  ·  金虚线 = 参考目标  ·  青框 = 当前实现  ·  品红 = 新增交互控件(不计)  ·  % = 最大位置/尺寸偏差"
	var body := ThemeKit.body_font()
	draw_string_outline(body, Vector2(344, 20), legend, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, Color(0.02, 0.05, 0.08, 0.9))
	draw_string(body, Vector2(344, 20), legend, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.94, 0.99, 1.0))

	for e in entries:
		var t: Rect2 = e["target"]
		var a: Rect2 = e["actual"]
		var added: bool = bool(e.get("added", false))
		var counted: bool = bool(e.get("counted", true))
		var anchor: bool = bool(e.get("anchor", false))
		var dev := deviation(t, a, anchor)
		var tcol := Color(0.98, 0.82, 0.45, 0.95) if not added else Color(1.0, 0.45, 0.85, 0.0)
		var acol := Color(0.42, 0.95, 1.0, 0.95) if not added else Color(1.0, 0.45, 0.85, 0.9)
		if not added:
			_draw_dashed_rect(t, tcol, 1.4, 6.0, 4.0)
		if anchor:
			var c := a.get_center()
			draw_line(c - Vector2(7, 0), c + Vector2(7, 0), acol, 1.4)
			draw_line(c - Vector2(0, 7), c + Vector2(0, 7), acol, 1.4)
			draw_arc(c, maxf(3.0, a.size.x * 0.5), 0, TAU, 20, acol, 1.2, true)
		else:
			draw_rect(a, acol, false, 1.2)
		if e.get("label", true):
			var col := Color(0.60, 1.0, 0.68)
			if added:
				col = Color(1.0, 0.55, 0.9)
			elif not counted:
				col = Color(0.85, 0.92, 1.0, 0.8)
			elif dev > 6.0:
				col = Color(1.0, 0.55, 0.45)
			elif dev > 3.0:
				col = Color(1.0, 0.88, 0.45)
			var text := ("＋" if added else "") + str(e["name"]) + ("  Δ%.1f%%" % dev if counted else "")
			var lp := Vector2(t.position.x, maxf(26.4, t.position.y - 3.0))
			if added:
				lp = Vector2(a.position.x, maxf(26.4, a.position.y - 3.0))
			draw_string_outline(body, lp, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, 2, Color(0.01, 0.04, 0.07, 0.92))
			draw_string(body, lp, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, col)


func _draw_dashed_rect(r: Rect2, col: Color, width: float, dash: float, gap: float) -> void:
	var x0 := r.position.x
	var y0 := r.position.y
	var x1 := r.end.x
	var y1 := r.end.y
	var x := x0
	while x < x1:
		var x2: float = minf(x + dash, x1)
		draw_line(Vector2(x, y0), Vector2(x2, y0), col, width)
		draw_line(Vector2(x, y1), Vector2(x2, y1), col, width)
		x += dash + gap
	var y := y0
	while y < y1:
		var y2: float = minf(y + dash, y1)
		draw_line(Vector2(x0, y), Vector2(x0, y2), col, width)
		draw_line(Vector2(x1, y), Vector2(x1, y2), col, width)
		y += dash + gap
