extends RefCounted
## 残响中继站 · 统一视觉系统：紫调暮色 + 薄荷青强调 + 暖奶油文字 + 切角面板。
## 所有面板/按钮/文本均为原创绘制；字体走系统 CJK 字体（不打包字库）。

const BG_DEEP := Color("0f0e18")
const BG := Color("161524")
const PANEL := Color(0.09, 0.086, 0.145, 0.95)
const PANEL_SOLID := Color("1b1a2c")
const PANEL_LIGHT := Color("24233a")
const BORDER := Color("3b3a5e")
const BORDER_SOFT := Color("2a2942")
const TEXT := Color("f2ead8")
const DIM := Color("9b98b5")
const MINT := Color("5fe3c0")
const MINT_DIM := Color("2f7d70")
const AMBER := Color("ffc978")
const CORAL := Color("ff6b5e")
const VIOLET := Color("c678ff")
const GREEN := Color("7be08b")
const INK := Color("14131f")

static var _font: SystemFont
static var _bold_font: SystemFont


static func font() -> SystemFont:
	if _font == null:
		_font = SystemFont.new()
		_font.font_names = PackedStringArray([
			"PingFang SC", "Hiragino Sans GB", "Noto Sans CJK SC",
			"Microsoft YaHei", "WenQuanYi Micro Hei", "sans-serif",
		])
	return _font


static func clear_cache() -> void:
	_font = null
	_bold_font = null


static func bold_font() -> SystemFont:
	if _bold_font == null:
		_bold_font = SystemFont.new()
		_bold_font.font_names = font().font_names
		_bold_font.font_weight = 700
	return _bold_font


static func _f(bold: bool) -> Font:
	return bold_font() if bold else font()


static func text_size(text: String, size: int, bold := false) -> Vector2:
	return _f(bold).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size)


