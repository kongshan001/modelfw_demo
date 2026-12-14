class_name SideBackdrop
extends Node2D

# 屏幕空间视差背景：3 个主题区域（岚山·秋 / 镜湖·月 / 暮寺·落霞）按镜头 x 平滑交叉淡入。
# 背景全部为运行时矢量绘制（渐变天空 / 山脊 / 楼阁 / 红枫 / 月 / 落日 / 湖面反光 / 飘叶）。

const W := 1280.0
const H := 720.0
const ZONE_LEN := 1500.0
const BG_BOTTOM := 600.0  # 舞台地面在屏幕 y≈502–564 以下已被遮挡：背景只画到 600，减少全屏过绘

var _batch: SideBatch = SideBatch.new()
var time: float = 0.0
var focus_x: float = 640.0
var _leaves: Array[Dictionary] = []


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11223344
	for i in range(18):
		_leaves.append({
			"x": rng.randf_range(0.0, W), "y": rng.randf_range(0.0, H),
			"vy": rng.randf_range(26.0, 62.0), "phase": rng.randf_range(0.0, TAU),
			"size": rng.randf_range(4.5, 9.0), "spin": rng.randf_range(1.5, 3.5),
			"tint": rng.randf_range(0.0, 1.0),
		})


func advance(dt: float, cam_x: float) -> void:
	time += dt
	focus_x = cam_x
	for lf in _leaves:
		var x: float = float(lf["x"]) + (sin(time * 1.3 + float(lf["phase"])) * 34.0 - 34.0) * dt
		var y: float = float(lf["y"]) + float(lf["vy"]) * dt
		if y > H + 16.0:
			y = -16.0
		if x < -20.0:
			x = W + 20.0
		lf["x"] = x
		lf["y"] = y
	queue_redraw()


func _zone_state() -> Dictionary:
	var zf: float = clampf(focus_x / ZONE_LEN, 0.0, 2.0)
	var z: int = clampi(int(floor(zf)), 0, 2)
	var lt: float = zf - float(z)
	var blend: float = 0.0
	if z < 2:
		blend = smoothstep(0.62, 1.0, lt)
	return {"z": z, "blend": blend, "lt": lt}


func _c(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, c.a * a)


func _draw() -> void:
	_batch.clear()
	var st: Dictionary = _zone_state()
	var z: int = int(st["z"])
	var blend: float = float(st["blend"])
	_draw_zone(z, 1.0)
	if blend > 0.002 and z < 2:
		_draw_zone(z + 1, blend)
	_draw_leaves(z, blend)
	_batch.flush(self)


func _draw_leaves(z: int, blend: float) -> void:
	var cols_a: Array = [Color(0.86, 0.36, 0.18), Color(0.78, 0.22, 0.24), Color(0.95, 0.55, 0.22)]
	var cols_b: Array = [Color(0.86, 0.16, 0.24), Color(0.70, 0.12, 0.22), Color(0.95, 0.30, 0.30)]
	var cols_c: Array = [Color(1.0, 0.56, 0.22), Color(0.95, 0.36, 0.24), Color(1.0, 0.74, 0.36)]
	var palettes: Array = [cols_a, cols_b, cols_c]
	var pal: Array = palettes[z]
	var pal_next: Array = palettes[mini(z + 1, 2)]
	for lf in _leaves:
		var c: Color = pal[int(float(lf["tint"]) * 2.99)]
		c = c.lerp(pal_next[int(float(lf["tint"]) * 2.99)], blend)
		var pos := Vector2(float(lf["x"]), float(lf["y"]))
		var s: float = float(lf["size"])
		var ang: float = time * float(lf["spin"]) + float(lf["phase"])
		var dirv := Vector2(cos(ang), sin(ang) * 0.75)
		var perp := Vector2(-dirv.y, dirv.x)
		_batch.draw_colored_polygon(PackedVector2Array([
			pos - dirv * s * 1.4, pos + perp * s * 0.7, pos + dirv * s * 1.1, pos - perp * s * 0.7,
		]), Color(c.r, c.g, c.b, 0.82))


func _draw_zone(zi: int, alpha: float) -> void:
	match zi:
		0:
			_zone_day(alpha)
		1:
			_zone_moon(alpha)
		2:
			_zone_sunset(alpha)


