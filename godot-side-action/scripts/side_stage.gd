class_name SideStage
extends Node2D

# 世界空间地面/单向平台/装饰（随 Camera2D 移动）。地面带按 x 在三主题间平滑混色。

var game: SideGame
var _batch: SideBatch = SideBatch.new()
var time: float = 0.0
var cam_x: float = 640.0


func _ready() -> void:
	z_index = -5


func advance(dt: float, camera_x: float) -> void:
	time += dt
	cam_x = camera_x
	queue_redraw()


static func _palette_at(cx: float) -> Dictionary:
	var a := {"top": Color(0.78, 0.62, 0.43), "base": Color(0.65, 0.49, 0.33), "dark": Color(0.50, 0.36, 0.25), "accent": Color(0.74, 0.30, 0.22)}
	var b := {"top": Color(0.27, 0.51, 0.56), "base": Color(0.17, 0.37, 0.45), "dark": Color(0.11, 0.25, 0.34), "accent": Color(0.64, 0.90, 0.92)}
	var c := {"top": Color(0.34, 0.26, 0.39), "base": Color(0.25, 0.19, 0.30), "dark": Color(0.17, 0.13, 0.23), "accent": Color(0.92, 0.72, 0.40)}
	var wb: float = clampf((cx - 1350.0) / 300.0, 0.0, 1.0)
	var wc: float = clampf((cx - 2850.0) / 300.0, 0.0, 1.0)
	var out := {}
	for k in ["top", "base", "dark", "accent"]:
		var col: Color = (a[k] as Color).lerp(b[k] as Color, wb)
		col = col.lerp(c[k] as Color, wc)
		out[k] = col
	return out


func _draw() -> void:
	_batch.clear()
	var x_lo: float = maxf(cam_x - 720.0, 0.0)
	var x_hi: float = minf(cam_x + 720.0, SideData.STAGE_W)
	var seg: float = 50.0
	var x: float = floor(x_lo / seg) * seg
	while x < x_hi:
		_draw_ground_fill(x, seg)
		x += seg
	var dseg: float = 150.0
	x = floor(x_lo / dseg) * dseg
	while x < x_hi:
		_draw_ground_detail(x, dseg)
		x += dseg
	# 地平线高光
	_batch.draw_line(Vector2(x_lo, SideData.GROUND_Y), Vector2(x_hi, SideData.GROUND_Y), Color(1, 1, 1, 0.35), 2.4, true)
	# 平台
	for p in SideData.PLATFORMS:
		var px: float = float(p["x"])
		var pw: float = float(p["w"])
		if px + pw * 0.5 > x_lo - 40.0 and px - pw * 0.5 < x_hi + 40.0:
			_draw_platform(px, float(p["y"]), pw)
	# 装饰
	_draw_decor(x_lo, x_hi)
	_batch.flush(self)


func _draw_ground_fill(x: float, w: float) -> void:
	var cx: float = x + w * 0.5
	var pal: Dictionary = _palette_at(cx)
	var top: Color = pal["top"]
	var base: Color = pal["base"]
	var dark: Color = pal["dark"]
	var gy: float = SideData.GROUND_Y
	_batch.draw_rect(Rect2(x, gy, w + 1.0, 220.0), base)
	_batch.draw_rect(Rect2(x, gy, w + 1.0, 16.0), top)
	_batch.draw_rect(Rect2(x, gy + 120.0, w + 1.0, 100.0), dark)


