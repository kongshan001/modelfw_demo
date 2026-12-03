extends Node2D

# 原创像素水族箱装饰：沙底、石头、水草、气泡、水面亮带。石头同时是流体障碍。
# 所有几何为程序化/原创，不复制参考素材。

var rocks: Array = []
var plants: Array = []
var bubbles: Array = []
var time := 0.0
var _rock_polys: Array = []
var _rng := RandomNumberGenerator.new()


func setup(p_rocks: Array, p_plants: Array, seed_v: int) -> void:
	rocks = p_rocks
	plants = p_plants
	_rng.seed = seed_v
	_rock_polys.clear()
	for i in range(rocks.size()):
		var rock: Dictionary = rocks[i]
		var c: Vector2 = rock["pos"]
		var r: float = float(rock["radius"])
		var pts := PackedVector2Array()
		var n := 9
		for k in range(n):
			var a := float(k) / float(n) * TAU
			var rr := r * _rng.randf_range(0.72, 1.06)
			pts.append(c + Vector2(cos(a) * rr, sin(a) * rr * 0.72))
		_rock_polys.append(pts)
	bubbles.clear()
	for i in range(18):
		bubbles.append({
			"pos": Vector2(_rng.randf_range(20.0, 620.0), _rng.randf_range(20.0, 340.0)),
			"r": _rng.randf_range(0.7, 1.8),
			"speed": _rng.randf_range(5.0, 16.0),
			"phase": _rng.randf_range(0.0, TAU),
		})


func _process(dt: float) -> void:
	time += dt
	for b in bubbles:
		var p: Vector2 = b["pos"]
		p.y -= float(b["speed"]) * dt
		p.x += sin(time * 1.3 + float(b["phase"])) * 4.0 * dt
		if p.y < 6.0:
			p.y = 350.0
			p.x = _rng.randf_range(20.0, 620.0)
		b["pos"] = p
	queue_redraw()


func _draw() -> void:
	_draw_sand()
	_draw_rocks()
	_draw_plants()
	_draw_bubbles()
	_draw_surface()


func _draw_sand() -> void:
	var top := 306.0
	draw_rect(Rect2(0.0, top, 640.0, 360.0 - top), Color(0.55, 0.45, 0.27))
	draw_rect(Rect2(0.0, top, 640.0, 8.0), Color(0.62, 0.52, 0.32))
	draw_rect(Rect2(0.0, top + 34.0, 640.0, 20.0), Color(0.47, 0.38, 0.23))
	# 顶部参差沙沿 + 少量卵石
	var x := 0
	while x < 640:
		var h := 2.0 + float((x * 7 + 3) % 5)
		draw_rect(Rect2(float(x), top - h, 6.0, h), Color(0.62, 0.52, 0.32))
		x += 9
	for i in range(46):
		var px := float((i * 83 + 17) % 632)
		var py := top + 6.0 + float((i * 37) % 38)
		var s := 1.0 + float(i % 2)
		draw_rect(Rect2(px, py, s, s), Color(0.40, 0.33, 0.20, 0.7))
	# 零散亮点
	for i in range(14):
		var px := float((i * 151 + 41) % 628)
		var py := top + 4.0 + float((i * 53) % 36)
		draw_rect(Rect2(px, py, 1.0, 1.0), Color(0.76, 0.66, 0.42, 0.8))


func _draw_rocks() -> void:
	for i in range(_rock_polys.size()):
		var pts: PackedVector2Array = _rock_polys[i]
		var c: Vector2 = rocks[i]["pos"]
		# 外轮廓 + 主体 + 顶部受光
		draw_colored_polygon(pts, Color(0.10, 0.18, 0.19))
		var inner := PackedVector2Array()
		for p in pts:
			inner.append(c + (p - c) * 0.86)
		draw_colored_polygon(inner, Color(0.24, 0.36, 0.36))
		var hi := PackedVector2Array()
		for k in range(3, 7):
			hi.append(c + (pts[k] - c) * 0.78)
		hi.append(c + Vector2(0.0, -float(rocks[i]["radius"]) * 0.30))
		draw_colored_polygon(hi, Color(0.37, 0.50, 0.47, 0.85))
		# 底部暗面
		var lo := PackedVector2Array()
		lo.append(pts[0] * 0.82 + c * 0.18)
		lo.append(pts[8] * 0.82 + c * 0.18)
		lo.append(c + Vector2(0.0, float(rocks[i]["radius"]) * 0.30))
		draw_colored_polygon(lo, Color(0.14, 0.24, 0.25))


func _draw_plants() -> void:
	for pl in plants:
		var base := Vector2(float(pl["x"]), 346.0)
		var h: float = float(pl["h"])
		var phase: float = float(pl["phase"])
		var tone: int = int(pl["tone"])
		var dark := Color(0.10, 0.26, 0.22)
		var mid := Color(0.22, 0.47, 0.35) if tone == 0 else Color(0.25, 0.42, 0.47)
		var light := Color(0.39, 0.66, 0.44) if tone == 0 else Color(0.40, 0.61, 0.62)
		var segs := int(h / 4.0)
		for s in range(segs):
			var t := float(s) / float(maxi(segs - 1, 1))
			var sway := sin(time * 1.25 + phase + t * 2.4) * 4.0 * t
			var p := base + Vector2(sway, -t * h)
			draw_rect(Rect2((p - Vector2(1.5, 3.0)).round(), Vector2(3.0, 4.0)), dark)
			draw_rect(Rect2((p - Vector2(0.5, 2.5)).round(), Vector2(1.5, 3.0)), mid)
			if s % 3 == 1 and s > 0:
				var side := 1.0 if (s % 2 == 0) else -1.0
				var leaf := p + Vector2(side * 2.0, -1.0)
				if side < 0.0:
					leaf.x -= 3.0
				draw_rect(Rect2(leaf.round(), Vector2(3.0, 2.0)), mid)
				draw_rect(Rect2((leaf + Vector2(0.5, -1.0)).round(), Vector2(2.0, 1.0)), light)


func _draw_bubbles() -> void:
	for b in bubbles:
		var p: Vector2 = b["pos"]
		var r: float = float(b["r"])
		draw_rect(Rect2((p - Vector2(r, r)).round(), Vector2(r * 2.0, r * 2.0)), Color(0.70, 0.95, 0.95, 0.22))
		draw_rect(Rect2((p - Vector2(r, r)).round(), Vector2(1.0, 1.0)), Color(0.85, 1.0, 1.0, 0.5))


func _draw_surface() -> void:
	draw_rect(Rect2(0.0, 0.0, 640.0, 2.0), Color(0.55, 0.90, 0.85, 0.30))
	var x := 0
	while x < 640:
		var w := 6.0 + float((x * 13 + 5) % 12)
		var y := 2.0 + float((x * 7) % 3)
		draw_rect(Rect2(float(x), y, w, 1.0), Color(0.60, 0.93, 0.88, 0.14))
		x += 17