static func _ridge_h(wx: float, freq: float) -> float:
	var h: float = 0.55 * sin(wx * freq) + 0.28 * sin(wx * freq * 2.3 + 1.7) + 0.17 * sin(wx * freq * 4.7 + 2.9)
	return 0.5 + 0.5 * h


func _ridge(y_base: float, amp: float, freq: float, parallax: float, color: Color, alpha: float) -> void:
	var pts := PackedVector2Array()
	var x: float = -60.0
	while x <= W + 60.0:
		var wx: float = x + focus_x * parallax
		var hh: float = _ridge_h(wx, freq)
		var peak: float = amp * (0.25 + 0.75 * hh)
		pts.append(Vector2(x, y_base - peak))
		x += 48.0
	pts.append(Vector2(W + 60.0, BG_BOTTOM))
	pts.append(Vector2(-60.0, BG_BOTTOM))
	_batch.draw_colored_polygon(pts, _c(color, alpha))


func _grad_rect(y0: float, y1: float, c0: Color, c1: Color, alpha: float) -> void:
	var a0 := _c(c0, alpha)
	var a1 := _c(c1, alpha)
	_batch.draw_polygon(
		PackedVector2Array([Vector2(0, y0), Vector2(W, y0), Vector2(W, y1), Vector2(0, y1)]),
		PackedColorArray([a0, a0, a1, a1])
	)


func _glow_disc(cx: float, cy: float, r: float, col: Color, alpha: float) -> void:
	_batch.draw_circle(Vector2(cx, cy), r * 2.4, _c(col, alpha * 0.10), true, -1.0, true)
	_batch.draw_circle(Vector2(cx, cy), r * 1.6, _c(col, alpha * 0.18), true, -1.0, true)
	_batch.draw_circle(Vector2(cx, cy), r, _c(col, alpha), true, -1.0, true)


func _cloud(cx: float, cy: float, w: float, h: float, col: Color, alpha: float) -> void:
	var c := _c(col, alpha)
	for i in range(3):
		var ox: float = (float(i) - 1.0) * w * 0.32
		var s: float = 1.0 - absf(float(i) - 1.0) * 0.14
		_batch.draw_colored_polygon(_ellipse_poly(cx + ox, cy + sin(float(i) * 1.7) * h * 0.12, w * 0.36 * s, h * s, 12), c)