func _draw_ground_detail(x: float, w: float) -> void:
	var cx: float = x + w * 0.5
	var pal: Dictionary = _palette_at(cx)
	var dark: Color = pal["dark"]
	var accent: Color = pal["accent"]
	var gy: float = SideData.GROUND_Y
	# 竖直砖缝
	_batch.draw_line(Vector2(x, gy), Vector2(x, gy + 220.0), Color(dark.r * 0.75, dark.g * 0.75, dark.b * 0.75, 0.55), 2.0)
	# 横向砖缝
	_batch.draw_line(Vector2(x, gy + 62.0), Vector2(x + w, gy + 62.0), Color(dark.r * 0.8, dark.g * 0.8, dark.b * 0.8, 0.4), 1.6)
	# 区域特征
	var wb: float = clampf((cx - 1350.0) / 300.0, 0.0, 1.0)
	var wc: float = clampf((cx - 2850.0) / 300.0, 0.0, 1.0)
	# A 区：裂纹 + 落叶
	if wb < 0.98:
		var a_leaf: float = 1.0 - wb
		for i in range(2):
			var lx: float = x + 30.0 + float(i) * 68.0 + sin(cx * 0.03 + float(i)) * 12.0
			var ly: float = gy + 26.0 + float((int(cx + float(i) * 37.0) % 44))
			var s: float = 6.0 + float((int(lx) % 4))
			_batch.draw_colored_polygon(PackedVector2Array([
				Vector2(lx, ly - s), Vector2(lx + s * 0.8, ly), Vector2(lx, ly + s), Vector2(lx - s * 0.8, ly),
			]), Color(0.78, 0.26, 0.20, 0.78 * a_leaf))
		_batch.draw_line(Vector2(x + 44.0, gy + 70.0), Vector2(x + 88.0, gy + 98.0), Color(dark.r * 0.7, dark.g * 0.7, dark.b * 0.7, 0.5 * a_leaf), 2.0, true)
	# B 区：水光波纹
	if wb > 0.02 and wc < 0.98:
		var b_w: float = wb * (1.0 - wc)
		for i in range(2):
			var yy: float = gy + 30.0 + float(i) * 36.0
			var off: float = sin(time * 1.6 + cx * 0.02 + float(i) * 2.0) * 18.0
			_batch.draw_line(Vector2(x + 14.0 + off, yy), Vector2(x + 76.0 + off, yy), Color(accent.r, accent.g, accent.b, 0.30 * b_w), 2.2, true)
			var off2: float = cos(time * 1.2 + cx * 0.015 + float(i)) * 22.0
			_batch.draw_line(Vector2(x + 66.0 - off2, yy + 46.0), Vector2(x + 132.0 - off2, yy + 46.0), Color(accent.r, accent.g, accent.b, 0.18 * b_w), 2.0, true)
	# C 区：金线 + 回纹
	if wc > 0.02:
		_batch.draw_line(Vector2(x, gy + 18.0), Vector2(x + w, gy + 18.0), Color(accent.r, accent.g, accent.b, 0.85 * wc), 2.6, true)
		for i in range(2):
			var fx: float = x + 22.0 + float(i) * 76.0
			var fy: float = gy + 30.0
			var gx := PackedVector2Array([
				Vector2(fx, fy + 12.0), Vector2(fx, fy), Vector2(fx + 24.0, fy),
				Vector2(fx + 24.0, fy + 12.0), Vector2(fx + 8.0, fy + 12.0), Vector2(fx + 8.0, fy + 6.0),
			])
			_batch.draw_polyline(gx, Color(accent.r, accent.g, accent.b, 0.55 * wc), 2.0, true)