static func draw_text(canvas: CanvasItem, pos: Vector2, text: String, size: int, color: Color, bold := false, shadow := true) -> void:
	var f: Font = _f(bold)
	if shadow:
		canvas.draw_string(f, pos + Vector2(1.5, 1.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0, 0, 0, 0.5))
	canvas.draw_string(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


static func draw_text_center(canvas: CanvasItem, rect: Rect2, text: String, size: int, color: Color, bold := false, shadow := true) -> void:
	var f: Font = _f(bold)
	var baseline := rect.position.y + rect.size.y * 0.5 + float(size) * 0.36
	if shadow:
		canvas.draw_string(f, Vector2(rect.position.x + 1.5, baseline + 1.5), text,
			HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, size, Color(0, 0, 0, 0.5))
	canvas.draw_string(f, Vector2(rect.position.x, baseline), text,
		HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, size, color)


static func draw_text_right(canvas: CanvasItem, rect: Rect2, text: String, size: int, color: Color, bold := false) -> void:
	var f: Font = _f(bold)
	var baseline := rect.position.y + rect.size.y * 0.5 + float(size) * 0.36
	canvas.draw_string(f, Vector2(rect.position.x, baseline), text,
		HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x, size, color)


static func wrap_text(text: String, size: int, max_width: float, bold := false) -> PackedStringArray:
	var f: Font = _f(bold)
	var lines := PackedStringArray()
	var current := ""
	for i in range(text.length()):
		var ch := text.substr(i, 1)
		if ch == "\n":
			lines.append(current)
			current = ""
			continue
		var probe := current + ch
		if f.get_string_size(probe, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > max_width and current != "":
			lines.append(current)
			current = ch
		else:
			current = probe
	if current != "":
		lines.append(current)
	return lines


static func draw_wrapped(canvas: CanvasItem, pos: Vector2, text: String, size: int, color: Color, max_width: float, line_gap := 5.0) -> float:
	var lines := wrap_text(text, size, max_width)
	var y := pos.y
	for line in lines:
		draw_text(canvas, Vector2(pos.x, y), line, size, color)
		y += float(size) + line_gap
	return y


static func chamfer_points(rect: Rect2, cut: float) -> PackedVector2Array:
	var x0 := rect.position.x
	var y0 := rect.position.y
	var x1 := rect.end.x
	var y1 := rect.end.y
	var c := minf(cut, minf(rect.size.x, rect.size.y) * 0.45)
	return PackedVector2Array([
		Vector2(x0 + c, y0), Vector2(x1 - c, y0),
		Vector2(x1, y0 + c), Vector2(x1, y1 - c),
		Vector2(x1 - c, y1), Vector2(x0 + c, y1),
		Vector2(x0, y1 - c), Vector2(x0, y0 + c),
	])


static func closed_polyline(points: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array(points)
	if out.size() > 0:
		out.append(out[0])
	return out


static func draw_panel(canvas: CanvasItem, rect: Rect2, fill := PANEL, border := BORDER, cut := 10.0, border_width := 1.5) -> void:
	var pts := chamfer_points(rect, cut)
	if fill.a > 0.0:
		canvas.draw_colored_polygon(pts, fill)
	if border_width > 0.0:
		canvas.draw_polyline(closed_polyline(pts), border, border_width, true)


static func draw_panel_shadow(canvas: CanvasItem, rect: Rect2, cut := 10.0, offset := Vector2(0, 6), alpha := 0.35) -> void:
	canvas.draw_colored_polygon(chamfer_points(Rect2(rect.position + offset, rect.size), cut), Color(0, 0, 0, alpha))


static func draw_corner_ticks(canvas: CanvasItem, rect: Rect2, color: Color, length := 12.0, width := 2.5) -> void:
	var x0 := rect.position.x
	var y0 := rect.position.y
	var x1 := rect.end.x
	var y1 := rect.end.y
	canvas.draw_line(Vector2(x0, y0), Vector2(x0 + length, y0), color, width, true)
	canvas.draw_line(Vector2(x0, y0), Vector2(x0, y0 + length), color, width, true)
	canvas.draw_line(Vector2(x1, y0), Vector2(x1 - length, y0), color, width, true)
	canvas.draw_line(Vector2(x1, y0), Vector2(x1, y0 + length), color, width, true)
	canvas.draw_line(Vector2(x0, y1), Vector2(x0 + length, y1), color, width, true)
	canvas.draw_line(Vector2(x0, y1), Vector2(x0, y1 - length), color, width, true)
	canvas.draw_line(Vector2(x1, y1), Vector2(x1 - length, y1), color, width, true)
	canvas.draw_line(Vector2(x1, y1), Vector2(x1, y1 - length), color, width, true)


static func draw_bar(canvas: CanvasItem, rect: Rect2, ratio: float, fill: Color, back := Color(0.03, 0.03, 0.06, 0.9)) -> void:
	canvas.draw_rect(rect, back, true)
	var clamped := clampf(ratio, 0.0, 1.0)
	if clamped > 0.0:
		var inner := Rect2(rect.position + Vector2(2, 2), Vector2((rect.size.x - 4.0) * clamped, rect.size.y - 4.0))
		if inner.size.x > 0.0:
			canvas.draw_rect(inner, fill, true)
	canvas.draw_rect(rect, Color(0, 0, 0, 0.55), false, 1.0)


static func draw_chip(canvas: CanvasItem, pos: Vector2, text: String, color: Color, size := 13, filled := false) -> float:
	var w := text_size(text, size, true).x + 20.0
	var r := Rect2(pos, Vector2(w, float(size) + 12.0))
	if filled:
		draw_panel(canvas, r, color, color, 5.0, 0.0)
		draw_text(canvas, Vector2(pos.x + 10.0, pos.y + float(size) + 3.0), text, size, INK, true, false)
	else:
		draw_panel(canvas, r, Color(color.r, color.g, color.b, 0.12), Color(color.r, color.g, color.b, 0.75), 5.0, 1.0)
		draw_text(canvas, Vector2(pos.x + 10.0, pos.y + float(size) + 3.0), text, size, color, true, false)
	return w


static func format_num(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		out = s.substr(i, 1) + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return ("-" if n < 0 else "") + out


static func fmt_time(seconds: float) -> String:
	var total := maxi(0, int(ceil(seconds)))
	return "%02d:%02d" % [total / 60, total % 60]