static func _ellipse_poly(cx: float, cy: float, rx: float, ry: float, n: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(n):
		var a: float = TAU * float(i) / float(n)
		pts.append(Vector2(cx + cos(a) * rx, cy + sin(a) * ry))
	return pts


func _pagoda(cx: float, base_y: float, scale: float, col: Color, alpha: float, tiers: int = 4) -> void:
	var c := _c(col, alpha)
	var w: float = 56.0 * scale
	var y: float = base_y
	for t in range(tiers):
		var tw: float = w * pow(0.84, float(t))
		var bh: float = 30.0 * scale * pow(0.9, float(t))
		# 塔身
		_batch.draw_colored_polygon(PackedVector2Array([
			Vector2(cx - tw * 0.36, y), Vector2(cx + tw * 0.36, y),
			Vector2(cx + tw * 0.32, y - bh), Vector2(cx - tw * 0.32, y - bh),
		]), c)
		# 飞檐（两端上翘）
		var ty: float = y - bh
		var ew: float = tw * 0.78
		_batch.draw_colored_polygon(PackedVector2Array([
			Vector2(cx - ew, ty + 5.0 * scale), Vector2(cx - ew * 0.55, ty - 8.0 * scale),
			Vector2(cx + ew * 0.55, ty - 8.0 * scale), Vector2(cx + ew, ty + 5.0 * scale),
			Vector2(cx + ew * 0.5, ty + 2.0 * scale), Vector2(cx - ew * 0.5, ty + 2.0 * scale),
		]), c)
		y = ty - 6.0 * scale
	# 塔刹
	_batch.draw_line(Vector2(cx, y), Vector2(cx, y - 26.0 * scale), c, 2.4 * scale, true)
	_batch.draw_colored_polygon(PackedVector2Array([
		Vector2(cx - 5.0 * scale, y - 14.0 * scale), Vector2(cx, y - 24.0 * scale),
		Vector2(cx + 5.0 * scale, y - 14.0 * scale),
	]), c)


func _maple(cx: float, cy: float, size: float, alpha: float, sway: float) -> void:
	var sway_deg: float = sway
	# 枝干
	var c_trunk := _c(Color(0.24, 0.12, 0.16), alpha)
	_batch.draw_line(Vector2(cx, cy + size * 0.5), Vector2(cx + 12.0 * sway_deg * 0.2, cy), c_trunk, 5.0 * size / 100.0, true)
	_batch.draw_line(Vector2(cx + 6.0, cy + size * 0.22), Vector2(cx - size * 0.42 + sway_deg * 0.6, cy - size * 0.16),
		c_trunk, 3.0 * size / 100.0, true)
	_batch.draw_line(Vector2(cx + 6.0, cy + size * 0.22), Vector2(cx + size * 0.46 + sway_deg * 0.7, cy - size * 0.10),
		c_trunk, 3.0 * size / 100.0, true)
	var cols: Array = [Color(0.82, 0.18, 0.24), Color(0.95, 0.28, 0.28), Color(0.68, 0.12, 0.22), Color(0.98, 0.46, 0.30)]
	var offs: Array = [
		Vector2(-0.46, -0.16), Vector2(-0.22, -0.30), Vector2(0.04, -0.20), Vector2(0.30, -0.26),
		Vector2(0.50, -0.08), Vector2(-0.30, 0.02), Vector2(-0.06, -0.04), Vector2(0.20, -0.02),
		Vector2(0.44, 0.12), Vector2(0.02, -0.40),
	]
	for i in range(offs.size()):
		var o: Vector2 = offs[i]
		var jitter: float = sin(time * 1.1 + float(i) * 1.7) * 3.0 + sway_deg * 0.5
		var px: float = cx + o.x * size + jitter
		var py: float = cy + o.y * size + sin(time * 1.6 + float(i)) * 2.0
		var rr: float = size * (0.15 + 0.03 * sin(float(i) * 2.3))
		_batch.draw_colored_polygon(_blob(px, py, rr * 1.25, rr, i + 3), _c(cols[i % cols.size()], alpha * 0.95))


static func _blob(cx: float, cy: float, rx: float, ry: float, seed: int, n: int = 9) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(n):
		var a: float = TAU * float(i) / float(n)
		var wob: float = 1.0 + 0.16 * sin(float(i) * 2.4 + float(seed) * 1.3)
		pts.append(Vector2(cx + cos(a) * rx * wob, cy + sin(a) * ry * wob))
	return pts


# ---------------- 区域 0：岚山白日 ----------------

func _zone_day(alpha: float) -> void:
	_grad_rect(0.0, 250.0, Color(0.46, 0.60, 0.79), Color(0.84, 0.83, 0.78), alpha)
	_grad_rect(250.0, BG_BOTTOM, Color(0.84, 0.83, 0.78), Color(0.97, 0.87, 0.70), alpha)
	_glow_disc(990.0, 130.0, 52.0, Color(1.0, 0.96, 0.84), 0.8 * alpha)
	# 云带
	for i in range(3):
		var cx: float = fposmod(float(i) * 430.0 - focus_x * 0.02 + time * 4.0, W + 400.0) - 200.0
		_cloud(cx, 90.0 + float(i % 3) * 66.0, 260.0, 36.0, Color(1.0, 0.96, 0.88), 0.38 * alpha)
	# 远山
	_ridge(370.0, 128.0, 0.0042, 0.035, Color(0.63, 0.68, 0.79), alpha)
	_ridge(440.0, 130.0, 0.0061, 0.085, Color(0.45, 0.54, 0.69), alpha)
	_ridge(512.0, 110.0, 0.0088, 0.15, Color(0.31, 0.40, 0.55), alpha)
	# 左侧悬崖 + 楼阁 + 秋枫
	var cliff := PackedVector2Array([
		Vector2(-20, 520), Vector2(-20, 150), Vector2(70, 175), Vector2(140, 230),
		Vector2(214, 300), Vector2(250, 400), Vector2(290, 520),
	])
	_batch.draw_colored_polygon(cliff, _c(Color(0.36, 0.31, 0.38), alpha))
	_batch.draw_colored_polygon(PackedVector2Array([
		Vector2(-20, 150), Vector2(70, 175), Vector2(100, 215), Vector2(20, 205), Vector2(-20, 195),
	]), _c(Color(0.44, 0.37, 0.42), alpha))
	_pagoda(96.0, 190.0, 0.92, Color(0.30, 0.19, 0.23), alpha, 4)
	_batch.draw_colored_polygon(PackedVector2Array([Vector2(96, 118), Vector2(100, 92), Vector2(104, 118)]),
		_c(Color(0.72, 0.24, 0.20), alpha))
	for i in range(6):
		var fx: float = 40.0 + float(i) * 34.0 + sin(float(i) * 1.9) * 12.0
		var fy: float = 215.0 + float(i % 4) * 34.0
		_batch.draw_colored_polygon(_blob(fx, fy, 28.0, 20.0, i + 11), _c(
			[Color(0.84, 0.36, 0.20), Color(0.78, 0.24, 0.22), Color(0.95, 0.58, 0.24)][i % 3], alpha * 0.95))
	# 右侧瀑布
	_batch.draw_colored_polygon(PackedVector2Array([Vector2(1082, 300), Vector2(1098, 300), Vector2(1104, 510), Vector2(1078, 510)]),
		_c(Color(0.94, 0.97, 1.0), alpha * 0.42))
	# 地平线雾带
	_grad_rect(430.0, BG_BOTTOM, Color(0.97, 0.90, 0.78, 0.0), Color(0.97, 0.88, 0.72), alpha * 0.55)


# ---------------- 区域 1：镜湖月夜 ----------------

func _zone_moon(alpha: float) -> void:
	_grad_rect(0.0, 260.0, Color(0.035, 0.085, 0.19), Color(0.07, 0.19, 0.34), alpha)
	_grad_rect(260.0, 505.0, Color(0.07, 0.19, 0.34), Color(0.16, 0.38, 0.45), alpha)
	_grad_rect(505.0, BG_BOTTOM, Color(0.16, 0.38, 0.45), Color(0.10, 0.26, 0.34), alpha)
	# 星星
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for i in range(46):
		var sx: float = rng.randf_range(0.0, W)
		var sy: float = rng.randf_range(0.0, 330.0)
		var tw: float = 0.45 + 0.45 * sin(time * 1.7 + float(i) * 1.3)
		_batch.draw_circle(Vector2(sx, sy), 1.0 + float(i % 3) * 0.6, Color(0.85, 0.93, 1.0, tw * alpha), true, -1.0, true)
	# 满月
	_glow_disc(556.0, 146.0, 70.0, Color(0.96, 0.95, 0.86), alpha)
	_batch.draw_circle(Vector2(532.0, 126.0), 15.0, Color(0.84, 0.84, 0.76, 0.55 * alpha), true, -1.0, true)
	_batch.draw_circle(Vector2(574.0, 166.0), 20.0, Color(0.84, 0.84, 0.76, 0.45 * alpha), true, -1.0, true)
	_batch.draw_circle(Vector2(548.0, 178.0), 9.0, Color(0.84, 0.84, 0.76, 0.5 * alpha), true, -1.0, true)
	# 薄云
	for i in range(2):
		var cx: float = fposmod(float(i) * 620.0 - focus_x * 0.02 + time * 3.0, W + 420.0) - 210.0
		_cloud(cx, 120.0 + float(i % 2) * 90.0, 290.0, 26.0, Color(0.42, 0.58, 0.72), 0.20 * alpha)
	# 远山
	_ridge(392.0, 104.0, 0.0044, 0.04, Color(0.10, 0.22, 0.34), alpha)
	_ridge(452.0, 122.0, 0.0068, 0.09, Color(0.075, 0.18, 0.28), alpha)
	_ridge(504.0, 88.0, 0.0098, 0.15, Color(0.05, 0.13, 0.22), alpha)
	# 右侧楼阁 + 瀑布
	_pagoda(1040.0, 470.0, 0.95, Color(0.05, 0.12, 0.20), alpha, 4)
	_pagoda(1120.0, 486.0, 0.62, Color(0.05, 0.12, 0.20), alpha, 3)
	_batch.draw_colored_polygon(PackedVector2Array([Vector2(980, 360), Vector2(992, 360), Vector2(998, 498), Vector2(976, 498)]),
		_c(Color(0.72, 0.90, 0.95), alpha * 0.34))
	# 左上红枫
	var mx: float = 150.0 - (focus_x - 1500.0) * 0.03
	_maple(mx, 74.0, 150.0, alpha, sin(time * 1.2) * 4.0)
	_maple(mx + 130.0, 36.0, 100.0, alpha * 0.92, sin(time * 1.2 + 1.0) * 4.0)
	# 湖面
	_batch.draw_line(Vector2(0, 506), Vector2(W, 506), Color(0.62, 0.86, 0.90, 0.55 * alpha), 2.0, true)
	for i in range(14):
		var wy: float = 512.0 + float(i) * 3.4
		var phase: float = float(i) * 1.37
		var wx: float = fposmod(float(i) * 173.0 + sin(time * 0.9 + phase) * 46.0 - focus_x * 0.05, W + 200.0) - 100.0
		var ww: float = 46.0 + 60.0 * absf(sin(float(i) * 2.1))
		var a: float = (0.10 + 0.16 * absf(sin(time * 1.4 + phase))) * alpha
		_batch.draw_line(Vector2(wx, wy), Vector2(wx + ww, wy), Color(0.72, 0.93, 0.95, a), 1.8, true)
	# 月光倒影
	for i in range(6):
		var rr: float = 30.0 - float(i) * 2.6
		var ry: float = 512.0 + float(i) * 8.0
		var rxx: float = 556.0 + sin(time * 1.2 + float(i) * 0.8) * 8.0
		_batch.draw_line(Vector2(rxx - rr, ry), Vector2(rxx + rr, ry), Color(0.95, 0.95, 0.84, (0.34 - float(i) * 0.02) * alpha), 3.0, true)


# ---------------- 区域 2：暮寺落霞 ----------------

func _zone_sunset(alpha: float) -> void:
	_grad_rect(0.0, 230.0, Color(0.22, 0.07, 0.27), Color(0.52, 0.16, 0.33), alpha)
	_grad_rect(230.0, 420.0, Color(0.52, 0.16, 0.33), Color(0.93, 0.45, 0.30), alpha)
	_grad_rect(420.0, BG_BOTTOM, Color(0.93, 0.45, 0.30), Color(0.99, 0.72, 0.42), alpha)
	# 落日
	_glow_disc(968.0, 236.0, 74.0, Color(1.0, 0.86, 0.52), alpha)
	# 云带（横条）
	for i in range(4):
		var cy: float = 70.0 + float(i) * 62.0
		var cx: float = fposmod(float(i) * 350.0 - focus_x * 0.03 + time * 5.0, W + 460.0) - 230.0
		_cloud(cx, cy, 330.0 - float(i % 3) * 50.0, 20.0 + float(i % 2) * 8.0,
			Color(1.0, 0.55, 0.38) if i % 2 == 0 else Color(0.40, 0.12, 0.28), 0.34 * alpha)
	# 远山
	_ridge(392.0, 82.0, 0.0052, 0.04, Color(0.44, 0.17, 0.29), alpha)
	_ridge(450.0, 98.0, 0.0072, 0.09, Color(0.30, 0.11, 0.22), alpha)
	# 楼阁剪影（随镜头视差滚动，循环）
	var shift: float = fposmod(-focus_x * 0.10, 1400.0)
	var xs: Array = [120.0, 430.0, 760.0, 1090.0]
	var scales: Array = [1.0, 0.72, 1.12, 0.82]
	for i in range(xs.size()):
		var sx: float = fposmod(float(xs[i]) + shift, 1400.0) - 60.0
		if sx > -120.0 and sx < W + 120.0:
			_pagoda(sx, 498.0, float(scales[i]), Color(0.20, 0.07, 0.16), alpha, 4)
	# 桥拱
	_batch.draw_arc(Vector2(280.0 - focus_x * 0.10 + shift * 0.0, 500.0), 90.0, PI, TAU, 20,
		Color(0.20, 0.07, 0.16, alpha), 8.0, true)
	# 暖雾
	_grad_rect(420.0, BG_BOTTOM, Color(1.0, 0.62, 0.38, 0.0), Color(1.0, 0.62, 0.38), alpha * 0.32)