func _draw_platform(px: float, py: float, pw: float) -> void:
	var pal: Dictionary = _palette_at(px)
	var top: Color = (pal["top"] as Color).lerp(Color(1, 1, 1), 0.22)
	var base: Color = pal["base"]
	var dark: Color = pal["dark"]
	var accent: Color = pal["accent"]
	var hw: float = pw * 0.5
	var th: float = 22.0
	# 底面阴影
	_batch.draw_rect(Rect2(px - hw + 8.0, py + th, pw - 16.0, 8.0), Color(0, 0, 0, 0.22))
	# 主体
	_batch.draw_colored_polygon(PackedVector2Array([
		Vector2(px - hw, py), Vector2(px + hw, py), Vector2(px + hw - 12.0, py + th),
		Vector2(px - hw + 12.0, py + th),
	]), base)
	# 顶面
	_batch.draw_colored_polygon(PackedVector2Array([
		Vector2(px - hw + 4.0, py - 6.0), Vector2(px + hw - 4.0, py - 6.0),
		Vector2(px + hw, py), Vector2(px - hw, py),
	]), top)
	# 描边
	_batch.draw_polyline(PackedVector2Array([
		Vector2(px - hw + 4.0, py - 6.0), Vector2(px + hw - 4.0, py - 6.0),
		Vector2(px + hw, py), Vector2(px + hw - 12.0, py + th),
		Vector2(px - hw + 12.0, py + th), Vector2(px - hw, py), Vector2(px - hw + 4.0, py - 6.0),
	]), Color(dark.r * 0.7, dark.g * 0.7, dark.b * 0.7, 0.9), 2.2, true)
	# 裂纹
	_batch.draw_line(Vector2(px - hw * 0.3, py + 4.0), Vector2(px - hw * 0.1, py + 16.0), Color(dark.r, dark.g, dark.b, 0.55), 1.8, true)
	# 两端垂饰
	for side in [-1.0, 1.0]:
		var ex: float = px + side * (hw - 10.0)
		var sway: float = sin(time * 1.8 + px * 0.01 + side) * 4.0
		_batch.draw_line(Vector2(ex, py + th), Vector2(ex + sway, py + th + 26.0), Color(accent.r, accent.g, accent.b, 0.85), 3.0, true)
		_batch.draw_circle(Vector2(ex + sway, py + th + 30.0), 4.5, Color(accent.r, accent.g, accent.b, 0.9), true, -1.0, true)
	# 顶面金色微光
	_batch.draw_line(Vector2(px - hw + 10.0, py - 5.0), Vector2(px + hw - 10.0, py - 5.0), Color(1, 1, 1, 0.28), 1.6, true)


func _draw_decor(x_lo: float, x_hi: float) -> void:
	var gy: float = SideData.GROUND_Y
	# 石灯柱（固定位置）
	var lamps: Array = [430.0, 1580.0, 2820.0, 3470.0, 4040.0]
	for lx in lamps:
		if lx > x_lo - 60.0 and lx < x_hi + 60.0:
			_draw_lamp(lx, gy)
	# 岩石
	var rocks: Array = [170.0, 1080.0, 2020.0, 2560.0, 3780.0, 4130.0]
	for rx in rocks:
		if rx > x_lo - 80.0 and rx < x_hi + 80.0:
			var pal: Dictionary = _palette_at(rx)
			var base: Color = (pal["dark"] as Color).lerp(Color(0, 0, 0), 0.15)
			var pts := PackedVector2Array()
			for i in range(7):
				var a: float = PI + PI * float(i) / 6.0
				var r: float = 26.0 + sin(float(i) * 2.3 + rx) * 8.0
				pts.append(Vector2(rx + cos(a) * r * 1.4, gy + 4.0 + sin(a) * r * 0.85))
			_batch.draw_colored_polygon(pts, base)
			_batch.draw_line(Vector2(rx - 16.0, gy - 18.0), Vector2(rx - 4.0, gy - 34.0), Color(1, 1, 1, 0.14), 2.0, true)


func _draw_lamp(lx: float, gy: float) -> void:
	var stone := Color(0.30, 0.27, 0.34)
	var light := Color(1.0, 0.78, 0.42)
	# 光晕
	_batch.draw_circle(Vector2(lx, gy - 92.0), 44.0, Color(light.r, light.g, light.b, 0.10), true, -1.0, true)
	_batch.draw_circle(Vector2(lx, gy - 92.0), 24.0, Color(light.r, light.g, light.b, 0.16), true, -1.0, true)
	# 柱
	_batch.draw_rect(Rect2(lx - 6.0, gy - 64.0, 12.0, 64.0), stone)
	_batch.draw_rect(Rect2(lx - 13.0, gy - 8.0, 26.0, 8.0), stone.darkened(0.15))
	# 灯箱
	_batch.draw_rect(Rect2(lx - 15.0, gy - 96.0, 30.0, 30.0), Color(0.16, 0.14, 0.2))
	_batch.draw_rect(Rect2(lx - 10.0, gy - 91.0, 20.0, 20.0), Color(1.0, 0.80, 0.46, 0.92))
	# 顶盖
	_batch.draw_colored_polygon(PackedVector2Array([
		Vector2(lx - 22.0, gy - 96.0), Vector2(lx, gy - 112.0), Vector2(lx + 22.0, gy - 96.0),
	]), stone.lightened(0.08))
